// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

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

/// @dev Proposed escrow ingress interface. Escrow pulls directly from payer and owns vault shares.
///      Settlement and independently enforced release conditions are deliberately not finalized in v1.
interface IFXNBoostEscrow {
    function open(uint256 id, address payer, address vault, uint256 collateralLP, uint256 rentFXN) external;
    function pay(uint256 id, address payer, uint256 rentFXN) external;
    function paidFXN(uint256 id) external view returns (uint256);
}

/// @notice First development increment: pool-specific FXN boost lease merchant.
/// @dev ABSTRACT: cannot deploy until rate observations, revocation/checkpoint proof and
///      settlement are implemented. No token custody, production base edits or deployment.
abstract contract FXNBoostShareMerchant is ReentrancyGuardTransient {
    uint256 private constant WAD = 1e18;
    uint256 private constant BPS = 10_000;
    uint256 private constant EPOCH = 1 weeks;
    bytes4 private constant FXN_ID = bytes4(keccak256("FXN"));

    IProtocolController public immutable CONTROLLER;
    IBalanceProvider public immutable VE;
    address public immutable LOCKER;
    IFXNBoostHolderCommands public immutable HOLDER;
    IFXNBoostEscrow public immutable ESCROW;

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

    struct Lease {
        address gauge;
        uint64 start;
        address beneficiary;
        uint64 end;
        address customer;
        uint64 fee; // WAD fraction, bounded by the 80% maximum fee
        uint256 allocation;
        uint256 chargeable;
        uint256 index;
    }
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
    uint256 public lastId;
    mapping(uint256 => Lease) public leases;
    mapping(address => mapping(address => uint256)) public leaseOf;
    mapping(address => uint256[]) private active;
    // +1 distinguishes an established zero rate from an unobserved epoch.
    mapping(uint256 => mapping(uint256 => uint256)) public epochRatePlusOne;

    error InvalidTerms();
    error IneligibleGauge();
    error CapacityExceeded();
    error Unauthorized();

    event Configured(Config config);
    event PoolCapSet(address indexed gauge, uint16 capPlusOne);
    event Opened(uint256 indexed id, address indexed gauge, address indexed beneficiary, address customer,
        uint256 allocation, uint256 chargeable, uint256 fee, uint256 collateral, uint256 initialRent, uint64 end);
    event Paid(uint256 indexed id, uint256 amount, uint256 accrued, uint256 totalPaid);
    event Closed(uint256 indexed id, uint256 accrued);

    constructor(IProtocolController controller, IBalanceProvider ve, address locker,
        IFXNBoostHolderCommands holder, IFXNBoostEscrow escrow, uint16 refundBps) {
        if (address(controller) == address(0) || address(ve) == address(0) || locker == address(0)
            || address(holder) == address(0) || address(escrow) == address(0)) revert InvalidTerms();
        CONTROLLER = controller;
        VE = ve;
        LOCKER = locker;
        HOLDER = holder;
        ESCROW = escrow;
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
    function reservedUnused(address gauge) public view returns (uint256 unused) {
        IFxnGauge g = IFxnGauge(gauge);
        uint256[] storage ids = active[gauge];
        for (uint256 i; i < ids.length; ++i) {
            Lease storage l = leases[ids[i]];
            uint256 used = g.getStakerVoteOwner(l.beneficiary) == LOCKER ? g.balanceOf(l.beneficiary) : 0;
            if (l.allocation > used) unused += l.allocation - used;
        }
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
            || leaseOf[gauge][beneficiary] != 0) revert InvalidTerms();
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
        q.rate = _observeRate(gauge, epoch);
        q.initialRent = _rent(q.chargeable, q.rate, (epoch + 1) * EPOCH - block.timestamp, q.fee)
            + _rent(q.chargeable, q.rate, EPOCH, q.fee);
    }

    /// @notice Reserve first; custody and permission changes are atomic with the purchase.
    /// @param maxRent Maximum initial FXN payment accepted by customer.
    /// @param maxCollateral Maximum LP collateral accepted by customer.
    function buy(address gauge, address beneficiary, uint256 allocation, uint8 epochs,
        uint256 maxRent, uint256 maxCollateral) external nonReentrant returns (uint256 id) {
        Quote memory q = quote(gauge, beneficiary, allocation, epochs);
        if (q.initialRent > maxRent || q.collateral > maxCollateral) revert InvalidTerms();
        id = ++lastId;
        leases[id] = Lease(gauge, uint64(block.timestamp), beneficiary, q.end, msg.sender,
            uint64(q.fee), allocation, q.chargeable, active[gauge].length);
        active[gauge].push(id);
        leaseOf[gauge][beneficiary] = id;
        epochRatePlusOne[id][block.timestamp / EPOCH] = q.rate + 1;
        ESCROW.open(id, msg.sender, q.vault, q.collateral, q.initialRent);
        // Escrow's collateral deposit can increase both gauge supply and holder utilization.
        (uint256 full, uint256 used) = capacity(gauge);
        if (used > _limit(gauge, full, config)) revert CapacityExceeded();
        HOLDER.shareBoost(gauge, beneficiary);
        emit Opened(id, gauge, beneficiary, msg.sender, allocation, q.chargeable, q.fee,
            q.collateral, q.initialRent, q.end);
    }

    /// @notice Lock elapsed epoch rates once, then forward additional FXN directly to escrow.
    function pay(uint256 id, uint256 amount) external nonReentrant returns (uint256 accrued, uint256 totalPaid) {
        Lease memory l = leases[id];
        if (l.customer != msg.sender || amount == 0) revert InvalidTerms();
        accrued = _reconcile(id, l);
        ESCROW.pay(id, msg.sender, amount);
        totalPaid = ESCROW.paidFXN(id);
        emit Paid(id, amount, accrued, totalPaid);
    }

    /// @notice Current excess LP; the duration/charging policy is not decided in v1.
    function excessLP(uint256 id) external view returns (uint256) {
        Lease storage l = leases[id];
        if (l.customer == address(0)) revert InvalidTerms();
        uint256 deposited = IFxnGauge(l.gauge).balanceOf(l.beneficiary);
        return deposited > l.allocation ? deposited - l.allocation : 0;
    }

    /// @notice Customer cancellation or permissionless expiry settlement.
    /// @dev Release is impossible until the concrete checkpoint and settlement hooks are supplied.
    function close(uint256 id) external nonReentrant {
        Lease memory l = leases[id];
        if (l.customer == address(0) || (msg.sender != l.customer && block.timestamp < l.end)) revert Unauthorized();
        uint256 accrued = _reconcile(id, l);
        HOLDER.cancelBoost(l.gauge, l.beneficiary);
        _requireRevocationAndCheckpoint(l.gauge, l.beneficiary);
        _settleEscrow(id, l, accrued, config.refundBps);
        uint256[] storage ids = active[l.gauge];
        uint256 last = ids[ids.length - 1];
        if (last != id) {
            ids[l.index] = last;
            leases[last].index = l.index;
        }
        ids.pop();
        delete leaseOf[l.gauge][l.beneficiary];
        delete leases[id];
        emit Closed(id, accrued);
    }

    /// @dev Each lease has at most eight initial epochs; only elapsed seconds are billed.
    function _reconcile(uint256 id, Lease memory l) private returns (uint256 accrued) {
        uint256 until = Math.min(block.timestamp, l.end);
        for (uint256 t = l.start; t < until;) {
            uint256 e = t / EPOCH;
            uint256 stop = Math.min((e + 1) * EPOCH, until);
            uint256 stored = epochRatePlusOne[id][e];
            if (stored == 0) {
                stored = _observeRate(l.gauge, e) + 1;
                epochRatePlusOne[id][e] = stored;
            }
            accrued += _rent(l.chargeable, stored - 1, stop - t, l.fee);
            t = stop;
        }
    }

    /// @dev rate = FXN smallest units per second per raw LP unit, scaled by WAD.
    ///      Fee is a WAD fraction; only 60% of the 2.5x reward baseline is incremental.
    function _rent(uint256 allocation, uint256 rate, uint256 seconds_, uint256 fee) private pure returns (uint256) {
        return Math.mulDiv(Math.mulDiv(allocation, rate * seconds_, WAD), fee * 3, 5 * WAD);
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

    // These unresolved dependencies make this first increment deliberately abstract.
    // Current epoch: observed now. Past epoch: authenticated midpoint observation.
    function _observeRate(address gauge, uint256 epoch) internal view virtual returns (uint256);
    // Must establish revoked permission AND successful required working-balance update.
    function _requireRevocationAndCheckpoint(address gauge, address beneficiary) internal virtual;
    // Reconcile actual ESCROW.paidFXN(id), collateral, excess obligations and refunds.
    // Final escrow must independently enforce release conditions and send only to the entitled customer.
    function _settleEscrow(uint256 id, Lease memory lease, uint256 accrued, uint16 refundBps) internal virtual;
}
