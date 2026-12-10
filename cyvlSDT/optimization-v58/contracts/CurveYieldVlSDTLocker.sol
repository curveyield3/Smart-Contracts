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
import {IVlSDT, IVlBoost, IFeeDistributor, IStakeDaoRouter, IBoostMarketplace} from "./interfaces/IStakeDao.sol";
import {ICurveYieldVlSDTToken, ICurveYieldvlSDTStaking, BoostLane, BoostAction, BoostCall} from "./interfaces/ICurveYield.sol";

interface IAladdinVlSDTDelegation {
    function boost(uint256 amount, uint256 endtime, address rewardShareRecipient) external;
    function claim(address user, address rewardRecipient) external returns (uint256 claimedSDT);
}

/// @notice Single vlSDT custodian: stake SDT, protect DAO/admin boost, and forward unreserved revenue.
/// @dev Reward-tier splitting and LP-bribe diversion are exclusively performed by RevenueStaking.
contract CurveYieldVlSDTLocker is Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant BPS = 10_000;
    uint16 public constant MAX_POL_DEPOSIT_SHARE_BPS = 2_500;
    uint256 public constant DAO_BOOST_BPS = 1_000;
    uint256 public constant ADMIN_BOOST_BPS = 500;
    uint256 public constant WEEK = 7 days;
    uint256 public constant MAX_BOOST_DURATION_WEEKS = 13;
    address public constant ALADDIN_DELEGATION = 0x322c76e1205dE5ee4146e40644563B482B1CDA43;
    uint8 private constant CLAIM_DISTRIBUTORS_MODULE = 0x0c;
    uint8 private constant SWEEP_TOKENS_MODULE = 0x07;
    bytes4 private constant CLAIM_DISTRIBUTORS_SELECTOR = 0xb38aab9d;
    bytes4 private constant SWEEP_TOKENS_SELECTOR = 0x780469bb;

    IERC20 public SDT;
    IERC20 public USDC_REWARD_TOKEN;
    IVlSDT public VLSDT;
    IVlBoost public VLBOOST;
    IStakeDaoRouter public immutable STAKE_DAO_ROUTER;
    IFeeDistributor public immutable VLSDT_FEE_DISTRIBUTOR_USDC;
    IFeeDistributor public immutable VLSDT_FEE_DISTRIBUTOR_SDT;
    IBoostMarketplace public BOOST_MARKETPLACE;
    ICurveYieldVlSDTToken public CYVLSDT;

    address public treasuryReceiver;
    address public cyvlSdtPoLContract;
    uint16 public poLDepositShareBps;
    address public revenueStaking;
    address public boostMerchant;
    bool public systemConfigured;
    uint256 public grossSDTPrincipalForBase;

    struct BoostCommitment { uint128 amount; uint64 endtime; bool active; }
    mapping(BoostLane => uint256) public committedBoost;
    mapping(BoostLane => uint256) public lastCommitmentId;
    mapping(BoostLane => mapping(uint256 => BoostCommitment)) public boostCommitments;

    error ZeroAddress();
    error ZeroAmount();
    error NotConfigured();
    error AlreadyConfigured();
    error OnlyBoostMerchant();
    error InvalidBoostDuration();
    error InsufficientBoostCapacity();
    error CommitmentNotExpired();
    error InvalidCommitment();
    error InvalidBoostLane();
    error InvalidPoLShare();
    error InvalidRevenueToken();
    error InvalidStakeAmount();
    error InvalidFeeDistributor();
    error ValueTooLarge();

    event SystemConfigured(address indexed staking, address indexed merchant);
    event RevenueStakingRebound(address indexed previous, address indexed next);
    event BoostMerchantRebound(address indexed previous, address indexed next);
    event CyvlSDTRebound(address indexed previous, address indexed next);
    event BoostMarketplaceRebound(address indexed previous, address indexed next);
    event TreasuryReceiverSet(address indexed prior, address indexed next);
    event PoLDepositShareSet(uint16 shareBps, address indexed recipient);
    event PoLDepositSent(uint256 amount);
    event Deposited(address indexed caller, address indexed receiver, uint256 minted);
    event BasePrincipalUpdated(uint256 value);
    event RevenueForwarded(address indexed token, uint256 amount);
    event RevenueClaimed(uint256 usdc, uint256 sdt);
    event AladdinBoostDelegated(uint256 indexed commitmentId, uint256 amount, uint256 endtime);
    event BoostDelegated(address indexed operator, address indexed recipient, uint256 amount, uint256 endtime);
    event MarketplaceOperatorSet(bool approved);
    event BoostCommitmentCreated(uint8 indexed lane, uint256 indexed id, uint256 amount, uint256 endtime);
    event BoostCommitmentReleased(uint8 indexed lane, uint256 indexed id, uint256 amount);
    event DaoMarketplaceRevenue(address indexed token, uint256 amount);

    constructor(
        address initialOwner_, address initialTreasuryReceiver_, address sdt_, address vlSdt_,
        address vlBoost_, address stakeDaoRouter_, address vlSdtFeeDistributorUsdc_,
        address vlSdtFeeDistributorSdt_, address boostMarketplace_, address cyvlSdt_
    ) Ownable(initialOwner_) {
        if (initialOwner_ == address(0) || initialTreasuryReceiver_ == address(0)
            || sdt_ == address(0) || vlSdt_ == address(0) || vlBoost_ == address(0)
            || stakeDaoRouter_ == address(0) || vlSdtFeeDistributorUsdc_ == address(0)
            || vlSdtFeeDistributorSdt_ == address(0) || boostMarketplace_ == address(0)
            || cyvlSdt_ == address(0)) revert ZeroAddress();
        address usdcRewardToken = IFeeDistributor(vlSdtFeeDistributorUsdc_).REWARD_TOKEN();
        if (usdcRewardToken == address(0) || IFeeDistributor(vlSdtFeeDistributorSdt_).REWARD_TOKEN() != sdt_)
            revert InvalidFeeDistributor();
        treasuryReceiver = initialTreasuryReceiver_;
        SDT = IERC20(sdt_);
        USDC_REWARD_TOKEN = IERC20(usdcRewardToken);
        VLSDT = IVlSDT(vlSdt_);
        VLBOOST = IVlBoost(vlBoost_);
        STAKE_DAO_ROUTER = IStakeDaoRouter(stakeDaoRouter_);
        VLSDT_FEE_DISTRIBUTOR_USDC = IFeeDistributor(vlSdtFeeDistributorUsdc_);
        VLSDT_FEE_DISTRIBUTOR_SDT = IFeeDistributor(vlSdtFeeDistributorSdt_);
        BOOST_MARKETPLACE = IBoostMarketplace(boostMarketplace_);
        CYVLSDT = ICurveYieldVlSDTToken(cyvlSdt_);
        // The immutable Stake DAO spender only needs approval once, not on each deposit.
        SDT.forceApprove(vlSdt_, type(uint256).max);
        emit TreasuryReceiverSet(address(0), initialTreasuryReceiver_);
    }

    modifier configured() { if (!systemConfigured) revert NotConfigured(); _; }
    modifier onlyMerchant() { if (msg.sender != boostMerchant) revert OnlyBoostMerchant(); _; }
    function configureSystem(address revenueStaking_, address boostMerchant_) external onlyOwner {
        if (systemConfigured) revert AlreadyConfigured();
        if (revenueStaking_ == address(0) || boostMerchant_ == address(0)) revert ZeroAddress();
        revenueStaking = revenueStaking_;
        boostMerchant = boostMerchant_;
        // The revenue contract pulls the exact forwarded reward amount each time.
        SDT.forceApprove(revenueStaking_, type(uint256).max);
        USDC_REWARD_TOKEN.forceApprove(revenueStaking_, type(uint256).max);
        systemConfigured = true;
        emit SystemConfigured(revenueStaking_, boostMerchant_);
    }

    /// @notice Change the revenue staking address.
    function setRevenueStaking(address next) external onlyOwner {
        address previous = revenueStaking;
        if (previous != next) {
            if (previous != address(0)) {
                SDT.forceApprove(previous, 0);
                USDC_REWARD_TOKEN.forceApprove(previous, 0);
            }
            revenueStaking = next;
            if (next != address(0)) {
                SDT.forceApprove(next, type(uint256).max);
                USDC_REWARD_TOKEN.forceApprove(next, type(uint256).max);
            }
        }
        emit RevenueStakingRebound(previous, next);
    }

    /// @notice Change the boost merchant address.
    function setBoostMerchant(address next) external onlyOwner {
        emit BoostMerchantRebound(boostMerchant, next);
        boostMerchant = next;
    }

    /// @notice Change the cyvlSDT token address.
    function setCyvlSDT(address next) external onlyOwner {
        emit CyvlSDTRebound(address(CYVLSDT), next);
        CYVLSDT = ICurveYieldVlSDTToken(next);
    }

    function setTreasuryReceiver(address next) external onlyOwner {
        if (next == address(0)) revert ZeroAddress();
        emit TreasuryReceiverSet(treasuryReceiver, next);
        treasuryReceiver = next;
    }

    function setPoLDepositShare(uint16 shareBps, address recipient) external onlyOwner {
        if (shareBps > MAX_POL_DEPOSIT_SHARE_BPS) revert InvalidPoLShare();
        if (shareBps != 0 && recipient == address(0)) revert ZeroAddress();
        poLDepositShareBps = shareBps;
        cyvlSdtPoLContract = recipient;
        emit PoLDepositShareSet(shareBps, recipient);
    }

    /// @notice Deposit SDT: send PoL allocation as SDT, stake the remainder, mint 1 cyvlSDT per SDT.
    /// @dev The PoL principal is virtual benchmark principal, not redeemable vlSDT backing.
    function deposit(uint256 amount, address receiver) external configured nonReentrant returns (uint256 minted) {
        if (amount == 0) revert ZeroAmount();
        if (receiver == address(0)) revert ZeroAddress();
        SDT.safeTransferFrom(msg.sender, address(this), amount);
        // Floor(amount * shareBps / BPS) without overflowing a uint256 product.
        // shareBps <= 2,500: the quotient and remainder products both fit.
        uint256 shareBps = poLDepositShareBps;
        uint256 pol = (amount / BPS) * shareBps + ((amount % BPS) * shareBps) / BPS;
        if (pol != 0) {
            SDT.safeTransfer(cyvlSdtPoLContract, pol);
            emit PoLDepositSent(pol);
        }
        uint256 net = amount - pol;
        if (net == 0) revert InvalidStakeAmount();
        uint256 beforeBalance = VLSDT.balanceOf(address(this));
        VLSDT.stake(net, address(this));
        if (VLSDT.balanceOf(address(this)) - beforeBalance != net) revert InvalidStakeAmount();
        minted = amount;
        grossSDTPrincipalForBase += amount;
        emit BasePrincipalUpdated(grossSDTPrincipalForBase);
        CYVLSDT.mint(receiver, minted);
        emit Deposited(msg.sender, receiver, minted);
    }

    function baseSDTEquivalent(uint256 shares) external view returns (uint256) {
        uint256 supply = CYVLSDT.totalSupply();
        return supply == 0 ? 0 : Math.mulDiv(shares, grossSDTPrincipalForBase, supply);
    }

    /// @notice One claim operation for the SDT and USDC distributors and Aladdin.
    /// @dev A reverting Aladdin claim cannot block forwarding existing distributor/PoL income.
    function claimAndForwardRevenue() external configured nonReentrant returns (uint256 usdcSent, uint256 sdtSent) {
        address[] memory distributors = new address[](2);
        distributors[0] = address(VLSDT_FEE_DISTRIBUTOR_USDC);
        distributors[1] = address(VLSDT_FEE_DISTRIBUTOR_SDT);
        address[] memory tokens = new address[](2);
        tokens[0] = address(USDC_REWARD_TOKEN);
        tokens[1] = address(SDT);
        bytes[] memory calls = new bytes[](2);
        calls[0] = bytes.concat(bytes1(CLAIM_DISTRIBUTORS_MODULE), abi.encodeWithSelector(CLAIM_DISTRIBUTORS_SELECTOR, distributors));
        calls[1] = bytes.concat(bytes1(SWEEP_TOKENS_MODULE), abi.encodeWithSelector(SWEEP_TOKENS_SELECTOR, tokens));
        STAKE_DAO_ROUTER.execute(calls);
        try IAladdinVlSDTDelegation(ALADDIN_DELEGATION).claim(address(this), address(this)) returns (uint256) {} catch {}
        (usdcSent, sdtSent) = _forwardHeldRevenue();
        emit RevenueClaimed(usdcSent, sdtSent);
    }

    /// @notice Forward any SDT/USDC received from Merchant, Aladdin, PoL or direct transfers.
    function forwardRevenue() external configured nonReentrant returns (uint256 usdcSent, uint256 sdtSent) {
        return _forwardHeldRevenue();
    }

    function _forwardHeldRevenue() private returns (uint256 usdc, uint256 sdt) {
        usdc = USDC_REWARD_TOKEN.balanceOf(address(this));
        sdt = SDT.balanceOf(address(this));
        if (usdc != 0) _notifyStaking(address(USDC_REWARD_TOKEN), usdc);
        if (sdt != 0) _notifyStaking(address(SDT), sdt);
    }

    function _notifyStaking(address token, uint256 amount) private {
        ICurveYieldvlSDTStaking(revenueStaking).notifyReward(token, amount);
        emit RevenueForwarded(token, amount);
    }

    /// @notice One commercial capacity view; the Locker owns the custody-side limits.
    function boostCapacity(BoostLane lane) public view returns (uint256 cap, uint256 used, uint256 available) {
        uint256 total = VLSDT.balanceOf(address(this));
        uint256 free = VLBOOST.delegableBalance(address(this));
        uint256 bps;
        if (lane == BoostLane.Merchant) {
            bps = BPS - DAO_BOOST_BPS - ADMIN_BOOST_BPS;
            uint256 delegated = total > free ? total - free : 0;
            uint256 recorded = committedBoost[BoostLane.Dao] + committedBoost[BoostLane.Admin]
                + committedBoost[BoostLane.Merchant];
            used = committedBoost[lane] + (delegated > recorded ? delegated - recorded : 0)
                + BOOST_MARKETPLACE.committedBalance(address(this));
        } else if (lane == BoostLane.Dao) {
            bps = DAO_BOOST_BPS;
            used = committedBoost[lane];
        } else if (lane == BoostLane.Admin) {
            bps = ADMIN_BOOST_BPS;
            used = committedBoost[lane];
        } else revert InvalidBoostLane();
        cap = Math.mulDiv(total, bps, BPS);
        if (used < cap) available = Math.min(cap - used, free);
    }

    function admin() public view returns (address) {
        return systemConfigured ? ICurveYieldvlSDTStaking(revenueStaking).admin() : address(0);
    }

    function _checkCapacity(BoostLane lane, uint256 amount) private view {
        if (amount == 0) revert ZeroAmount();
        (,,uint256 available) = boostCapacity(lane);
        if (amount > available) revert InsufficientBoostCapacity();
    }

    function _record(BoostLane lane, uint256 amount, uint256 endtime) private returns (uint256 id) {
        if (amount > type(uint128).max || endtime > type(uint64).max) revert ValueTooLarge();
        id = ++lastCommitmentId[lane];
        boostCommitments[lane][id] = BoostCommitment(uint128(amount), uint64(endtime), true);
        committedBoost[lane] += amount;
        emit BoostCommitmentCreated(uint8(lane), id, amount, endtime);
    }

    function _delegate(BoostLane lane, uint256 amount, uint256 endtime, address recipient) private returns (uint256 id) {
        if (recipient == address(0)) revert ZeroAddress();
        uint256 ceiling = Math.ceilDiv(block.timestamp + MAX_BOOST_DURATION_WEEKS * WEEK, WEEK) * WEEK;
        if (endtime <= block.timestamp || endtime > ceiling) revert InvalidBoostDuration();
        _checkCapacity(lane, amount);
        id = _record(lane, amount, endtime);
        if (lane == BoostLane.Merchant && recipient == ALADDIN_DELEGATION) {
            if (endtime % WEEK != 0) revert InvalidBoostDuration();
            if (!VLBOOST.isOperator(address(this), ALADDIN_DELEGATION))
                VLBOOST.setOperator(ALADDIN_DELEGATION, true);
            IAladdinVlSDTDelegation(ALADDIN_DELEGATION).boost(amount, endtime, address(this));
            emit AladdinBoostDelegated(id, amount, endtime);
        } else {
            VLBOOST.boost(address(this), amount, endtime, recipient);
        }
        if (lane == BoostLane.Merchant) emit BoostDelegated(msg.sender, recipient, amount, endtime);
    }

    function _listing(uint256 id, uint256 amount, uint256 price, uint256 minDuration,
        uint256 maxDuration, uint256 expiry) private returns (uint256) {
        if (id == 0) {
            _checkCapacity(BoostLane.Merchant, amount);
            if (minDuration == 0 || maxDuration < minDuration || maxDuration > MAX_BOOST_DURATION_WEEKS)
                revert InvalidBoostDuration();
            return BOOST_MARKETPLACE.createListing(amount, price, minDuration, maxDuration,
                address(USDC_REWARD_TOKEN), expiry);
        }
        if (amount == 0) BOOST_MARKETPLACE.cancelListing(id);
        else {
            BOOST_MARKETPLACE.updateListing(id, amount, price);
            (uint256 cap, uint256 used,) = boostCapacity(BoostLane.Merchant);
            if (used > cap) revert InsufficientBoostCapacity();
        }
        return id;
    }

    function _fillOffer(uint256 offerId, uint256 amount, uint256 minTotalPayment,
        uint256 maxEffectiveDuration, bool daoSale) private returns (uint256 revenue) {
        BoostLane lane = daoSale ? BoostLane.Dao : BoostLane.Merchant;
        _checkCapacity(lane, amount);
        IBoostMarketplace.BuyOffer memory offer = BOOST_MARKETPLACE.getOffer(offerId);
        if (offer.duration == 0 || offer.duration > MAX_BOOST_DURATION_WEEKS) revert InvalidBoostDuration();
        if (!daoSale && offer.paymentToken != address(USDC_REWARD_TOKEN) && offer.paymentToken != address(SDT))
            revert InvalidRevenueToken();
        uint256 beforeBalance = IERC20(offer.paymentToken).balanceOf(address(this));
        BOOST_MARKETPLACE.acceptOffer(offerId, amount, minTotalPayment, maxEffectiveDuration);
        revenue = IERC20(offer.paymentToken).balanceOf(address(this)) - beforeBalance;
        if (daoSale) {
            uint256 endtime = Math.ceilDiv(block.timestamp + uint256(offer.duration) * WEEK, WEEK) * WEEK;
            _record(lane, amount, endtime);
            if (revenue != 0) IERC20(offer.paymentToken).safeTransfer(treasuryReceiver, revenue);
            emit DaoMarketplaceRevenue(offer.paymentToken, revenue);
        } else _forwardHeldRevenue();
    }

    /// @notice All Merchant state-changing operations enter here, atomically.
    /// @dev No general-purpose CALL, token approvals, token withdrawals or arbitrary targets.
    ///      Merchant selects the authorized lane; Locker enforces capacity and settles native proceeds.
    function merchantExecute(BoostCall[] calldata calls)
        external configured onlyMerchant nonReentrant returns (uint256[] memory results) {
        results = new uint256[](calls.length);
        for (uint256 j; j < calls.length; ++j) {
            BoostCall calldata c = calls[j];
            if (c.action == BoostAction.Delegate) {
                (BoostLane lane, uint256 amount, uint256 endtime, address recipient) =
                    abi.decode(c.data, (BoostLane,uint256,uint256,address));
                results[j] = _delegate(lane, amount, endtime, recipient);
            } else if (c.action == BoostAction.Release) {
                (BoostLane lane, uint256 id) = abi.decode(c.data, (BoostLane,uint256));
                BoostCommitment storage commitment = boostCommitments[lane][id];
                if (!commitment.active) revert InvalidCommitment();
                if (block.timestamp < commitment.endtime) revert CommitmentNotExpired();
                commitment.active = false;
                uint256 amount = commitment.amount;
                committedBoost[lane] -= amount;
                results[j] = amount;
                emit BoostCommitmentReleased(uint8(lane), id, amount);
            } else if (c.action == BoostAction.Listing) {
                (uint256 id,uint256 amount,uint256 price,uint256 minDuration,uint256 maxDuration,uint256 expiry) =
                    abi.decode(c.data, (uint256,uint256,uint256,uint256,uint256,uint256));
                results[j] = _listing(id, amount, price, minDuration, maxDuration, expiry);
            } else if (c.action == BoostAction.FillOffer) {
                (uint256 id,uint256 amount,uint256 minPayment,uint256 maxDuration,bool daoSale) =
                    abi.decode(c.data, (uint256,uint256,uint256,uint256,bool));
                results[j] = _fillOffer(id, amount, minPayment, maxDuration, daoSale);
            } else {
                (address next, bool approved) = abi.decode(c.data, (address,bool));
                if (next == address(0)) revert ZeroAddress();
                address old = address(BOOST_MARKETPLACE);
                if (old != next) {
                    if (VLBOOST.isOperator(address(this), old)) VLBOOST.setOperator(old, false);
                    BOOST_MARKETPLACE = IBoostMarketplace(next);
                    emit BoostMarketplaceRebound(old, next);
                }
                VLBOOST.setOperator(next, approved);
                emit MarketplaceOperatorSet(approved);
            }
        }
    }
}
