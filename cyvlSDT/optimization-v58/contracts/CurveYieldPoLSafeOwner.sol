// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @dev Safe v1.4.1 OwnerManager and Safe transaction ABI.
interface IPoLSafeOwnerAccount {
    function getOwners() external view returns (address[] memory);
    function getThreshold() external view returns (uint256);
    function addOwnerWithThreshold(address owner, uint256 threshold) external;
    function execTransaction(address to, uint256 value, bytes calldata data, uint8 operation,
        uint256 safeTxGas, uint256 baseGas, uint256 gasPrice, address gasToken,
        address payable refundReceiver, bytes calldata signatures) external payable returns (bool);
}

/// @notice Sole initial owner of the PoL Safe. No general execution or signing interface.
/// @dev Adding a new owner at threshold one is a deliberate recovery operation: the
///      new owner gains native Safe authority after the independent recovery delay.
contract CurveYieldPoLSafeOwner {
    address public immutable governance;
    IPoLSafeOwnerAccount public immutable safe;
    uint256 public immutable recoveryDelay;
    address public pendingOwner;
    uint256 public readyAt;

    error Unauthorized();
    error InvalidOwner();
    error NotReady();
    error NotSoleOwner();
    error ExecutionFailed();

    event OwnershipScheduled(address indexed newOwner, uint256 readyAt);
    event OwnershipCancelled(address indexed newOwner);
    event OwnerAdded(address indexed newOwner);

    constructor(address governance_, address safe_, uint256 recoveryDelay_) {
        if (governance_ == address(0) || safe_ == address(0) || governance_ == safe_ || recoveryDelay_ == 0)
            revert InvalidOwner();
        governance = governance_;
        safe = IPoLSafeOwnerAccount(safe_);
        recoveryDelay = recoveryDelay_;
    }

    modifier onlyGovernance() {
        if (msg.sender != governance) revert Unauthorized();
        _;
    }

    /// @notice Schedule an owner addition, then repeat the identical call after the delay.
    function addOwner(address newOwner) external onlyGovernance {
        if (newOwner == address(0) || newOwner == address(1) || newOwner == address(safe)
            || newOwner == address(this)) revert InvalidOwner();
        address[] memory owners = safe.getOwners();
        if (owners.length != 1 || owners[0] != address(this) || safe.getThreshold() != 1) revert NotSoleOwner();
        if (pendingOwner != newOwner) {
            pendingOwner = newOwner;
            readyAt = block.timestamp + recoveryDelay;
            emit OwnershipScheduled(newOwner, readyAt);
            return;
        }
        if (block.timestamp < readyAt) revert NotReady();
        delete pendingOwner;
        delete readyAt;
        // Native Safe transaction authorized solely by this contract as the calling owner.
        // No arbitrary transaction data, hash approval, or ERC-1271 signature endpoint is exposed.
        if (!safe.execTransaction(address(safe), 0,
            abi.encodeCall(IPoLSafeOwnerAccount.addOwnerWithThreshold, (newOwner, 1)),
            0, 0, 0, 0, address(0), payable(address(0)),
            abi.encodePacked(bytes32(uint256(uint160(address(this)))), bytes32(0), uint8(1))))
            revert ExecutionFailed();
        emit OwnerAdded(newOwner);
    }

    function cancelOwnershipTransfer() external onlyGovernance {
        address previous = pendingOwner;
        delete pendingOwner;
        delete readyAt;
        emit OwnershipCancelled(previous);
    }
}
