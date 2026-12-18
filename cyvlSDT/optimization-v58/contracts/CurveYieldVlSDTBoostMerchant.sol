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
import {ICurveYieldvlSDTLocker, BoostLane} from "./interfaces/ICurveYield.sol";

/// @dev The Merchant owns the route policy and rate checks; Locker alone owns vlSDT voting power.
interface IMerchantOmniOracle {
    function price_oracle(address tokenIn, address tokenOut) external view returns (uint256);
}

interface IAladdinRewardHistory {
    function weeklyRewards(uint256 week) external view returns (uint256);
    function historyBoosts(address user, uint256 week) external view returns (uint256);
    function lastSDTReward() external view returns (uint128 balance, uint128 timestamp);
}

contract CurveYieldVlSDTBoostMerchant is Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 private constant WEEK = 7 days;
    uint256 private constant PRECISION = 1e18;
    uint256 private constant BPS = 10_000;
    uint256 private constant MIN_ALADDIN_PREMIUM_BPS = 11_000;
    uint256 private constant MAX_LEASE_SECONDS = 90 days;
    uint256 private constant MAX_REQUEST_WEEKS = 12;
    address private constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    uint256 private constant USDC_UNIT = 1e6;
    address private constant SDT = 0x73968b9a57c6E53d41345FD57a6E6ae27d6CDB2F;
    IMerchantOmniOracle private constant OMNI = IMerchantOmniOracle(0xA4a533025feF8d3446e7cB8A434824e1EE865b00);
    IAladdinRewardHistory private constant ALADDIN =
        IAladdinRewardHistory(0x322c76e1205dE5ee4146e40644563B482B1CDA43);

    // Configured minimum price and SDT conversion; dynamic Aladdin floor is applied on every quote.
    ICurveYieldvlSDTLocker public immutable LOCKER;
    uint96 private postPricePerWeek;
    uint256 private sdtWeiPerUsdc;
    uint256 private minimumLeaseBoost = 1e18;
    uint16 private listingShareBps;

    // 1–1000 = tenths of a percent; larger amounts are exact token wei.
    struct DelegationConfig { uint256 amount; uint8 durationWeeks; bool useAvailableCapacity; }
    DelegationConfig[] private schedule;
    mapping(uint256 => uint256) private delegationExpiry;

    // One slot: minimum, maximum, fixed-USDC mode. Zero word preserves the unset policy.
    uint256 private rateOverridePacked;

    function rateOverride() external view returns (uint96 minimum, uint96 maximum, bool enabled) {
        uint256 packed = rateOverridePacked;
        return (uint96(packed), uint96(packed >> 96), packed >> 192 != 0);
    }

    struct SaleState {
        uint256 cap;
        uint256 available;
        uint256 baseRate;
        uint256 rateSpread;
        uint256 listingId;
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

    event SalePolicySet(uint256 postPricePerWeek, uint256 sdtWeiPerUsdc,
        uint256 minimumBoost, uint16 listingShareBps, uint256 scheduleLength);
    event DirectLease(address indexed buyer, address indexed recipient, address indexed paymentToken,
        uint256 boostAmount, uint256 pricePerWeek, uint256 payment, uint256 endtime);
    event AladdinDelegationSelected(uint256 indexed endtime, uint256 amount);
    event RateOverrideSet(uint96 minimum, uint96 maximum, bool enabled);

    constructor(address initialOwner_, address locker_, address marketplace_)
        Ownable(initialOwner_)
    {
        if (initialOwner_ == address(0) || locker_ == address(0)
            || marketplace_ == address(0)) revert ZeroAddress();
        LOCKER = ICurveYieldvlSDTLocker(locker_);
        (address marketplace,,,) = LOCKER.marketState();
        if (marketplace != marketplace_) revert InvalidOffer();
    }

    /// @notice Configure the minimum rate, conversion, minimum lease and listed share of available boost.
    function setSalePolicy(uint256 postRate, uint256 sdtPerUsdc,
        uint256 minimumAmount, uint16 shareBps, DelegationConfig[] calldata delegations) external onlyOwner nonReentrant {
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
        (,, address merchant,) = LOCKER.marketState();
        if (merchant == address(this)) _refresh();
    }

    /// @notice Set weekly prices per whole vlBoost: true = raw USDC, false = Aladdin multiples (1000 = 1x).
    function setRateOverride(uint96 minimum, uint96 maximum, bool enabled) external onlyOwner nonReentrant {
        if (maximum == 0 || minimum > maximum || (!enabled && maximum > 9999)) revert InvalidPriceRange();
        rateOverridePacked = uint256(minimum) | (uint256(maximum) << 96) | (uint256(enabled ? 1 : 0) << 192);
        // Retire old public quotes without depending on a fresh Aladdin checkpoint.
        (, uint256 listingId, address merchant,) = LOCKER.marketState();
        if (listingId != 0 && merchant == address(this)) LOCKER.syncListing(0, 0);
        emit RateOverrideSet(minimum, maximum, enabled);
    }

    function _readAladdin(bytes memory input, uint256 offset) private view returns (bool valid, uint256 value) {
        (bool ok, bytes memory output) = address(ALADDIN).staticcall(input);
        if (!ok || output.length < offset + 32) return (false, 0);
        assembly ("memory-safe") { value := mload(add(add(output, 32), offset)) }
        valid = true;
    }

    /// @dev Price quotes average usable samples. The APR diagnostic requires complete history.
    function _aladdinRateSum(uint256 weeksBack, bool strict)
        private view returns (uint256 sumRate, uint256 samples)
    {
        uint256 weekEnd = (block.timestamp / WEEK) * WEEK;
        (, uint256 checkpointTime) = _readAladdin(abi.encodeCall(ALADDIN.lastSDTReward, ()), 32);
        for (uint256 i; i < weeksBack && weekEnd >= WEEK; ++i) {
            uint256 epoch = weekEnd - WEEK;
            if (checkpointTime >= weekEnd) {
                (, uint256 power) = _readAladdin(abi.encodeCall(ALADDIN.historyBoosts, (address(0), epoch)), 0);
                if (power != 0) {
                    (bool ok, uint256 rewards) = _readAladdin(abi.encodeCall(ALADDIN.weeklyRewards, (epoch)), 0);
                    if (ok) {
                        sumRate += Math.mulDiv(rewards, PRECISION, power);
                        ++samples;
                    }
                }
            } else if (strict) revert StaleAladdinEpoch();
            weekEnd = epoch;
        }
        if (strict && samples != weeksBack) revert NoAladdinDelegations();
    }

    /// @notice Arithmetic average of weekly annualized SDT-on-vlBoost rates.
    function aladdinAverageAprBps(uint256 weeksBack) external view returns (uint256) {
        if (weeksBack == 0 || weeksBack > 12) revert InvalidDuration();
        (uint256 sumRate,) = _aladdinRateSum(weeksBack, true);
        return Math.mulDiv(sumRate, 365 days * BPS, PRECISION * WEEK * weeksBack);
    }

    function salePolicy() external view returns (uint96 postRate, uint256 sdtPerUsdc,
        uint256 minimumBoost, uint16 listedShareBps, uint256 scheduleLength) {
        return (postPricePerWeek, sdtWeiPerUsdc, minimumLeaseBoost, listingShareBps, schedule.length);
    }

    /// @notice Current minimum weekly unit price under the selected pricing mode.
    function salePricePerWeek() external view returns (uint256 price) {
        (address marketplace,,,) = LOCKER.marketState();
        (price,) = _rateRange(IBoostMarketplace(marketplace));
    }

    function _rateRange(IBoostMarketplace marketplace) private view returns (uint256 price, uint256 spread) {
        uint256 packed = rateOverridePacked;
        uint256 low = uint96(packed);
        uint256 high = uint96(packed >> 96);
        if (packed >> 192 != 0) return (low, high - low);
        (uint256 sumRate, uint256 samples) = _aladdinRateSum(3, false);
        if (sumRate == 0) {
            // The configured historical route quotes SDT per USDC; take its reciprocal.
            uint256 sdtPerUsdc = OMNI.price_oracle(USDC, SDT);
            if (sdtPerUsdc == 0) revert InvalidConversion();
            uint256 usdcPerSdt = 1e36 / sdtPerUsdc;
            price = Math.mulDiv(usdcPerSdt, WEEK, 5 * 365 days * 1e12, Math.Rounding.Ceil);
            uint256 ceiling = Math.mulDiv(usdcPerSdt, WEEK, 2 * 365 days * 1e12);
            if (price == 0 || ceiling < price) revert InvalidPriceRange();
            return (price, ceiling - price);
        }
        uint256 conversion = sdtWeiPerUsdc;
        if (conversion == 0) revert InvalidConversion();
        uint256 fee = marketplace.feeBps();
        if (fee >= BPS) revert InvalidPriceRange();
        if (packed != 0) {
            uint256 denominator = samples * 1_000 * (BPS - fee);
            uint256 loSDT = Math.mulDiv(sumRate, low * BPS, denominator, Math.Rounding.Ceil);
            uint256 hiSDT = Math.mulDiv(sumRate, high * BPS, denominator, Math.Rounding.Ceil);
            price = Math.mulDiv(loSDT, USDC_UNIT, conversion, Math.Rounding.Ceil);
            return (price, Math.mulDiv(hiSDT, USDC_UNIT, conversion, Math.Rounding.Ceil) - price);
        }
        uint256 legacyMinSDT = Math.mulDiv(sumRate, MIN_ALADDIN_PREMIUM_BPS, samples * BPS, Math.Rounding.Ceil);
        uint256 floorSDT = Math.mulDiv(legacyMinSDT, BPS, BPS - fee, Math.Rounding.Ceil);
        price = Math.max(postPricePerWeek, Math.mulDiv(floorSDT, USDC_UNIT, conversion, Math.Rounding.Ceil));
        spread = price;
    }

    function _saleState() private view returns (SaleState memory state) {
        address marketplace;
        (marketplace,state.cap,state.available,state.listingId) = LOCKER.merchantSaleState();
        if (state.available != 0) (state.baseRate, state.rateSpread) = _rateRange(IBoostMarketplace(marketplace));
    }

    function _price(SaleState memory state, uint256 amount) private pure returns (uint256) {
        uint256 utilization = Math.mulDiv(state.cap - (state.available - amount),
            PRECISION, state.cap, Math.Rounding.Ceil);
        return state.baseRate + Math.mulDiv(state.rateSpread, utilization * utilization,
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
            LOCKER.executeBoost(amount, expiry, address(ALADDIN));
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
    function update() external nonReentrant returns (uint256 baseRate, uint256 available) {
        return _refresh();
    }

    function _syncListing(SaleState memory state, uint256 consumed) private {
        uint256 desired;
        if (listingShareBps != 0 && state.available > consumed) {
            desired = Math.mulDiv(state.available - consumed, listingShareBps, BPS);
            if (desired < minimumLeaseBoost) desired = 0;
        }
        if (desired == 0 && state.listingId == 0) return;
        LOCKER.syncListing(desired, desired == 0 ? 0 : _price(state, consumed + desired));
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
        external nonReentrant returns (uint256 payment, uint256 endtime) {
        if (recipient == address(0)) revert ZeroAddress();
        // Aladdin's proxy is an internal route selector, never a direct lease buyer.
        if (recipient == address(ALADDIN)) revert InvalidOffer();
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
        IERC20(USDC).safeTransferFrom(msg.sender, address(LOCKER), payment);
        LOCKER.forwardRevenue();
        LOCKER.executeBoost(boostAmount, endtime, recipient);
        emit DirectLease(msg.sender, recipient, USDC, boostAmount, price, payment, endtime);
    }

}
