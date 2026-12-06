// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.30;

import {Script} from "forge-std/Script.sol";
import {GoldDeploymentConfig, IGoldOmniRouter} from "./GoldDeploymentConfig_v1.sol";

/// @notice Configures only the two gold pair routes, using verified pool data and owner-supplied historical oracles.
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
        uint256 slippage = vm.envUint("OMNI_ROUTE_SLIPPAGE_BPS");
        require(fee <= 50 && slippage <= 500, "router fee/slippage range");
        IGoldOmniRouter.SimpleOracle memory forward = abi.decode(vm.envBytes("GOLD_FORWARD_ORACLE_ABI"), (IGoldOmniRouter.SimpleOracle));
        IGoldOmniRouter.SimpleOracle memory reverse = abi.decode(vm.envBytes("GOLD_REVERSE_ORACLE_ABI"), (IGoldOmniRouter.SimpleOracle));
        require(forward.oracleAddress.code.length > 0 && reverse.oracleAddress.code.length > 0, "external historical oracles required");
        IGoldOmniRouter.SimpleHop[] memory path = new IGoldOmniRouter.SimpleHop[](1);
        bytes memory poolData = abi.encode(key, vm.envBytes("GOLD_POOL_HOOK_DATA"));
        vm.startBroadcast(router.owner());
        path[0] = IGoldOmniRouter.SimpleHop(3, PAXGY, manager, POOL_ID, poolData, forward);
        router.setRouteConfig(PAXG, PAXGY, path, uint16(fee), uint16(slippage));
        path[0] = IGoldOmniRouter.SimpleHop(3, PAXG, manager, POOL_ID, poolData, reverse);
        router.setRouteConfig(PAXGY, PAXG, path, uint16(fee), uint16(slippage));
        vm.stopBroadcast();
        _checkRoutes();
    }
}
