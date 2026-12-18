// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.28;

import {IBalanceProvider} from "src/interfaces/IBalanceProvider.sol";
import {OnlyBoostAllocator} from "src/integrations/fxn/OnlyBoostAllocator.sol";

interface IFXNLockerAllocationLimit {
    function allocatorLockerLimit(address gauge) external view returns (uint256);
    function LOCKER() external view returns (address);
    function CONTROLLER() external view returns (address);
}

/// @notice Keeps the proven OnlyBoost routing and caps only vault admissions into the native locker.
contract FXNReserveAllocator is OnlyBoostAllocator {
    IFXNLockerAllocationLimit public immutable MERCHANT;
    error LockerCapacityExceeded();
    error InvalidMerchant();

    constructor(
        address locker,
        address gateway,
        address controller,
        address sidecarFactory,
        address boostProvider,
        address sidecarBoostHolder,
        bytes4 protocolId,
        address gaugeController,
        IFXNLockerAllocationLimit merchant
    ) OnlyBoostAllocator(locker, gateway, controller, sidecarFactory, boostProvider, sidecarBoostHolder, protocolId, gaugeController) {
        if (address(merchant).code.length == 0 || merchant.LOCKER() != locker || merchant.CONTROLLER() != controller)
            revert InvalidMerchant();
        MERCHANT = merchant;
    }

    function getDepositAllocation(address asset, address gauge, uint256 amount)
        public view override returns (Allocation memory alloc) {
        alloc = super.getDepositAllocation(asset, gauge, amount);
        if (amount == 0) return alloc;
        uint256 allowed = MERCHANT.allocatorLockerLimit(gauge);
        if (allowed == type(uint256).max) return alloc;
        uint256 current = IBalanceProvider(gauge).balanceOf(LOCKER);
        _capLocker(alloc, allowed > current ? allowed - current : 0);
    }

    function getRebalancedAllocation(address asset, address gauge, uint256 totalBalance)
        public view override returns (Allocation memory alloc) {
        // The base no-sidecar rebalance fallback calls the virtual deposit method. Here the
        // input is existing managed LP, so bypass the deposit headroom treatment on that branch.
        alloc = SIDECAR_FACTORY.getSidecar(gauge) == address(0)
            ? super.getDepositAllocation(asset, gauge, totalBalance)
            : super.getRebalancedAllocation(asset, gauge, totalBalance);
        _capLocker(alloc, MERCHANT.allocatorLockerLimit(gauge));
    }

    function _capLocker(Allocation memory alloc, uint256 allowed) private view {
        // The parent uses [locker] without a sidecar and [sidecar, locker] otherwise.
        uint256 i = alloc.targets.length - 1;
        uint256 planned = alloc.amounts[i];
        if (planned <= allowed) return;
        // Do not silently override an explicit locker-only routing choice.
        if (i == 0 || lockerOnly[alloc.gauge]) revert LockerCapacityExceeded();
        alloc.amounts[i] = allowed;
        alloc.amounts[0] += planned - allowed;
    }
}
