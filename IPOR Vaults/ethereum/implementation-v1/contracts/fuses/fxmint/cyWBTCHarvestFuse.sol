// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IFuseCommon} from "../IFuseCommon.sol";
import {FuseAction} from "../../interfaces/IPlasmaVault.sol";
import {FXMintLTVManager, IFXMintManagerVault} from "./FXMintLTVManager.sol";
import {ConvexFXGaugeSupplyFuse, IConvexFXPoolRegistry} from "../convex/ConvexFXGaugeSupplyFuse.sol";

interface ICyWBTCConvexRewards {
    function getReward() external;
}

/// @notice Claim FXN directly from the native Convex PID 37 personal vault,
///         swap through the registered IPOR swap fuse and compound via the LTV manager.
contract cyWBTCHarvestFuse is IFuseCommon {
    uint256 public constant MARKET_ID = 17;
    address public immutable VERSION;
    address private immutable VAULT;
    FXMintLTVManager private immutable LTV_MANAGER;
    address private immutable REGISTRY;
    address private immutable SWAP_FUSE;
    address public immutable FXN;
    address private immutable WBTC;

    error IncorrectExecutionContext();

    // The verified OmniRouter raises this only when the route-protected
    // minimum output rounds to zero in the target token's native units.
    bytes4 private constant ROUTER_DUST_MINIMUM = bytes4(keccak256("ErrDustMinimum()"));
    event HarvestDeferredBelowSwapMinimum(uint256 fxnRetained);

    constructor(address manager_, address convexFuse_, address swapFuse_, address fxn_) {
        VERSION = address(this);
        LTV_MANAGER = FXMintLTVManager(manager_);
        VAULT = LTV_MANAGER.VAULT();
        WBTC = LTV_MANAGER.WBTC();
        REGISTRY = ConvexFXGaugeSupplyFuse(convexFuse_).REGISTRY();
        SWAP_FUSE = swapFuse_;
        FXN = fxn_;
    }

    function harvest() external {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        address personal = IConvexFXPoolRegistry(REGISTRY).vaultMap(37, VAULT);
        if (personal != address(0)) ICyWBTCConvexRewards(personal).getReward();
        uint256 amount = IERC20(FXN).balanceOf(VAULT);
        if (amount == 0) return;
        // For dust-share migration, claim and convert but never re-open leverage.
        bool compound = IERC20(VAULT).totalSupply() >= 2_000_000;
        FuseAction[] memory actions = new FuseAction[](compound ? 2 : 1);
        actions[0] = FuseAction(SWAP_FUSE, LTV_MANAGER.swapData(FXN, WBTC, amount));
        if (compound) actions[1] = FuseAction(address(LTV_MANAGER), abi.encodeCall(FXMintLTVManager.rebalanceUp, (0)));
        try IFXMintManagerVault(VAULT).executeInternal(actions) {} catch (bytes memory reason) {
            // Keep the claimed FXN in the vault (market 7) for the next harvest.
            // Never swallow slippage, oracle, or any unrelated execution failure.
            if (reason.length != 4 || bytes4(reason) != ROUTER_DUST_MINIMUM) {
                assembly ("memory-safe") { revert(add(reason, 32), mload(reason)) }
            }
            emit HarvestDeferredBelowSwapMinimum(amount);
        }
    }
}
