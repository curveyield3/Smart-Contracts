// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {Sidecar} from "src/Sidecar.sol";

interface IYearnV2 {
    function token() external view returns (address);
    function decimals() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function pricePerShare() external view returns (uint256);
    function maxAvailableShares() external view returns (uint256);
    function deposit(uint256 amount, address recipient) external returns (uint256);
    function withdraw(uint256 shares, address recipient, uint256 maxLoss) external returns (uint256);
}

interface ICurveRouterNG {
    function exchange(
        address[11] calldata route,
        uint256[5][5] calldata swapParams,
        uint256 amount,
        uint256 minOut,
        address[5] calldata pools,
        address receiver
    ) external payable returns (uint256);
}

/// @notice Standalone Yearn V2 sidecar. StakeDAO's original Sidecar is unchanged.
/// @dev Only LP appreciation is converted. Principal is nominal; losses are not socialized here.
contract YearnSidecar is Sidecar {
    using SafeERC20 for IERC20;

    IYearnV2 public immutable YEARN;
    IERC20 private immutable LP;
    uint256 private immutable UNIT;
    address public immutable TREASURY;
    ICurveRouterNG public constant ROUTER =
        ICurveRouterNG(0x16C6521Dff6baB339122a0FE25a9116693265353);

    uint256 public principal;
    uint256 public protocolFeeBps;
    uint256 public minCrvPerLP;
    bytes private swapRoute;

    error OnlyAllowed();
    error InvalidFee();
    error InvalidMinimum();
    error InsufficientCRV();

    event ProtocolFeeSet(uint256 feeBps);
    event MinimumRateSet(uint256 minCrvPerLP);

    modifier onlyAllowed() {
        require(PROTOCOL_CONTROLLER.allowed(address(this), msg.sender, msg.sig), OnlyAllowed());
        _;
    }

    constructor(
        address accountant,
        address controller,
        address yearnVault,
        address treasury,
        uint256 feeBps,
        uint256 minimumRate,
        address[11] memory route,
        uint256[5][5] memory swapParams,
        address[5] memory pools
    ) Sidecar(bytes4(keccak256("CURVE")), accountant, controller) {
        require(treasury != address(0), ZeroAddress());
        require(feeBps <= 10_000, InvalidFee());
        require(minimumRate != 0, InvalidMinimum());
        YEARN = IYearnV2(yearnVault);
        LP = IERC20(YEARN.token());
        UNIT = 10 ** YEARN.decimals();
        TREASURY = treasury;
        protocolFeeBps = feeBps;
        minCrvPerLP = minimumRate;
        swapRoute = abi.encode(route, swapParams, pools);
        _initialize();
    }

    function asset() public view override returns (IERC20) {
        return LP;
    }

    // Yearn produces no extra reward tokens for this sidecar.
    function rewardReceiver() public pure override returns (address) {
        return address(0);
    }

    function getRewardTokens() public pure override returns (address[] memory) {
        return new address[](0);
    }

    function claimExtraRewards() external pure {}

    function setProtocolFee(uint256 feeBps) external onlyAllowed {
        require(feeBps <= 10_000, InvalidFee());
        protocolFeeBps = feeBps;
        emit ProtocolFeeSet(feeBps);
    }

    function setMinimumRate(uint256 minimumRate) external onlyAllowed {
        require(minimumRate != 0, InvalidMinimum());
        minCrvPerLP = minimumRate;
        emit MinimumRateSet(minimumRate);
    }

    function _initialize() internal override {
        LP.forceApprove(address(YEARN), type(uint256).max);
        LP.forceApprove(address(ROUTER), type(uint256).max);
    }

    function _deposit(uint256 amount) internal override {
        YEARN.deposit(amount, address(this));
        principal += amount;
    }

    function _withdraw(uint256 amount, address receiver) internal override {
        uint256 remaining = principal - amount;
        uint256 idle = LP.balanceOf(address(this));
        uint256 shares = YEARN.balanceOf(address(this));

        if (remaining == 0) {
            // On complete exit, leave no withdrawable Yearn profit behind.
            if (shares != 0) {
                YEARN.withdraw(shares, address(this), 0);
                require(YEARN.balanceOf(address(this)) == 0);
            }
        } else if (amount > idle) {
            uint256 needed = Math.mulDiv(amount - idle, UNIT, YEARN.pricePerShare(), Math.Rounding.Ceil);
            YEARN.withdraw(Math.min(needed, shares), address(this), 0);
        }

        principal = remaining;
        LP.safeTransfer(receiver, amount);
    }

    function _stakedValue() internal view returns (uint256) {
        return Math.mulDiv(YEARN.balanceOf(address(this)), YEARN.pricePerShare(), UNIT);
    }

    function balanceOf() public view override returns (uint256) {
        return Math.min(principal, _stakedValue() + LP.balanceOf(address(this)));
    }

    // Existing CurveStrategy calls this non-view selector before Accountant checkpoints.
    function getPendingRewards() public override onlyStrategy returns (uint256) {
        _collect();
        return REWARD_TOKEN.balanceOf(address(this));
    }

    function _claim() internal override returns (uint256 rewardTokenAmount) {
        _collect();
        rewardTokenAmount = REWARD_TOKEN.balanceOf(address(this));
        if (rewardTokenAmount != 0) {
            REWARD_TOKEN.safeTransfer(ACCOUNTANT, rewardTokenAmount);
        }
    }

    function _collect() internal {
        uint256 target = principal;
        uint256 idle = LP.balanceOf(address(this));
        uint256 shares = YEARN.balanceOf(address(this));
        uint256 pps = YEARN.pricePerShare();
        uint256 value = Math.mulDiv(shares, pps, UNIT);
        if (value + idle <= target) return;

        if (value != 0) {
            uint256 keep = target > idle
                ? Math.mulDiv(target - idle, UNIT, pps, Math.Rounding.Ceil)
                : 0;
            if (shares > keep) {
                uint256 redeem = Math.min(shares - keep, YEARN.maxAvailableShares());
                if (Math.mulDiv(redeem, pps, UNIT) != 0) {
                    YEARN.withdraw(redeem, address(this), 0);
                    idle = LP.balanceOf(address(this));
                    value = _stakedValue();
                }
            }
        }

        if (idle == 0 || value + idle <= target) return;
        uint256 profit = Math.min(idle, value + idle - target);
        uint256 minimum = Math.mulDiv(profit, minCrvPerLP, UNIT);
        if (minimum == 0) return;

        (address[11] memory route, uint256[5][5] memory params, address[5] memory pools) =
            abi.decode(swapRoute, (address[11], uint256[5][5], address[5]));

        uint256 beforeCRV = REWARD_TOKEN.balanceOf(address(this));
        ROUTER.exchange(route, params, profit, minimum, pools, address(this));
        uint256 received = REWARD_TOKEN.balanceOf(address(this)) - beforeCRV;
        require(received >= minimum, InsufficientCRV());

        uint256 fee = Math.mulDiv(received, protocolFeeBps, 10_000);
        if (fee != 0) REWARD_TOKEN.safeTransfer(TREASURY, fee);
    }
}
