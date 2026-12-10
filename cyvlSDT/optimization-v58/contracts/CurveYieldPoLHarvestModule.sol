// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {CurveYieldPoLSafeModule} from "./CurveYieldPoLSafeModule.sol";

/// @dev Native Curve ChildGauge reward-funding ABI; requires the replacement gauge.
interface IPoLRewardGauge {
    function deposit_reward_token(address token, uint256 amount) external;
}

/// @notice Permissionless atomic reward harvesting from the PoL Safe.
/// @dev The treasury module owns all recipe permissions and Safe execution.
///      This distributor only splits newly minted cyvlSDT and funds the gauge.
contract CurveYieldPoLHarvestModule is ReentrancyGuard {
    uint256 public constant BPS = 10_000;
    uint256 public constant MAX_ADMIN_FEE_BPS = 2_000;
    CurveYieldPoLSafeModule public immutable treasuryModule;
    address public immutable governance;
    address public immutable staking;
    IERC20 public immutable CYVLSDT;
    uint16 public callerFeeBps;
    uint256 public callerFeeCap;
    uint16 public adminFeeBps;

    error Unauthorized();
    error InvalidFee();
    error CallFailed();
    error BalanceMismatch();

    event AdminFeeSet(uint16 feeBps);
    event CallerFeeSet(uint16 feeBps, uint256 cap);
    event Harvested(bytes32 indexed recipe, address indexed caller, uint256 sdtAmount,
        uint256 minted, uint256 callerReward, uint256 adminReward, uint256 stakingReward);

    constructor(CurveYieldPoLSafeModule treasuryModule_, uint16 callerFeeBps_, uint256 callerFeeCap_) {
        treasuryModule = treasuryModule_;
        governance = treasuryModule_.governance();
        staking = treasuryModule_.staking();
        CYVLSDT = treasuryModule_.CYVLSDT();
        _setCallerFee(callerFeeBps_, callerFeeCap_);
    }

    modifier onlyGovernance() {
        if (msg.sender != governance) revert Unauthorized();
        _;
    }

    function setAdminFee(uint16 feeBps) external onlyGovernance {
        if (feeBps > MAX_ADMIN_FEE_BPS) revert InvalidFee();
        adminFeeBps = feeBps;
        emit AdminFeeSet(feeBps);
    }

    /// @notice Configure the caller incentive (10–100 bps) and its cap in 18-decimal cyvlSDT units.
    function setCallerFee(uint16 feeBps, uint256 cap) external onlyGovernance {
        _setCallerFee(feeBps, cap);
    }

    function _setCallerFee(uint16 feeBps, uint256 cap) private {
        if (feeBps < 10 || feeBps > 100 || cap < 0.1 ether || cap > 100 ether) revert InvalidFee();
        callerFeeBps = feeBps;
        callerFeeCap = cap;
        emit CallerFeeSet(feeBps, cap);
    }

    /// @notice Claim, convert, mint and fund the gauge in one atomic transaction.
    function harvest(CurveYieldPoLSafeModule.Claim[] calldata claims, address[] calldata rewards)
        external nonReentrant
    {
        uint256 initial = CYVLSDT.balanceOf(address(this));
        (uint256 sdtAmount, uint256 minted) = treasuryModule.harvest(claims, rewards);
        if (minted != CYVLSDT.balanceOf(address(this)) - initial) revert BalanceMismatch();
        uint256 callerReward = Math.min(Math.mulDiv(minted, callerFeeBps, BPS), callerFeeCap);
        uint256 adminReward = Math.mulDiv(minted, adminFeeBps, BPS);
        uint256 stakingReward = minted - callerReward - adminReward;
        if (callerReward != 0 && !CYVLSDT.transfer(msg.sender, callerReward)) revert CallFailed();
        if (adminReward != 0 && !CYVLSDT.transfer(governance, adminReward)) revert CallFailed();
        if (!CYVLSDT.approve(staking, stakingReward)) revert CallFailed();
        IPoLRewardGauge(staking).deposit_reward_token(address(CYVLSDT), stakingReward);
        if (CYVLSDT.balanceOf(address(this)) != initial) revert BalanceMismatch();
        emit Harvested(keccak256(abi.encode(address(this), claims, rewards)), msg.sender,
            sdtAmount, minted, callerReward, adminReward, stakingReward);
    }
}
