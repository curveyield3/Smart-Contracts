// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IFuseCommon} from "../IFuseCommon.sol";
import {IFuseInstantWithdraw} from "../IFuseInstantWithdraw.sol";
import {FuseAction} from "../../interfaces/IPlasmaVault.sol";
import {FXMintPositionStorage} from "./FXMintBalanceFuse.sol";

interface IFXMintManagerPosition {
    function ownerOf(uint256 id) external view returns (address);
    function getPosition(uint256 id) external view returns (uint256 rawCollateral, uint256 rawDebt);
    function getDebtRatioRange() external view returns (uint256 minRatio, uint256 maxRatio);
    function priceOracle() external view returns (address);
    function configuration() external view returns (address);
}
interface IFXMintManagerOracle {
    function getExchangePrice() external view returns (uint256);
}
interface IFXMintManagerPoolFees {
    function getPoolFeeRatio(address pool, address recipient)
        external view returns (uint256 supplyFee, uint256 withdrawFee, uint256 borrowFee, uint256 repayFee);
}
interface IFXMintManagerPoolManager {
    function getTokenScalingFactor(address token) external view returns (uint256);
}
interface IFXMintManagerPositionRegistry {
    function positionId() external view returns (uint256);
}
interface IFXMintManagerConfig {
    function targetLtvWad() external view returns (uint256);
    function withdrawSlippageBps() external view returns (uint256);
    function isFinalizingScheduledWithdrawal() external view returns (bool);
}
interface IFXMintManagerVault {
    struct ReadResult { bytes data; }
    function read(address target, bytes memory data) external view returns (ReadResult memory result);
    function executeInternal(FuseAction[] calldata actions) external;
    function execute(FuseAction[] calldata actions) external;
    function updateMarketsBalances(uint256[] calldata markets) external returns (uint256);
    function redeemFromRequest(uint256 shares, address receiver, address owner) external returns (uint256);
    function convertToAssets(uint256 shares) external view returns (uint256);
    function getManagementFeeData() external view returns (address, uint16, uint32);
    function getPerformanceFeeData() external view returns (address, uint16);
}
interface IFXMintWithdrawManager {
    struct WithdrawRequestInfo {
        uint256 shares;
        uint256 endWithdrawWindowTimestamp;
        bool canWithdraw;
        uint256 withdrawWindowInSeconds;
    }
    function requestInfo(address user) external view returns (WithdrawRequestInfo memory);
    function releaseFunds(uint256 timestamp, uint256 sharesToRelease) external;
}
interface IFxSPNavForManager {
    function nav() external view returns (uint256);
    function redeemRequests(address account) external view returns (uint128 amount, uint128 unlockAt);
}
interface IFXMintConvexReader {
    function stakedBalanceOf(address account) external view returns (uint256);
}


/// @title FXMintLTVManager
/// @notice fxMINT LTV enforcement and native IPOR scheduled withdrawals via fxSP and Convex PID 37.
/// @dev All protocol mutations execute through registered IPOR fuses.
contract FXMintLTVManager is IFuseCommon, IFuseInstantWithdraw {
    uint256 private constant WAD = 1e18;
    uint256 private constant FEE_PRECISION = 1e9;
    uint256 private constant BPS = 10_000;
    uint256 private constant MIN_SLIPPAGE_BPS = 5;
    uint256 private constant MAX_SLIPPAGE_BPS = 55;
    uint256 private constant RAW_DEBT_BUFFER = 1e12;
    uint256 private constant REFILL_TRIGGER_GAP = 5e16; // 5 percentage points
    uint256 private constant REFILL_FINISH_GAP = 3e16;  // 3 percentage points
    uint256 private constant MIN_REPAY_RESERVE_BPS = 30;
    uint256 private constant WITHDRAW_LTV_IMPROVEMENT_WAD = 1e16;
    uint256 private constant WITHDRAW_ROUNDING_HEADROOM_WAD = 1e14;
    uint256 private constant FXSP_COOLDOWN = 1 hours;
    uint256 private constant INSTANT_LIQUIDITY_MARGIN_BPS = 2_500;
    bytes32 private constant INSTANT_FXMINT_EXIT_USED_SLOT =
        keccak256("curveyield.cywbtc.fxmint.instant-withdraw.pool-operate.used.v1");

    struct Addresses {
        address vault;
        address owner;
        address positionRegistry;
        address fxMintPool;
        address poolManager;
        address wbtc;
        address fxusd;
        address fxMintActionFuse;
        address fxspSupplyFuse;
        address fxsp;
        address convexStakeFuse;
        address convexGauge;
        address omniSwapFuse;
        address omniRouter;
        address usdc;
        address withdrawManager;
    }

    struct WithdrawState {
        uint256 id;
        uint256 initialCollateral;
        uint256 initialDebt;
        uint256 exchangePrice;
        uint256 initialLtv;
        uint256 collateralReleaseWBTC;
        uint256 netWBTCNeeded;
        uint256 debtReduction;
        uint256 target;
        uint256 desiredFinalLtv;
    }

    struct PendingRequest {
        address user;
        uint8 stage; // 0 = redeem fxSP; 1 = sell recovery collateral; 2 = settle.
        uint256 shares;
        uint256 nftId;
        uint256 debtReduction;
        uint256 collateralReleaseWBTC;
        uint256 fxspShares;
        uint256 unlockAt;
    }

    address public immutable VERSION;
    uint256 public immutable MARKET_ID;
    address public immutable VAULT;
    address public immutable OWNER;
    address public immutable POSITION_REGISTRY;
    address public immutable POOL;
    address public immutable POOL_MANAGER;
    address public immutable WBTC;
    address public immutable FXUSD;
    address public immutable FXMINT_ACTION_FUSE;
    address private immutable FXSP_SUPPLY_FUSE;
    address private immutable FXSP;
    address private immutable CONVEX_STAKE_FUSE;
    address private immutable CONVEX_GAUGE;
    address private immutable OMNI_SWAP_FUSE;
    address private immutable OMNI_ROUTER;
    address private immutable USDC;
    address private immutable WITHDRAW_MANAGER;

    // Owner-controlled implementation storage, never PlasmaVault delegatecall slots.
    uint256 public targetLtvWad;
    uint256 public withdrawSlippageBps;
    PendingRequest private _pendingRequest;
    uint256 private _status = 1;
    modifier nonReentrant() {
        if (_status != 1) revert IncorrectExecutionContext();
        _status = 2;
        _;
        _status = 1;
    }

    error IncorrectExecutionContext();
    error OnlyOwner();
    error InvalidProtocolValue();
    error InvalidTarget(uint256 target);
    error InvalidSlippage(uint256 bps);
    error InvalidPosition(uint256 id);
    error InvalidPrice();
    error InvalidAmount();
    error InsufficientCollateral(uint256 required, uint256 available);
    error InsufficientLiquidity(uint256 needed, uint256 available);
    error InsufficientFxUSDForRepayment(uint256 needed, uint256 available);
    error ProtocolDebtRatioNotReachable(uint256 projectedLtv, uint256 protocolMinimum);
    error UnsafeLtv(uint256 actualLtv, uint256 maximumLtv);
    error FuseExecutionFailed(bytes revertData);
    error UnexpectedVaultBalance(uint256 needed, uint256 actual);
    error UnexpectedPositionChange();
    error DebtRepaymentRequiresScheduledWithdrawal(uint256 requiredFxUSD);
    error PendingNotMature(uint256 unlockAt);
    error NoPendingRequest();
    error PendingWithdrawalAlreadyActive();
    error InvalidWithdrawRequest(address user);

    event TargetLtvSet(uint256 oldTarget, uint256 newTarget);
    event WithdrawSlippageSet(uint256 oldBps, uint256 newBps);
    event CollateralWithdrawal(uint256 indexed id, uint256 grossWBTC, uint256 netWBTC, uint256 debtReduction);
    event DebtRebalanced(uint256 indexed id, uint256 debtReduction);
    event TargetWindUp(uint256 indexed id, uint256 nominalBorrow, uint256 fxUSDDeposited);
    event IdleWBTCAllocated(uint256 indexed id, uint256 depositedWBTC);
    event AutoRefillSkipped(uint256 indexed id, uint256 liveLtv, uint256 triggerLtv);
    event WithdrawRequestInitialized(address indexed user, uint256 shares, uint256 fxspShares, uint256 unlockAt);
    event WithdrawRequestFinalized(address indexed user, uint256 shares, uint256 releasedWBTC);
    event WithdrawRequestAdvanced(address indexed user, uint8 stage, uint256 debtRemaining);

    constructor(Addresses memory a, uint256 initialTargetLtvWad) {
        VERSION = address(this);
        MARKET_ID = 49;
        VAULT = a.vault;
        OWNER = a.owner;
        POSITION_REGISTRY = a.positionRegistry;
        POOL = a.fxMintPool;
        POOL_MANAGER = a.poolManager;
        WBTC = a.wbtc;
        FXUSD = a.fxusd;
        FXMINT_ACTION_FUSE = a.fxMintActionFuse;
        FXSP_SUPPLY_FUSE = a.fxspSupplyFuse;
        FXSP = a.fxsp;
        CONVEX_STAKE_FUSE = a.convexStakeFuse;
        CONVEX_GAUGE = a.convexGauge;
        OMNI_SWAP_FUSE = a.omniSwapFuse;
        OMNI_ROUTER = a.omniRouter;
        USDC = a.usdc;
        WITHDRAW_MANAGER = a.withdrawManager;
        withdrawSlippageBps = 20;
        _validateTarget(initialTargetLtvWad);
        targetLtvWad = initialTargetLtvWad;
    }

    function setTargetLtvWad(uint256 target) external {
        _onlyOwnerImplementation();
        _validateTarget(target);
        emit TargetLtvSet(targetLtvWad, target);
        targetLtvWad = target;
    }

    /// @notice The 5..55 bps reserve above the fxMINT repay-fee reserve.
    function setWithdrawSlippageBps(uint256 bps) external {
        _onlyOwnerImplementation();
        if (bps < MIN_SLIPPAGE_BPS || bps > MAX_SLIPPAGE_BPS) revert InvalidSlippage(bps);
        emit WithdrawSlippageSet(withdrawSlippageBps, bps);
        withdrawSlippageBps = bps;
    }

    /// @inheritdoc IFuseInstantWithdraw
    /// @dev Never repays debt. Native IPOR may call its liquidity queue repeatedly,
    ///      but f(x) permits one PoolManager operation per transaction.
    function instantWithdraw(bytes32[] calldata params) external override {
        _onlyVaultDelegatecall();
        if (IFXMintManagerConfig(VERSION).isFinalizingScheduledWithdrawal()) return;
        if (params.length != 1) revert InvalidAmount();
        bytes32 usedSlot = INSTANT_FXMINT_EXIT_USED_SLOT;
        uint256 used;
        assembly ("memory-safe") { used := tload(usedSlot) }
        if (used != 0) return;
        uint256 netRequired = uint256(params[0]);
        if (netRequired == 0) return;
        uint256 prefunded = netRequired + Math.mulDiv(netRequired, INSTANT_LIQUIDITY_MARGIN_BPS, BPS, Math.Rounding.Up);
        WithdrawState memory s = _prepareWithdrawal(prefunded);
        if (s.debtReduction != 0) revert DebtRepaymentRequiresScheduledWithdrawal(s.debtReduction);
        _executeOne(FXMINT_ACTION_FUSE,
            abi.encodeWithSignature("exit(uint256,uint256,uint256)", s.id, s.collateralReleaseWBTC, prefunded));
        (uint256 finalCollateral, uint256 finalDebt) = _position(s.id);
        _checkLtv(finalCollateral, finalDebt, s.desiredFinalLtv);
        assembly ("memory-safe") { tstore(usedSlot, 1) }
        emit CollateralWithdrawal(s.id, s.collateralReleaseWBTC, netRequired, 0);
    }

    /// @notice Authorized Alpha debt reduction, not part of user instant exit.
    function rebalanceDown() external {
        _onlyVaultDelegatecall();
        uint256 id = _positionId();
        uint256 idle = IERC20(WBTC).balanceOf(address(this));
        // The native PoolManager permits only one operation per transaction.
        if (idle != 0) {
            _allocatePosition(id, idle, false);
            return;
        }
        (uint256 collateral, uint256 debt) = _position(id);
        if (collateral == 0 || debt == 0) return;
        uint256 collateralUsd = Math.mulDiv(collateral, _exchangePrice(), WAD);
        uint256 target = _liveTarget();
        uint256 permittedDebt = Math.mulDiv(collateralUsd, target, WAD);
        if (debt <= permittedDebt) return;
        uint256 requiredReduction = debt - permittedDebt;
        _precheckIntermediateDebtRatio(collateralUsd, debt, requiredReduction);
        (uint256 finalCollateral, uint256 finalDebt) = _repayFromIdle(id, requiredReduction, _repayBudget(requiredReduction), debt);
        if (finalCollateral != collateral) revert UnexpectedPositionChange();
        _checkLtv(finalCollateral, finalDebt, target);
        emit DebtRebalanced(id, debt - finalDebt);
    }

    /// @notice Atomic deposit management entry. Called through PlasmaVault.execute
    ///         by a narrowly restricted WBTC deposit router granted ALPHA_ROLE.
    /// @param minStrategyOut Minimum fxSP shares minted when investing fxUSD.
    /// @dev Allocates WBTC to an existing NFT. A missing NFT is opened first,
    ///      and remaining assets are allocated on the next call (native transaction lock).
    ///      Refills to ~3pp below target when projected LTV is at least 5pp below target.
    function allocateAfterDeposit(uint256 minStrategyOut) external {
        _onlyVaultDelegatecall();
        _allocateAndMaybeRefill(minStrategyOut);
    }

    /// @notice Also exposed for Alpha-managed maintenance/donation allocation.
    function rebalanceUp(uint256 minStrategyOut) external {
        _onlyVaultDelegatecall();
        _allocateAndMaybeRefill(minStrategyOut);
    }

    function _allocateAndMaybeRefill(uint256 minStrategyOut) private {
        uint256 idleWBTC = IERC20(WBTC).balanceOf(address(this));
        uint256 id = _registeredPositionId();
        if (id == 0) {
            if (idleWBTC == 0) revert InvalidAmount();
            // Open the one-satoshi NFT in its own native PoolManager operation.
            // The remaining WBTC is allocated on the next authorized call.
            _executeOne(FXMINT_ACTION_FUSE, abi.encodeWithSignature("openNewPosition()"));
            emit IdleWBTCAllocated(FXMintPositionStorage.get(), 1);
            return;
        } else {
            if (IFXMintManagerPosition(POOL).ownerOf(id) != VAULT) revert InvalidPosition(id);
            _allocatePosition(id, idleWBTC, true);
        }
        // Invest all received fxUSD, including the protocol minimum top-up.
        uint256 idleFxUSD = IERC20(FXUSD).balanceOf(address(this));
        if (idleFxUSD != 0) {
            uint256 beforeShares = IERC20(FXSP).balanceOf(VAULT);
            _executeOne(FXSP_SUPPLY_FUSE, abi.encodeWithSignature(
                "enter((address,uint256,uint256))", FXSP, idleFxUSD, minStrategyOut));
            _executeTokenAmount(CONVEX_STAKE_FUSE, bytes4(keccak256("enter((address,uint256))")),
                CONVEX_GAUGE, IERC20(FXSP).balanceOf(VAULT) - beforeShares);
        }
    }

    /// @dev Project the post-deposit ratio once, then use ONE native operation.
    function _allocatePosition(uint256 id, uint256 idleWBTC, bool refill) private {
        (uint256 collateral, uint256 debt) = _position(id);
        uint256 exchange = _exchangePrice();
        uint256 target = IFXMintManagerConfig(VERSION).targetLtvWad();
        uint256 minRatio = _validateTarget(target);
        (uint256 supplyFee, , uint256 borrowFee, ) = _feeRatios();
        if (idleWBTC != 0) {
            uint256 scale = IFXMintManagerPoolManager(POOL_MANAGER).getTokenScalingFactor(WBTC);
            if (scale == 0) revert InvalidProtocolValue();
            uint256 net = idleWBTC - Math.mulDiv(idleWBTC, supplyFee, FEE_PRECISION);
            collateral += Math.mulDiv(net, scale, WAD);
        }
        if (collateral == 0) revert InvalidPosition(id);
        uint256 collateralUsd = Math.mulDiv(collateral, exchange, WAD);
        uint256 borrow;
        if (idleWBTC != 0) {
            uint256 minimum = Math.mulDiv(collateralUsd, minRatio, WAD, Math.Rounding.Up);
            if (debt < minimum) borrow = minimum - debt + RAW_DEBT_BUFFER;
        }
        uint256 refillBorrow;
        if (refill) {
            uint256 currentLtv = _ltvUsd(collateralUsd, debt + borrow);
            uint256 trigger = target - REFILL_TRIGGER_GAP;
            if (currentLtv <= trigger) {
                uint256 desiredDebt = Math.mulDiv(collateralUsd, target - REFILL_FINISH_GAP, WAD);
                if (desiredDebt > debt) {
                    if (borrowFee >= FEE_PRECISION) revert InvalidProtocolValue();
                    refillBorrow = Math.mulDiv(desiredDebt - debt, FEE_PRECISION, FEE_PRECISION + borrowFee);
                    refillBorrow = refillBorrow > RAW_DEBT_BUFFER ? refillBorrow - RAW_DEBT_BUFFER : 0;
                    borrow = Math.max(borrow, refillBorrow);
                }
            } else {
                emit AutoRefillSkipped(id, currentLtv, trigger);
            }
        }
        if (idleWBTC != 0) {
            _executeOne(FXMINT_ACTION_FUSE,
                abi.encodeWithSignature("enterAndBorrow(uint256,uint256,uint256)", id, idleWBTC, borrow));
            emit IdleWBTCAllocated(id, idleWBTC);
        } else if (borrow != 0) {
            _executeOne(FXMINT_ACTION_FUSE, abi.encodeWithSignature(
                "borrowDebt(uint256,uint256,uint256)", id, borrow, uint256(0)));
        }
        if (refillBorrow != 0) {
            (uint256 liveCollateral, uint256 liveDebt) = _position(id);
            if (idleWBTC == 0) _checkLtv(liveCollateral, liveDebt, target);
            emit TargetWindUp(id, liveDebt - debt, IERC20(FXUSD).balanceOf(address(this)));
        }
    }

    /// @notice Risk callback already used by the v55 collateral fuse.
    function validateCollateralExit(uint256 id) external view {
        (uint256 collateral, uint256 debt) = _position(id);
        _checkLtv(collateral, debt, targetLtvWad);
    }

    function _checkLtv(uint256 collateral, uint256 debt, uint256 target) private view {
        uint256 actual = _ltv(collateral, debt, _exchangePrice());
        if (actual > target) revert UnsafeLtv(actual, target);
    }

    /// @notice Maximum WBTC releasable by the one-operation instant-withdrawal route.
    /// @dev Excludes idle underlying WBTC (already counted directly by PlasmaVault).
    ///      Mirrors the same target-LTV, withdrawal-fee and 25% pre-funding rules
    ///      used by instantWithdraw, while leaving protocol execution unchanged.
    function maxInstantWithdrawableWbtc() external view returns (uint256) {
        if (address(this) != VERSION) revert IncorrectExecutionContext();
        uint256 id = _registeredPositionId();
        if (id == 0) return 0;
        if (IFXMintManagerPosition(POOL).ownerOf(id) != VAULT) revert InvalidPosition(id);
        (uint256 collateral, uint256 debt) = _position(id);
        if (collateral == 0) return 0;
        uint256 availableRaw = collateral;
        if (debt != 0) {
            uint256 price = _exchangePrice();
            uint256 target = _liveTarget();
            uint256 collateralUsd = Math.mulDiv(collateral, price, WAD);
            if (debt >= Math.mulDiv(collateralUsd, target, WAD)) return 0;
            uint256 requiredUsd = Math.mulDiv(debt, WAD, target, Math.Rounding.Up);
            uint256 requiredRaw = Math.mulDiv(requiredUsd, WAD, price, Math.Rounding.Up);
            if (requiredRaw >= collateral) return 0;
            availableRaw -= requiredRaw;
        }
        uint256 scale = IFXMintManagerPoolManager(POOL_MANAGER).getTokenScalingFactor(WBTC);
        if (scale == 0 || availableRaw <= scale / WAD + 1) return 0;
        uint256 grossWBTC = Math.mulDiv(availableRaw - scale / WAD - 1, WAD, scale);
        (, uint256 withdrawFee, , ) = _feeRatios();
        if (withdrawFee >= FEE_PRECISION) return 0;
        uint256 prefunded = Math.mulDiv(grossWBTC, FEE_PRECISION - withdrawFee, FEE_PRECISION);
        return Math.mulDiv(prefunded, BPS, BPS + INSTANT_LIQUIDITY_MARGIN_BPS);
    }

    function previewWithdrawal(uint256 netWBTCNeeded)
        external view returns (uint256 grossWBTCToRelease, uint256 debtToReduce, uint256 projectedLtv)
    {
        WithdrawState memory s = _prepareWithdrawal(netWBTCNeeded);
        return (s.collateralReleaseWBTC, s.debtReduction,
            _ltvAfter(s.initialCollateral, s.initialDebt, s.exchangePrice, s.collateralReleaseWBTC, s.debtReduction));
    }

    function _prepareWithdrawal(uint256 netWBTCNeeded) private view returns (WithdrawState memory s) {
        if (netWBTCNeeded == 0) revert InvalidAmount();
        s.id = _positionId();
        (s.initialCollateral, s.initialDebt) = _position(s.id);
        if (s.initialCollateral == 0) revert InsufficientCollateral(netWBTCNeeded, 0);
        s.exchangePrice = _exchangePrice();
        s.target = _liveTarget();
        s.initialLtv = _ltv(s.initialCollateral, s.initialDebt, s.exchangePrice);
        (, uint256 withdrawFee, , ) = _feeRatios();
        if (withdrawFee >= FEE_PRECISION) revert InvalidProtocolValue();
        // Debt repayment fees are funded as extra fxUSD, NEVER counted toward
        // actual debt reduction. fxMINT currently reports a zero collateral
        // withdrawal fee, but this calculation respects any live fee change.
        s.collateralReleaseWBTC = Math.mulDiv(
            netWBTCNeeded, FEE_PRECISION, FEE_PRECISION - withdrawFee, Math.Rounding.Up
        );
        s.netWBTCNeeded = netWBTCNeeded;

        uint256 scaling = IFXMintManagerPoolManager(POOL_MANAGER).getTokenScalingFactor(WBTC);
        if (scaling == 0) revert InvalidProtocolValue();
        uint256 requestedRaw = Math.mulDiv(s.collateralReleaseWBTC, scaling, WAD);
        if (requestedRaw > s.initialCollateral) {
            revert InsufficientCollateral(requestedRaw, s.initialCollateral);
        }
        if (requestedRaw == 0) revert InvalidAmount();
        // Add one native WBTC unit to the risk-estimate of collateral burned
        // for share-conversion rounding in the fxMINT position.
        uint256 riskRelease = requestedRaw + (scaling / WAD) + 1;
        if (riskRelease > s.initialCollateral) riskRelease = s.initialCollateral;

        uint256 originalCollateralUsd = Math.mulDiv(s.initialCollateral, s.exchangePrice, WAD);
        uint256 postCollateralUsd = Math.mulDiv(s.initialCollateral - riskRelease, s.exchangePrice, WAD);
        if (originalCollateralUsd == 0) revert InvalidPrice();

        // Permissionless withdrawal policy:
        //   > target+1pp : post-withdraw LTV at least 1pp below its initial LTV
        //                   (+0.01pp buffer for integer rounding), not at target.
        //   target..target+1pp : do not worsen the current LTV.
        //   < target      : may drift up to the owner's target, but never beyond.
        // An idle-WBTC payout never invokes this manager, so creates no
        // artificial deleveraging requirement.
        if (s.initialLtv > s.target + WITHDRAW_LTV_IMPROVEMENT_WAD) {
            uint256 onePointLower = s.initialLtv - WITHDRAW_LTV_IMPROVEMENT_WAD;
            if (onePointLower > s.target + WITHDRAW_ROUNDING_HEADROOM_WAD) {
                s.desiredFinalLtv = onePointLower - WITHDRAW_ROUNDING_HEADROOM_WAD;
            } else {
                s.desiredFinalLtv = s.target;
            }
        } else if (s.initialLtv > s.target) {
            s.desiredFinalLtv = s.initialLtv;
        } else {
            s.desiredFinalLtv = s.target;
        }

        if (s.initialDebt != 0) {
            uint256 allowedDebt = Math.mulDiv(postCollateralUsd, s.desiredFinalLtv, WAD);
            if (s.initialDebt > allowedDebt) {
                s.debtReduction = s.initialDebt - allowedDebt;
                // A micro-fxUSD nominal headroom prevents an extra operation
                // solely to correct debt-share conversion rounding. Repayment
                // remains based on the post-withdrawal collateral, never the
                // owner's full maintenance target.
                uint256 debtStillOwed = s.initialDebt - s.debtReduction;
                if (debtStillOwed > RAW_DEBT_BUFFER) {
                    s.debtReduction += RAW_DEBT_BUFFER;
                }
            }
        }
        // Scheduled settlement uses one combined operation; instant exits require zero debt reduction.
    }


    function pendingRequest() external view returns (
        address user, uint256 shares, uint256 nftId, uint256 debtReduction,
        uint256 collateralReleaseWBTC, uint256 fxspShares, uint256 unlockAt, uint8 stage
    ) {
        PendingRequest storage p = _pendingRequest;
        return (p.user, p.shares, p.nftId, p.debtReduction, p.collateralReleaseWBTC, p.fxspShares, p.unlockAt, p.stage);
    }

    function isFinalizingScheduledWithdrawal() external view returns (bool) {
        return address(this) == VERSION && _status == 2 && _pendingRequest.user != address(0);
    }

    function initializeFulfillWithdrawRequest(address user) external nonReentrant {
        if (address(this) != VERSION) revert IncorrectExecutionContext();
        if (_pendingRequest.user != address(0)) revert PendingWithdrawalAlreadyActive();
        IFXMintWithdrawManager.WithdrawRequestInfo memory r = IFXMintWithdrawManager(WITHDRAW_MANAGER).requestInfo(user);
        if (r.shares == 0 || r.endWithdrawWindowTimestamp <= block.timestamp ||
            IERC20(VAULT).allowance(user, VERSION) < r.shares || IERC20(VAULT).balanceOf(user) < r.shares)
            revert InvalidWithdrawRequest(user);
        _refreshMarkets();
        bool full = _isEntireUserCapitalExit(user, r.shares);
        WithdrawState memory s = _scheduledQuote(r.shares, full);
        uint256 budget = _repayBudget(s.debtReduction);
        uint256 idle = IERC20(FXUSD).balanceOf(VAULT);
        uint256 shares;
        uint256 unlockAt;
        if (full || budget > idle) {
            (shares, unlockAt) = _requestExistingFxsp(budget > idle ? budget - idle : 0, full);
            if (unlockAt >= r.endWithdrawWindowTimestamp) revert InvalidWithdrawRequest(user);
        }
        _pendingRequest = PendingRequest(user, shares == 0 ? 2 : 0, r.shares, s.id, s.debtReduction,
            full ? type(uint256).max : s.collateralReleaseWBTC, shares, unlockAt);
        emit WithdrawRequestInitialized(user, r.shares, shares, unlockAt);
    }

    /// @dev Preserve the native IPOR distinction between investor and fee shares.
    function _isEntireUserCapitalExit(address user, uint256 requestedShares) private view returns (bool) {
        uint256 supply = IERC20(VAULT).totalSupply();
        if (requestedShares == supply) return true;
        (address managementAccount,,) = IFXMintManagerVault(VAULT).getManagementFeeData();
        (address performanceAccount,) = IFXMintManagerVault(VAULT).getPerformanceFeeData();
        uint256 feeShares;
        if (managementAccount != address(0) && managementAccount != user)
            feeShares = IERC20(VAULT).balanceOf(managementAccount);
        if (performanceAccount != address(0) && performanceAccount != user && performanceAccount != managementAccount)
            feeShares += IERC20(VAULT).balanceOf(performanceAccount);
        if (WITHDRAW_MANAGER != user && WITHDRAW_MANAGER != managementAccount && WITHDRAW_MANAGER != performanceAccount)
            feeShares += IERC20(VAULT).balanceOf(WITHDRAW_MANAGER);
        return feeShares <= supply && requestedShares == supply - feeShares;
    }

    function _scheduledQuote(uint256 shares, bool full) private view returns (WithdrawState memory s) {
        if (full) {
            s.id = _positionId();
            (, s.debtReduction) = _position(s.id);
        } else {
            uint256 desired = IFXMintManagerVault(VAULT).convertToAssets(shares);
            uint256 idle = IERC20(WBTC).balanceOf(VAULT);
            if (desired > idle) s = _prepareWithdrawal(desired - idle);
        }
    }

    function _requestExistingFxsp(uint256 neededFxUSD, bool full) private returns (uint256 shares, uint256 unlockAt) {
        uint256 idle = IERC20(FXSP).balanceOf(VAULT);
        uint256 available = idle + IFXMintConvexReader(CONVEX_STAKE_FUSE).stakedBalanceOf(VAULT);
        if (full) shares = available;
        else {
            uint256 nav = IFxSPNavForManager(FXSP).nav();
            if (nav == 0) revert InvalidPrice();
            shares = Math.min(available, Math.mulDiv(neededFxUSD, WAD, nav, Math.Rounding.Up));
        }
        if (shares == 0) {
            if (neededFxUSD != 0) revert InsufficientLiquidity(neededFxUSD, 0);
            return (0, 0);
        }
        if (shares > idle) _executeTokenAmount(CONVEX_STAKE_FUSE, bytes4(keccak256("exit((address,uint256))")), CONVEX_GAUGE, shares - idle);
        _executeTokenAmount(FXSP_SUPPLY_FUSE, bytes4(keccak256("exit((address,uint256))")), FXSP, shares);
        (, uint128 matureAt) = IFxSPNavForManager(FXSP).redeemRequests(VAULT);
        unlockAt = uint256(matureAt);
        if (unlockAt < block.timestamp + FXSP_COOLDOWN) revert InvalidProtocolValue();
    }

    function finalizeFulfillWithdrawRequest() external nonReentrant {
        if (address(this) != VERSION) revert IncorrectExecutionContext();
        PendingRequest storage p = _pendingRequest;
        if (p.user == address(0)) revert NoPendingRequest();
        if (block.timestamp < p.unlockAt) revert PendingNotMature(p.unlockAt);
        if (p.stage == 0) {
            _executeOne(FXSP_SUPPLY_FUSE, abi.encodeWithSignature("finalizeExit((address,uint256,uint256,uint256))", FXSP, p.fxspShares, uint256(0), uint256(0)));
            uint256 usdc = IERC20(USDC).balanceOf(VAULT);
            if (usdc != 0) _executeOne(OMNI_SWAP_FUSE, swapData(USDC, FXUSD, usdc));
            p.stage = 2;
        }
        bool full = p.collateralReleaseWBTC == type(uint256).max && _isEntireUserCapitalExit(p.user, p.shares);
        _refreshMarkets();
        WithdrawState memory s = _scheduledQuote(p.shares, full);
        uint256 budget = _repayBudget(s.debtReduction);
        uint256 available = IERC20(FXUSD).balanceOf(VAULT);
        if (available < budget) {
            if (p.stage == 1) {
                _sellCollateralForRemainingDebt(s.id, budget - available, type(uint256).max);
                p.stage = 2;
            } else {
                _repayAvailableScheduledFxUSD(s.id, s.debtReduction, available);
                p.stage = 1;
            }
            p.debtReduction = s.debtReduction;
            emit WithdrawRequestAdvanced(p.user, p.stage, p.debtReduction);
            return;
        }
        if (full) {
            _executeOne(FXMINT_ACTION_FUSE, abi.encodeWithSignature(
                "exitAndRepayFull(uint256,uint256,uint256)", s.id, budget, uint256(0)));
            uint256 residual = IERC20(FXUSD).balanceOf(VAULT);
            if (residual != 0) _executeOne(OMNI_SWAP_FUSE, swapData(FXUSD, WBTC, residual));
        } else if (s.collateralReleaseWBTC != 0) {
            _executeOne(FXMINT_ACTION_FUSE, abi.encodeWithSignature(
                "exitAndRepay(uint256,uint256,uint256,uint256,uint256)",
                s.id, s.collateralReleaseWBTC, s.debtReduction, budget, s.netWBTCNeeded));
            (uint256 finalCollateral, uint256 finalDebt) = _position(s.id);
            _checkLtv(finalCollateral, finalDebt, s.desiredFinalLtv);
        }
        IFXMintWithdrawManager(WITHDRAW_MANAGER).releaseFunds(block.timestamp - 1, p.shares);
        uint256 released = IFXMintManagerVault(VAULT).redeemFromRequest(p.shares, p.user, p.user);
        emit WithdrawRequestFinalized(p.user, p.shares, released);
        delete _pendingRequest;
    }

    /// @notice Dust-share migration: reuse native cooldown and scheduled debt recovery.
    /// @dev Only the registered vault execution path can reach this function. Each
    ///      call makes at most one fxMINT operation. No independent request ledger.
    function unwindEmptyVault() external {
        _onlyVaultDelegatecall();
        if (IERC20(VAULT).totalSupply() >= 2_000_000) revert InvalidAmount();
        (uint128 requested, uint128 unlockAt) = IFxSPNavForManager(FXSP).redeemRequests(VAULT);
        if (requested != 0) {
            if (block.timestamp < unlockAt) revert PendingNotMature(unlockAt);
            _executeOne(FXSP_SUPPLY_FUSE, abi.encodeWithSignature("finalizeExit((address,uint256,uint256,uint256))", FXSP, requested, uint256(0), uint256(0)));
        }
        (uint256 shares,) = _requestExistingFxsp(0, true);
        if (shares != 0) return;
        uint256 usdc = IERC20(USDC).balanceOf(VAULT);
        if (usdc != 0) _executeOne(OMNI_SWAP_FUSE, swapData(USDC, FXUSD, usdc));
        uint256 id = _registeredPositionId();
        if (id != 0) {
            (uint256 collateral, uint256 debt) = _position(id);
            uint256 budget = _repayBudget(debt);
            uint256 available = IERC20(FXUSD).balanceOf(VAULT);
            if (available < budget) {
                // Prefer existing idle WBTC to selling collateral. Preserve the native lock.
                uint256 price = _exchangePrice();
                uint256 sell = Math.min(IERC20(WBTC).balanceOf(VAULT), _recoverySaleAmount(budget - available, price));
                if (sell != 0) {
                    _executeOne(OMNI_SWAP_FUSE, swapData(WBTC, FXUSD, sell));
                    available = IERC20(FXUSD).balanceOf(VAULT);
                }
                if (available < budget) {
                    if (!_repayAvailableScheduledFxUSD(id, debt, available)) {
                        // Bound recovery collateral to the live target, with rounding headroom.
                        uint256 target = _liveTarget();
                        uint256 remainingUsd = Math.mulDiv(debt, WAD, target - WITHDRAW_ROUNDING_HEADROOM_WAD, Math.Rounding.Up);
                        uint256 remainingRaw = Math.mulDiv(remainingUsd, WAD, price, Math.Rounding.Up);
                        uint256 maxWBTC = collateral > remainingRaw ? Math.mulDiv(
                            collateral - remainingRaw, WAD, IFXMintManagerPoolManager(POOL_MANAGER).getTokenScalingFactor(WBTC)) : 0;
                        _sellCollateralForRemainingDebt(id, budget - available, maxWBTC);
                        (uint256 afterCollateral, uint256 afterDebt) = _position(id);
                        _checkLtv(afterCollateral, afterDebt, target);
                    }
                    return;
                }
            }
            _executeOne(FXMINT_ACTION_FUSE, abi.encodeWithSignature(
                "exitAndRepayFull(uint256,uint256,uint256)", id, budget, uint256(0)));
        }
        uint256 residual = IERC20(FXUSD).balanceOf(VAULT);
        if (residual != 0) _executeOne(OMNI_SWAP_FUSE, swapData(FXUSD, WBTC, residual));
    }

    function _refreshMarkets() private {
        uint256[] memory markets = new uint256[](4);
        markets[0] = MARKET_ID;
        markets[1] = 17;
        markets[2] = 16;
        markets[3] = 7;
        IFXMintManagerVault(VAULT).updateMarketsBalances(markets);
    }

    function _repayCostBps() private view returns (uint256) {
        (,,,uint256 fee) = _feeRatios();
        if (fee >= FEE_PRECISION) revert InvalidProtocolValue();
        uint256 reserve = IFXMintManagerConfig(VERSION).withdrawSlippageBps();
        if (reserve < MIN_SLIPPAGE_BPS || reserve > MAX_SLIPPAGE_BPS) revert InvalidSlippage(reserve);
        return Math.max(MIN_REPAY_RESERVE_BPS, Math.mulDiv(fee, BPS, FEE_PRECISION, Math.Rounding.Up)) + reserve;
    }

    function _repayBudget(uint256 debtReduction) private view returns (uint256) {
        if (debtReduction == 0) return 0;
        return debtReduction + Math.mulDiv(debtReduction, _repayCostBps(), BPS, Math.Rounding.Up) + RAW_DEBT_BUFFER;
    }

    function _repayFromIdle(uint256 id, uint256 debtReduction, uint256 budget, uint256 beforeDebt)
        private returns (uint256 afterCollateral, uint256 afterDebt)
    {
        uint256 available = IERC20(FXUSD).balanceOf(VAULT);
        if (available < budget) revert InsufficientFxUSDForRepayment(budget, available);
        _executeOne(FXMINT_ACTION_FUSE, abi.encodeWithSignature(
            "repayDebt(uint256,uint256,bool,uint256)", id, debtReduction, debtReduction >= beforeDebt, budget));
        (afterCollateral, afterDebt) = _position(id);
        if (afterDebt > beforeDebt || beforeDebt - afterDebt < debtReduction) revert UnexpectedPositionChange();
    }

    // Reuse the original direct-IPOR scheduled-only recovery if fxSP NAV falls.
    function _repayAvailableScheduledFxUSD(uint256 id, uint256 requestedReduction, uint256 available) private returns (bool repaid) {
        (uint256 collateral, uint256 debt) = _position(id);
        (uint256 minRatio,) = IFXMintManagerPosition(POOL).getDebtRatioRange();
        uint256 minimum = Math.mulDiv(Math.mulDiv(collateral, _exchangePrice(), WAD), minRatio, WAD, Math.Rounding.Up) + RAW_DEBT_BUFFER;
        uint256 repayable = Math.min(Math.min(requestedReduction, Math.mulDiv(available, BPS, BPS + _repayCostBps() + 100)),
            debt > minimum ? debt - minimum : 0);
        if (repayable != 0) {
            _repayFromIdle(id, repayable, available, debt);
            repaid = true;
        }
    }

    function _recoverySaleAmount(uint256 shortfall, uint256 price) private pure returns (uint256) {
        return Math.mulDiv(Math.mulDiv(shortfall, 1e8, price, Math.Rounding.Up), BPS + 300, BPS, Math.Rounding.Up);
    }

    function _sellCollateralForRemainingDebt(uint256 id, uint256 shortfall, uint256 maxWBTC) private {
        uint256 sell = Math.min(_recoverySaleAmount(shortfall, _exchangePrice()), maxWBTC);
        if (sell == 0) revert InsufficientLiquidity(shortfall, 0);
        uint256 beforeWBTC = IERC20(WBTC).balanceOf(VAULT);
        _executeOne(FXMINT_ACTION_FUSE, abi.encodeWithSignature("exit(uint256,uint256,uint256)", id, sell, uint256(0)));
        uint256 received = IERC20(WBTC).balanceOf(VAULT) - beforeWBTC;
        if (received == 0) revert InsufficientLiquidity(sell, 0);
        _executeOne(OMNI_SWAP_FUSE, swapData(WBTC, FXUSD, received));
    }

    /// @dev The existing UniversalTokenSwapperFuse ABI and OmniRouter approval/swap encoding.
    function swapData(address tokenIn, address tokenOut, uint256 amount) public view returns (bytes memory data) {
        data = new bytes(740);
        bytes4 enterSelector = bytes4(keccak256("enter((address,address,uint256,uint256,(address[],bytes[])))"));
        bytes4 approveSelector = IERC20.approve.selector;
        bytes4 swapSelector = bytes4(keccak256("swap(address,address,uint256)"));
        address router = OMNI_ROUTER;
        assembly ("memory-safe") {
            let p := add(data, 32)
            let mask := 0xffffffffffffffffffffffffffffffffffffffff
            tokenIn := and(tokenIn, mask)
            tokenOut := and(tokenOut, mask)
            router := and(router, mask)
            mstore(p, enterSelector)
            mstore(add(p, 4), 32)
            mstore(add(p, 36), tokenIn)
            mstore(add(p, 68), tokenOut)
            mstore(add(p, 100), amount)
            mstore(add(p, 132), 0)
            mstore(add(p, 164), 160)
            mstore(add(p, 196), 64)
            mstore(add(p, 228), 160)
            mstore(add(p, 260), 2)
            mstore(add(p, 292), tokenIn)
            mstore(add(p, 324), router)
            mstore(add(p, 356), 2)
            mstore(add(p, 388), 64)
            mstore(add(p, 420), 192)
            mstore(add(p, 452), 68)
            mstore(add(p, 484), approveSelector)
            mstore(add(p, 488), router)
            mstore(add(p, 520), amount)
            mstore(add(p, 580), 100)
            mstore(add(p, 612), swapSelector)
            mstore(add(p, 616), tokenIn)
            mstore(add(p, 648), tokenOut)
            mstore(add(p, 680), amount)
        }
    }

    function _precheckIntermediateDebtRatio(uint256 collateralUsd, uint256 debt, uint256 reduction) private view {
        (uint256 minRatio, ) = IFXMintManagerPosition(POOL).getDebtRatioRange();
        uint256 projectedDebt = reduction >= debt ? 0 : debt - reduction;
        uint256 intermediate = Math.mulDiv(projectedDebt, WAD, collateralUsd);
        if (intermediate < minRatio) revert ProtocolDebtRatioNotReachable(intermediate, minRatio);
    }

    function _remainingRawCollateral(uint256 amountWBTC, uint256 totalRaw) private view returns (uint256) {
        uint256 scale = IFXMintManagerPoolManager(POOL_MANAGER).getTokenScalingFactor(WBTC);
        if (scale == 0) revert InvalidProtocolValue();
        uint256 requestedRaw = Math.mulDiv(amountWBTC, scale, WAD, Math.Rounding.Up);
        if (requestedRaw >= totalRaw) return 0;
        return totalRaw - requestedRaw;
    }

    function _ltvAfter(uint256 rawCollateral, uint256 debt, uint256 price, uint256 amountWBTC, uint256 debtReduction)
        private view returns (uint256)
    {
        uint256 remaining = _remainingRawCollateral(amountWBTC, rawCollateral);
        uint256 remainingDebt = debtReduction >= debt ? 0 : debt - debtReduction;
        return _ltv(remaining, remainingDebt, price);
    }

    function _ltv(uint256 rawCollateral, uint256 debt, uint256 price) private pure returns (uint256) {
        if (debt == 0) return 0;
        return _ltvUsd(Math.mulDiv(rawCollateral, price, WAD), debt);
    }

    function _ltvUsd(uint256 collateralUsd, uint256 debt) private pure returns (uint256) {
        if (debt == 0) return 0;
        if (collateralUsd == 0) return type(uint256).max;
        return Math.mulDiv(debt, WAD, collateralUsd, Math.Rounding.Up);
    }

    function _exchangePrice() private view returns (uint256 price) {
        price = IFXMintManagerOracle(IFXMintManagerPosition(POOL).priceOracle()).getExchangePrice();
        if (price == 0) revert InvalidPrice();
    }

    function _feeRatios() private view returns (uint256 supplyFee, uint256 withdrawFee, uint256 borrowFee, uint256 repayFee) {
        return IFXMintManagerPoolFees(IFXMintManagerPosition(POOL).configuration()).getPoolFeeRatio(POOL, VAULT);
    }

    function _registeredPositionId() private view returns (uint256) {
        if (address(this) == VAULT) return FXMintPositionStorage.get();
        return abi.decode(IFXMintManagerVault(VAULT).read(POSITION_REGISTRY,
            abi.encodeWithSelector(IFXMintManagerPositionRegistry.positionId.selector)).data, (uint256));
    }

    function _positionId() private view returns (uint256 id) {
        id = _registeredPositionId();
        if (id == 0 || IFXMintManagerPosition(POOL).ownerOf(id) != VAULT) revert InvalidPosition(id);
    }

    function _position(uint256 id) private view returns (uint256 collateral, uint256 debt) {
        return IFXMintManagerPosition(POOL).getPosition(id);
    }

    function _liveTarget() private view returns (uint256 target) {
        target = IFXMintManagerConfig(VERSION).targetLtvWad();
        _validateTarget(target);
    }

    function _validateTarget(uint256 target) private view returns (uint256 minRatio) {
        uint256 maxRatio;
        (minRatio, maxRatio) = IFXMintManagerPosition(POOL).getDebtRatioRange();
        if (target <= REFILL_TRIGGER_GAP || target - REFILL_FINISH_GAP <= minRatio ||
            target > maxRatio || target >= WAD) {
            revert InvalidTarget(target);
        }
    }

    function _onlyOwnerImplementation() private view {
        if (address(this) != VERSION) revert IncorrectExecutionContext();
        if (msg.sender != OWNER) revert OnlyOwner();
    }

    function _onlyVaultDelegatecall() private view {
        if (address(this) != VAULT || address(this) == VERSION) revert IncorrectExecutionContext();
    }

    function _executeTokenAmount(address fuse, bytes4 selector, address token, uint256 amount) private {
        _executeOne(fuse, abi.encodeWithSelector(selector, token, amount));
    }

    function _executeOne(address fuse, bytes memory callData) private {
        // Original direct-IPOR compact single-action ABI encoder.
        bytes4 selector = address(this) == VAULT ? IFXMintManagerVault.executeInternal.selector : IFXMintManagerVault.execute.selector;
        if (VAULT.code.length == 0) revert InvalidProtocolValue();
        uint256 length = callData.length;
        bytes memory payload = new bytes(196 + ((length + 31) & ~uint256(31)));
        assembly ("memory-safe") {
            let p := add(payload, 32)
            mstore(p, selector)
            mstore(add(p, 4), 32)
            mstore(add(p, 36), 1)
            mstore(add(p, 68), 32)
            mstore(add(p, 100), and(fuse, 0xffffffffffffffffffffffffffffffffffffffff))
            mstore(add(p, 132), 64)
            mstore(add(p, 164), length)
            mcopy(add(p, 196), add(callData, 32), length)
        }
        (bool ok, bytes memory reason) = VAULT.call(payload);
        if (!ok) revert FuseExecutionFailed(reason);
    }
}
