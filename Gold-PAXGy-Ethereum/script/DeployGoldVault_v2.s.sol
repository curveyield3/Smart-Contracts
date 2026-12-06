// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.30;

import {Script} from "forge-std/Script.sol";
import {CurveYieldPAXGyPriceFeed} from "../contracts/price_oracle/price_feed/CurveYieldPAXGyPriceFeed_v1.sol";
import {FusionFactory} from "../contracts/factory/FusionFactory.sol";
import {FusionFactoryLogicLib} from "../contracts/factory/lib/FusionFactoryLogicLib.sol";
import {FusionFactoryStorageLib} from "../contracts/factory/lib/FusionFactoryStorageLib.sol";
import {IPlasmaVaultGovernance} from "../contracts/interfaces/IPlasmaVaultGovernance.sol";
import {PlasmaVaultGovernance} from "../contracts/vaults/PlasmaVaultGovernance.sol";
import {IporFusionAccessManager} from "../contracts/managers/access/IporFusionAccessManager.sol";
import {FeeManager} from "../contracts/managers/fee/FeeManager.sol";
import {RecipientFee} from "../contracts/managers/fee/FeeManagerFactory.sol";
import {WithdrawManager} from "../contracts/managers/withdraw/WithdrawManager.sol";
import {PriceOracleMiddlewareManager} from "../contracts/managers/price/PriceOracleMiddlewareManager.sol";
import {InstantWithdrawalFusesParamsStruct} from "../contracts/libraries/PlasmaVaultLib.sol";
import {Roles} from "../contracts/libraries/Roles.sol";
import {AaveV4SupplyFuse} from "../contracts/fuses/aave_v4/AaveV4SupplyFuse.sol";
import {AaveV4BorrowFuse} from "../contracts/fuses/aave_v4/AaveV4BorrowFuse.sol";
import {AaveV4CollateralFuse} from "../contracts/fuses/aave_v4/AaveV4CollateralFuse.sol";
import {AaveV4BalanceFuse} from "../contracts/fuses/aave_v4/AaveV4BalanceFuse.sol";
import {AaveV4SubstrateLib} from "../contracts/fuses/aave_v4/AaveV4SubstrateLib.sol";
import {IAaveV4Spoke} from "../contracts/fuses/aave_v4/ext/IAaveV4Spoke.sol";
import {UniversalTokenSwapperFuse} from "../contracts/fuses/universal_token_swapper/UniversalTokenSwapperFuse.sol";
import {UniversalTokenSwapperSubstrateLib} from "../contracts/fuses/universal_token_swapper/UniversalTokenSwapperSubstrateLib.sol";
import {ERC20BalanceFuse} from "../contracts/fuses/erc20/Erc20BalanceFuse.sol";
import {ZeroBalanceFuse} from "../contracts/fuses/ZeroBalanceFuse.sol";
import {MorphoFlashLoanFuse} from "../contracts/fuses/morpho/MorphoFlashLoanFuse.sol";
import {CallbackHandlerMorpho} from "../contracts/handlers/callbacks/CallbackHandlerMorpho.sol";
import {UpdateBalancesPreHook} from "../contracts/handlers/pre_hooks/pre_hooks/UpdateBalancesPreHook.sol";
import {PauseFunctionPreHook} from "../contracts/handlers/pre_hooks/pre_hooks/PauseFunctionPreHook.sol";
import {CurveYieldGoldLoopFuse} from "../contracts/fuses/curveyield/CurveYieldGoldLoopFuse_v2.sol";
import {IGoldOmniRouter, GoldDeploymentConfig} from "./GoldDeploymentConfig_v1.sol";

/// @notice Deployment script for a fresh restricted vault, not an existing funded vault.
/// @dev Execute on a fork first. Actual Safe owners require their own authorized transaction submission.
contract DeployGoldVault is Script, GoldDeploymentConfig {
    function run() external returns (FusionFactoryLogicLib.FusionInstance memory instance, address strategy) {
        require(block.chainid == 1, "Ethereum only");
        address owner = vm.envAddress("VAULT_OWNER");
        address atomist = vm.envAddress("VAULT_ATOMIST");
        address alpha = vm.envAddress("VAULT_ALPHA");
        address recipient = vm.envAddress("CURVEYIELD_FEE_RECIPIENT");
        uint256 cap = vm.envUint("VAULT_SHARE_CAP");
        uint256 swapSlippage = vm.envOr("SWAPPER_SLIPPAGE_WAD", uint256(5e15));
        require(owner != address(0) && atomist != address(0) && alpha != address(0) && recipient != address(0), "role/recipient");
        require(cap != 0 && swapSlippage > 0 && swapSlippage < 1e18, "cap/slippage");
        _checkPriceFeed(PAXG_USD_FEED);
        IAaveV4Spoke spoke = IAaveV4Spoke(SPOKE);
        require(spoke.getReserve(0).underlying == PAXGY && spoke.getReserve(1).underlying == PAXG, "reserve identity");
        require(spoke.getDynamicReserveConfig(0, spoke.getReserve(0).dynamicConfigKey).collateralFactor > TARGET_LTV, "collateral factor");
        vm.startBroadcast(owner);
        instance = FusionFactory(FACTORY).cloneWithExpectedFees(
            vm.envString("VAULT_NAME"), vm.envString("VAULT_SYMBOL"), PAXG,
            0, owner, DAO_PACKAGE_INDEX,
            FusionFactoryStorageLib.FeePackage(DAO_MANAGEMENT_BPS, 0, DAO_FEE_RECIPIENT)
        );
        IporFusionAccessManager access = IporFusionAccessManager(instance.accessManager);
        access.grantRole(Roles.ATOMIST_ROLE, atomist, 0);
        access.grantRole(Roles.PRE_HOOKS_MANAGER_ROLE, atomist, 0);
        vm.stopBroadcast();

        vm.startBroadcast(atomist);
        access.grantRole(Roles.FUSE_MANAGER_ROLE, atomist, 0);
        access.grantRole(Roles.CONFIG_INSTANT_WITHDRAWAL_FUSES_ROLE, atomist, 0);
        access.grantRole(Roles.WITHDRAW_MANAGER_WITHDRAW_FEE_ROLE, atomist, 0);
        access.grantRole(Roles.PRICE_ORACLE_MIDDLEWARE_MANAGER_ROLE, atomist, 0);
        access.grantRole(Roles.ALPHA_ROLE, alpha, 0);
        access.grantRole(Roles.UPDATE_MARKETS_BALANCES_ROLE, atomist, 0);
        IPlasmaVaultGovernance gov = IPlasmaVaultGovernance(instance.plasmaVault);
        _prices(instance.priceManager, address(new CurveYieldPAXGyPriceFeed()));
        _fees(instance.feeManager, instance.withdrawManager, recipient);
        strategy = _fuses(gov, access, swapSlippage);
        _preHooks(instance.plasmaVault);
        gov.setTotalSupplyCap(cap);
        // Public deposit activation is intentionally separate, after qualification and final owner review.
        vm.stopBroadcast();
        require(CurveYieldGoldLoopFuse(strategy).targetLTV() == TARGET_LTV, "target mismatch");
        require(FeeManager(instance.feeManager).getTotalManagementFee() == 100, "management fee mismatch");
        require(FeeManager(instance.feeManager).getTotalPerformanceFee() == 1000, "performance fee mismatch");
        require(WithdrawManager(instance.withdrawManager).getWithdrawFee() == WITHDRAW_FEE_WAD, "withdraw fee mismatch");
        require(FeeManager(instance.feeManager).getDepositFee() == DEPOSIT_FEE_WAD, "deposit fee mismatch");
        require(gov.isFuseSupported(strategy) && gov.getInstantWithdrawalFuses()[0] == strategy, "strategy wiring");
    }

    function _prices(address manager, address paxgyFeed) private {
        _checkPriceFeed(paxgyFeed);
        address[] memory assets = new address[](2);
        address[] memory feeds = new address[](2);
        assets[0] = PAXG; assets[1] = PAXGY;
        feeds[0] = PAXG_USD_FEED; feeds[1] = paxgyFeed;
        PriceOracleMiddlewareManager(manager).setAssetsPriceSources(assets, feeds);
        (uint256 p,) = PriceOracleMiddlewareManager(manager).getAssetPrice(PAXG);
        (uint256 y,) = PriceOracleMiddlewareManager(manager).getAssetPrice(PAXGY);
        require(p > 0 && y > 0, "price unavailable");
    }

    function _fees(address manager, address withdraw, address recipient) private {
        RecipientFee[] memory fees = new RecipientFee[](1);
        fees[0] = RecipientFee(recipient, CURATOR_MANAGEMENT_BPS);
        FeeManager(manager).updateManagementFee(fees);
        fees[0].feeValue = CURATOR_PERFORMANCE_BPS;
        FeeManager(manager).updatePerformanceFee(fees);
        WithdrawManager(withdraw).updateWithdrawFee(WITHDRAW_FEE_WAD);
        FeeManager(manager).setDepositFee(DEPOSIT_FEE_WAD);
        require(WithdrawManager(withdraw).getRequestFee() == 0, "unexpected request fee");
        // Native withdraw fee burns shares immediately; native deposit fee shares are recycled by the strategy.
    }

    function _fuses(IPlasmaVaultGovernance gov, IporFusionAccessManager access, uint256 slippage)
        private returns (address strategy)
    {
        address[] memory fuses = new address[](6);
        fuses[0] = address(new AaveV4SupplyFuse(49));
        fuses[1] = address(new AaveV4BorrowFuse(49));
        fuses[2] = address(new AaveV4CollateralFuse(49));
        fuses[3] = address(new UniversalTokenSwapperFuse(12));
        fuses[4] = address(new MorphoFlashLoanFuse(19, MORPHO));
        address burn = FusionFactory(FACTORY).getBurnRequestFeeFuseAddress();
        require(gov.isFuseSupported(burn), "factory burn fuse not registered");
        fuses[5] = address(new CurveYieldGoldLoopFuse(address(gov), fuses[0], fuses[1], fuses[2], fuses[3], fuses[4], burn));
        strategy = fuses[5];
        gov.addFuses(fuses);
        gov.addBalanceFuse(49, address(new AaveV4BalanceFuse(49)));
        gov.addBalanceFuse(7, address(new ERC20BalanceFuse(7)));
        gov.addBalanceFuse(12, address(new ZeroBalanceFuse(12)));
        gov.addBalanceFuse(19, address(new ZeroBalanceFuse(19)));
        bytes32[] memory substrates = new bytes32[](2);
        substrates[0] = AaveV4SubstrateLib.encodeReserve(SPOKE, 0, true, false);
        substrates[1] = AaveV4SubstrateLib.encodeReserve(SPOKE, 1, false, true);
        gov.grantMarketSubstrates(49, substrates);
        substrates = new bytes32[](1);
        substrates[0] = bytes32(uint256(uint160(PAXGY)));
        gov.grantMarketSubstrates(7, substrates);
        substrates[0] = bytes32(uint256(uint160(PAXG)));
        gov.grantMarketSubstrates(19, substrates);
        substrates = new bytes32[](5);
        substrates[0] = UniversalTokenSwapperSubstrateLib.encodeTokenSubstrate(PAXG);
        substrates[1] = UniversalTokenSwapperSubstrateLib.encodeTokenSubstrate(PAXGY);
        substrates[2] = UniversalTokenSwapperSubstrateLib.encodeTargetSubstrate(PAXG);
        substrates[3] = UniversalTokenSwapperSubstrateLib.encodeTargetSubstrate(PAXGY);
        substrates[4] = UniversalTokenSwapperSubstrateLib.encodeTargetSubstrate(ROUTER);
        // Separate slippage substrate; the router has its own guarded rate checks.
        bytes32[] memory swapSubstrates = new bytes32[](6);
        for (uint256 i; i < substrates.length; ++i) swapSubstrates[i] = substrates[i];
        swapSubstrates[5] = UniversalTokenSwapperSubstrateLib.encodeSlippageSubstrate(slippage);
        gov.grantMarketSubstrates(12, swapSubstrates);
        uint256[] memory markets = new uint256[](2);
        uint256[][] memory dependencies = new uint256[][](2);
        markets[0] = 49; markets[1] = 12;
        for (uint256 i; i < markets.length; ++i) {
            dependencies[i] = new uint256[](1);
            dependencies[i][0] = 7;
        }
        gov.updateDependencyBalanceGraphs(markets, dependencies);
        gov.updateCallbackHandler(address(new CallbackHandlerMorpho()), MORPHO, CallbackHandlerMorpho.onMorphoFlashLoan.selector);
        InstantWithdrawalFusesParamsStruct[] memory exits = new InstantWithdrawalFusesParamsStruct[](1);
        exits[0] = InstantWithdrawalFusesParamsStruct(strategy, new bytes32[](1));
        gov.configureInstantWithdrawalFuses(exits);
        access.grantRole(Roles.ALPHA_ROLE, strategy, 0);
    }

    function _preHooks(address vault) private {
        bytes4[] memory selectors = new bytes4[](6);
        selectors[0] = bytes4(keccak256("deposit(uint256,address)"));
        selectors[1] = bytes4(keccak256("mint(uint256,address)"));
        selectors[2] = bytes4(keccak256("withdraw(uint256,address,address)"));
        selectors[3] = bytes4(keccak256("redeem(uint256,address,address)"));
        selectors[4] = bytes4(keccak256("redeemFromRequest(uint256,address,address)"));
        selectors[5] = bytes4(keccak256("depositWithPermit(uint256,address,uint256,uint8,bytes32,bytes32)"));
        address hook = address(new UpdateBalancesPreHook());
        address[] memory implementations = new address[](selectors.length);
        bytes32[][] memory substrates = new bytes32[][](selectors.length);
        for (uint256 i; i < selectors.length; ++i) {
            implementations[i] = hook;
            substrates[i] = new bytes32[](0);
        }
        implementations[4] = address(new PauseFunctionPreHook());
        PlasmaVaultGovernance(vault).setPreHookImplementations(selectors, implementations, substrates);
    }
}
