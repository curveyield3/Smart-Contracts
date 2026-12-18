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
import {Ownable2StepUpgradeable} from "@openzeppelin-5/contracts-upgradeable/access/Ownable2StepUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin-5/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin-5/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IVlSDT, IVlBoost, IFeeDistributor, IBoostMarketplace} from "./interfaces/IStakeDao.sol";
import {ICurveYieldVlSDTToken, BoostLane} from "./interfaces/ICurveYield.sol";

interface IAladdinVlSDTDelegation {
    function boost(uint256 amount, uint256 endtime, address rewardShareRecipient) external;
    function claim(address user, address rewardRecipient) external returns (uint256 claimedSDT);
}

interface IAladdinRewardHistory {
    function weeklyRewards(uint256 week) external view returns (uint256);
    function historyBoosts(address user, uint256 week) external view returns (uint256);
    function lastSDTReward() external view returns (uint128 balance, uint128 timestamp);
}

/// @notice Single vlSDT custodian and boost seller: stake SDT, protect DAO boost, and forward unreserved revenue.
/// @dev Revenue is transferred directly to the staking contract.
contract CurveYieldVlSDTLocker is Ownable2StepUpgradeable, ReentrancyGuardUpgradeable, UUPSUpgradeable {
    using SafeERC20 for IERC20;

    uint256 private constant BPS = 10_000;
    uint16 private constant MAX_POL_DEPOSIT_SHARE_BPS = 3_000;
    uint256 private constant DAO_BOOST_BPS = 1_500;
    uint256 private constant WEEK = 7 days;
    uint256 private constant MAX_BOOST_DURATION_WEEKS = 13;
    uint256 private constant MAX_MARKETPLACE_LISTING_WEEKS = 11;
    address private constant ALADDIN_DELEGATION = 0x322c76e1205dE5ee4146e40644563B482B1CDA43;

    uint256 private constant PRECISION = 1e18;
    uint256 private constant MIN_ALADDIN_PREMIUM_BPS = 11_000;
    uint256 private constant MAX_LEASE_SECONDS = 90 days;
    uint256 private constant MAX_REQUEST_WEEKS = 12;
    address private constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    uint256 private constant USDC_UNIT = 1e6;

    IERC20 private SDT;
    IERC20 private USDC_REWARD_TOKEN;
    IVlSDT private VLSDT;
    IVlBoost private VLBOOST;
    IFeeDistributor private VLSDT_FEE_DISTRIBUTOR_USDC;
    IFeeDistributor private VLSDT_FEE_DISTRIBUTOR_SDT;
    IBoostMarketplace private BOOST_MARKETPLACE;
    uint256 private listingId;
    ICurveYieldVlSDTToken private CYVLSDT;

    address private cyvlSdtPoLContract;
    uint16 private poLDepositShareBps;
    address private revenueStaking;
    address private salePolicyManager;
    address private daoDelegation;
    bool private systemConfigured;

    // The existing duration ceiling permits at most 14 distinct future week boundaries.
    uint256 private constant EXPIRY_SLOTS = MAX_BOOST_DURATION_WEEKS + 1;
    struct BoostExpiry { uint256 endtime; uint256 amount; }
    mapping(uint256 => BoostExpiry) private daoExpiries;

    uint96 private postPricePerWeek;
    uint256 private sdtWeiPerUsdc;
    uint256 private minimumLeaseBoost;
    uint16 private listingShareBps;

    // 1–1000 = tenths of a percent; larger amounts are exact token wei.
    struct DelegationConfig { uint256 amount; uint8 durationWeeks; bool useAvailableCapacity; }
    DelegationConfig[] private schedule;
    mapping(uint256 => uint256) private delegationExpiry;

    struct SaleState {
        IBoostMarketplace market;
        uint256 cap;
        uint256 available;
        uint256 baseRate;
        uint256 listingId;
    }

    error ZeroAddress();
    error ZeroAmount();
    error NotConfigured();
    error OnlyDaoDelegation();
    error OnlySalePolicyManager();
    error SalesDisabled();
    error InvalidBoostDuration();
    error InsufficientBoostCapacity();
    error InvalidBoostLane();
    error InvalidPoLShare();
    error InvalidRevenueToken();
    error InvalidStakeAmount();
    error InvalidFeeDistributor();

    error InvalidPriceRange();
    error InvalidDuration();
    error DeadlineExpired();
    error MaximumPaymentExceeded();
    error InvalidOffer();
    error BelowMinimumLease();
    error StaleAladdinEpoch();
    error NoAladdinDelegations();
    error InvalidConversion();

    event SalePolicySet(uint256 postPricePerWeek, uint256 sdtWeiPerUsdc,
        uint256 minimumBoost, uint16 listingShareBps, uint256 scheduleLength);
    event DirectLease(address indexed buyer, address indexed recipient, address indexed paymentToken,
        uint256 boostAmount, uint256 pricePerWeek, uint256 payment, uint256 endtime);
    event AladdinDelegationSelected(uint256 indexed endtime, uint256 amount);

    event AddressesConfigured(address indexed staking, address indexed saleManager, address indexed marketplace,
        address daoDelegate, bool marketplaceApproved);
    event PoLDepositShareSet(uint16 shareBps, address indexed recipient);
    event PoLDepositSent(uint256 amount);
    event Deposited(address indexed caller, address indexed receiver, uint256 minted);
    event RevenueForwarded(address indexed token, uint256 amount);
    event RevenueClaimed(uint256 usdc, uint256 sdt);
    event AladdinBoostDelegated(uint256 indexed endtime, uint256 amount);
    event BoostDelegated(address indexed operator, address indexed recipient, uint256 amount, uint256 endtime);
    event MarketplaceListingCreated(uint256 indexed listingId, address indexed paymentToken, uint256 amount, uint256 price);
    event MarketplaceListingUpdated(uint256 indexed listingId, uint256 amount, uint256 price);
    event MarketplaceListingCancelled(uint256 indexed listingId);
    event BoostCommitted(uint8 indexed lane, uint256 indexed endtime, uint256 amount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address initialOwner_, address sdt_, address vlSdt_,
        address vlBoost_, address vlSdtFeeDistributorUsdc_,
        address vlSdtFeeDistributorSdt_, address boostMarketplace_, address cyvlSdt_
    ) external initializer {
        __Ownable_init(initialOwner_);
        __Ownable2Step_init();
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();
        if (sdt_ == address(0) || vlSdt_ == address(0) || vlBoost_ == address(0)
            || vlSdtFeeDistributorUsdc_ == address(0)
            || vlSdtFeeDistributorSdt_ == address(0) || boostMarketplace_ == address(0)
            || cyvlSdt_ == address(0)) revert ZeroAddress();
        address usdcRewardToken = IFeeDistributor(vlSdtFeeDistributorUsdc_).REWARD_TOKEN();
        if (usdcRewardToken == address(0) || IFeeDistributor(vlSdtFeeDistributorSdt_).REWARD_TOKEN() != sdt_)
            revert InvalidFeeDistributor();
        SDT = IERC20(sdt_);
        USDC_REWARD_TOKEN = IERC20(usdcRewardToken);
        VLSDT = IVlSDT(vlSdt_);
        VLBOOST = IVlBoost(vlBoost_);
        VLSDT_FEE_DISTRIBUTOR_USDC = IFeeDistributor(vlSdtFeeDistributorUsdc_);
        VLSDT_FEE_DISTRIBUTOR_SDT = IFeeDistributor(vlSdtFeeDistributorSdt_);
        BOOST_MARKETPLACE = IBoostMarketplace(boostMarketplace_);
        minimumLeaseBoost = 1e18;
        CYVLSDT = ICurveYieldVlSDTToken(cyvlSdt_);
        // This approval is set once from the initialized proxy, not from the implementation.
        SDT.forceApprove(vlSdt_, type(uint256).max);
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}

    modifier configured() { if (!systemConfigured) revert NotConfigured(); _; }
    modifier salesActive() { if (salePolicyManager == address(0)) revert SalesDisabled(); _; }

    /// @notice Initial configuration and subsequent address updates share one path.
    function configureAddresses(address staking, address saleManager,
        address marketplace, bool approved, address daoDelegate) external onlyOwner nonReentrant {
        if (daoDelegate != address(0) && daoDelegate == saleManager) revert InvalidBoostLane();
        if (marketplace == address(0)) revert ZeroAddress();
        if (!systemConfigured) {
            if (staking == address(0) || saleManager == address(0)) revert ZeroAddress();
            systemConfigured = true;
        }
        revenueStaking = staking;
        salePolicyManager = saleManager;
        if (daoDelegation != daoDelegate) daoDelegation = daoDelegate;
        address previousMarket = address(BOOST_MARKETPLACE);
        if (!approved || previousMarket != marketplace) _cancelListing();
        if (previousMarket != marketplace) {
            if (VLBOOST.isOperator(address(this), previousMarket)) VLBOOST.setOperator(previousMarket, false);
            BOOST_MARKETPLACE = IBoostMarketplace(marketplace);
        }
        if (VLBOOST.isOperator(address(this), marketplace) != approved)
            VLBOOST.setOperator(marketplace, approved);
        emit AddressesConfigured(staking, saleManager, marketplace, daoDelegate, approved);
    }

    function setPoLDepositShare(uint16 shareBps, address recipient) external onlyOwner {
        if (shareBps > MAX_POL_DEPOSIT_SHARE_BPS) revert InvalidPoLShare();
        if (shareBps != 0 && recipient == address(0)) revert ZeroAddress();
        poLDepositShareBps = shareBps;
        cyvlSdtPoLContract = recipient;
        emit PoLDepositShareSet(shareBps, recipient);
    }

    /// @notice Deposit SDT: send PoL allocation as SDT, stake the remainder, mint 1 cyvlSDT per SDT.
    /// @dev SDT allocated to PoL is not redeemable vlSDT backing.
    function deposit(uint256 amount, address receiver) external configured nonReentrant returns (uint256 minted) {
        if (amount == 0) revert ZeroAmount();
        if (receiver == address(0)) revert ZeroAddress();
        SDT.safeTransferFrom(msg.sender, address(this), amount);
        // Floor(amount * shareBps / BPS) without overflowing a uint256 product.
        // shareBps <= 3,000: the quotient and remainder products both fit.
        uint256 shareBps = poLDepositShareBps;
        uint256 pol = (amount / BPS) * shareBps + ((amount % BPS) * shareBps) / BPS;
        if (pol != 0) {
            SDT.safeTransfer(cyvlSdtPoLContract, pol);
            emit PoLDepositSent(pol);
        }
        // The configured PoL share is at most 30%; positive amount always leaves positive net.
        uint256 net = amount - pol;
        uint256 beforeBalance = VLSDT.balanceOf(address(this));
        VLSDT.stake(net, address(this));
        if (VLSDT.balanceOf(address(this)) - beforeBalance != net) revert InvalidStakeAmount();
        minted = amount;
        CYVLSDT.mint(receiver, minted);
        emit Deposited(msg.sender, receiver, minted);
    }

    /// @notice Forward held SDT and USDC, optionally claiming rewards first.
    function claimAndForwardRevenue(bool claimFirst) external configured nonReentrant
        returns (uint256 usdcSent, uint256 sdtSent) {
        if (!claimFirst) return _forwardHeldRevenue();
        VLSDT_FEE_DISTRIBUTOR_USDC.claim();
        VLSDT_FEE_DISTRIBUTOR_SDT.claim();
        try IAladdinVlSDTDelegation(ALADDIN_DELEGATION).claim(address(this), address(this)) returns (uint256) {} catch {}
        (usdcSent, sdtSent) = _forwardHeldRevenue();
        emit RevenueClaimed(usdcSent, sdtSent);
    }

    function _forwardHeldRevenue() private returns (uint256 usdc, uint256 sdt) {
        usdc = USDC_REWARD_TOKEN.balanceOf(address(this));
        sdt = SDT.balanceOf(address(this));
        if (usdc != 0) _notifyStaking(address(USDC_REWARD_TOKEN), usdc);
        if (sdt != 0) _notifyStaking(address(SDT), sdt);
    }

    function _notifyStaking(address token, uint256 amount) private {
        IERC20(token).safeTransfer(revenueStaking, amount);
        emit RevenueForwarded(token, amount);
    }

    /// @notice Only DAO delegations with a future native expiry consume reserved capacity.
    function _daoCommitted() private view returns (uint256 amount) {
        for (uint256 i; i < EXPIRY_SLOTS; ++i) {
            BoostExpiry storage expiry = daoExpiries[i];
            if (expiry.endtime > block.timestamp) amount += expiry.amount;
        }
    }

    /// @notice Raw unleased capacity. Marketplace reservations are enforced at the custody boundary.
    struct LockerConfig {
        address sdt;
        address usdc;
        address vlSdt;
        address sdtDistributor;
        address usdcDistributor;
        address token;
        address polRecipient;
        uint16 polDepositShareBps;
        address staking;
        address dao;
        bool configured;
    }

    function lockerConfig() external view returns (LockerConfig memory c) {
        c.sdt = address(SDT);
        c.usdc = address(USDC_REWARD_TOKEN);
        c.vlSdt = address(VLSDT);
        c.sdtDistributor = address(VLSDT_FEE_DISTRIBUTOR_SDT);
        c.usdcDistributor = address(VLSDT_FEE_DISTRIBUTOR_USDC);
        c.token = address(CYVLSDT);
        c.polRecipient = cyvlSdtPoLContract;
        c.polDepositShareBps = poLDepositShareBps;
        c.staking = revenueStaking;
        c.dao = daoDelegation;
        c.configured = systemConfigured;
    }

    function marketState() external view returns (address marketplace, uint256 managedListingId,
        address saleManager, address vlBoost) {
        return (address(BOOST_MARKETPLACE), listingId, salePolicyManager, address(VLBOOST));
    }

    function boostCapacity(BoostLane lane) public view returns (uint256 cap, uint256 used, uint256 available) {
        uint256 total = VLSDT.balanceOf(address(this));
        uint256 delegated = VLBOOST.delegatedOut(address(this));
        uint256 free = total > delegated ? total - delegated : 0;
        uint256 daoUsed = _daoCommitted();
        uint256 bps;
        if (lane == BoostLane.Merchant) {
            bps = BPS - DAO_BOOST_BPS;
            used = delegated > daoUsed ? delegated - daoUsed : 0;
        } else if (lane == BoostLane.Dao) {
            bps = DAO_BOOST_BPS;
            used = daoUsed;
        } else revert InvalidBoostLane();
        cap = Math.mulDiv(total, bps, BPS);
        if (used < cap) available = Math.min(cap - used, free);
    }

    function _checkCapacity(BoostLane lane, uint256 amount) private view {
        if (amount == 0) revert ZeroAmount();
        (,,uint256 available) = boostCapacity(lane);
        if (lane == BoostLane.Merchant) available = _marketAvailable(available, 0);
        if (amount > available) revert InsufficientBoostCapacity();
    }

    function _recordDao(uint256 amount, uint256 expiry) private {
        // Live expiries cannot collide within the duration ceiling.
        BoostExpiry storage bucket = daoExpiries[(expiry / WEEK) % EXPIRY_SLOTS];
        if (bucket.endtime == expiry) bucket.amount += amount;
        else {
            bucket.endtime = expiry;
            bucket.amount = amount;
        }
        emit BoostCommitted(uint8(BoostLane.Dao), expiry, amount);
    }

    function _delegate(BoostLane lane, uint256 amount, uint256 endtime, address recipient) private returns (uint256 expiry) {
        if (recipient == address(0)) revert ZeroAddress();
        bool aladdin = lane == BoostLane.Merchant && recipient == ALADDIN_DELEGATION;
        uint256 ceiling = aladdin ? (block.timestamp / WEEK + 26) * WEEK
            : Math.ceilDiv(block.timestamp + MAX_BOOST_DURATION_WEEKS * WEEK, WEEK) * WEEK;
        if (endtime <= block.timestamp || endtime > ceiling) revert InvalidBoostDuration();
        _checkCapacity(lane, amount);
        expiry = endtime / WEEK * WEEK;
        if (lane == BoostLane.Dao) _recordDao(amount, expiry);
        if (aladdin) {
            if (endtime % WEEK != 0) revert InvalidBoostDuration();
            if (!VLBOOST.isOperator(address(this), ALADDIN_DELEGATION))
                VLBOOST.setOperator(ALADDIN_DELEGATION, true);
            IAladdinVlSDTDelegation(ALADDIN_DELEGATION).boost(amount, endtime, address(this));
            emit AladdinBoostDelegated(expiry, amount);
        } else {
            VLBOOST.boost(address(this), amount, endtime, recipient);
        }
        if (lane == BoostLane.Merchant) emit BoostDelegated(address(this), recipient, amount, expiry);
    }

    function _cancelListing() private {
        uint256 id = listingId;
        if (id == 0) return;
        _clearListing(id, BOOST_MARKETPLACE.getListing(id).seller != address(0));
    }

    function _clearListing(uint256 id, bool live) private {
        delete listingId;
        if (live) BOOST_MARKETPLACE.cancelListing(id);
    }

    function _marketAvailable(uint256 available, uint256 resizeable) private view returns (uint256) {
        uint256 other = BOOST_MARKETPLACE.committedBalance(address(this)) - resizeable;
        return available > other ? available - other : 0;
    }

    /// @notice Delegate from the separately authorized DAO lane.
    function executeBoost(uint256 amount, uint256 endtime, address recipient)
        external configured nonReentrant returns (uint256 expiry) {
        if (msg.sender != daoDelegation) revert OnlyDaoDelegation();
        return _delegate(BoostLane.Dao, amount, endtime, recipient);
    }

    function _resizeListing(uint256 desired, uint256 price) private {
        uint256 id = listingId;
        IBoostMarketplace market = BOOST_MARKETPLACE;
        uint256 maxWeeks;
        if (desired != 0 && VLBOOST.isOperator(address(this), address(market))) {
            maxWeeks = Math.min(MAX_MARKETPLACE_LISTING_WEEKS, market.maxDurationWeeks());
            if (maxWeeks == 0 || desired < market.minOrderAmount()) desired = 0;
        } else desired = 0;
        IBoostMarketplace.SellListing memory current;
        if (id != 0) current = market.getListing(id);
        bool live = current.seller != address(0);
        if (live && (desired == 0 || current.maxDuration != maxWeeks)) {
            _clearListing(id, true);
            emit MarketplaceListingCancelled(id);
            live = false;
            id = 0;
        }
        if (desired == 0) {
            if (id != 0) _clearListing(id, false);
            return;
        }
        if (!live) {
            _checkCapacity(BoostLane.Merchant, desired);
            address token = address(USDC_REWARD_TOKEN);
            listingId = market.createListing(desired, price, 1, maxWeeks, token, 0);
            emit MarketplaceListingCreated(listingId, token, desired, price);
        } else {
            uint256 total = desired + current.filled;
            if (total != current.amount || price != current.pricePerWeek) {
                market.updateListing(id, total, price);
                (,,uint256 available) = boostCapacity(BoostLane.Merchant);
                if (market.committedBalance(address(this)) > available) revert InsufficientBoostCapacity();
                emit MarketplaceListingUpdated(id, total, price);
            }
        }
    }

    /// @notice Configure the minimum rate, conversion, minimum lease and listed share of available boost.
    function setSalePolicy(uint256 postRate, uint256 sdtPerUsdc,
        uint256 minimumAmount, uint16 shareBps, DelegationConfig[] calldata delegations) external configured nonReentrant {
        if (msg.sender != salePolicyManager) revert OnlySalePolicyManager();
        if (postRate == 0 || postRate > type(uint96).max || shareBps > BPS) revert InvalidPriceRange();
        if (sdtPerUsdc == 0) revert InvalidConversion();
        if (minimumAmount == 0) revert ZeroAmount();
        postPricePerWeek = uint96(postRate);
        sdtWeiPerUsdc = sdtPerUsdc;
        minimumLeaseBoost = minimumAmount;
        listingShareBps = shareBps;
        delete schedule;
        for (uint256 i; i < delegations.length; ++i) {
            DelegationConfig calldata d = delegations[i];
            if (d.amount == 0) revert ZeroAmount();
            if (d.durationWeeks < 6 || d.durationWeeks > 26) revert InvalidDuration();
            schedule.push(d);
        }
        // Expiries are deliberately independent of the editable schedule.
        emit SalePolicySet(postRate, sdtPerUsdc, minimumAmount, shareBps, delegations.length);
        _refresh();
    }

    /// @notice Sum of weekly rates for the four completed, checkpointed pricing epochs.
    function _aladdinRateSum() private view returns (uint256 sumRate) {
        uint256 week = (block.timestamp / WEEK) * WEEK - WEEK;
        (, uint128 checkpointTime) = IAladdinRewardHistory(ALADDIN_DELEGATION).lastSDTReward();
        if (checkpointTime < week + WEEK) revert StaleAladdinEpoch();
        for (uint256 i; i < 4; ++i) {
            uint256 epoch = week - i * WEEK;
            uint256 totalPower = IAladdinRewardHistory(ALADDIN_DELEGATION).historyBoosts(address(0), epoch);
            if (totalPower == 0) revert NoAladdinDelegations();
            sumRate += Math.mulDiv(IAladdinRewardHistory(ALADDIN_DELEGATION).weeklyRewards(epoch), PRECISION, totalPower);
        }
    }

    /// @notice Existing premium over the arithmetic mean of the last four completed epochs.
    function _aladdinMinimumPriceInSDT() private view returns (uint256) {
        uint256 sumRate = _aladdinRateSum();
        return Math.mulDiv(sumRate, MIN_ALADDIN_PREMIUM_BPS, 4 * BPS, Math.Rounding.Ceil);
    }

    function salePolicy() external view returns (uint96 postRate, uint256 sdtPerUsdc,
        uint256 minimumBoost, uint16 listedShareBps, uint256 scheduleLength) {
        return (postPricePerWeek, sdtWeiPerUsdc, minimumLeaseBoost, listingShareBps, schedule.length);
    }

    function _salePricePerWeek(IBoostMarketplace marketplace) private view returns (uint256 price) {
        uint256 conversion = sdtWeiPerUsdc;
        if (conversion == 0) revert InvalidConversion();
        uint256 fee = marketplace.feeBps();
        if (fee >= BPS) revert InvalidPriceRange();
        uint256 floorSDT = Math.mulDiv(_aladdinMinimumPriceInSDT(), BPS, BPS - fee, Math.Rounding.Ceil);
        price = Math.max(postPricePerWeek, Math.mulDiv(floorSDT, USDC_UNIT, conversion, Math.Rounding.Ceil));
    }

    function _saleState() private view returns (SaleState memory state) {
        state.market = BOOST_MARKETPLACE;
        (state.cap,,state.available) = boostCapacity(BoostLane.Merchant);
        state.listingId = listingId;
        uint256 own;
        if (state.listingId != 0) {
            IBoostMarketplace.SellListing memory current = state.market.getListing(state.listingId);
            own = uint256(current.amount) - current.filled;
        }
        state.available = _marketAvailable(state.available, own);
        if (state.available != 0) state.baseRate = _salePricePerWeek(state.market);
    }

    function _price(SaleState memory state, uint256 amount) private pure returns (uint256) {
        uint256 utilization = Math.mulDiv(state.cap - (state.available - amount),
            PRECISION, state.cap, Math.Rounding.Ceil);
        return state.baseRate + Math.mulDiv(state.baseRate, utilization * utilization,
            PRECISION * PRECISION, Math.Rounding.Ceil);
    }

    /// @notice Read one schedule slot, including the expiry of retired slots.
    function delegationSlot(uint256 slot)
        external view returns (uint256 amount, uint8 durationWeeks, bool useAvailableCapacity, uint256 expiry) {
        expiry = delegationExpiry[slot];
        if (slot < schedule.length) {
            DelegationConfig storage config = schedule[slot];
            (amount, durationWeeks, useAvailableCapacity) = (config.amount, config.durationWeeks, config.useAvailableCapacity);
        }
    }

    /// @dev Plan in slot order using native free capacity; never resize active commitments.
    function _plan(SaleState memory state) private view returns (uint256[] memory amounts, uint256 allocated) {
        uint256 n = schedule.length;
        amounts = new uint256[](n);
        for (uint256 i; i < n && allocated < state.available; ++i) {
            if (delegationExpiry[i] > block.timestamp) continue;
            DelegationConfig storage d = schedule[i];
            uint256 remaining = state.available - allocated;
            uint256 amount = d.amount;
            if (amount <= 1000)
                amount = Math.mulDiv(d.useAvailableCapacity ? remaining : state.cap, amount, 1000);
            if (amount == 0 || amount > remaining) continue;
            amounts[i] = amount;
            allocated += amount;
        }
    }

    /// @dev The managed listing is resized before consuming its advertised capacity.
    function _renew(uint256[] memory amounts) private {
        for (uint256 i; i < amounts.length; ++i) {
            uint256 amount = amounts[i];
            if (amount == 0) continue;
            uint256 expiry = (block.timestamp / WEEK + schedule[i].durationWeeks) * WEEK;
            delegationExpiry[i] = expiry;
            _delegate(BoostLane.Merchant, amount, expiry, ALADDIN_DELEGATION);
            emit AladdinDelegationSelected(expiry, amount);
        }
    }

    function _refresh() private returns (uint256 baseRate, uint256 available) {
        SaleState memory state = _saleState();
        (uint256[] memory amounts, uint256 allocated) = _plan(state);
        _syncListing(state, allocated);
        _renew(amounts);
        return (state.baseRate, state.available - allocated);
    }

    /// @notice Renew eligible Aladdin slots and refresh the single public listing.
    function update() external configured salesActive nonReentrant returns (uint256 baseRate, uint256 available) {
        return _refresh();
    }

    function _syncListing(SaleState memory state, uint256 consumed) private {
        uint256 desired;
        if (listingShareBps != 0 && state.available > consumed) {
            desired = Math.mulDiv(state.available - consumed, listingShareBps, BPS);
            if (desired < minimumLeaseBoost) desired = 0;
        }
        if (desired == 0 && state.listingId == 0) return;
        _resizeListing(desired, desired == 0 ? 0 : _price(state, consumed + desired));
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
        SaleState memory state = _saleState();
        (, uint256 allocated) = _plan(state);
        return _quote(state, allocated, boostAmount, durationWeeks);
    }

    function _quote(SaleState memory state, uint256 allocated, uint256 boostAmount, uint256 durationWeeks)
        private view returns (uint256 pricePerWeek, uint256 endtime, uint256 totalPayment) {
        _checkLeaseAmount(boostAmount);
        if (boostAmount > state.available - allocated) revert InsufficientBoostCapacity();
        pricePerWeek = _price(state, allocated + boostAmount);
        endtime = _alignedEndtime(durationWeeks);
        totalPayment = Math.mulDiv(boostAmount, pricePerWeek * (endtime - block.timestamp), WEEK * PRECISION);
    }

    function leaseBoost(uint256 boostAmount, uint256 durationWeeks,
        address recipient, uint256 maxPayment, uint256 deadline)
        external configured salesActive nonReentrant returns (uint256 payment, uint256 endtime) {
        if (recipient == address(0)) revert ZeroAddress();
        // Aladdin's proxy is an internal route selector, never a direct lease buyer.
        if (recipient == ALADDIN_DELEGATION) revert InvalidOffer();
        if (block.timestamp > deadline) revert DeadlineExpired();
        SaleState memory state = _saleState();
        (uint256[] memory amounts, uint256 allocated) = _plan(state);
        (uint256 price, uint256 end, uint256 due) = _quote(state, allocated, boostAmount, durationWeeks);
        if (due > maxPayment) revert MaximumPaymentExceeded();
        payment = due;
        endtime = end;
        if (payment == 0) revert ZeroAmount();
        _syncListing(state, allocated + boostAmount);
        _renew(amounts);
        IERC20(USDC).safeTransferFrom(msg.sender, address(this), payment);
        _forwardHeldRevenue();
        _delegate(BoostLane.Merchant, boostAmount, endtime, recipient);
        emit DirectLease(msg.sender, recipient, USDC, boostAmount, price, payment, endtime);
    }
}
