// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IFxnGauge, IFxnVeProxy} from "src/interfaces/IFxn.sol";
import {IBalanceProvider} from "src/interfaces/IBalanceProvider.sol";

// Native getters verified against the deployed SharedLiquidityGauge implementation.
interface IFXNBoostSnapshotGauge is IFxnGauge {
    function ve() external view returns (address);
    function workingBalanceOf(address account) external view returns (uint256);
    function isStakerAllowed(address owner, address staker) external view returns (bool);
    function kick(address account) external;
    function minter() external view returns (address);
}

// Verified native FXN minter. mint_for checkpoints and mints to the beneficiary.
interface IFXNBoostMinter {
    function allowed_to_mint_for(address caller, address beneficiary) external view returns (bool);
    function mint_for(address gauge, address beneficiary) external;
}

// Verified Ethereum Curve pool and CurveYield OmniRouter read interfaces.
interface IFXNBoostValuationPool {
    function get_virtual_price() external view returns (uint256);
    function calc_withdraw_one_coin(uint256 amount, int128 index) external view returns (uint256);
    function calc_withdraw_one_coin(uint256 amount, uint256 index) external view returns (uint256);
}

interface IFXNBoostPriceOracle {
    function price_oracle(address tokenIn, address tokenOut) external view returns (uint256);
}

/// @dev Escrow owns token-unit receipts; accountant owns every financial calculation.
interface IFXNBoostPaymentReader {
    struct DepositRecord {
        address depositor;
        address lpToken;
        address gauge;
        uint256 depositedLP;
        uint256 paidFXN;
        uint256 remittedFXN;
        uint256 taxedLP;
        uint256 liquidatedLP;
    }
    function bookkeeping(uint256 id) external view returns (DepositRecord memory);
}

/// @notice Lease economics and native checkpoint confirmation. No token custody or boost-grant authority.
/// @dev The immutable verifier must authenticate epoch-opening data before calling recordRates.
/// Sampled excess accounting uses observed balances, not a reconstruction of continuous exposure.
contract FXNBoostAccountant {
    uint256 private constant WAD = 1e18;
    uint256 private constant WEEK = 1 weeks;
    uint256 private constant HISTORY = 16;
    address private constant FXN = 0x365AccFCa291e7D3914637ABf1F7635dB165Bb09;
    address private constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    IFXNBoostPriceOracle private constant ORACLE = IFXNBoostPriceOracle(0xA4a533025feF8d3446e7cB8A434824e1EE865b00);
    address public immutable MERCHANT;
    address public immutable VERIFIER;
    address public immutable LOCKER;
    IFXNBoostPaymentReader public immutable ESCROW;

    // A tagged rate occupies 128 bits: epoch+1 in the upper 32, WAD-scaled rate in the lower 96.
    // Solidity packs two entries per slot. Zero rate is valid; zero tag denotes an empty entry.
    struct History {
        uint128[16] rates;
        uint32 latestPlusOne;
    }
    mapping(address => History) private histories;
    // Pool metadata is shared by every lease in the same gauge, not duplicated per customer.
    struct Pool {
        address lpPool;
        uint8 kind; // 1 = stablecoin LP, 2 = FXN signed index, 3 = FXN unsigned index
        uint8 fxnIndex;
    }
    mapping(address => Pool) public pools;
    // Counts leases whose next unaccounted time lies in this epoch. Zero counts are deleted.
    mapping(address => mapping(uint256 => uint256)) private pending;

    // Transaction-local inputs from the merchant's eligible-gauge capacity check and config.
    struct Pricing {
        address gauge;
        address beneficiary;
        uint8 epochs;
        uint16 collateralBps;
        uint16 minFeeBps;
        uint16 maxFeeBps;
        uint256 allocation;
        uint256 used;
        uint256 limit;
        uint256 supply;
        uint256 veSupply;
        uint256 beneficiaryVe;
        uint256 minLP;
    }
    struct Price {
        uint256 collateral;
        uint256 chargeable;
        uint256 fee;
        uint256 rate;
        uint256 initialRent;
        uint64 end;
    }
    struct Terms {
        address gauge;
        uint64 start;
        address beneficiary;
        uint64 end;
        address customer;
        uint64 fee;
        uint256 allocation;
        uint256 chargeable;
    }
    struct Lease {
        Terms terms;
        uint64 through;
        uint64 observedAt;
        uint64 preleaseWorkingBalanceRate; // WAD fraction; zero if no initial LP.
        uint64 excessSegmentStart;
        uint256 deposited;
        uint256 rent;
        uint256 excess;
        uint256 index;
        uint256 preleaseDepositTotal;
        uint256 preleaseVeFXN; // Raw native voting-escrow balance, not adjusted/delegated.
    }
    struct Settlement {
        address customer;
        uint8 reason; // 0 ordinary expiry, 1 overdue, 2 excess-use forfeiture
        uint256 rent; // Final FXN obligation, including any nonrefundable early-close fee.
        uint256 excess; // Unpaid excess-use liability at close, in FXN.
        uint256 collateralValue; // Closing value of remaining principal; only needed for ordinary debt deductions.
    }
    /// @dev Cumulative authorized asset disposition, not a second receipt ledger.
    /// Before collection, retainedFXN covers only finalized prior epochs; upon settlement
    /// it includes all nonrefundable FXN. Tax and liquidation amounts are raw LP units.
    struct AssetDisposition {
        address depositor;
        bool ready;
        uint256 retainedFXN;
        uint256 refundFXN;
        uint256 returnLP;
        uint256 taxedLP;
        uint256 liquidatedLP;
    }
    // Nominal rent attributed to the remaining duration of a particular prepaid epoch.
    // Not a receipt ledger: actual paid FXN is always read from escrow.
    struct Prepayment {
        uint192 amount;
        uint64 from;
    }
    mapping(uint256 => Lease) private leases;
    struct Reprice { uint64 from; uint256 priorEpochRent; }
    mapping(uint256 => Reprice) private reprices;
    mapping(uint256 => address) public renewalBeneficiary;

    struct Extension {
        uint64 end;
        uint16 minFeeBps;
        uint16 maxFeeBps;
        uint256 used;
        uint256 limit;
    }
    event Extended(uint256 indexed id, uint64 from, uint64 end, uint256 fee);
    mapping(uint256 => Settlement) private settlements;
    mapping(address => mapping(address => uint256)) public leaseOf;
    mapping(address => uint256[]) private active;
    mapping(address => uint256) public reserved;
    uint256 public lastId;
    mapping(uint256 => mapping(uint256 => Prepayment)) private prepayments;

    // Atomic check → escrow remittance → confirmation. No persistent duplicate custody state.
    uint256 private transient settlementLease;
    uint256 private transient settlementTaxed;
    uint256 private transient settlementCredit;

    error Unauthorized();
    error InvalidTerms();
    error MissingRate(address gauge, uint256 epoch);
    error RateSequence();
    error RateInUse(address gauge, uint256 epoch);
    error IncompleteAccounting();
    error BoostNotCleared();

    event PoolConfigured(address indexed gauge, address lpPool, uint8 kind, uint8 fxnIndex);
    event RateRecorded(address indexed gauge, uint256 indexed epoch, uint96 rate);
    event Opened(uint256 indexed id, address indexed gauge, address indexed beneficiary, uint256 allocation);
    event Reconciled(uint256 indexed id, uint64 through, uint256 rent, uint256 excess);
    event Observed(uint256 indexed id, uint256 deposited, uint8 liquidationReason);
    event ExcessAccrued(uint256 indexed id, uint64 from, uint64 through, uint256 sampledLP, uint256 chargedFXN);
    event ExcessSettled(uint256 indexed id, uint256 cumulativeTaxedLP, uint256 creditedFXN);
    event Closed(uint256 indexed id, uint256 due, uint256 credit, uint256 excess, uint8 reason);
    event Collected(uint256 indexed id);

    constructor(address merchant, address verifier, address locker, IFXNBoostPaymentReader escrow) {
        if (merchant == address(0) || verifier == address(0) || locker == address(0)
            || address(escrow) == address(0)) revert InvalidTerms();
        MERCHANT = merchant;
        VERIFIER = verifier;
        LOCKER = locker;
        ESCROW = escrow;
    }
    modifier onlyMerchant() {
        if (msg.sender != MERCHANT) revert Unauthorized();
        _;
    }

    /// @notice Merchant registers the valuation metadata of an eligible native pool.
    /// @dev Actual pool and FXN coin-index compatibility must be verified in merchant integration.
    function configurePool(address gauge, Pool calldata pool) external onlyMerchant {
        if (gauge == address(0) || pool.lpPool == address(0) || pool.kind == 0 || pool.kind > 3)
            revert InvalidTerms();
        pools[gauge] = pool;
        emit PoolConfigured(gauge, pool.lpPool, pool.kind, pool.fxnIndex);
    }

    /// @notice The proof verifier forwards only authenticated rates, in chronological order per pool.
    /// @dev Missing weeks must be backfilled in sequence while leases are open. An inactive pool may skip gaps.
    ///      No direct keeper or owner write; verification logic is intentionally outside this contract.
    function recordRates(uint32 epoch, address[] calldata gauges, uint96[] calldata rates) external {
        if (msg.sender != VERIFIER) revert Unauthorized();
        if (epoch > block.timestamp / WEEK || gauges.length != rates.length || gauges.length == 0)
            revert InvalidTerms();
        uint32 tag = epoch + 1;
        uint256 slot = uint256(epoch) % HISTORY;
        for (uint256 i; i < gauges.length; ++i) {
            address gauge = gauges[i];
            History storage h = histories[gauge];
            uint32 latest = h.latestPlusOne;
            if (gauge == address(0) || (latest != 0 && (tag <= latest
                || (tag != uint256(latest) + 1 && active[gauge].length != 0)))) revert RateSequence();
            uint256 old = uint256(h.rates[slot]) >> 96;
            if (old != 0 && pending[gauge][old - 1] != 0) revert RateInUse(gauge, old - 1);
            h.rates[slot] = (uint128(tag) << 96) | uint128(rates[i]);
            h.latestPlusOne = tag;
            emit RateRecorded(gauge, epoch, rates[i]);
        }
    }

    function rewardRate(address gauge, uint256 epoch) public view returns (uint96 rate) {
        History storage h = histories[gauge];
        uint256 latest = h.latestPlusOne;
        if (epoch >= latest || latest - epoch > HISTORY) revert MissingRate(gauge, epoch);
        uint128 entry = h.rates[epoch % HISTORY];
        if (uint256(entry) >> 96 != epoch + 1) revert MissingRate(gauge, epoch);
        return uint96(entry);
    }

    function rewardRates(address gauge, uint256 firstEpoch, uint256 count)
        external view returns (uint96[] memory rates) {
        if (count > HISTORY) revert InvalidTerms();
        rates = new uint96[](count);
        for (uint256 i; i < count; ++i) rates[i] = rewardRate(gauge, firstEpoch + i);
    }

    /// @notice Preview the same commercial calculation used by openLease.
    function quoteLease(Pricing calldata p) public view returns (Price memory q) {
        if (p.allocation == 0 || p.epochs < 2 || p.epochs > 8 || p.used > p.limit
            || p.allocation > p.limit - p.used || p.veSupply == 0) revert InvalidTerms();
        q.fee = _fee(p.used, p.allocation, p.limit, p.minFeeBps, p.maxFeeBps);
        q.chargeable = p.allocation - Math.min(p.allocation, Math.mulDiv(p.supply, p.beneficiaryVe, p.veSupply));
        q.collateral = Math.max(p.minLP, Math.mulDiv(p.allocation, p.collateralBps, 10_000, Math.Rounding.Ceil));
        uint256 epoch = block.timestamp / WEEK;
        q.end = uint64((epoch + p.epochs) * WEEK);
        q.rate = rewardRate(p.gauge, epoch);
        q.initialRent = _rent(q.chargeable, q.rate, (epoch + 1) * WEEK - block.timestamp, q.fee)
            + _rent(q.chargeable, q.rate, WEEK, q.fee);
    }

    /// @notice Calculate and reserve once, before merchant funds escrow and grants sharing.
    function open(address customer, Pricing calldata p) external onlyMerchant returns (uint256 id, Price memory q) {
        if (pools[p.gauge].kind == 0 || customer == address(0) || p.beneficiary == address(0)
            || p.beneficiary == LOCKER || leaseOf[p.gauge][p.beneficiary] != 0) revert InvalidTerms();
        q = quoteLease(p);
        if (q.fee > 0.8e18 || q.collateral == 0) revert InvalidTerms();
        Terms memory t = Terms(p.gauge, uint64(block.timestamp), p.beneficiary, q.end,
            customer, uint64(q.fee), p.allocation, q.chargeable);
        id = ++lastId;
        Lease storage l = leases[id];
        l.terms = t;
        l.through = t.start;
        l.observedAt = t.start;
        l.excessSegmentStart = t.start;
        IFXNBoostSnapshotGauge g = IFXNBoostSnapshotGauge(t.gauge);
        uint256 deposited = g.balanceOf(t.beneficiary);
        l.deposited = deposited;
        l.preleaseDepositTotal = deposited;
        if (deposited != 0) {
            l.preleaseWorkingBalanceRate = uint64(Math.mulDiv(g.workingBalanceOf(t.beneficiary), WAD, deposited));
        }
        l.preleaseVeFXN = IBalanceProvider(g.ve()).balanceOf(t.beneficiary);
        l.index = active[t.gauge].length;
        active[t.gauge].push(id);
        leaseOf[t.gauge][t.beneficiary] = id;
        reserved[t.gauge] += t.allocation;
        ++pending[t.gauge][t.start / WEEK];
        uint256 nextRent = _rent(t.chargeable, q.rate, WEEK, t.fee);
        uint256 nextEpoch = uint256(t.start) / WEEK + 1;
        _setPrepayment(id, nextEpoch - 1, t.start, q.initialRent - nextRent);
        _setPrepayment(id, nextEpoch, nextEpoch * WEEK, nextRent);
        emit Opened(id, t.gauge, t.beneficiary, t.allocation);
    }

    /// @notice Lease economics only; actual token receipts are read directly from escrow.
    function openLease(uint256 id) external view returns (Lease memory lease) {
        lease = leases[id];
        if (lease.terms.customer == address(0)) revert InvalidTerms();
    }

    /// @notice Narrower operational read; avoid loading historical/compliance fields during asset transfer.
    function leaseTerms(uint256 id) external view returns (Terms memory t) {
        t = leases[id].terms;
        if (t.customer == address(0)) revert InvalidTerms();
    }
    function closedLease(uint256 id) external view returns (Settlement memory) {
        Settlement memory s = settlements[id];
        if (s.customer == address(0)) revert InvalidTerms();
        return s;
    }
    function activeLeases(address gauge, uint256 offset, uint256 count) external view returns (uint256[] memory ids) {
        uint256[] storage a = active[gauge];
        if (offset > a.length) revert InvalidTerms();
        count = Math.min(count, a.length - offset);
        ids = new uint256[](count);
        for (uint256 i; i < count; ++i) ids[i] = a[offset + i];
    }

    /// @notice Exact additional reservation not already counted by the native shared balance.
    /// @dev Live read, not the last keeper observation. Linear in open leases in this pool.
    function reservedUnused(address gauge) external view returns (uint256 unused) {
        IFxnGauge g = IFxnGauge(gauge);
        uint256[] storage ids = active[gauge];
        for (uint256 i; i < ids.length; ++i) {
            Terms storage t = leases[ids[i]].terms;
            uint256 used = g.getStakerVoteOwner(t.beneficiary) == LOCKER ? g.balanceOf(t.beneficiary) : 0;
            if (t.allocation > used) unused += t.allocation - used;
        }
    }

    /// @notice Permissionless bounded reconciliation; no token or boost operations.
    /// @dev Stops at the end of the latest proven epoch, preserving progress during missing-rate periods.
    function reconcile(uint256[] calldata ids) external {
        for (uint256 i; i < ids.length; ++i) {
            Lease storage l = leases[ids[i]];
            if (l.terms.customer == address(0)) revert InvalidTerms();
            _accrue(ids[i], l);
        }
    }

    /// @notice Observe usage and authorize at most one exact active collateral deduction.
    function check(uint256 id) external onlyMerchant returns (uint256 excessLP, uint8 reason, uint256 taxDelta) {
        Lease storage l = leases[id];
        if (l.terms.customer == address(0) || settlementLease != 0) revert InvalidTerms();
        _accrue(id, l);
        if (l.through != Math.min(block.timestamp, l.terms.end)) revert IncompleteAccounting();
        excessLP = _observeExcess(id, l);
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        if (r.depositor != l.terms.customer) revert InvalidTerms();
        uint256 value;
        (reason, value) = _reason(l, r);
        if (reason == 0 && l.excess != 0 && value != 0) {
            uint256 remaining = r.depositedLP - r.taxedLP - r.liquidatedLP;
            taxDelta = Math.min(remaining, Math.mulDiv(l.excess, remaining, value));
            uint256 credit = Math.min(l.excess, Math.mulDiv(taxDelta, value, remaining));
            if (credit == 0) taxDelta = 0;
            else {
                settlementLease = id;
                settlementTaxed = r.taxedLP + taxDelta;
                settlementCredit = credit;
            }
        }
        emit Observed(id, l.deposited, reason);
    }

    /// @notice Credit excess only after the authorized raw LP deduction appears in escrow's actual receipt.
    function confirmExcess(uint256 id) external onlyMerchant {
        if (id == 0 || settlementLease != id) revert InvalidTerms();
        uint256 taxed = settlementTaxed;
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        Lease storage l = leases[id];
        if (r.depositor != l.terms.customer || r.taxedLP != taxed) revert InvalidTerms();
        uint256 credit = settlementCredit;
        settlementLease = 0;
        settlementTaxed = 0;
        settlementCredit = 0;
        l.excess -= credit;
        emit ExcessSettled(id, taxed, credit);
    }

    /// @notice Finalize a revoked lease, verify native working balance and return exact settlement instructions.
    /// @dev Merchant passes the actual requester. Unauthorized nonowner closure reverts the entire transaction.
    ///      Keeper can retain this compact economic record for later collection; owner collects atomically.
    function closeLease(uint256 id, address requester, uint16 refundBps) external onlyMerchant
        returns (AssetDisposition memory a, IFXNBoostPaymentReader.DepositRecord memory r) {
        Lease storage l = leases[id];
        if (l.terms.customer == address(0) || refundBps < 7000 || refundBps > 10_000) revert InvalidTerms();
        _accrue(id, l);
        if (l.through != Math.min(block.timestamp, l.terms.end)) revert IncompleteAccounting();
        _observeExcess(id, l);
        r = ESCROW.bookkeeping(id);
        if (r.depositor != l.terms.customer) revert InvalidTerms();
        uint256 paid = r.paidFXN;
        (uint8 reason, uint256 collateralValue) = _reason(l, r);
        bool early = block.timestamp < l.terms.end;
        if (requester != l.terms.customer && early && reason == 0) revert Unauthorized();
        _confirmRevocation(l.terms.gauge, l.terms.beneficiary);
        uint256 rent = l.rent;
        if (early && reason == 0 && paid > rent && refundBps != 10_000) {
            // Only the unearned part of attributed prepayment is subject to the cancellation fee.
            // Actual elapsed rent takes priority over the nominal schedule.
            uint256 unused = Math.min(paid - rent, _unearnedPrepayment(id, l.through, l.terms.end));
            rent += unused - Math.mulDiv(unused, refundBps, 10_000);
        }
        renewalBeneficiary[id] = l.terms.beneficiary;
        settlements[id] = Settlement(l.terms.customer, reason, rent, l.excess,
            reason == 0 ? collateralValue : 0);
        a = _closedDisposition(settlements[id], r);
        _close(id, l, paid, reason);
    }

    /// @dev Compare against current native entitlement, not a fixed pre-lease 40% assumption.
    function _confirmRevocation(address gauge, address beneficiary) private {
        IFXNBoostSnapshotGauge g = IFXNBoostSnapshotGauge(gauge);
        if (_boostCleared(g, beneficiary)) return;
        IFXNBoostMinter minter = IFXNBoostMinter(g.minter());
        // Use an existing beneficiary approval if present; never demand a new approval at opening.
        if (minter.allowed_to_mint_for(address(this), beneficiary)) minter.mint_for(gauge, beneficiary);
        else g.kick(beneficiary);
        if (!_boostCleared(g, beneficiary)) revert BoostNotCleared();
    }

    function _boostCleared(IFXNBoostSnapshotGauge g, address beneficiary) private view returns (bool) {
        address owner = g.getStakerVoteOwner(beneficiary);
        if (owner == LOCKER || g.isStakerAllowed(LOCKER, beneficiary)) revert BoostNotCleared();
        uint256 balance = g.balanceOf(beneficiary);
        uint256 actual = g.workingBalanceOf(beneficiary);
        if (actual <= Math.mulDiv(balance, 40, 100)) return true;
        if (owner == address(0)) owner = beneficiary;
        uint256 combined = (owner == beneficiary ? balance : g.balanceOf(owner)) + g.sharedBalanceOf(owner);
        uint256 working = Math.mulDiv(combined, 40, 100);
        uint256 supply = IBalanceProvider(g.ve()).totalSupply();
        if (supply != 0) working += Math.mulDiv(Math.mulDiv(g.totalSupply(),
            IFxnVeProxy(g.veProxy()).adjustedVeBalance(owner), supply), 60, 100);
        if (combined != 0) working = Math.mulDiv(working, balance, combined);
        return actual <= Math.min(working, balance);
    }

    /// @notice Called atomically by merchant only AFTER escrow has fully settled the recorded claim.
    function collected(uint256 id) external onlyMerchant {
        if (settlements[id].customer == address(0)) revert InvalidTerms();
        delete settlements[id];
        delete renewalBeneficiary[id];
        emit Collected(id);
    }

    function _accrue(uint256 id, Lease storage l) private {
        Terms storage t = l.terms;
        uint256 from = l.through;
        uint256 end = Math.min(Math.min(block.timestamp, t.end), uint256(histories[t.gauge].latestPlusOne) * WEEK);
        if (from >= end) return;
        uint256 dependencyBefore = Math.min(from, l.observedAt);
        uint256 cursor = from;
        uint256 segment = _pricingStart(id, t);
        uint256 rent;
        for (; cursor < end;) {
            uint256 epoch = cursor / WEEK;
            uint256 origin = Math.max(segment, epoch * WEEK);
            uint256 stop = Math.min((epoch + 1) * WEEK, end);
            uint256 rate = rewardRate(t.gauge, epoch);
            // Difference of cumulative epoch rent, so repeated calls cannot change rounding.
            rent += _rent(t.chargeable, rate, stop - origin, t.fee)
                - _rent(t.chargeable, rate, cursor - origin, t.fee);
            if (stop % WEEK == 0 && prepayments[id][epoch].amount != 0) delete prepayments[id][epoch];
            cursor = stop;
        }
        l.rent += rent;
        l.through = uint64(cursor);
        _advanceRateDependency(t, dependencyBefore, Math.min(cursor, l.observedAt));
        emit Reconciled(id, l.through, l.rent, l.excess);
    }

    /// @notice Exact rent preview to the current block, without changing the lease or collecting funds.
    function quoteExtension(uint256 id, Extension calldata x)
        external view returns (uint256 fee, uint256 due, uint256 credit) {
        Lease storage l = leases[id];
        fee = _extensionFee(l.terms, x);
        uint256 elapsedRent = l.rent + _sampleCharge(l.terms, _pricingStart(id, l.terms),
            l.through, block.timestamp, l.terms.chargeable);
        uint256 paid = ESCROW.bookkeeping(id).paidFXN;
        if (elapsedRent > paid) due = elapsedRent - paid;
        else credit = paid - elapsedRent;
    }

    function extendLease(uint256 id, address customer, Extension calldata x, uint256 maxFee)
        external onlyMerchant returns (uint256 fee) {
        Lease storage l = leases[id];
        Terms storage t = l.terms;
        if (customer != t.customer) revert Unauthorized();
        fee = _extensionFee(t, x);
        if (fee > maxFee) revert InvalidTerms();
        _accrue(id, l);
        if (l.through != block.timestamp) revert IncompleteAccounting();
        _observeExcess(id, l);
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        if (r.depositor != customer) revert InvalidTerms();
        (uint8 reason,) = _reason(l, r);
        if (reason != 0) revert InvalidTerms();

        // Finish the old pricing tranche without relabeling any of its current-epoch rent as earned for remittance.
        reprices[id] = Reprice(l.through, _currentEpochRent(id, l));
        l.excessSegmentStart = l.observedAt;
        t.end = x.end;
        t.fee = uint64(fee);
        emit Extended(id, l.through, x.end, fee);
    }

    function _extensionFee(Terms storage t, Extension calldata x) private view returns (uint256) {
        if (t.customer == address(0) || block.timestamp >= t.end || x.end <= t.end || x.end % WEEK != 0
            || x.end > (block.timestamp / WEEK + 8) * WEEK || x.used < t.allocation || x.used > x.limit)
            revert InvalidTerms();
        return _fee(x.used - t.allocation, t.allocation, x.limit, x.minFeeBps, x.maxFeeBps);
    }

    function _pricingStart(uint256 id, Terms storage t) private view returns (uint256) {
        uint256 from = reprices[id].from;
        return from == 0 ? t.start : from;
    }

    function _currentEpochRent(uint256 id, Lease storage l) private view returns (uint256 amount) {
        uint256 through = l.through;
        if (through == l.terms.start || through % WEEK == 0) return 0;
        uint256 epoch = through / WEEK;
        Reprice storage p = reprices[id];
        uint256 origin = Math.max(p.from == 0 ? l.terms.start : p.from, epoch * WEEK);
        amount = _rent(l.terms.chargeable, rewardRate(l.terms.gauge, epoch), through - origin, l.terms.fee);
        if (p.from != 0 && p.from / WEEK == epoch) amount += p.priorEpochRent;
    }

    /// @notice Escrow and merchant read one economic authorization, derived from the actual receipt ledger.
    function assetDisposition(uint256 id) external view returns (AssetDisposition memory a) {
        IFXNBoostPaymentReader.DepositRecord memory r = ESCROW.bookkeeping(id);
        Settlement storage s = settlements[id];
        if (s.customer != address(0)) return _closedDisposition(s, r);
        Lease storage l = leases[id];
        if (l.terms.customer == address(0) || r.depositor != l.terms.customer) revert InvalidTerms();
        // Only elapsed completed epochs may be remitted. Accrual can lag, but cannot over-remit.
        uint256 finalized = l.rent - _currentEpochRent(id, l);
        a.depositor = l.terms.customer;
        a.retainedFXN = Math.min(r.paidFXN, finalized);
        a.taxedLP = settlementLease == id ? settlementTaxed : r.taxedLP;
        a.liquidatedLP = r.liquidatedLP;
    }

    /// @dev Closed authorizations are derived, not separately stored or copied into escrow.
    /// Ordinary collateral deductions execute only with final collection; liquidation can be remitted earlier.
    function _closedDisposition(Settlement storage s, IFXNBoostPaymentReader.DepositRecord memory r)
        private view returns (AssetDisposition memory a) {
        if (r.depositor != s.customer) revert InvalidTerms();
        a.depositor = s.customer;
        a.ready = true;
        a.retainedFXN = Math.min(r.paidFXN, s.rent);
        a.refundFXN = r.paidFXN - a.retainedFXN;
        a.taxedLP = r.taxedLP;
        a.liquidatedLP = r.liquidatedLP;
        uint256 remaining = r.depositedLP - r.taxedLP - r.liquidatedLP;
        if (s.reason != 0) a.liquidatedLP += remaining;
        else {
            uint256 debt = s.rent - a.retainedFXN + s.excess;
            if (debt != 0 && remaining != 0) {
                if (s.collateralValue == 0) revert IncompleteAccounting();
                a.taxedLP += debt >= s.collateralValue ? remaining
                    : Math.mulDiv(remaining, debt, s.collateralValue, Math.Rounding.Ceil);
            }
        }
        a.returnLP = r.depositedLP - a.taxedLP - a.liquidatedLP;
    }

    /// @notice Validate/reconcile before merchant transfers any additional FXN to escrow.
    function beforePayment(uint256 id, uint256 amount) external onlyMerchant returns (uint256 accrued) {
        if (amount == 0) revert InvalidTerms();
        Lease storage l = leases[id];
        if (l.terms.customer != address(0)) {
            _accrue(id, l);
            if (l.through != Math.min(block.timestamp, l.terms.end)) revert IncompleteAccounting();
            _observeExcess(id, l);
            _allocatePrepayment(id, l, amount);
            return l.rent;
        }
        Settlement storage s = settlements[id];
        if (s.customer == address(0) || s.reason != 0) revert InvalidTerms();
        uint256 paid = ESCROW.bookkeeping(id).paidFXN;
        if (paid >= s.rent || amount > s.rent - paid) revert InvalidTerms();
        return s.rent;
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

    function _rent(uint256 allocation, uint256 rate, uint256 seconds_, uint256 fee)
        internal pure returns (uint256) {
        return Math.mulDiv(Math.mulDiv(allocation, rate * seconds_, WAD), fee * 3, 5 * WAD);
    }

    function _reason(Lease storage l, IFXNBoostPaymentReader.DepositRecord memory r)
        private view returns (uint8 reason, uint256 value) {
        uint256 due = l.rent > r.paidFXN ? l.rent - r.paidFXN : 0;
        uint256 principal = r.depositedLP;
        uint256 taxed = r.taxedLP;
        uint256 limit = Math.mulDiv(principal, 9, 10);
        if (taxed > limit) return (2, 0);
        if (due == 0 && l.excess == 0) return (0, 0);
        uint256 remaining = principal - taxed - r.liquidatedLP;
        value = _collateralValueFXN(l.terms.gauge, remaining);
        if (remaining != 0 && value == 0) revert IncompleteAccounting();
        // Compare integer FXN debt to the floor of the exact rational threshold; no LP rounding.
        if (remaining == 0) return (l.excess != 0 ? 2 : 1, value);
        uint256 headroom = (limit - taxed) * 10 + mulmod(principal, 9, 10);
        if (l.excess > Math.mulDiv(value, headroom, remaining * 10)) return (2, value);
        if (due > Math.mulDiv(value, 85, 100)) return (1, value);
    }

    function _close(uint256 id, Lease storage l, uint256 paid, uint8 reason) private {
        Terms storage t = l.terms;
        uint256 rent = settlements[id].rent;
        uint256 due = rent > paid ? rent - paid : 0;
        uint256 credit = paid > rent ? paid - rent : 0;
        // A lease cancelled before expiry still occupies the earliest unaccounted epoch.
        _advanceRateDependency(t, Math.min(l.through, l.observedAt), t.end);
        uint256[] storage ids = active[t.gauge];
        uint256 last = ids[ids.length - 1];
        if (last != id) {
            ids[l.index] = last;
            leases[last].index = l.index;
        }
        ids.pop();
        reserved[t.gauge] -= t.allocation;
        delete leaseOf[t.gauge][t.beneficiary];
        for (uint256 epoch = uint256(l.through) / WEEK; epoch < t.end / WEEK; ++epoch) {
            if (prepayments[id][epoch].amount != 0) delete prepayments[id][epoch];
        }
        emit Closed(id, due, credit, settlements[id].excess, reason);
        if (reprices[id].from != 0) delete reprices[id];
        delete leases[id];
    }

    function _collateralValueFXN(address gauge, uint256 principalLP) internal view returns (uint256) {
        if (principalLP == 0) return 0;
        Pool storage pool = pools[gauge];
        IFXNBoostValuationPool p = IFXNBoostValuationPool(pool.lpPool);
        // Stable LP virtual price assumes USD parity; OmniRouter returns USDC per FXN in WAD.
        if (pool.kind == 1) {
            return Math.mulDiv(principalLP, p.get_virtual_price(), ORACLE.price_oracle(FXN, USDC));
        }
        // Both supported Curve quote ABIs return raw FXN for one 18-decimal LP token.
        uint256 quote = pool.kind == 2
            ? p.calc_withdraw_one_coin(WAD, int128(uint128(pool.fxnIndex)))
            : p.calc_withdraw_one_coin(WAD, uint256(pool.fxnIndex));
        return Math.mulDiv(principalLP, quote, WAD);
    }

    function _setPrepayment(uint256 id, uint256 epoch, uint256 from, uint256 amount) private {
        if (amount == 0) return;
        if (amount > type(uint192).max) revert InvalidTerms();
        prepayments[id][epoch] = Prepayment(uint192(amount), uint64(from));
    }

    // Calculate from the saved anchor, not successive rounded deductions on each keeper call.
    function _unearned(uint256 id, uint256 epoch, uint256 at) private view returns (uint256) {
        Prepayment memory p = prepayments[id][epoch];
        if (p.amount == 0) return 0;
        if (at <= p.from) return p.amount;
        uint256 end = (epoch + 1) * WEEK;
        if (at >= end) return 0;
        return Math.mulDiv(p.amount, end - at, end - p.from);
    }

    function _unearnedPrepayment(uint256 id, uint256 at, uint256 end) internal view returns (uint256 amount) {
        for (uint256 epoch = at / WEEK; epoch < end / WEEK; ++epoch) amount += _unearned(id, epoch, at);
    }

    // A top-up first funds actual accrued debt and any previously attributed future prepayment.
    // Allocate only the new surplus, in epoch order, against the latest established estimate.
    // An amount above the remaining estimated rent is unallocated (fully refundable) credit.
    function _allocatePrepayment(uint256 id, Lease storage l, uint256 amount) private {
        Terms storage t = l.terms;
        uint256 at = l.through;
        if (at >= t.end) return;
        uint256 paid = ESCROW.bookkeeping(id).paidFXN + amount;
        if (paid <= l.rent) return;
        uint256 existing = _unearnedPrepayment(id, at, t.end);
        if (paid - l.rent <= existing) return;
        uint256 available = Math.min(amount, paid - l.rent - existing);
        // Estimates may use the last established rate; actual rent still requires the epoch's proof.
        uint256 rate = rewardRate(t.gauge, Math.min(at / WEEK, uint256(histories[t.gauge].latestPlusOne) - 1));
        for (uint256 epoch = at / WEEK; epoch < t.end / WEEK && available != 0; ++epoch) {
            uint256 from = Math.max(at, epoch * WEEK);
            uint256 remaining = _unearned(id, epoch, at);
            uint256 estimate = _rent(t.chargeable, rate, (epoch + 1) * WEEK - from, t.fee);
            if (estimate <= remaining) continue;
            uint256 added = Math.min(available, estimate - remaining);
            _setPrepayment(id, epoch, from, remaining + added);
            available -= added;
        }
    }
    /// @dev Keep the earliest unaccounted epoch available to both independent cursors.
    function _advanceRateDependency(Terms storage t, uint256 from, uint256 through) private {
        if (from == t.end || (through != t.end && from / WEEK == through / WEEK)) return;
        uint256 epoch = from / WEEK;
        if (--pending[t.gauge][epoch] == 0) delete pending[t.gauge][epoch];
        if (through != t.end) ++pending[t.gauge][through / WEEK];
    }

    /// @dev A new direct sample prices only the fresh interval. After expiry keep the last
    /// valid observation for the final tail; never substitute a new post-expiry balance.
    function _observeExcess(uint256 id, Lease storage l) private returns (uint256 excessLP) {
        Terms storage t = l.terms;
        uint256 from = l.observedAt;
        uint256 until = Math.min(block.timestamp, t.end);
        uint256 deposited = block.timestamp <= t.end ? IFxnGauge(t.gauge).balanceOf(t.beneficiary) : l.deposited;
        excessLP = deposited > t.allocation ? deposited - t.allocation : 0;
        uint256 previous = l.deposited > t.allocation ? l.deposited - t.allocation : 0;
        if (excessLP != previous) l.excessSegmentStart = uint64(from);
        l.deposited = deposited;
        if (from == until) return excessLP;
        uint256 charged = _sampleCharge(t, l.excessSegmentStart, from, until, excessLP);
        l.excess += charged;
        l.observedAt = uint64(until);
        _advanceRateDependency(t, Math.min(l.through, from), Math.min(l.through, until));
        emit ExcessAccrued(id, uint64(from), uint64(until), deposited, charged);
    }

    function _sampleCharge(Terms storage t, uint256 segment, uint256 from, uint256 until, uint256 excessLP)
        private view returns (uint256 charged) {
        for (uint256 cursor = from; cursor < until;) {
            uint256 epoch = cursor / WEEK;
            uint256 origin = Math.max(segment, epoch * WEEK);
            uint256 stop = Math.min((epoch + 1) * WEEK, until);
            uint256 rate = rewardRate(t.gauge, epoch);
            charged += _rent(excessLP, rate, stop - origin, t.fee) - _rent(excessLP, rate, cursor - origin, t.fee);
            cursor = stop;
        }
    }
}
