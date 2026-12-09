// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IFuseCommon} from "../IFuseCommon.sol";
import {IMarketBalanceFuse} from "../IMarketBalanceFuse.sol";
import {IPriceOracleMiddleware} from "../../price_oracle/IPriceOracleMiddleware.sol";
import {PlasmaVaultLib} from "../../libraries/PlasmaVaultLib.sol";
import {PlasmaVaultConfigLib} from "../../libraries/PlasmaVaultConfigLib.sol";
import {IporMath} from "../../libraries/math/IporMath.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Minimal view interface required of the actual fxMINT NFT long pool.
interface IFXMintWBTCPositionPool {
    function ownerOf(uint256 positionId) external view returns (address);
    function getPosition(uint256 positionId) external view returns (uint256 rawCollateral, uint256 rawDebt);
    function collateralToken() external view returns (address);
    function fxUSD() external view returns (address);
    function poolManager() external view returns (address);
}

interface IFXMintPoolManagerScaling {
    function getTokenScalingFactor(address token) external view returns (uint256);
}

interface IFXMintInstantLiquidityManager {
    function maxInstantWithdrawableWbtc() external view returns (uint256);
}

/// @dev Dedicated namespaced position storage in the PlasmaVault delegatecall context.
library FXMintPositionStorage {
    bytes32 private constant SLOT = keccak256("curveyield.cywbtc.fxmint.positionId.v1");

    function get() internal view returns (uint256 id) {
        bytes32 slot = SLOT;
        assembly ("memory-safe") { id := sload(slot) }
    }

    function set(uint256 id) internal {
        bytes32 slot = SLOT;
        assembly ("memory-safe") { sstore(slot, id) }
    }
}

/// @title FXMintBalanceFuse
/// @notice A single fxMINT WBTC collateral minus fxUSD debt position in USD WAD.
/// @dev Passive IPOR balance fuse; the position ID is stored in PlasmaVault storage.
contract FXMintBalanceFuse is IFuseCommon, IMarketBalanceFuse {
    uint256 public immutable MARKET_ID; // 49: instant; separate assigned market: residual
    address public immutable VERSION; // Self address when delegatecalled as a fuse

    address public immutable VAULT;
    address public immutable FXMINT_WBTC_POOL;
    address public immutable FXMINT_POOL_MANAGER;
    address public immutable WBTC;
    address public immutable FXUSD;
    address public immutable MANAGER;

    error ZeroAddress();
    error NetPositionInsolvent(uint256 collateralUsd,uint256 debtUsd);
    error ZeroScalingFactor();
    error MustExecuteThroughPlasmaVault();
    error UnapprovedMarket();
    error UnexpectedPositionOwner(uint256 positionId);
    error InstantLiquidityExceedsNetValue(uint256 liquidUsd, uint256 netUsd);

    /// @param vault_ Exact PlasmaVault whose fxMINT position is reported.
    /// @param fxmintWbtcPool_ Real f(x) WBTC NFT position pool.
    /// @param wbtc_ Canonical underlying WBTC token; expected to have 8 decimals.
    /// @param fxusd_ Canonical real fxUSD debt token; expected to have 18 decimals.
    constructor(
        address vault_, address fxmintWbtcPool_, address wbtc_, address fxusd_,
        address manager_, uint256 marketId_
    ) {
        if (
            vault_ == address(0) || fxmintWbtcPool_ == address(0) ||
            wbtc_ == address(0) || fxusd_ == address(0) || manager_ == address(0) || marketId_ == 0 || marketId_ == 7
        ) revert ZeroAddress();

        VAULT = vault_;
        VERSION = address(this);
        MARKET_ID = marketId_;
        MANAGER = manager_;
        FXMINT_WBTC_POOL = fxmintWbtcPool_;
        WBTC = wbtc_;
        FXUSD = fxusd_;

        IFXMintWBTCPositionPool pool = IFXMintWBTCPositionPool(fxmintWbtcPool_);
        require(pool.collateralToken() == wbtc_, "WBTC_POOL_MISMATCH");
        require(pool.fxUSD() == fxusd_, "FXUSD_POOL_MISMATCH");
        address poolManager = pool.poolManager();
        if (poolManager == address(0)) revert ZeroAddress();
        FXMINT_POOL_MANAGER = poolManager;
    }

    /// @notice Read the position ID via PlasmaVault's native UniversalReader.
    function positionId() external view returns (uint256) {
        if (address(this) != VAULT) revert MustExecuteThroughPlasmaVault();
        return FXMintPositionStorage.get();
    }

    /// @notice One non-overlapping component of the fxMINT net position USD value.
    /// @dev IPOR delegates this view through the vault, where the NFT ID is stored.
    function balanceOf() external view override returns(uint256 netUsdWad) {
        if(address(this)!=VAULT) revert MustExecuteThroughPlasmaVault();
        (uint256 rawCollateral,uint256 rawDebt)=_readPosition();
        if(rawCollateral==0&&rawDebt==0) return 0;
        if(!PlasmaVaultConfigLib.isSubstrateAsAssetGranted(MARKET_ID, FXMINT_WBTC_POOL)) revert UnapprovedMarket();
        uint256 scale=IFXMintPoolManagerScaling(FXMINT_POOL_MANAGER).getTokenScalingFactor(WBTC);
        if(scale==0) revert ZeroScalingFactor();
        address middleware=PlasmaVaultLib.getPriceOracleMiddleware();
        (uint256 wbtcPrice,uint256 wbtcDecimals)=IPriceOracleMiddleware(middleware).getAssetPrice(WBTC);
        (uint256 fxusdPrice,uint256 fxusdDecimals)=IPriceOracleMiddleware(middleware).getAssetPrice(FXUSD);
        uint256 collateralUSD=Math.mulDiv(rawCollateral,IporMath.convertToWad(wbtcPrice,wbtcDecimals)*1e10,scale);
        uint256 debtUSD=IporMath.convertToWad(rawDebt*fxusdPrice,18+fxusdDecimals);
        if(debtUSD>collateralUSD) revert NetPositionInsolvent(collateralUSD,debtUSD);
        uint256 netUsd = collateralUSD - debtUSD;
        uint256 liquidWBTC = IFXMintInstantLiquidityManager(MANAGER).maxInstantWithdrawableWbtc();
        uint256 liquidUsd = Math.mulDiv(liquidWBTC, IporMath.convertToWad(wbtcPrice, wbtcDecimals), 1e8);
        if (liquidUsd > netUsd) revert InstantLiquidityExceedsNetValue(liquidUsd, netUsd);
        return MARKET_ID == 49 ? liquidUsd : netUsd - liquidUsd;
    }

    function _readPosition() private view returns (uint256 rawCollateral, uint256 rawDebt) {
        uint256 id = FXMintPositionStorage.get();
        if (id == 0) return (0, 0);
        IFXMintWBTCPositionPool pool = IFXMintWBTCPositionPool(FXMINT_WBTC_POOL);
        if (pool.ownerOf(id) != VAULT) revert UnexpectedPositionOwner(id);
        return pool.getPosition(id);
    }
}
