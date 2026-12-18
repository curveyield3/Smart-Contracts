// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {FuseAction, IPlasmaVault} from "../../interfaces/IPlasmaVault.sol";
import {FXMintLTVManager} from "./FXMintLTVManager.sol";
import {cyWBTCHarvestFuse} from "./cyWBTCHarvestFuse.sol";

/// @notice Permissionless, fixed-selector dispatcher; grant IPOR ALPHA_ROLE to
///         this contract. It is NOT a delegatecall fuse and must not be registered
///         as one. It holds no user assets and offers no arbitrary-call route.
contract cyWBTCPublicActionFuse {
    IPlasmaVault private immutable VAULT;
    FXMintLTVManager private immutable LTV_MANAGER;
    address private immutable HARVEST_FUSE;

    error MaintenanceUnavailable();

    constructor(address manager_, address harvest_) {
        LTV_MANAGER = FXMintLTVManager(manager_);
        VAULT = IPlasmaVault(LTV_MANAGER.VAULT());
        HARVEST_FUSE = harvest_;
    }

    function rebalanceUp() external {
        _execute(address(LTV_MANAGER), abi.encodeCall(FXMintLTVManager.rebalanceUp, (0)));
    }

    function rebalanceDown() external {
        _execute(address(LTV_MANAGER), abi.encodeCall(FXMintLTVManager.rebalanceDown, ()));
    }

    function harvest() external {
        _execute(HARVEST_FUSE, abi.encodeCall(cyWBTCHarvestFuse.harvest, ()));
    }

    /// @notice Start the user's native IPOR request, or advance the one pending
    ///         request. The existing manager validates allowance, ownership and cooldown.
    /// @dev Manager's pending state lives on its implementation, NOT in vault storage.
    ///      Its existing calls to IPOR execute/releaseFunds retain their native roles.
    function fulfillScheduledWithdrawal(address user) external {
        (address pending,,,,,,,) = LTV_MANAGER.pendingRequest();
        if (pending == address(0)) LTV_MANAGER.initializeFulfillWithdrawRequest(user);
        else LTV_MANAGER.finalizeFulfillWithdrawRequest();
    }

    function _execute(address fuse, bytes memory data) private {
        // Do not re-open positions when the vault is eligible for dust-share migration.
        if (IERC20(address(VAULT)).totalSupply() < 2_000_000) revert MaintenanceUnavailable();
        FuseAction[] memory actions = new FuseAction[](1);
        actions[0] = FuseAction(fuse, data);
        VAULT.execute(actions);
    }
}
