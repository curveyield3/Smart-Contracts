// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

interface IRewardDepositVault {
    function asset() external view returns (address);
    function deposit(uint256 assets, address receiver) external returns (uint256);
}

/// @notice Simplified cyvlSDT revenue staking.
/// @dev Retains the existing staking balance and reward integral accounting;
///      a single rolling reward schedule per token follows the external reward
///      model of Curve ChildGauge (MIT, curvefi/curve-xchain-factory,
///      e05b72d2901ada60511f5a1e5ff18f8d1a7037d3).
///      Stake principal is accounted separately from cyvlSDT reward liabilities.
contract CurveYieldvlSDTStaking is Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 private constant BPS = 10_000;
    uint256 private constant PRECISION = 1e27;
    uint256 private constant MAX_REWARD_TOKENS = 8;
    IERC20 public immutable CYVLSDT;
    address private admin;
    address private treasuryReceiver;
    uint32 private smoothingDuration = 7 days;
    uint16 private adminFeeBps;

    struct RewardData {
        uint256 accounted;
        uint48 lastUpdate;
        uint48 periodFinish;
        uint256 remaining;
        uint256 rewardPerActiveStored;
        uint256 scaledRemainder;
    }

    address[] private rewardTokens;
    mapping(address => bool) private isRewardToken;
    mapping(address => RewardData) private rewardData;
    uint256 public totalActiveStake;
    mapping(address => uint256) public activeBalance;
    mapping(address => mapping(address => uint256)) private userRewardPerTokenPaid;
    mapping(address => mapping(address => uint256)) private accruedRewards;

    address private constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address private constant FRXUSD = 0xCAcd6fd266aF91b8AeD52aCCc382b4e165586E29;
    address private constant USDC_CUSTODIAN = 0x4F95C5bA0C7c69FB2f9340E190cCeE890B3bd87c;

    address public usdcRewardVault;
    address public usdcSweepKeeper;
    address private legacyUsdcPayoutToken;
    uint256 private legacyUsdcShares;

    error InvalidRewardConversion();
    error ZeroAddress();
    error ZeroAmount();
    error RewardTokenLimit();
    error InvalidPolicy();
    error InsufficientStake();

    event UsdcRewardVaultSet(address indexed vault, address indexed keeper);
    event UsdcRewardsConverted(address indexed vault, uint256 usdcIn, uint256 sharesOut, uint256 legacyShares);
    event RewardTokenAdded(address indexed token);
    event RewardPolicySet(uint32 duration, uint16 feeBps, address indexed admin, address indexed treasury);
    event Staked(address indexed user, uint256 amount);
    event ImmediateWithdrawal(address indexed user, address indexed receiver, uint256 amount, uint256 fee);
    event RewardStreamStarted(address indexed token, uint256 amount, uint256 startTime, uint256 endTime);
    event RewardClaimed(address indexed user, address indexed token, address indexed receiver, uint256 amount);
    event ImmediateTreasuryReward(address indexed token, uint256 amount);
    event ImmediateAdminReward(address indexed token, address indexed receiver, uint256 amount);

    constructor(address initialOwner_, address initialAdmin_, address initialTreasuryReceiver_, address cyvlSdt_)
        Ownable(initialOwner_) {
        if (initialAdmin_ == address(0) || initialTreasuryReceiver_ == address(0) || cyvlSdt_ == address(0))
            revert ZeroAddress();
        admin = initialAdmin_;
        treasuryReceiver = initialTreasuryReceiver_;
        CYVLSDT = IERC20(cyvlSdt_);
    }

    /// @notice New funding uses the configured duration and fee; existing schedules are untouched.
    function setRewardPolicy(uint32 duration, uint16 feeBps, address feeReceiver, address treasury)
        external onlyOwner {
        if (duration == 0 || feeBps > BPS) revert InvalidPolicy();
        if (feeReceiver == address(0) || treasury == address(0)) revert ZeroAddress();
        smoothingDuration = duration;
        adminFeeBps = feeBps;
        admin = feeReceiver;
        treasuryReceiver = treasury;
        emit RewardPolicySet(duration, feeBps, feeReceiver, treasury);
    }

    /// @notice Register a reward asset. Anyone may fund registered assets by transferring tokens.
    function addRewardToken(address token) external onlyOwner {
        _registerRewardToken(token);
    }

    function _registerRewardToken(address token) private {
        if (token == address(0)) revert ZeroAddress();
        if (isRewardToken[token]) return;
        if (rewardTokens.length >= MAX_REWARD_TOKENS) revert RewardTokenLimit();
        isRewardToken[token] = true;
        rewardTokens.push(token);
        emit RewardTokenAdded(token);
    }

    /// @notice Set the USDC/frxUSD vault and optional sweep keeper; zero vault disables sweeps.
    /// @dev Already-converted claims retain their original backing token.
    function setUsdcRewardVault(address vault, address keeper) external onlyOwner {
        if (vault != address(0)) {
            address asset = IRewardDepositVault(vault).asset();
            if (address(CYVLSDT) == USDC || vault == address(CYVLSDT) || vault == USDC || vault == FRXUSD
                || (asset != USDC && asset != FRXUSD)) revert InvalidRewardConversion();
            _registerRewardToken(USDC);
            _registerRewardToken(vault);
        }
        usdcRewardVault = vault;
        usdcSweepKeeper = keeper;
        emit UsdcRewardVaultSet(vault, keeper);
    }

    /// @notice Convert fresh USDC and optionally all unpaid legacy USDC in one transaction.
    /// @dev Explicit settlement keeps the external mint and deposit out of stake, withdraw and claim.
    function convertUsdcRewards(bool includeExisting, uint256 minFrxUsd, uint256 minVaultShares)
        external nonReentrant returns (uint256 shares) {
        address vault = usdcRewardVault;
        if (msg.sender != owner() && (msg.sender != usdcSweepKeeper || includeExisting)) revert InvalidRewardConversion();
        if (vault == address(0) || minVaultShares == 0) revert InvalidRewardConversion();
        uint256 oldLiability = legacyUsdcPayoutToken == address(0) ? rewardData[USDC].accounted : 0;
        IERC20 usdc = IERC20(USDC);
        uint256 held = usdc.balanceOf(address(this));
        uint256 input = includeExisting ? held : held - oldLiability;
        if (input == 0) revert ZeroAmount();

        IERC20 payout = IERC20(vault);
        uint256 beforeShares = payout.balanceOf(address(this));
        address asset = IRewardDepositVault(vault).asset();
        if (asset == USDC) {
            usdc.forceApprove(vault, input);
            IRewardDepositVault(vault).deposit(input, address(this));
            usdc.forceApprove(vault, 0);
        } else {
            if (asset != FRXUSD || minFrxUsd == 0) revert InvalidRewardConversion();
            IERC20 frxUsd = IERC20(FRXUSD);
            uint256 beforeFrxUsd = frxUsd.balanceOf(address(this));
            usdc.forceApprove(USDC_CUSTODIAN, input);
            IRewardDepositVault(USDC_CUSTODIAN).deposit(input, address(this));
            usdc.forceApprove(USDC_CUSTODIAN, 0);
            uint256 minted = frxUsd.balanceOf(address(this)) - beforeFrxUsd;
            if (minted < minFrxUsd) revert InvalidRewardConversion();
            frxUsd.forceApprove(vault, minted);
            IRewardDepositVault(vault).deposit(minted, address(this));
            frxUsd.forceApprove(vault, 0);
            if (frxUsd.balanceOf(address(this)) != beforeFrxUsd) revert InvalidRewardConversion();
        }
        shares = payout.balanceOf(address(this)) - beforeShares;
        if (shares < minVaultShares || usdc.balanceOf(address(this)) != held - input)
            revert InvalidRewardConversion();

        // The old integral, accounted USDC units and schedule remain untouched.
        uint256 reserve;
        if (includeExisting && oldLiability != 0) {
            reserve = Math.mulDiv(shares, oldLiability, input, Math.Rounding.Ceil);
            legacyUsdcShares = reserve;
            legacyUsdcPayoutToken = vault;
        }
        // Fresh vault shares join the ordinary stream and ordinary fee policy once.
        _checkpointReward(vault);
        emit UsdcRewardsConverted(vault, input, shares, reserve);
    }

    /// @notice Translate nominal reward units to the current payout token and amount.
    function rewardPayout(address token, uint256 amount) public view returns (address actualToken, uint256 actualAmount) {
        address payout = legacyUsdcPayoutToken;
        if (token != USDC || payout == address(0)) return (token, amount);
        return (payout, Math.mulDiv(amount, legacyUsdcShares, rewardData[USDC].accounted));
    }

    function getRewardTokens() external view returns (address[] memory) {
        return rewardTokens;
    }

    function rewardPolicy() external view returns (uint32 duration, uint16 feeBps,
        address feeReceiver, address treasury) {
        return (smoothingDuration, adminFeeBps, admin, treasuryReceiver);
    }

    /// @notice Check registration, reserved rewards, and the stream as of its last checkpoint.
    function rewardInfo(address token) external view returns (bool registered, uint256 accounted,
        uint256 remainingAtCheckpoint, uint48 lastCheckpoint, uint48 streamEnds) {
        RewardData storage stream = rewardData[token];
        return (isRewardToken[token], stream.accounted, stream.remaining, stream.lastUpdate, stream.periodFinish);
    }

    function stake(uint256 amount) external nonReentrant {
        if (amount == 0) revert ZeroAmount();
        _checkpointAll(msg.sender);
        CYVLSDT.safeTransferFrom(msg.sender, address(this), amount);
        activeBalance[msg.sender] += amount;
        totalActiveStake += amount;
        emit Staked(msg.sender, amount);
    }

    function withdrawImmediate(uint256 amount, address receiver)
        external nonReentrant returns (uint256 received) {
        if (amount == 0) revert ZeroAmount();
        if (receiver == address(0)) revert ZeroAddress();
        uint256 balance = activeBalance[msg.sender];
        if (amount > balance) revert InsufficientStake();
        _checkpointAll(msg.sender);
        activeBalance[msg.sender] = balance - amount;
        totalActiveStake -= amount;
        CYVLSDT.safeTransfer(receiver, amount);
        emit ImmediateWithdrawal(msg.sender, receiver, amount, 0);
        return amount;
    }

    /// @notice Recognize direct transfers and advance existing reward schedules.
    function updateRewards() external nonReentrant {
        uint256 count = rewardTokens.length;
        for (uint256 j; j < count; ++j) _checkpointReward(rewardTokens[j]);
    }

    /// @dev Already accrued, unclaimed and unvested rewards remain accounted until paid.
    ///      For cyvlSDT, principal is excluded before detecting new reward funds.
    function _recognizeReward(address token, RewardData storage data, uint256 supply) private {
        address legacy = legacyUsdcPayoutToken;
        if (token == USDC && (usdcRewardVault != address(0) || legacy != address(0))) return;
        IERC20 reward = IERC20(token);
        uint256 held = reward.balanceOf(address(this));
        if (token == address(CYVLSDT)) held -= supply;
        if (token == legacy) held -= legacyUsdcShares;
        uint256 amount = held - data.accounted;
        if (amount == 0) return;
        // Preserve the existing no-staker treasury policy.
        if (supply == 0) {
            reward.safeTransfer(treasuryReceiver, amount);
            emit ImmediateTreasuryReward(token, amount);
            return;
        }
        uint256 fee = Math.mulDiv(amount, adminFeeBps, BPS);
        if (fee != 0) {
            reward.safeTransfer(admin, fee);
            emit ImmediateAdminReward(token, admin, fee);
        }
        amount -= fee;
        if (amount == 0) return;
        data.accounted += amount;
        data.remaining += amount;
        data.lastUpdate = uint48(block.timestamp);
        data.periodFinish = uint48(block.timestamp + smoothingDuration);
        emit RewardStreamStarted(token, amount, block.timestamp, data.periodFinish);
    }

    function claimRewardsSelf() external nonReentrant {
        _checkpointAll(msg.sender);
        uint256 count = rewardTokens.length;
        for (uint256 j; j < count; ++j) {
            address token = rewardTokens[j];
            uint256 amount = accruedRewards[msg.sender][token];
            if (amount == 0) continue;
            accruedRewards[msg.sender][token] = 0;
            (address actualToken, uint256 actualAmount) = _payReward(token, msg.sender, amount);
            emit RewardClaimed(msg.sender, actualToken, msg.sender, actualAmount);
        }
    }

    function earned(address user, address token) external view returns (uint256) {
        RewardData storage data = rewardData[token];
        uint256 integral = data.rewardPerActiveStored;
        uint256 supply = totalActiveStake;
        if (supply != 0) {
            (uint256 vested,) = _vested(data);
            if (vested != 0) integral += (vested * PRECISION + data.scaledRemainder) / supply;
        }
        return accruedRewards[user][token]
            + Math.mulDiv(activeBalance[user], integral - userRewardPerTokenPaid[user][token], PRECISION);
    }

    function _checkpointAll(address account) private {
        uint256 count = rewardTokens.length;
        uint256 balance = activeBalance[account];
        for (uint256 j; j < count; ++j) {
            address token = rewardTokens[j];
            _checkpointReward(token);
            uint256 integral = rewardData[token].rewardPerActiveStored;
            uint256 paid = userRewardPerTokenPaid[account][token];
            if (integral == paid) continue;
            uint256 newlyEarned = Math.mulDiv(balance, integral - paid, PRECISION);
            if (newlyEarned != 0) accruedRewards[account][token] += newlyEarned;
            userRewardPerTokenPaid[account][token] = integral;
        }
    }

    function _checkpointReward(address token) private {
        RewardData storage data = rewardData[token];
        (uint256 vested, uint256 to) = _vested(data);
        uint256 supply = totalActiveStake;
        if (vested != 0) {
            data.remaining -= vested;
            data.lastUpdate = uint48(to);
            if (supply == 0) {
                (address actualToken, uint256 actualAmount) = _payReward(token, treasuryReceiver, vested);
                emit ImmediateTreasuryReward(actualToken, actualAmount);
            } else {
                uint256 scaled = vested * PRECISION + data.scaledRemainder;
                data.rewardPerActiveStored += scaled / supply;
                data.scaledRemainder = scaled % supply;
            }
        }
        _recognizeReward(token, data, supply);
    }

    function _payReward(address token, address receiver, uint256 amount)
        private returns (address actualToken, uint256 actualAmount) {
        (actualToken, actualAmount) = rewardPayout(token, amount);
        uint256 remaining = rewardData[token].accounted - amount;
        rewardData[token].accounted = remaining;
        if (actualToken != token) {
            legacyUsdcShares -= actualAmount;
            if (remaining == 0) legacyUsdcPayoutToken = address(0);
        }
        if (actualAmount != 0) IERC20(actualToken).safeTransfer(receiver, actualAmount);
    }

    /// @dev The remaining-amount formulation releases all scheduled token units by expiry,
    ///      including the rate-division remainder, without keeping a receipt history.
    function _vested(RewardData storage data) private view returns (uint256 amount, uint256 to) {
        to = Math.min(block.timestamp, data.periodFinish);
        uint256 from = data.lastUpdate;
        if (to > from) amount = Math.mulDiv(data.remaining, to - from, uint256(data.periodFinish) - from);
    }
}
