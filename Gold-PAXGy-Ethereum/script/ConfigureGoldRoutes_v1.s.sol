// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.30;

import {Script} from "forge-std/Script.sol";
import {GoldDeploymentConfig, IGoldOmniRouter} from "./GoldDeploymentConfig_v1.sol";

import {CurveYieldGoldLoopFuse} from "../contracts/fuses/curveyield/CurveYieldGoldLoopFuse_v2.sol";
import {CurveYieldGoldSwapOracle} from "../contracts/price_oracle/price_feed/CurveYieldGoldSwapOracle_v1.sol";

/// @notice Configures the two gold pair routes after strategy deployment using its stored-price oracle.
contract ConfigureGoldRoutes is Script, GoldDeploymentConfig {
    struct PoolKey { address currency0; address currency1; uint24 fee; int24 tickSpacing; address hooks; }

    function run() external {
        require(block.chainid == 1, "Ethereum only");
        IGoldOmniRouter router = IGoldOmniRouter(ROUTER);
        address manager = vm.envAddress("UNISWAP_V4_POOL_MANAGER");
        bytes memory encodedKey = vm.envBytes("GOLD_POOL_KEY_ABI");
        PoolKey memory key = abi.decode(encodedKey, (PoolKey));
        require(key.currency0 == PAXG && key.currency1 == PAXGY && keccak256(abi.encode(key)) == POOL_ID, "pool key mismatch");
        require(manager.code.length != 0, "pool manager");
        uint256 fee = vm.envUint("OMNI_ROUTE_FEE_BPS");
        uint256 slippage = vm.envOr("OMNI_ROUTE_SLIPPAGE_BPS", uint256(5));
        require(fee <= 50 && slippage <= 500, "router fee/slippage range");
        CurveYieldGoldLoopFuse strategy = CurveYieldGoldLoopFuse(vm.envAddress("DEPLOYED_GOLD_STRATEGY"));
        address oracle = address(strategy.SLIPPAGE_ORACLE());
        IGoldOmniRouter.SimpleOracle memory forward = IGoldOmniRouter.SimpleOracle(oracle, CurveYieldGoldSwapOracle.price.selector, "", false, 18);
        IGoldOmniRouter.SimpleOracle memory reverse = IGoldOmniRouter.SimpleOracle(oracle, CurveYieldGoldSwapOracle.price.selector, "", true, 18);
        IGoldOmniRouter.SimpleHop[] memory path = new IGoldOmniRouter.SimpleHop[](1);
        bytes memory poolData = abi.encode(key, vm.envBytes("GOLD_POOL_HOOK_DATA"));
        vm.startBroadcast(router.owner());
        strategy.updateSlippageGuardPrice();
        path[0] = IGoldOmniRouter.SimpleHop(3, PAXGY, manager, POOL_ID, poolData, forward);
        router.setRouteConfig(PAXG, PAXGY, path, uint16(fee), uint16(slippage));
        path[0] = IGoldOmniRouter.SimpleHop(3, PAXG, manager, POOL_ID, poolData, reverse);
        router.setRouteConfig(PAXGY, PAXG, path, uint16(fee), uint16(slippage));
        vm.stopBroadcast();
        _checkRoutes();
    }
}
