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
import {ICurveYieldVlSDTToken, BoostLane, BoostAction, BoostCall} from "./interfaces/ICurveYield.sol";

interface IAladdinVlSDTDelegation {
    function boost(uint256 amount, uint256 endtime, address rewardShareRecipient) external;
    function claim(address user, address rewardRecipient) external returns (uint256 claimedSDT);
}

/// @notice Single vlSDT custodian: stake SDT, protect DAO boost, and forward unreserved revenue.
/// @dev Revenue is transferred directly to the staking contract.
contract CurveYieldVlSDTLocker is Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 private constant BPS = 10_000;
    uint16 private constant MAX_POL_DEPOSIT_SHARE_BPS = 3_000;
    uint256 private constant DAO_BOOST_BPS = 1_500;
    uint256 private constant WEEK = 7 days;
    uint256 private constant MAX_BOOST_DURATION_WEEKS = 13;
    address private constant ALADDIN_DELEGATION = 0x322c76e1205dE5ee4146e40644563B482B1CDA43;
    uint8 private constant CLAIM_DISTRIBUTORS_MODULE = 0x0c;
    uint8 private constant SWEEP_TOKENS_MODULE = 0x07;
    bytes4 private constant CLAIM_DISTRIBUTORS_SELECTOR = 0xb38aab9d;
    bytes4 private constant SWEEP_TOKENS_SELECTOR = 0x780469bb;

    IERC20 private SDT;
    IERC20 private USDC_REWARD_TOKEN;
    IVlSDT private VLSDT;
    IVlBoost private VLBOOST;
    IStakeDaoRouter private immutable STAKE_DAO_ROUTER;
    IFeeDistributor private immutable VLSDT_FEE_DISTRIBUTOR_USDC;
    IFeeDistributor private immutable VLSDT_FEE_DISTRIBUTOR_SDT;
    IBoostMarketplace private BOOST_MARKETPLACE;
    uint256 private listingId;
    ICurveYieldVlSDTToken private immutable CYVLSDT;

    address private treasuryReceiver;
    address private cyvlSdtPoLContract;
    uint16 private poLDepositShareBps;
    address private revenueStaking;
    address private boostMerchant;
    address private daoDelegation;
    bool private systemConfigured;
    enum MigrationState { Undecided, Enabled, Disabled }
    MigrationState public migrationState;
    mapping(address => mapping(uint8 => uint256)) public migrationRequests;

    // The existing duration ceiling permits at most 14 distinct future week boundaries.
    uint256 private constant EXPIRY_SLOTS = MAX_BOOST_DURATION_WEEKS + 1;
    struct BoostExpiry { uint256 endtime; uint256 amount; }
    mapping(uint256 => BoostExpiry) private daoExpiries;

    error ZeroAddress();
    error ZeroAmount();
    error NotConfigured();
    error MigrationAlreadyDecided();
    error MigrationNotEnabled();
    error MigrationEnabled();
    error InsufficientMigrationBacking();
    error InvalidMigrationSlot();
    error OnlyBoostMerchant();
    error InvalidBoostDuration();
    error InsufficientBoostCapacity();
    error InvalidBoostLane();
    error InvalidPoLShare();
    error InvalidRevenueToken();
    error InvalidStakeAmount();
    error InvalidFeeDistributor();

    event MigrationDecided(bool enabled);
    event MigrationRequested(address indexed user, uint8 indexed slot, uint256 indexed requestId, uint256 amount);
    event MigrationCompleted(address indexed user, uint8 indexed slot, uint256 indexed requestId);
    event RevenueStakingRebound(address indexed previous, address indexed next);
    event BoostMerchantRebound(address indexed previous, address indexed next);
    event DaoDelegationRebound(address indexed previous, address indexed next);
    event BoostMarketplaceRebound(address indexed previous, address indexed next);
    event TreasuryReceiverSet(address indexed prior, address indexed next);
    event PoLDepositShareSet(uint16 shareBps, address indexed recipient);
    event PoLDepositSent(uint256 amount);
    event Deposited(address indexed caller, address indexed receiver, uint256 minted);
    event RevenueForwarded(address indexed token, uint256 amount);
    event RevenueClaimed(uint256 usdc, uint256 sdt);
    event AladdinBoostDelegated(uint256 indexed endtime, uint256 amount);
    event BoostDelegated(address indexed operator, address indexed recipient, uint256 amount, uint256 endtime);
    event MarketplaceOperatorSet(bool approved);
    event BoostCommitted(uint8 indexed lane, uint256 indexed endtime, uint256 amount);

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

    /// @notice Initial configuration and subsequent address updates share one path.
    function configureAddresses(address staking, address merchant, address treasury,
        address marketplace, bool approved, address daoDelegate) external onlyOwner nonReentrant {
        if (daoDelegate != address(0) && daoDelegate == merchant) revert InvalidBoostLane();
        if (treasury == address(0) || marketplace == address(0)) revert ZeroAddress();
        if (migrationState == MigrationState.Enabled && approved) revert MigrationEnabled();
        if (!systemConfigured) {
            if (staking == address(0) || merchant == address(0)) revert ZeroAddress();
            systemConfigured = true;
        }
        address previous = revenueStaking;
        revenueStaking = staking;
        emit RevenueStakingRebound(previous, staking);
        emit BoostMerchantRebound(boostMerchant, merchant);
        boostMerchant = merchant;
        if (daoDelegation != daoDelegate) {
            emit DaoDelegationRebound(daoDelegation, daoDelegate);
            daoDelegation = daoDelegate;
        }
        emit TreasuryReceiverSet(treasuryReceiver, treasury);
        treasuryReceiver = treasury;
        address previousMarket = address(BOOST_MARKETPLACE);
        if (!approved || previousMarket != marketplace) _cancelListing();
        if (previousMarket != marketplace) {
            if (VLBOOST.isOperator(address(this), previousMarket)) VLBOOST.setOperator(previousMarket, false);
            BOOST_MARKETPLACE = IBoostMarketplace(marketplace);
            emit BoostMarketplaceRebound(previousMarket, marketplace);
        }
        if (VLBOOST.isOperator(address(this), marketplace) != approved) {
            VLBOOST.setOperator(marketplace, approved);
            emit MarketplaceOperatorSet(approved);
        }
    }

    /// @notice Irreversible migration decision. A 1:1 exit must be fully backed.
    function migrateLocker(bool enable) external onlyOwner nonReentrant {
        if (migrationState != MigrationState.Undecided) revert MigrationAlreadyDecided();
        migrationState = enable ? MigrationState.Enabled : MigrationState.Disabled;
        if (enable) {
            if (VLSDT.balanceOf(address(this)) < CYVLSDT.totalSupply()) revert InsufficientMigrationBacking();
            // Existing native delegations expire normally. Prevent new sales via approved operators.
            if (VLBOOST.isOperator(address(this), address(BOOST_MARKETPLACE)))
                VLBOOST.setOperator(address(BOOST_MARKETPLACE), false);
            if (VLBOOST.isOperator(address(this), ALADDIN_DELEGATION))
                VLBOOST.setOperator(ALADDIN_DELEGATION, false);
        }
        emit MigrationDecided(enable);
    }

    /// @notice Empty slot: burn approved cyvlSDT and queue 1:1 vlSDT unstake.
    /// Occupied slot: settle that native request directly to its original user.
    function migrationWithdrawal(uint256 amount, uint8 slot) external nonReentrant {
        if (migrationState != MigrationState.Enabled) revert MigrationNotEnabled();
        if (slot > 9) revert InvalidMigrationSlot();
        uint256 id = migrationRequests[msg.sender][slot];
        if (id == 0) {
            if (amount == 0) revert ZeroAmount();
            CYVLSDT.burnFrom(msg.sender, amount);
            id = VLSDT.unstake(amount);
            migrationRequests[msg.sender][slot] = id;
            emit MigrationRequested(msg.sender, slot, id, amount);
        } else {
            // A failed native withdrawal reverts the deletion too. No balance sweeping.
            (, uint48 deadline,) = VLSDT.unstakeRequests(id);
            delete migrationRequests[msg.sender][slot];
            if (block.timestamp < deadline) VLSDT.withdrawEarly(id, msg.sender);
            else VLSDT.withdraw(id, msg.sender);
            emit MigrationCompleted(msg.sender, slot, id);
        }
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
        if (migrationState == MigrationState.Enabled) revert MigrationEnabled();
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
        uint256 net = amount - pol;
        if (net == 0) revert InvalidStakeAmount();
        uint256 beforeBalance = VLSDT.balanceOf(address(this));
        VLSDT.stake(net, address(this));
        if (VLSDT.balanceOf(address(this)) - beforeBalance != net) revert InvalidStakeAmount();
        minted = amount;
        CYVLSDT.mint(receiver, minted);
        emit Deposited(msg.sender, receiver, minted);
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
        address router;
        address sdtDistributor;
        address usdcDistributor;
        address token;
        address treasury;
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
        c.router = address(STAKE_DAO_ROUTER);
        c.sdtDistributor = address(VLSDT_FEE_DISTRIBUTOR_SDT);
        c.usdcDistributor = address(VLSDT_FEE_DISTRIBUTOR_USDC);
        c.token = address(CYVLSDT);
        c.treasury = treasuryReceiver;
        c.polRecipient = cyvlSdtPoLContract;
        c.polDepositShareBps = poLDepositShareBps;
        c.staking = revenueStaking;
        c.dao = daoDelegation;
        c.configured = systemConfigured;
    }

    function marketState() external view returns (address marketplace, uint256 managedListingId,
        address merchant, address vlBoost) {
        return (address(BOOST_MARKETPLACE), listingId, boostMerchant, address(VLBOOST));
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
        if (migrationState != MigrationState.Enabled && used < cap) available = Math.min(cap - used, free);
    }

    function _checkCapacity(BoostLane lane, uint256 amount) private view {
        if (amount == 0) revert ZeroAmount();
        (,,uint256 available) = boostCapacity(lane);
        if (lane == BoostLane.Merchant) {
            uint256 committed = BOOST_MARKETPLACE.committedBalance(address(this));
            available = available > committed ? available - committed : 0;
        }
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
        if (lane == BoostLane.Merchant) emit BoostDelegated(msg.sender, recipient, amount, expiry);
    }

    function _cancelListing() private {
        uint256 id = listingId;
        if (id == 0) return;
        delete listingId;
        if (BOOST_MARKETPLACE.getListing(id).seller != address(0)) BOOST_MARKETPLACE.cancelListing(id);
    }

    function _listing(uint256 id, uint256 amount, uint256 price, uint256 minDuration,
        uint256 maxDuration, uint256 expiry) private returns (uint256) {
        if (id == 0) {
            _checkCapacity(BoostLane.Merchant, amount);
            if (minDuration == 0 || maxDuration < minDuration || maxDuration > MAX_BOOST_DURATION_WEEKS)
                revert InvalidBoostDuration();
            if (listingId != 0 && BOOST_MARKETPLACE.getListing(listingId).seller != address(0))
                revert InvalidBoostLane();
            listingId = BOOST_MARKETPLACE.createListing(amount, price, minDuration, maxDuration,
                address(USDC_REWARD_TOKEN), expiry);
            return listingId;
        }
        if (id != listingId) revert InvalidBoostLane();
        if (amount == 0) _cancelListing();
        else {
            if (migrationState == MigrationState.Enabled) revert MigrationEnabled();
            BOOST_MARKETPLACE.updateListing(id, amount, price);
            (,,uint256 available) = boostCapacity(BoostLane.Merchant);
            if (BOOST_MARKETPLACE.committedBalance(address(this)) > available) revert InsufficientBoostCapacity();
        }
        return id;
    }

    /// @notice Merchant sales and isolated DAO delegation share the existing batch entry.
    /// @dev Only the DAO controller can use the DAO lane; it cannot manage listings.
    function merchantExecute(BoostCall[] calldata calls)
        external configured nonReentrant returns (uint256[] memory results) {
        bool dao = msg.sender == daoDelegation;
        if (!dao && msg.sender != boostMerchant) revert OnlyBoostMerchant();
        results = new uint256[](calls.length);
        for (uint256 j; j < calls.length; ++j) {
            BoostCall calldata c = calls[j];
            if (c.action == BoostAction.Delegate) {
                (BoostLane lane, uint256 amount, uint256 endtime, address recipient) =
                    abi.decode(c.data, (BoostLane,uint256,uint256,address));
                if (lane != (dao ? BoostLane.Dao : BoostLane.Merchant)) revert InvalidBoostLane();
                results[j] = _delegate(lane, amount, endtime, recipient);
            } else {
                if (dao) revert InvalidBoostLane();
                (uint256 id,uint256 amount,uint256 price,uint256 minDuration,uint256 maxDuration,uint256 expiry) =
                    abi.decode(c.data, (uint256,uint256,uint256,uint256,uint256,uint256));
                results[j] = _listing(id, amount, price, minDuration, maxDuration, expiry);
            }
        }
    }
}
