// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {YearnSidecar, IYearnV2} from "../src/integrations/curve/YearnSidecar.sol";

interface IControllerRead {
    function owner() external view returns (address);
    function strategy(bytes4 id) external view returns (address);
}

interface IRouterQuote {
    function get_dy(address[11] calldata route, uint256[5][5] calldata params, uint256 amount, address[5] calldata pools)
        external view returns (uint256);
}

contract YearnSidecarForkTest is Test {
    using SafeERC20 for IERC20;
    address constant ACCOUNTANT = 0x93b4B9bd266fFA8AF68e39EDFa8cFe2A62011Ce0;
    address constant CONTROLLER = 0x2d8BcE1FaE00a959354aCD9eBf9174337A64d4fb;
    address constant YEARN = 0x241AdD131B9aaa7527132b752252b99420937ADc;
    address constant LP = 0x390f3595bCa2Df7d23783dFd126427CCeb997BF4;
    address constant CRVUSD = 0xf939E0A03FB07F59A73314E73794Be0E57ac1b4E;
    address constant CRV = 0xD533a949740bb3306d119CC777fa900bA034cd52;
    address constant TRICRYPTO = 0x4eBdF703948ddCEA3B11f675B4D1Fba9d2414A14;
    address constant ROUTER = 0x16C6521Dff6baB339122a0FE25a9116693265353;
    uint256 constant DEPOSIT = 100 ether;
    YearnSidecar sidecar;
    address strategy;
    address owner;
    address treasury;
    uint256 minimumRate;

    function setUp() public {
        assertEq(block.chainid, 1, "Ethereum fork required");
        assertEq(block.number, 26580698, "wrong fork block");
        assertEq(block.timestamp, 1796674871, "wrong fork timestamp");
        assertEq(IYearnV2(YEARN).token(), LP);
        strategy = IControllerRead(CONTROLLER).strategy(bytes4(keccak256("CURVE")));
        owner = IControllerRead(CONTROLLER).owner();
        treasury = makeAddr("fork-only treasury");

        address[11] memory route;
        route[0] = LP;
        route[1] = LP;
        route[2] = CRVUSD;
        route[3] = TRICRYPTO;
        route[4] = CRV;
        uint256[5][5] memory params;
        params[0] = [uint256(0), 1, 6, 1, 2];
        params[1] = [uint256(0), 2, 1, 3, 3];
        address[5] memory pools;
        uint256 quote = IRouterQuote(ROUTER).get_dy(route, params, 1 ether, pools);
        assertGt(quote, 0, "live route quote");
        // Fork test configuration only; production minimum is separately configured.
        minimumRate = quote * 95 / 100;
        sidecar = new YearnSidecar(ACCOUNTANT, CONTROLLER, YEARN, treasury, 2200, minimumRate, abi.encode(route, params, pools));
    }

    function _deposit(uint256 amount) internal {
        // Fund the test-only account on the isolated fork; all vault/router calls are real.
        deal(LP, address(sidecar), IERC20(LP).balanceOf(address(sidecar)) + amount);
        vm.prank(strategy);
        sidecar.deposit(amount);
    }

    function testConfigurationAndPermissions() public {
        assertEq(address(sidecar.asset()), LP);
        assertEq(address(sidecar.YEARN()), YEARN);
        assertEq(address(sidecar.ROUTER()), ROUTER);
        assertEq(sidecar.ACCOUNTANT(), ACCOUNTANT);
        assertEq(address(sidecar.PROTOCOL_CONTROLLER()), CONTROLLER);
        assertEq(sidecar.PROTOCOL_ID(), bytes4(keccak256("CURVE")));
        assertEq(address(sidecar.REWARD_TOKEN()), CRV);
        assertEq(sidecar.TREASURY(), treasury);
        assertEq(sidecar.protocolFeeBps(), 2200);
        assertEq(sidecar.minCrvPerLP(), minimumRate);
        assertEq(sidecar.principal(), 0);
        assertEq(sidecar.balanceOf(), 0);
        assertEq(sidecar.rewardReceiver(), address(0));
        assertEq(sidecar.getRewardTokens().length, 0);
        sidecar.claimExtraRewards();
        vm.expectRevert();
        sidecar.initialize();
        vm.expectRevert();
        sidecar.deposit(1);
        vm.expectRevert();
        sidecar.withdraw(1, address(this));
        vm.expectRevert();
        sidecar.claim();
        vm.expectRevert();
        sidecar.getPendingRewards();
        vm.expectRevert();
        sidecar.setProtocolFee(100);
        vm.expectRevert();
        sidecar.setMinimumRate(1);
        vm.prank(owner);
        sidecar.setProtocolFee(1200);
        assertEq(sidecar.protocolFeeBps(), 1200);
        vm.prank(owner);
        sidecar.setMinimumRate(minimumRate + 1);
        assertEq(sidecar.minCrvPerLP(), minimumRate + 1);
        vm.prank(owner);
        vm.expectRevert();
        sidecar.setProtocolFee(10001);
        vm.prank(owner);
        vm.expectRevert();
        sidecar.setMinimumRate(0);
    }

    function testRealYearnAppreciationClaimAndExit() public {
        uint256 initialPPS = IYearnV2(YEARN).pricePerShare();
        _deposit(DEPOSIT);
        assertEq(sidecar.principal(), DEPOSIT);
        assertGt(IYearnV2(YEARN).balanceOf(address(sidecar)), 0);
        assertApproxEqAbs(sidecar.balanceOf(), DEPOSIT, 200);
        vm.prank(strategy);
        assertEq(sidecar.getPendingRewards(), 0);

        // Unlock profit already reported at the pinned real Yearn block.
        vm.warp(block.timestamp + 5 days);
        assertGt(IYearnV2(YEARN).pricePerShare(), initialPPS);
        uint256 beforeShares = IYearnV2(YEARN).balanceOf(address(sidecar));
        vm.prank(strategy);
        uint256 pending = sidecar.getPendingRewards();
        uint256 fee = IERC20(CRV).balanceOf(treasury);
        assertGt(pending, 0);
        assertGt(fee, 0);
        assertEq(pending, IERC20(CRV).balanceOf(address(sidecar)));
        assertEq(fee, (pending + fee) * 2200 / 10000);
        assertLt(IYearnV2(YEARN).balanceOf(address(sidecar)), beforeShares);
        assertEq(sidecar.principal(), DEPOSIT);
        assertApproxEqAbs(sidecar.balanceOf(), DEPOSIT, 200);

        uint256 accountantBefore = IERC20(CRV).balanceOf(ACCOUNTANT);
        vm.prank(strategy);
        uint256 claimed = sidecar.claim();
        assertEq(claimed, pending);
        assertEq(IERC20(CRV).balanceOf(ACCOUNTANT) - accountantBefore, claimed);
        assertEq(IERC20(CRV).balanceOf(treasury), fee);
        assertEq(IERC20(CRV).balanceOf(address(sidecar)), 0);

        uint256 recipientBefore = IERC20(LP).balanceOf(address(this));
        vm.prank(strategy);
        sidecar.withdraw(25 ether, address(this));
        assertEq(sidecar.principal(), 75 ether);
        assertEq(IERC20(LP).balanceOf(address(this)) - recipientBefore, 25 ether);
        vm.prank(strategy);
        sidecar.withdraw(75 ether, address(this));
        assertEq(sidecar.principal(), 0);
        assertEq(sidecar.balanceOf(), 0);
        assertEq(IYearnV2(YEARN).balanceOf(address(sidecar)), 0);
        assertEq(IERC20(LP).balanceOf(address(this)) - recipientBefore, DEPOSIT);
    }

    function testFullExitBeforeClaimRetainsEarnedRewards() public {
        _deposit(DEPOSIT);
        vm.warp(block.timestamp + 5 days);

        uint256 beforeLP = IERC20(LP).balanceOf(address(this));
        vm.prank(strategy);
        sidecar.withdraw(DEPOSIT, address(this));
        assertEq(IERC20(LP).balanceOf(address(this)) - beforeLP, DEPOSIT);
        assertEq(sidecar.principal(), 0);
        assertEq(IYearnV2(YEARN).balanceOf(address(sidecar)), 0);

        vm.prank(strategy);
        uint256 pending = sidecar.getPendingRewards();
        assertGt(pending, 0);
        uint256 beforeCRV = IERC20(CRV).balanceOf(ACCOUNTANT);
        vm.prank(strategy);
        assertEq(sidecar.claim(), pending);
        assertEq(IERC20(CRV).balanceOf(ACCOUNTANT) - beforeCRV, pending);
    }
}
