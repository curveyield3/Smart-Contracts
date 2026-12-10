// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";
import {IRewardVault} from "src/interfaces/IRewardVault.sol";
import {IProtocolController} from "src/interfaces/IProtocolController.sol";
import {IFxnGauge} from "src/interfaces/IFxn.sol";
import {FXNBoostAccountant} from "./FXNBoostAccountant.sol";

// Native signatures from pinned SharedLiquidityGauge and LiquidityGauge source.
interface IFXNBoostCancellationGauge is IFxnGauge {
    function isStakerAllowed(address owner, address staker) external view returns (bool);
    function kick(address account) external;
}

/// @notice Segregated FXN rent and 1:1 OnlyBoost collateral custody.
/// @dev Development increment: abstract until the shared accountant valuation interface is bound.
/// Strict native kick path only; a general cancellation/update path still needs qualification.
abstract contract FXNBoostEscrow is ReentrancyGuardTransient {
    using SafeERC20 for IERC20;
    bytes4 private constant FXN_ID = bytes4(keccak256("FXN"));

    address public immutable MERCHANT;
    address public immutable TREASURY;
    IERC20 public immutable FXN;
    IProtocolController public immutable CONTROLLER;
    FXNBoostAccountant public immutable ACCOUNTANT;

    struct Custody {
        address customer;
        bool cancelled;
        IRewardVault vault;
        address beneficiary;
        uint256 principalLP; // OnlyBoost v4 shares are 1:1 with LP principal.
        uint256 paid;
    }
    mapping(uint256 => Custody) public custody;

    error Unauthorized();
    error InvalidCustody();
    error BoostNotCancelled();
    error InvalidSettlement();

    event Funded(uint256 indexed id, address indexed customer, address indexed vault, uint256 principalLP, uint256 paid);
    event Paid(uint256 indexed id, uint256 amount);
    event CancellationConfirmed(uint256 indexed id);
    event Settled(uint256 indexed id, uint256 refundFXN, uint256 revenueFXN, uint256 returnedLP, uint256 forfeitedShares);

    constructor(address merchant, address treasury, IERC20 fxn, IProtocolController controller,
        FXNBoostAccountant accountant) {
        if (merchant == address(0) || treasury == address(0) || address(fxn) == address(0)
            || address(controller) == address(0) || address(accountant) == address(0)) revert InvalidCustody();
        MERCHANT = merchant;
        TREASURY = treasury;
        FXN = fxn;
        CONTROLLER = controller;
        ACCOUNTANT = accountant;
    }

    modifier onlyMerchant() {
        if (msg.sender != MERCHANT) revert Unauthorized();
        _;
    }

    function paidFXN(uint256 id) external view returns (uint256) { return custody[id].paid; }

    /// @notice Reserve in the lease accountant first, then fund directly from its recorded customer.
    /// @dev Exact merchant v1 ingress signature; merchant v2 must use the accountant's ID.
    function open(uint256 id, address payer, address vault, uint256 collateralLP, uint256 rentFXN)
        external onlyMerchant nonReentrant {
        if (custody[id].customer != address(0) || collateralLP == 0) revert InvalidCustody();
        (FXNBoostAccountant.Lease memory l,) = ACCOUNTANT.openLease(id);
        if (l.terms.customer != payer || payer == address(0)) revert InvalidCustody();
        IRewardVault v = IRewardVault(vault);
        (address registered, address asset,, bytes4 protocol, bool shutdown) = CONTROLLER.gauge(l.terms.gauge);
        if (registered != vault || vault == address(0) || protocol != FXN_ID || shutdown
            || v.gauge() != l.terms.gauge || v.asset() != asset
            || IFxnGauge(l.terms.gauge).governanceToken() != address(FXN)
            || v.ACCOUNTANT().REWARD_TOKEN() != address(FXN)) revert InvalidCustody();

        _fundCollateral(v, IERC20(asset), payer, collateralLP);
        _pull(FXN, payer, rentFXN);
        custody[id] = Custody(payer, false, v, l.terms.beneficiary, collateralLP, rentFXN);
        emit Funded(id, payer, vault, collateralLP, rentFXN);
    }

    function pay(uint256 id, address payer, uint256 rentFXN) external onlyMerchant nonReentrant {
        Custody storage c = custody[id];
        if (c.customer == address(0) || c.customer != payer || c.cancelled || rentFXN == 0)
            revert InvalidCustody();
        _pull(FXN, payer, rentFXN);
        c.paid += rentFXN;
        emit Paid(id, rentFXN);
    }

    /// @notice Called after holder cancellation, before closing the accountant's open lease.
    /// @dev Escrow itself performs the native kick. Reverting kick never authorizes release.
    /// Merchant must finish closure atomically. Collection separately checks the closed record and sharing state.
    function confirmCancellation(uint256 id) external onlyMerchant nonReentrant {
        Custody storage c = custody[id];
        if (c.customer == address(0) || c.cancelled) revert InvalidCustody();
        (FXNBoostAccountant.Lease memory l,) = ACCOUNTANT.openLease(id);
        if (l.terms.customer != c.customer || l.terms.beneficiary != c.beneficiary
            || l.terms.gauge != c.vault.gauge()) revert InvalidCustody();
        IFXNBoostCancellationGauge g = IFXNBoostCancellationGauge(l.terms.gauge);
        _requireRevoked(g, c.beneficiary);
        g.kick(c.beneficiary);
        c.cancelled = true;
        emit CancellationConfirmed(id);
    }

    /// @notice Settle only the accountant's recorded closed claim, never a merchant-selected recipient.
    /// @param additionalRent Customer-authorized final FXN payment toward recorded unpaid rent.
    /// @dev Call accountant.collected only after this returns successfully, in the same transaction.
    /// For reason 0, unpaid rent and excess liabilities are deducted in kind; reasons 1/2 forfeit all shares.
    function collect(uint256 id, uint256 additionalRent) external onlyMerchant nonReentrant {
        Custody memory c = custody[id];
        if (c.customer == address(0) || !c.cancelled) revert BoostNotCancelled();
        FXNBoostAccountant.Settlement memory s = ACCOUNTANT.closedLease(id);
        if (s.customer != c.customer || s.credit > c.paid || additionalRent > s.due
            || s.reason > 2 || (s.reason != 0 && additionalRent != 0)) revert InvalidSettlement();
        address gauge = c.vault.gauge();
        uint256 successor = ACCOUNTANT.leaseOf(gauge, c.beneficiary);
        // A new paid lease may legitimately use the same beneficiary after the prior lease closed.
        if (successor == 0) _requireRevoked(IFXNBoostCancellationGauge(gauge), c.beneficiary);
        else if (successor <= id || custody[successor].customer == address(0)) revert BoostNotCancelled();

        uint256 forfeited = s.reason == 0
            ? _deduct(id, c, s.due - additionalRent + s.excess) : c.principalLP;
        uint256 returned = c.principalLP - forfeited;
        uint256 revenue = c.paid + additionalRent - s.credit;
        delete custody[id]; // All state deletion and external effects roll back together on failure.
        _pull(FXN, c.customer, additionalRent);
        if (forfeited != 0) IERC20(address(c.vault)).safeTransfer(TREASURY, forfeited);
        if (returned != 0 && c.vault.withdraw(returned, c.customer, address(this)) != returned)
            revert InvalidCustody();
        if (s.credit != 0) FXN.safeTransfer(c.customer, s.credit);
        if (revenue != 0) FXN.safeTransfer(TREASURY, revenue);
        emit Settled(id, s.credit, revenue, returned, forfeited);
    }

    /// @notice Native collateral rewards go directly to treasury, not into the FXN rent balance.
    /// @dev Main and extra reward paths are separate: the native main claim reverts on zero rewards.
    function claimRewards(address vault, bool mainReward) external nonReentrant {
        IRewardVault v = IRewardVault(vault);
        address gauge = v.gauge();
        if (CONTROLLER.vault(gauge) != vault || v.PROTOCOL_ID() != FXN_ID) revert InvalidCustody();
        if (mainReward) {
            address[] memory gauges = new address[](1);
            gauges[0] = gauge;
            v.ACCOUNTANT().claim(gauges, new bytes[](0), TREASURY);
        } else {
            v.claim(v.getRewardTokens(), TREASURY);
        }
    }

    function _requireRevoked(IFXNBoostCancellationGauge gauge, address beneficiary) private view {
        address locker = ACCOUNTANT.LOCKER();
        if (gauge.isStakerAllowed(locker, beneficiary) || gauge.getStakerVoteOwner(beneficiary) == locker)
            revert BoostNotCancelled();
    }

    function _fundCollateral(IRewardVault vault, IERC20 lp, address payer, uint256 amount) private {
        uint256 beforeLP = _pull(lp, payer, amount);
        uint256 beforeShares = vault.balanceOf(address(this));
        lp.forceApprove(address(vault), amount);
        if (vault.deposit(amount, address(this)) != amount
            || vault.balanceOf(address(this)) - beforeShares != amount
            || lp.balanceOf(address(this)) != beforeLP) revert InvalidCustody();
        lp.forceApprove(address(vault), 0);
    }

    function _pull(IERC20 token, address payer, uint256 amount) private returns (uint256 beforeBalance) {
        if (amount == 0) return 0;
        beforeBalance = token.balanceOf(address(this));
        token.safeTransferFrom(payer, address(this), amount);
        if (token.balanceOf(address(this)) - beforeBalance != amount) revert InvalidCustody();
    }

    function _deduct(uint256 id, Custody memory c, uint256 debt) private view returns (uint256) {
        if (debt == 0) return 0;
        uint256 value = _collateralValueFXN(id, c.vault, c.principalLP);
        if (value == 0) revert InvalidSettlement();
        return debt >= value ? c.principalLP : Math.mulDiv(c.principalLP, debt, value, Math.Rounding.Ceil);
    }

    // Authoritative normalized valuation for the recorded LP principal; must be shared with lease accountant.
    // No caller-supplied price, unverified OmniSwapper ABI, or generic token transfer path.
    function _collateralValueFXN(uint256 id, IRewardVault vault, uint256 principalLP)
        internal view virtual returns (uint256);
}
