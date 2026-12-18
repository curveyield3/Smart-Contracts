// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";
import {IRewardVault} from "src/interfaces/IRewardVault.sol";
import {IProtocolController} from "src/interfaces/IProtocolController.sol";
import {IFxnGauge} from "src/interfaces/IFxn.sol";
import {FXNBoostAccountant} from "./FXNBoostAccountant.sol";
import {IFXNBoostEscrow} from "./FXNBoostShareMerchant.sol";

/// @notice Token-unit bookkeeping and execution of accountant-approved asset dispositions.
/// @dev No valuation, fee calculation, gauge writes, cancellation logic or arbitrary transfers.
contract FXNBoostEscrow is IFXNBoostEscrow, ReentrancyGuardTransient {
    using SafeERC20 for IERC20;
    bytes4 private constant FXN_ID = bytes4(keccak256("FXN"));

    address public immutable MERCHANT;
    address public immutable SAFE;
    address public immutable FEE_SPLITTER;
    IERC20 public immutable FXN;
    IProtocolController public immutable CONTROLLER;
    FXNBoostAccountant public immutable ACCOUNTANT;

    mapping(uint256 => DepositRecord) private records;
    // Sum of paid less actually remitted FXN for all records. Any excess token balance
    // is the separately funded FXN reserve; never spend another lease's remaining receipts.
    uint256 public heldFXN;

    error Unauthorized();
    error InvalidCustody();
    error InvalidSettlement();

    event LeaseAssets(uint256 indexed id, address indexed depositor, address indexed lpToken,
        Action action, uint256 lpAmount, uint256 fxnAmount);
    event Remitted(uint256 indexed id, uint256 taxedLP, uint256 liquidatedLP, uint256 feeFXN);

    constructor(address merchant, address safe, address feeSplitter, IERC20 fxn,
        IProtocolController controller, FXNBoostAccountant accountant) {
        if (merchant == address(0) || safe == address(0) || feeSplitter == address(0)
            || address(fxn) == address(0) || address(controller) == address(0)
            || address(accountant) == address(0)) revert InvalidCustody();
        MERCHANT = merchant;
        SAFE = safe;
        FEE_SPLITTER = feeSplitter;
        FXN = fxn;
        CONTROLLER = controller;
        ACCOUNTANT = accountant;
    }

    function bookkeeping(uint256 id) external view override returns (DepositRecord memory) {
        return records[id];
    }

    /// @notice Combined funding, FXN-only top-up, accountant-ordered remittance or final return.
    /// @dev Merchant authenticates actual user; escrow binds every request to saved depositor and ID.
    function transferLeaseAssets(uint256 id, address depositor, address lpToken,
        uint256 lpAmount, uint256 fxnAmount, Action action) external override nonReentrant {
        if (msg.sender != MERCHANT) revert Unauthorized();
        DepositRecord storage r = records[id];
        if (action == Action.Receive) {
            if (r.depositor == address(0)) {
                _open(id, r, depositor, lpToken, lpAmount);
            } else if (r.depositor != depositor || r.lpToken != lpToken || lpAmount != 0 || fxnAmount == 0) {
                revert InvalidCustody();
            }
            _pull(FXN, fxnAmount);
            r.paidFXN += fxnAmount;
            heldFXN += fxnAmount;
        } else {
            if (r.depositor == address(0) || r.depositor != depositor || r.lpToken != lpToken)
                revert InvalidCustody();
            FXNBoostAccountant.AssetDisposition memory a = ACCOUNTANT.assetDisposition(id);
            if (a.depositor != depositor || a.retainedFXN > r.paidFXN
                || a.taxedLP < r.taxedLP || a.liquidatedLP < r.liquidatedLP
                || a.taxedLP + a.liquidatedLP > r.depositedLP) revert InvalidSettlement();
            uint256 tax = a.taxedLP - r.taxedLP;
            uint256 liquidation = a.liquidatedLP - r.liquidatedLP;
            if (liquidation != 0 && !a.ready) revert InvalidSettlement();
            uint256 fee = a.retainedFXN > r.remittedFXN ? a.retainedFXN - r.remittedFXN : 0;
            if (action == Action.Remit) {
                // Final ordinary deductions execute once at collection, preserving the option to pay the debt.
                if ((a.ready && tax != 0) || lpAmount != tax + liquidation || fxnAmount != fee)
                    revert InvalidSettlement();
                r.taxedLP = a.taxedLP;
                r.liquidatedLP = a.liquidatedLP;
                r.remittedFXN += fee;
                heldFXN -= fee;
                _remit(id, r.vault, tax, liquidation, fee);
            } else {
                // Exact record checks only. Accountant has already computed all economics.
                if (!a.ready || fxnAmount != a.refundFXN || fxnAmount != r.paidFXN - a.retainedFXN
                    || lpAmount != a.returnLP || lpAmount != r.depositedLP - a.taxedLP - a.liquidatedLP)
                    revert InvalidSettlement();
                uint256 leaseHeld = r.paidFXN - r.remittedFXN;
                heldFXN -= leaseHeld;
                // When prior remittance exceeds final retained fees, use only the unallocated
                // FXN budget. No refund may consume the remaining balances of other leases.
                if (FXN.balanceOf(address(this)) < heldFXN + fee + fxnAmount) revert InvalidSettlement();
                address vault = r.vault;
                delete records[id];
                _remit(id, vault, tax, liquidation, fee);
                if (lpAmount != 0 && IRewardVault(vault).withdraw(lpAmount, MERCHANT, address(this)) != lpAmount)
                    revert InvalidCustody();
                if (fxnAmount != 0) FXN.safeTransfer(MERCHANT, fxnAmount);
            }
        }
        emit LeaseAssets(id, depositor, lpToken, action, lpAmount, fxnAmount);
    }

    /// @notice Protocol-owned collateral rewards go directly to the fee splitter.
    function claimRewards(address vault, bool mainReward) external nonReentrant {
        IRewardVault v = IRewardVault(vault);
        address gauge = v.gauge();
        if (CONTROLLER.vault(gauge) != vault || v.PROTOCOL_ID() != FXN_ID) revert InvalidCustody();
        if (mainReward) {
            address[] memory gauges = new address[](1);
            gauges[0] = gauge;
            v.ACCOUNTANT().claim(gauges, new bytes[](0), FEE_SPLITTER);
        } else {
            v.claim(v.getRewardTokens(), FEE_SPLITTER);
        }
    }

    function _open(uint256 id, DepositRecord storage r, address depositor, address lpToken, uint256 amount) private {
        FXNBoostAccountant.Terms memory t = ACCOUNTANT.leaseTerms(id);
        if (t.customer != depositor || depositor == address(0) || amount == 0) revert InvalidCustody();
        (address vault, address asset,, bytes4 protocol, bool shutdown) = CONTROLLER.gauge(t.gauge);
        IRewardVault v = IRewardVault(vault);
        if (vault == address(0) || asset != lpToken || lpToken == address(FXN) || protocol != FXN_ID || shutdown
            || v.gauge() != t.gauge || v.asset() != asset
            || IFxnGauge(t.gauge).governanceToken() != address(FXN)
            || v.ACCOUNTANT().REWARD_TOKEN() != address(FXN)) revert InvalidCustody();
        IERC20 lp = IERC20(asset);
        uint256 beforeLP = _pull(lp, amount);
        uint256 beforeShares = v.balanceOf(address(this));
        lp.forceApprove(vault, amount);
        if (v.deposit(amount, address(this)) != amount || v.balanceOf(address(this)) - beforeShares != amount
            || lp.balanceOf(address(this)) != beforeLP) revert InvalidCustody();
        lp.forceApprove(vault, 0);
        r.depositor = depositor;
        r.lpToken = lpToken;
        r.vault = vault;
        r.depositedLP = amount;
    }

    function _remit(uint256 id, address vault, uint256 tax, uint256 liquidation, uint256 fee) private {
        if (tax != 0) IERC20(vault).safeTransfer(SAFE, tax);
        if (liquidation != 0) IERC20(vault).safeTransfer(FEE_SPLITTER, liquidation);
        if (fee != 0) FXN.safeTransfer(FEE_SPLITTER, fee);
        if (tax != 0 || liquidation != 0 || fee != 0) emit Remitted(id, tax, liquidation, fee);
    }

    function _pull(IERC20 token, uint256 amount) private returns (uint256 beforeBalance) {
        if (amount == 0) return 0;
        beforeBalance = token.balanceOf(address(this));
        token.safeTransferFrom(MERCHANT, address(this), amount);
        if (token.balanceOf(address(this)) - beforeBalance != amount) revert InvalidCustody();
    }
}
