// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {FXNBoostAccountant, IFXNBoostPaymentReader} from "./FXNBoostAccountant.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {IProtocolController} from "src/interfaces/IProtocolController.sol";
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

interface IFXNBoostCancellationGauge is IFxnGauge {
    function isStakerAllowed(address owner, address staker) external view returns (bool);
    function kick(address account) external;
}

/// @notice Pool-specific FXN boost lease merchant; accountant owns lease and fee accounting.
/// @dev Abstract until the remaining native-update and settlement dependencies are integrated.
abstract contract FXNBoostShareMerchant is ReentrancyGuardTransient {
    using SafeERC20 for IERC20;
    uint256 private constant WAD = 1e18;
    uint256 private constant BPS = 10_000;
    uint256 private constant EPOCH = 1 weeks;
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
    // Nonzero only when native kick cannot complete; retain the reservation until confirmation.
    mapping(uint256 => uint64) public cancellationAfter;

    error InvalidTerms();
    error IneligibleGauge();
    error CapacityExceeded();
    error Unauthorized();

    event Configured(Config config);
    event PoolCapSet(address indexed gauge, uint16 capPlusOne);
    event Opened(uint256 indexed id, address indexed gauge, address indexed beneficiary, address customer,
        uint256 allocation, uint256 chargeable, uint256 fee, uint256 collateral, uint256 initialRent, uint64 end);
    event Paid(uint256 indexed id, uint256 amount, uint256 accrued, uint256 totalPaid);
    event CancellationPending(uint256 indexed id, uint64 afterTime);
    event Closed(uint256 indexed id);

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

    function _limit(address gauge, uint256 full, Config memory c) private view returns (uint256) {
        uint256 p = poolCapPlusOne[gauge];
        return Math.mulDiv(full, p == 0 ? c.capBps : p - 1, BPS);
    }

    /// @notice Price a new paid allocation, with the entire reservation counted whether deposited or not.
    /// @dev Draft choice: configured cap constrains combined utilization; final cap semantics remain open.
    function quote(address gauge, address beneficiary, uint256 allocation, uint8 epochs)
        public view returns (Quote memory q) {
        if (allocation == 0 || epochs < 2 || epochs > 8 || beneficiary == address(0) || beneficiary == LOCKER
            || ACCOUNTANT.leaseOf(gauge, beneficiary) != 0) revert InvalidTerms();
        address asset;
        bytes4 protocol;
        bool shutdown;
        (q.vault, asset,, protocol, shutdown) = CONTROLLER.gauge(gauge);
        IFxnGauge g = IFxnGauge(gauge);
        if (protocol != FXN_ID || q.vault == address(0) || shutdown || CONTROLLER.locker(FXN_ID) != LOCKER
            || !g.isActive() || g.stakingToken() != asset || g.getStakerVoteOwner(LOCKER) != address(0)
            || g.getStakerVoteOwner(beneficiary) == LOCKER) revert IneligibleGauge();
        Config memory c = config;
        Capacity memory s = _capacity(gauge);
        uint256 limit = _limit(gauge, s.full, c);
        if (s.used > limit || allocation > limit - s.used) revert CapacityExceeded();
        q.fee = _fee(s.used, allocation, limit, c.minFeeBps, c.maxFeeBps);
        uint256 own = Math.mulDiv(s.supply, s.boost.adjustedVeBalance(beneficiary), s.veSupply);
        q.chargeable = allocation - Math.min(allocation, own);
        uint256 minLP = Math.mulDiv(c.minLP, 10 ** uint256(IERC20Metadata(asset).decimals()), WAD, Math.Rounding.Ceil);
        q.collateral = Math.max(minLP, Math.mulDiv(allocation, c.collateralBps, BPS, Math.Rounding.Ceil));
        uint256 epoch = block.timestamp / EPOCH;
        q.end = uint64((epoch + epochs) * EPOCH);
        (q.rate, q.initialRent) = ACCOUNTANT.initialRent(gauge, q.chargeable, q.fee);
    }

    /// @notice Reserve first; custody and permission changes are atomic with the purchase.
    /// @param maxRent Maximum initial FXN payment accepted by customer.
    /// @param maxCollateral Maximum LP collateral accepted by customer.
    function buy(address gauge, address beneficiary, uint256 allocation, uint8 epochs,
        uint256 maxRent, uint256 maxCollateral) external nonReentrant returns (uint256 id) {
        Quote memory q = quote(gauge, beneficiary, allocation, epochs);
        if (q.initialRent > maxRent || q.collateral > maxCollateral) revert InvalidTerms();
        id = ACCOUNTANT.open(FXNBoostAccountant.Terms(gauge, uint64(block.timestamp), beneficiary,
            q.end, msg.sender, uint64(q.fee), allocation, q.chargeable));
        _receiveAssets(id, msg.sender, CONTROLLER.asset(gauge), q.collateral, q.initialRent);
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
        // Open leases reconcile before payment. Closed-lease top-ups use the accountant's
        // finalized outstanding balance and its future settlement implementation.
        accrued = ACCOUNTANT.beforePayment(id, amount);
        _receiveAssets(id, msg.sender, r.lpToken, 0, amount);
        totalPaid = ESCROW.bookkeeping(id).paidFXN;
        emit Paid(id, amount, accrued, totalPaid);
    }

    function excessLP(uint256 id) external view returns (uint256) {
        (FXNBoostAccountant.Lease memory l,) = ACCOUNTANT.openLease(id);
        uint256 deposited = IFxnGauge(l.terms.gauge).balanceOf(l.terms.beneficiary);
        return deposited > l.terms.allocation ? deposited - l.terms.allocation : 0;
    }

    /// @notice Initiate customer, expired or accountant-authorized forced cancellation.
    /// If native kick is unavailable, persist revocation and wait until the epoch boundary.
    function close(uint256 id) external nonReentrant {
        (FXNBoostAccountant.Lease memory l,) = ACCOUNTANT.openLease(id);
        FXNBoostAccountant.Terms memory t = l.terms;
        if (cancellationAfter[id] != 0) revert InvalidTerms();
        if (msg.sender != t.customer && block.timestamp < t.end) {
            (, uint8 reason) = ACCOUNTANT.check(id);
            if (reason == 0) revert Unauthorized();
        }
        HOLDER.cancelBoost(t.gauge, t.beneficiary);
        IFXNBoostCancellationGauge g = IFXNBoostCancellationGauge(t.gauge);
        _requireRevoked(g, t.beneficiary);
        try g.kick(t.beneficiary) {
            _finishCancellation(id, uint64(Math.min(block.timestamp, t.end)));
        } catch (bytes memory err) {
            // Only native conditional kick failures qualify for the requested delayed close.
            bytes4 selector = bytes4(err);
            if (selector != bytes4(keccak256("KickNotAllowed()"))
                && selector != bytes4(keccak256("KickNotNeeded()"))) {
                assembly ("memory-safe") { revert(add(err, 32), mload(err)) }
            }
            uint64 afterTime = uint64((block.timestamp / EPOCH + 1) * EPOCH);
            cancellationAfter[id] = afterTime;
            emit CancellationPending(id, afterTime);
        }
    }

    /// @notice Retry a pending close at/after the next epoch. Actual update proof still required:
    /// the native gauge has no automatic per-user working-balance update at the boundary.
    function confirmCancellation(uint256 id) external nonReentrant {
        uint64 afterTime = cancellationAfter[id];
        if (afterTime == 0 || block.timestamp < afterTime) revert InvalidTerms();
        (FXNBoostAccountant.Lease memory l,) = ACCOUNTANT.openLease(id);
        FXNBoostAccountant.Terms memory t = l.terms;
        _requireRevoked(IFXNBoostCancellationGauge(t.gauge), t.beneficiary);
        _requireRevocationAndCheckpoint(t.gauge, t.beneficiary);
        delete cancellationAfter[id];
        // Accountant owns the final billing policy, including failed-kick delay.
        _finishCancellation(id, uint64(Math.min(afterTime, t.end)));
    }

    /// @notice Execute accountant-approved remittance/tax/liquidation without recipient discretion.
    function remit(uint256 id) external nonReentrant {
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        FXNBoostAccountant.AssetDisposition memory a = ACCOUNTANT.assetDisposition(id);
        if (r.depositor == address(0) || a.depositor != r.depositor) revert InvalidTerms();
        ESCROW.transferLeaseAssets(id, r.depositor, r.lpToken,
            a.taxedLP - r.taxedLP + a.liquidatedLP - r.liquidatedLP,
            a.retainedFXN > r.remittedFXN ? a.retainedFXN - r.remittedFXN : 0,
            IFXNBoostEscrow.Action.Remit);
    }

    /// @notice Only the saved depositor may collect; final amounts come from accountant.
    function collect(uint256 id) external nonReentrant {
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        FXNBoostAccountant.AssetDisposition memory a = ACCOUNTANT.assetDisposition(id);
        if (r.depositor != msg.sender || a.depositor != msg.sender || !a.ready) revert Unauthorized();
        ESCROW.transferLeaseAssets(id, msg.sender, r.lpToken, a.returnLP, a.refundFXN,
            IFXNBoostEscrow.Action.Return);
        if (a.returnLP != 0) IERC20(r.lpToken).safeTransfer(msg.sender, a.returnLP);
        if (a.refundFXN != 0) FXN.safeTransfer(msg.sender, a.refundFXN);
        ACCOUNTANT.collected(id);
    }

    function _receiveAssets(uint256 id, address depositor, address lpToken, uint256 lpAmount, uint256 fxnAmount) private {
        if (lpAmount != 0) {
            IERC20(lpToken).safeTransferFrom(depositor, address(this), lpAmount);
            IERC20(lpToken).forceApprove(address(ESCROW), lpAmount);
        }
        if (fxnAmount != 0) {
            FXN.safeTransferFrom(depositor, address(this), fxnAmount);
            FXN.forceApprove(address(ESCROW), fxnAmount);
        }
        ESCROW.transferLeaseAssets(id, depositor, lpToken, lpAmount, fxnAmount, IFXNBoostEscrow.Action.Receive);
        if (lpAmount != 0) IERC20(lpToken).forceApprove(address(ESCROW), 0);
        if (fxnAmount != 0) FXN.forceApprove(address(ESCROW), 0);
    }

    function _requireRevoked(IFXNBoostCancellationGauge gauge, address beneficiary) private view {
        if (gauge.isStakerAllowed(LOCKER, beneficiary) || gauge.getStakerVoteOwner(beneficiary) == LOCKER)
            revert InvalidTerms();
    }

    function _finishCancellation(uint256 id, uint64 billThrough) private {
        ACCOUNTANT.finalizeCancellation(id, billThrough, config.refundBps);
        emit Closed(id);
    }

    /// @dev Average piecewise-linear fee using trapezoids across each traversed segment.
    function _fee(uint256 used, uint256 allocation, uint256 limit, uint256 lo, uint256 hi)
        private pure returns (uint256) {
        uint256 a = Math.mulDiv(used, WAD, limit);
        uint256 b = Math.mulDiv(used + allocation, WAD, limit);
        uint256 start = a;
        uint256 area;
        if (a < 0.2e18 && b > 0.2e18) {
            area = (0.2e18 - a) * (_curve(a) + 0.3e18);
            a = 0.2e18;
        }
        if (a < 0.85e18 && b > 0.85e18) {
            area += (0.85e18 - a) * (_curve(a) + 0.8e18);
            a = 0.85e18;
        }
        area += (b - a) * (_curve(a) + _curve(b));
        uint256 average = b == start ? _curve(start) : area / (2 * (b - start));
        return lo * 1e14 + Math.mulDiv((hi - lo) * 1e14, average, WAD);
    }

    function _curve(uint256 u) private pure returns (uint256) {
        if (u <= 0.2e18) return u * 3 / 2;
        if (u <= 0.85e18) return 0.3e18 + (u - 0.2e18) * 10 / 13;
        return 0.8e18 + (u - 0.85e18) * 4 / 3;
    }

    // Actual native update evidence is required on the delayed path, not time alone.
    function _requireRevocationAndCheckpoint(address gauge, address beneficiary) internal virtual;
}
