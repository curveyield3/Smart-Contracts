// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IFuseCommon} from "../IFuseCommon.sol";
import {IMarketBalanceFuse} from "../IMarketBalanceFuse.sol";
import {IPriceOracleMiddleware} from "../../price_oracle/IPriceOracleMiddleware.sol";
import {PlasmaVaultConfigLib} from "../../libraries/PlasmaVaultConfigLib.sol";
import {PlasmaVaultLib} from "../../libraries/PlasmaVaultLib.sol";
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
    // Keep the existing Vault registration slot for this accounting repair.
    // A recognized market ID alone does not give this custom fuse a frontend adapter.
    uint256 public constant MARKET_ID = 49;
    address public immutable VERSION; // Self address when delegatecalled as a fuse

    address public immutable VAULT;
    address public immutable FXMINT_WBTC_POOL;
    address public immutable FXMINT_POOL_MANAGER;
    address public immutable WBTC;
    address public immutable FXUSD;

    error ZeroAddress();
    error NetPositionInsolvent(uint256 collateralUsd,uint256 debtUsd);
    error ZeroScalingFactor();
    error InvalidAssetPrice(address asset);
    error PoolNotGranted(address pool);
    error ERC721NonexistentToken(uint256 tokenId);
    error MustExecuteThroughPlasmaVault();

    /// @param vault_ Exact PlasmaVault whose fxMINT position is reported.
    /// @param fxmintWbtcPool_ Real f(x) WBTC NFT position pool.
    /// @param wbtc_ Canonical underlying WBTC token; expected to have 8 decimals.
    /// @param fxusd_ Canonical real fxUSD debt token; expected to have 18 decimals.
    constructor(address vault_, address fxmintWbtcPool_, address wbtc_, address fxusd_) {
        if (
            vault_ == address(0) || fxmintWbtcPool_ == address(0) ||
            wbtc_ == address(0) || fxusd_ == address(0)
        ) revert ZeroAddress();

        VAULT = vault_;
        VERSION = address(this);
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

    /// @notice Real net collateral/debt USD valuation for IPOR market 49.
    /// @dev IPOR delegates this view through the vault, where the NFT ID is stored.
    function balanceOf() public view virtual override returns(uint256) {
        return netEquityUsd();
    }

    function netEquityUsd() public view returns(uint256 netUsdWad) {
        if(address(this)!=VAULT) revert MustExecuteThroughPlasmaVault();
        (uint256 rawCollateral,uint256 rawDebt)=_readPosition();
        if(rawCollateral==0&&rawDebt==0) return 0;
        if (!PlasmaVaultConfigLib.isSubstrateAsAssetGranted(MARKET_ID, FXMINT_WBTC_POOL)) {
            revert PoolNotGranted(FXMINT_WBTC_POOL);
        }
        IPriceOracleMiddleware middleware = IPriceOracleMiddleware(PlasmaVaultLib.getPriceOracleMiddleware());
        uint256 collateralUSD;
        if (rawCollateral != 0) {
            uint256 scale = IFXMintPoolManagerScaling(FXMINT_POOL_MANAGER).getTokenScalingFactor(WBTC);
            if (scale == 0) revert ZeroScalingFactor();
            (uint256 price, uint256 decimals) = middleware.getAssetPrice(WBTC);
            if (price == 0) revert InvalidAssetPrice(WBTC);
            // Apply the pool's scaling in one operation; never round through 8-decimal WBTC first.
            collateralUSD = Math.mulDiv(rawCollateral, IporMath.convertToWad(price, decimals) * 1e10, scale);
        }
        uint256 debtUSD;
        if (rawDebt != 0) {
            (uint256 price, uint256 decimals) = middleware.getAssetPrice(FXUSD);
            if (price == 0) revert InvalidAssetPrice(FXUSD);
            // fxUSD raw debt is already 18-decimal token units; use a full-precision product.
            debtUSD = Math.mulDiv(rawDebt, price, 10 ** decimals);
        }
        if(debtUSD>collateralUSD) revert NetPositionInsolvent(collateralUSD,debtUSD);
        return collateralUSD-debtUSD;
    }

    function _readPosition() private view returns (uint256 rawCollateral, uint256 rawDebt) {
        uint256 id = FXMintPositionStorage.get();
        if (id == 0) return (0, 0);
        IFXMintWBTCPositionPool pool = IFXMintWBTCPositionPool(FXMINT_WBTC_POOL);
        // A burned or no-longer-owned NFT conveys no current position to the vault.
        // Unexpected getPosition failures propagate rather than silently hide real debt.
        try pool.ownerOf(id) returns (address observedOwner) {
            if (observedOwner != VAULT) return (0, 0);
        } catch (bytes memory reason) {
            // The exact live implementation reports a burned ID via this ERC-721 error.
            // Any other failure is unknown accounting, not a zero-valued position.
            if (keccak256(reason) == keccak256(abi.encodeWithSelector(ERC721NonexistentToken.selector, id))) {
                return (0, 0);
            }
            assembly ("memory-safe") { revert(add(reason, 0x20), mload(reason)) }
        }
        return pool.getPosition(id);
    }
}
