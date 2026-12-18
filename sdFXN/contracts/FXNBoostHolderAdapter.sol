// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IProtocolController} from "src/interfaces/IProtocolController.sol";
import {IFXNBoostHolderCommands} from "./FXNBoostShareMerchant.sol";

interface IFXNHolderSafe {
    function execTransactionFromModuleReturnData(address to, uint256 value, bytes memory data, uint8 operation)
        external returns (bool success, bytes memory returnData);
}

interface IFXNHolderVoter {
    function governance() external view returns (address);
    function locker() external view returns (address);
    function execute(address to, uint256 value, bytes calldata data) external returns (bool, bytes memory);
}

interface IFXNHolderLocker {
    function governance() external view returns (address);
}

interface IFXNHolderGauge {
    function governanceToken() external view returns (address);
    function isStakerAllowed(address owner, address staker) external view returns (bool);
    function toggleVoteSharing(address staker) external;
}

/// @notice Fixed-purpose Safe module: executes only the native holder's FXN gauge vote-sharing toggle.
/// @dev A separate Safe action must enable this module. It accepts no arbitrary execution calldata.
contract FXNBoostHolderAdapter is IFXNBoostHolderCommands {
    bytes4 private constant FXN_ID = bytes4(keccak256("FXN"));

    address public immutable MERCHANT;
    IFXNHolderSafe public immutable SAFE;
    IFXNHolderVoter public immutable VOTER;
    address public immutable LOCKER;
    address public immutable FXN;
    IProtocolController public immutable CONTROLLER;

    // Keep admission sticky so a later controller shutdown/delisting cannot strand revocations.
    mapping(address => bool) public admittedGauge;

    error Unauthorized();
    error InvalidBinding();
    error InvalidGauge();
    error ExistingShare();
    error ToggleFailed();

    event GaugeAdmitted(address indexed gauge);

    constructor(address merchant, IFXNHolderSafe safe, IFXNHolderVoter voter,
        address locker, address fxn, IProtocolController controller) {
        if (merchant == address(0) || address(safe) == address(0) || locker == address(0)
            || fxn == address(0) || address(controller) == address(0)
            || voter.governance() != address(safe) || voter.locker() != locker
            || IFXNHolderLocker(locker).governance() != address(voter) || controller.locker(FXN_ID) != locker)
            revert InvalidBinding();
        MERCHANT = merchant;
        SAFE = safe;
        VOTER = voter;
        LOCKER = locker;
        FXN = fxn;
        CONTROLLER = controller;
    }

    function admitGauge(address gauge) external {
        if (msg.sender != address(SAFE)) revert Unauthorized();
        (address vault,,,bytes4 protocol,bool shutdown) = CONTROLLER.gauge(gauge);
        if (vault == address(0) || protocol != FXN_ID || shutdown || IFXNHolderGauge(gauge).governanceToken() != FXN)
            revert InvalidGauge();
        admittedGauge[gauge] = true;
        emit GaugeAdmitted(gauge);
    }

    function shareBoost(address gauge, address beneficiary) external {
        _setSharing(gauge, beneficiary, true);
    }

    function cancelBoost(address gauge, address beneficiary) external {
        _setSharing(gauge, beneficiary, false);
    }

    function _setSharing(address gauge, address beneficiary, bool allow) private {
        if (msg.sender != MERCHANT) revert Unauthorized();
        if (!admittedGauge[gauge] || beneficiary == address(0) || beneficiary == LOCKER) revert InvalidGauge();
        IFXNHolderGauge g = IFXNHolderGauge(gauge);
        bool current = g.isStakerAllowed(LOCKER, beneficiary);
        if (current == allow) {
            // Never lease or later revoke a holder permission predating this lease.
            if (allow) revert ExistingShare();
            return;
        }
        bytes memory data = abi.encodeCall(g.toggleVoteSharing, (beneficiary));
        (bool called, bytes memory result) = SAFE.execTransactionFromModuleReturnData(
            address(VOTER), 0, abi.encodeCall(VOTER.execute, (gauge, 0, data)), 0);
        if (!called) revert ToggleFailed();
        (bool relayed,) = abi.decode(result, (bool, bytes));
        if (!relayed || g.isStakerAllowed(LOCKER, beneficiary) != allow) revert ToggleFailed();
    }
}
