// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IPoLSafeModuleAccount, CurveYieldPoLSafeModule} from "./CurveYieldPoLSafeModule.sol";
import {ICurveYieldOmniRouter} from "./interfaces/ICurveYieldOmniRouter.sol";
import {ICurveYieldvlSDTLocker} from "./interfaces/ICurveYield.sol";

/// @dev Native Curve ChildGauge reward-funding ABI; requires the replacement gauge.
interface IPoLRewardGauge {
    function deposit_reward_token(address token, uint256 amount) external;
}

/// @notice Permissionless atomic reward harvesting from the PoL Safe.
/// @dev Governance approves exact claim batches and conversion-token lists using
///      the existing treasury module's delay. Public callers cannot change any
///      approved calldata, recipient or conversion route. Only new rewards are split.
contract CurveYieldPoLHarvestModule is ReentrancyGuard {
    struct Claim { address target; bytes data; bool returnsBool; }

    uint256 public constant BPS = 10_000;
    uint256 public constant MAX_ADMIN_FEE_BPS = 2_000;
    CurveYieldPoLSafeModule public immutable treasuryModule;
    address public immutable safe;
    address public immutable governance;
    address public immutable staking;
    IERC20 public immutable SDT;
    IERC20 public immutable CYVLSDT;
    ICurveYieldvlSDTLocker public immutable locker;
    ICurveYieldOmniRouter public immutable router;
    uint16 public callerFeeBps;
    uint256 public callerFeeCap;
    uint16 public adminFeeBps;
    mapping(bytes32 => uint256) public recipeReadyAt;

    error Unauthorized();
    error InvalidRecipe();
    error InvalidFee();
    error RecipeNotReady();
    error CallFailed();
    error NoRewards();
    error BalanceMismatch();

    event RecipeApproved(bytes32 indexed recipe, uint256 readyAt);
    event RecipeRemoved(bytes32 indexed recipe);
    event AdminFeeSet(uint16 feeBps);
    event CallerFeeSet(uint16 feeBps, uint256 cap);
    event Harvested(bytes32 indexed recipe, address indexed caller, uint256 sdtAmount,
        uint256 minted, uint256 callerReward, uint256 adminReward, uint256 stakingReward);

    constructor(CurveYieldPoLSafeModule treasuryModule_, IERC20 sdt_, IERC20 cyvlSdt_,
        ICurveYieldvlSDTLocker locker_, ICurveYieldOmniRouter router_, uint16 callerFeeBps_, uint256 callerFeeCap_)
    {
        treasuryModule = treasuryModule_;
        safe = treasuryModule_.safe();
        governance = treasuryModule_.governance();
        staking = treasuryModule_.staking();
        SDT = sdt_;
        CYVLSDT = cyvlSdt_;
        locker = locker_;
        router = router_;
        _setCallerFee(callerFeeBps_, callerFeeCap_);
    }

    modifier onlyGovernance() {
        if (msg.sender != governance) revert Unauthorized();
        _;
    }

    /// @notice Approve a single claim or batch. Exact recipe calldata is public
    ///         at scheduling time. A zero treasury delay enables it immediately.
    /// @param rewards Sorted, unique non-SDT reward tokens; SDT is always included.
    function setRecipe(Claim[] calldata claims, address[] calldata rewards) external onlyGovernance {
        if (claims.length == 0) revert InvalidRecipe();
        for (uint256 i; i < claims.length; ++i) {
            Claim calldata c = claims[i];
            if (c.data.length < 4 || c.target.code.length == 0 || c.target == safe
                || c.target == governance || c.target == address(this)
                || c.target == address(treasuryModule)) revert InvalidRecipe();
            bytes4 selector = bytes4(c.data[:4]);
            // The claim recipe is not an alternate treasury transfer/approval API.
            if (selector == IERC20.transfer.selector || selector == IERC20.approve.selector
                || selector == IERC20.transferFrom.selector || selector == 0x39509351
                || selector == 0xa457c2d7 || selector == 0xa22cb465
                || selector == 0x42842e0e || selector == 0xb88d4fde
                || selector == 0xf242432a || selector == 0x2eb2c2d6) revert InvalidRecipe();
        }
        for (uint256 i; i < rewards.length; ++i) {
            if (rewards[i].code.length == 0 || rewards[i] == address(SDT)
                || (i != 0 && rewards[i] <= rewards[i - 1])) revert InvalidRecipe();
        }
        bytes32 recipe = keccak256(abi.encode(claims, rewards));
        uint256 readyAt = block.timestamp + treasuryModule.delay();
        recipeReadyAt[recipe] = readyAt;
        emit RecipeApproved(recipe, readyAt);
    }

    /// @notice Immediately revoke an active or pending recipe.
    function removeRecipe(bytes32 recipe) external onlyGovernance {
        delete recipeReadyAt[recipe];
        emit RecipeRemoved(recipe);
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
    function harvest(Claim[] calldata claims, address[] calldata rewards) external nonReentrant {
        bytes32 recipe = keccak256(abi.encode(claims, rewards));
        uint256 readyAt = recipeReadyAt[recipe];
        if (readyAt == 0 || block.timestamp < readyAt) revert RecipeNotReady();
        uint256 initialSDT = SDT.balanceOf(safe);
        uint256[] memory initial = new uint256[](rewards.length);
        for (uint256 i; i < rewards.length; ++i) initial[i] = IERC20(rewards[i]).balanceOf(safe);
        for (uint256 i; i < claims.length; ++i) _call(claims[i].target, claims[i].data, claims[i].returnsBool);
        for (uint256 i; i < rewards.length; ++i) {
            IERC20 token = IERC20(rewards[i]);
            uint256 amount = token.balanceOf(safe) - initial[i];
            if (amount == 0) continue;
            uint256 previous = _approve(token, address(router), amount);
            // OmniRouter enforces its configured route and historical-price guard.
            _call(address(router), abi.encodeCall(router.swapExactInput,
                (address(token), address(SDT), amount, 0, safe, block.timestamp)), false);
            _restore(token, address(router), previous);
            if (token.balanceOf(safe) != initial[i]) revert BalanceMismatch();
        }
        uint256 sdtAmount = SDT.balanceOf(safe) - initialSDT;
        if (sdtAmount == 0) revert NoRewards();
        uint256 initialCYVLSDT = CYVLSDT.balanceOf(safe);
        uint256 previousSDT = _approve(SDT, address(locker), sdtAmount);
        bytes memory result = _call(address(locker), abi.encodeCall(locker.deposit, (sdtAmount, safe)), false);
        _restore(SDT, address(locker), previousSDT);
        uint256 minted = CYVLSDT.balanceOf(safe) - initialCYVLSDT;
        if (minted == 0 || minted != abi.decode(result, (uint256)) || SDT.balanceOf(safe) < initialSDT)
            revert BalanceMismatch();
        uint256 callerReward = Math.min(Math.mulDiv(minted, callerFeeBps, BPS), callerFeeCap);
        uint256 adminReward = Math.mulDiv(minted, adminFeeBps, BPS);
        uint256 stakingReward = minted - callerReward - adminReward;
        if (callerReward != 0) _call(address(CYVLSDT), abi.encodeCall(CYVLSDT.transfer, (msg.sender, callerReward)), true);
        if (adminReward != 0) _call(address(CYVLSDT), abi.encodeCall(CYVLSDT.transfer, (governance, adminReward)), true);
        uint256 previousCYVLSDT = _approve(CYVLSDT, staking, stakingReward);
        _call(staking, abi.encodeCall(IPoLRewardGauge.deposit_reward_token, (address(CYVLSDT), stakingReward)), false);
        _restore(CYVLSDT, staking, previousCYVLSDT);
        if (CYVLSDT.balanceOf(safe) != initialCYVLSDT) revert BalanceMismatch();
        emit Harvested(recipe, msg.sender, sdtAmount, minted, callerReward, adminReward, stakingReward);
    }

    /// @dev Exact temporary allowance, preserving any preexisting treasury allowance.
    function _approve(IERC20 token, address spender, uint256 amount) private returns (uint256 previous) {
        previous = token.allowance(safe, spender);
        if (previous != 0) _call(address(token), abi.encodeCall(token.approve, (spender, 0)), true);
        _call(address(token), abi.encodeCall(token.approve, (spender, amount)), true);
    }

    function _restore(IERC20 token, address spender, uint256 previous) private {
        uint256 remaining = token.allowance(safe, spender);
        if (remaining == previous) return;
        if (remaining != 0) _call(address(token), abi.encodeCall(token.approve, (spender, 0)), true);
        if (previous != 0) _call(address(token), abi.encodeCall(token.approve, (spender, previous)), true);
    }

    function _call(address target, bytes memory data, bool returnsBool) private returns (bytes memory result) {
        if (target.code.length == 0) revert CallFailed();
        bool success;
        (success, result) = IPoLSafeModuleAccount(safe).execTransactionFromModuleReturnData(target, 0, data, 0);
        if (!success || (returnsBool && result.length != 0
            && (result.length != 32 || !abi.decode(result, (bool))))) revert CallFailed();
    }
}
