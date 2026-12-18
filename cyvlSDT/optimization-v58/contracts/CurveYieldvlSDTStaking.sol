// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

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
        bool registered;
        uint256 remaining;
        uint256 rewardPerActiveStored;
        uint256 scaledRemainder;
    }

    address[] private rewardTokens;
    mapping(address => RewardData) private rewardData;
    uint256 public totalActiveStake;
    mapping(address => uint256) public activeBalance;
    struct AccountReward { uint256 paid; uint256 accrued; }
    mapping(address => mapping(address => AccountReward)) private accountRewards;

    error ZeroAddress();
    error ZeroAmount();
    error RewardTokenLimit();
    error InvalidPolicy();
    error InsufficientStake();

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
        if (token == address(0)) revert ZeroAddress();
        RewardData storage stream = rewardData[token];
        if (stream.registered) return;
        if (rewardTokens.length >= MAX_REWARD_TOKENS) revert RewardTokenLimit();
        stream.registered = true;
        rewardTokens.push(token);
        emit RewardTokenAdded(token);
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
        return (stream.registered, stream.accounted, stream.remaining, stream.lastUpdate, stream.periodFinish);
    }

    function stake(uint256 amount) external nonReentrant {
        if (amount == 0) revert ZeroAmount();
        uint256 balance = activeBalance[msg.sender];
        uint256 supply = totalActiveStake;
        _checkpointAll(msg.sender, balance, supply);
        CYVLSDT.safeTransferFrom(msg.sender, address(this), amount);
        activeBalance[msg.sender] = balance + amount;
        totalActiveStake = supply + amount;
        emit Staked(msg.sender, amount);
    }

    function withdrawImmediate(uint256 amount, address receiver)
        external nonReentrant returns (uint256 received) {
        if (amount == 0) revert ZeroAmount();
        if (receiver == address(0)) revert ZeroAddress();
        uint256 balance = activeBalance[msg.sender];
        if (amount > balance) revert InsufficientStake();
        uint256 supply = totalActiveStake;
        _checkpointAll(msg.sender, balance, supply);
        activeBalance[msg.sender] = balance - amount;
        totalActiveStake = supply - amount;
        CYVLSDT.safeTransfer(receiver, amount);
        emit ImmediateWithdrawal(msg.sender, receiver, amount, 0);
        return amount;
    }

    /// @notice Recognize direct transfers and advance existing reward schedules.
    function updateRewards() external nonReentrant {
        uint256 count = rewardTokens.length;
        uint256 supply = totalActiveStake;
        for (uint256 j; j < count; ++j) {
            address token = rewardTokens[j];
            _checkpointReward(token, rewardData[token], supply);
        }
    }

    /// @dev Already accrued, unclaimed and unvested rewards remain accounted until paid.
    ///      For cyvlSDT, principal is excluded before detecting new reward funds.
    function _recognizeReward(address token, RewardData storage data, uint256 supply) private {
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
        _checkpointAll(msg.sender, activeBalance[msg.sender], totalActiveStake);
        uint256 count = rewardTokens.length;
        for (uint256 j; j < count; ++j) {
            address token = rewardTokens[j];
            AccountReward storage user = accountRewards[msg.sender][token];
            uint256 amount = user.accrued;
            if (amount == 0) continue;
            delete user.accrued;
            rewardData[token].accounted -= amount;
            IERC20(token).safeTransfer(msg.sender, amount);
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
        AccountReward storage account = accountRewards[user][token];
        return account.accrued + Math.mulDiv(activeBalance[user], integral - account.paid, PRECISION);
    }

    function _checkpointAll(address account, uint256 balance, uint256 supply) private {
        uint256 count = rewardTokens.length;
        for (uint256 j; j < count; ++j) {
            address token = rewardTokens[j];
            RewardData storage data = rewardData[token];
            _checkpointReward(token, data, supply);
            uint256 integral = data.rewardPerActiveStored;
            AccountReward storage user = accountRewards[account][token];
            uint256 paid = user.paid;
            if (integral == paid) continue;
            uint256 newlyEarned = Math.mulDiv(balance, integral - paid, PRECISION);
            if (newlyEarned != 0) user.accrued += newlyEarned;
            user.paid = integral;
        }
    }

    function _checkpointReward(address token, RewardData storage data, uint256 supply) private {
        (uint256 vested, uint256 to) = _vested(data);
        if (vested != 0) {
            data.remaining -= vested;
            data.lastUpdate = uint48(to);
            if (supply == 0) {
                data.accounted -= vested;
                IERC20(token).safeTransfer(treasuryReceiver, vested);
                emit ImmediateTreasuryReward(token, vested);
            } else {
                uint256 scaled = vested * PRECISION + data.scaledRemainder;
                data.rewardPerActiveStored += scaled / supply;
                data.scaledRemainder = scaled % supply;
            }
        }
        _recognizeReward(token, data, supply);
    }

    /// @dev The remaining-amount formulation releases all scheduled token units by expiry,
    ///      including the rate-division remainder, without keeping a receipt history.
    function _vested(RewardData storage data) private view returns (uint256 amount, uint256 to) {
        to = Math.min(block.timestamp, data.periodFinish);
        uint256 from = data.lastUpdate;
        if (to > from) amount = Math.mulDiv(data.remaining, to - from, uint256(data.periodFinish) - from);
    }
}
