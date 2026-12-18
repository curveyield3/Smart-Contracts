// SPDX-License-Identifier: MIT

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
pragma solidity ^0.8.20;

// Based on beefyfinance/beefy-contracts/contracts/BIFI/vaults/BeefyVaultV7.sol
// Original blob SHA: ac3e92ec59a18d728ae57575202c4f31d05a4786
// Dedicated SDT vault: SDT deposits and proportional share redemptions.
// v2: Send 100% of the fee from the final share withdrawal to adminFeeReceiver.
import "@openzeppelin-4/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin-4/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin-4/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin-4/contracts/access/Ownable.sol";
import "@openzeppelin-4/contracts/utils/math/Math.sol";

interface ISDTYearnYieldStrategy {
    function vault() external view returns (address);
    function want() external view returns (address);
    function balanceOf() external view returns (uint256);
    function deposit() external;
    function withdraw(uint256 shares, uint256 supply, bool guarded, address recipient,
        uint256 feeBps, uint256 adminShareBps, address feeReceiver)
        external returns (uint256 gross, uint256 fee, uint256 adminPayment);
    function harvestYield(uint16 distributionBps, uint16 thresholdBps, bool force) external returns (uint256);
    function pendingYield(uint16 distributionBps) external view returns (uint256);
}

contract CurveYieldVaultSDTETH is ERC20, ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;
    error VaultInvalidStrategy();
    error VaultInvalidFeeReceiver();
    error VaultInvalidWithdrawalFee();
    error VaultStrategyNotBoundToVault();
    error VaultInvalidUnderlying();
    error VaultDepositFeeExceeds1();
    error VaultZeroShares();
    error VaultZeroDeposit();
    error VaultNoNetAssetsAdded();
    error VaultInsufficientShares();
    error VaultEmergencyMinAssetsOut();
    error VaultFeeReceiverOnly();
    error VaultInvalidNewReceiver();
    error VaultInvalidOwner();
    error VaultNoProposal();
    error VaultSevenDayDelay();

    ISDTYearnYieldStrategy public immutable strategy;
    IERC20 public constant underlying = IERC20(0x73968b9a57c6E53d41345FD57a6E6ae27d6CDB2F);
    uint256 public immutable withdrawalFeeBps;
    uint256 public depositFeeBps;
    address public adminFeeReceiver;
    address public pendingAdminFeeReceiver;
    uint256 public adminFeeReceiverChangeReadyAt;

    uint256 public constant FEE_DENOMINATOR = 10_000;
    uint256 public constant MAX_DEPOSIT_FEE_BPS = 100;
    uint256 public constant ADMIN_FEE_SHARE_BPS = 2_000;
    uint256 public constant RECEIVER_CHANGE_DELAY = 7 days;

    // Only realized SDT is allocated here. The entire wrapper SDT balance is
    // excluded from principal NAV; transient principal is settled atomically.
    uint256 private constant REWARD_SCALE = 1e27;
    uint16 public distributionBps;
    uint16 public harvestThresholdBps;
    bool public autoHarvest;
    uint256 public rewardPerShare;
    uint256 public rewardReserve;
    // Aggregate already-accounted reward units attached to each holder's shares.
    mapping(address => uint256) private rewardDebt;

    error InvalidYieldConfiguration();
    event YieldHarvested(uint256 sdtAmount);
    event RewardsAllocated(uint256 sdtAmount, uint256 rewardPerShare);
    event RewardClaimed(address indexed account, uint256 amount);
    event DistributionBpsChanged(uint16 previous, uint16 next);
    event HarvestThresholdChanged(uint16 thresholdBps);
    event AutoHarvestChanged(bool enabled);

    // Preserve deposit and withdrawal event signatures for existing indexers.
    event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);
    event Withdraw(address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares);


    event DepositFeeChanged(uint256 oldFeeBps, uint256 newFeeBps);
    event AdminFeeReceiverProposed(address indexed previousReceiver, address indexed proposedReceiver, uint256 readyAt);
    event AdminFeeReceiverChanged(address indexed previousReceiver, address indexed newReceiver);
    event WithdrawalFeeCharged(address indexed account, uint256 grossUnderlying, uint256 shareholderRetention, uint256 administratorPayment);
    event EmergencyWithdrawal(address indexed account, uint256 sharesBurned, uint256 grossUnderlying, uint256 assetsPaid);
    constructor(
        ISDTYearnYieldStrategy _strategy,
        string memory _name,
        string memory _symbol,
        uint256 _withdrawalFeeBps,
        address _adminFeeReceiver,
        address _owner
    ) ERC20(_name, _symbol) {
        if (_owner == address(0)) revert VaultInvalidOwner();
        if (address(_strategy).code.length == 0) revert VaultInvalidStrategy();
        if (_adminFeeReceiver == address(0)) revert VaultInvalidFeeReceiver();
        if (_withdrawalFeeBps > FEE_DENOMINATOR) revert VaultInvalidWithdrawalFee();
        if (_strategy.vault() != address(this)) revert VaultStrategyNotBoundToVault();
        if (_strategy.want() != address(underlying)) revert VaultInvalidUnderlying();
        strategy = _strategy;
        withdrawalFeeBps = _withdrawalFeeBps;
        adminFeeReceiver = _adminFeeReceiver;
        harvestThresholdBps = 10;
        autoHarvest = true;
        if (owner() != _owner) _transferOwnership(_owner);
    }

    function setDepositFeeBps(uint256 _feeBps) external onlyOwner {
        if (!(_feeBps <= MAX_DEPOSIT_FEE_BPS)) revert VaultDepositFeeExceeds1();
        emit DepositFeeChanged(depositFeeBps, _feeBps);
        depositFeeBps = _feeBps;
    }

    function want() public pure returns (IERC20) {
        return underlying;
    }

    function balance() public view returns (uint256) {
        return strategy.balanceOf();
    }

    function setDistributionBps(uint256 next) external onlyOwner nonReentrant {
        if (next > FEE_DENOMINATOR) revert InvalidYieldConfiguration();
        uint16 previous = distributionBps;
        if (next == previous) return;
        // Realize prior growth at its original rate even below the threshold.
        _harvest(true);
        distributionBps = uint16(next);
        emit DistributionBpsChanged(previous, uint16(next));
    }

    function setHarvestThresholdBps(uint256 next) external onlyOwner {
        if (next < 10 || next > 300) revert InvalidYieldConfiguration();
        harvestThresholdBps = uint16(next);
        emit HarvestThresholdChanged(uint16(next));
    }

    function setAutoHarvest(bool enabled) external onlyOwner {
        autoHarvest = enabled;
        emit AutoHarvestChanged(enabled);
    }

    /// @notice Estimated net shareholder SDT from unharvested eligible Yearn growth, before threshold checks.
    function pendingYield() external view returns (uint256) {
        return strategy.pendingYield(distributionBps);
    }

    function harvestYield() external nonReentrant returns (uint256 amount) {
        amount = _harvest(false);
    }

    function _harvest(bool force) private returns (uint256 amount) {
        uint256 supply = totalSupply();
        if (supply == 0) return 0;
        amount = strategy.harvestYield(
            distributionBps, harvestThresholdBps, force
        );
        _syncRewards(supply);
        if (amount != 0) emit YieldHarvested(amount);
    }

    function _maybeHarvest() private {
        if (autoHarvest) _harvest(false);
    }

    // Direct SDT donations are also rewards. No allocation is made while there
    // are no shareholders. Allocated rewards travel with their shares.
    function _syncRewards(uint256 supply) private {
        uint256 reserve = rewardReserve;
        uint256 amount = underlying.balanceOf(address(this)) - reserve;
        if (amount == 0) return;
        uint256 increment = Math.mulDiv(amount, REWARD_SCALE, supply);
        if (increment == 0) return;
        rewardReserve = reserve + amount;
        uint256 index = rewardPerShare + increment;
        rewardPerShare = index;
        emit RewardsAllocated(amount, index);
    }

    function _beforeTokenTransfer(address from, address to, uint256 amount) internal override {
        super._beforeTokenTransfer(from, to, amount);
        if (amount == 0 || from == to) return;
        // Only allocated rewards travel with shares; donations are detected at harvest.
        uint256 index = rewardPerShare;
        if (from == address(0)) {
            rewardDebt[to] += amount * index;
        } else {
            uint256 debt = rewardDebt[from];
            uint256 held = balanceOf(from);
            uint256 movedDebt = amount == held ? debt : Math.mulDiv(debt, amount, held);
            rewardDebt[from] = debt - movedDebt;
            if (to == address(0)) {
                // Pay attached rewards to the share owner, not the principal receiver.
                // The last shareholder also receives any accumulated rounding dust.
                uint256 payout = amount == totalSupply()
                    ? rewardReserve : (amount * index - movedDebt) / REWARD_SCALE;
                _payReward(from, payout);
            } else {
                rewardDebt[to] += movedDebt;
            }
        }
    }

    function claimable(address account) public view returns (uint256) {
        return (balanceOf(account) * rewardPerShare - rewardDebt[account]) / REWARD_SCALE;
    }

    function claim() external nonReentrant returns (uint256 amount) {
        uint256 debt = rewardDebt[msg.sender];
        amount = (balanceOf(msg.sender) * rewardPerShare - debt) / REWARD_SCALE;
        if (amount != 0) {
            rewardDebt[msg.sender] = debt + amount * REWARD_SCALE;
            _payReward(msg.sender, amount);
        }
    }

    function _payReward(address account, uint256 amount) private {
        if (amount == 0) return;
        rewardReserve -= amount;
        underlying.safeTransfer(account, amount);
        emit RewardClaimed(account, amount);
    }

    function getPricePerFullShare() public view returns (uint256) {
        uint256 supply = totalSupply();
        return supply == 0 ? 1e18 : balance() * 1e18 / supply;
    }

    function depositAll() external {
        deposit(want().balanceOf(msg.sender));
    }

    /// @notice Mint shares against actual invested NAV, excluding the entire deposit fee.
    function deposit(uint256 assets) public nonReentrant {
        _maybeHarvest();
        if (assets == 0) revert VaultZeroDeposit();
        uint256 supply = totalSupply();
        uint256 pool = balance();
        uint256 fee = assets * depositFeeBps / FEE_DENOMINATOR;
        uint256 adminPayment = fee * ADMIN_FEE_SHARE_BPS / FEE_DENOMINATOR;
        if (adminPayment != 0) underlying.safeTransferFrom(msg.sender, adminFeeReceiver, adminPayment);
        underlying.safeTransferFrom(msg.sender, address(strategy), assets - fee);
        strategy.deposit();
        uint256 afterPool = balance();
        if (afterPool <= pool) revert VaultNoNetAssetsAdded();
        uint256 added = afterPool - pool;
        uint256 shares = supply == 0 ? added : (added * supply) / pool;
        if (shares == 0) revert VaultZeroShares();
        // Retain the shareholder fee in strategy NAV, but never mint shares against it.
        uint256 retained = fee - adminPayment;
        if (retained != 0) underlying.safeTransferFrom(msg.sender, address(strategy), retained);
        _mint(msg.sender, shares);
        emit Deposit(msg.sender, msg.sender, assets, shares);
    }

    function withdrawAll() external {
        withdraw(balanceOf(msg.sender));
    }

    /// @notice Emergency redemption skips harvesting and the oracle guard;
    /// the caller specifies minimum actual net SDT principal output.
    function emergencyWithdraw(uint256 shares, uint256 minAssetsOut) external nonReentrant {
        _withdrawShares(shares, true, minAssetsOut);
    }

    /// @notice Redeem a proportional share of the strategy at actual guarded proceeds.
    function withdraw(uint256 shares) public nonReentrant {
        _maybeHarvest();
        _withdrawShares(shares, false, 0);
    }

    function _withdrawShares(uint256 shares, bool emergency, uint256 minAssetsOut) private {
        if (shares == 0) revert VaultZeroShares();
        if (shares > balanceOf(msg.sender)) revert VaultInsufficientShares();
        uint256 supply = totalSupply();
        _burn(msg.sender, shares);
        (uint256 gross, uint256 fee, uint256 adminPayment) = strategy.withdraw(
            shares, supply, !emergency, msg.sender, withdrawalFeeBps,
            shares == supply ? FEE_DENOMINATOR : ADMIN_FEE_SHARE_BPS, adminFeeReceiver
        );
        uint256 netAssets = gross - fee;
        if (netAssets < minAssetsOut) revert VaultEmergencyMinAssetsOut();
        emit WithdrawalFeeCharged(msg.sender, gross, fee - adminPayment, adminPayment);
        emit Withdraw(msg.sender, msg.sender, msg.sender, netAssets, shares);
        if (emergency) emit EmergencyWithdrawal(msg.sender, shares, gross, netAssets);
    }

    function proposeAdminFeeReceiver(address _newReceiver) external {
        if (!(msg.sender == adminFeeReceiver)) revert VaultFeeReceiverOnly();
        if (!(_newReceiver != address(0) && _newReceiver != adminFeeReceiver)) revert VaultInvalidNewReceiver();
        pendingAdminFeeReceiver = _newReceiver;
        adminFeeReceiverChangeReadyAt = block.timestamp + RECEIVER_CHANGE_DELAY;
        emit AdminFeeReceiverProposed(msg.sender, _newReceiver, adminFeeReceiverChangeReadyAt);
    }

    function executeAdminFeeReceiverChange() external {
        if (!(msg.sender == adminFeeReceiver)) revert VaultFeeReceiverOnly();
        if (!(pendingAdminFeeReceiver != address(0))) revert VaultNoProposal();
        if (!(block.timestamp >= adminFeeReceiverChangeReadyAt)) revert VaultSevenDayDelay();
        address previous = adminFeeReceiver;
        adminFeeReceiver = pendingAdminFeeReceiver;
        pendingAdminFeeReceiver = address(0);
        adminFeeReceiverChangeReadyAt = 0;
        emit AdminFeeReceiverChanged(previous, adminFeeReceiver);
    }
}
