// SPDX-License-Identifier: BUSL-1.1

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
 * dApp: https://curveyield.com & https://curveyield.org
 *
 * Decentralized links may have limited or delayed availability during periods of high network activity:
 * https://curveyield.eth.limo
 * https://curveyield.dao -  may require a Brave Browser or an Unstoppable Domains browser plugin to use
 *
 */

pragma solidity 0.8.28;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

import {Allocator} from "src/Allocator.sol";

import {ISidecar} from "src/interfaces/ISidecar.sol";
import {IAccountant} from "src/interfaces/IAccountant.sol";
import {IBalanceProvider} from "src/interfaces/IBalanceProvider.sol";
import {IProtocolController} from "src/interfaces/IProtocolController.sol";
import {ISidecarFactory} from "src/interfaces/ISidecarFactory.sol";
import {IFxnGauge, IFxnSidecarView, IFxnStakingProxy, IFxnVeProxy, IFxnFeeRegistry} from "src/interfaces/IFxn.sol";

/// @dev Minimal interface for sidecars with reward pool (Convex/Aura)
contract OnlyBoostAllocator is Allocator {
    using Math for uint256;

    /// @notice Gauge-specific configuration when manual weights are enabled.
    struct CustomWeights {
        uint128 lockerWeight;
        bool enabled;
    }

    /// @notice Address of the Boost Delegation contract (e.g., veCRV Boost Delegation V3)
    address public immutable BOOST_PROVIDER;

    /// @notice Address of the Sidecar Boost Holder contract (e.g., Convex Voter Proxy, Aura Voter Proxy)
    address public immutable SIDECAR_BOOST_HOLDER;

    /// @notice Address of the Sidecar Factory contract (e.g., ConvexSidecarFactory, AuraSidecarFactory)
    ISidecarFactory public immutable SIDECAR_FACTORY;

    /// @notice Protocol controller that manages permissions.
    IProtocolController public immutable PROTOCOL_CONTROLLER;

    /// @notice Protocol identifier for fetching accountant
    bytes4 public immutable PROTOCOL_ID;

    /// @notice Address of the Curve gauge controller for gauge weight lookup
    address public immutable GAUGE_CONTROLLER;

    /// @notice Scaling factor for manual weight configuration (1e18 precision).
    uint256 private constant WEIGHT_SCALE = 1e18;

    /// @notice Gauges forced to allocate 100% to the locker (used during migrations).
    mapping(address => bool) public lockerOnly;

    /// @notice Gauge-specific manual allocation overrides.
    mapping(address => CustomWeights) public customWeights;

    /// @notice Emitted when the locker-only override is toggled for a gauge.
    event LockerOnlyUpdated(address indexed gauge, bool lockerOnly);

    /// @notice Emitted when manual weights are set for a gauge.
    event CustomWeightsSet(address indexed gauge, uint256 lockerWeight);

    /// @notice Emitted when manual weights are cleared for a gauge.
    event GaugeWeightsCleared(address indexed gauge);

    /// @notice Error thrown when caller is not authorized through the protocol controller.
    error OnlyAllowed();

    /// @notice Error thrown when attempting to set invalid gauge weights.
    error InvalidGaugeWeights();

    /// @notice Error thrown when provided gauge is invalid for overrides.
    error InvalidGauge();

    error InsufficientManagedAssets(uint256 requested, uint256 managed);

    /// @notice Restricts function access to addresses permissioned via the protocol controller.
    modifier onlyAllowed() {
        require(PROTOCOL_CONTROLLER.allowed(address(this), msg.sender, msg.sig), OnlyAllowed());
        _;
    }

    /// @notice Initializes the OnlyBoostAllocator contract
    /// @param _locker Address of the Stake DAO Liquidity Locker
    /// @param _gateway Address of the gateway contract
    /// @param _protocolController Address of the protocol controller contract
    /// @param _sidecarFactory Address of the Sidecar Factory contract
    /// @param _boostProvider Address of the boost provider contract (also used for veCRV total supply)
    /// @param _sidecarBoostHolder Address of the sidecar boost holder (e.g., Convex/Aura Voter Proxy)
    /// @param _protocolId Protocol identifier for fetching accountant
    /// @param _gaugeController Address of the Curve gauge controller
    constructor(
        address _locker,
        address _gateway,
        address _protocolController,
        address _sidecarFactory,
        address _boostProvider,
        address _sidecarBoostHolder,
        bytes4 _protocolId,
        address _gaugeController
    ) Allocator(_locker, _gateway) {
        PROTOCOL_CONTROLLER = IProtocolController(_protocolController);
        BOOST_PROVIDER = _boostProvider;
        SIDECAR_BOOST_HOLDER = _sidecarBoostHolder;
        SIDECAR_FACTORY = ISidecarFactory(_sidecarFactory);
        PROTOCOL_ID = _protocolId;
        GAUGE_CONTROLLER = _gaugeController;
    }

    /// @notice Enables or disables sidecar allocations for a gauge.
    /// @dev Need to rebalance the allocator to update the allocation targets, else the deposit/withdrawal will fail.
    function setLockerOnly(address gauge, bool value) external onlyAllowed {
        _setLockerOnly(gauge, value);
    }

    function setLockerOnlyBatch(address[] calldata gauges, bool value) external onlyAllowed {
        for (uint256 i; i < gauges.length; i++) {
            _setLockerOnly(gauges[i], value);
        }
    }

    /// @notice Sets manual allocation weights for a gauge, overriding automated boost logic.
    /// @param gauge Gauge address to configure.
    /// @param lockerWeight Relative weight for the locker target expressed on WEIGHT_SCALE (1e18 precision).
    function setGaugeWeights(address gauge, uint256 lockerWeight) external onlyAllowed {
        _setGaugeWeights(gauge, lockerWeight);
    }

    /// @notice Clears manual allocation weights for a gauge.
    /// @param gauge Gauge address to clear.
    function clearGaugeWeights(address gauge) external onlyAllowed {
        delete customWeights[gauge];
        emit GaugeWeightsCleared(gauge);
    }

    //////////////////////////////////////////////////////
    // --- DEPOSIT ALLOCATION
    //////////////////////////////////////////////////////

    /// @inheritdoc Allocator
    function getDepositAllocation(address asset, address gauge, uint256 amount)
        public
        view
        virtual
        override
        returns (Allocation memory alloc)
    {
        // 1. Resolve the sidecar for the gauge.
        address sidecar = SIDECAR_FACTORY.getSidecar(gauge);

        if (sidecar == address(0)) {
            return super.getDepositAllocation(asset, gauge, amount);
        }

        // 3. Prepare targets and amounts containers.
        alloc.asset = asset;
        alloc.gauge = gauge;
        alloc.targets = _targets(sidecar);
        alloc.amounts = _pair(0, 0);

        if (lockerOnly[gauge]) {
            alloc.amounts[1] = amount;
            return alloc;
        }

        // 4a. If manual override is active, allocate according to manual locker share.
        CustomWeights memory customConfig = customWeights[gauge];
        if (customConfig.enabled) {
            alloc.amounts[1] = amount.mulDiv(customConfig.lockerWeight, WEIGHT_SCALE);
            alloc.amounts[0] = amount - alloc.amounts[1];
            return alloc;
        }

        // 4. Fetch current locker balance.
        uint256 balanceOfLocker = IBalanceProvider(gauge).balanceOf(LOCKER);

        // 5. Get the optimal balance based on Convex balance and veBoost ratio (using cached sidecar).
        uint256 optimalBalanceOfLocker = _getOptimalLockerBalance(gauge, sidecar, balanceOfLocker, balanceOfLocker + ISidecar(sidecar).balanceOf() + amount);

        // 6. Calculate the amount of lps to deposit into the locker.
        alloc.amounts[1] =
            optimalBalanceOfLocker > balanceOfLocker ? Math.min(optimalBalanceOfLocker - balanceOfLocker, amount) : 0;

        // 7. Calculate the amount of lps to deposit into the sidecar.
        alloc.amounts[0] = amount - alloc.amounts[1];
    }

    //////////////////////////////////////////////////////
    // --- WITHDRAWAL ALLOCATION
    //////////////////////////////////////////////////////

    /// @inheritdoc Allocator
    function getWithdrawalAllocation(address asset, address gauge, uint256 amount)
        public
        view
        override
        returns (Allocation memory alloc)
    {
        if (PROTOCOL_CONTROLLER.isShutdown(gauge)) {
            return super.getWithdrawalAllocation(asset, gauge, amount);
        }

        // 1. Resolve the sidecar.
        address sidecar = SIDECAR_FACTORY.getSidecar(gauge);

        // 2. Fallback to base allocator if none.
        if (sidecar == address(0)) {
            return super.getWithdrawalAllocation(asset, gauge, amount);
        }

        // 3. Prepare return struct.
        alloc.asset = asset;
        alloc.gauge = gauge;
        alloc.targets = _targets(sidecar);
        alloc.amounts = _pair(0, 0);

        // 4. Current balances.
        uint256 balanceOfSidecar = ISidecar(sidecar).balanceOf();
        uint256 balanceOfLocker = IBalanceProvider(gauge).balanceOf(LOCKER);

        uint256 totalBalance = balanceOfSidecar + balanceOfLocker;
        require(amount <= totalBalance, InsufficientManagedAssets(amount, totalBalance));

        if (lockerOnly[gauge]) {
            // 6a. Locker-only mode: withdraw entirely from locker unless sidecar still holds funds.
            if (totalBalance <= amount) {
                alloc.amounts[0] = balanceOfSidecar;
                alloc.amounts[1] = balanceOfLocker;
            } else {
                alloc.amounts[0] = Math.min(amount, balanceOfSidecar);
                uint256 remaining = amount - alloc.amounts[0];
                alloc.amounts[1] = Math.min(remaining, balanceOfLocker);
            }
            return alloc;
        }

        // 6b. Apply manual override if enabled: target the configured locker share post-withdrawal.
        CustomWeights memory customConfig = customWeights[gauge];
        if (customConfig.enabled) {
            // 6b.i. If the withdrawal amount empties both targets, return full balances.
            if (totalBalance <= amount) {
                alloc.amounts[0] = balanceOfSidecar;
                alloc.amounts[1] = balanceOfLocker;
                return alloc;
            }

            // 6b.ii. Compute post-withdrawal targets under the manual locker share.
            uint256 finalTotal = totalBalance - amount;
            uint256 desiredLocker = finalTotal.mulDiv(customConfig.lockerWeight, WEIGHT_SCALE);
            uint256 desiredSidecar = finalTotal - desiredLocker;

            // 6b.iii. Determine how much each target can shed while respecting the target share.
            uint256 lockerWithdraw = balanceOfLocker > desiredLocker ? balanceOfLocker - desiredLocker : 0;
            uint256 sidecarWithdraw = balanceOfSidecar > desiredSidecar ? balanceOfSidecar - desiredSidecar : 0;

            // 6b.iv. Withdraw from locker up to its allowable delta, then satisfy the remainder from the sidecar.
            alloc.amounts[1] = Math.min(lockerWithdraw, amount);
            alloc.amounts[0] = Math.min(sidecarWithdraw, amount - alloc.amounts[1]);
            return alloc;
        }

        // 6. Calculate the optimal amount of lps that must be held by the locker (using cached values).
        uint256 optimalBalanceOfLocker = _getOptimalLockerBalance(gauge, sidecar, balanceOfLocker, totalBalance - amount);

        // 7. Adjust the withdrawal based on the optimal amount for Stake DAO
        if (totalBalance <= amount) {
            // 7a. If the total balance is less than or equal to the withdrawal amount, withdraw everything
            alloc.amounts[0] = balanceOfSidecar;
            alloc.amounts[1] = balanceOfLocker;
        } else if (optimalBalanceOfLocker >= balanceOfLocker) {
            // 7b. If Stake DAO balance is below optimal, prioritize withdrawing from Convex
            alloc.amounts[0] = Math.min(amount, balanceOfSidecar);
            alloc.amounts[1] = amount > alloc.amounts[0] ? amount - alloc.amounts[0] : 0;
        } else {
            // 7c. If Stake DAO is above optimal, prioritize withdrawing from Stake DAO,
            //     but only withdraw as much as needed to bring the balance down to the optimal amount.
            alloc.amounts[1] = Math.min(amount, balanceOfLocker - optimalBalanceOfLocker);
            alloc.amounts[0] = amount > alloc.amounts[1] ? Math.min(amount - alloc.amounts[1], balanceOfSidecar) : 0;

            // 7d. If there is still more to withdraw, withdraw the rest from Stake DAO.
            if (amount > alloc.amounts[0] + alloc.amounts[1]) {
                alloc.amounts[1] += amount - alloc.amounts[0] - alloc.amounts[1];
            }
        }
    }

    //////////////////////////////////////////////////////
    // --- REBALANCE ALLOCATION
    //////////////////////////////////////////////////////

    /// @inheritdoc Allocator
    function getRebalancedAllocation(address asset, address gauge, uint256 totalBalance)
        public
        view
        virtual
        override
        returns (Allocation memory alloc)
    {
        // 1. Resolve sidecar.
        address sidecar = SIDECAR_FACTORY.getSidecar(gauge);
        if (sidecar == address(0)) {
            return super.getRebalancedAllocation(asset, gauge, totalBalance);
        }

        // 2. Prepare struct.
        alloc.asset = asset;
        alloc.gauge = gauge;
        alloc.targets = _targets(sidecar);
        alloc.amounts = _pair(0, 0);

        if (lockerOnly[gauge]) {
            alloc.amounts[0] = 0;
            alloc.amounts[1] = totalBalance;
        } else {
            // 2a. If manual override is set, rebalance to the configured locker share.
            CustomWeights memory customConfig = customWeights[gauge];
            if (customConfig.enabled) {
                alloc.amounts[1] = totalBalance.mulDiv(customConfig.lockerWeight, WEIGHT_SCALE);
                alloc.amounts[0] = totalBalance - alloc.amounts[1];
                return alloc;
            }

            // 3. For rebalancing, we still want to match the optimal balance based on Convex holdings
            // This ensures we maintain the boost-maximizing ratio
            uint256 balanceOfLocker = IBalanceProvider(gauge).balanceOf(LOCKER);
            uint256 optimalLockerBalance = _getOptimalLockerBalance(gauge, sidecar, balanceOfLocker, totalBalance);

            // Cap the locker amount to the total balance available
            alloc.amounts[1] = Math.min(optimalLockerBalance, totalBalance);
            alloc.amounts[0] = totalBalance - alloc.amounts[1];
        }
    }

    //////////////////////////////////////////////////////
    // --- VIEW HELPER FUNCTIONS
    //////////////////////////////////////////////////////

    /// @inheritdoc Allocator
    function getAllocationTargets(address gauge) public view override returns (address[] memory) {
        address sidecar = SIDECAR_FACTORY.getSidecar(gauge);
        if (sidecar == address(0)) {
            return super.getAllocationTargets(gauge);
        }

        return _targets(sidecar);
    }

    /// @dev Parameters for v2.0 optimal balance calculation
    // f(x) shares veFXN across each boost holder's own and delegated gauge stake.
    // Optimize net working-balance contribution at the projected gauge supply;
    // Only native locker rewards incur the local performance and harvesting fees.
    struct OptimalBalanceParams {
        uint256 total;
        uint256 lockerOther;
        uint256 convexOther;
        uint256 lockerCapacity;
        uint256 convexCapacity;
        uint256 convexTransmission;
        uint256 lockerTransmission;
    }

    function getOptimalLockerBalance(address gauge) public view returns (uint256) {
        address sidecar = SIDECAR_FACTORY.getSidecar(gauge);
        if (sidecar == address(0)) return type(uint256).max;
        uint256 lockerBalance = IBalanceProvider(gauge).balanceOf(LOCKER);
        return _getOptimalLockerBalance(gauge, sidecar, lockerBalance, lockerBalance + ISidecar(sidecar).balanceOf());
    }

    function _getOptimalLockerBalance(address gauge, address sidecar, uint256 balanceOfLocker, uint256 total)
        private view returns (uint256)
    {
        if (total == 0) return 0;
        IFxnGauge g = IFxnGauge(gauge);
        address staking = IFxnSidecarView(sidecar).stakingProxy();
        address lockerHolder = g.getStakerVoteOwner(LOCKER);
        if (lockerHolder == address(0)) lockerHolder = LOCKER;
        address convexHolder = g.getStakerVoteOwner(staking);
        if (convexHolder == address(0)) convexHolder = staking;
        OptimalBalanceParams memory p;
        p.lockerTransmission = 1e18 - IAccountant(PROTOCOL_CONTROLLER.accountant(PROTOCOL_ID)).getTotalFeePercent();
        p.convexTransmission = (10000 - IFxnFeeRegistry(IFxnStakingProxy(staking).feeRegistry()).totalFees()) * 1e14;
        if (lockerHolder == convexHolder) return p.lockerTransmission >= p.convexTransmission ? total : 0;
        uint256 convexBalance = g.balanceOf(staking);
        uint256 supply = g.totalSupply() - balanceOfLocker - convexBalance + total;
        uint256 veSupply = IBalanceProvider(BOOST_PROVIDER).totalSupply();
        if (veSupply == 0) return p.lockerTransmission >= p.convexTransmission ? total : 0;
        IFxnVeProxy boost = IFxnVeProxy(g.veProxy());
        p.total = total;
        p.lockerOther = g.balanceOf(lockerHolder) + g.sharedBalanceOf(lockerHolder) - balanceOfLocker;
        p.convexOther = g.balanceOf(convexHolder) + g.sharedBalanceOf(convexHolder) - convexBalance;
        p.lockerCapacity = supply.mulDiv(boost.adjustedVeBalance(lockerHolder), veSupply);
        p.convexCapacity = supply.mulDiv(boost.adjustedVeBalance(convexHolder), veSupply);
        return _solveOptimalBalance(p);
    }

    function _solveOptimalBalance(OptimalBalanceParams memory p) private pure returns (uint256) {
        // Resolve exact endpoints before the bounded search to avoid dust allocations.
        if (_marginal(p.total, p.lockerOther, p.lockerCapacity).mulDiv(p.lockerTransmission, 1e18)
            >= _marginal(0, p.convexOther, p.convexCapacity).mulDiv(p.convexTransmission, 1e18)) return p.total;
        if (_marginal(0, p.lockerOther, p.lockerCapacity).mulDiv(p.lockerTransmission, 1e18)
            < _marginal(p.total, p.convexOther, p.convexCapacity).mulDiv(p.convexTransmission, 1e18)) return 0;
        uint256 low;
        uint256 high = p.total;
        for (uint256 i; i < 48 && low < high; ++i) {
            uint256 mid = low + (high - low) / 2;
            uint256 lockerMarginal = _marginal(mid, p.lockerOther, p.lockerCapacity).mulDiv(p.lockerTransmission, 1e18);
            uint256 convexMarginal = _marginal(p.total - mid, p.convexOther, p.convexCapacity)
                .mulDiv(p.convexTransmission, 1e18);
            if (lockerMarginal >= convexMarginal) low = mid + 1;
            else high = mid;
        }
        return low;
    }

    function _marginal(uint256 amount, uint256 other, uint256 capacity) private pure returns (uint256) {
        uint256 combined = amount + other;
        if (capacity != 0 && combined <= capacity) return 1e18;
        if (combined == 0) return 0.4e18;
        return 0.4e18 + Math.mulDiv(Math.mulDiv(0.6e18, capacity, combined), other, combined);
    }

    function _targets(address sidecar) private view returns (address[] memory arr) {
        arr = new address[](2);
        arr[0] = sidecar;
        arr[1] = LOCKER;
    }

    /// @dev Utility to allocate a two‑element uint256 array.
    function _pair(uint256 a0, uint256 a1) private pure returns (uint256[] memory arr) {
        arr = new uint256[](2);
        arr[0] = a0;
        arr[1] = a1;
    }

    function _setGaugeWeights(address gauge, uint256 lockerWeight) private {
        // 1. Ensure the gauge has a sidecar, meaning manual splits are applicable.
        address sidecar = SIDECAR_FACTORY.getSidecar(gauge);
        require(sidecar != address(0), InvalidGauge());

        // 2. Guard against invalid weights (greater than 100%).
        require(lockerWeight <= WEIGHT_SCALE, InvalidGaugeWeights());

        // 3. Persist configuration and emit the update event.
        customWeights[gauge] = CustomWeights({lockerWeight: uint128(lockerWeight), enabled: true});

        emit CustomWeightsSet(gauge, lockerWeight);
    }

    function _setLockerOnly(address gauge, bool value) private {
        lockerOnly[gauge] = value;
        emit LockerOnlyUpdated(gauge, value);
    }
}
