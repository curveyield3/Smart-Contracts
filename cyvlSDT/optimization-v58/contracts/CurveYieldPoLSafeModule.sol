// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ICurveYieldOmniRouter} from "./interfaces/ICurveYieldOmniRouter.sol";
import {ICurveYieldvlSDTLocker} from "./interfaces/ICurveYield.sol";

/// @dev Safe v1.4.1 ModuleManager ABI. Operation 0 is CALL.
interface IPoLSafeModuleAccount {
    function execTransactionFromModuleReturnData(address to, uint256 value, bytes calldata data, uint8 operation)
        external returns (bool success, bytes memory returnData);
}

/// @notice Timelocked, scoped treasury execution; all assets remain in the Safe.
/// @dev Policies constrain static ABI words, not the semantics of arbitrary nested calldata.
///      Approve only reviewed functions whose complete asset and authority effects are known.
contract CurveYieldPoLSafeModule {
    struct WordLock { uint32 word; bytes32 value; }
    struct Permission { bool enabled; uint256 maxValue; WordLock[] locks; }
    struct Pending { bytes32 digest; uint256 readyAt; }
    struct Call { address target; uint256 value; bytes data; }
    struct Claim { address target; bytes data; bool returnsBool; }

    address public immutable governance;
    address public immutable safe;
    address public immutable staking;
    IERC20 public immutable SDT;
    IERC20 public immutable CYVLSDT;
    ICurveYieldvlSDTLocker public immutable locker;
    ICurveYieldOmniRouter public immutable router;
    uint256 public delay;
    mapping(bytes32 => uint256) public recipeReadyAt;
    Pending public pendingDelay;
    mapping(address => mapping(bytes4 => Permission)) private permissions;
    mapping(address => mapping(bytes4 => Pending)) public pendingPermission;

    bytes4 private constant TRANSFER = 0xa9059cbb;
    bytes4 private constant APPROVE = 0x095ea7b3;
    bytes4 private constant INCREASE_ALLOWANCE = 0x39509351;
    bytes4 private constant DECREASE_ALLOWANCE = 0xa457c2d7;
    bytes4 private constant APPROVE_ALL = 0xa22cb465;
    bytes4 private constant TRANSFER_FROM = 0x23b872dd;
    bytes4 private constant SAFE_TRANSFER_FROM = 0x42842e0e;
    bytes4 private constant SAFE_TRANSFER_FROM_DATA = 0xb88d4fde;
    bytes4 private constant ERC1155_TRANSFER = 0xf242432a;
    bytes4 private constant ERC1155_BATCH = 0x2eb2c2d6;

    error Unauthorized();
    error InvalidPermission();
    error NotReady();
    error DisallowedCall();
    error ExecutionFailed();
    error InvalidRecipe();
    error NoRewards();
    error BalanceMismatch();

    event PermissionScheduled(address indexed target, bytes4 indexed selector, bytes32 digest, uint256 readyAt);
    event PermissionSet(address indexed target, bytes4 indexed selector, uint256 maxValue, WordLock[] locks);
    event PermissionRemoved(address indexed target, bytes4 indexed selector);
    event DelayScheduled(uint256 nextDelay, uint256 readyAt);
    event DelaySet(uint256 delay);
    event RecipeApproved(bytes32 indexed recipe, uint256 readyAt);
    event RecipeRemoved(bytes32 indexed recipe);

    constructor(address governance_, address safe_, address staking_, IERC20 sdt_, IERC20 cyvlSdt_,
        ICurveYieldvlSDTLocker locker_, ICurveYieldOmniRouter router_) {
        if (governance_ == address(0) || safe_ == address(0) || staking_ == address(0)
            || governance_ == safe_ || staking_ == safe_ || staking_ == governance_) revert InvalidPermission();
        governance = governance_;
        safe = safe_;
        staking = staking_;
        SDT = sdt_;
        CYVLSDT = cyvlSdt_;
        locker = locker_;
        router = router_;
    }

    modifier onlyGovernance() {
        if (msg.sender != governance) revert Unauthorized();
        _;
    }

    /// @notice Call once to schedule, then again with identical inputs after the existing delay.
    ///         With delay zero the configuration is applied immediately.
    function setPermission(address target, bytes4 selector, uint256 maxValue, WordLock[] calldata locks)
        external onlyGovernance
    {
        if (target.code.length == 0 || target == safe || target == governance || target == address(this))
            revert InvalidPermission();
        // No direct NFT or third-party transfer paths. ERC20 transfer is staking-only.
        if (selector == TRANSFER_FROM || selector == SAFE_TRANSFER_FROM || selector == SAFE_TRANSFER_FROM_DATA
            || selector == ERC1155_TRANSFER || selector == ERC1155_BATCH) revert InvalidPermission();
        bool approval = _isApproval(selector);
        bool spenderLocked;
        for (uint256 i; i < locks.length; ++i) {
            if (i != 0 && locks[i].word <= locks[i - 1].word) revert InvalidPermission();
            if (approval && locks[i].word == 0) {
                address spender = address(uint160(uint256(locks[i].value)));
                if (locks[i].value != bytes32(uint256(uint160(spender))) || spender.code.length == 0
                    || spender == safe || spender == governance || spender == address(this)) revert InvalidPermission();
                spenderLocked = true;
            }
        }
        if ((approval && !spenderLocked) || ((approval || selector == TRANSFER) && maxValue != 0))
            revert InvalidPermission();
        bytes32 digest = keccak256(abi.encode(maxValue, locks));
        Pending storage p = pendingPermission[target][selector];
        if (p.digest != digest && delay != 0) {
            p.digest = digest;
            p.readyAt = block.timestamp + delay;
            emit PermissionScheduled(target, selector, digest, p.readyAt);
            return;
        }
        if (p.digest == digest && block.timestamp < p.readyAt) revert NotReady();
        delete pendingPermission[target][selector];
        delete permissions[target][selector];
        Permission storage permission = permissions[target][selector];
        permission.enabled = true;
        permission.maxValue = maxValue;
        for (uint256 i; i < locks.length; ++i) permission.locks.push(locks[i]);
        emit PermissionSet(target, selector, maxValue, locks);
    }

    /// @notice Immediate removal also cancels any pending addition or replacement.
    function removePermission(address target, bytes4 selector) external onlyGovernance {
        delete permissions[target][selector];
        delete pendingPermission[target][selector];
        emit PermissionRemoved(target, selector);
    }

    /// @notice Current delay governs a change. Setting the current value cancels a pending change.
    function setDelay(uint256 nextDelay) external onlyGovernance {
        if (nextDelay == delay) {
            delete pendingDelay;
            emit DelaySet(delay);
            return;
        }
        bytes32 digest = keccak256(abi.encode(nextDelay));
        if (pendingDelay.digest != digest && delay != 0) {
            pendingDelay = Pending(digest, block.timestamp + delay);
            emit DelayScheduled(nextDelay, pendingDelay.readyAt);
            return;
        }
        if (pendingDelay.digest == digest && block.timestamp < pendingDelay.readyAt) revert NotReady();
        delete pendingDelay;
        delay = nextDelay;
        emit DelaySet(nextDelay);
    }

    function getPermission(address target, bytes4 selector)
        external view returns (bool enabled, uint256 maxValue, WordLock[] memory locks)
    {
        Permission storage p = permissions[target][selector];
        return (p.enabled, p.maxValue, p.locks);
    }

    /// @notice All calls are individually checked and atomically executed from the Safe.
    function execute(Call[] calldata calls) external onlyGovernance {
        for (uint256 i; i < calls.length; ++i) {
            Call calldata c = calls[i];
            _execute(c.target, c.value, c.data, false);
        }
    }

    /// @notice Schedule an exact reward-claim batch and its conversion tokens for one distributor.
    /// @dev Revocation is immediate. The distributor is part of the recipe hash; public callers
    ///      cannot invoke a recipe directly or redirect minted tokens. Every claim must also
    ///      satisfy the live treasury permission at execution time.
    function setHarvestRecipe(address distributor, Claim[] calldata claims, address[] calldata rewards)
        external onlyGovernance
    {
        if (distributor.code.length == 0 || claims.length == 0) revert InvalidRecipe();
        for (uint256 i; i < claims.length; ++i) {
            Claim calldata c = claims[i];
            if (c.data.length < 4) revert InvalidRecipe();
            bytes4 selector = bytes4(c.data[:4]);
            if (selector == TRANSFER || _isApproval(selector)) revert InvalidRecipe();
        }
        for (uint256 i; i < rewards.length; ++i) {
            if (rewards[i].code.length == 0 || rewards[i] == address(SDT)
                || (i != 0 && rewards[i] <= rewards[i - 1])) revert InvalidRecipe();
        }
        bytes32 recipe = keccak256(abi.encode(distributor, claims, rewards));
        uint256 readyAt = block.timestamp + delay;
        recipeReadyAt[recipe] = readyAt;
        emit RecipeApproved(recipe, readyAt);
    }

    function removeHarvestRecipe(bytes32 recipe) external onlyGovernance {
        delete recipeReadyAt[recipe];
        emit RecipeRemoved(recipe);
    }

    /// @notice Execute the approved harvest for its bound distributor. The calling distributor
    ///         must complete the fee split and gauge funding in the same transaction.
    function harvest(Claim[] calldata claims, address[] calldata rewards)
        external returns (uint256 sdtAmount, uint256 minted)
    {
        uint256 readyAt = recipeReadyAt[keccak256(abi.encode(msg.sender, claims, rewards))];
        if (readyAt == 0 || block.timestamp < readyAt) revert NotReady();
        uint256 initialSDT = SDT.balanceOf(safe);
        uint256[] memory initial = new uint256[](rewards.length);
        for (uint256 i; i < rewards.length; ++i) initial[i] = IERC20(rewards[i]).balanceOf(safe);
        for (uint256 i; i < claims.length; ++i) {
            Claim calldata c = claims[i];
            _execute(c.target, 0, c.data, c.returnsBool);
        }
        for (uint256 i; i < rewards.length; ++i) {
            IERC20 token = IERC20(rewards[i]);
            uint256 amount = token.balanceOf(safe) - initial[i];
            if (amount == 0) continue;
            uint256 previous = _setAllowance(token, address(router), amount);
            _call(address(router), 0, abi.encodeCall(router.swapExactInput,
                (address(token), address(SDT), amount, 0, safe, block.timestamp)), false);
            _setAllowance(token, address(router), previous);
            if (token.balanceOf(safe) != initial[i]) revert BalanceMismatch();
        }
        sdtAmount = SDT.balanceOf(safe) - initialSDT;
        if (sdtAmount == 0) revert NoRewards();
        uint256 previousSDT = _setAllowance(SDT, address(locker), sdtAmount);
        // Mint directly to the recipe-bound distribution module; no general Safe transfer exception.
        minted = abi.decode(_call(address(locker), 0,
            abi.encodeCall(locker.deposit, (sdtAmount, msg.sender)), false), (uint256));
        _setAllowance(SDT, address(locker), previousSDT);
        if (minted == 0 || SDT.balanceOf(safe) < initialSDT) revert BalanceMismatch();
    }

    function _setAllowance(IERC20 token, address spender, uint256 amount) private returns (uint256 previous) {
        previous = token.allowance(safe, spender);
        if (previous == amount) return previous;
        if (previous != 0) _call(address(token), 0, abi.encodeCall(token.approve, (spender, 0)), true);
        if (amount != 0) _call(address(token), 0, abi.encodeCall(token.approve, (spender, amount)), true);
    }

    function _execute(address target, uint256 value, bytes calldata data, bool returnsBool) private {
        bool tokenCall = _validate(target, value, data);
        _call(target, value, data, tokenCall || returnsBool);
    }

    function _validate(address target, uint256 value, bytes calldata data) private view returns (bool tokenCall) {
        if (data.length < 4 || target.code.length == 0) revert DisallowedCall();
        bytes4 selector = bytes4(data[:4]);
        Permission storage p = permissions[target][selector];
        if (!p.enabled || value > p.maxValue) revert DisallowedCall();
        for (uint256 j; j < p.locks.length; ++j) {
            WordLock storage rule = p.locks[j];
            uint256 offset = 4 + uint256(rule.word) * 32;
            if (data.length < offset + 32 || bytes32(data[offset:offset + 32]) != rule.value)
                revert DisallowedCall();
        }
        tokenCall = selector == TRANSFER || _isApproval(selector);
        if (selector == TRANSFER && (data.length != 68
            || bytes32(data[4:36]) != bytes32(uint256(uint160(staking))))) revert DisallowedCall();
        if (_isApproval(selector) && data.length != 68) revert DisallowedCall();
    }

    function _call(address target, uint256 value, bytes memory data, bool returnsBool)
        private returns (bytes memory result)
    {
        bool success;
        (success, result) = IPoLSafeModuleAccount(safe).execTransactionFromModuleReturnData(target, value, data, 0);
        if (!success || (returnsBool && result.length != 0
            && (result.length != 32 || !abi.decode(result, (bool))))) revert ExecutionFailed();
    }

    function _isApproval(bytes4 selector) private pure returns (bool) {
        return selector == APPROVE || selector == INCREASE_ALLOWANCE || selector == DECREASE_ALLOWANCE
            || selector == APPROVE_ALL;
    }
}
