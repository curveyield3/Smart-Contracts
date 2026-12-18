// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {FXNBoostAccountant, IFXNBoostPaymentReader, IFXNBoostSnapshotGauge} from "./FXNBoostAccountant.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {IProtocolController} from "src/interfaces/IProtocolController.sol";
import {IRewardVault} from "src/interfaces/IRewardVault.sol";
import {IBalanceProvider} from "src/interfaces/IBalanceProvider.sol";
import {IFxnGauge, IFxnVeProxy} from "src/interfaces/IFxn.sol";

/// @dev Proposed new interface, not an ABI of an existing deployment. Commands must execute as LOCKER.
interface IFXNBoostHolderCommands {
    function shareBoost(address gauge, address beneficiary) external;
    function cancelBoost(address gauge, address beneficiary) external;
}

/// @dev Merchant forwards exact assets to/from escrow; disposition comes from accountant.
interface IFXNBoostEscrow is IFXNBoostPaymentReader {
    enum Action { Receive, Remit, Return }
    function transferLeaseAssets(uint256 id, address depositor, address lpToken,
        uint256 lpAmount, uint256 fxnAmount, Action action) external;
}

/// @notice Pool-specific FXN boost lease merchant; accountant owns lease and fee accounting.
/// @dev Economic and checkpoint authority is the linked accountant; no persistent lease ledger.
contract FXNBoostShareMerchant is ReentrancyGuardTransient {
    using SafeERC20 for IERC20;
    uint256 private constant WAD = 1e18;
    uint256 private constant BPS = 10_000;
    bytes4 private constant FXN_ID = bytes4(keccak256("FXN"));

    IProtocolController public immutable CONTROLLER;
    IBalanceProvider public immutable VE;
    address public immutable LOCKER;
    IFXNBoostHolderCommands public immutable HOLDER;
    IFXNBoostEscrow public immutable ESCROW;
    FXNBoostAccountant public immutable ACCOUNTANT;
    IERC20 public immutable FXN;

    // All percentages in bps; minimum LP expressed in 18-decimal whole-token units.
    struct Config {
        uint128 minLP;
        uint16 collateralBps;
        uint16 minFeeBps;
        uint16 maxFeeBps;
        uint16 capBps;
        uint16 refundBps;
    }
    Config public config;
    // 0 = inherit, otherwise actual cap + 1, including an explicit zero cap.
    mapping(address => uint16) public poolCapPlusOne;

    struct Credit { uint256 lp; uint256 fxn; }

    struct Capacity {
        IFxnVeProxy boost;
        uint256 supply;
        uint256 veSupply;
        uint256 full;
        uint256 used;
    }
    struct Quote {
        address vault;
        uint256 collateral;
        uint256 chargeable;
        uint256 fee;
        uint256 rate;
        uint256 initialRent;
        uint64 end;
    }

    error InvalidTerms();
    error IneligibleGauge();
    error CapacityExceeded();
    error Unauthorized();

    event Configured(Config config);
    event PoolCapSet(address indexed gauge, uint16 capPlusOne);
    event Opened(uint256 indexed id, address indexed gauge, address indexed beneficiary, address customer,
        uint256 allocation, uint256 chargeable, uint256 fee, uint256 collateral, uint256 initialRent, uint64 end);
    event Paid(uint256 indexed id, uint256 amount, uint256 accrued, uint256 totalPaid);
    event Closed(uint256 indexed id);
    event Renewed(uint256 indexed oldId, uint256 indexed newId, uint256 refundedLP, uint256 refundedFXN);

    constructor(IProtocolController controller, IBalanceProvider ve, address locker,
        IFXNBoostHolderCommands holder, IFXNBoostEscrow escrow, FXNBoostAccountant accountant, IERC20 fxn,
        uint16 refundBps) {
        if (address(controller) == address(0) || address(ve) == address(0) || locker == address(0)
            || address(holder) == address(0) || address(escrow) == address(0)
            || address(accountant) == address(0) || address(fxn) == address(0)) revert InvalidTerms();
        CONTROLLER = controller;
        VE = ve;
        LOCKER = locker;
        HOLDER = holder;
        ESCROW = escrow;
        ACCOUNTANT = accountant;
        FXN = fxn;
        // Refund has no specified default: required explicit deployment input.
        _configure(Config(3e18, 100, 2000, 5000, 10000, refundBps));
    }

    modifier onlyAllowed() {
        if (!CONTROLLER.allowed(address(this), msg.sender, msg.sig)) revert Unauthorized();
        _;
    }

    function configure(Config calldata next) external onlyAllowed { _configure(next); }

    function _configure(Config memory c) private {
        if (c.collateralBps < 10 || c.collateralBps > 500 || c.minFeeBps < 500 || c.minFeeBps > 5000
            || c.maxFeeBps < 2000 || c.maxFeeBps > 8000 || c.minFeeBps >= c.maxFeeBps
            || c.capBps > BPS || c.refundBps < 7000 || c.refundBps > BPS) revert InvalidTerms();
        config = c;
        emit Configured(c);
    }

    function setPoolCap(address gauge, uint16 capPlusOne) external onlyAllowed {
        if (capPlusOne > BPS + 1) revert InvalidTerms();
        poolCapPlusOne[gauge] = capPlusOne;
        emit PoolCapSet(gauge, capPlusOne);
    }

    /// @notice The extra LP amount the allocator must treat as already committed.
    /// @dev Actual shared balances are already counted by the native gauge. Unaccepted leases
    ///      reserve their full allocation. Expired but not successfully closed leases stay reserved.
    function reservedUnused(address gauge) public view returns (uint256) {
        return ACCOUNTANT.reservedUnused(gauge);
    }

    function configurePool(address gauge, FXNBoostAccountant.Pool calldata pool) external onlyAllowed {
        ACCOUNTANT.configurePool(gauge, pool);
    }

    /// @notice Fixed-current-state capacity, actual usage and the extra contractual reservation.
    function capacity(address gauge) public view returns (uint256 full, uint256 used) {
        Capacity memory s = _capacity(gauge);
        return (s.full, s.used);
    }

    function _capacity(address gauge) private view returns (Capacity memory s) {
        IFxnGauge g = IFxnGauge(gauge);
        s.supply = g.totalSupply();
        s.veSupply = VE.totalSupply();
        s.boost = IFxnVeProxy(g.veProxy());
        if (s.veSupply != 0) s.full = Math.mulDiv(s.supply, s.boost.adjustedVeBalance(LOCKER), s.veSupply);
        s.used = g.balanceOf(LOCKER) + g.sharedBalanceOf(LOCKER) + reservedUnused(gauge);
    }

    /// @notice Absolute locker vault allocation consistent with already sold capacity.
    /// @dev Use observed native supply, never assume a prospective transfer will increase gauge supply.
    function allocatorLockerLimit(address gauge) external view returns (uint256) {
        (address lpPool,,) = ACCOUNTANT.pools(gauge);
        if (lpPool == address(0)) return type(uint256).max;
        Capacity memory s = _capacity(gauge);
        uint256 usedOutsideVault = s.used - IFxnGauge(gauge).balanceOf(LOCKER);
        uint256 limit = _limit(gauge, s.full, config);
        return limit > usedOutsideVault ? limit - usedOutsideVault : 0;
    }

    function _limit(address gauge, uint256 full, Config memory c) private view returns (uint256) {
        uint256 p = poolCapPlusOne[gauge];
        return Math.mulDiv(full, p == 0 ? c.capBps : p - 1, BPS);
    }

    /// @notice Preview a new paid allocation using the accountant's actual opening calculation.
    function quote(address gauge, address beneficiary, uint256 allocation, uint8 epochs)
        public view returns (Quote memory q) {
        (FXNBoostAccountant.Pricing memory p, address vault,) = _pricing(gauge, beneficiary, allocation, epochs);
        FXNBoostAccountant.Price memory price = ACCOUNTANT.quoteLease(p);
        q = Quote(vault, price.collateral, price.chargeable, price.fee, price.rate, price.initialRent, price.end);
    }

    function _pricing(address gauge, address beneficiary, uint256 allocation, uint8 epochs)
        private view returns (FXNBoostAccountant.Pricing memory p, address vault, address asset) {
        if (allocation == 0 || epochs < 2 || epochs > 8 || beneficiary == address(0) || beneficiary == LOCKER
            || ACCOUNTANT.leaseOf(gauge, beneficiary) != 0) revert InvalidTerms();
        (vault, asset) = _eligibleGauge(gauge);
        if (IFxnGauge(gauge).getStakerVoteOwner(beneficiary) == LOCKER) revert IneligibleGauge();
        Config memory c = config;
        Capacity memory s = _capacity(gauge);
        p.gauge = gauge;
        p.beneficiary = beneficiary;
        p.epochs = epochs;
        p.allocation = allocation;
        p.collateralBps = c.collateralBps;
        p.minFeeBps = c.minFeeBps;
        p.maxFeeBps = c.maxFeeBps;
        p.used = s.used;
        p.limit = _limit(gauge, s.full, c);
        if (p.used > p.limit || allocation > p.limit - p.used) revert CapacityExceeded();
        p.supply = s.supply;
        p.veSupply = s.veSupply;
        p.beneficiaryVe = s.boost.adjustedVeBalance(beneficiary);
        p.minLP = Math.mulDiv(c.minLP, 10 ** uint256(IERC20Metadata(asset).decimals()), WAD, Math.Rounding.Ceil);
    }

    function _eligibleGauge(address gauge) private view returns (address vault, address asset) {
        bytes4 protocol;
        bool shutdown;
        (vault, asset,, protocol, shutdown) = CONTROLLER.gauge(gauge);
        IFxnGauge g = IFxnGauge(gauge);
        if (protocol != FXN_ID || vault == address(0) || shutdown || CONTROLLER.locker(FXN_ID) != LOCKER
            || !g.isActive() || g.stakingToken() != asset || g.getStakerVoteOwner(LOCKER) != address(0))
            revert IneligibleGauge();
    }

    function _extension(uint256 id, uint64 end) private view returns (FXNBoostAccountant.Extension memory x) {
        FXNBoostAccountant.Terms memory t = ACCOUNTANT.leaseTerms(id);
        if (t.customer == address(0)) revert InvalidTerms();
        _eligibleGauge(t.gauge);
        if (!IFXNBoostSnapshotGauge(t.gauge).isStakerAllowed(LOCKER, t.beneficiary)) revert IneligibleGauge();
        Config memory c = config;
        (uint256 full, uint256 used) = capacity(t.gauge);
        x = FXNBoostAccountant.Extension(end, c.minFeeBps, c.maxFeeBps, used, _limit(t.gauge, full, c));
    }

    /// @notice Preview the prospective fee and currently accrued rent balance; no prepayment is forced.
    function quoteExtension(uint256 id, uint64 end) external view returns (uint256 fee, uint256 due, uint256 credit) {
        return ACCOUNTANT.quoteExtension(id, _extension(id, end));
    }

    function extendLease(uint256 id, uint64 end, uint256 maxFee) external nonReentrant returns (uint256 fee) {
        if (ACCOUNTANT.leaseTerms(id).customer != msg.sender) revert Unauthorized();
        return ACCOUNTANT.extendLease(id, msg.sender, _extension(id, end), maxFee);
    }

    /// @notice One atomic purchase: accountant prices/reserves, escrow holds assets, holder shares boost.
    function openLease(address gauge, address beneficiary, uint256 allocation, uint8 epochs,
        uint256 maxRent, uint256 maxCollateral) external nonReentrant returns (uint256 id) {
        return _openLease(gauge, beneficiary, allocation, epochs, maxRent, maxCollateral, Credit(0, 0));
    }

    /// @notice Settle an expired lease and reuse actual returned FXN in a fresh lease for the same gauge and beneficiary.
    /// @dev LP reuse is optional; either leg failing reverts the entire rotation.
    function renewLease(uint256 oldId, uint256 allocation, uint8 epochs, uint256 maxRent,
        uint256 maxCollateral, bool reuseLP) external nonReentrant returns (uint256 newId) {
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(oldId);
        if (r.depositor != msg.sender) revert Unauthorized();
        address gauge = IRewardVault(r.vault).gauge();
        if (IFxnGauge(gauge).stakingToken() != r.lpToken) revert InvalidTerms();
        address beneficiary = ACCOUNTANT.renewalBeneficiary(oldId);
        FXNBoostAccountant.AssetDisposition memory a;
        if (beneficiary == address(0)) {
            FXNBoostAccountant.Terms memory t = ACCOUNTANT.leaseTerms(oldId);
            if (block.timestamp < t.end || t.gauge != gauge) revert InvalidTerms();
            beneficiary = t.beneficiary;
            (a,) = _finalize(oldId, msg.sender, t);
            emit Closed(oldId);
        } else {
            a = ACCOUNTANT.assetDisposition(oldId);
        }
        _takeReturned(oldId, r, a);
        ACCOUNTANT.collected(oldId);
        Credit memory credit = Credit(reuseLP ? a.returnLP : 0, a.refundFXN);
        if (!reuseLP && a.returnLP != 0) IERC20(r.lpToken).safeTransfer(msg.sender, a.returnLP);
        newId = _openLease(gauge, beneficiary, allocation, epochs, maxRent, maxCollateral, credit);
        emit Renewed(oldId, newId, a.returnLP, a.refundFXN);
    }

    function _openLease(address gauge, address beneficiary, uint256 allocation, uint8 epochs,
        uint256 maxRent, uint256 maxCollateral, Credit memory credit) private returns (uint256 id) {
        (FXNBoostAccountant.Pricing memory p,, address asset) = _pricing(gauge, beneficiary, allocation, epochs);
        FXNBoostAccountant.Price memory q;
        (id, q) = ACCOUNTANT.open(msg.sender, p);
        if (q.initialRent > maxRent || q.collateral > maxCollateral) revert InvalidTerms();
        _fundAssets(id, msg.sender, asset, q.collateral, q.initialRent, credit);
        if (credit.lp > q.collateral) IERC20(asset).safeTransfer(msg.sender, credit.lp - q.collateral);
        if (credit.fxn > q.initialRent) FXN.safeTransfer(msg.sender, credit.fxn - q.initialRent);
        // Escrow's collateral deposit can increase both gauge supply and holder utilization.
        (uint256 full, uint256 used) = capacity(gauge);
        if (used > _limit(gauge, full, config)) revert CapacityExceeded();
        HOLDER.shareBoost(gauge, beneficiary);
        emit Opened(id, gauge, beneficiary, msg.sender, allocation, q.chargeable, q.fee,
            q.collateral, q.initialRent, q.end);
    }

    /// @notice Additional rent from the recorded depositor, through merchant to escrow.
    function pay(uint256 id, uint256 amount) external nonReentrant returns (uint256 accrued, uint256 totalPaid) {
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        if (r.depositor != msg.sender || amount == 0) revert InvalidTerms();
        // Open leases reconcile before payment; closed top-ups cannot exceed the final debt.
        accrued = ACCOUNTANT.beforePayment(id, amount);
        _receiveAssets(id, msg.sender, r.lpToken, 0, amount);
        totalPaid = r.paidFXN + amount; // Escrow enforces exact receipt; no repeated storage read.
        emit Paid(id, amount, accrued, totalPaid);
    }

    function excessLP(uint256 id) external view returns (uint256) {
        FXNBoostAccountant.Terms memory t = ACCOUNTANT.leaseTerms(id);
        uint256 deposited = IFxnGauge(t.gauge).balanceOf(t.beneficiary);
        return deposited > t.allocation ? deposited - t.allocation : 0;
    }

    /// @notice Owner cancels and collects atomically. Expiry/compliance callers finalize for later owner collection.
    function closeLease(uint256 id) external nonReentrant {
        _close(id, msg.sender);
    }

    /// @notice Authorized compliance check; keep deductions, acknowledgement and close atomic.
    function checkLease(uint256 id) external onlyAllowed nonReentrant {
        (, uint8 reason, uint256 taxDelta) = ACCOUNTANT.check(id);
        if (reason != 0) {
            _close(id, msg.sender);
        } else if (taxDelta != 0) {
            IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
            _remit(id, r, ACCOUNTANT.assetDisposition(id));
            ACCOUNTANT.confirmExcess(id);
        }
    }

    function _close(uint256 id, address requester) private {
        FXNBoostAccountant.Terms memory t = ACCOUNTANT.leaseTerms(id);
        (FXNBoostAccountant.AssetDisposition memory a, IFXNBoostPaymentReader.DepositRecord memory r) =
            _finalize(id, requester, t);
        if (requester == t.customer) _collect(id, r, a);
        else if (a.liquidatedLP > r.liquidatedLP) _remit(id, r, a);
        emit Closed(id);
    }

    function _finalize(uint256 id, address requester, FXNBoostAccountant.Terms memory t)
        private returns (FXNBoostAccountant.AssetDisposition memory a, IFXNBoostPaymentReader.DepositRecord memory r) {
        // Accountant checks nonowner expiry/forced-cancellation authority. Any failure rolls back revocation.
        HOLDER.cancelBoost(t.gauge, t.beneficiary);
        (a, r) = ACCOUNTANT.closeLease(id, requester, config.refundBps);
    }

    /// @notice Execute accountant-approved remittance without recipient discretion.
    function remit(uint256 id) external nonReentrant {
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        FXNBoostAccountant.AssetDisposition memory a = ACCOUNTANT.assetDisposition(id);
        _remit(id, r, a);
    }

    function _remit(uint256 id, IFXNBoostPaymentReader.DepositRecord memory r,
        FXNBoostAccountant.AssetDisposition memory a) private {
        if (r.depositor == address(0) || a.depositor != r.depositor) revert InvalidTerms();
        ESCROW.transferLeaseAssets(id, r.depositor, r.lpToken,
            a.taxedLP - r.taxedLP + a.liquidatedLP - r.liquidatedLP,
            a.retainedFXN > r.remittedFXN ? a.retainedFXN - r.remittedFXN : 0,
            IFXNBoostEscrow.Action.Remit);
    }

    /// @notice Later collection for an already-finalized expiry or keeper cancellation.
    function collect(uint256 id) external nonReentrant {
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        FXNBoostAccountant.AssetDisposition memory a = ACCOUNTANT.assetDisposition(id);
        _collect(id, r, a);
    }

    function _collect(uint256 id, IFXNBoostPaymentReader.DepositRecord memory r,
        FXNBoostAccountant.AssetDisposition memory a) private {
        _takeReturned(id, r, a);
        if (a.returnLP != 0) IERC20(r.lpToken).safeTransfer(msg.sender, a.returnLP);
        if (a.refundFXN != 0) FXN.safeTransfer(msg.sender, a.refundFXN);
        ACCOUNTANT.collected(id);
    }

    function _takeReturned(uint256 id, IFXNBoostPaymentReader.DepositRecord memory r,
        FXNBoostAccountant.AssetDisposition memory a) private {
        if (r.depositor != msg.sender || a.depositor != msg.sender || !a.ready) revert Unauthorized();
        ESCROW.transferLeaseAssets(id, msg.sender, r.lpToken, a.returnLP, a.refundFXN,
            IFXNBoostEscrow.Action.Return);
    }

    function _receiveAssets(uint256 id, address depositor, address lpToken, uint256 lpAmount, uint256 fxnAmount) private {
        _fundAssets(id, depositor, lpToken, lpAmount, fxnAmount, Credit(0, 0));
    }

    function _fundAssets(uint256 id, address depositor, address lpToken, uint256 lpAmount, uint256 fxnAmount,
        Credit memory credit) private {
        if (lpAmount != 0) {
            if (lpAmount > credit.lp) IERC20(lpToken).safeTransferFrom(depositor, address(this), lpAmount - credit.lp);
            IERC20(lpToken).forceApprove(address(ESCROW), lpAmount);
        }
        if (fxnAmount != 0) {
            if (fxnAmount > credit.fxn) FXN.safeTransferFrom(depositor, address(this), fxnAmount - credit.fxn);
            FXN.forceApprove(address(ESCROW), fxnAmount);
        }
        ESCROW.transferLeaseAssets(id, depositor, lpToken, lpAmount, fxnAmount, IFXNBoostEscrow.Action.Receive);
        if (lpAmount != 0) IERC20(lpToken).forceApprove(address(ESCROW), 0);
        if (fxnAmount != 0) FXN.forceApprove(address(ESCROW), 0);
    }

}
