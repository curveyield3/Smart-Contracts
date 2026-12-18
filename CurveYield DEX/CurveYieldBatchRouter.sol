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
import { IPermit2 } from "permit2/src/interfaces/IPermit2.sol";
import { IWETH } from "@balancer-labs/v3-interfaces/contracts/solidity-utils/misc/IWETH.sol";
import { IVault } from "@balancer-labs/v3-interfaces/contracts/vault/IVault.sol";
import "@balancer-labs/v3-interfaces/contracts/vault/BatchRouterTypes.sol";
import { EVMCallModeHelpers } from "@balancer-labs/v3-solidity-utils/contracts/helpers/EVMCallModeHelpers.sol";
import { TransientEnumerableSet } from "@balancer-labs/v3-solidity-utils/contracts/openzeppelin/TransientEnumerableSet.sol";
import { TransientStorageHelpers } from "@balancer-labs/v3-solidity-utils/contracts/helpers/TransientStorageHelpers.sol";
import { BatchRouter } from "@balancer-labs/v3-vault/contracts/BatchRouter.sol";
import { CurveYieldHookInfrastructure } from "./CurveYieldHookInfrastructure.sol";

/// @notice Balancer BatchRouter with CurveYield fixed-side taxation per actual regular swap.
/// @dev Derived from upstream BatchRouterHooks at 80fd29ce4eb627139694db7fef5aba355759d303.
/// Only two virtual path loops are overridden. All native settlement, non-swap branches,
/// quote entrypoints and calculated-side swap accounting remain inherited.
contract CurveYieldBatchRouter is BatchRouter {
    using TransientEnumerableSet for TransientEnumerableSet.AddressSet;
    using TransientStorageHelpers for *;

    CurveYieldHookInfrastructure public immutable infrastructure;
    address public immutable mevHook;
    address public immutable surgeHook;

    constructor(IVault vault, IWETH weth, IPermit2 permit2, string memory version,
        CurveYieldHookInfrastructure infrastructure_, address mevHook_, address surgeHook_)
        BatchRouter(vault, weth, permit2, version) {
        infrastructure = infrastructure_;
        mevHook = mevHook_;
        surgeHook = surgeHook_;
        require(infrastructure_.taxRouter() == address(this));
    }

    function _taxFixedSide(address pool, IERC20 token, uint256 amount, bool input) private returns (uint256) {
        address hook = _vault.getHooksConfig(pool).hooksContract;
        if (hook == mevHook || hook == surgeHook) {
            return infrastructure.adjustFixedSwap(pool, token, amount, input);
        }
        return amount;
    }

    function _computePathAmountsOut(
        SwapExactInHookParams calldata params
    ) internal override returns (uint256[] memory pathAmountsOut) {
        pathAmountsOut = new uint256[](params.paths.length);

        if (_isPrepaid) {
            _prepayIfNeededExactIn(params);
        }

        for (uint256 i = 0; i < params.paths.length; ++i) {
            SwapPathExactAmountIn memory path = params.paths[i];

            // These two variables shall be updated at the end of each step to be used as inputs of the next one.
            // The initial values are the given token and amount in for the current path.
            uint256 stepExactAmountIn = path.exactAmountIn;
            IERC20 stepTokenIn = path.tokenIn;

            if (_isPrepaid == false) {
                if (path.steps[0].isBuffer && EVMCallModeHelpers.isStaticCall() == false) {
                    // If first step is a buffer, take the token in advance. We need this to wrap/unwrap.
                    _takeTokenIn(params.sender, stepTokenIn, stepExactAmountIn, params.wethIsEth);
                } else {
                    // Paths may (or may not) share the same token in. To minimize token transfers,
                    // we store the addresses in a set with unique addresses that can be iterated later on.
                    // For example, if all paths share the same token in, the set will end up with only one entry.
                    _currentSwapTokensIn().add(address(stepTokenIn));
                    _currentSwapTokenInAmounts().tAdd(address(stepTokenIn), stepExactAmountIn);
                }
            }

            for (uint256 j = 0; j < path.steps.length; ++j) {
                bool isLastStep = (j == path.steps.length - 1);
                bool isFirstStep = (j == 0);

                // minAmountOut only applies to the last step.
                uint256 minAmountOut = isLastStep ? path.minAmountOut : 0;

                uint256 amountOut;
                SwapPathStep memory step = path.steps[j];

                if (step.isBuffer) {
                    amountOut = _erc4626BufferWrapOrUnwrapExactIn(
                        step.pool,
                        stepTokenIn,
                        step.tokenOut,
                        stepExactAmountIn,
                        minAmountOut,
                        isLastStep
                    );
                } else if (address(stepTokenIn) == step.pool) {
                    amountOut = _removeLiquidityExactIn(
                        params.userData,
                        params.sender,
                        step.pool,
                        stepTokenIn,
                        step.tokenOut,
                        stepExactAmountIn,
                        minAmountOut,
                        isFirstStep,
                        isLastStep
                    );
                } else if (address(step.tokenOut) == step.pool) {
                    amountOut = _addLiquidityExactIn(
                        params.userData,
                        params.sender,
                        step.pool,
                        stepTokenIn,
                        step.tokenOut,
                        stepExactAmountIn,
                        minAmountOut,
                        isLastStep
                    );
                } else {
                    stepExactAmountIn = _taxFixedSide(step.pool, stepTokenIn, stepExactAmountIn, true);
                    amountOut = _swapExactIn(
                        params.userData,
                        step.pool,
                        stepTokenIn,
                        step.tokenOut,
                        stepExactAmountIn,
                        minAmountOut,
                        isLastStep
                    );
                }

                if (isLastStep) {
                    // The amount out for the last step of the path should be recorded for the return value, and the
                    // amount for the token should be sent back to the sender later on.
                    pathAmountsOut[i] = amountOut;
                } else {
                    // Input for the next step is the output of the current step.
                    stepExactAmountIn = amountOut;
                    // The tokenIn for the next step is the tokenOut of the current step.
                    stepTokenIn = step.tokenOut;
                }
            }
        }
    }

    function _computePathAmountsIn(
        SwapExactOutHookParams calldata params
    ) internal override returns (uint256[] memory pathAmountsIn) {
        pathAmountsIn = new uint256[](params.paths.length);

        if (_isPrepaid) {
            _prepayIfNeededExactOut(params);
        }

        for (uint256 i = 0; i < params.paths.length; ++i) {
            SwapPathExactAmountOut memory path = params.paths[i];
            // This variable shall be updated at the end of each step to be used as input of the next one.
            // The first value corresponds to the given amount out for the current path.
            uint256 stepExactAmountOut = path.exactAmountOut;

            // Paths may (or may not) share the same token in. To minimize token transfers, we store the addresses in
            // a set with unique addresses that can be iterated later on.
            //
            // For example, if all paths share the same token in, the set will end up with only one entry.
            // Since the path is 'given out', the output of the operation specified by the last step in each path will
            // be added to calculate the amounts in for each token.
            _currentSwapTokensIn().add(address(path.tokenIn));

            // Backwards iteration: the exact amount out applies to the last step, so we cannot iterate from first to
            // last. The calculated input of step (j) is the exact amount out for step (j - 1).
            for (int256 j = int256(path.steps.length - 1); j >= 0; --j) {
                SwapPathStep memory step = path.steps[uint256(j)];

                bool isLastStep = (j == 0);
                bool isFirstStep = (uint256(j) == path.steps.length - 1);

                if (isFirstStep) {
                    // The first step in the iteration is the last one in the given array of steps, and it
                    // specifies the output token for the step as well as the exact amount out for that token.
                    // Output amounts are stored to send them later on.
                    _updateSwapTokensOut(address(step.tokenOut), stepExactAmountOut);
                }

                // These two variables are set at the beginning of the iteration and are used as inputs for
                // the operation described by the step.
                uint256 stepMaxAmountIn;
                IERC20 stepTokenIn;

                if (isLastStep) {
                    // In backwards order, the last step is the first one in the given path.
                    // The given token in and max amount in apply for this step.
                    stepMaxAmountIn = path.maxAmountIn;
                    stepTokenIn = path.tokenIn;
                } else {
                    // For every other intermediate step, no maximum input applies.
                    // The input token for this step is the output token of the previous given step.
                    // We use uint128 to prevent Vault's internal scaling from overflowing.
                    stepMaxAmountIn = _MAX_AMOUNT;
                    stepTokenIn = path.steps[uint256(j - 1)].tokenOut;
                }

                uint256 amountIn;

                if (step.isBuffer) {
                    amountIn = _erc4626BufferWrapOrUnwrapExactOut(
                        params.sender,
                        params.wethIsEth,
                        step.pool,
                        path.tokenIn,
                        stepTokenIn,
                        stepExactAmountOut,
                        path.maxAmountIn,
                        stepMaxAmountIn,
                        isLastStep
                    );
                } else if (address(stepTokenIn) == step.pool) {
                    amountIn = _removeLiquidityExactOut(
                        params.userData,
                        params.sender,
                        step.pool,
                        stepTokenIn,
                        stepExactAmountOut,
                        stepMaxAmountIn,
                        step.tokenOut,
                        isLastStep
                    );
                } else if (address(step.tokenOut) == step.pool) {
                    amountIn = _addLiquidityExactOut(
                        params.userData,
                        params.sender,
                        step.pool,
                        stepTokenIn,
                        step.tokenOut,
                        stepExactAmountOut,
                        stepMaxAmountIn,
                        isFirstStep,
                        isLastStep
                    );
                } else {
                    // Keep the recorded user output unchanged; gross up the native pool output.
                    stepExactAmountOut = _taxFixedSide(step.pool, step.tokenOut, stepExactAmountOut, false);
                    amountIn = _swapExactOut(
                        params.userData,
                        step.pool,
                        stepTokenIn,
                        step.tokenOut,
                        stepExactAmountOut,
                        stepMaxAmountIn,
                        path.maxAmountIn,
                        isLastStep
                    );
                }

                if (isLastStep) {
                    pathAmountsIn[i] = amountIn;
                } else {
                    stepExactAmountOut = amountIn;
                }
            }
        }
    }
}
