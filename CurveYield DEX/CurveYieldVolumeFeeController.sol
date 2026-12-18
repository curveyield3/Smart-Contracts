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

import { IVault } from "@balancer-labs/v3-interfaces/contracts/vault/IVault.sol";
import { SingletonAuthentication } from "@balancer-labs/v3-vault/contracts/SingletonAuthentication.sol";
import {
    ActivityState, CurveYieldPoolKind, VolumeFeeConfig
} from "./CurveYieldHookTypes.sol";
import { VolumeAdaptiveFee } from "./VolumeAdaptiveFee.sol";

import { IWeightedPool } from "@balancer-labs/v3-interfaces/contracts/pool-weighted/IWeightedPool.sol";
import { IStablePool } from "@balancer-labs/v3-interfaces/contracts/pool-stable/IStablePool.sol";

/// @notice Optional adaptive-volume fee engine for CurveYield Vault pool hooks.
/// @dev No CurveYield hook allowlist: the Vault's pool-to-hook binding is authoritative.
contract CurveYieldVolumeFeeController is SingletonAuthentication {
    mapping(address pool => VolumeFeeConfig config) private _configs;
    mapping(address pool => ActivityState state) private _poolActivityState;

    error UnauthorizedHook(address hook);
    error UnsupportedPoolType(address pool);

    event PoolVolumeFeeConfigSet(
        address indexed pool, uint256 maxVolumeSurcharge, uint8 reactiveness, uint8 halfLifeHours
    );

    constructor(IVault vault) SingletonAuthentication(vault) {}

    /// @notice Pool creator or CurveYield-authorized governance can update all parameters at once.
    /// @dev Zero max surcharge disables the fee without changing activity accounting.
    function setPoolVolumeFeeConfig(
        address pool, uint256 maxVolumeSurcharge, uint8 reactiveness, uint8 halfLifeHours
    ) external {
        VolumeFeeConfig memory config = poolVolumeFeeConfig(pool);
        _ensureAuthenticatedByRole(address(this), getVault().getPoolRoleAccounts(pool).poolCreator);
        VolumeFeeConfig memory nextConfig = _makeConfig(config.kind, maxVolumeSurcharge, reactiveness, halfLifeHours);
        // Preserve the old decay rate for the period before a half-life change.
        if (config.halfLifeHours != halfLifeHours && _poolActivityState[pool].lastUpdated != 0) {
            _poolActivityState[pool] = ActivityState(_nextActivity(pool, config, 0), uint48(block.timestamp));
        }
        _configs[pool] = nextConfig;
        emit PoolVolumeFeeConfigSet(pool, maxVolumeSurcharge, reactiveness, halfLifeHours);
    }

    /// @notice Defaults are available before the first swap; configuration is stored lazily.
    function poolVolumeFeeConfig(address pool) public view returns (VolumeFeeConfig memory config) {
        config = _configs[pool];
        if (config.kind == CurveYieldPoolKind.NONE) {
            CurveYieldPoolKind kind = _classifyPool(pool);
            config = _makeConfig(kind, kind == CurveYieldPoolKind.WEIGHTED ? 0.03e18 : 0.01e18, 20, 8);
        }
    }

    /// @notice Record this swap once and return its adaptive surcharge for the dynamic fee callback.
    /// @dev Native hooks must forward genuine before-swap data and use the returned surcharge once.
    function recordSwapAndGetSurcharge(
        address pool, uint256 amountGivenScaled18, uint256 selectedTokenIndex, uint256[] calldata balancesScaled18
    ) external returns (uint256) {
        if (getVault().getHooksConfig(pool).hooksContract != msg.sender) revert UnauthorizedHook(msg.sender);

        VolumeFeeConfig memory config = _configs[pool];
        if (config.kind == CurveYieldPoolKind.NONE) {
            config = poolVolumeFeeConfig(pool);
            _configs[pool] = config;
        }
        uint128 activity = _nextActivity(pool, config, _turnover(pool, config.kind,
            amountGivenScaled18, selectedTokenIndex, balancesScaled18));
        _poolActivityState[pool] = ActivityState(activity, uint48(block.timestamp));
        return _surcharge(config, activity);
    }

    function currentVolumeSurcharge(address pool) external view returns (uint256) {
        VolumeFeeConfig memory config = poolVolumeFeeConfig(pool);
        return _surcharge(config, _nextActivity(pool, config, 0));
    }

    function previewVolumeSurcharge(
        address pool, uint256 amountGivenScaled18, uint256 selectedTokenIndex, uint256[] calldata balancesScaled18
    ) external view returns (uint256) {
        VolumeFeeConfig memory config = poolVolumeFeeConfig(pool);
        return _surcharge(config, _nextActivity(pool, config, _turnover(pool, config.kind,
            amountGivenScaled18, selectedTokenIndex, balancesScaled18)));
    }

    function getPoolActivityState(address pool) external view returns (uint128 activity, uint48 lastUpdated) {
        ActivityState memory state = _poolActivityState[pool];
        return (state.activity, state.lastUpdated);
    }

    /// @dev A missing weighted interface is not proof that a pool is stable.
    /// Supported native weighted and stable pools expose their own math parameters.
    function _classifyPool(address pool) private view returns (CurveYieldPoolKind) {
        try IWeightedPool(pool).getNormalizedWeights() returns (uint256[] memory weights) {
            if (weights.length != 0) return CurveYieldPoolKind.WEIGHTED;
        } catch {}
        try IStablePool(pool).getAmplificationParameter() returns (uint256 value, bool, uint256 precision) {
            if (value != 0 && precision != 0) return CurveYieldPoolKind.STABLE;
        } catch {}
        revert UnsupportedPoolType(pool);
    }

    function _nextActivity(address pool, VolumeFeeConfig memory config, uint256 turnover)
        private view returns (uint128)
    {
        ActivityState memory state = _poolActivityState[pool];
        return VolumeAdaptiveFee.nextActivity(state.activity, turnover,
            state.lastUpdated == 0 ? 0 : block.timestamp - state.lastUpdated,
            uint256(config.halfLifeHours) * 1 hours);
    }

    function _surcharge(VolumeFeeConfig memory config, uint256 activity) private pure returns (uint256) {
        return VolumeAdaptiveFee.volumeSurcharge(activity, config.threshold, config.maxVolumeSurcharge);
    }

    function _turnover(address pool, CurveYieldPoolKind kind, uint256 amountGivenScaled18,
        uint256 selectedTokenIndex, uint256[] calldata balancesScaled18) private view returns (uint256)
    {
        if (kind == CurveYieldPoolKind.WEIGHTED) {
            uint256 weight = IWeightedPool(pool).getNormalizedWeights()[selectedTokenIndex];
            return VolumeAdaptiveFee.weightedTurnover(amountGivenScaled18, weight, balancesScaled18[selectedTokenIndex]);
        }
        return VolumeAdaptiveFee.stableTurnover(amountGivenScaled18, balancesScaled18);
    }

    function _makeConfig(CurveYieldPoolKind kind, uint256 maximum, uint8 reactiveness, uint8 halfLifeHours)
        private pure returns (VolumeFeeConfig memory)
    {
        // The validated threshold is at most 16e18 (stable, 48h, reactiveness 1), within uint64.
        uint256 threshold = VolumeAdaptiveFee.validatedThreshold(kind, maximum, reactiveness, halfLifeHours);
        return VolumeFeeConfig(uint64(maximum), uint64(threshold), reactiveness, halfLifeHours, kind);
    }
}
