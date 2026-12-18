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

import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { Math } from "@openzeppelin/contracts/utils/math/Math.sol";
import { IVault } from "@balancer-labs/v3-interfaces/contracts/vault/IVault.sol";
import { AfterSwapParams, SwapKind, AddLiquidityKind, RemoveLiquidityKind } from "@balancer-labs/v3-interfaces/contracts/vault/VaultTypes.sol";
import { IWeightedPool } from "@balancer-labs/v3-interfaces/contracts/pool-weighted/IWeightedPool.sol";
import { InvalidTokenCount } from "./CurveYieldHookTypes.sol";
import { PoolObservation } from "./PoolObservation.sol";

/// @notice Universal services for independently implemented Balancer V3 pool hooks.
/// @dev No swap-fee strategy, adaptive volume, MEV or surge calculation lives here.
///      Native pool hooks must forward genuine Vault callbacks and return the adjusted amounts.
contract CurveYieldHookInfrastructure is PoolObservation {
    using SafeERC20 for IERC20;
    uint256 private constant BPS = 10_000;

    address public immutable owner;
    address public immutable taxRouter;
    address public feeRecipient;

    enum BurnArguments { Amount, AccountAmount, AmountAccount }

    struct TokenPolicy {
        uint16 burnBps;
        uint16 transferFeeBps;
        bytes4 burnSelector;
        BurnArguments burnArguments;
        bool burnNeedsAllowance;
    }

    mapping(IERC20 token => TokenPolicy) public tokenPolicy;

    error NotOwner();
    error TaxRouterRequired();
    error InvalidConfiguration();
    error UnauthorizedPoolHook(address pool, address caller);
    error PoolNotInitialized(address pool);
    error UnsupportedLiquidityKind();
    error BurnFailed();

    event TokenPolicySet(IERC20 indexed token, uint16 burnBps, uint16 transferFeeBps,
        bytes4 burnSelector, BurnArguments burnArguments, bool burnNeedsAllowance);
    event FeeRecipientSet(address indexed recipient);
    event FeesCollected(address indexed pool, IERC20 indexed token, uint256 transferFee, uint256 burned);

    constructor(IVault vault, address owner_, address feeRecipient_, address taxRouter_) PoolObservation(vault) {
        if (owner_ == address(0) || taxRouter_ == address(0)) revert InvalidConfiguration();
        taxRouter = taxRouter_;
        owner = owner_;
        _setFeeRecipient(feeRecipient_);
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    function setFeeRecipient(address recipient) external onlyOwner {
        _setFeeRecipient(recipient);
    }

    function _setFeeRecipient(address recipient) private {
        if (recipient == address(0) || recipient == address(_vault) || recipient == address(this)) {
            revert InvalidConfiguration();
        }
        feeRecipient = recipient;
        emit FeeRecipientSet(recipient);
    }

    /// @notice Configure one token transfer fee and burn policy for swaps and liquidity operations in basis points.
    function setTokenPolicy(IERC20 token, TokenPolicy calldata policy) external onlyOwner {
        if (address(token).code.length == 0 ||
            (policy.burnBps != 0 && policy.burnSelector == bytes4(0))) {
            revert InvalidConfiguration();
        }
        _validateRates(policy);
        tokenPolicy[token] = policy;
        emit TokenPolicySet(token, policy.burnBps, policy.transferFeeBps,
            policy.burnSelector, policy.burnArguments, policy.burnNeedsAllowance);
    }

    function _validateRates(TokenPolicy memory token) private pure {
        if (uint256(token.transferFeeBps) + token.burnBps >= BPS) {
            revert InvalidConfiguration();
        }
    }

    /// @dev Balancer's native pool-to-hook binding is authoritative. No approval registry.
    function _requirePoolHook(address pool) private view {
        if (!_vault.isUnlocked() || !_vault.isPoolInitialized(pool) ||
            _vault.getHooksConfig(pool).hooksContract != msg.sender) {
            revert UnauthorizedPoolHook(pool, msg.sender);
        }
    }

    /// @notice Sample actual Vault balances; initialize observation data on first use.
    /// @dev Public checkpoints are allowed, but complete history requires genuine hook forwarding.
    function observe(address pool) public {
        if (!_vault.isPoolInitialized(pool)) revert PoolNotInitialized(pool);
        uint256[] memory balances = _vault.getCurrentLiveBalances(pool);
        if (_observationTokenCounts[pool] == 0) {
            uint256 count = balances.length;
            if (count < 2 || count > 8) revert InvalidTokenCount(count);
            _observationTokenCounts[pool] = uint8(count);
        }
        _observeAt(pool, balances, IERC20(pool).totalSupply(), uint48(block.timestamp));
    }

    /// @notice Read the weighted pool's current native weight; no cached weight or classification.
    function normalizedWeight(address pool, uint256 index) external view returns (uint64) {
        if (!_vault.isPoolInitialized(pool)) revert PoolNotInitialized(pool);
        uint256 weight = IWeightedPool(pool).getNormalizedWeights()[index];
        if (weight > 1e18) revert InvalidConfiguration();
        return uint64(weight);
    }

    function isObservationWarm(address pool) external view returns (bool) {
        return _isObservationWarm(pool);
    }

    function getTimeWeightedBalancesPerBpt(address pool, uint32 secondsAgo) external view returns (uint256[] memory) {
        return _getTimeWeightedBalancesPerBpt(pool, secondsAgo);
    }

    function quoteOracleProtectedBptOut(address pool, uint256[] calldata amounts, uint32 window, uint16 slippageBps)
        external view returns (uint256, uint256) {
        return _quoteOracleProtectedBptOut(pool, amounts, window, slippageBps);
    }

    function quoteOracleProtectedBptOutScaled18(address pool, uint256[] calldata amounts, uint32 window, uint16 slippageBps)
        external view returns (uint256, uint256) {
        return _quoteOracleProtectedBptOutScaled18(pool, amounts, window, slippageBps);
    }

    function quoteOracleProtectedSwapOut(address pool, address tokenIn, address tokenOut, uint256 amount,
        uint32 window, uint16 slippageBps, uint256 swapFeePercentage) external view returns (uint256, uint256) {
        return _quoteOracleProtectedSwapOut(pool, tokenIn, tokenOut, amount, window, slippageBps, swapFeePercentage);
    }

    /// @notice Tax the fixed token for a genuine pool swap executed by the immutable tax router.
    /// @dev The router only invokes this for regular swaps on the two registered CurveYield hook instances.
    function adjustFixedSwap(address pool, IERC20 token, uint256 amount, bool input)
        external returns (uint256) {
        if (msg.sender != taxRouter || !_vault.isUnlocked()) revert TaxRouterRequired();
        return _settleSwapSide(pool, token, amount, input, true);
    }

    /// @notice Collect transfer fees and burns independently for each native pool swap, then observe its balances.
    function afterSwap(AfterSwapParams calldata params) external returns (uint256 adjusted) {
        _requirePoolHook(params.pool);
        bool input = params.kind == SwapKind.EXACT_OUT;
        // Native routers settle only the calculated amount. A taxable fixed side
        // must be processed by the immutable router that settles that side.
        if (params.router != taxRouter) {
            IERC20 fixedToken = input ? params.tokenOut : params.tokenIn;
            TokenPolicy memory fixedPolicy = tokenPolicy[fixedToken];
            if (fixedPolicy.transferFeeBps != 0 || fixedPolicy.burnBps != 0) {
                revert TaxRouterRequired();
            }
        }
        adjusted = _settleSwapSide(params.pool, input ? params.tokenIn : params.tokenOut,
            params.amountCalculatedRaw, input, false);
        observe(params.pool);
    }

    function _settleSwapSide(address pool, IERC20 token, uint256 amount, bool input, bool given)
        private returns (uint256 adjusted) {
        IERC20[] memory tokens = _vault.getPoolTokens(pool);
        bool found;
        for (uint256 i; i < tokens.length; ++i) {
            if (tokens[i] == token) { found = true; break; }
        }
        if (!found) revert InvalidConfiguration();
        return _taxToken(pool, token, amount, input, given);
    }

    function _taxToken(address pool, IERC20 token, uint256 amount, bool input, bool given)
        private returns (uint256 adjusted) {
        TokenPolicy memory policy = tokenPolicy[token];
        uint256 feeBps = policy.transferFeeBps;
        uint256 burnBps = policy.burnBps;
        uint256 combinedBps = feeBps + burnBps;
        uint256 divisor = given ? (input ? BPS + combinedBps : BPS - combinedBps) : BPS;
        uint256 fee = Math.mulDiv(amount, feeBps, divisor);
        uint256 burned = Math.mulDiv(amount, burnBps, divisor);
        _collect(pool, token, fee, burned, policy);
        uint256 total = fee + burned;
        return input == given ? amount - total : amount + total;
    }

    /// @notice Apply the same token transfer tax and burn as swap inputs to proportional liquidity additions; donations remain fee-free.
    function afterAddLiquidity(address pool, AddLiquidityKind kind, uint256[] calldata amounts)
        external returns (uint256[] memory adjusted) {
        _requirePoolHook(pool);
        if (kind == AddLiquidityKind.DONATION) {
            observe(pool);
            return amounts;
        }
        if (kind != AddLiquidityKind.PROPORTIONAL) revert UnsupportedLiquidityKind();
        adjusted = _liquidityFees(pool, amounts, true);
        observe(pool);
    }

    /// @notice Apply the same token transfer tax and burn as swap outputs to proportional liquidity removals.
    function afterRemoveLiquidity(address pool, RemoveLiquidityKind kind, uint256[] calldata amounts)
        external returns (uint256[] memory adjusted) {
        _requirePoolHook(pool);
        if (kind != RemoveLiquidityKind.PROPORTIONAL) revert UnsupportedLiquidityKind();
        adjusted = _liquidityFees(pool, amounts, false);
        // A fully drained pool has no valid balances-per-BPT observation.
        if (IERC20(pool).totalSupply() != 0) observe(pool);
    }

    function _liquidityFees(address pool, uint256[] calldata amounts, bool adding)
        private returns (uint256[] memory adjusted) {
        IERC20[] memory tokens = _vault.getPoolTokens(pool);
        if (tokens.length != amounts.length) revert InvalidConfiguration();
        adjusted = amounts;
        for (uint256 i; i < tokens.length; ++i) {
            adjusted[i] = _taxToken(pool, tokens[i], amounts[i], adding, false);
        }
    }

    function _collect(address pool, IERC20 token, uint256 fee, uint256 burned, TokenPolicy memory policy) private {
        if (fee != 0) _vault.sendTo(token, feeRecipient, fee);
        if (burned != 0) {
            uint256 supplyBefore = token.totalSupply();
            uint256 balanceBefore = token.balanceOf(address(this));
            _vault.sendTo(token, address(this), burned);
            // The infrastructure owns the burn amount; an address argument must refer
            // to this holder, never an arbitrary account. It is also the direct caller.
            bytes memory burnCall;
            if (policy.burnArguments == BurnArguments.Amount) {
                burnCall = abi.encodeWithSelector(policy.burnSelector, burned);
            } else if (policy.burnArguments == BurnArguments.AccountAmount) {
                burnCall = abi.encodeWithSelector(policy.burnSelector, address(this), burned);
            } else {
                burnCall = abi.encodeWithSelector(policy.burnSelector, burned, address(this));
            }
            // ERC20Burnable.burnFrom checks allowance even when holder == caller.
            // Use only the exact amount, then remove any unconsumed allowance.
            if (policy.burnNeedsAllowance) {
                token.forceApprove(address(this), burned);
                if (token.allowance(address(this), address(this)) != burned) revert BurnFailed();
            }
            (bool success,) = address(token).call(burnCall);
            if (!success) revert BurnFailed();
            if (policy.burnNeedsAllowance && token.allowance(address(this), address(this)) != 0) {
                token.forceApprove(address(this), 0);
                if (token.allowance(address(this), address(this)) != 0) revert BurnFailed();
            }
            if (token.totalSupply() != supplyBefore - burned || token.balanceOf(address(this)) != balanceBefore) {
                revert BurnFailed();
            }
        }
        if (fee != 0 || burned != 0) emit FeesCollected(pool, token, fee, burned);
    }
}
