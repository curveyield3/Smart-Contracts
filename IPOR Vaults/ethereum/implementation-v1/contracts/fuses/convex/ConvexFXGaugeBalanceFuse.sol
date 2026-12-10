// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.30;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IMarketBalanceFuse} from "../IMarketBalanceFuse.sol";
import {PlasmaVaultConfigLib} from "../../libraries/PlasmaVaultConfigLib.sol";
import {PlasmaVaultLib} from "../../libraries/PlasmaVaultLib.sol";
import {IPriceOracleMiddleware} from "../../price_oracle/IPriceOracleMiddleware.sol";
import {IConvexFXPoolRegistry} from "./ConvexFXGaugeSupplyFuse.sol";

interface IConvexFXGaugeBalance {
    function balanceOf(address owner) external view returns(uint256);
}
/// @dev Minimal protocol-specific adaptation of IPOR-Labs/ipor-fusion/contracts/fuses/curve_gauge/CurveChildLiquidityGaugeErc4626BalanceFuse.sol
///      at commit 636bb4c2b78826586a0c0c8c9083c5c285692657. IPOR's delegatecall, substrate and market ID model is retained.

/// @notice USD value of fxSP actually staked in this PlasmaVault's personal Convex PID 37 vault.
contract ConvexFXGaugeBalanceFuse is IMarketBalanceFuse {
    error ConvexFXGaugeBalanceFuseInvalidMarketId();
    address public immutable VERSION;
    uint256 public immutable MARKET_ID;
    address public immutable REGISTRY;
    uint256 public constant PID=37;
    error ConvexFXGaugeBalanceFuseWrongGauge(address gauge);
    constructor(uint256 marketId_,address registry_){
        if(marketId_==0) revert ConvexFXGaugeBalanceFuseInvalidMarketId();
        VERSION=address(this);
        MARKET_ID=marketId_;
        REGISTRY=registry_;
    }
    function balanceOf() external view override returns(uint256){
        bytes32[] memory substrates=PlasmaVaultConfigLib.getMarketSubstrates(MARKET_ID);
        address personal=IConvexFXPoolRegistry(REGISTRY).vaultMap(PID,address(this));
        if(personal==address(0))return 0;
        uint256 balance;
        for(uint256 i;i<substrates.length;++i){
            address gauge=PlasmaVaultConfigLib.bytes32ToAddress(substrates[i]);
            (,address expectedGauge,address fxsp,,uint8 active)=IConvexFXPoolRegistry(REGISTRY).poolInfo(PID);
            if(gauge!=expectedGauge || active!=1) revert ConvexFXGaugeBalanceFuseWrongGauge(gauge);
            uint256 staked=IConvexFXGaugeBalance(gauge).balanceOf(personal);
            if(staked!=0) {
                (uint256 price,uint256 priceDecimals)=IPriceOracleMiddleware(PlasmaVaultLib.getPriceOracleMiddleware()).getAssetPrice(fxsp);
                balance+=Math.mulDiv(staked,price,10**priceDecimals);
            }
        }
        return balance;
    }
}
