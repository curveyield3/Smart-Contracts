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
import {IBoostMarketplace} from "./interfaces/IStakeDao.sol";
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

    // Owner-maintained prices: USDC base units per 1e18 vlBoost per week.
    // Conversion: SDT wei per 1 whole USDC; no external price oracle.
    enum Route { FillOffer, PostListing, DelegateAladdin, Best, DaoFill }

    struct RouteParams {
        uint256 offerId;
        uint256 amount;
        uint256 minPayment;
        uint256 listingExpiry;
        uint256 minListingWeeks;
        uint256 maxListingWeeks;
        uint256 aladdinEndtime;
        uint256 maxEffectiveDuration;
    }

    ICurveYieldvlSDTLocker public LOCKER;

    uint96 public postPricePerWeek;
    uint96 public minimumFillPricePerWeek;
    uint256 public sdtWeiPerUsdc;
    mapping(address => bool) public isKeeper;
    uint256 public minimumLeaseBoost = 1e18;
    bool public postListingIfNoAcceptableOffer;

    error ZeroAddress();
    error ZeroAmount();
    error InvalidPriceRange();
    error InvalidDuration();
    error DeadlineExpired();
    error MaximumPaymentExceeded();
    error OfferBelowCurrentRate();
    error InvalidOffer();
    error NotOwnerOrKeeper();
    error BelowMinimumLease();
    error StaleAladdinEpoch();
    error NoAladdinDelegations();
    error BelowAladdinPremium();
    error InvalidConversion();

    event SaleRatesSet(uint256 postPricePerWeek, uint256 minimumFillPricePerWeek, uint256 sdtWeiPerUsdc);
    event DirectLease(address indexed buyer, address indexed recipient, address indexed paymentToken,
        uint256 boostAmount, uint256 pricePerWeek, uint256 payment, uint256 endtime);
    event MarketplaceListingCreated(uint256 indexed listingId, address indexed paymentToken, uint256 amount, uint256 price);
    event MarketplaceListingUpdated(uint256 indexed listingId, uint256 amount, uint256 price);
    event MarketplaceListingCancelled(uint256 indexed listingId);
    event MarketplaceOfferFilled(uint256 indexed offerId, uint256 fillAmount, uint256 pricePerWeek);
    event KeeperSet(address indexed keeper, bool allowed);
    event MinimumLeaseBoostSet(uint256 amount);
    event PostListingFallbackSet(bool enabled);
    event AladdinDelegationSelected(uint256 indexed commitmentId, uint256 amount, uint256 endtime);
    event RouteSelected(Route indexed route, uint256 indexed referenceId, uint256 amount);
    event LockerRebound(address indexed previous,address indexed next);
    error UnauthorizedLane();

    constructor(address initialOwner_, address locker_, address marketplace_)
        Ownable(initialOwner_)
    {
        if (initialOwner_ == address(0) || locker_ == address(0)
            || marketplace_ == address(0)) revert ZeroAddress();
        LOCKER = ICurveYieldvlSDTLocker(locker_);
        if (LOCKER.BOOST_MARKETPLACE() != marketplace_) revert InvalidOffer();
    }

    function _checkOperator() private view {
        if (msg.sender != owner() && !isKeeper[msg.sender]) revert NotOwnerOrKeeper();
    }

    function MARKETPLACE() public view returns (IBoostMarketplace) {
        return IBoostMarketplace(LOCKER.BOOST_MARKETPLACE());
    }

    function setLocker(address next) external onlyOwner {
        if (next == address(0)) revert ZeroAddress();
        emit LockerRebound(address(LOCKER), next);
        LOCKER = ICurveYieldvlSDTLocker(next);
    }

    /// @notice Native marketplace configuration and operator permission share one operation.
    function setMarketplace(address next, bool approved) external nonReentrant {
        if (msg.sender != LOCKER.owner()) revert UnauthorizedLane();
        _execute(BoostAction.ConfigureMarketplace, abi.encode(next, approved));
    }

    function _execute(BoostAction action, bytes memory data) private returns (uint256 result) {
        BoostCall[] memory calls = new BoostCall[](1);
        calls[0] = BoostCall(action, data);
        result = LOCKER.merchantExecute(calls)[0];
    }

    function setKeeper(address keeper, bool allowed) external onlyOwner {
        if (keeper == address(0)) revert ZeroAddress();
        isKeeper[keeper] = allowed;
        emit KeeperSet(keeper, allowed);
    }

    /// @notice Configure sale thresholds, minimum lease size and listing preference together.
    function setSalePolicy(uint256 postRate, uint256 fillRate, uint256 sdtPerUsdc,
        uint256 minimumAmount, bool listingFallback) external onlyOwner {
        if (postRate == 0 || fillRate == 0
            || postRate > type(uint96).max || fillRate > type(uint96).max) revert InvalidPriceRange();
        if (sdtPerUsdc == 0) revert InvalidConversion();
        if (minimumAmount == 0) revert ZeroAmount();
        postPricePerWeek = uint96(postRate);
        minimumFillPricePerWeek = uint96(fillRate);
        sdtWeiPerUsdc = sdtPerUsdc;
        minimumLeaseBoost = minimumAmount;
        postListingIfNoAcceptableOffer = listingFallback;
        emit SaleRatesSet(postRate, fillRate, sdtPerUsdc);
        emit MinimumLeaseBoostSet(minimumAmount);
        emit PostListingFallbackSet(listingFallback);
    }

    /// @notice Last completed UNIX/Thursday week, priced in SDT wei per 1e18 vlBoost per week.
    /// @dev Fail closed if that week's rewards are not checkpointed or global power is missing.
    function aladdinLastEpochRate() public view returns (uint256 week, uint256 sdtWeiPerBoostWeek) {
        week = (block.timestamp / WEEK) * WEEK - WEEK;
        (, uint128 checkpointTime) = ALADDIN.lastSDTReward();
        if (checkpointTime < week + WEEK) revert StaleAladdinEpoch();
        uint256 totalPower = ALADDIN.historyBoosts(address(0), week);
        if (totalPower == 0) revert NoAladdinDelegations();
        sdtWeiPerBoostWeek = Math.mulDiv(ALADDIN.weeklyRewards(week), PRECISION, totalPower);
    }

    function aladdinMinimumPriceInSDT() public view returns (uint256) {
        (, uint256 rate) = aladdinLastEpochRate();
        return Math.mulDiv(rate, MIN_ALADDIN_PREMIUM_BPS, BPS, Math.Rounding.Ceil);
    }

    /// @notice Arithmetic average of weekly annualized SDT-on-vlBoost rates.
    /// @dev Read-only historical indicator; sale guards use ONLY the last completed epoch.
    function aladdinAverageAprBps(uint256 weeksBack) external view returns (uint256) {
        if (weeksBack == 0 || weeksBack > 12) revert InvalidDuration();
        uint256 week = (block.timestamp / WEEK) * WEEK - WEEK;
        (, uint128 lastCheckpoint) = ALADDIN.lastSDTReward();
        if (lastCheckpoint < week + WEEK) revert StaleAladdinEpoch();
        uint256 sumRate;
        for (uint256 i; i < weeksBack; ++i) {
            uint256 totalPower = ALADDIN.historyBoosts(address(0), week);
            if (totalPower == 0) revert NoAladdinDelegations();
            sumRate += Math.mulDiv(ALADDIN.weeklyRewards(week), PRECISION, totalPower);
            week -= WEEK;
        }
        return Math.mulDiv(sumRate, 365 days * BPS, PRECISION * WEEK * weeksBack);
    }

    /// @notice SDT-equivalent value of USDC-denominated price per 1e18 boost per week.
    function priceInSDT(uint256 pricePerWeek) public view returns (uint256) {
        if (sdtWeiPerUsdc == 0) revert InvalidConversion();
        return Math.mulDiv(pricePerWeek, sdtWeiPerUsdc, USDC_UNIT);
    }

    /// @notice Validated posting or fill price. The raw configured prices remain readable.
    function salePricePerWeek(bool fill) public view returns (uint256 price) {
        price = fill ? minimumFillPricePerWeek : postPricePerWeek;
        if (price == 0) revert InvalidPriceRange();
        uint256 fee = MARKETPLACE().feeBps();
        if (fee >= BPS || Math.mulDiv(priceInSDT(price), BPS - fee, BPS) < aladdinMinimumPriceInSDT())
            revert BelowAladdinPremium();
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
        _checkLeaseAmount(boostAmount);
        pricePerWeek = salePricePerWeek(false);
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
        (uint256 price, uint256 end, uint256 due) = quoteLease(boostAmount, durationWeeks);
        if (due > maxPayment) revert MaximumPaymentExceeded();
        payment = due;
        endtime = end;
        if (payment == 0) revert ZeroAmount();
        IERC20(USDC).safeTransferFrom(msg.sender, address(LOCKER), payment);
        LOCKER.forwardRevenue();
        _execute(BoostAction.Delegate, abi.encode(BoostLane.Merchant, boostAmount, endtime, recipient));
        emit DirectLease(msg.sender, recipient, USDC, boostAmount, price, payment, endtime);
    }

    /// @notice Create (id zero), update, or cancel (existing id and zero amount) a listing.
    function manageListing(uint256 id, uint256 amount, uint256 minDuration,
        uint256 maxDuration, uint256 expiry) external nonReentrant returns (uint256) {
        _checkOperator();
        return _manageListing(id, amount, minDuration, maxDuration, expiry);
    }

    function _manageListing(uint256 id, uint256 amount, uint256 minDuration,
        uint256 maxDuration, uint256 expiry) private returns (uint256) {
        uint256 price;
        if (id == 0) {
            _checkLeaseAmount(amount);
            if (minDuration == 0 || maxDuration < minDuration || maxDuration > MAX_MARKETPLACE_LISTING_WEEKS)
                revert InvalidDuration();
            price = salePricePerWeek(false);
        } else if (amount != 0) price = salePricePerWeek(false);
        uint256 result = _execute(BoostAction.Listing, abi.encode(id, amount, price, minDuration, maxDuration, expiry));
        if (id == 0) emit MarketplaceListingCreated(result, USDC, amount, price);
        else if (amount != 0) emit MarketplaceListingUpdated(id, amount, price);
        else emit MarketplaceListingCancelled(id);
        return result;
    }

    /// @dev A live offer is read once per attempted fill. All fee and Aladdin
    ///      price reads are shared between offer approval and the fill-rate floor.
    function _acceptableOffer(IBoostMarketplace.BuyOffer memory offer, uint256 amount)
        internal view returns (bool acceptable, uint256 marketFee, uint256 aladdinMin)
    {
        if (offer.buyer == address(0) || offer.expiry <= block.timestamp
            || offer.paymentToken != USDC || offer.amount < offer.filled
            || amount == 0 || uint256(offer.amount) - uint256(offer.filled) < amount) return (false, 0, 0);
        if (offer.duration == 0 || offer.duration > MAX_REQUEST_WEEKS) return (false, 0, 0);
        uint256 endtime = Math.ceilDiv(block.timestamp + uint256(offer.duration) * WEEK, WEEK) * WEEK;
        if (endtime - block.timestamp > MAX_LEASE_SECONDS) return (false, 0, 0);
        if (minimumFillPricePerWeek == 0 || sdtWeiPerUsdc == 0
            || offer.pricePerWeek < minimumFillPricePerWeek) return (false, 0, 0);
        marketFee = MARKETPLACE().feeBps();
        if (marketFee >= BPS) return (false, marketFee, 0);
        aladdinMin = aladdinMinimumPriceInSDT();
        uint256 netSDT = Math.mulDiv(priceInSDT(offer.pricePerWeek), BPS - marketFee, BPS);
        acceptable = netSDT >= aladdinMin;
    }

    /// @dev Retains the independent 10% Aladdin premium requirement for the
    ///      owner's minimum fill *threshold*, using the already-read fee/rate.
    function _checkFillFloor(uint256 marketFee, uint256 aladdinMin) private view {
        uint256 price = minimumFillPricePerWeek;
        if (price == 0) revert InvalidPriceRange();
        if (marketFee >= BPS
            || Math.mulDiv(priceInSDT(price), BPS - marketFee, BPS) < aladdinMin)
            revert BelowAladdinPremium();
    }

    function _acceptOffer(uint256 offerId, uint256 fillAmount, uint256 minTotalPayment,
        uint256 maxEffectiveDuration, uint256 pricePerWeek, bool daoSale) private returns (uint256 revenueAmount) {
        if (!daoSale && (maxEffectiveDuration == 0 || maxEffectiveDuration > MAX_LEASE_SECONDS))
            maxEffectiveDuration = MAX_LEASE_SECONDS;
        revenueAmount = _execute(BoostAction.FillOffer,
            abi.encode(offerId, fillAmount, minTotalPayment, maxEffectiveDuration, daoSale));
        emit MarketplaceOfferFilled(offerId, fillAmount, pricePerWeek);
    }

    /// @notice DAO and admin reserved allocations use the same delegation path.
    function delegateReservedBoost(BoostLane lane, uint256 amount, uint256 endtime, address recipient)
        external nonReentrant returns (uint256) {
        if (lane == BoostLane.Dao) {
            if (msg.sender != LOCKER.owner()) revert UnauthorizedLane();
        } else if (lane == BoostLane.Admin) {
            if (msg.sender != LOCKER.admin()) revert UnauthorizedLane();
        } else revert UnauthorizedLane();
        return _execute(BoostAction.Delegate, abi.encode(lane, amount, endtime, recipient));
    }

    /// @notice Anyone may release expired commitments in any lane, individually or in a batch.
    function releaseBoostCommitments(BoostLane lane, uint256[] calldata ids) external nonReentrant {
        BoostCall[] memory calls = new BoostCall[](ids.length);
        for (uint256 j; j < ids.length; ++j) calls[j] = BoostCall(BoostAction.Release, abi.encode(lane, ids[j]));
        LOCKER.merchantExecute(calls);
    }

    function _delegateAladdinBoost(uint256 amount, uint256 endtime)
        internal returns (uint256 commitmentId) {
        uint256 aligned = endtime / WEEK * WEEK;
        _checkEndtime(aligned);
        commitmentId = _execute(BoostAction.Delegate, abi.encode(BoostLane.Merchant, amount, aligned, address(ALADDIN)));
        emit AladdinDelegationSelected(commitmentId, amount, aligned);
    }

    /// @notice Public profitable fills; keeper-controlled best route or Aladdin delegation;
    ///         DAO fills retain their reserved capacity and treasury revenue destination.
    ///         Explicit listing management uses manageListing; Best may select it as a fallback.
    function executeRoute(Route mode, RouteParams calldata p)
        external nonReentrant returns (Route route, uint256 referenceId, uint256 revenueAmount) {
        if (mode == Route.DaoFill) {
            if (msg.sender != LOCKER.owner()) revert UnauthorizedLane();
            IBoostMarketplace.BuyOffer memory offer = MARKETPLACE().getOffer(p.offerId);
            revenueAmount = _acceptOffer(p.offerId, p.amount, p.minPayment,
                p.maxEffectiveDuration, offer.pricePerWeek, true);
            emit RouteSelected(mode, p.offerId, p.amount);
            return (mode, p.offerId, revenueAmount);
        }
        if (mode != Route.FillOffer) _checkOperator();
        if (mode == Route.FillOffer && p.offerId == 0) revert OfferBelowCurrentRate();
        if (mode == Route.FillOffer || (mode == Route.Best && p.offerId != 0)) {
            _checkLeaseAmount(p.amount);
            IBoostMarketplace.BuyOffer memory offer = MARKETPLACE().getOffer(p.offerId);
            (bool acceptable, uint256 marketFee, uint256 aladdinMin) = _acceptableOffer(offer, p.amount);
            if (acceptable) {
                _checkFillFloor(marketFee, aladdinMin);
                revenueAmount = _acceptOffer(p.offerId, p.amount, p.minPayment,
                    mode == Route.Best ? MAX_LEASE_SECONDS : p.maxEffectiveDuration, offer.pricePerWeek, false);
                emit RouteSelected(Route.FillOffer, p.offerId, p.amount);
                return (Route.FillOffer, p.offerId, revenueAmount);
            }
            if (mode == Route.FillOffer) revert OfferBelowCurrentRate();
        }
        if (mode == Route.PostListing || (mode == Route.Best && postListingIfNoAcceptableOffer && postPricePerWeek != 0)) {
            referenceId = _manageListing(0, p.amount, p.minListingWeeks, p.maxListingWeeks, p.listingExpiry);
            route = Route.PostListing;
        } else {
            _checkLeaseAmount(p.amount);
            referenceId = _delegateAladdinBoost(p.amount, p.aladdinEndtime);
            route = Route.DelegateAladdin;
        }
        emit RouteSelected(route, referenceId, p.amount);
    }
}
