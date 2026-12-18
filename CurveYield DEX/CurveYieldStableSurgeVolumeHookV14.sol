// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.24;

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
 * Documentation: https://docs.curveyield.com
 * dApp: https://curveyield.online
 * GitHub: https://github.com/curveyield
 *
 * Decentralized links may have limited or delayed availability during periods of high network activity:
 * https://curveyield.eth.limo
 * https://curveyield.dao
 *
 * Note: curveyield.dao may require a Brave Browser or an Unstoppable Domains browser plugin to use.
 */

import { Math } from "@openzeppelin/contracts/utils/math/Math.sol";
import { IVault } from "@balancer-labs/v3-interfaces/contracts/vault/IVault.sol";
import { HookFlags, AfterSwapParams, PoolSwapParams, SwapKind, AddLiquidityKind, RemoveLiquidityKind, TokenConfig, LiquidityManagement } from "@balancer-labs/v3-interfaces/contracts/vault/VaultTypes.sol";
import { TransientStorageHelpers, AddressToUintMappingSlot } from "@balancer-labs/v3-solidity-utils/contracts/helpers/TransientStorageHelpers.sol";
import { CurveYieldHookInfrastructure } from "./CurveYieldHookInfrastructure.sol";
import { SafeCast } from "@openzeppelin/contracts/utils/math/SafeCast.sol";
import { ISurgeHookCommon } from "@balancer-labs/v3-interfaces/contracts/pool-hooks/ISurgeHookCommon.sol";
import { IHooks } from "@balancer-labs/v3-interfaces/contracts/vault/IHooks.sol";
import { SingletonAuthentication } from "@balancer-labs/v3-vault/contracts/SingletonAuthentication.sol";
import { FixedPoint } from "@balancer-labs/v3-solidity-utils/contracts/math/FixedPoint.sol";
import { Version } from "@balancer-labs/v3-solidity-utils/contracts/helpers/Version.sol";
import { VaultGuard } from "@balancer-labs/v3-vault/contracts/VaultGuard.sol";
import { BaseHooks } from "@balancer-labs/v3-vault/contracts/BaseHooks.sol";
import { ScalingHelpers } from "@balancer-labs/v3-solidity-utils/contracts/helpers/ScalingHelpers.sol";
import { StablePool } from "@balancer-labs/v3-pool-stable/contracts/StablePool.sol";
import { StableSurgeMedianMath } from "@balancer-labs/v3-pool-hooks/contracts/utils/StableSurgeMedianMath.sol";
import { CurveYieldVolumeFeeController } from "./CurveYieldVolumeFeeController.sol";
import { CurveYieldHookConstants, InvalidCombinedFeeCap } from "./CurveYieldHookTypes.sol";

// Derived from the pinned Balancer GPL-3.0-or-later surge implementation.
// Only the inherited liquidity callback mutability changes in this local base.
abstract contract CurveYieldSurgeHookCommon is ISurgeHookCommon, BaseHooks, VaultGuard, SingletonAuthentication, Version {
    using FixedPoint for uint256;
    using SafeCast for *;

    // The default threshold, above which surging will occur.
    uint256 private immutable _defaultMaxSurgeFeePercentage;

    // The default threshold, above which surging will occur.
    uint256 private immutable _defaultSurgeThresholdPercentage;

    // Store the current threshold and max fee for each pool.
    mapping(address pool => SurgeFeeData data) internal _surgeFeePoolData;

    modifier withValidPercentage(uint256 percentageValue) {
        _ensureValidPercentage(percentageValue);
        _;
    }

    constructor(
        IVault vault,
        uint256 defaultMaxSurgeFeePercentage,
        uint256 defaultSurgeThresholdPercentage,
        string memory version
    ) SingletonAuthentication(vault) VaultGuard(vault) Version(version) {
        _ensureValidPercentage(defaultMaxSurgeFeePercentage);
        _ensureValidPercentage(defaultSurgeThresholdPercentage);

        _defaultMaxSurgeFeePercentage = defaultMaxSurgeFeePercentage;
        _defaultSurgeThresholdPercentage = defaultSurgeThresholdPercentage;
    }

    /***************************************************************************
                              Functions to Implement
    ***************************************************************************/

    function _isSurgingSwap(
        PoolSwapParams calldata params,
        address pool,
        uint256 staticSwapFeePercentage,
        SurgeFeeData memory surgeFeeData
    ) internal view virtual returns (bool isSurging, uint256 newTotalImbalance);

    function _isSurgingUnbalancedLiquidity(
        address pool,
        uint256[] memory oldBalancesScaled18,
        uint256[] memory balancesScaled18
    ) internal view virtual returns (bool isSurging);

    /***************************************************************************
                                IHooks Functions
    ***************************************************************************/

    /// @inheritdoc IHooks
    function getHookFlags() public pure virtual override returns (HookFlags memory hookFlags) {
        hookFlags.shouldCallComputeDynamicSwapFee = true;
        hookFlags.shouldCallAfterAddLiquidity = true;
        hookFlags.shouldCallAfterRemoveLiquidity = true;
    }

    /// @inheritdoc IHooks
    function onRegister(
        address,
        address pool,
        TokenConfig[] memory,
        LiquidityManagement calldata
    ) public virtual override onlyVault returns (bool) {
        // Initially set the max pool surge percentage to the default (can be changed by the pool swapFeeManager
        // in the future).
        _setMaxSurgeFeePercentage(pool, _defaultMaxSurgeFeePercentage);

        // Initially set the pool threshold to the default (can be changed by the pool swapFeeManager in the future).
        _setSurgeThresholdPercentage(pool, _defaultSurgeThresholdPercentage);

        return true;
    }

    /// @inheritdoc IHooks
    function onComputeDynamicSwapFeePercentage(
        PoolSwapParams calldata params,
        address pool,
        uint256 staticSwapFeePercentage
    ) public view virtual override returns (bool, uint256) {
        return (true, computeSwapSurgeFeePercentage(params, pool, staticSwapFeePercentage));
    }

    /// @inheritdoc IHooks
    function onAfterAddLiquidity(
        address,
        address pool,
        AddLiquidityKind kind,
        uint256[] memory amountsInScaled18,
        uint256[] memory amountsInRaw,
        uint256,
        uint256[] memory balancesScaled18,
        bytes memory
    ) public virtual override returns (bool success, uint256[] memory hookAdjustedAmountsInRaw) {
        // Proportional add is always fine.
        if (kind == AddLiquidityKind.PROPORTIONAL) {
            return (true, amountsInRaw);
        }

        // Note that these are approximations of the old balances. They aren't adjusted for the aggregate protocol fee,
        // which is processed exclusively in the Vault. The magnitude of the difference is negligible for surge checks.
        uint256[] memory oldBalancesScaled18 = new uint256[](balancesScaled18.length);
        for (uint256 i = 0; i < balancesScaled18.length; ++i) {
            oldBalancesScaled18[i] = balancesScaled18[i] - amountsInScaled18[i];
        }

        bool isSurging = _isSurgingUnbalancedLiquidity(pool, oldBalancesScaled18, balancesScaled18);

        // If we're not surging, it's fine to proceed; otherwise halt execution by returning false.
        return (isSurging == false, amountsInRaw);
    }

    /// @inheritdoc IHooks
    function onAfterRemoveLiquidity(
        address,
        address pool,
        RemoveLiquidityKind kind,
        uint256,
        uint256[] memory amountsOutScaled18,
        uint256[] memory amountsOutRaw,
        uint256[] memory balancesScaled18,
        bytes memory
    ) public virtual override returns (bool success, uint256[] memory hookAdjustedAmountsOutRaw) {
        // Proportional remove is always fine.
        if (kind == RemoveLiquidityKind.PROPORTIONAL) {
            return (true, amountsOutRaw);
        }

        // Note that these are approximations of the old balances. They aren't adjusted for the aggregate protocol fee,
        // which is processed exclusively in the Vault. The magnitude of the difference is negligible for surge checks.
        uint256[] memory oldBalancesScaled18 = new uint256[](balancesScaled18.length);
        for (uint256 i = 0; i < balancesScaled18.length; ++i) {
            oldBalancesScaled18[i] = balancesScaled18[i] + amountsOutScaled18[i];
        }

        bool isSurging = _isSurgingUnbalancedLiquidity(pool, oldBalancesScaled18, balancesScaled18);

        // If we're not surging, it's fine to proceed; otherwise halt execution by returning false.
        return (isSurging == false, amountsOutRaw);
    }

    /***************************************************************************
                            Surge Hook Functions
    ***************************************************************************/

    /// @inheritdoc ISurgeHookCommon
    function computeSwapSurgeFeePercentage(
        PoolSwapParams calldata params,
        address pool,
        uint256 staticSwapFeePercentage
    ) public view returns (uint256 surgeFeePercentage) {
        SurgeFeeData memory surgeFeeData = _surgeFeePoolData[pool];

        (bool isSurging, uint256 newTotalImbalance) = _isSurgingSwap(
            params,
            pool,
            staticSwapFeePercentage,
            surgeFeeData
        );

        // surgeFee = staticFee + (maxFee - staticFee) * (pctImbalance - pctThreshold) / (1 - pctThreshold).
        //
        // As you can see from the formula, if it’s unbalanced exactly at the threshold, the last term is 0,
        // and the fee is just: static + 0 = static fee.
        // As the unbalanced proportion term approaches 1, the fee surge approaches: static + max - static ~= max fee.
        // This formula linearly increases the fee from 0 at the threshold up to the maximum fee.
        // At 35%, the fee would be 1% + (0.95 - 0.01) * ((0.35 - 0.3)/(0.95-0.3)) = 1% + 0.94 * 0.0769 ~ 8.2%.
        // At 50% unbalanced, the fee would be 44%. At 99% unbalanced, the fee would be ~94%, very close to the maximum.
        if (isSurging) {
            surgeFeePercentage =
                staticSwapFeePercentage +
                (surgeFeeData.maxSurgeFeePercentage - staticSwapFeePercentage).mulDown(
                    (newTotalImbalance - surgeFeeData.thresholdPercentage).divDown(
                        uint256(surgeFeeData.thresholdPercentage).complement()
                    )
                );
        } else {
            surgeFeePercentage = staticSwapFeePercentage;
        }
    }

    /// @inheritdoc ISurgeHookCommon
    function isSurgingSwap(
        PoolSwapParams calldata params,
        address pool,
        uint256 staticSwapFeePercentage
    ) external view returns (bool isSurging) {
        SurgeFeeData memory surgeFeeData = _surgeFeePoolData[pool];

        (isSurging, ) = _isSurgingSwap(params, pool, staticSwapFeePercentage, surgeFeeData);
    }

    /***************************************************************************
                          Surge Hook Getters and Setters
    ***************************************************************************/

    /// @inheritdoc ISurgeHookCommon
    function getDefaultMaxSurgeFeePercentage() external view returns (uint256) {
        return _defaultMaxSurgeFeePercentage;
    }

    /// @inheritdoc ISurgeHookCommon
    function getDefaultSurgeThresholdPercentage() external view returns (uint256) {
        return _defaultSurgeThresholdPercentage;
    }

    /// @inheritdoc ISurgeHookCommon
    function getMaxSurgeFeePercentage(address pool) external view returns (uint256) {
        return _surgeFeePoolData[pool].maxSurgeFeePercentage;
    }

    /// @inheritdoc ISurgeHookCommon
    function getSurgeThresholdPercentage(address pool) external view returns (uint256) {
        return _surgeFeePoolData[pool].thresholdPercentage;
    }

    /// @inheritdoc ISurgeHookCommon
    function setMaxSurgeFeePercentage(
        address pool,
        uint256 newMaxSurgeSurgeFeePercentage
    ) external withValidPercentage(newMaxSurgeSurgeFeePercentage) onlySwapFeeManagerOrGovernance(pool) {
        _setMaxSurgeFeePercentage(pool, newMaxSurgeSurgeFeePercentage);
    }

    /// @inheritdoc ISurgeHookCommon
    function setSurgeThresholdPercentage(
        address pool,
        uint256 newSurgeThresholdPercentage
    ) external withValidPercentage(newSurgeThresholdPercentage) onlySwapFeeManagerOrGovernance(pool) {
        _setSurgeThresholdPercentage(pool, newSurgeThresholdPercentage);
    }

    /***************************************************************************
                                  Private Functions
    ***************************************************************************/

    function _isSurging(
        uint64 thresholdPercentage,
        uint256 oldTotalImbalance,
        uint256 newTotalImbalance
    ) internal pure virtual returns (bool isSurging) {
        // If we are balanced, or the balance has improved, do not surge: simply return the regular fee percentage.
        if (newTotalImbalance == 0) {
            return false;
        }

        // Surging if imbalance grows and we're currently above the threshold.
        return (newTotalImbalance > oldTotalImbalance && newTotalImbalance > thresholdPercentage);
    }

    /// @dev Assumes the percentage value and sender have been externally validated.
    function _setMaxSurgeFeePercentage(address pool, uint256 newMaxSurgeFeePercentage) internal {
        // Still use SafeCast out of an abundance of caution.
        _surgeFeePoolData[pool].maxSurgeFeePercentage = newMaxSurgeFeePercentage.toUint64();

        emit MaxSurgeFeePercentageChanged(pool, newMaxSurgeFeePercentage);
    }

    /// @dev Assumes the percentage value and sender have been externally validated.
    function _setSurgeThresholdPercentage(address pool, uint256 newSurgeThresholdPercentage) internal {
        // Still use SafeCast out of an abundance of caution.
        _surgeFeePoolData[pool].thresholdPercentage = newSurgeThresholdPercentage.toUint64();

        emit ThresholdSurgePercentageChanged(pool, newSurgeThresholdPercentage);
    }

    function _ensureValidPercentage(uint256 percentage) private pure {
        if (percentage > FixedPoint.ONE) {
            revert InvalidPercentage();
        }
    }
}

abstract contract CurveYieldStableSurgeBase is CurveYieldSurgeHookCommon {
    /**
     * @notice A new `StableSurgeHook` contract has been registered successfully.
     * @dev If the registration fails the call will revert, so there will be no event.
     * @param pool The pool on which the hook was registered
     * @param factory The factory that registered the pool
     */
    event StableSurgeHookRegistered(address indexed pool, address indexed factory);

    constructor(
        IVault vault,
        uint256 defaultMaxSurgeFeePercentage,
        uint256 defaultSurgeThresholdPercentage,
        string memory version
    ) CurveYieldSurgeHookCommon(vault, defaultMaxSurgeFeePercentage, defaultSurgeThresholdPercentage, version) {
        // solhint-disable-previous-line no-empty-blocks
    }

    /***************************************************************************
                                IHooks Functions
    ***************************************************************************/

    /// @inheritdoc IHooks
    function onRegister(
        address factory,
        address pool,
        TokenConfig[] memory tokenConfig,
        LiquidityManagement calldata liquidityManagement
    ) public override onlyVault returns (bool success) {
        success = super.onRegister(factory, pool, tokenConfig, liquidityManagement);

        emit StableSurgeHookRegistered(pool, factory);
    }

    /***************************************************************************
                                Surge Hook Functions
    ***************************************************************************/

    function _isSurgingSwap(
        PoolSwapParams calldata params,
        address pool,
        uint256 staticSwapFeePercentage,
        SurgeFeeData memory surgeFeeData
    ) internal view override returns (bool isSurging, uint256 newTotalImbalance) {
        // If the max surge fee percentage is less than the static fee percentage, return the static fee percentage.
        // No matter where the imbalance is, the fee can never be smaller than the static fee.
        if (surgeFeeData.maxSurgeFeePercentage < staticSwapFeePercentage) {
            return (false, 0);
        }

        // This is an approximation of the new balances after the swap, without considering fees.
        // In practice it's not 100% accurate because of that, but it's a cost-effective way to estimate the new
        // imbalance without over-complicating the logic. The surge fee is just meant to be a deterrent for large swaps
        // that would cause a big imbalance.
        uint256 amountCalculatedScaled18 = StablePool(pool).onSwap(params);

        uint256[] memory newBalancesScaled18 = new uint256[](params.balancesScaled18.length);
        ScalingHelpers.copyToArray(params.balancesScaled18, newBalancesScaled18);

        if (params.kind == SwapKind.EXACT_IN) {
            newBalancesScaled18[params.indexIn] += params.amountGivenScaled18;
            newBalancesScaled18[params.indexOut] -= amountCalculatedScaled18;
        } else {
            newBalancesScaled18[params.indexIn] += amountCalculatedScaled18;
            newBalancesScaled18[params.indexOut] -= params.amountGivenScaled18;
        }

        uint256 oldTotalImbalance = StableSurgeMedianMath.calculateImbalance(params.balancesScaled18);
        newTotalImbalance = StableSurgeMedianMath.calculateImbalance(newBalancesScaled18);

        isSurging = _isSurging(surgeFeeData.thresholdPercentage, oldTotalImbalance, newTotalImbalance);
    }

    function _isSurgingUnbalancedLiquidity(
        address pool,
        uint256[] memory oldBalancesScaled18,
        uint256[] memory balancesScaled18
    ) internal view override returns (bool isSurging) {
        SurgeFeeData memory surgeFeeData = _surgeFeePoolData[pool];

        uint256 oldTotalImbalance = StableSurgeMedianMath.calculateImbalance(oldBalancesScaled18);
        uint256 newTotalImbalance = StableSurgeMedianMath.calculateImbalance(balancesScaled18);

        isSurging = _isSurging(surgeFeeData.thresholdPercentage, oldTotalImbalance, newTotalImbalance);
    }

    /***************************************************************************
                                  Legacy Functions
    ***************************************************************************/

    /**
     * @notice Computes the surge fee percentage for a given swap.
     * @dev This function is deprecated and `computeSwapSurgeFeePercentage` should be used instead. Since there are
     * solutions already using this function, we should keep it.
     * @param params The parameters of the swap
     * @param pool The pool on which the swap is being performed
     * @param staticSwapFeePercentage The static swap fee percentage
     * @return surgeFeePercentage The surge fee percentage
     */
    function getSurgeFeePercentage(
        PoolSwapParams calldata params,
        address pool,
        uint256 staticSwapFeePercentage
    ) public view returns (uint256 surgeFeePercentage) {
        return computeSwapSurgeFeePercentage(params, pool, staticSwapFeePercentage);
    }
}

/// @notice Native Stable Surge with optional adaptive volume fees.
contract CurveYieldStableSurgeVolumeHookV14 is CurveYieldStableSurgeBase {
    using TransientStorageHelpers for AddressToUintMappingSlot;

    CurveYieldHookInfrastructure public immutable infrastructure;
    CurveYieldVolumeFeeController public immutable volumeFeeController;
    uint256 public immutable combinedFeeCap;
    mapping(address pool => bool disabled) public volumeDisabled;

    event VolumeDisabledSet(address indexed pool, bool disabled);
    AddressToUintMappingSlot private immutable _activeVolumeFee = AddressToUintMappingSlot.wrap(
        TransientStorageHelpers.calculateSlot("CurveYieldStableSurgeVolumeHook", "activeVolumeFee")
    );

    constructor(
        IVault vault, CurveYieldHookInfrastructure infrastructure_, CurveYieldVolumeFeeController volumeController_,
        uint256 maxSurgeFee, uint256 surgeThreshold, uint256 combinedFeeCap_, string memory version
    ) CurveYieldStableSurgeBase(vault, maxSurgeFee, surgeThreshold, version) {
        if (combinedFeeCap_ > CurveYieldHookConstants.IMMUTABLE_COMBINED_FEE_HARD_MAX) revert InvalidCombinedFeeCap(combinedFeeCap_);
        infrastructure = infrastructure_;
        volumeFeeController = volumeController_;
        combinedFeeCap = combinedFeeCap_;
    }

    function getHookFlags() public pure override returns (HookFlags memory flags) {
        flags = super.getHookFlags();
        flags.enableHookAdjustedAmounts = true;
        flags.shouldCallAfterSwap = true;
        flags.shouldCallBeforeSwap = true;
    }

    /// @notice Disable volume pricing and recording for one pool; native surge remains active.
    /// @dev Same pool creator / scoped governance authority as volume configuration.
    function setVolumeDisabled(address pool, bool disabled) external {
        _ensureAuthenticatedByRole(address(this), getVault().getPoolRoleAccounts(pool).poolCreator);
        volumeDisabled[pool] = disabled;
        emit VolumeDisabledSet(pool, disabled);
    }

    function onBeforeSwap(PoolSwapParams calldata params, address pool) public override onlyVault returns (bool) {
        if (volumeDisabled[pool]) return true;
        uint256 index = params.kind == SwapKind.EXACT_IN ? params.indexIn : params.indexOut;
        _activeVolumeFee.tSet(pool, 1 + volumeFeeController.recordSwapAndGetSurcharge(
            pool, params.amountGivenScaled18, index, params.balancesScaled18
        ));
        return true;
    }

    function onComputeDynamicSwapFeePercentage(PoolSwapParams calldata params, address pool, uint256 staticFee)
        public view override returns (bool, uint256)
    {
        uint256 surgeFee = computeSwapSurgeFeePercentage(params, pool, staticFee);
        if (volumeDisabled[pool]) return (true, surgeFee);
        uint256 active = msg.sender == address(_vault) ? _activeVolumeFee.tGet(pool) : 0;
        uint256 surcharge = active == 0
            ? volumeFeeController.previewVolumeSurcharge(pool, params.amountGivenScaled18,
                params.kind == SwapKind.EXACT_IN ? params.indexIn : params.indexOut, params.balancesScaled18)
            : active - 1;
        return (true, Math.max(staticFee, Math.min(surgeFee + surcharge, combinedFeeCap)));
    }

    function onAfterSwap(AfterSwapParams calldata params) public override onlyVault returns (bool, uint256) {
        uint256 adjusted = infrastructure.afterSwap(params);
        if (_activeVolumeFee.tGet(params.pool) != 0) _activeVolumeFee.tSet(params.pool, 0);
        return (true, adjusted);
    }

    function onAfterAddLiquidity(
        address router, address pool, AddLiquidityKind kind, uint256[] memory amountsInScaled18,
        uint256[] memory amountsInRaw, uint256 bptAmountOut, uint256[] memory balancesScaled18,
        bytes memory userData
    ) public override onlyVault returns (bool, uint256[] memory) {
        // Only donations need the native surge guard. All other accepted kinds are proportional;
        // the infrastructure rejects unsupported kinds before collecting fees.
        if (kind == AddLiquidityKind.DONATION) {
            (bool success,) = super.onAfterAddLiquidity(
                router, pool, kind, amountsInScaled18, amountsInRaw, bptAmountOut, balancesScaled18, userData
            );
            if (!success) return (false, amountsInRaw);
        }
        return (true, infrastructure.afterAddLiquidity(pool, kind, amountsInRaw));
    }

    function onAfterRemoveLiquidity(
        address, address pool, RemoveLiquidityKind kind, uint256,
        uint256[] memory, uint256[] memory amountsOutRaw, uint256[] memory, bytes memory
    ) public override onlyVault returns (bool, uint256[] memory) {
        return (true, infrastructure.afterRemoveLiquidity(pool, kind, amountsOutRaw));
    }
}
