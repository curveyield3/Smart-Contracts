// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {cyWBTCPublicActionFuse} from "../../contracts/fuses/fxmint/cyWBTCPublicActionFuse.sol";
import {FXMintInstantWithdrawFuse} from "../../contracts/fuses/fxmint/FXMintInstantWithdrawFuse.sol";
import {FXMintLTVManager} from "../../contracts/fuses/fxmint/FXMintLTVManager.sol";
import {InstantWithdrawalFusesParamsStruct} from "../../contracts/libraries/PlasmaVaultLib.sol";
import {FXMintActionFuse} from "../../contracts/fuses/fxmint/FXMintActionFuse.sol";
import {FXMintBalanceFuse} from "../../contracts/fuses/fxmint/FXMintBalanceFuse.sol";
import {FxSPCurveBalanceFuse} from "../../contracts/fuses/fxsp/FxSPCurveBalanceFuse.sol";
import {FxSPNavPriceFeedEthereum} from "../../contracts/price_oracle/price_feed/FxSPNavPriceFeedEthereum.sol";
import {ConvexFXGaugeSupplyFuse, ConvexFXGaugeSupplyFuseEnterData, ConvexFXGaugeSupplyFuseExitData} from "../../contracts/fuses/convex/ConvexFXGaugeSupplyFuse.sol";
import {ConvexFXGaugeBalanceFuse} from "../../contracts/fuses/convex/ConvexFXGaugeBalanceFuse.sol";
import {FuseAction} from "../../contracts/interfaces/IPlasmaVault.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

interface VmRepair {
    function prank(address) external;
    function warp(uint256) external;
}
interface IRepairVault {
    struct ReadResult { bytes data; }
    function read(address fuse, bytes memory data) external view returns (ReadResult memory);
    function execute(FuseAction[] calldata actions) external;
    function addFuses(address[] calldata fuses) external;
    function configureInstantWithdrawalFuses(InstantWithdrawalFusesParamsStruct[] calldata fuses) external;
    function getInstantWithdrawalFuses() external view returns (address[] memory);
    function addBalanceFuse(uint256 marketId, address fuse) external;
    function isBalanceFuseSupported(uint256 marketId, address fuse) external view returns (bool);
    function updateMarketsBalances(uint256[] calldata ids) external returns (uint256);
    function totalAssets() external view returns (uint256);
    function totalAssetsInMarket(uint256 id) external view returns (uint256);
    function grantMarketSubstrates(uint256 marketId, bytes32[] calldata substrates) external;
    function getMarketSubstrates(uint256 marketId) external view returns (bytes32[] memory);
}
interface IRepairInvestorVault {
    function deposit(uint256 assets, address receiver) external returns (uint256);
    function withdraw(uint256 assets, address receiver, address owner) external returns (uint256);
}
interface IRepairWithdrawManager {
    function requestShares(uint256 shares) external;
    function requestInfo(address investor) external view returns (uint256, uint256, bool, uint256);
}
interface IRepairAccess {
    function grantRole(uint64 role, address account, uint32 executionDelay) external;
}
interface IRepairOracle {
    function getAssetPrice(address token) external view returns (uint256, uint256);
    function setAssetsPriceSources(address[] calldata assets, address[] calldata feeds) external;
}
interface IRepairPosition {
    function getPosition(uint256 token) external view returns (uint256 collateral, uint256 debt);
    function ownerOf(uint256 token) external view returns (address);
}
interface IRepairNav { function nav() external view returns (uint256); }

abstract contract EthereumFuseRepairFixture {
    VmRepair internal constant vm = VmRepair(address(uint160(uint256(keccak256("hevm cheat code")))));
    address internal constant VAULT = address(bytes20(hex"45849ce33dd49db664d37af44d0e0aa3d3dd61de"));
    address internal constant SAFE = address(bytes20(hex"47623c62f281807d615eeb4a2ceee9d97f9d3c49"));
    address internal constant ORACLE = address(bytes20(hex"f6b4484a3e1d727059a930ed9972e125bf8d6901"));
    address internal constant POOL = address(bytes20(hex"ab709e26fa6b0a30c119d8c55b887ded24952473"));
    address internal constant MANAGER = address(bytes20(hex"250893ca4ba5d05626c785e8da758026928fcd24"));
    address internal constant WBTC = address(bytes20(hex"2260fac5e5542a773aa44fbcfedf7c193bc2c599"));
    address internal constant FXUSD = address(bytes20(hex"085780639cc2cacd35e474e71f4d000e2405d8f6"));
    address internal constant FXSP = address(bytes20(hex"65c9a641afceb9c0e6034e558a319488fa0fa3be"));
    address internal constant GAUGE = address(bytes20(hex"215d87bd3c7482e2348338815e059de07daf798a"));
    address internal constant BOOSTER = address(bytes20(hex"affe966b27ba3e4ebb8a0ec124c7b7019cc762f8"));
    address internal constant REGISTRY = address(bytes20(hex"db95d646012bb87ac2e6cd63eab2c42323c1f5af"));
    address internal constant OLD_FX = address(bytes20(hex"2fb9dc217595957309c1d9a3ae277ad4bea15a92"));
    address internal constant OLD_FXSP = address(bytes20(hex"482dbddfe30c0fe610cab2a45ad269f0092592cd"));

    address internal constant ACTIVE_ERC20 = address(bytes20(hex"9cb7d0f6c61ced1d3373f2332f9afc47d6b7c745"));
    address internal constant UPDATER = address(bytes20(hex"4cc90788595992917f2c0177a8f83ba90f911fc8"));
    address internal constant OLD_CONVEX = address(bytes20(hex"e704c12a2eb8e0dc383af728b6163bdb0b7dd1f9"));

    function _requirePinnedFork() internal view {
        require(block.chainid == 1 && block.number == 26600221 && VAULT.code.length != 0, "wrong fork");
    }

    function _positionId(FXMintBalanceFuse fuse) internal view returns (uint256) {
        return abi.decode(IRepairVault(VAULT).read(address(fuse), abi.encodeCall(FXMintBalanceFuse.positionId, ())).data, (uint256));
    }

    function _register(address fuse) internal {
        address[] memory fuses = new address[](1);
        fuses[0] = fuse;
        vm.prank(SAFE);
        IRepairVault(VAULT).addFuses(fuses);
    }

    function _execute(address fuse, bytes memory data) internal {
        FuseAction[] memory actions = new FuseAction[](1);
        actions[0] = FuseAction(fuse, data);
        vm.prank(SAFE);
        IRepairVault(VAULT).execute(actions);
    }

    function _balance(address fuse) internal view returns (uint256) {
        return abi.decode(IRepairVault(VAULT).read(fuse, abi.encodeWithSignature("balanceOf()")).data, (uint256));
    }
}

contract EthereumFuseRepairForkTest is EthereumFuseRepairFixture {
    function setUp() public view { _requirePinnedFork(); }

    function test_FxSPNetBalancePreservesLiveNavAfterNativeFeedRegistration() public {
        FxSPNavPriceFeedEthereum feed = new FxSPNavPriceFeedEthereum();
        uint256 nav = IRepairNav(FXSP).nav();
        (, int256 answer,,,) = feed.latestRoundData();
        require(feed.decimals() == 18 && answer > 0 && uint256(answer) == nav, "wrong NAV");
        address[] memory assets = new address[](1);
        address[] memory feeds = new address[](1);
        assets[0] = FXSP;
        feeds[0] = address(feed);
        vm.prank(SAFE);
        IRepairOracle(ORACLE).setAssetsPriceSources(assets, feeds);
        (uint256 price, uint256 decimals) = IRepairOracle(ORACLE).getAssetPrice(FXSP);
        require(price == nav && decimals == 18, "native middleware mismatch");
        // Seed an actual fxSP holding, changing no total shares or oracle state.
        vm.prank(GAUGE);
        require(IERC20(FXSP).transfer(VAULT, 1e18), "fork seed failed");
        FxSPCurveBalanceFuse candidate = new FxSPCurveBalanceFuse(16);
        uint256 expected = Math.mulDiv(IERC20(FXSP).balanceOf(VAULT), nav, 1e18);
        require(expected > 0 && _balance(address(candidate)) == expected, "candidate valuation");
        require(_balance(OLD_FXSP) == expected, "deployed valuation changed");
    }

    function test_FxMintOwnedPositionMatchesExistingNetAccounting() public {
        FXMintActionFuse action = new FXMintActionFuse(POOL, MANAGER, WBTC, VAULT);
        FXMintBalanceFuse candidate = new FXMintBalanceFuse(VAULT, POOL, WBTC, FXUSD);
        uint256 beforeValue = _balance(OLD_FX);
        bytes32[] memory substrate = new bytes32[](1);
        substrate[0] = bytes32(uint256(uint160(POOL)));
        vm.prank(SAFE);
        IRepairVault(VAULT).grantMarketSubstrates(49, substrate);
        bytes32[] memory granted = IRepairVault(VAULT).getMarketSubstrates(49);
        require(granted.length == 1 && granted[0] == substrate[0], "native substrate grant readback");
        require(_balance(address(candidate)) == beforeValue, "pre-existing position mismatch");
        uint256 id = _positionId(candidate);
        if (beforeValue == 0) {
            _register(address(action));
            _execute(address(action), abi.encodeCall(FXMintActionFuse.openNewPosition, ()));
            id = _positionId(candidate);
        }
        require(IRepairPosition(POOL).ownerOf(id) == VAULT, "lost position");
        (uint256 collateral, uint256 debt) = IRepairPosition(POOL).getPosition(id);
        require(collateral > 0 && debt > 0, "nonzero collateral and debt required");
        uint256 newBalance = _balance(address(candidate));
        require(newBalance > 0 && newBalance == _balance(OLD_FX), "nonzero NAV parity");
    }

    function test_ConvexExitWithoutPersonalVaultPreservesAssets() public {
        ConvexFXGaugeSupplyFuse fuse = new ConvexFXGaugeSupplyFuse(17, BOOSTER, REGISTRY);
        require(fuse.stakedBalanceOf(VAULT) == 0 && fuse.GAUGE() == GAUGE, "wrong fixture");
        _register(address(fuse));
        uint256 shares = IERC20(FXSP).balanceOf(VAULT);
        _execute(address(fuse), abi.encodeCall(ConvexFXGaugeSupplyFuse.exit, (ConvexFXGaugeSupplyFuseExitData(GAUGE, 1))));
        require(IERC20(FXSP).balanceOf(VAULT) == shares, "empty exit changed balance");
    }

    function test_NativeReplacementPreservesNavAndShareSupply() public {
        FxSPNavPriceFeedEthereum feed = new FxSPNavPriceFeedEthereum();
        address[] memory tokens = new address[](1);
        address[] memory feeds = new address[](1);
        tokens[0] = FXSP;
        feeds[0] = address(feed);
        vm.prank(SAFE);
        IRepairOracle(ORACLE).setAssetsPriceSources(tokens, feeds);
        vm.prank(GAUGE);
        require(IERC20(FXSP).transfer(VAULT, 2e18), "fork seed failed");
        ConvexFXGaugeSupplyFuse action = new ConvexFXGaugeSupplyFuse(17, BOOSTER, REGISTRY);
        _register(address(action));
        _execute(address(action), abi.encodeCall(ConvexFXGaugeSupplyFuse.enter, (ConvexFXGaugeSupplyFuseEnterData(GAUGE, 1e18))));
        uint256[] memory ids = new uint256[](4);
        ids[0] = 7; ids[1] = 16; ids[2] = 17; ids[3] = 49;
        IRepairVault vault = IRepairVault(VAULT);
        vm.prank(UPDATER);
        vault.updateMarketsBalances(ids);
        uint256 assetsBefore = vault.totalAssets();
        uint256 sharesBefore = IERC20(VAULT).totalSupply();
        uint256[4] memory marketsBefore;
        for (uint256 i; i < ids.length; ++i) marketsBefore[i] = vault.totalAssetsInMarket(ids[i]);
        require(marketsBefore[1] > 0 && marketsBefore[2] > 0, "fixture needs nonzero idle and staked shares");

        address[4] memory replacements = [
            ACTIVE_ERC20,
            address(new FxSPCurveBalanceFuse(16)),
            address(new ConvexFXGaugeBalanceFuse(17, REGISTRY)),
            address(new FXMintBalanceFuse(VAULT, POOL, WBTC, FXUSD))
        ];
        require(_balance(replacements[2]) == _balance(OLD_CONVEX), "nonzero Convex USD parity");
        bytes32[] memory poolSubstrate = new bytes32[](1);
        poolSubstrate[0] = bytes32(uint256(uint160(POOL)));
        vm.prank(SAFE);
        vault.grantMarketSubstrates(49, poolSubstrate);
        for (uint256 i; i < ids.length; ++i) {
            vm.prank(SAFE);
            vault.addBalanceFuse(ids[i], replacements[i]);
            require(vault.isBalanceFuseSupported(ids[i], replacements[i]), "balance fuse registration");
        }
        vm.prank(UPDATER);
        vault.updateMarketsBalances(ids);
        for (uint256 i; i < ids.length; ++i) require(vault.totalAssetsInMarket(ids[i]) == marketsBefore[i], "market asset cache changed");
        require(vault.totalAssets() == assetsBefore && IERC20(VAULT).totalSupply() == sharesBefore, "assets or share supply changed");
    }

    function test_FxMintRiskAuthorityIndependentOfNativeQueue() public {
        FXMintActionFuse action = new FXMintActionFuse(POOL, MANAGER, WBTC, VAULT);
        FXMintLTVManager.Addresses memory deps;
        deps.vault = VAULT;
        deps.owner = SAFE;
        deps.positionRegistry = OLD_FX;
        deps.fxMintPool = POOL;
        deps.poolManager = MANAGER;
        deps.wbtc = WBTC;
        deps.fxusd = FXUSD;
        deps.fxMintActionFuse = address(action);
        deps.fxsp = FXSP;
        deps.convexGauge = GAUGE;
        // This test covers the queue and risk-manager binding only; no strategy leg runs.
        FXMintLTVManager ltv = new FXMintLTVManager(deps, FXMintLTVManager(UPDATER).targetLtvWad());
        FXMintInstantWithdrawFuse instant = new FXMintInstantWithdrawFuse(VAULT, address(ltv));
        IRepairVault vault = IRepairVault(VAULT);
        bytes memory readRisk = abi.encodeCall(FXMintActionFuse.riskManager, ());
        (bool ok,) = address(vault).staticcall(abi.encodeCall(IRepairVault.read, (address(action), readRisk)));
        require(!ok, "old queue entry still defines authority");

        bytes32[] memory substrates = new bytes32[](2);
        substrates[0] = bytes32(uint256(uint160(POOL)));
        substrates[1] = _riskSubstrate(action, address(ltv));
        vm.prank(SAFE);
        vault.grantMarketSubstrates(49, substrates);
        require(abi.decode(vault.read(address(action), readRisk).data, (address)) == address(ltv), "wrong native binding");

        _register(address(instant));
        InstantWithdrawalFusesParamsStruct[] memory queue = new InstantWithdrawalFusesParamsStruct[](1);
        queue[0] = InstantWithdrawalFusesParamsStruct(address(instant), new bytes32[](1));
        vm.prank(SAFE);
        vault.configureInstantWithdrawalFuses(queue);
        address[] memory installed = vault.getInstantWithdrawalFuses();
        require(installed.length == 1 && installed[0] == address(instant), "native queue not updated");
        require(abi.decode(vault.read(address(action), readRisk).data, (address)) == address(ltv), "changed settlement authority");

        _checkQueueNoOp(instant, queue[0].params);

        substrates[1] = _riskSubstrate(action, UPDATER);
        vm.prank(SAFE);
        vault.grantMarketSubstrates(49, substrates);
        (ok,) = address(vault).staticcall(abi.encodeCall(IRepairVault.read, (address(action), readRisk)));
        require(!ok, "manager with wrong action accepted");
    }

    function _checkQueueNoOp(FXMintInstantWithdrawFuse instant, bytes32[] memory params) private {
        bytes memory payload = abi.encodeCall(FXMintInstantWithdrawFuse.instantWithdraw, (params));
        (bool ok,) = address(instant).call(payload);
        require(!ok, "direct call accepted");
        // A zero-size request executes in the real vault with no lending operation.
        uint256 idleBefore = IERC20(WBTC).balanceOf(VAULT);
        _execute(address(instant), payload);
        require(IERC20(WBTC).balanceOf(VAULT) == idleBefore, "zero request changed assets");
    }

    function _riskSubstrate(FXMintActionFuse action, address manager) private view returns (bytes32) {
        return bytes32((uint256(action.RISK_MANAGER_SUBSTRATE_TAG()) << 160) | uint256(uint160(manager)));
    }

}


contract EthereumFuseRepairForkTestWithdrawals is EthereumFuseRepairFixture {
    address private constant ACCESS = address(bytes20(hex"63de0303fddf536c775c1006b8c8395333658b3f"));
    address private constant DONOR = address(bytes20(hex"7f86bf177dd4f3494b841a37e810a34dd56c829b"));
    address private constant FXSP_ACTION = address(bytes20(hex"1ab18e86582ba37f52365023526093efd381dd8a"));
    address private constant SWAP_FUSE = address(bytes20(hex"5b7e4c3a3036159a3e40b34d7879ff167be5bc83"));
    address private constant FXUSD_FUNDING_HOLDER = address(bytes20(hex"5018be882dcce5e3f2f3b0913ae2096b9b3fb61f"));
    address private constant ROUTER = address(bytes20(hex"a4a533025fef8d3446e7cb8a434824e1ee865b00"));
    address private constant USDC = address(bytes20(hex"a0b86991c6218b36c1d19d4a2e9eb0ce3606eb48"));
    address private constant WITHDRAW_MANAGER = address(bytes20(hex"bd48c3b8e4368dc97c27b2206a6c79fa3c9e16b8"));
    address private constant PUBLIC_CALLER = address(0xB002);
    address private constant INVESTOR = address(0xB001);
    uint256 private constant DEPOSIT = 10_000_000;
    uint256 private constant WITHDRAW = 200_000;
    uint256 private id;
    FXMintLTVManager private ltv;
    cyWBTCPublicActionFuse private dispatcher;
    ConvexFXGaugeSupplyFuse private convex;

    function setUp() public {
        _requirePinnedFork();
        FXMintActionFuse action = new FXMintActionFuse(POOL, MANAGER, WBTC, VAULT);
        FXMintLTVManager.Addresses memory deps;
        deps.vault = VAULT;
        deps.owner = SAFE;
        deps.positionRegistry = OLD_FX;
        deps.fxMintPool = POOL;
        deps.poolManager = MANAGER;
        deps.wbtc = WBTC;
        deps.fxusd = FXUSD;
        deps.fxMintActionFuse = address(action);
        deps.fxsp = FXSP;
        deps.convexGauge = GAUGE;
        deps.withdrawManager = WITHDRAW_MANAGER;
        convex = new ConvexFXGaugeSupplyFuse(17, BOOSTER, REGISTRY);
        deps.fxspSupplyFuse = FXSP_ACTION;
        deps.convexStakeFuse = address(convex);
        deps.omniSwapFuse = SWAP_FUSE;
        deps.omniRouter = ROUTER;
        deps.usdc = USDC;
        ltv = new FXMintLTVManager(deps, FXMintLTVManager(UPDATER).targetLtvWad());
        FXMintInstantWithdrawFuse instant = new FXMintInstantWithdrawFuse(VAULT, address(ltv));
        dispatcher = new cyWBTCPublicActionFuse(address(ltv), address(0));
        _register(address(action));
        _register(address(ltv));
        _register(address(instant));
        _register(address(convex));
        _register(SWAP_FUSE);

        bytes32[] memory substrates = new bytes32[](2);
        substrates[0] = bytes32(uint256(uint160(POOL)));
        substrates[1] = bytes32((uint256(action.RISK_MANAGER_SUBSTRATE_TAG()) << 160) | uint256(uint160(address(ltv))));
        vm.prank(SAFE);
        IRepairVault(VAULT).grantMarketSubstrates(49, substrates);
        InstantWithdrawalFusesParamsStruct[] memory queue = new InstantWithdrawalFusesParamsStruct[](1);
        queue[0] = InstantWithdrawalFusesParamsStruct(address(instant), new bytes32[](1));
        vm.prank(SAFE);
        IRepairVault(VAULT).configureInstantWithdrawalFuses(queue);

        vm.prank(SAFE);
        IRepairAccess(ACCESS).grantRole(800, INVESTOR, 0);
        vm.prank(SAFE);
        IRepairAccess(ACCESS).grantRole(200, address(ltv), 0);
        vm.prank(SAFE);
        IRepairAccess(ACCESS).grantRole(1000, address(ltv), 0);
        vm.prank(DONOR);
        require(IERC20(WBTC).transfer(INVESTOR, DEPOSIT), "real WBTC fork seed");
        vm.prank(INVESTOR);
        require(IERC20(WBTC).approve(VAULT, DEPOSIT), "vault approval");
        vm.prank(INVESTOR);
        require(IRepairInvestorVault(VAULT).deposit(DEPOSIT, INVESTOR) > 0, "no investor shares");
        _installBalances();
        // Use the real refill, fxSP subscribe, and Convex stake path.
        _execute(address(ltv), abi.encodeCall(FXMintLTVManager.rebalanceUp, (0)));
        id = _positionId(FXMintBalanceFuse(OLD_FX));
        require(id != 0 && IRepairPosition(POOL).ownerOf(id) == VAULT, "vault NFT not held");
    }

    function test_InvestorInstantWithdrawPullsActualCollateralWithoutRepayingDebt() public {
        (uint256 collateral, uint256 debt) = IRepairPosition(POOL).getPosition(id);
        require(collateral != 0 && debt != 0 && IERC20(WBTC).balanceOf(VAULT) < WITHDRAW, "fixture cannot test the queue");
        uint256 beforeAssets = IERC20(WBTC).balanceOf(INVESTOR);
        uint256 beforeShares = IERC20(VAULT).balanceOf(INVESTOR);
        vm.prank(INVESTOR);
        uint256 burned = IRepairInvestorVault(VAULT).withdraw(WITHDRAW, INVESTOR, INVESTOR);
        (uint256 afterCollateral, uint256 afterDebt) = IRepairPosition(POOL).getPosition(id);
        require(afterCollateral < collateral && afterDebt == debt, "instant path changed debt or did not release collateral");
        require(IERC20(WBTC).balanceOf(INVESTOR) == beforeAssets + WITHDRAW, "wrong WBTC received");
        require(burned > 0 && IERC20(VAULT).balanceOf(INVESTOR) == beforeShares - burned, "wrong shares burned");
        ltv.validateCollateralExit(id);
    }

    function test_InvestorPartialScheduledWithdrawalUsesNewManagerNotQueueAddress() public {
        uint256 beforeShares = IERC20(VAULT).balanceOf(INVESTOR);
        uint256 beforeAssets = IERC20(WBTC).balanceOf(INVESTOR);
        (uint256 collateral, uint256 debt) = IRepairPosition(POOL).getPosition(id);
        uint256 shares = beforeShares / 50;
        require(shares > 0 && debt > 0 && collateral > 0, "fixture lacks position");
        vm.prank(INVESTOR);
        IRepairWithdrawManager(WITHDRAW_MANAGER).requestShares(shares);
        (uint256 requested,,,) = IRepairWithdrawManager(WITHDRAW_MANAGER).requestInfo(INVESTOR);
        require(requested > 0, "no native request");
        vm.prank(INVESTOR);
        require(IERC20(VAULT).approve(address(ltv), requested), "manager allowance");

        vm.prank(PUBLIC_CALLER);
        dispatcher.fulfillScheduledWithdrawal(INVESTOR);
        (address pending, uint256 pendingShares, uint256 nft, uint256 repay, uint256 release,,, uint8 stage) =
            ltv.pendingRequest();
        require(pending == INVESTOR && pendingShares == requested && nft == id && release != 0 && repay == 0 && stage == 2,
            "partial fixture did not reach collateral settlement");
        vm.warp(block.timestamp + 2);
        vm.prank(PUBLIC_CALLER);
        dispatcher.fulfillScheduledWithdrawal(INVESTOR);
        (pending,,,,,,,) = ltv.pendingRequest();
        (uint256 afterCollateral, uint256 afterDebt) = IRepairPosition(POOL).getPosition(id);
        require(pending == address(0) && afterCollateral < collateral && afterDebt == debt, "settlement did not complete");
        require(IERC20(WBTC).balanceOf(INVESTOR) > beforeAssets && IERC20(VAULT).balanceOf(INVESTOR) < beforeShares,
            "investor did not receive underlying for shares");
    }

    function test_InvestorFullScheduledExitAfterFxSPCooldownClosesCollateralAndDebt() public {
        // The pinned vault has 92,283 existing investor shares held by the Safe.
        // Consolidate those in the fork so this test, unlike the partial test,
        // requests every non-fee share and actually exercises full closure.
        uint256 existing = IERC20(VAULT).balanceOf(SAFE);
        require(existing > 0, "fixture lost existing holder");
        vm.prank(SAFE);
        require(IERC20(VAULT).transfer(INVESTOR, existing), "consolidate fork shares");
        uint256 shares = IERC20(VAULT).balanceOf(INVESTOR);
        uint256 beforeAssets = IERC20(WBTC).balanceOf(INVESTOR);
        require(shares > 0 && convex.stakedBalanceOf(VAULT) > 0, "leveraged fixture lacks fxSP exposure");
        vm.prank(INVESTOR);
        IRepairWithdrawManager(WITHDRAW_MANAGER).requestShares(shares);
        (uint256 requested,,,) = IRepairWithdrawManager(WITHDRAW_MANAGER).requestInfo(INVESTOR);
        vm.prank(INVESTOR);
        require(IERC20(VAULT).approve(address(ltv), requested), "manager allowance");
        vm.prank(PUBLIC_CALLER);
        dispatcher.fulfillScheduledWithdrawal(INVESTOR);
        (address pending,,, uint256 repay, uint256 release, uint256 fxsp, uint256 unlock, uint8 stage) = ltv.pendingRequest();
        require(pending == INVESTOR && repay > 0 && release == type(uint256).max && fxsp > 0 &&
            unlock >= block.timestamp + 1 hours && stage == 0, "full fixture did not request native cooldown");
        vm.prank(PUBLIC_CALLER);
        (bool ok,) = address(dispatcher).call(abi.encodeCall(cyWBTCPublicActionFuse.fulfillScheduledWithdrawal, (INVESTOR)));
        require(!ok, "settled before fxSP cooldown");

        vm.warp(unlock + 2);
        // Qualify the funded full-close branch without combining separately
        // mined recovery stages into this single Forge test transaction.
        // Use real fxUSD to cover withdrawal/reserve costs, not altered debt.
        vm.prank(FXUSD_FUNDING_HOLDER);
        require(IERC20(FXUSD).transfer(VAULT, 50e18), "fxUSD repay reserve seed");
        vm.prank(PUBLIC_CALLER);
        dispatcher.fulfillScheduledWithdrawal(INVESTOR);
        (pending,,,,,,,) = ltv.pendingRequest();
        (uint256 collateral, uint256 debt) = IRepairPosition(POOL).getPosition(id);
        require(pending == address(0) && collateral == 0 && debt == 0, "settlement did not close the position");
        require(IERC20(VAULT).balanceOf(INVESTOR) == 0 && IERC20(WBTC).balanceOf(INVESTOR) > beforeAssets,
            "full scheduled redemption did not pay investor");
    }

    function _installBalances() private {
        address[] memory tokens = new address[](1);
        address[] memory feeds = new address[](1);
        tokens[0] = FXSP;
        feeds[0] = address(new FxSPNavPriceFeedEthereum());
        vm.prank(SAFE);
        IRepairOracle(ORACLE).setAssetsPriceSources(tokens, feeds);
        IRepairVault vault = IRepairVault(VAULT);
        address[4] memory replacements = [
            ACTIVE_ERC20,
            address(new FxSPCurveBalanceFuse(16)),
            address(new ConvexFXGaugeBalanceFuse(17, REGISTRY)),
            address(new FXMintBalanceFuse(VAULT, POOL, WBTC, FXUSD))
        ];
        uint256[4] memory ids = [uint256(7), 16, 17, 49];
        for (uint256 i; i < replacements.length; ++i) {
            vm.prank(SAFE);
            vault.addBalanceFuse(ids[i], replacements[i]);
        }
    }
}
