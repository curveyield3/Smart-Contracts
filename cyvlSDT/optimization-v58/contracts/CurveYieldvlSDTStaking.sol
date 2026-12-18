// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

interface IUsdcRewardConverter {
    function convertUSDC(uint256 amount, address outputToken) external;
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
    uint16 private constant MAX_ADMIN_FEE_BPS = 4_000;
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

    uint256 private constant MAX_USDC_REFUND_DUST = 1; // one millionth of a USDC
    address private constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address private usdcRewardToken;
    IUsdcRewardConverter private usdcRewardConverter;
    uint256 private minRewardUnitsPerUsdc;

    error InvalidRewardConversion();
    error ZeroAddress();
    error ZeroAmount();
    error RewardTokenLimit();
    error InvalidPolicy();
    error InsufficientStake();

    event UsdcRewardConversionSet(address indexed outputToken, address indexed converter, uint256 minimumPerUsdc);
    event UsdcRewardsConverted(address indexed outputToken, uint256 usdcIn, uint256 tokensOut);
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
        if (duration == 0 || feeBps > MAX_ADMIN_FEE_BPS) revert InvalidPolicy();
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

    /// @notice Convert new USDC during updateRewards. Set outputToken to zero to disable.
    /// @param minimumPerUsdc Minimum raw output-token units per whole USDC (1e6).
    function setUsdcRewardConversion(address outputToken, address converter, uint256 minimumPerUsdc)
        external onlyOwner nonReentrant
    {
        if (outputToken != address(0)) {
            if (outputToken == USDC || outputToken == address(CYVLSDT)
                || outputToken.code.length == 0 || converter.code.length == 0 || minimumPerUsdc == 0)
                revert InvalidRewardConversion();
            _registerRewardToken(USDC);
            _registerRewardToken(outputToken);
        } else {
            converter = address(0);
            minimumPerUsdc = 0;
        }
        address previous = address(usdcRewardConverter);
        if (previous != converter) {
            if (previous != address(0)) IERC20(USDC).forceApprove(previous, 0);
            if (converter != address(0)) IERC20(USDC).forceApprove(converter, type(uint256).max);
        }
        usdcRewardToken = outputToken;
        usdcRewardConverter = IUsdcRewardConverter(converter);
        minRewardUnitsPerUsdc = minimumPerUsdc;
        emit UsdcRewardConversionSet(outputToken, converter, minimumPerUsdc);
    }

    function usdcRewardConversion() external view returns (address outputToken, address converter, uint256 minimumPerUsdc) {
        return (usdcRewardToken, address(usdcRewardConverter), minRewardUnitsPerUsdc);
    }

    function _convertNewUsdc(address outputToken) private {
        uint256 accounted = rewardData[USDC].accounted;
        IERC20 usdc = IERC20(USDC);
        uint256 input = usdc.balanceOf(address(this)) - accounted;
        if (input <= MAX_USDC_REFUND_DUST) return;
        IERC20 output = IERC20(outputToken);
        uint256 prior = output.balanceOf(address(this));
        usdcRewardConverter.convertUSDC(input, outputToken);
        uint256 received = output.balanceOf(address(this)) - prior;
        uint256 remaining = usdc.balanceOf(address(this));
        if (remaining < accounted || remaining - accounted > MAX_USDC_REFUND_DUST)
            revert InvalidRewardConversion();
        uint256 spent = input - (remaining - accounted);
        if (received < Math.mulDiv(spent, minRewardUnitsPerUsdc, 1e6, Math.Rounding.Ceil))
            revert InvalidRewardConversion();
        emit UsdcRewardsConverted(outputToken, spent, received);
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
        _checkpointAll(msg.sender, true);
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
        // The old stake is positive here. Settle stored streams, never call optional reward tokens on a principal exit.
        _checkpointAll(msg.sender, false);
        activeBalance[msg.sender] = balance - amount;
        totalActiveStake -= amount;
        CYVLSDT.safeTransfer(receiver, amount);
        emit ImmediateWithdrawal(msg.sender, receiver, amount, 0);
        return amount;
    }

    /// @notice Recognize direct transfers and advance existing reward schedules.
    function updateRewards() external nonReentrant {
        address outputToken = usdcRewardToken;
        if (outputToken != address(0)) _convertNewUsdc(outputToken);
        uint256 count = rewardTokens.length;
        for (uint256 j; j < count; ++j) _checkpointReward(rewardTokens[j], true);
    }

    /// @dev Already accrued, unclaimed and unvested rewards remain accounted until paid.
    ///      For cyvlSDT, principal is excluded before detecting new reward funds.
    function _recognizeReward(address token, RewardData storage data, uint256 supply) private {
        if (token == USDC && usdcRewardToken != address(0)) return;
        IERC20 reward = IERC20(token);
        uint256 held = reward.balanceOf(address(this));
        if (token == address(CYVLSDT)) held -= supply;
        uint256 amount = held - data.accounted;
        if (amount == 0) return;
        // Preserve the existing no-staker treasury policy.
        if (supply == 0) {
            reward.safeTransfer(treasuryReceiver, amount);
            emit ImmediateTreasuryReward(token, amount);
            return;
        }
        // Bound cumulative integral + remainder + full unvested scaling, even at a one-unit supply.
        uint256 room = (type(uint256).max - data.rewardPerActiveStored - data.scaledRemainder) / PRECISION;
        amount = Math.min(amount, room - data.remaining);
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
        _checkpointAll(msg.sender, true);
        uint256 count = rewardTokens.length;
        for (uint256 j; j < count; ++j) {
            address token = rewardTokens[j];
            uint256 amount = accruedRewards[msg.sender][token];
            if (amount == 0) continue;
            accruedRewards[msg.sender][token] = 0;
            _payReward(token, msg.sender, amount);
            emit RewardClaimed(msg.sender, token, msg.sender, amount);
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

    function _checkpointAll(address account, bool recognize) private {
        uint256 count = rewardTokens.length;
        uint256 balance = activeBalance[account];
        for (uint256 j; j < count; ++j) {
            address token = rewardTokens[j];
            _checkpointReward(token, recognize);
            uint256 integral = rewardData[token].rewardPerActiveStored;
            uint256 paid = userRewardPerTokenPaid[account][token];
            if (integral == paid) continue;
            uint256 newlyEarned = Math.mulDiv(balance, integral - paid, PRECISION);
            if (newlyEarned != 0) accruedRewards[account][token] += newlyEarned;
            userRewardPerTokenPaid[account][token] = integral;
        }
    }

    function _checkpointReward(address token, bool recognize) private {
        RewardData storage data = rewardData[token];
        (uint256 vested, uint256 to) = _vested(data);
        uint256 supply = totalActiveStake;
        if (vested != 0) {
            data.remaining -= vested;
            data.lastUpdate = uint48(to);
            if (supply == 0) {
                _payReward(token, treasuryReceiver, vested);
                emit ImmediateTreasuryReward(token, vested);
            } else {
                uint256 scaled = vested * PRECISION + data.scaledRemainder;
                data.rewardPerActiveStored += scaled / supply;
                data.scaledRemainder = scaled % supply;
            }
        }
        if (recognize) _recognizeReward(token, data, supply);
    }

    function _payReward(address token, address receiver, uint256 amount) private {
        rewardData[token].accounted -= amount;
        IERC20(token).safeTransfer(receiver, amount);
    }

    /// @dev The remaining-amount formulation releases all scheduled token units by expiry,
    ///      including the rate-division remainder, without keeping a receipt history.
    function _vested(RewardData storage data) private view returns (uint256 amount, uint256 to) {
        to = Math.min(block.timestamp, data.periodFinish);
        uint256 from = data.lastUpdate;
        if (to > from) amount = Math.mulDiv(data.remaining, to - from, uint256(data.periodFinish) - from);
    }
}
