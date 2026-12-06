// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.30;
import {Script} from "forge-std/Script.sol";
import {IPlasmaVaultGovernance} from "../contracts/interfaces/IPlasmaVaultGovernance.sol";
import {CurveYieldGoldLoopFuse} from "../contracts/fuses/curveyield/CurveYieldGoldLoopFuse_v2.sol";
import {GoldDeploymentConfig, IGoldOmniRouter} from "./GoldDeploymentConfig_v1.sol";

/// @notice Separate opt-in activation after fork qualification. No public-chain execution is implied.
contract ActivateGoldVault is Script, GoldDeploymentConfig {
    function run() external {
        require(block.chainid == 1, "Ethereum only");
        _checkRoutes();
        address vault = vm.envAddress("DEPLOYED_GOLD_VAULT");
        address strategy = vm.envAddress("DEPLOYED_GOLD_STRATEGY");
        address oracle = address(CurveYieldGoldLoopFuse(strategy).SLIPPAGE_ORACLE());
        IPlasmaVaultGovernance gov = IPlasmaVaultGovernance(vault);
        require(IGoldOmniRouter(ROUTER).routeHop(PAXG, PAXGY, 0).oracle.oracleAddress == oracle &&
            IGoldOmniRouter(ROUTER).routeHop(PAXGY, PAXG, 0).oracle.oracleAddress == oracle, "route oracle mismatch");
        require(address(CurveYieldGoldLoopFuse(strategy).VAULT()) == vault && gov.isFuseSupported(strategy), "vault/fuse mismatch");
        require(gov.getInstantWithdrawalFuses()[0] == strategy, "instant fuse mismatch");
        vm.startBroadcast(vm.envAddress("VAULT_ATOMIST"));
        gov.convertToPublicVault();
        gov.enableTransferShares();
        vm.stopBroadcast();
    }
}
