// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.30;

import {CurveYieldGoldSwapOracle} from "../../contracts/price_oracle/price_feed/CurveYieldGoldSwapOracle_v1.sol";
import {Test, console2} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC4626} from "@openzeppelin/contracts/interfaces/IERC4626.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {FusionFactoryLogicLib} from "../../contracts/factory/lib/FusionFactoryLogicLib.sol";
import {IAaveV4Spoke} from "../../contracts/fuses/aave_v4/ext/IAaveV4Spoke.sol";
import {CurveYieldGoldLoopFuse, IGoldReserveOracle, ICurveYieldGoldRouter} from "../../contracts/fuses/curveyield/CurveYieldGoldLoopFuse_v2.sol";
import {IPlasmaVault, FuseAction} from "../../contracts/interfaces/IPlasmaVault.sol";
import {PauseFunctionPreHook} from "../../contracts/handlers/pre_hooks/pre_hooks/PauseFunctionPreHook.sol";
import {IPlasmaVaultGovernance} from "../../contracts/interfaces/IPlasmaVaultGovernance.sol";
import {FeeManager} from "../../contracts/managers/fee/FeeManager.sol";
import {WithdrawManager} from "../../contracts/managers/withdraw/WithdrawManager.sol";
import {GoldDeploymentConfig, IGoldOmniRouter} from "../../script/GoldDeploymentConfig_v1.sol";
import {ConfigureGoldRoutes} from "../../script/ConfigureGoldRoutes_v1.s.sol";
import {DeployGoldVault} from "../../script/DeployGoldVault_v2.s.sol";
import {ActivateGoldVault} from "../../script/ActivateGoldVault_v1.s.sol";

interface IGoldStateView {
    function getSlot0(bytes32 id) external view returns (uint160,int24,uint24,uint24);
}

/// @notice Fresh isolated Ethereum fork qualification; no public-network broadcast.
/// @dev Reuses the cyWBTC qualification lane's real fork, staged deployment, actor impersonation,
///      transaction-by-transaction snapshots and strict assertions. All actors are fork-only.
contract GoldVaultLifecycleFork is Test, GoldDeploymentConfig {
    address constant HOLDER = address(bytes20(hex"f977814e90da44bfa03b6295a0616a897441acec"));
    address constant CAP = address(bytes20(hex"8e39de6366ab0bc3e9ff6a116f366736bf0d8a9e"));
    address constant MANAGER = address(bytes20(hex"000000000004444c5dc75cb358380d2e3de08a90"));
    IGoldStateView constant VIEW = IGoldStateView(address(bytes20(hex"7ffe42c4a5deea5b0fec41c94c136cf115597227")));
    address constant OWNER = address(0xA001);
    address constant ATOMIST = address(0xA002);
    address constant ALPHA = address(0xA003);
    address constant RECIPIENT = address(0xA004);
    address constant USER = address(0xA005);
    address constant SECOND = address(0xA006);
    address constant TRADER = address(0xA007);
    IERC4626 vault;
    CurveYieldGoldLoopFuse strategy;
    address feeManager;
    address withdrawManager;

    struct State {
        uint256 userPaxg;
        uint256 userShares;
        uint256 secondShares;
        uint256 supply;
        uint256 nav;
        uint256 idlePaxg;
        uint256 idlePaxgy;
        uint256 collateral;
        uint256 debt;
        uint256 collateralPaxg;
        uint256 ltvBps;
        uint256 healthFactor;
        uint256 market49;
        uint256 market7;
        uint256 morphoBalance;
        uint256 spot;
        uint256 shareValue;
    }

    function _spot() internal view returns(uint256) {
        (uint160 sqrtPrice,,,) = VIEW.getSlot0(POOL_ID);
        return Math.mulDiv(uint256(sqrtPrice), uint256(sqrtPrice)*1e18, 1<<192);
    }

    function _state(address user) internal view returns(State memory s) {
        s.userPaxg=IERC20(PAXG).balanceOf(user);
        s.userShares=vault.balanceOf(user);
        s.secondShares=vault.balanceOf(SECOND);
        s.supply=vault.totalSupply();
        s.nav=vault.totalAssets();
        s.idlePaxg=IERC20(PAXG).balanceOf(address(vault));
        s.idlePaxgy=IERC20(PAXGY).balanceOf(address(vault));
        IAaveV4Spoke spoke=IAaveV4Spoke(SPOKE);
        s.collateral=spoke.getUserSuppliedAssets(0,address(vault));
        s.debt=spoke.getUserTotalDebt(1,address(vault));
        IGoldReserveOracle oracle=IGoldReserveOracle(spoke.ORACLE());
        s.collateralPaxg=Math.mulDiv(s.collateral,oracle.getReservePrice(0),oracle.getReservePrice(1));
        if(s.collateralPaxg!=0) s.ltvBps=Math.mulDiv(s.debt,10000,s.collateralPaxg);
        s.healthFactor=spoke.getUserAccountData(address(vault)).healthFactor;
        s.market49=IPlasmaVault(address(vault)).totalAssetsInMarket(49);
        s.market7=IPlasmaVault(address(vault)).totalAssetsInMarket(7);
        s.morphoBalance=IERC20(PAXG).balanceOf(MORPHO);
        s.spot=_spot();
        s.shareValue=vault.convertToAssets(1e20);
    }
    function _record(string memory label,address user) internal returns(State memory s) {
        s=_state(user);
        console2.log("GOLD_SNAPSHOT",label);
        console2.log("actor",user);
        console2.log("user_paxg_wei",s.userPaxg);
        console2.log("user_shares_wei",s.userShares);
        console2.log("second_shares_wei",s.secondShares);
        console2.log("total_supply_wei",s.supply);
        console2.log("total_assets_paxg_wei",s.nav);
        console2.log("idle_paxg_wei",s.idlePaxg);
        console2.log("idle_paxgy_wei",s.idlePaxgy);
        console2.log("aave_collateral_paxgy_wei",s.collateral);
        console2.log("aave_debt_paxg_wei",s.debt);
        console2.log("collateral_value_paxg_wei",s.collateralPaxg);
        console2.log("ltv_bps",s.ltvBps);
        console2.log("health_factor_wad",s.healthFactor);
        console2.log("market49_paxg_wei",s.market49);
        console2.log("market7_paxg_wei",s.market7);
        console2.log("morpho_paxg_wei",s.morphoBalance);
        console2.log("pool_paxgy_per_paxg_wad",s.spot);
        console2.log("assets_per_1_share_wei",s.shareValue);
        if(s.debt>0) {
            assertGt(s.healthFactor,1e18,"unsafe Aave health");
            assertLe(s.ltvBps,8201,"above 82% strategy ceiling");
        }
        uint256 marked=s.idlePaxg+s.market49+s.market7;
        assertApproxEqAbs(s.nav,marked,1e12,"native NAV vs cached markets");
    }

    function _setup() internal {
        assertEq(block.chainid,1);
        require(FACTORY.code.length>0 && ROUTER.code.length>0 && MANAGER.code.length>0,"missing live contracts");
        console2.log("FORK_BLOCK",block.number);
        ConfigureGoldRoutes.PoolKey memory key=ConfigureGoldRoutes.PoolKey(PAXG,PAXGY,25,1,address(0));
        assertEq(keccak256(abi.encode(key)),POOL_ID);
        vm.setEnv("UNISWAP_V4_POOL_MANAGER",vm.toString(MANAGER));
        vm.setEnv("GOLD_POOL_KEY_ABI",vm.toString(abi.encode(key)));
        vm.setEnv("GOLD_POOL_HOOK_DATA","0x");
        vm.setEnv("OMNI_ROUTE_FEE_BPS","0");
        vm.setEnv("OMNI_ROUTE_SLIPPAGE_BPS","5");
        vm.setEnv("VAULT_OWNER",vm.toString(OWNER));
        vm.setEnv("VAULT_ATOMIST",vm.toString(ATOMIST));
        vm.setEnv("VAULT_ALPHA",vm.toString(ALPHA));
        vm.setEnv("CURVEYIELD_FEE_RECIPIENT",vm.toString(RECIPIENT));
        vm.setEnv("VAULT_SHARE_CAP",vm.toString(uint256(1e27)));
        vm.setEnv("SWAPPER_SLIPPAGE_WAD",vm.toString(uint256(5e15)));
        vm.setEnv("VAULT_NAME","CurveYield Gold Loop Fork");
        vm.setEnv("VAULT_SYMBOL","cyPAXG-FORK");
        // Run the packaged deploy + configuration script itself, not a substitute harness.
        (FusionFactoryLogicLib.FusionInstance memory i,address f)=new DeployGoldVault().run();
        vault=IERC4626(i.plasmaVault);
        strategy=CurveYieldGoldLoopFuse(f);
        feeManager=i.feeManager;
        withdrawManager=i.withdrawManager;
        console2.log("GOLD_STAGE factory deployment and configuration");
        console2.log("vault",address(vault));
        console2.log("strategy",f);
        assertEq(vault.asset(),PAXG);
        assertEq(strategy.targetLTV(),8200);
        assertEq(FeeManager(feeManager).getTotalManagementFee(),100);
        assertEq(FeeManager(feeManager).getTotalPerformanceFee(),1000);
        assertEq(WithdrawManager(withdrawManager).getWithdrawFee(),1e15);
        assertEq(FeeManager(feeManager).getDepositFee(),1e15);
        assertEq(WithdrawManager(withdrawManager).getRequestFee(),0);
        vm.setEnv("DEPLOYED_GOLD_VAULT",vm.toString(address(vault)));
        vm.setEnv("DEPLOYED_GOLD_STRATEGY",vm.toString(f));
        assertEq(strategy.SLIPPAGE_ORACLE().price(),0);
        address swapOracle = address(strategy.SLIPPAGE_ORACLE());
        vm.prank(USER); vm.expectRevert(); CurveYieldGoldSwapOracle(swapOracle).updateRate(1);
        new ConfigureGoldRoutes().run();
        _checkRoutes();
        assertEq(strategy.SLIPPAGE_ORACLE().price(),_spot());
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.recordDeployment(1,1);
        console2.log("GOLD_STAGE routes configured");
        new ActivateGoldVault().run();
        console2.log("GOLD_STAGE public activation");
        assertEq(IPlasmaVaultGovernance(address(vault)).getInstantWithdrawalFuses()[0],f);
        _record("after_configuration",USER);
        vm.startPrank(HOLDER);
        assertTrue(IERC20(PAXG).transfer(USER,10e18));
        assertTrue(IERC20(PAXG).transfer(SECOND,10e18));
        assertTrue(IERC20(PAXG).transfer(TRADER,20e18));
        vm.stopPrank();
        vm.prank(USER); assertTrue(IERC20(PAXG).approve(address(vault),type(uint256).max));
        vm.prank(SECOND); assertTrue(IERC20(PAXG).approve(address(vault),type(uint256).max));
    }

    function _deposit(string memory label,address user,uint256 amount) internal {
        State memory before=_record(string.concat(label," before"),user);
        vm.prank(user); uint256 minted=vault.deposit(amount,user);
        State memory after_=_record(string.concat(label," after"),user);
        assertEq(before.userPaxg-after_.userPaxg,amount,"user deposit amount");
        assertEq(after_.userShares-before.userShares,minted,"minted share delta");
        assertEq(after_.idlePaxg-before.idlePaxg,amount,"vault received deposit");
        assertGt(minted,0);
        assertGt(vault.balanceOf(withdrawManager),0,"native deposit fee not parked");
        assertApproxEqAbs(after_.nav,before.nav+amount,1e12,"deposit NAV");
    }

    function _allocate(string memory label,address user) internal returns (uint256 spent) {
        (,,,uint40 last,) = strategy.allocationState();
        vm.warp(Math.max(block.timestamp, uint256(last) + 15 minutes));
        State memory before=_record(string.concat(label," before"),user);
        vm.prank(user); strategy.updateSlippageGuardPrice();
        uint256 updated = strategy.lastUpdateBlock();
        uint256 price = strategy.SLIPPAGE_ORACLE().price();
        (,,uint128 capacity,,) = strategy.allocationState();
        assertGt(capacity,0,"cached pool depth");
        for (uint256 n; n < 5; ++n) {
            vm.roll(updated + n);
            vm.prank(user); vm.expectRevert(CurveYieldGoldLoopFuse.SlippageGuardTooRecent.selector); strategy.deployVaultFunds();
        }
        vm.roll(updated + 5);
        uint256 gasBefore = gasleft();
        vm.prank(user); strategy.deployVaultFunds();
        console2.log("GOLD_ALLOCATE_GAS",gasBefore-gasleft());
        assertEq(strategy.lastUpdateBlock(),updated,"allocation refreshed block");
        assertEq(strategy.SLIPPAGE_ORACLE().price(),price,"allocation refreshed price");
        State memory after_=_record(string.concat(label," after"),user);
        assertEq(before.userPaxg,after_.userPaxg,"allocation changed user wallet");
        assertEq(before.userShares,after_.userShares,"allocation changed user shares");
        assertEq(before.morphoBalance,after_.morphoBalance,"Morpho loan not repaid");
        assertGt(after_.collateral,before.collateral,"capital was not deployed");
        assertGt(after_.debt,0,"not leveraged");
        assertLe(after_.idlePaxgy,1e9,"idle collateral dust");
        assertLt(after_.idlePaxg,before.idlePaxg,"no principal deployed");
        spent = before.idlePaxg-after_.idlePaxg;
        assertEq(vault.balanceOf(withdrawManager),0,"parked deposit fee not burned");
        uint256 delay = spent > 1e17 ? 15 minutes : spent > 1e16 ? 5 minutes : 1 minutes;
        (,,uint128 remaining,,uint40 next) = strategy.allocationState();
        assertLt(remaining,capacity,"cached depth not consumed");
        assertEq(next,block.timestamp+delay,"cooldown tier");
        vm.expectRevert(CurveYieldGoldLoopFuse.DeploymentCooldown.selector);
        strategy.deployVaultFunds();
        vm.warp(uint256(next)-1);
        vm.expectRevert(CurveYieldGoldLoopFuse.DeploymentCooldown.selector);
        strategy.deployVaultFunds();
        vm.warp(next);
        console2.log("GOLD_DEPTH_CAP_WEI",capacity);
        console2.log("GOLD_DEPTH_REMAINING_WEI",remaining);
        console2.log("GOLD_PRINCIPAL_DEPLOYED_WEI",spent);
        assertGt(after_.ltvBps,8000,"allocation materially below target");
        uint256 marked=after_.idlePaxg+after_.collateralPaxg-after_.debt;
        assertApproxEqAbs(after_.nav,marked,1e13,"independent Aave NAV");
    }

    function _withdraw(string memory label,address user,uint256 amount) internal {
        State memory before=_record(string.concat(label," before"),user);
        bool mustUnwind = before.idlePaxg < amount;
        vm.prank(user); strategy.updateSlippageGuardPrice();
        vm.roll(block.number+5);
        vm.prank(user); uint256 burned=vault.withdraw(amount,user,user);
        State memory after_=_record(string.concat(label," after"),user);
        assertEq(after_.userPaxg-before.userPaxg,amount,"exact assets paid");
        assertEq(before.userShares-after_.userShares,burned,"burned shares");
        assertGt(burned,0);
        if (mustUnwind) {
            assertLt(after_.collateral,before.collateral,"collateral not unwound");
            assertEq(vault.balanceOf(withdrawManager),0,"instant fuse did not burn parked fee shares");
        }
        assertEq(before.morphoBalance,after_.morphoBalance,"withdraw flash repayment");
        if(user!=SECOND) assertEq(before.secondShares,after_.secondShares,"other depositor shares altered");
        assertLe(after_.ltvBps,8201);
        // Economic NAV is separately logged; fees and execution price can change PPS.
        uint256 marked=after_.idlePaxg+after_.collateralPaxg-after_.debt;
        assertApproxEqAbs(after_.nav,marked,1e13,"post-withdraw independent NAV");
        console2.log("withdraw_share_burn",burned);
        console2.log("withdraw_assets_paid",amount);
    }

    /// @dev Move actual V4 pool price using real swaps. Snapshot/revert only searches size;
    ///      accepted swap stays on the fork and no price/storage mocks are used.
    function _perturb(bool reverse,string memory label) internal {
        State memory before=_record(string.concat(label," before"),USER);
        address from=reverse?PAXGY:PAXG;
        address to=reverse?PAXG:PAXGY;
        if(reverse && IERC20(PAXGY).balanceOf(TRADER)<1e17) {
            vm.startPrank(TRADER);
            IERC20(PAXG).approve(ROUTER,type(uint256).max);
            strategy.updateSlippageGuardPrice();
            ICurveYieldGoldRouter(ROUTER).swap(PAXG,PAXGY,2e18);
            vm.stopPrank();
            before=_record(string.concat(label," funded trader"),USER);
        }
        strategy.updateSlippageGuardPrice();
        vm.prank(TRADER); IERC20(from).approve(ROUTER,type(uint256).max);
        uint256 amount=1e15;
        for(uint256 n;n<16;n++){
            uint256 snapshot=vm.snapshotState();
            vm.prank(TRADER);
            ICurveYieldGoldRouter(ROUTER).swap(from,to,amount);
            uint256 afterSpot=_spot();
            uint256 delta=Math.mulDiv(afterSpot>before.spot?afterSpot-before.spot:before.spot-afterSpot,1e6,before.spot);
            if(delta>=100 && delta<2000) {
                console2.log("GOLD_RATE_SHIFT_PPM",delta);
                console2.log("GOLD_RATE_SHIFT_INPUT_WEI",amount);
                _record(string.concat(label," after"),USER);
                return;
            }
            assertTrue(vm.revertToState(snapshot));
            if(delta>=2000) amount/=2;
            else amount*=2;
        }
        assertTrue(false,"no actual measured sub-0.2% rate shift");
    }

    function _checkInstantOnlyAndTargetChange() internal {
        // The native request submission remains present; the scheduled redemption is disabled.
        vm.prank(USER); WithdrawManager(withdrawManager).requestShares(1);
        vm.expectRevert(abi.encodeWithSelector(PauseFunctionPreHook.FunctionPaused.selector, IPlasmaVault.redeemFromRequest.selector));
        vm.prank(USER); IPlasmaVault(address(vault)).redeemFromRequest(1, USER, USER);

        State memory before;
        vm.prank(OWNER); strategy.initiateTargetLTVAdjustment(1000);
        FuseAction[] memory actions = new FuseAction[](1);
        actions[0] = FuseAction(address(strategy), abi.encodeCall(strategy.executeLTVAdjustment, ()));
        vm.expectRevert(CurveYieldGoldLoopFuse.NotReady.selector);
        vm.prank(ALPHA); IPlasmaVault(address(vault)).execute(actions);
        vm.warp(block.timestamp + 5 days);
        // Interest accrues over the timelock; compare within the same timestamp.
        before = _state(USER);
        vm.prank(ALPHA); IPlasmaVault(address(vault)).execute(actions);
        assertEq(strategy.targetLTV(),1000);
        State memory after_ = _state(USER);
        assertEq(after_.debt,before.debt,"target adjustment repaid debt");
        assertEq(after_.collateral,before.collateral,"target adjustment sold collateral");
        assertEq(after_.idlePaxg,before.idlePaxg,"target adjustment spent idle assets");

        strategy.updateSlippageGuardPrice();
        vm.roll(block.number+5);
        vm.expectRevert(CurveYieldGoldLoopFuse.TargetExceeded.selector);
        strategy.deployVaultFunds();
        assertEq(IAaveV4Spoke(SPOKE).getUserTotalDebt(1,address(vault)),after_.debt,"allocation repaid debt");
        assertEq(IAaveV4Spoke(SPOKE).getUserSuppliedAssets(0,address(vault)),after_.collateral,"allocation sold collateral");
        console2.log("GOLD_STAGE instant only and no automatic deleveraging verified");
    }

    /// @dev Native executeInternal also supports allocation and withdrawal without a flash loan.
    ///      A larger allocation must wait its own tier even after the previous smaller cooldown elapsed.
    function test_native_zero_flash_and_larger_cooldown() public {
        _setup();
        vm.prank(OWNER); strategy.initiateTargetLTVAdjustment(0);
        vm.warp(block.timestamp + 5 days);
        FuseAction[] memory actions = new FuseAction[](1);
        actions[0] = FuseAction(address(strategy), abi.encodeCall(strategy.executeLTVAdjustment, ()));
        vm.prank(ALPHA); IPlasmaVault(address(vault)).execute(actions);
        assertEq(strategy.targetLTV(),0);

        _deposit("zero_flash_micro_deposit",USER,5e15);
        State memory before = _state(USER);
        strategy.updateSlippageGuardPrice();
        vm.roll(block.number+5);
        vm.prank(USER); strategy.deployVaultFunds();
        State memory after_ = _record("zero_flash_micro_allocation",USER);
        assertEq(after_.debt,0,"unleveraged allocation borrowed");
        assertGt(after_.collateral,before.collateral);
        assertEq(after_.morphoBalance,before.morphoBalance);
        assertEq(vault.balanceOf(withdrawManager),0);
        (,,,uint40 last,uint40 next) = strategy.allocationState();
        assertEq(next,uint256(last)+1 minutes);
        vm.warp(next);

        _deposit("zero_flash_larger_deposit",USER,5e16);
        strategy.updateSlippageGuardPrice();
        vm.roll(block.number+5);
        before = _state(USER);
        (,,uint128 capacity,,) = strategy.allocationState();
        uint256 parked = vault.balanceOf(withdrawManager);
        vm.expectRevert(CurveYieldGoldLoopFuse.DeploymentCooldown.selector);
        vm.prank(USER); strategy.deployVaultFunds();
        after_ = _state(USER);
        assertEq(after_.idlePaxg,before.idlePaxg);
        assertEq(after_.collateral,before.collateral);
        assertEq(vault.balanceOf(withdrawManager),parked);
        (,,uint128 unchanged,,) = strategy.allocationState();
        assertEq(unchanged,capacity);
        vm.warp(uint256(last)+5 minutes);
        vm.prank(USER); strategy.deployVaultFunds();
        after_ = _record("zero_flash_larger_allocation",USER);
        assertEq(after_.debt,0);
        assertGt(after_.collateral,before.collateral);
        assertEq(after_.morphoBalance,before.morphoBalance);
        assertEq(vault.balanceOf(withdrawManager),0);
        _withdraw("zero_flash_withdraw",USER,2e15);
        assertEq(IAaveV4Spoke(SPOKE).getUserTotalDebt(1,address(vault)),0);
        console2.log("GOLD_STAGE native zero flash and cooldown rollback verified");
    }

    function _executeStrategy(bytes memory data, address actor) internal {
        FuseAction[] memory actions = new FuseAction[](1);
        actions[0] = FuseAction(address(strategy), data);
        vm.prank(actor); IPlasmaVault(address(vault)).execute(actions);
    }

    function _setTarget(uint16 target) internal {
        vm.prank(OWNER); strategy.initiateTargetLTVAdjustment(target);
        vm.warp(strategy.executeAfter());
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()), ALPHA);
        assertEq(strategy.targetLTV(),target);
    }

    function _ready() internal {
        strategy.updateSlippageGuardPrice();
        vm.roll(block.number+5);
    }

    function test_qualification_authority_and_unarmed_callback() public {
        _setup();
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.initiateTargetLTVAdjustment(7500);
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.executeLTVAdjustment();
        bytes32[] memory params = new bytes32[](1);
        params[0]=bytes32(uint256(1e18));
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.instantWithdraw(params);
        CurveYieldGoldLoopFuse.Plan memory plan=CurveYieldGoldLoopFuse.Plan(true,1e18,1e18,0);
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.flashStep(plan);
        vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        _executeStrategy(abi.encodeCall(strategy.flashStep,(plan)),ALPHA);
        vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        _executeStrategy(abi.encodeCall(strategy.instantWithdraw,(params)),ALPHA);
        vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        _executeStrategy(abi.encodeCall(strategy.updateSlippageGuardPrice,()),ALPHA);
        vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        _executeStrategy(abi.encodeCall(strategy.recordDeployment,(1,1)),ALPHA);
        assertEq(vault.totalAssets(),0);
    }

    function test_qualification_timelock_replacement_and_exact_boundary() public {
        _setup();
        vm.prank(OWNER); vm.expectRevert(CurveYieldGoldLoopFuse.InvalidTarget.selector);
        strategy.initiateTargetLTVAdjustment(10000);
        vm.prank(OWNER); strategy.initiateTargetLTVAdjustment(7100);
        uint256 first=strategy.executeAfter();
        vm.warp(block.timestamp+2 days);
        vm.prank(OWNER); strategy.initiateTargetLTVAdjustment(7500);
        uint256 second=strategy.executeAfter();
        assertEq(second,first+2 days);
        assertEq(strategy.pendingTargetLTV(),7500);
        vm.warp(first);
        vm.expectRevert(CurveYieldGoldLoopFuse.NotReady.selector);
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),ALPHA);
        vm.warp(second-1);
        vm.expectRevert(CurveYieldGoldLoopFuse.NotReady.selector);
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),ALPHA);
        vm.warp(second);
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),ALPHA);
        assertEq(strategy.targetLTV(),7500);
        assertEq(strategy.pendingTargetLTV(),0);
        assertEq(strategy.executeAfter(),0);
        vm.expectRevert(CurveYieldGoldLoopFuse.NotReady.selector);
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),ALPHA);
    }

    function _nativeFeeShares() internal view returns (uint256) {
        FeeManager manager=FeeManager(feeManager);
        return vault.balanceOf(manager.PERFORMANCE_FEE_ACCOUNT())+vault.balanceOf(manager.MANAGEMENT_FEE_ACCOUNT());
    }

    function test_qualification_native_mint_deposit_and_idle_fee_accounting() public {
        _setup();
        uint256 gross=vault.convertToShares(1e17);
        uint256 expectedFee=Math.mulDiv(gross,1e15,1e18);
        uint256 preview=vault.previewDeposit(1e17);
        vm.prank(USER); uint256 minted=vault.deposit(1e17,USER);
        assertEq(minted,preview);
        assertEq(minted+vault.balanceOf(withdrawManager),gross);
        assertEq(vault.balanceOf(withdrawManager),expectedFee);
        uint256 supply=vault.totalSupply();
        uint256 parked=vault.balanceOf(withdrawManager);
        uint256 shares=1e18;
        uint256 fee=Math.mulDiv(shares,1e15,1e18-1e15,Math.Rounding.Ceil);
        uint256 mintCost=vault.previewMint(shares);
        uint256 wallet=IERC20(PAXG).balanceOf(SECOND);
        vm.prank(SECOND); uint256 paid=vault.mint(shares,SECOND);
        assertEq(paid,mintCost);
        assertEq(wallet-IERC20(PAXG).balanceOf(SECOND),paid);
        assertEq(vault.balanceOf(SECOND),shares);
        assertEq(vault.balanceOf(withdrawManager)-parked,fee);
        assertEq(vault.totalSupply()-supply,shares+fee);
        uint256 withdrawPreview=vault.previewWithdraw(1e16);
        uint256 userShares=vault.balanceOf(USER);
        supply=vault.totalSupply()-_nativeFeeShares();
        parked=vault.balanceOf(withdrawManager);
        vm.prank(USER); uint256 burned=vault.withdraw(1e16,USER,USER);
        // Native IPOR floors fee shares during execution; preview rounds gross shares up.
        assertLe(burned,withdrawPreview);
        assertLe(withdrawPreview-burned,1);
        assertEq(userShares-vault.balanceOf(USER),burned);
        assertEq(supply-(vault.totalSupply()-_nativeFeeShares()),burned);
        assertEq(vault.balanceOf(withdrawManager),parked);
        _record("idle_fee_accounting",USER);
    }

    function test_qualification_redeem_and_delegated_withdrawal() public {
        _setup();
        _deposit("delegated_deposit",USER,2e17);
        uint256 shares=vault.balanceOf(USER)/4;
        uint256 assets=vault.previewRedeem(shares);
        vm.prank(USER); vault.approve(SECOND,shares);
        uint256 wallet=IERC20(PAXG).balanceOf(SECOND);
        vm.prank(SECOND); uint256 received=vault.redeem(shares,SECOND,USER);
        assertEq(received,assets);
        assertEq(IERC20(PAXG).balanceOf(SECOND)-wallet,assets);
        assertEq(vault.allowance(USER,SECOND),0);
        vm.prank(SECOND); vm.expectRevert();
        vault.withdraw(1e15,SECOND,USER);
        _record("delegated_redeem",USER);
    }

    function test_qualification_empty_allocation_and_oracle_refresh() public {
        _setup();
        _ready();
        bytes32 before=keccak256(abi.encode(_state(USER)));
        (,,uint128 cap,uint40 last,uint40 next)=strategy.allocationState();
        uint256 blockBefore=strategy.lastUpdateBlock();
        vm.prank(SECOND); strategy.deployVaultFunds();
        assertEq(keccak256(abi.encode(_state(USER))),before);
        (,,uint128 capAfter,uint40 lastAfter,uint40 nextAfter)=strategy.allocationState();
        assertEq(capAfter,cap); assertEq(lastAfter,last); assertEq(nextAfter,next);
        assertEq(strategy.lastUpdateBlock(),blockBefore);
        vm.roll(block.number+1);
        vm.prank(SECOND); strategy.updateSlippageGuardPrice();
        assertEq(strategy.lastUpdateBlock(),block.number);
        assertEq(strategy.SLIPPAGE_ORACLE().price(),_spot());
        vm.expectRevert(CurveYieldGoldLoopFuse.SlippageGuardTooRecent.selector);
        strategy.deployVaultFunds();
    }

    function test_qualification_exact_cooldown_thresholds() public {
        _setup();
        _setTarget(0);
        uint256[4] memory amounts=[uint256(1e16),uint256(1e16+1),uint256(1e17),uint256(1e17+1)];
        uint256[4] memory delays=[uint256(60),uint256(300),uint256(300),uint256(900)];
        for(uint256 i;i<amounts.length;i++){
            (,,,uint40 last,)=strategy.allocationState();
            vm.warp(Math.max(block.timestamp,uint256(last)+15 minutes));
            _deposit("boundary_deposit",USER,amounts[i]);
            _ready();
            vm.prank(USER); strategy.deployVaultFunds();
            (,,,uint40 newLast,uint40 next)=strategy.allocationState();
            assertEq(next-newLast,delays[i]);
            assertEq(IERC20(PAXG).balanceOf(address(vault)),0);
            assertEq(IAaveV4Spoke(SPOKE).getUserTotalDebt(1,address(vault)),0);
            vm.warp(uint256(next)-1);
            vm.prank(SECOND); vm.expectRevert(CurveYieldGoldLoopFuse.DeploymentCooldown.selector);
            strategy.deployVaultFunds();
            vm.warp(next);
            _record("boundary_allocation",USER);
        }
    }

    function test_qualification_direct_alpha_cannot_bypass_delay() public {
        _setup();
        _deposit("alpha_deposit",USER,5e16);
        strategy.updateSlippageGuardPrice();
        vm.expectRevert(CurveYieldGoldLoopFuse.SlippageGuardTooRecent.selector);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),ALPHA);
        vm.roll(block.number+5);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),ALPHA);
        vm.expectRevert(CurveYieldGoldLoopFuse.DeploymentCooldown.selector);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),ALPHA);
        _record("alpha_allocation",USER);
    }

    function test_qualification_partial_depth_multiple_deployments() public {
        _setup();
        _deposit("depth_deposit",USER,2e18);
        uint256 total;
        for(uint256 i;i<5;i++){
            uint256 idle=IERC20(PAXG).balanceOf(address(vault));
            if(idle==0)break;
            uint256 spent=_allocate("depth_allocation",USER);
            assertLe(spent,idle);
            total+=spent;
        }
        assertGt(total,0);
        assertEq(total+IERC20(PAXG).balanceOf(address(vault)),2e18);
        _record("depth_final",USER);
    }

    function test_qualification_instant_withdrawal_during_allocation_cooldown() public {
        _setup();
        _deposit("cooldown_withdraw_deposit",USER,1e17);
        _ready();
        strategy.deployVaultFunds();
        (,,,,uint40 next)=strategy.allocationState();
        assertLt(block.timestamp,next);
        _withdraw("withdraw_during_cooldown",USER,1e16);
        (,,,,uint40 nextAfter)=strategy.allocationState();
        assertEq(nextAfter,next);
    }

    function test_qualification_oversized_withdrawal_rolls_back() public {
        _setup();
        _deposit("oversized_deposit",USER,1e17);
        _allocate("oversized_allocate",USER);
        _ready();
        bytes32 before=keccak256(abi.encode(_state(USER)));
        uint256 parked=vault.balanceOf(withdrawManager);
        vm.prank(USER); vm.expectRevert();
        vault.withdraw(10e18,USER,USER);
        assertEq(keccak256(abi.encode(_state(USER))),before);
        assertEq(vault.balanceOf(withdrawManager),parked);
    }

    function test_qualification_full_unleveraged_redemption() public {
        _setup();
        _setTarget(0);
        _deposit("full_redeem_deposit",USER,5e16);
        _ready();
        strategy.deployVaultFunds();
        uint256 shares=vault.balanceOf(USER);
        uint256 wallet=IERC20(PAXG).balanceOf(USER);
        _ready();
        vm.prank(USER); uint256 received=vault.redeem(shares,USER,USER);
        assertEq(vault.balanceOf(USER),0);
        assertEq(IERC20(PAXG).balanceOf(USER)-wallet,received);
        assertGt(received,0);
        assertEq(IAaveV4Spoke(SPOKE).getUserTotalDebt(1,address(vault)),0);
        _record("full_redemption",USER);
    }

    function test_qualification_full_leveraged_redemption() public {
        _setup();
        _deposit("full_leveraged_deposit",USER,1e16);
        _ready();
        strategy.deployVaultFunds();
        assertGt(IAaveV4Spoke(SPOKE).getUserTotalDebt(1,address(vault)),0);
        uint256 shares=vault.balanceOf(USER);
        uint256 wallet=IERC20(PAXG).balanceOf(USER);
        uint256 morphoBefore=IERC20(PAXG).balanceOf(MORPHO);
        _ready();
        vm.prank(USER); uint256 received=vault.redeem(shares,USER,USER);
        assertEq(vault.balanceOf(USER),0);
        assertEq(IERC20(PAXG).balanceOf(USER)-wallet,received);
        assertGt(received,0);
        assertEq(IERC20(PAXG).balanceOf(MORPHO),morphoBefore);
        assertEq(IAaveV4Spoke(SPOKE).getUserTotalDebt(1,address(vault)),0);
        _record("full_leveraged_redemption",USER);
    }

    function test_qualification_fee_burn_reuses_factory_fuse() public {
        _setup();
        _deposit("fee_burn_user",USER,1e17);
        _deposit("fee_burn_second",SECOND,1e17);
        uint256 parked=vault.balanceOf(withdrawManager);
        uint256 first=vault.balanceOf(USER);
        uint256 second=vault.balanceOf(SECOND);
        assertGt(parked,0);
        uint256 supply=vault.totalSupply();
        _ready();
        strategy.deployVaultFunds();
        assertEq(vault.balanceOf(withdrawManager),0);
        assertEq(vault.balanceOf(USER),first);
        assertEq(vault.balanceOf(SECOND),second);
        // Management/performance fee minting may add other shares; isolate the actual
        // fee manager balance and verify neither depositor is debited.
        assertGt(supply,parked);
        _record("fee_burn_complete",USER);
    }

    function test_live_deployment_configuration_deposit_allocate_instant_withdraw_cycles() public {
        _setup();
        _deposit("deposit_micro",USER,5e15);
        assertLe(_allocate("allocate_micro",USER),1e16);
        // Leave native deposit-fee shares parked, then force the instant withdrawal fuse to burn them.
        _deposit("deposit_before_instant_burn",USER,1e15);
        _withdraw("withdraw_burn",USER,2e15);
        _deposit("deposit_small",USER,5e16);
        uint256 small = _allocate("allocate_small",USER);
        assertGt(small,1e16); assertLe(small,1e17);
        _deposit("deposit_second",SECOND,4e17);
        _allocate("allocate_second",SECOND);
        _withdraw("withdraw_small",USER,2e16);
        _perturb(false,"pool_shift_forward");
        _deposit("deposit_medium",USER,1e18);
        assertLt(_allocate("allocate_medium",USER),1e18,"medium allocation should be depth limited");
        _withdraw("withdraw_medium",USER,25e16);
        _perturb(true,"pool_shift_reverse");
        _deposit("deposit_large",USER,2e18);
        assertLt(_allocate("allocate_large",USER),2e18,"large allocation should be depth limited");
        _withdraw("withdraw_large",USER,1e18);
        _withdraw("withdraw_second",SECOND,2e17);
        _withdraw("withdraw_final_partial",USER,4e17);
        _record("final_state",USER);
        _checkInstantOnlyAndTargetChange();
    }
}

interface IGoldSafeMigration {
    function nonce() external view returns(uint256);
    function getThreshold() external view returns(uint256);
    function getOwners() external view returns(address[] memory);
    function getTransactionHash(address,uint256,bytes calldata,uint8,uint256,uint256,uint256,address,address,uint256) external view returns(bytes32);
    function execTransaction(address,uint256,bytes calldata,uint8,uint256,uint256,uint256,address,address payable,bytes calldata) external payable returns(bool);
}
interface IGoldNativeMigration {
    struct Exit { address fuse; bytes32[] params; }
    function configureInstantWithdrawalFuses(Exit[] calldata) external;
    function updateMarketsBalances(uint256[] calldata) external returns(uint256);
}
interface IGoldRegistryMigration {
    function getFuseByAddress(address) external view returns(uint16,uint16,address,uint32);
}
interface IGoldRouteMigrationConfig {
    function routeConfig(address,address) external view returns(uint16,uint16,bool);
}

/// @notice Fork-only qualification of the exact single Safe MultiSend transaction upgrading the live vault.
contract GoldVaultMigrationFork is GoldVaultLifecycleFork {
    address constant LIVE = address(bytes20(hex"6db4ffa715d13ad2c3b8381db0e2e30ca7bf0fc6"));
    address constant SAFE = address(bytes20(hex"47623c62f281807d615eeb4a2ceee9d97f9d3c49"));
    address constant ACCESS = address(bytes20(hex"f3eb62777889a48e4fb69eae2f254c8f3c65d197"));
    address constant OLD = address(bytes20(hex"94d8515005e4ccd41b8b19ee7c394f970dbabb7f"));
    address constant BURN_LIVE = address(bytes20(hex"415ec245a02b1bcf39db342d3e4693c60a2b6027"));
    address constant REGISTRY = address(bytes20(hex"f3d8785f351251f715c142132860df53318c2867"));
    address constant MULTI = address(bytes20(hex"a238cbeb142c10ef7ad8442c6d1f9e89e07e7761"));
    address constant CREATE = address(bytes20(hex"9b35af71d77eaf8d7e40252370304687390a1a52"));
    bytes32 constant SALT = keccak256("CurveYield/CyGold/registered-fuses/2026-12-11");
    bytes32 constant WM_SLOT = 0x465d2ff0062318fe6f4c7e9ac78cfcd70bc86a1d992722875ef83a9770513100;
    function _components() internal pure returns(address[] memory a,address[] memory old,address[5] memory b,address[5] memory ob,uint256[5] memory m) {
        a=new address[](6); old=new address[](6);
        a[0]=address(bytes20(hex"f9a14e0f96bdaa0fc918c31466a2bf0ab8f1bdee"));
        a[1]=address(bytes20(hex"6a244a43e2081f04cee900faf157616a898d081e"));
        a[2]=address(bytes20(hex"6ea1dc6b21ff45263d761bcecc40236af8a1fa68"));
        a[3]=address(bytes20(hex"5b7e4c3a3036159a3e40b34d7879ff167be5bc83"));
        a[4]=address(bytes20(hex"4a6e3f7305a331ff85359e2a3e45c42ed9db52ac"));
        old[0]=address(bytes20(hex"b909e3cea8ec60bd6396efd3bc81a6879ab939fb"));
        old[1]=address(bytes20(hex"a7fc5276b38ef0c5b0fb9828393f4be4dc98c3c8"));
        old[2]=address(bytes20(hex"2d6dad80b878aa7396eed8203941e5b417e6ce5c"));
        old[3]=address(bytes20(hex"b23b8c5e1ce611c922c64813dac13025d48769fe"));
        old[4]=address(bytes20(hex"e379d3188a09f66d6f49b7aad65567537bb06af4"));
        old[5]=OLD;
        m=[uint256(7),12,19,49,type(uint256).max];
        b=[address(bytes20(hex"9cb7d0f6c61ced1d3373f2332f9afc47d6b7c745")),address(bytes20(hex"e9562d7bd06b43e6391c5be4b3c5f5c2bc1e06bf")),address(bytes20(hex"b1b74e885349cd9d1f0effb2e1ce0fb79959d7cf")),address(bytes20(hex"a403993d22a1c9d1a4b98580a84e65524a61d5d9")),address(bytes20(hex"bc2907d76964510a4232878e7ac6e2b18c474efb"))];
        ob=[address(bytes20(hex"354d55708ed3bdd8f000abcc3fabab86cbaff265")),address(bytes20(hex"7f4886a1dba33f4676d2dd4ec61a351630b5a956")),address(bytes20(hex"94c3065250dd56fde1d1abf02f3b55b15e95f2d9")),address(bytes20(hex"f0346a29cb2ecd27e977e287a03aa9e39756c851")),address(bytes20(hex"1da8ba6a01084bb9446c40a548d038a6ef87526f"))];
    }
    function _callData(uint8 op,address to,bytes memory data) internal pure returns(bytes memory) {
        return abi.encodePacked(op,to,uint256(0),data.length,data);
    }
    function _routeData(address tokenIn,address tokenOut,address oracle) internal view returns(bytes memory) {
        IGoldOmniRouter r=IGoldOmniRouter(ROUTER);
        require(r.routeLength(tokenIn,tokenOut)==1);
        IGoldOmniRouter.SimpleHop[] memory p=new IGoldOmniRouter.SimpleHop[](1);
        p[0]=r.routeHop(tokenIn,tokenOut,0);
        require(p[0].oracle.oracleAddress==address(CurveYieldGoldLoopFuse(OLD).SLIPPAGE_ORACLE()));
        p[0].oracle.oracleAddress=oracle;
        (uint16 fee,uint16 slip,bool on)=IGoldRouteMigrationConfig(ROUTER).routeConfig(tokenIn,tokenOut);
        require(on);
        return abi.encodeCall(r.setRouteConfig,(tokenIn,tokenOut,p,fee,slip));
    }
    function _batch(address[] memory a,address[] memory old,address[5] memory b,uint256[5] memory m) internal returns (bytes memory data, address strategyNew,address oracle) {
        bytes memory init=bytes.concat(vm.envBytes("GOLD_MIGRATION_CREATION"),abi.encode(LIVE,a[0],a[1],a[2],a[3],a[4],BURN_LIVE));
        strategyNew=address(uint160(uint256(keccak256(abi.encodePacked(bytes1(0xff),SAFE,SALT,keccak256(init))))));
        oracle=address(uint160(uint256(keccak256(abi.encodePacked(hex"d694",strategyNew,hex"01")))));
        require(strategyNew.code.length==0 && oracle.code.length==0,"addresses occupied");
        a[5]=strategyNew;
        bytes memory s=_callData(1,CREATE,abi.encodeWithSignature("performCreate2(uint256,bytes,bytes32)",0,init,SALT));
        s=bytes.concat(s,_callData(0,LIVE,abi.encodeCall(IPlasmaVaultGovernance.addFuses,(a))));
        for(uint256 k;k<5;k++) s=bytes.concat(s,_callData(0,LIVE,abi.encodeCall(IPlasmaVaultGovernance.addBalanceFuse,(m[k],b[k]))));
        s=bytes.concat(s,_callData(0,ACCESS,abi.encodeWithSignature("grantRole(uint64,address,uint32)",200,strategyNew,0)));
        s=bytes.concat(s,_callData(0,ROUTER,_routeData(PAXG,PAXGY,oracle)),_callData(0,ROUTER,_routeData(PAXGY,PAXG,oracle)));
        s=bytes.concat(s,_callData(0,strategyNew,abi.encodeCall(CurveYieldGoldLoopFuse.updateSlippageGuardPrice,())));
        IGoldNativeMigration.Exit[] memory q=new IGoldNativeMigration.Exit[](1);
        q[0]=IGoldNativeMigration.Exit(strategyNew,new bytes32[](1));
        s=bytes.concat(s,_callData(0,LIVE,abi.encodeCall(IGoldNativeMigration.configureInstantWithdrawalFuses,(q))));
        s=bytes.concat(s,_callData(0,LIVE,abi.encodeCall(IPlasmaVaultGovernance.removeFuses,(old))));
        s=bytes.concat(s,_callData(0,ACCESS,abi.encodeWithSignature("revokeRole(uint64,address)",200,OLD)));
        uint256[] memory rm=new uint256[](5);
        for(uint256 k;k<5;k++)rm[k]=m[k];
        s=bytes.concat(s,_callData(0,LIVE,abi.encodeCall(IGoldNativeMigration.updateMarketsBalances,(rm))));
        data=abi.encodeWithSignature("multiSend(bytes)",s);
    }
    function _runBatch(bytes memory data) internal returns(bytes32) {
        require(MULTI.codehash==0x0208282bd262360d0320862c5ac70f375f5ed3b9d89a83a615b4d398415bdc83,"wrong MultiSend");
        require(CREATE.codehash==0x2b3060c55fcb8275653e99ad511a71f67ba76934ed66a7d74d6e68b52afff889,"wrong CreateCall");
        IGoldSafeMigration safe=IGoldSafeMigration(SAFE);
        uint256 n=safe.nonce(); assertEq(safe.getThreshold(),1);
        bytes32 h=safe.getTransactionHash(MULTI,0,data,1,0,0,0,address(0),address(0),n);
        address owner=safe.getOwners()[0];
        uint256 gasBefore=gasleft();
        vm.prank(owner);
        assertTrue(safe.execTransaction(MULTI,0,data,1,0,0,0,address(0),payable(0),abi.encodePacked(bytes32(uint256(uint160(owner))),bytes32(0),bytes1(uint8(1)))));
        uint256 used=gasBefore-gasleft();
        assertLt(used,15_500_000);
        assertEq(safe.nonce(),n+1);
        console2.log("GOLD_MIGRATION_GAS",used);
        console2.log("GOLD_SAFE_NONCE",n);
        console2.logBytes32(h);
        return h;
    }
    function _fixture() internal returns(bytes memory data,bytes32 h) {
        assertEq(block.chainid,1);
        vault=IERC4626(LIVE);
        withdrawManager=address(uint160(uint256(vm.load(LIVE,WM_SLOT))));
        assertTrue(withdrawManager.code.length>0);
        assertEq(IGoldOmniRouter(ROUTER).owner(),SAFE);
        IPlasmaVaultGovernance g=IPlasmaVaultGovernance(LIVE);
        assertEq(g.getInstantWithdrawalFuses()[0],OLD);
        require(CurveYieldGoldLoopFuse(OLD).targetLTV()==8200 && CurveYieldGoldLoopFuse(OLD).executeAfter()==0,"old pending/changed target");
        (,,,,uint40 ready)=CurveYieldGoldLoopFuse(OLD).allocationState();
        require(block.timestamp>=ready,"old cooldown still active");
        (address[] memory a,address[] memory old,address[5] memory b,address[5] memory ob,uint256[5] memory m)=_components();
        for(uint256 i;i<5;i++) {
            assertTrue(g.isFuseSupported(old[i]));
            assertTrue(g.isBalanceFuseSupported(m[i],ob[i]));
            (uint16 st,,address x,)=IGoldRegistryMigration(REGISTRY).getFuseByAddress(a[i]);
            assertEq(uint256(st),1); assertEq(x,a[i]);
            (st,,x,)=IGoldRegistryMigration(REGISTRY).getFuseByAddress(b[i]);
            assertEq(uint256(st),1); assertEq(x,b[i]);
        }
        uint256 assets=vault.totalAssets(); uint256 supply=vault.totalSupply();
        address newAddress; address oracle;
        (data,newAddress,oracle)=_batch(a,old,b,m);
        h=_runBatch(data);
        strategy=CurveYieldGoldLoopFuse(newAddress);
        assertEq(address(strategy.SLIPPAGE_ORACLE()),oracle); assertEq(address(strategy.VAULT()),LIVE);
        assertEq(strategy.targetLTV(),8200);
        assertGt(strategy.SLIPPAGE_ORACLE().price(),0);
        assertEq(IGoldOmniRouter(ROUTER).routeHop(PAXG,PAXGY,0).oracle.oracleAddress,oracle);
        assertEq(IGoldOmniRouter(ROUTER).routeHop(PAXGY,PAXG,0).oracle.oracleAddress,oracle);
        assertEq(g.getInstantWithdrawalFuses().length,1); assertEq(g.getInstantWithdrawalFuses()[0],newAddress);
        for(uint256 i;i<6;i++){assertTrue(g.isFuseSupported(a[i])); assertFalse(g.isFuseSupported(old[i]));}
        assertTrue(g.isFuseSupported(BURN_LIVE));
        for(uint256 i;i<5;i++){assertTrue(g.isBalanceFuseSupported(m[i],b[i])); assertFalse(g.isBalanceFuseSupported(m[i],ob[i]));}
        assertEq(vault.totalAssets(),assets,"migration itself changed native NAV");
        assertEq(vault.totalSupply(),supply,"migration itself changed share supply");
        console2.log("GOLD_MIGRATION_MANAGER",newAddress);
        console2.log("GOLD_MIGRATION_ORACLE",oracle);
        vm.startPrank(HOLDER);
        assertTrue(IERC20(PAXG).transfer(USER,1e18));
        assertTrue(IERC20(PAXG).transfer(SECOND,1e18));
        vm.stopPrank();
        vm.prank(USER); IERC20(PAXG).approve(LIVE,type(uint256).max);
        vm.prank(SECOND); IERC20(PAXG).approve(LIVE,type(uint256).max);
    }
    function test_cygold_migration_exact_batch_and_live_lifecycle() public {
        (bytes memory data,bytes32 h)=_fixture();
        _deposit("live_after_migration_deposit",USER,5e16);
        uint256 s=1e16;
        uint256 q=vault.previewMint(s);
        vm.prank(SECOND); assertEq(vault.mint(s,SECOND),q);
        vm.prank(SECOND); assertTrue(vault.transfer(USER,s/2));
        vm.prank(USER); assertTrue(vault.transfer(SECOND,s/2));
        _allocate("live_after_migration_leveraged_loop_up",USER);
        uint256 debt=_state(USER).debt;
        assertGt(debt,0);
        assertLt(IERC20(PAXG).balanceOf(LIVE),1e16,"withdraw test must enter instant fuse");
        _withdraw("live_after_migration_instant_loop_down",USER,1e16);
        assertLt(_state(USER).debt,debt,"instant hook did not reduce debt");
        _ready();
        uint256 shares=vault.balanceOf(USER);
        uint256 wallet=IERC20(PAXG).balanceOf(USER);
        vm.prank(USER); uint256 got=vault.redeem(shares,USER,USER);
        assertEq(vault.balanceOf(USER),0);
        assertEq(IERC20(PAXG).balanceOf(USER)-wallet,got);
        assertGt(got,0);
        _record("live_after_migration_redeem",USER);
        vm.prank(SECOND); WithdrawManager(withdrawManager).requestShares(1);
        vm.expectRevert(abi.encodeWithSelector(PauseFunctionPreHook.FunctionPaused.selector,IPlasmaVault.redeemFromRequest.selector));
        vm.prank(SECOND); IPlasmaVault(LIVE).redeemFromRequest(1,SECOND,SECOND);
        vm.writeFile("simulation-output/cygold-safe-calldata.txt",vm.toString(data));
        vm.writeFile("simulation-output/cygold-safe-hash.txt",vm.toString(h));
        console2.log("GOLD_STAGE exact Safe batch plus native investor lifecycle passed");
    }
    function test_cygold_migration_safe_alpha_and_delay() public {
        _fixture();
        _deposit("live_after_migration_direct_alpha",USER,2e16);
        strategy.updateSlippageGuardPrice();
        vm.expectRevert(CurveYieldGoldLoopFuse.SlippageGuardTooRecent.selector);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),SAFE);
        vm.roll(block.number+5);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),SAFE);
        assertGt(_state(USER).collateral,0);
        vm.prank(SAFE); strategy.initiateTargetLTVAdjustment(8000);
        vm.expectRevert(CurveYieldGoldLoopFuse.NotReady.selector);
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),SAFE);
        vm.warp(strategy.executeAfter());
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),SAFE);
        assertEq(strategy.targetLTV(),8000);
        console2.log("GOLD_STAGE direct Alpha, guard maturity and delayed LTV policy passed");
    }
}

interface IGoldActiveRole {function hasRole(uint64,address) external view returns(bool,uint32);}

contract GoldVaultPostExecutionFork is GoldVaultMigrationFork {
    address constant NEW_MANAGER=address(bytes20(hex"b2103b681ef94f04fc4965db8247f949bea0397b"));
    address constant NEW_ORACLE=address(bytes20(hex"19d463dc1e90e62dc8099c38cb22d49a24db6b9d"));
    function _live(bool fund) internal {
        assertEq(block.chainid,1);
        vault=IERC4626(LIVE); strategy=CurveYieldGoldLoopFuse(NEW_MANAGER);
        withdrawManager=address(uint160(uint256(vm.load(LIVE,WM_SLOT))));
        assertTrue(withdrawManager.code.length>0);
        assertEq(vault.asset(),PAXG);
        assertEq(address(strategy.VAULT()),LIVE); assertEq(strategy.VERSION(),NEW_MANAGER);
        assertEq(strategy.MARKET_ID(),49);
        assertEq(address(strategy.SLIPPAGE_ORACLE()),NEW_ORACLE);
        assertGt(strategy.SLIPPAGE_ORACLE().price(),0);
        IPlasmaVaultGovernance g=IPlasmaVaultGovernance(LIVE);
        assertEq(g.getInstantWithdrawalFuses().length,1);
        assertEq(g.getInstantWithdrawalFuses()[0],NEW_MANAGER);
        (address[] memory a,address[] memory old,address[5] memory b,address[5] memory ob,uint256[5] memory m)=_components();
        assertEq(g.getFuses().length,7);
        assertTrue(g.isFuseSupported(BURN_LIVE)); assertTrue(g.isFuseSupported(NEW_MANAGER));
        for(uint256 i;i<5;i++){
            assertTrue(g.isFuseSupported(a[i])); assertFalse(g.isFuseSupported(old[i]));
            assertTrue(g.isBalanceFuseSupported(m[i],b[i])); assertFalse(g.isBalanceFuseSupported(m[i],ob[i]));
        }
        assertFalse(g.isFuseSupported(OLD));
        (bool on,uint32 delay)=IGoldActiveRole(ACCESS).hasRole(200,NEW_MANAGER);
        assertTrue(on); assertEq(uint256(delay),0);
        (on,)=IGoldActiveRole(ACCESS).hasRole(200,OLD); assertFalse(on);
        assertEq(strategy.targetLTV(),8200);
        assertEq(strategy.pendingTargetLTV(),0); assertEq(strategy.executeAfter(),0);
        assertEq(IGoldOmniRouter(ROUTER).routeHop(PAXG,PAXGY,0).oracle.oracleAddress,NEW_ORACLE);
        assertEq(IGoldOmniRouter(ROUTER).routeHop(PAXGY,PAXG,0).oracle.oracleAddress,NEW_ORACLE);
        console2.log("GOLD_STAGE live deployment, exact installed fuses, routes and Alpha verified");
        if(!fund)return;
        vm.startPrank(HOLDER);
        assertTrue(IERC20(PAXG).transfer(USER,1e18)); assertTrue(IERC20(PAXG).transfer(SECOND,1e18));
        vm.stopPrank();
        vm.prank(USER); assertTrue(IERC20(PAXG).approve(LIVE,type(uint256).max));
        vm.prank(SECOND); assertTrue(IERC20(PAXG).approve(LIVE,type(uint256).max));
    }
    function test_post_cygold_idle_deposit_mint_withdraw_and_redeem() public {
        _live(true);
        _deposit("live_idle_deposit",USER,5e16);
        uint256 shares=1e16; uint256 cost=vault.previewMint(shares);
        vm.prank(SECOND); assertEq(vault.mint(shares,SECOND),cost);
        vm.prank(SECOND); assertTrue(vault.transfer(USER,shares/2));
        uint256 debt=_state(USER).debt;
        _withdraw("live_idle_withdraw",USER,1e16);
        assertEq(_state(USER).debt,debt,"idle withdrawal changed debt");
        uint256 q=vault.balanceOf(USER)/2;
        vm.prank(USER); vault.approve(SECOND,q);
        uint256 w=IERC20(PAXG).balanceOf(SECOND);
        vm.prank(SECOND); uint256 received=vault.redeem(q,SECOND,USER);
        assertEq(IERC20(PAXG).balanceOf(SECOND)-w,received);
        assertGt(received,0); assertEq(vault.allowance(USER,SECOND),0);
        console2.log("GOLD_STAGE live idle deposit, mint, transfer, withdraw and delegated redeem");
    }
    function test_post_cygold_leveraged_allocation_and_instant_exit() public {
        _live(true);
        _deposit("live_leverage_deposit",USER,5e16);
        _deposit("live_second_depositor",SECOND,1e16);
        assertGt(_allocate("live_loop_up",USER),0);
        State memory s=_state(USER); assertGt(s.debt,0); assertLt(s.idlePaxg,1e16);
        _withdraw("live_instant_loop_down",USER,1e16);
        uint256 debt=_state(USER).debt; assertLt(debt,s.debt);
        console2.log("GOLD_LIVE_DEBT_BEFORE",s.debt); console2.log("GOLD_LIVE_DEBT_AFTER",debt);
        _ready();
        uint256 p=IERC20(PAXG).balanceOf(USER);
        uint256 shares=vault.balanceOf(USER);
        vm.prank(USER); uint256 received=vault.redeem(shares,USER,USER);
        assertEq(vault.balanceOf(USER),0);
        assertEq(IERC20(PAXG).balanceOf(USER)-p,received);
        assertGt(received,0); assertLt(_state(USER).debt,debt);
        console2.log("GOLD_LIVE_REDEEM_PAXG",received);
        _record("live_end_redeem",USER);
    }
    function test_post_cygold_oracle_alpha_and_ltv_controls() public {
        _live(true);
        _deposit("live_alpha_deposit",USER,2e16);
        vm.prank(SECOND); strategy.updateSlippageGuardPrice();
        assertEq(strategy.lastUpdateBlock(),block.number); assertEq(strategy.SLIPPAGE_ORACLE().price(),_spot());
        vm.expectRevert(CurveYieldGoldLoopFuse.SlippageGuardTooRecent.selector);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),SAFE);
        vm.roll(block.number+5);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),SAFE);
        assertGt(_state(USER).debt,0);
        (,,,uint40 last,uint40 next)=strategy.allocationState();
        assertEq(uint256(last),block.timestamp); assertGt(next,last);
        vm.expectRevert(CurveYieldGoldLoopFuse.DeploymentCooldown.selector);
        _executeStrategy(abi.encodeCall(strategy.deployVaultFunds,()),SAFE);
        vm.prank(SAFE); strategy.initiateTargetLTVAdjustment(8000);
        assertEq(strategy.pendingTargetLTV(),8000); assertEq(strategy.executeAfter(),block.timestamp+5 days);
        vm.expectRevert(CurveYieldGoldLoopFuse.NotReady.selector);
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),SAFE);
        vm.warp(strategy.executeAfter());
        State memory before=_state(USER);
        _executeStrategy(abi.encodeCall(strategy.executeLTVAdjustment,()),SAFE);
        assertEq(strategy.targetLTV(),8000); assertEq(strategy.pendingTargetLTV(),0); assertEq(strategy.executeAfter(),0);
        assertEq(_state(USER).debt,before.debt); assertEq(_state(USER).collateral,before.collateral);
        console2.log("GOLD_STAGE oracle, native Alpha, cooldown bookkeeping and five-day LTV control");
    }
    function test_post_cygold_public_function_boundaries_and_scheduled_pause() public {
        _live(true);
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.initiateTargetLTVAdjustment(8000);
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.executeLTVAdjustment();
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.recordDeployment(1,1);
        bytes32[] memory params=new bytes32[](1);
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.instantWithdraw(params);
        CurveYieldGoldLoopFuse.Plan memory plan=CurveYieldGoldLoopFuse.Plan(true,0,0,0);
        vm.prank(USER); vm.expectRevert(CurveYieldGoldLoopFuse.Unauthorized.selector);
        strategy.flashStep(plan);
        _deposit("live_scheduled_pause_deposit",USER,1e16);
        vm.prank(USER); WithdrawManager(withdrawManager).requestShares(1);
        vm.prank(USER); vm.expectRevert(abi.encodeWithSelector(PauseFunctionPreHook.FunctionPaused.selector,IPlasmaVault.redeemFromRequest.selector));
        IPlasmaVault(LIVE).redeemFromRequest(1,USER,USER);
        console2.log("GOLD_STAGE expected direct-call restrictions and scheduled-redeem pause confirmed");
    }
}
