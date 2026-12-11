// SPDX-License-Identifier: UNLICENSED

/**
 * @title CurveYield System Component
 * @notice CurveYield is a decentralized NGO building optimized DeFi systems for the good of all.
 *
 * @dev CurveYield integrates specialized AMM infrastructure, tokenized yield strategies, credit
 * markets, and protocol-owned liquidity into a unified, capital-efficient liquidity stack governed
 * by an open, international DAO community.
 *
 * Protocol operations are enhanced by cross-chain bridging and messaging, MEV capture systems,
 * off-chain to on-chain automation, and peer-to-peer data networks.
 *
 * This contract is one component of the CurveYield system.
 *
 * CurveYield uses proven DeFi primitives where possible and adds targeted coordination and
 * capital-efficiency-enhancing contracts where needed. Users and integrators must review
 * CurveYield documentation before use.
 *
 * Learn more:
 * dApp: https://curveyield.com & https://curveyield.org
 *
 * Decentralized links may have limited or delayed availability during periods of high network activity:
 * https://curveyield.eth.limo
 * https://curveyield.dao -  may require a Brave Browser or an Unstoppable Domains browser plugin to use
 *
 */
pragma solidity 0.8.28;



import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IBoostMarketplace, IVlBoost} from "./interfaces/IStakeDao.sol";
import {ICurveYieldvlSDTLocker, BoostLane, BoostAction, BoostCall} from "./interfaces/ICurveYield.sol";

/// @dev The Merchant owns the route policy and rate checks; Locker alone owns vlSDT voting power.
interface IAladdinRewardHistory {
    function weeklyRewards(uint256 week) external view returns (uint256);
    function historyBoosts(address user, uint256 week) external view returns (uint256);
    function lastSDTReward() external view returns (uint128 balance, uint128 timestamp);
}

contract CurveYieldVlSDTBoostMerchant is Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant WEEK = 7 days;
    uint256 public constant PRECISION = 1e18;
    uint256 public constant BPS = 10_000;
    uint256 public constant MIN_ALADDIN_PREMIUM_BPS = 11_000;
    uint256 public constant MAX_LEASE_SECONDS = 90 days;
    uint256 public constant MAX_MARKETPLACE_LISTING_WEEKS = 11;
    uint256 public constant MAX_REQUEST_WEEKS = 12;
    address public constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    uint256 public constant USDC_UNIT = 1e6;
    IAladdinRewardHistory public constant ALADDIN =
        IAladdinRewardHistory(0x322c76e1205dE5ee4146e40644563B482B1CDA43);

    // Configured minimum price and SDT conversion; dynamic Aladdin floor is applied on every quote.
    ICurveYieldvlSDTLocker public immutable LOCKER;
    uint96 public postPricePerWeek;
    uint256 public sdtWeiPerUsdc;
    uint256 public minimumLeaseBoost = 1e18;
    uint16 public listingShareBps;
    uint256 public listingId;

    struct SaleState {
        IBoostMarketplace market;
        IBoostMarketplace.SellListing listing;
        uint256 cap;
        uint256 available;
        uint256 baseRate;
    }

    error ZeroAddress();
    error ZeroAmount();
    error InvalidPriceRange();
    error InvalidDuration();
    error DeadlineExpired();
    error MaximumPaymentExceeded();
    error InvalidOffer();
    error BelowMinimumLease();
    error InsufficientBoostCapacity();
    error StaleAladdinEpoch();
    error NoAladdinDelegations();
    error InvalidConversion();

    event SaleRatesSet(uint256 postPricePerWeek, uint256 sdtWeiPerUsdc, uint16 listingShareBps);
    event DirectLease(address indexed buyer, address indexed recipient, address indexed paymentToken,
        uint256 boostAmount, uint256 pricePerWeek, uint256 payment, uint256 endtime);
    event MarketplaceListingCreated(uint256 indexed listingId, address indexed paymentToken, uint256 amount, uint256 price);
    event MarketplaceListingUpdated(uint256 indexed listingId, uint256 amount, uint256 price);
    event MarketplaceListingCancelled(uint256 indexed listingId);
    event MinimumLeaseBoostSet(uint256 amount);
    event AladdinDelegationSelected(uint256 indexed endtime, uint256 amount);
    error UnauthorizedLane();

    constructor(address initialOwner_, address locker_, address marketplace_)
        Ownable(initialOwner_)
    {
        if (initialOwner_ == address(0) || locker_ == address(0)
            || marketplace_ == address(0)) revert ZeroAddress();
        LOCKER = ICurveYieldvlSDTLocker(locker_);
        if (LOCKER.BOOST_MARKETPLACE() != marketplace_) revert InvalidOffer();
    }

    function MARKETPLACE() public view returns (IBoostMarketplace) {
        return IBoostMarketplace(LOCKER.BOOST_MARKETPLACE());
    }

    /// @notice Replace/revoke marketplace authorization; cancel the old listing before rebinding.
    function setMarketplace(address next, bool approved) external nonReentrant {
        if (msg.sender != LOCKER.owner()) revert UnauthorizedLane();
        IBoostMarketplace market = MARKETPLACE();
        if (!approved || next != address(market)) {
            if (listingId != 0) {
                if (market.getListing(listingId).seller != address(0))
                    _execute(BoostAction.Listing, abi.encode(listingId, 0, 0, 0, 0, 0));
                delete listingId;
            }
        }
        _execute(BoostAction.ConfigureMarketplace, abi.encode(next, approved));
        if (approved && sdtWeiPerUsdc != 0) _syncListing(_saleState(), 0);
    }

    function _execute(BoostAction action, bytes memory data) private returns (uint256 result) {
        BoostCall[] memory calls = new BoostCall[](1);
        calls[0] = BoostCall(action, data);
        result = LOCKER.merchantExecute(calls)[0];
    }

    /// @notice Configure the minimum rate, conversion, minimum lease and listed share of available boost.
    function setSalePolicy(uint256 postRate, uint256 sdtPerUsdc,
        uint256 minimumAmount, uint16 shareBps) external onlyOwner nonReentrant {
        if (postRate == 0 || postRate > type(uint96).max || shareBps > BPS) revert InvalidPriceRange();
        if (sdtPerUsdc == 0) revert InvalidConversion();
        if (minimumAmount == 0) revert ZeroAmount();
        postPricePerWeek = uint96(postRate);
        sdtWeiPerUsdc = sdtPerUsdc;
        minimumLeaseBoost = minimumAmount;
        listingShareBps = shareBps;
        emit SaleRatesSet(postRate, sdtPerUsdc, shareBps);
        emit MinimumLeaseBoostSet(minimumAmount);
        if (LOCKER.boostMerchant() == address(this)) _syncListing(_saleState(), 0);
    }

    /// @notice Sum of weekly rates for 1–12 completed, checkpointed epochs.
    function aladdinRateSum(uint256 weeksBack) external view returns (uint256 week, uint256 sumRate) {
        if (weeksBack == 0 || weeksBack > 12) revert InvalidDuration();
        week = (block.timestamp / WEEK) * WEEK - WEEK;
        (, uint128 checkpointTime) = ALADDIN.lastSDTReward();
        if (checkpointTime < week + WEEK) revert StaleAladdinEpoch();
        for (uint256 i; i < weeksBack; ++i) {
            uint256 epoch = week - i * WEEK;
            uint256 totalPower = ALADDIN.historyBoosts(address(0), epoch);
            if (totalPower == 0) revert NoAladdinDelegations();
            sumRate += Math.mulDiv(ALADDIN.weeklyRewards(epoch), PRECISION, totalPower);
        }
    }

    /// @notice Existing premium over the arithmetic mean of the last four completed epochs.
    function aladdinMinimumPriceInSDT() public view returns (uint256) {
        (, uint256 sumRate) = this.aladdinRateSum(4);
        return Math.mulDiv(sumRate, MIN_ALADDIN_PREMIUM_BPS, 4 * BPS, Math.Rounding.Ceil);
    }

    /// @notice Arithmetic average of weekly annualized SDT-on-vlBoost rates.
    function aladdinAverageAprBps(uint256 weeksBack) external view returns (uint256) {
        (, uint256 sumRate) = this.aladdinRateSum(weeksBack);
        return Math.mulDiv(sumRate, 365 days * BPS, PRECISION * WEEK * weeksBack);
    }

    /// @notice SDT-equivalent value of USDC-denominated price per 1e18 boost per week.
    function priceInSDT(uint256 pricePerWeek) public view returns (uint256) {
        if (sdtWeiPerUsdc == 0) revert InvalidConversion();
        return Math.mulDiv(pricePerWeek, sdtWeiPerUsdc, USDC_UNIT);
    }

    /// @notice Current base rate, including the four-epoch Aladdin premium and marketplace fee.
    function salePricePerWeek() public view returns (uint256 price) {
        uint256 conversion = sdtWeiPerUsdc;
        if (conversion == 0) revert InvalidConversion();
        uint256 fee = MARKETPLACE().feeBps();
        if (fee >= BPS) revert InvalidPriceRange();
        uint256 floorSDT = Math.mulDiv(aladdinMinimumPriceInSDT(), BPS, BPS - fee, Math.Rounding.Ceil);
        price = Math.max(postPricePerWeek, Math.mulDiv(floorSDT, USDC_UNIT, conversion, Math.Rounding.Ceil));
    }

    function _saleState() private view returns (SaleState memory state) {
        state.market = MARKETPLACE();
        (state.cap,,state.available) = LOCKER.boostCapacity(BoostLane.Merchant);
        if (listingId != 0) state.listing = state.market.getListing(listingId);
        uint256 own = uint256(state.listing.amount) - state.listing.filled;
        uint256 committed = state.market.committedBalance(address(LOCKER));
        // The managed listing is available to either sales channel; other listings remain reserved.
        uint256 other = committed - own;
        state.available = state.available > other ? state.available - other : 0;
        if (state.available != 0) state.baseRate = salePricePerWeek();
    }

    function _price(SaleState memory state, uint256 amount) private pure returns (uint256) {
        uint256 utilization = Math.mulDiv(state.cap - (state.available - amount),
            PRECISION, state.cap, Math.Rounding.Ceil);
        return state.baseRate + Math.mulDiv(state.baseRate, utilization * utilization,
            PRECISION * PRECISION, Math.Rounding.Ceil);
    }

    /// @notice Refresh the single public listing. No transaction is needed when its terms are unchanged.
    function update() external nonReentrant returns (uint256 baseRate, uint256 available) {
        SaleState memory state = _saleState();
        _syncListing(state, 0);
        return (state.baseRate, state.available);
    }

    function _syncListing(SaleState memory state, uint256 consumed) private {
        uint256 desired;
        uint256 maxWeeks;
        if (listingShareBps != 0 && state.available > consumed
            && IVlBoost(LOCKER.VLBOOST()).isOperator(address(LOCKER), address(state.market))) {
            desired = Math.mulDiv(state.available - consumed, listingShareBps, BPS);
            maxWeeks = Math.min(MAX_MARKETPLACE_LISTING_WEEKS, state.market.maxDurationWeeks());
            if (maxWeeks == 0 || desired < Math.max(minimumLeaseBoost, state.market.minOrderAmount()))
                desired = 0;
        }
        uint256 id = listingId;
        if (state.listing.seller != address(0)
            && (desired == 0 || state.listing.maxDuration != maxWeeks)) {
            _execute(BoostAction.Listing, abi.encode(id, 0, 0, 0, 0, 0));
            emit MarketplaceListingCancelled(id);
            state.listing.seller = address(0);
            state.listing.filled = 0;
        }
        if (desired == 0) {
            if (id != 0) delete listingId;
            return;
        }
        uint256 price = _price(state, consumed + desired);
        if (state.listing.seller == address(0)) {
            listingId = _execute(BoostAction.Listing, abi.encode(0, desired, price, 1, maxWeeks, 0));
            emit MarketplaceListingCreated(listingId, USDC, desired, price);
        } else {
            uint256 total = desired + state.listing.filled;
            if (total != state.listing.amount || price != state.listing.pricePerWeek) {
                _execute(BoostAction.Listing, abi.encode(id, total, price, 0, 0, 0));
                emit MarketplaceListingUpdated(id, total, price);
            }
        }
    }

    function _checkLeaseAmount(uint256 amount) internal view {
        if (amount == 0) revert ZeroAmount();
        if (amount < minimumLeaseBoost) revert BelowMinimumLease();
    }

    function _alignedEndtime(uint256 durationWeeks) internal view returns (uint256 endtime) {
        if (durationWeeks == 0 || durationWeeks > MAX_REQUEST_WEEKS) revert InvalidDuration();
        endtime = Math.ceilDiv(block.timestamp + durationWeeks * WEEK, WEEK) * WEEK;
        _checkEndtime(endtime);
    }

    function _checkEndtime(uint256 endtime) internal view {
        if (endtime <= block.timestamp || endtime - block.timestamp > MAX_LEASE_SECONDS)
            revert InvalidDuration();
    }

    function quoteLease(uint256 boostAmount, uint256 durationWeeks)
        public view returns (uint256 pricePerWeek, uint256 endtime, uint256 totalPayment) {
        return _quote(_saleState(), boostAmount, durationWeeks);
    }

    function _quote(SaleState memory state, uint256 boostAmount, uint256 durationWeeks)
        private view returns (uint256 pricePerWeek, uint256 endtime, uint256 totalPayment) {
        _checkLeaseAmount(boostAmount);
        if (boostAmount > state.available) revert InsufficientBoostCapacity();
        pricePerWeek = _price(state, boostAmount);
        endtime = _alignedEndtime(durationWeeks);
        totalPayment = Math.mulDiv(boostAmount, pricePerWeek * (endtime - block.timestamp), WEEK * PRECISION);
    }

    function leaseBoost(uint256 boostAmount, uint256 durationWeeks,
        address recipient, uint256 maxPayment, uint256 deadline)
        external nonReentrant returns (uint256 payment, uint256 endtime) {
        if (recipient == address(0)) revert ZeroAddress();
        // Aladdin's proxy is an internal route selector, never a direct lease buyer.
        if (recipient == address(ALADDIN)) revert InvalidOffer();
        if (block.timestamp > deadline) revert DeadlineExpired();
        SaleState memory state = _saleState();
        (uint256 price, uint256 end, uint256 due) = _quote(state, boostAmount, durationWeeks);
        if (due > maxPayment) revert MaximumPaymentExceeded();
        payment = due;
        endtime = end;
        if (payment == 0) revert ZeroAmount();
        _syncListing(state, boostAmount);
        IERC20(USDC).safeTransferFrom(msg.sender, address(LOCKER), payment);
        LOCKER.forwardRevenue();
        _execute(BoostAction.Delegate, abi.encode(BoostLane.Merchant, boostAmount, endtime, recipient));
        emit DirectLease(msg.sender, recipient, USDC, boostAmount, price, payment, endtime);
    }

    /// @notice DAO reservation or owner-directed commercial delegation to Aladdin.
    function delegateBoost(BoostLane lane, uint256 amount, uint256 endtime, address recipient)
        external nonReentrant returns (uint256 expiry) {
        if (lane == BoostLane.Dao) {
            if (msg.sender != LOCKER.owner()) revert UnauthorizedLane();
        } else if (lane == BoostLane.Merchant) {
            if (msg.sender != owner()) revert UnauthorizedLane();
            if (recipient != address(ALADDIN)) revert InvalidOffer();
            _checkLeaseAmount(amount);
            endtime = endtime / WEEK * WEEK;
            _checkEndtime(endtime);
            SaleState memory state = _saleState();
            if (amount > state.available) revert InsufficientBoostCapacity();
            _syncListing(state, amount);
        } else revert UnauthorizedLane();
        expiry = _execute(BoostAction.Delegate, abi.encode(lane, amount, endtime, recipient));
        if (lane == BoostLane.Merchant) emit AladdinDelegationSelected(expiry, amount);
    }
}
