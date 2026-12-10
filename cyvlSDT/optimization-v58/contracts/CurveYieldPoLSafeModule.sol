// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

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

    address public immutable governance;
    address public immutable safe;
    address public immutable staking;
    uint256 public delay;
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

    event PermissionScheduled(address indexed target, bytes4 indexed selector, bytes32 digest, uint256 readyAt);
    event PermissionSet(address indexed target, bytes4 indexed selector, uint256 maxValue, WordLock[] locks);
    event PermissionRemoved(address indexed target, bytes4 indexed selector);
    event DelayScheduled(uint256 nextDelay, uint256 readyAt);
    event DelaySet(uint256 delay);

    constructor(address governance_, address safe_, address staking_) {
        if (governance_ == address(0) || safe_ == address(0) || staking_ == address(0)
            || governance_ == safe_ || staking_ == safe_ || staking_ == governance_) revert InvalidPermission();
        governance = governance_;
        safe = safe_;
        staking = staking_;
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
            if (c.data.length < 4 || c.target.code.length == 0) revert DisallowedCall();
            bytes4 selector = bytes4(c.data[:4]);
            Permission storage p = permissions[c.target][selector];
            if (!p.enabled || c.value > p.maxValue) revert DisallowedCall();
            for (uint256 j; j < p.locks.length; ++j) {
                WordLock storage rule = p.locks[j];
                uint256 offset = 4 + uint256(rule.word) * 32;
                if (c.data.length < offset + 32 || bytes32(c.data[offset:offset + 32]) != rule.value)
                    revert DisallowedCall();
            }
            bool tokenCall = selector == TRANSFER || _isApproval(selector);
            if (selector == TRANSFER && (c.data.length != 68
                || bytes32(c.data[4:36]) != bytes32(uint256(uint160(staking))))) revert DisallowedCall();
            if (_isApproval(selector) && c.data.length != 68) revert DisallowedCall();
            (bool success, bytes memory result) = IPoLSafeModuleAccount(safe)
                .execTransactionFromModuleReturnData(c.target, c.value, c.data, 0);
            if (!success || (tokenCall && result.length != 0
                && (result.length != 32 || !abi.decode(result, (bool))))) revert ExecutionFailed();
        }
    }

    function _isApproval(bytes4 selector) private pure returns (bool) {
        return selector == APPROVE || selector == INCREASE_ALLOWANCE || selector == DECREASE_ALLOWANCE
            || selector == APPROVE_ALL;
    }
}
