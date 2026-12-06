// SPDX-License-Identifier: UNLICENSED
/**
 * @title CurveYield System Component
 * @notice CurveYield is a decentralized NGO building optimized DeFi systems for the good of all.
 *
 * @dev CurveYield integrates specialized AMM infrastructure, tokenized yield strategies, credit
 * markets, and protocol-owned liquidity into a unified, capital-efficient liquidity stack governed
 * by an open, international DAO community.
 *
 * Protocol operations are enhanced by cross-chain bridging and messaging, MEV capture systems,
 * off-chain to on-chain automation, and peer-to-peer data networks.
 *
 * This contract is one component of the CurveYield system.
 *
 * CurveYield uses proven DeFi primitives where possible and adds targeted coordination and
 * capital-efficiency-enhancing contracts where needed. Users and integrators must review
 * CurveYield documentation before use.
 *
 * Learn more:
 * dApp: https://curveyield.com & https://curveyield.org
 *
 * Decentralized links may have limited or delayed availability during periods of high network activity:
 * https://curveyield.eth.limo
 * https://curveyield.dao
 *
 * Note: curveyield.dao may require a Brave Browser or an Unstoppable Domains browser plugin to use.
 */
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {Address} from "@openzeppelin/contracts/utils/Address.sol";
import {IAccessManager} from "@openzeppelin/contracts/access/manager/IAccessManager.sol";
import {FuseAction} from "../../interfaces/IPlasmaVault.sol";
import {PlasmaVault} from "../../vaults/PlasmaVault.sol";
import {PlasmaVaultLib} from "../../libraries/PlasmaVaultLib.sol";
import {PlasmaVaultStorageLib} from "../../libraries/PlasmaVaultStorageLib.sol";
import {PlasmaVaultMarketsLib} from "../../vaults/lib/PlasmaVaultMarketsLib.sol";
import {FusesLib} from "../../libraries/FusesLib.sol";
import {IFuseCommon} from "../IFuseCommon.sol";
import {IFuseInstantWithdraw} from "../IFuseInstantWithdraw.sol";
import {IAaveV4Spoke} from "../aave_v4/ext/IAaveV4Spoke.sol";
import {AaveV4SupplyFuse, AaveV4SupplyFuseEnterData, AaveV4SupplyFuseExitData} from "../aave_v4/AaveV4SupplyFuse.sol";
import {AaveV4BorrowFuse, AaveV4BorrowFuseEnterData, AaveV4BorrowFuseExitData} from "../aave_v4/AaveV4BorrowFuse.sol";
import {AaveV4CollateralFuse, AaveV4CollateralFuseEnterData} from "../aave_v4/AaveV4CollateralFuse.sol";
import {MorphoFlashLoanFuse, MorphoFlashLoanFuseEnterData} from "../morpho/MorphoFlashLoanFuse.sol";
import {UniversalTokenSwapperFuse, UniversalTokenSwapperEnterData, UniversalTokenSwapperData} from "../universal_token_swapper/UniversalTokenSwapperFuse.sol";

import {BurnRequestFeeFuse, BurnRequestFeeDataEnter} from "../burn_request_fee/BurnRequestFeeFuse.sol";
import {TickMath} from "@uniswap/v4-core/src/libraries/TickMath.sol";
import {SqrtPriceMath} from "@uniswap/v4-core/src/libraries/SqrtPriceMath.sol";
import {CurveYieldGoldSwapOracle} from "../../price_oracle/price_feed/CurveYieldGoldSwapOracle_v1.sol";

interface IGoldPoolStateView {
    function getSlot0(bytes32 poolId) external view returns (uint160, int24, uint24, uint24);
    function getLiquidity(bytes32 poolId) external view returns (uint128);
    function getTickBitmap(bytes32 poolId, int16 word) external view returns (uint256);
    function getTickLiquidity(bytes32 poolId, int24 tick) external view returns (uint128, int128);
}

interface IGoldReserveOracle {
    function getReservePrice(uint256 reserveId) external view returns (uint256);
}

interface ICurveYieldGoldRouter {
    function routeConfig(address tokenIn, address tokenOut) external view returns (uint16 routeFeeBps, uint16 slippageBps, bool configured);
    function swap(address tokenIn, address tokenOut, uint256 amountIn) external returns (uint256);
}

/// @dev One vault-specific coordinator; no asset custody or parallel accounting.
///      Direct calls use its own storage. Fuse calls execute in the bound vault's context.
contract CurveYieldGoldLoopFuse is IFuseCommon, IFuseInstantWithdraw {
    using Address for address;
    using Math for uint256;

    error Unauthorized();
    error InvalidTarget();
    error NotReady();
    error InvalidFlashCallback();
    error InsufficientLiquidity();
    error UnsupportedFuse();
    error TargetExceeded();
    error SlippageGuardTooRecent();
    error DeploymentCooldown();

    event LTVAdjustmentInitiated(uint16 targetBps, uint40 executableAt);
    event LTVAdjustmentExecuted(uint16 targetBps);

    uint256 public constant override MARKET_ID = 49;
    uint256 private constant WAD = 1e18;
    uint256 private constant BPS = 10_000;
    bytes32 private constant POOL_ID = 0x6c25f6775e3c89341a08deee7c93ea8980a241760b88a69ab6320126adea0d36;
    IGoldPoolStateView private constant STATE_VIEW = IGoldPoolStateView(address(bytes20(hex"7ffe42c4a5deea5b0fec41c94c136cf115597227")));
    bytes32 private constant FLASH_SLOT = keccak256("curveyield.gold.loop.flash.v1");
    IERC20 private constant PAXG = IERC20(0x45804880De22913dAFE09f4980848ECE6EcbAf78);
    IERC20 private constant PAXGY = IERC20(0x6c6494Fd9962eB98B94ffA48F6679058F820700e);
    IAaveV4Spoke private constant SPOKE = IAaveV4Spoke(0x115aF1C2db26cD8ECa3f29055E4E424AF4edF616);
    ICurveYieldGoldRouter private constant ROUTER = ICurveYieldGoldRouter(address(bytes20(hex"a4a533025fef8d3446e7cb8a434824e1ee865b00")));

    address public immutable VERSION = address(this);
    PlasmaVault public immutable VAULT;
    address private immutable SUPPLY;
    address private immutable BORROW;
    address private immutable COLLATERAL;
    address private immutable SWAPPER;
    address private immutable FLASH;
    CurveYieldGoldSwapOracle public immutable SLIPPAGE_ORACLE;
    address private immutable BURN;

    // These fields are accessed ONLY on the standalone implementation, never by delegatecall.
    uint16 public targetLTV = 8200;
    uint16 public pendingTargetLTV;
    uint40 public executeAfter;
    // One packed slot: remaining capacity, last/next timestamps and oracle update block.
    struct AllocationCache { uint128 capacity; uint40 last; uint40 next; uint48 updated; }
    AllocationCache private allocation;

    struct Plan {
        bool increase;
        uint256 flashAmount;
        uint256 swapAmount;
        uint256 minOut;
    }

    constructor(address vault, address supply, address borrow, address collateral, address swapper, address flash, address burn) {
        VAULT = PlasmaVault(vault);
        SUPPLY = supply;
        BORROW = borrow;
        COLLATERAL = collateral;
        SWAPPER = swapper;
        FLASH = flash;
        BURN = burn;
        require(VAULT.asset() == address(PAXG));
        SLIPPAGE_ORACLE = new CurveYieldGoldSwapOracle(address(this));
    }

    /// @notice Permissionless snapshot of the V4 pool, in PAXGy per PAXG (18 decimals).
    function updateSlippageGuardPrice() external {
        if (address(this) != VERSION) revert Unauthorized();
        (uint160 sqrtPrice, int24 tick, uint24 protocolFee,) = STATE_VIEW.getSlot0(POOL_ID);
        SLIPPAGE_ORACLE.updateRate(Math.mulDiv(uint256(sqrtPrice), uint256(sqrtPrice) * WAD, 1 << 192));
        (, uint16 slippage,) = ROUTER.routeConfig(address(PAXG), address(PAXGY));
        // V4's protocol fee is additional to the LP fee already credited by OmniSwapper.
        // Bound the price window to five bps; a tighter router setting also tightens the cap.
        uint256 budget = Math.min(slippage, 5) * 100;
        uint256 protocolPpm = protocolFee & 0xfff;
        uint128 capacity;
        if (budget > protocolPpm + 1) {
            uint160 floor = uint160(Math.mulDiv(sqrtPrice, 2_000_000 - (budget - protocolPpm - 1), 2_000_000, Math.Rounding.Ceil));
            capacity = uint128(Math.min(_poolDepth(sqrtPrice, tick, floor), uint256(uint128(type(int128).max))));
        }
        AllocationCache memory cached = allocation;
        uint128 old = cached.capacity;
        // Keep the conservative cap for marginal increases (<1%); never ignore decreases.
        if (capacity < old || uint256(capacity) > uint256(old) + uint256(old) / 100) cached.capacity = capacity;
        cached.updated = uint48(block.number);
        allocation = cached;
    }

    /// @dev Exact V4 amount0 deltas, conservatively excluding fee gross-up. At most six ticks,
    ///      two bitmap reads, and only initialized-tick liquidity reads; no simulated swaps.
    function _poolDepth(uint160 sqrtPrice, int24 tick, uint160 floor) private view returns (uint256 amount) {
        floor = uint160(Math.max(floor, TickMath.MIN_SQRT_PRICE + 1));
        if (sqrtPrice <= floor) return 0;
        uint128 liquidity = STATE_VIEW.getLiquidity(POOL_ID);
        if (liquidity == 0) return 0;
        int16 word = int16(tick >> 8);
        uint256 bitmap = STATE_VIEW.getTickBitmap(POOL_ID, word);
        uint8 bit = uint8(uint24(tick));
        // The permitted price interval spans at most six candidate ticks.
        // Skip traversal when all six are uninitialized in the same bitmap word.
        if (bit >= 5 && ((bitmap >> (bit - 5)) & 63) == 0) {
            return SqrtPriceMath.getAmount0Delta(floor, sqrtPrice, liquidity, false);
        }
        for (int24 i; i < 6; ++i) {
            int24 lower = tick - i;
            if (lower < TickMath.MIN_TICK) break;
            int16 nextWord = int16(lower >> 8);
            if (nextWord != word) {
                word = nextWord;
                bitmap = STATE_VIEW.getTickBitmap(POOL_ID, word);
            }
            if ((bitmap & (uint256(1) << uint8(uint24(lower)))) == 0) continue;
            uint160 boundary = TickMath.getSqrtPriceAtTick(lower);
            if (boundary <= floor) break;
            amount += SqrtPriceMath.getAmount0Delta(boundary, sqrtPrice, liquidity, false);
            (, int128 net) = STATE_VIEW.getTickLiquidity(POOL_ID, lower);
            liquidity = uint128(uint256(int256(uint256(liquidity)) - int256(net)));
            sqrtPrice = boundary;
            if (liquidity == 0) return amount;
        }
        amount += SqrtPriceMath.getAmount0Delta(floor, sqrtPrice, liquidity, false);
    }

    function lastUpdateBlock() external view returns (uint256) { return allocation.updated; }

    /// @notice Combined read of standalone allocation state; deployment never reads pool depth.
    function allocationState() external view returns (uint16, uint256, uint128, uint40, uint40) {
        AllocationCache memory cached = allocation;
        return (targetLTV, cached.updated, cached.capacity, cached.last, cached.next);
    }

    /// @notice Anyone may deploy available vault funds through this contract's native ALPHA_ROLE.
    function deployVaultFunds() external {
        if (address(this) == VERSION) {
            VAULT.execute(_action(abi.encodeCall(this.deployVaultFunds, ())));
        } else {
            if (address(this) != address(VAULT) || !PlasmaVaultLib.isExecutionStarted()) revert Unauthorized();
            CurveYieldGoldLoopFuse strategy = CurveYieldGoldLoopFuse(VERSION);
            (uint16 target, uint256 updated, uint128 capacity,, uint40 next) = strategy.allocationState();
            if (updated == 0 || block.number < updated + 5) revert SlippageGuardTooRecent();
            if (block.timestamp < next) revert DeploymentCooldown();
            _deployAvailable(target, capacity);
        }
    }

    /// @dev Only the bound vault records successful allocations; revert rolls back the whole operation.
    function recordDeployment(uint256 principal, uint256 swapped) external {
        if (address(this) != VERSION || msg.sender != address(VAULT)) revert Unauthorized();
        AllocationCache memory cached = allocation;
        uint256 delay = principal > 1e17 ? 15 minutes : principal > 1e16 ? 5 minutes : 1 minutes;
        if (cached.last != 0 && block.timestamp < uint256(cached.last) + delay) {
            revert DeploymentCooldown();
        }
        cached.capacity = uint128(uint256(cached.capacity) - swapped);
        cached.last = uint40(block.timestamp);
        cached.next = uint40(block.timestamp + delay);
        allocation = cached;
    }

    function _burnParkedDepositFees(address manager) private {
        uint256 shares = VAULT.balanceOf(manager);
        if (shares != 0) _call(BURN, abi.encodeCall(BurnRequestFeeFuse.enter, (BurnRequestFeeDataEnter(shares))));
    }

    /// @notice A new order always replaces the previous order, including its five-day waiting period.
    function initiateTargetLTVAdjustment(uint16 targetBps) external {
        if (address(this) != VERSION) revert Unauthorized();
        (bool owner,) = IAccessManager(VAULT.authority()).hasRole(1, msg.sender);
        if (!owner) revert Unauthorized();
        if (targetBps >= BPS) revert InvalidTarget();
        pendingTargetLTV = targetBps;
        executeAfter = uint40(block.timestamp + 5 days);
        emit LTVAdjustmentInitiated(targetBps, executeAfter);
    }

    /// @notice Execute via an ALPHA-authorized vault fuse action after the waiting period.
    /// @dev The vault self-call updates the target only; it never trades or repays debt.
    function executeLTVAdjustment() external returns (uint16 next) {
        if (address(this) == VERSION) {
            if (msg.sender != address(VAULT)) revert Unauthorized();
            if (executeAfter == 0 || block.timestamp < executeAfter) revert NotReady();
            next = pendingTargetLTV;
            targetLTV = next;
            delete pendingTargetLTV;
            delete executeAfter;
            emit LTVAdjustmentExecuted(next);
        } else {
            if (address(this) != address(VAULT) || !PlasmaVaultLib.isExecutionStarted()) revert Unauthorized();
            next = CurveYieldGoldLoopFuse(VERSION).executeLTVAdjustment();
        }
    }

    /// @notice Native instant-withdrawal fuse: params[0] is the additional PAXG required by IPOR.
    function instantWithdraw(bytes32[] calldata params) external override {
        if (address(this) != address(VAULT) || PlasmaVaultLib.isExecutionStarted()) revert Unauthorized();
        uint256 needed = uint256(params[0]);
        if (needed == 0) return;
        _burnParkedDepositFees(PlasmaVaultStorageLib.getWithdrawManager().manager);
        uint256 beforeBalance = PAXG.balanceOf(address(this));
        uint16 target = CurveYieldGoldLoopFuse(VERSION).targetLTV();
        _supplyIdle(PAXGY.balanceOf(address(this)));
        needed = _unwind(needed, target);
        if (PAXG.balanceOf(address(this)) < beforeBalance + needed) revert InsufficientLiquidity();
        _checkTarget(target);
    }

    /// @dev Only the exact armed Morpho callback, through the vault's executeInternal self-call.
    function flashStep(Plan calldata p) external {
        if (address(this) != address(VAULT) || msg.sender != address(VAULT) || !PlasmaVaultLib.isExecutionStarted()) {
            revert Unauthorized();
        }
        bytes32 slot = FLASH_SLOT;
        bytes32 expected;
        assembly ("memory-safe") { expected := tload(slot) }
        if (expected == bytes32(0) || expected != keccak256(abi.encode(p))) revert InvalidFlashCallback();
        assembly ("memory-safe") { tstore(slot, 0) }
        _apply(p);
    }

    struct IncreaseInputs { uint256 free; uint256 debt; uint256 price; uint256 limit; }

    function _deployAvailable(uint16 target, uint256 capacity) private {
        _burnParkedDepositFees(PlasmaVaultStorageLib.getWithdrawManager().manager);
        IncreaseInputs memory state;
        state.free = PAXG.balanceOf(address(this));
        uint256 idle = PAXGY.balanceOf(address(this));
        if (state.free == 0 && idle == 0) return;
        _supplyIdle(idle);
        {
            uint256 quantity;
            (quantity, state.debt, state.price) = _position();
            state.limit = Math.mulDiv(quantity, Math.mulDiv(state.price, target, BPS), WAD);
        }
        _increase(state, target, capacity);
        _checkTarget(target);
    }

    function _increase(IncreaseInputs memory state, uint16 target, uint256 capacity) private {
        uint256 rate = Math.min(WAD, Math.mulDiv(_sizingRate(false), state.price, WAD));
        if (rate == 0) revert InsufficientLiquidity();
        uint256 baseLimit = state.limit + Math.mulDiv(Math.mulDiv(state.free, rate, WAD), target, BPS);
        if (baseLimit < state.debt) revert TargetExceeded();
        // rate <= WAD and target < BPS, so this product cannot overflow.
        uint256 weightedRate = rate * target / BPS;
        uint256 flashAmount = Math.mulDiv(baseLimit - state.debt, WAD, WAD - weightedRate);
        uint256 amount = state.free + flashAmount;
        if (capacity < amount) {
            if (capacity == 0) return;
            flashAmount = Math.mulDiv(flashAmount, capacity, amount);
            uint256 collateralLimit = state.limit + Math.mulDiv(capacity, weightedRate, WAD);
            if (collateralLimit < state.debt) return;
            flashAmount = Math.min(flashAmount, collateralLimit - state.debt);
            if (capacity - flashAmount > state.free) return;
            amount = capacity;
        }
        if (amount != 0) {
            // Record before the costly sequence; any failure rolls this back atomically.
            CurveYieldGoldLoopFuse(VERSION).recordDeployment(amount - flashAmount, amount);
            _run(Plan(true, flashAmount, amount, 0));
        }
    }

    /// @dev Sizing only: the stored tick-derived price, fixed pool fee and live route costs.
    ///      OmniSwapper performs its own execution validation. No quoter or router quote call.
    function _sizingRate(bool reverse) private view returns (uint256 rate) {
        rate = SLIPPAGE_ORACLE.price();
        if (rate == 0) return 0;
        if (reverse) rate = WAD * WAD / rate;
        (uint16 fee, uint16 slippage,) = reverse
            ? ROUTER.routeConfig(address(PAXGY), address(PAXG))
            : ROUTER.routeConfig(address(PAXG), address(PAXGY));
        // The uint160 sqrt price bounds the stored rate below 2^128 * WAD.
        // All multipliers below are <= 1e6; sequential rounding is preserved.
        rate = rate * 999975 / 1e6;
        rate = rate * (BPS - slippage) / BPS;
        rate = rate * (BPS - fee) / BPS;
    }

    function _unwind(uint256 needed, uint16 target) private returns (uint256) {
        (uint256 quantity, uint256 debt, uint256 price) = _position();
        uint256 q = _sizingRate(true);
        if (q == 0) revert InsufficientLiquidity();
        uint256 targetPrice = Math.mulDiv(price, target, BPS);
        uint256 limit = Math.mulDiv(quantity, targetPrice, WAD);
        uint256 sale = Math.mulDiv(needed, WAD, q, Math.Rounding.Ceil);
        if (debt + needed > limit) {
            // If the guarded sale rate is below the target debt-value rate, full repayment is the only
            // monotonic unwind that guarantees the target upper bound.
            uint256 required = q > targetPrice
                ? Math.mulDiv(debt + needed - limit, WAD, q - targetPrice, Math.Rounding.Ceil)
                : Math.mulDiv(debt + needed, WAD, q, Math.Rounding.Ceil);
            sale = Math.max(sale, required);
        }
        // IPOR requests a buffered amount and reprices redeem after the pull.
        // On exhaustion, pull the available collateral, not more than exists.
        bool capped = sale > quantity;
        if (capped) sale = quantity;
        uint256 newLimit = Math.mulDiv(quantity - sale, targetPrice, WAD);
        uint256 repay = q <= targetPrice && debt + needed > limit ? debt : (debt > newLimit ? debt - newLimit : 0);
        if (capped) {
            uint256 proceeds = Math.mulDiv(sale, q, WAD);
            if (proceeds <= repay) revert InsufficientLiquidity();
            needed = Math.min(needed, proceeds - repay);
        }
        if (sale != 0) _run(Plan(false, repay, sale, repay + needed));
        return needed;
    }

    function _run(Plan memory p) private {
        if (p.flashAmount == 0) {
            _apply(p);
            return;
        }
        // Instant withdrawal does not set IPOR's execution flag, unlike Alpha execute().
        bool alreadyExecuting = PlasmaVaultLib.isExecutionStarted();
        if (!alreadyExecuting) PlasmaVaultLib.executeStarted();
        bytes32 slot = FLASH_SLOT;
        bytes32 expected = keccak256(abi.encode(p));
        assembly ("memory-safe") { tstore(slot, expected) }
        _call(FLASH, abi.encodeCall(MorphoFlashLoanFuse.enter, (MorphoFlashLoanFuseEnterData(
            address(PAXG), p.flashAmount, abi.encode(_action(abi.encodeCall(this.flashStep, (p))))
        ))));
        assembly ("memory-safe") { expected := tload(slot) }
        if (expected != bytes32(0)) revert InvalidFlashCallback();
        if (!alreadyExecuting) {
            PlasmaVaultLib.executeFinished();
            // Native withdrawal refreshes market 49 (+ dependency 7) after this fuse returns.
            // Consume the callback-market transient record because no outer execute() will do so.
            PlasmaVaultMarketsLib.takeCallbackMarkets(new uint256[](0));
        }
    }

    function _apply(Plan memory p) private {
        if (p.increase) {
            _swap(address(PAXG), address(PAXGY), p.swapAmount, 0);
            _supplyIdle(type(uint256).max);
            if (p.flashAmount != 0) _debt(p.flashAmount, true);
        } else {
            if (p.flashAmount != 0) _debt(p.flashAmount, false);
            _call(SUPPLY, abi.encodeCall(AaveV4SupplyFuse.exit, (AaveV4SupplyFuseExitData(
                address(SPOKE), address(PAXGY), 0, p.swapAmount, p.swapAmount
            ))));
            _swap(address(PAXGY), address(PAXG), p.swapAmount, p.minOut);
        }
    }

    function _swap(address from, address to, uint256 amount, uint256 minimum) private {
        address[] memory targets = new address[](2);
        bytes[] memory data = new bytes[](2);
        // IPOR's SwapExecutor is the caller and receives the router's output.
        targets[0] = from;
        targets[1] = address(ROUTER);
        data[0] = abi.encodeCall(IERC20.approve, (address(ROUTER), amount));
        data[1] = abi.encodeCall(ICurveYieldGoldRouter.swap, (from, to, amount));
        _call(SWAPPER, abi.encodeCall(UniversalTokenSwapperFuse.enter, (UniversalTokenSwapperEnterData(
            from, to, amount, minimum, UniversalTokenSwapperData(targets, data, new address[](0))
        ))));
    }

    function _supplyIdle(uint256 amount) private {
        if (amount == 0) return;
        _call(SUPPLY, abi.encodeCall(AaveV4SupplyFuse.enter, (AaveV4SupplyFuseEnterData(
            address(SPOKE), address(PAXGY), 0, amount, 0
        ))));
        (bool enabled,) = SPOKE.getUserReserveStatus(0, address(this));
        if (!enabled) _call(COLLATERAL, abi.encodeCall(AaveV4CollateralFuse.enter, (
            AaveV4CollateralFuseEnterData(address(SPOKE), 0)
        )));
    }

    function _debt(uint256 amount, bool borrow) private {
        if (borrow) _call(BORROW, abi.encodeCall(AaveV4BorrowFuse.enter, (AaveV4BorrowFuseEnterData(
            address(SPOKE), address(PAXG), 1, amount, 0
        ))));
        else _call(BORROW, abi.encodeCall(AaveV4BorrowFuse.exit, (AaveV4BorrowFuseExitData(
            address(SPOKE), address(PAXG), 1, amount, 0
        ))));
    }

    function _position() private view returns (uint256 quantity, uint256 debt, uint256 price) {
        quantity = SPOKE.getUserSuppliedAssets(0, address(this));
        debt = SPOKE.getUserTotalDebt(1, address(this));
        IGoldReserveOracle oracle = IGoldReserveOracle(SPOKE.ORACLE());
        price = Math.mulDiv(oracle.getReservePrice(0), WAD, oracle.getReservePrice(1));
    }

    function _checkTarget(uint16 target) private view {
        (uint256 quantity, uint256 debt, uint256 price) = _position();
        // A one-basis-point tolerance accommodates reserve-share rounding, not a second LTV policy.
        uint256 ceiling = target == 0 ? 0 : Math.mulDiv(quantity, Math.mulDiv(price, uint256(target) + 1, BPS), WAD);
        if (debt > ceiling) revert TargetExceeded();
    }

    function _action(bytes memory data) private view returns (FuseAction[] memory actions) {
        actions = new FuseAction[](1);
        actions[0] = FuseAction(VERSION, data);
    }

    function _call(address fuse, bytes memory data) private {
        // Native support registry also applies to composed delegatecalls.
        if (!FusesLib.isFuseSupported(fuse)) revert UnsupportedFuse();
        fuse.functionDelegateCall(data);
    }
}
