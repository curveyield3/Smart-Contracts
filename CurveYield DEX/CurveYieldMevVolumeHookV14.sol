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

/**
 * This contract is a fork of Balancer's MevCaptureHook combined with CurveYield volume and oracle logic.
 * Balancer's gracious use of open-source GPL licensing allows CurveYield to use it for the good of all.
 */

import { Math } from "@openzeppelin/contracts/utils/math/Math.sol";

import {
    IBalancerContractRegistry
} from "@balancer-labs/v3-interfaces/contracts/standalone-utils/IBalancerContractRegistry.sol";
import { IMevCaptureHook } from "@balancer-labs/v3-interfaces/contracts/pool-hooks/IMevCaptureHook.sol";
import { ISenderGuard } from "@balancer-labs/v3-interfaces/contracts/vault/ISenderGuard.sol";
import { IVault } from "@balancer-labs/v3-interfaces/contracts/vault/IVault.sol";
import {
    AddLiquidityKind,
    AfterSwapParams,
    HookFlags,
    SwapKind,
    LiquidityManagement,
    MAX_FEE_PERCENTAGE,
    PoolSwapParams,
    RemoveLiquidityKind,
    TokenConfig
} from "@balancer-labs/v3-interfaces/contracts/vault/VaultTypes.sol";

import { IHooks } from "@balancer-labs/v3-interfaces/contracts/vault/IHooks.sol";
import { VaultGuard } from "@balancer-labs/v3-vault/contracts/VaultGuard.sol";
import { SingletonAuthentication } from "@balancer-labs/v3-vault/contracts/SingletonAuthentication.sol";
import { TransientStorageHelpers, AddressToUintMappingSlot } from "@balancer-labs/v3-solidity-utils/contracts/helpers/TransientStorageHelpers.sol";
import { CurveYieldHookInfrastructure } from "./CurveYieldHookInfrastructure.sol";
import { CurveYieldVolumeFeeController } from "./CurveYieldVolumeFeeController.sol";
import { CurveYieldHookConstants, InvalidCombinedFeeCap } from "./CurveYieldHookTypes.sol";

contract CurveYieldMevVolumeHookV14 is IHooks, VaultGuard, SingletonAuthentication, IMevCaptureHook {
    using TransientStorageHelpers for AddressToUintMappingSlot;

    CurveYieldHookInfrastructure public immutable infrastructure;
    CurveYieldVolumeFeeController public immutable volumeFeeController;
    IBalancerContractRegistry private immutable _balancerContractRegistry;
    AddressToUintMappingSlot private immutable _activeVolumeFee = AddressToUintMappingSlot.wrap(
        TransientStorageHelpers.calculateSlot("CurveYieldMevVolumeHook", "activeVolumeFee")
    );

    mapping(address pool => bool disabled) public volumeDisabled;
    event VolumeDisabledSet(address indexed pool, bool disabled);

    uint256 public globalCombinedFeeCap;
    mapping(address pool => uint256 capPlusOne) private _poolCombinedFeeCap;
    event GlobalCombinedFeeCapSet(uint256 previousCap, uint256 newCap);
    event PoolCombinedFeeCapSet(address indexed pool, bool enabled, uint256 cap);

    uint256 private constant _MEV_MAX_FEE_PERCENTAGE = MAX_FEE_PERCENTAGE;

    bool internal _mevTaxEnabled;
    uint256 internal _defaultMevTaxThreshold;
    uint256 internal _defaultMevTaxMultiplier;
    uint256 internal _maxMevSwapFeePercentage;

    mapping(address sender => bool exempt) internal _isMevTaxExemptSender;
    mapping(address pool => uint256 threshold) internal _poolMevTaxThresholds;
    mapping(address pool => uint256 multiplier) internal _poolMevTaxMultipliers;

    modifier withMevTaxEnabledPool(address pool) {
        if (_vault.getHooksConfig(pool).hooksContract != address(this)) {
            revert MevCaptureHookNotRegisteredInPool(pool);
        }
        _;
    }

    constructor(
        IVault vault,
        IBalancerContractRegistry registry,
        CurveYieldHookInfrastructure infrastructure_,
        CurveYieldVolumeFeeController volumeFeeController_,
        uint256 defaultMevTaxMultiplier,
        uint256 defaultMevTaxThreshold,
        uint256 combinedFeeCap
    ) VaultGuard(vault) SingletonAuthentication(vault) {
        infrastructure = infrastructure_;
        volumeFeeController = volumeFeeController_;
        _balancerContractRegistry = registry;
        _setGlobalCombinedFeeCap(combinedFeeCap);
        _setMevTaxEnabled(true);
        _setDefaultMevTaxMultiplier(defaultMevTaxMultiplier);
        _setDefaultMevTaxThreshold(defaultMevTaxThreshold);
        _setMaxMevSwapFeePercentage(_MEV_MAX_FEE_PERCENTAGE);
    }

    function onRegister(address, address pool, TokenConfig[] calldata, LiquidityManagement calldata)
        external override onlyVault returns (bool)
    {
        _poolMevTaxMultipliers[pool] = _defaultMevTaxMultiplier;
        _poolMevTaxThresholds[pool] = _defaultMevTaxThreshold;
        return true;
    }

    function getHookFlags() external pure override returns (HookFlags memory flags) {
        flags.enableHookAdjustedAmounts = true;
        flags.shouldCallComputeDynamicSwapFee = true;
        flags.shouldCallBeforeSwap = true;
        flags.shouldCallAfterSwap = true;
        flags.shouldCallBeforeAddLiquidity = true;
        flags.shouldCallAfterAddLiquidity = true;
        flags.shouldCallAfterRemoveLiquidity = true;
    }

    function setVolumeDisabled(address pool, bool disabled) external {
        _ensureAuthenticatedByRole(address(this), getVault().getPoolRoleAccounts(pool).poolCreator);
        volumeDisabled[pool] = disabled;
        emit VolumeDisabledSet(pool, disabled);
    }

    function onBeforeSwap(PoolSwapParams calldata params, address pool) external override onlyVault returns (bool) {
        if (volumeDisabled[pool]) return true;
        uint256 index = params.kind == SwapKind.EXACT_IN ? params.indexIn : params.indexOut;
        // The immutable volume controller returns a surcharge bounded by its uint64 configuration.
        unchecked {
            _activeVolumeFee.tSet(pool, 1 + volumeFeeController.recordSwapAndGetSurcharge(
                pool, params.amountGivenScaled18, index, params.balancesScaled18
            ));
        }
        return true;
    }

    function onComputeDynamicSwapFeePercentage(PoolSwapParams calldata params, address pool, uint256 staticFee)
        external view override returns (bool, uint256)
    {
        uint256 mevFee = _mevTaxEnabled && !_isExemptRouterSender(params.router)
            ? _calculateSwapFeePercentage(pool, staticFee) : staticFee;
        if (volumeDisabled[pool]) return (true, mevFee);
        uint256 active = msg.sender == address(_vault) ? _activeVolumeFee.tGet(pool) : 0;
        uint256 surcharge;
        if (active == 0) {
            surcharge = volumeFeeController.previewVolumeSurcharge(pool, params.amountGivenScaled18,
                params.kind == SwapKind.EXACT_IN ? params.indexIn : params.indexOut, params.balancesScaled18);
        } else {
            unchecked { surcharge = active - 1; }
        }
        return (true, Math.max(staticFee, Math.min(mevFee + surcharge, effectiveCombinedFeeCap(pool))));
    }

    function onAfterSwap(AfterSwapParams calldata params) external override onlyVault returns (bool, uint256) {
        if (_activeVolumeFee.tGet(params.pool) != 0) _activeVolumeFee.tSet(params.pool, 0);
        return (true, infrastructure.afterSwap(params));
    }

    function onBeforeAddLiquidity(address, address pool, AddLiquidityKind kind, uint256[] calldata,
        uint256, uint256[] calldata, bytes calldata) external view override onlyVault returns (bool)
    {
        return !_mevTaxEnabled || kind == AddLiquidityKind.PROPORTIONAL || _getPriorityGasPrice() <= _poolMevTaxThresholds[pool];
    }

    function onAfterAddLiquidity(address, address pool, AddLiquidityKind kind, uint256[] calldata,
        uint256[] calldata amountsInRaw, uint256, uint256[] calldata, bytes calldata)
        external override onlyVault returns (bool, uint256[] memory)
    {
        return (true, infrastructure.afterAddLiquidity(pool, kind, amountsInRaw));
    }

    function onAfterRemoveLiquidity(address, address pool, RemoveLiquidityKind kind, uint256,
        uint256[] calldata, uint256[] calldata amountsOutRaw, uint256[] calldata, bytes calldata)
        external override onlyVault returns (bool, uint256[] memory)
    {
        return (true, infrastructure.afterRemoveLiquidity(pool, kind, amountsOutRaw));
    }

    function onBeforeInitialize(uint256[] calldata, bytes calldata) external pure override returns (bool) {
        return false;
    }

    function onAfterInitialize(uint256[] calldata, uint256, bytes calldata) external pure override returns (bool) {
        return false;
    }

    function onBeforeRemoveLiquidity(address, address, RemoveLiquidityKind, uint256,
        uint256[] calldata, uint256[] calldata, bytes calldata) external pure override returns (bool)
    {
        return false;
    }

    function setGlobalCombinedFeeCap(uint256 cap) external authenticate {
        _setGlobalCombinedFeeCap(cap);
    }

    function _setGlobalCombinedFeeCap(uint256 cap) private {
        if (cap > CurveYieldHookConstants.IMMUTABLE_COMBINED_FEE_HARD_MAX) revert InvalidCombinedFeeCap(cap);
        emit GlobalCombinedFeeCapSet(globalCombinedFeeCap, cap);
        globalCombinedFeeCap = cap;
    }

    function setPoolCombinedFeeCap(address pool, bool enabled, uint256 cap)
        external authenticate withMevTaxEnabledPool(pool)
    {
        if (enabled && cap > CurveYieldHookConstants.IMMUTABLE_COMBINED_FEE_HARD_MAX) revert InvalidCombinedFeeCap(cap);
        unchecked { _poolCombinedFeeCap[pool] = enabled ? cap + 1 : 0; }
        emit PoolCombinedFeeCapSet(pool, enabled, cap);
    }

    function effectiveCombinedFeeCap(address pool) public view returns (uint256) {
        uint256 cap = _poolCombinedFeeCap[pool];
        unchecked { return cap == 0 ? globalCombinedFeeCap : cap - 1; }
    }

    function getBalancerContractRegistry()
        external
        view
        override
        returns (IBalancerContractRegistry)
    {
        return _balancerContractRegistry;
    }

    function isMevTaxEnabled() external view returns (bool) {
        return _mevTaxEnabled;
    }

    function disableMevTax() external authenticate {
        _setMevTaxEnabled(false);
    }

    function enableMevTax() external authenticate {
        _setMevTaxEnabled(true);
    }

    function getMaxMevSwapFeePercentage() external view returns (uint256) {
        return _maxMevSwapFeePercentage;
    }

    function setMaxMevSwapFeePercentage(
        uint256 maxMevSwapFeePercentage
    ) external authenticate {
        _setMaxMevSwapFeePercentage(maxMevSwapFeePercentage);
    }

    function getDefaultMevTaxMultiplier() external view returns (uint256) {
        return _defaultMevTaxMultiplier;
    }

    function setDefaultMevTaxMultiplier(
        uint256 newDefaultMevTaxMultiplier
    ) external authenticate {
        _setDefaultMevTaxMultiplier(newDefaultMevTaxMultiplier);
    }

    function getPoolMevTaxMultiplier(
        address pool
    ) external view withMevTaxEnabledPool(pool) returns (uint256) {
        return _poolMevTaxMultipliers[pool];
    }

    function setPoolMevTaxMultiplier(
        address pool,
        uint256 newPoolMevTaxMultiplier
    ) external withMevTaxEnabledPool(pool) onlySwapFeeManagerOrGovernance(pool) {
        _poolMevTaxMultipliers[pool] = newPoolMevTaxMultiplier;
        emit PoolMevTaxMultiplierSet(pool, newPoolMevTaxMultiplier);
    }

    function getDefaultMevTaxThreshold() external view returns (uint256) {
        return _defaultMevTaxThreshold;
    }

    function setDefaultMevTaxThreshold(
        uint256 newDefaultMevTaxThreshold
    ) external authenticate {
        _setDefaultMevTaxThreshold(newDefaultMevTaxThreshold);
    }

    function getPoolMevTaxThreshold(
        address pool
    ) external view withMevTaxEnabledPool(pool) returns (uint256) {
        return _poolMevTaxThresholds[pool];
    }

    function setPoolMevTaxThreshold(
        address pool,
        uint256 newPoolMevTaxThreshold
    ) external withMevTaxEnabledPool(pool) onlySwapFeeManagerOrGovernance(pool) {
        _poolMevTaxThresholds[pool] = newPoolMevTaxThreshold;
        emit PoolMevTaxThresholdSet(pool, newPoolMevTaxThreshold);
    }

    function isMevTaxExemptSender(address sender) external view returns (bool) {
        return _isMevTaxExemptSender[sender];
    }

    function addMevTaxExemptSenders(address[] calldata senders) external authenticate {
        _setMevTaxExemptSenders(senders, true);
    }

    function removeMevTaxExemptSenders(address[] calldata senders) external authenticate {
        _setMevTaxExemptSenders(senders, false);
    }

    function _setMevTaxExemptSenders(address[] calldata senders, bool exempt) private {
        for (uint256 i; i < senders.length; ++i) {
            address sender = senders[i];
            if (_isMevTaxExemptSender[sender] == exempt) {
                if (exempt) revert MevTaxExemptSenderAlreadyAdded(sender);
                revert SenderNotRegisteredAsMevTaxExempt(sender);
            }
            _isMevTaxExemptSender[sender] = exempt;
            if (exempt) emit MevTaxExemptSenderAdded(sender);
            else emit MevTaxExemptSenderRemoved(sender);
        }
    }

    function _calculateSwapFeePercentage(
        address pool,
        uint256 staticSwapFeePercentage
    ) internal view returns (uint256) {
        uint256 threshold = _poolMevTaxThresholds[pool];
        uint256 priorityGasPrice = _getPriorityGasPrice();
        uint256 maxMevSwapFeePercentage = _maxMevSwapFeePercentage;

        if (
            priorityGasPrice <= threshold ||
            maxMevSwapFeePercentage <= staticSwapFeePercentage
        ) {
            return staticSwapFeePercentage;
        }

        unchecked {
            return Math.min(
                staticSwapFeePercentage + Math.saturatingMul(priorityGasPrice - threshold, _poolMevTaxMultipliers[pool]) / 1e18,
                maxMevSwapFeePercentage
            );
        }
    }

    function _isExemptRouterSender(address router) private view returns (bool) {
        if (!_balancerContractRegistry.isTrustedRouter(router)) return false;
        return _isMevTaxExemptSender[ISenderGuard(router).getSender()];
    }

    function _setMevTaxEnabled(bool value) private {
        _mevTaxEnabled = value;
        emit MevTaxEnabledSet(value);
    }

    function _setMaxMevSwapFeePercentage(uint256 maxMevSwapFeePercentage) internal {
        if (maxMevSwapFeePercentage > _MEV_MAX_FEE_PERCENTAGE) {
            revert MevSwapFeePercentageAboveMax(
                maxMevSwapFeePercentage,
                _MEV_MAX_FEE_PERCENTAGE
            );
        }
        _maxMevSwapFeePercentage = maxMevSwapFeePercentage;
        emit MaxMevSwapFeePercentageSet(maxMevSwapFeePercentage);
    }

    function _setDefaultMevTaxMultiplier(uint256 newDefaultMevTaxMultiplier) private {
        _defaultMevTaxMultiplier = newDefaultMevTaxMultiplier;
        emit DefaultMevTaxMultiplierSet(newDefaultMevTaxMultiplier);
    }

    function _setDefaultMevTaxThreshold(uint256 newDefaultMevTaxThreshold) private {
        _defaultMevTaxThreshold = newDefaultMevTaxThreshold;
        emit DefaultMevTaxThresholdSet(newDefaultMevTaxThreshold);
    }

    function _getPriorityGasPrice() internal view returns (uint256) {
        return tx.gasprice - block.basefee;
    }

}
