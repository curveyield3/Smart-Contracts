// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IFuseCommon} from "../IFuseCommon.sol";
import {IFuseInstantWithdraw} from "../IFuseInstantWithdraw.sol";

interface IFXMintInstantManager is IFuseInstantWithdraw {
    function VERSION() external view returns (address);
    function MARKET_ID() external view returns (uint256);
    function VAULT() external view returns (address);
}

/// @notice Stateless native instant-withdraw queue entry for the approved FXMint market.
/// @dev Runs the existing LTV manager policy in the same vault context, with no new permissions.
contract FXMintInstantWithdrawFuse is IFuseCommon, IFuseInstantWithdraw {
    uint256 public immutable MARKET_ID;
    address public immutable VERSION;
    address public immutable VAULT;
    address public immutable LTV_MANAGER;

    error InvalidManager();
    error IncorrectExecutionContext();

    constructor(address vault_, address manager_) {
        if (vault_.code.length == 0 || manager_.code.length == 0) revert InvalidManager();
        IFXMintInstantManager config = IFXMintInstantManager(manager_);
        if (config.VERSION() != manager_ || config.VAULT() != vault_ || config.MARKET_ID() != 49) {
            revert InvalidManager();
        }
        VERSION = address(this);
        MARKET_ID = 49;
        VAULT = vault_;
        LTV_MANAGER = manager_;
    }

    function instantWithdraw(bytes32[] calldata params) external override {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        (bool ok, bytes memory result) = LTV_MANAGER.delegatecall(
            abi.encodeCall(IFuseInstantWithdraw.instantWithdraw, (params))
        );
        if (!ok) assembly ("memory-safe") {
            revert(add(result, 32), mload(result))
        }
    }
}
