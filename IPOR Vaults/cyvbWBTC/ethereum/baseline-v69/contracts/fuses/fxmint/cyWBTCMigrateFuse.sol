// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IFuseCommon} from "../IFuseCommon.sol";
import {FuseAction} from "../../interfaces/IPlasmaVault.sol";
import {FXMintLTVManager, IFXMintManagerVault, IFxSPNavForManager} from "./FXMintLTVManager.sol";
import {FXMintPositionStorage} from "./FXMintBalanceFuse.sol";
import {ConvexFXGaugeSupplyFuse} from "../convex/ConvexFXGaugeSupplyFuse.sol";
import {cyWBTCHarvestFuse} from "./cyWBTCHarvestFuse.sol";

/// @notice Admin/Alpha-only (through native IPOR execute) dust-share vault wind-down.
/// @dev Repeated calls follow native cooldown / one-operate-per-tx constraints.
///      Never accessible through the public action dispatcher.
contract cyWBTCMigrateFuse is IFuseCommon {
    using SafeERC20 for IERC20;
    uint256 public constant MARKET_ID = 49;
    address public immutable VERSION;
    address private immutable VAULT;
    FXMintLTVManager private immutable LTV_MANAGER;
    cyWBTCHarvestFuse private immutable HARVEST_FUSE;
    ConvexFXGaugeSupplyFuse private immutable CONVEX_FUSE;
    address private immutable FXSP;
    address private immutable USDC;
    address private immutable SWAP_FUSE;
    address public immutable FEE_RECEIVER;

    error IncorrectExecutionContext();
    error OutstandingVaultShares();
    error InvalidFeeReceiver();
    event Migrated(address indexed feeReceiver, uint256 wbtc);

    constructor(address manager_, address harvest_, address convexFuse_, address usdc_, address feeReceiver_, address swapFuse_) {
        VERSION = address(this);
        LTV_MANAGER = FXMintLTVManager(manager_);
        VAULT = LTV_MANAGER.VAULT();
        HARVEST_FUSE = cyWBTCHarvestFuse(harvest_);
        CONVEX_FUSE = ConvexFXGaugeSupplyFuse(convexFuse_);
        FXSP = CONVEX_FUSE.FXSP();
        USDC = usdc_;
        SWAP_FUSE = swapFuse_;
        if (feeReceiver_ == address(0) || feeReceiver_ == VAULT) revert InvalidFeeReceiver();
        FEE_RECEIVER = feeReceiver_;
    }

    /// @notice Convert idle vault WBTC to fxUSD for subsequent migration debt settlement.
    /// @dev Use the same registered swap fuse and router encoding as the LTV manager.
    function swapWBTCForFxUSD(uint256 amountWBTC) external {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        if (IERC20(VAULT).totalSupply() >= 2_000_000) revert OutstandingVaultShares();
        FuseAction[] memory actions = new FuseAction[](1);
        actions[0] = FuseAction(SWAP_FUSE, LTV_MANAGER.swapData(LTV_MANAGER.WBTC(), LTV_MANAGER.FXUSD(), amountWBTC));
        IFXMintManagerVault(VAULT).executeInternal(actions);
    }

    function migrate() external {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        if (IERC20(VAULT).totalSupply() >= 2_000_000) revert OutstandingVaultShares();
        FuseAction[] memory actions = new FuseAction[](2);
        actions[0] = FuseAction(address(HARVEST_FUSE), abi.encodeCall(cyWBTCHarvestFuse.harvest, ()));
        actions[1] = FuseAction(address(LTV_MANAGER), abi.encodeCall(FXMintLTVManager.unwindEmptyVault, ()));
        IFXMintManagerVault(VAULT).executeInternal(actions);
        // Only release WBTC once the entire supported investment path is empty.
        (uint128 requested,) = IFxSPNavForManager(FXSP).redeemRequests(VAULT);
        if (FXMintPositionStorage.get() != 0 || requested != 0 || IERC20(FXSP).balanceOf(VAULT) != 0 ||
            CONVEX_FUSE.stakedBalanceOf(VAULT) != 0 || IERC20(LTV_MANAGER.FXUSD()).balanceOf(VAULT) != 0 ||
            IERC20(USDC).balanceOf(VAULT) != 0 || IERC20(HARVEST_FUSE.FXN()).balanceOf(VAULT) != 0) return;
        if (IERC20(VAULT).totalSupply() >= 2_000_000) revert OutstandingVaultShares();
        IERC20 wbtc = IERC20(LTV_MANAGER.WBTC());
        uint256 amount = wbtc.balanceOf(VAULT);
        if (amount != 0) {
            wbtc.safeTransfer(FEE_RECEIVER, amount);
            emit Migrated(FEE_RECEIVER, amount);
        }
    }
}
