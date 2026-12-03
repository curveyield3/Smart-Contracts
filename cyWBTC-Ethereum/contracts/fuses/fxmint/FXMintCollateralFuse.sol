// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IFuseCommon} from "../IFuseCommon.sol";
import {FXMintPositionStorage} from "./FXMintBalanceFuse.sol";
import {PlasmaVaultLib} from "../../libraries/PlasmaVaultLib.sol";

interface IFXMintCollateralManager {
    function operate(address pool, uint256 positionId, int256 collateralDelta, int256 debtDelta, bool useStable)
        external returns (uint256 positionIdOut);
}
interface IFXMintCollateralPool {
    function ownerOf(uint256 positionId) external view returns (address);
    function collateralToken() external view returns (address);
    function poolManager() external view returns (address);
    function getPosition(uint256 positionId) external view returns (uint256 collateral, uint256 debt);
}
interface IFXMintRiskManager {
    function validateCollateralExit(uint256 positionId) external view;
}
interface IFXMintFullCloseFxUSD {
    function fxUSD() external view returns (address);
}

/// @notice fxMINT position execution; the LTV manager owns the risk policy.
/// @dev Delegatecalled from IPOR PlasmaVault. NFT creation records the ID in vault storage.
contract FXMintCollateralFuse is IFuseCommon {
    using SafeERC20 for IERC20;

    uint256 public immutable MARKET_ID;
    address public immutable VERSION;
    address public immutable MANAGER;
    address public immutable POOL;
    address public immutable WBTC;
    address public immutable VAULT;

    uint256 private constant INITIAL_WBTC = 1; // one satoshi
    uint256 private constant INITIAL_FXUSD = 1e11; // 0.0000001 fxUSD

    error InvalidAddress();
    error InvalidAmount();
    error IncorrectPositionOwner(uint256 positionId);
    error InsufficientReceived(uint256 actual, uint256 minimum);
    error IncorrectExecutionContext();
    error RiskManagerNotConfigured();
    error ActivePositionCannotBeReplaced(uint256 positionId);
    error OnlyRegisteredRiskManager();
    error ExcessiveRepayment(uint256 actual, uint256 maximum);
    error ResidualDebt(uint256 debt);
    error ResidualCollateral(uint256 rawCollateral);

    event FXMintPositionOpened(address indexed fuse, uint256 indexed positionId, uint256 suppliedWBTC, uint256 borrowedFxUSD);
    event FXMintCollateralAdded(address indexed fuse, uint256 indexed positionId, uint256 suppliedWBTC);
    event FXMintCollateralRemoved(address indexed fuse, uint256 indexed positionId, uint256 receivedWBTC);
    event FXMintPositionClosed(address indexed fuse, uint256 indexed positionId, uint256 returnedWBTC, uint256 spentFXUSD);

    constructor(address pool_, address manager_, address wbtc_, address vault_) {
        if (pool_ == address(0) || manager_ == address(0) || wbtc_ == address(0) ||
            vault_ == address(0)) revert InvalidAddress();
        if (IFXMintCollateralPool(pool_).poolManager() != manager_ ||
            IFXMintCollateralPool(pool_).collateralToken() != wbtc_) revert InvalidAddress();
        MARKET_ID = 49;
        VERSION = address(this);
        MANAGER = manager_;
        POOL = pool_;
        WBTC = wbtc_;
        VAULT = vault_;
    }

    function openNewPosition() external returns (uint256 actualPositionId) {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        uint256 old = FXMintPositionStorage.get();
        if (old != 0) {
            address oldOwner;
            try IFXMintCollateralPool(POOL).ownerOf(old) returns (address observedOwner) {
                oldOwner = observedOwner;
            } catch {}
            if (oldOwner == VAULT) {
                (uint256 collateral, uint256 debt) = IFXMintCollateralPool(POOL).getPosition(old);
                if (collateral != 0 || debt != 0) revert ActivePositionCannotBeReplaced(old);
            }
        }
        if (IERC20(WBTC).balanceOf(address(this)) < INITIAL_WBTC) revert InvalidAmount();
        IERC20(WBTC).forceApprove(MANAGER, INITIAL_WBTC);
        actualPositionId = IFXMintCollateralManager(MANAGER).operate(
            POOL, 0, int256(INITIAL_WBTC), int256(INITIAL_FXUSD), false
        );
        IERC20(WBTC).forceApprove(MANAGER, 0);
        _onlyOwned(actualPositionId);
        FXMintPositionStorage.set(actualPositionId);
        emit FXMintPositionOpened(VERSION, actualPositionId, INITIAL_WBTC, INITIAL_FXUSD);
    }

    function enter(uint256 positionId, uint256 amountWBTC) external {
        _supply(positionId, amountWBTC, 0);
    }

    /// @notice Supply and borrow atomically: a dust NFT cannot accept a large
    /// collateral-only increase below the native minimum debt ratio.
    function enterAndBorrow(uint256 positionId, uint256 amountWBTC, uint256 amountFxUSD) external {
        if (msg.sender != VAULT) revert OnlyRegisteredRiskManager();
        if (amountFxUSD == 0 || amountFxUSD > uint256(type(int256).max)) revert InvalidAmount();
        _supply(positionId, amountWBTC, int256(amountFxUSD));
        IFXMintRiskManager(_riskManager()).validateCollateralExit(positionId);
    }

    function _supply(uint256 positionId, uint256 amountWBTC, int256 debtDelta) private {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        _onlyOwned(positionId);
        if (amountWBTC == 0 || amountWBTC > uint256(type(int256).max)) revert InvalidAmount();
        if (IERC20(WBTC).balanceOf(address(this)) < amountWBTC) revert InvalidAmount();
        IERC20(WBTC).forceApprove(MANAGER, amountWBTC);
        IFXMintCollateralManager(MANAGER).operate(POOL, positionId, int256(amountWBTC), debtDelta, false);
        IERC20(WBTC).forceApprove(MANAGER, 0);
        emit FXMintCollateralAdded(VERSION, positionId, amountWBTC);
    }

    function exit(uint256 positionId, uint256 amountWBTC, uint256 minReceived) external returns (uint256 received) {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        _onlyOwned(positionId);
        if (amountWBTC == 0 || amountWBTC > uint256(type(int256).max)) revert InvalidAmount();
        uint256 beforeBalance = IERC20(WBTC).balanceOf(address(this));
        IFXMintCollateralManager(MANAGER).operate(POOL, positionId, -int256(amountWBTC), 0, false);
        IFXMintRiskManager(_riskManager()).validateCollateralExit(positionId);
        received = IERC20(WBTC).balanceOf(address(this)) - beforeBalance;
        if (received < minReceived) revert InsufficientReceived(received, minReceived);
        emit FXMintCollateralRemoved(VERSION, positionId, received);
    }

    /// @notice Entire NFT close in exactly ONE fxMINT PoolManager.operate.
    /// @dev The live f(x) configuration uses a tx-long transient lock and
    ///      refuses debt=0 with nonzero collateral (ErrorDebtRatioTooSmall).
    ///      Public scheduled fulfillment MUST repay and withdraw together.
    ///      Only the configured LTV manager implementation can invoke it.
    function exitAndRepayFull(
        uint256 positionId, uint256 maxSpentFXUSD, uint256 minReceivedWBTC
    ) external returns (uint256 received, uint256 spent) {
        if (address(this) != VAULT) revert IncorrectExecutionContext();
        if (msg.sender != _riskManager())
            revert OnlyRegisteredRiskManager();
        _onlyOwned(positionId);
        address stable = IFXMintFullCloseFxUSD(POOL).fxUSD();
        uint256 beforeWBTC = IERC20(WBTC).balanceOf(address(this));
        uint256 beforeFXUSD = IERC20(stable).balanceOf(address(this));
        // Both type(int256).min values are documented protocol sentinels:
        // withdraw MAX collateral and repay MAX debt in one operate/lock.
        IFXMintCollateralManager(MANAGER).operate(
            POOL, positionId, type(int256).min, type(int256).min, false
        );
        received = IERC20(WBTC).balanceOf(address(this)) - beforeWBTC;
        spent = beforeFXUSD - IERC20(stable).balanceOf(address(this));
        if (received < minReceivedWBTC) revert InsufficientReceived(received, minReceivedWBTC);
        if (spent > maxSpentFXUSD) revert ExcessiveRepayment(spent, maxSpentFXUSD);
        (uint256 afterCollateral, uint256 afterDebt) = IFXMintCollateralPool(POOL).getPosition(positionId);
        if (afterDebt != 0) revert ResidualDebt(afterDebt);
        if (afterCollateral != 0) revert ResidualCollateral(afterCollateral);
        if (FXMintPositionStorage.get() == positionId) FXMintPositionStorage.set(0);
        emit FXMintPositionClosed(VERSION, positionId, received, spent);
    }

    /// @dev Reuse the native IPOR instant-withdraw configuration. The cyWBTC
    ///      configuration registers the LTV manager as its first liquidity fuse.
    function _riskManager() private view returns (address) {
        address[] memory fuses = PlasmaVaultLib.getInstantWithdrawalFuses();
        if (fuses.length == 0) revert RiskManagerNotConfigured();
        return fuses[0];
    }

    function _onlyOwned(uint256 positionId) private view {
        if (positionId == 0 || IFXMintCollateralPool(POOL).ownerOf(positionId) != address(this)) {
            revert IncorrectPositionOwner(positionId);
        }
    }

}
