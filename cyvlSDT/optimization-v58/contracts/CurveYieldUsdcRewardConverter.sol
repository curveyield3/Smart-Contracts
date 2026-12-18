// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IConverterOmni {
    function swap(address tokenIn, address tokenOut, uint256 amountIn) external;
}

interface IConverterDeposit {
    function asset() external view returns (address);
    function deposit(uint256 assets, address receiver) external;
}

/// @notice A custom step spends its approved input and returns the output to its caller.
interface IConverterAdapter {
    function convert(address tokenIn, uint256 amountIn, address tokenOut) external;
}

/// @notice Convert caller-funded USDC using an owner-approved sequence of steps.
contract CurveYieldUsdcRewardConverter is Ownable2Step, ReentrancyGuard {
    using SafeERC20 for IERC20;

    address private constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    uint256 private constant MAX_STEPS = 8;
    uint256 private constant MAX_USDC_REFUND_DUST = 1; // one millionth of a USDC
    IConverterOmni public immutable omniSwapper;

    enum Kind { Omni, Deposit, Adapter }
    struct Step { Kind kind; address target; address output; }
    mapping(address => Step[]) private routes;
    mapping(address => mapping(address => uint256)) private depositUses;

    error InvalidRoute();
    error InvalidConversion();
    event RouteSet(address indexed outputToken, Step[] steps);
    event UsdcConverted(address indexed caller, address indexed outputToken, uint256 amountIn, uint256 amountOut);

    constructor(address initialOwner, address omni) Ownable(initialOwner) {
        if (omni.code.length == 0) revert InvalidRoute();
        omniSwapper = IConverterOmni(omni);
    }

    function route(address outputToken) external view returns (Step[] memory) {
        return routes[outputToken];
    }

    /// @notice Empty steps disable a route. Deposit supports both vaults and Frax-style custodians.
    /// @dev Omni uses the immutable swapper. Custom adapters get only the current step's allowance.
    function setRoute(address outputToken, Step[] calldata steps) external onlyOwner nonReentrant {
        if (outputToken == address(0) || outputToken == USDC || steps.length > MAX_STEPS
            || (steps.length != 0 && steps[steps.length - 1].output != outputToken))
            revert InvalidRoute();

        Step[] storage old = routes[outputToken];
        address input = USDC;
        for (uint256 i; i < old.length; ++i) {
            Step storage step = old[i];
            if (step.kind == Kind.Deposit && --depositUses[input][step.target] == 0)
                IERC20(input).forceApprove(step.target, 0);
            input = step.output;
        }
        delete routes[outputToken];

        input = USDC;
        for (uint256 i; i < steps.length; ++i) {
            Step calldata step = steps[i];
            if (step.output == input || step.output == USDC || step.output.code.length == 0)
                revert InvalidRoute();
            if (step.kind == Kind.Omni) {
                address omni = address(omniSwapper);
                if (step.target != address(0)) revert InvalidRoute();
                if (IERC20(input).allowance(address(this), omni) == 0)
                    IERC20(input).forceApprove(omni, type(uint256).max);
            } else {
                if (step.target == address(this) || step.target == address(omniSwapper)
                    || step.target.code.length == 0) revert InvalidRoute();
                if (step.kind == Kind.Deposit) {
                    if (IConverterDeposit(step.target).asset() != input) revert InvalidRoute();
                    if (depositUses[input][step.target]++ == 0)
                        IERC20(input).forceApprove(step.target, type(uint256).max);
                } else if (depositUses[input][step.target] != 0) {
                    revert InvalidRoute();
                }
            }
            routes[outputToken].push(step);
            input = step.output;
        }
        emit RouteSet(outputToken, steps);
    }

    /// @notice Pull exactly amount USDC, then send the measured final output to msg.sender.
    function convertUSDC(uint256 amount, address outputToken) external nonReentrant returns (uint256 amountOut) {
        Step[] storage steps = routes[outputToken];
        if (amount == 0 || steps.length == 0) revert InvalidConversion();
        IERC20 input = IERC20(USDC);
        uint256 beforePull = input.balanceOf(address(this));
        input.safeTransferFrom(msg.sender, address(this), amount);
        if (input.balanceOf(address(this)) - beforePull != amount) revert InvalidConversion();

        amountOut = amount;
        for (uint256 i; i < steps.length; ++i) {
            Step storage step = steps[i];
            IERC20 output = IERC20(step.output);
            uint256 beforeIn = input.balanceOf(address(this));
            // Final vault deposits mint directly to the caller, avoiding an extra share transfer.
            address receiver = i + 1 == steps.length && step.kind == Kind.Deposit ? msg.sender : address(this);
            uint256 beforeOut = output.balanceOf(receiver);
            if (step.kind == Kind.Omni) {
                omniSwapper.swap(address(input), step.output, amountOut);
            } else if (step.kind == Kind.Deposit) {
                IConverterDeposit(step.target).deposit(amountOut, receiver);
            } else {
                if (depositUses[address(input)][step.target] != 0) revert InvalidRoute();
                input.forceApprove(step.target, amountOut);
                IConverterAdapter(step.target).convert(address(input), amountOut, step.output);
                input.forceApprove(step.target, 0);
            }
            uint256 expectedIn = beforeIn - amountOut;
            uint256 actualIn = input.balanceOf(address(this));
            if (actualIn != expectedIn) {
                if (address(input) != USDC || actualIn < expectedIn
                    || actualIn - expectedIn > MAX_USDC_REFUND_DUST) revert InvalidConversion();
                input.safeTransfer(msg.sender, actualIn - expectedIn);
            }
            amountOut = output.balanceOf(receiver) - beforeOut;
            if (amountOut == 0) revert InvalidConversion();
            input = output;
        }
        if (steps[steps.length - 1].kind != Kind.Deposit) {
            uint256 beforeReceiver = input.balanceOf(msg.sender);
            input.safeTransfer(msg.sender, amountOut);
            amountOut = input.balanceOf(msg.sender) - beforeReceiver;
            if (amountOut == 0) revert InvalidConversion();
        }
        emit UsdcConverted(msg.sender, outputToken, amount, amountOut);
    }
}
