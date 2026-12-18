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
// v63: ERC-4626 entrypoints reuse original v61 Beefy accounting and valuation.
// cyvlSDT upgrade candidate: fee-free immediate withdrawals; no on-chain yield checkpoints.
import "@openzeppelin-4/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin-4/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin-4/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin-4/contracts/access/Ownable.sol";
import "@openzeppelin-4/contracts/utils/math/Math.sol";
interface IRevenueStrategy {
    function vault() external view returns (address);
    function want() external view returns (address);
    function deposit() external;
    function withdraw(uint256 amount, address receiver) external;
    function balanceOf() external view returns (uint256);
    function grossBalanceOf() external view returns (uint256);
    function paused() external view returns (bool);
}

contract CurveYieldVaultV9cyvlSDT is ERC20, ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;
    error VaultInvalidStrategy();
    error VaultInvalidFeeReceiver();
    error VaultStrategyNotBoundToVault();
    error VaultInvalidUnderlying();
    error VaultDepositFeeExceeds1();
    error VaultEmptyNav();
    error VaultZeroShares();
    error VaultZeroAssets();
    error VaultZeroDeposit();
    error VaultInvalidReceiver();
    error VaultNoNetAssetsAdded();
    error VaultMintExecutionShortfall();
    error VaultInsufficientShares();
    error VaultInsufficientNetAssets();
    error VaultFinalExitMustRedeemAll();
    error VaultEmergencyMinAssetsOut();
    error VaultFeeReceiverOnly();
    error VaultInvalidNewReceiver();
    error VaultNoProposal();
    error VaultSevenDayDelay();

    IRevenueStrategy public immutable strategy;
    IERC20 public immutable underlying;
    error VaultInvalidOwner();
    uint256 public constant withdrawalFeeBps = 0;
    uint256 public depositFeeBps;
    address public adminFeeReceiver;
    address public pendingAdminFeeReceiver;
    uint256 public adminFeeReceiverChangeReadyAt;

    uint256 public constant FEE_DENOMINATOR = 10_000;

    uint256 public constant MAX_DEPOSIT_FEE_BPS = 100;
    uint256 public constant RECEIVER_CHANGE_DELAY = 7 days;

    uint256 private constant WAD = 1e18;

    // Standard ERC-4626 events; assets denote user-supplied/user-received amounts.
    event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);
    event Withdraw(address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares);

    event DepositFeeChanged(uint256 oldFeeBps, uint256 newFeeBps);
    event AdminFeeReceiverProposed(address indexed previousReceiver, address indexed proposedReceiver, uint256 readyAt);
    event AdminFeeReceiverChanged(address indexed previousReceiver, address indexed newReceiver);
    event EmergencyWithdrawal(address indexed account, uint256 sharesBurned, uint256 grossUnderlying, uint256 assetsPaid);

    constructor(
        IRevenueStrategy _strategy, string memory _name, string memory _symbol,
        address _adminFeeReceiver, address _owner
    ) ERC20(_name, _symbol) {
        if (_owner == address(0)) revert VaultInvalidOwner();
        if (address(_strategy).code.length == 0) revert VaultInvalidStrategy();
        if (_adminFeeReceiver == address(0)) revert VaultInvalidFeeReceiver();
        if (_strategy.vault() != address(this)) revert VaultStrategyNotBoundToVault();
        IERC20 _want = IERC20(_strategy.want());
        if (address(_want) == address(0)) revert VaultInvalidUnderlying();
        strategy = _strategy;
        underlying = _want;
        adminFeeReceiver = _adminFeeReceiver;
        if (owner() != _owner) _transferOwnership(_owner);
    }

    function setDepositFeeBps(uint256 _feeBps) external onlyOwner {
        if (!(_feeBps <= MAX_DEPOSIT_FEE_BPS)) revert VaultDepositFeeExceeds1();
        emit DepositFeeChanged(depositFeeBps, _feeBps);
        depositFeeBps = _feeBps;
    }

    function want() public view returns (IERC20) {
        return underlying;
    }

    function balance() public view returns (uint256) {
        return want().balanceOf(address(this)) + strategy.balanceOf();
    }

    /// @dev The final shareholder must not leave still-locked harvest proceeds behind.
    function _grossBalance() private view returns (uint256) {
        return underlying.balanceOf(address(this)) + strategy.grossBalanceOf();
    }

    function getPricePerFullShare() public view returns (uint256) {
        return convertToAssets(WAD);
    }

    /// @notice ERC-4626 asset metadata used by Curve StableSwap-NG (asset type 3).
    function asset() external view returns (address) {
        return address(underlying);
    }

    function totalAssets() external view returns (uint256) {
        return balance();
    }

    function convertToShares(uint256 assets) public view returns (uint256) {
        uint256 supply = totalSupply();
        if (supply == 0) return assets;
        uint256 pool = balance();
        return pool == 0 ? 0 : Math.mulDiv(assets, supply, pool);
    }

    /// @notice Underlying assets represented by shares, using the vault's existing NAV accounting.
    /// @dev Curve calls this with 10**decimals() shares to derive its normalized pool rate.
    function convertToAssets(uint256 shares) public view returns (uint256) {
        uint256 supply = totalSupply();
        return supply == 0 ? shares : Math.mulDiv(shares, balance(), supply);
    }

    function previewDeposit(uint256 assets) public view returns (uint256) {
        return convertToShares(assets - Math.mulDiv(assets, depositFeeBps, FEE_DENOMINATOR));
    }

    function previewMint(uint256 shares) public view returns (uint256) {
        return _mintAssets(shares, totalSupply(), balance());
    }

    /// @dev Minimal gross amount covering exact shares after the rounded-down fee.
    function _mintAssets(uint256 shares, uint256 supply, uint256 pool) private view returns (uint256) {
        uint256 net = supply == 0 ? shares : Math.mulDiv(shares, pool, supply, Math.Rounding.Up);
        if (net == 0) return 0;
        return Math.mulDiv(net - 1, FEE_DENOMINATOR, FEE_DENOMINATOR - depositFeeBps) + 1;
    }

    /// @notice Compatibility read: instant staking withdrawals have no exit fee.
    function stakingExitFeePpm() public pure returns (uint256) { return 0; }

    /// @notice Minimum share burn to receive exactly `assets`, without exit fees.
    function previewWithdraw(uint256 assets) public view returns (uint256) {
        return _sharesForWithdraw(assets, totalSupply(), balance());
    }

    function _sharesForWithdraw(uint256 assets, uint256 supply, uint256 pool) private view returns (uint256) {
        if (assets == 0 || supply == 0) return assets;
        if (assets >= pool && assets == _grossBalance()) return supply;
        if (pool == 0) revert VaultEmptyNav();
        return Math.mulDiv(assets, supply, pool, Math.Rounding.Up);
    }

    /// @notice Assets represented by shares, without exit fees.
    function previewRedeem(uint256 shares) public view returns (uint256) {
        if (shares != 0 && shares == totalSupply()) return _grossBalance();
        return convertToAssets(shares);
    }

    function maxDeposit(address receiver) public view returns (uint256) {
        return receiver == address(0) || strategy.paused()
            || (totalSupply() != 0 && balance() == 0) ? 0 : type(uint256).max;
    }

    function maxMint(address receiver) external view returns (uint256) {
        return maxDeposit(receiver);
    }

    function maxRedeem(address owner) external view returns (uint256) {
        return balanceOf(owner);
    }

    function maxWithdraw(address owner) external view returns (uint256) {
        return previewRedeem(balanceOf(owner));
    }

    function depositAll() external {
        deposit(want().balanceOf(msg.sender));
    }

    /// @notice Legacy Beefy exact-asset deposit.
    function deposit(uint256 assets) public nonReentrant {
        _depositAssets(assets, msg.sender, 0);
    }

    function deposit(uint256 assets, address receiver) external nonReentrant returns (uint256 shares) {
        (shares,) = _depositAssets(assets, receiver, 0);
    }

    function mint(uint256 shares, address receiver) external nonReentrant returns (uint256 assets) {
        if (shares == 0) revert VaultZeroShares();
        (,assets) = _depositAssets(0, receiver, shares);
    }

    /// @dev Direct principal transfer; price shares from actual added NAV.
    function _depositAssets(uint256 assets, address receiver, uint256 exactShares)
        private returns (uint256 shares, uint256 paid) {
        if (receiver == address(0)) revert VaultInvalidReceiver();
        uint256 supply = totalSupply();
        uint256 idle = underlying.balanceOf(address(this));
        uint256 pool = idle + strategy.balanceOf();
        if (supply != 0 && pool == 0) revert VaultEmptyNav();
        if (exactShares != 0) assets = _mintAssets(exactShares, supply, pool);
        if (assets == 0) revert VaultZeroDeposit();
        paid = assets;
        uint256 fee = Math.mulDiv(assets, depositFeeBps, FEE_DENOMINATOR);
        if (fee != 0) underlying.safeTransferFrom(msg.sender, adminFeeReceiver, fee);
        underlying.safeTransferFrom(msg.sender, address(strategy), assets - fee);
        // Any unsolicited vault principal remains accounted for and is invested on deposit.
        if (idle != 0) underlying.safeTransfer(address(strategy), idle);
        strategy.deposit();
        uint256 afterPool = balance();
        if (afterPool <= pool) revert VaultNoNetAssetsAdded();
        uint256 added = afterPool - pool;
        uint256 affordable = supply == 0 ? added : Math.mulDiv(added, supply, pool);
        shares = exactShares == 0 ? affordable : exactShares;
        if (shares == 0) revert VaultZeroShares();
        if (shares > affordable) revert VaultMintExecutionShortfall();
        _mint(receiver, shares);
        emit Deposit(msg.sender, receiver, assets, shares);
    }

    function withdrawAll() external {
        withdraw(balanceOf(msg.sender));
    }

    /// @notice Compatibility selector; same fee-free withdrawal path, with minimum output.
    function emergencyWithdraw(uint256 shares, uint256 minAssetsOut) external nonReentrant {
        (,uint256 assets) = _withdrawShares(shares, msg.sender, msg.sender, 0);
        if (assets < minAssetsOut) revert VaultEmergencyMinAssetsOut();
        emit EmergencyWithdrawal(msg.sender, shares, assets, assets);
    }

    function withdraw(uint256 shares) public nonReentrant {
        _withdrawShares(shares, msg.sender, msg.sender, 0);
    }

    function withdraw(uint256 assets, address receiver, address owner)
        external nonReentrant returns (uint256 shares) {
        if (assets == 0) revert VaultZeroAssets();
        (shares,) = _withdrawShares(0, receiver, owner, assets);
    }

    function redeem(uint256 shares, address receiver, address owner)
        external nonReentrant returns (uint256 assets) {
        (,assets) = _withdrawShares(shares, receiver, owner, 0);
    }

    /// @dev Shared exact-asset/exact-share settlement; final holder receives all locked profit.
    function _withdrawShares(uint256 shares, address receiver, address owner, uint256 exactAssets)
        private returns (uint256 burned, uint256 assetsOut) {
        if (receiver == address(0)) revert VaultInvalidReceiver();
        uint256 supply = totalSupply();
        uint256 idle = underlying.balanceOf(address(this));
        uint256 pool = idle + strategy.balanceOf();
        if (exactAssets != 0) shares = _sharesForWithdraw(exactAssets, supply, pool);
        if (shares == 0) revert VaultZeroShares();
        if (shares > balanceOf(owner)) revert VaultInsufficientShares();
        if (msg.sender != owner) _spendAllowance(owner, msg.sender, shares);
        uint256 remainingSupply = supply - shares;
        uint256 gross = remainingSupply == 0 ? idle + strategy.grossBalanceOf() : Math.mulDiv(pool, shares, supply);
        assetsOut = exactAssets == 0 ? gross : exactAssets;
        if (assetsOut > gross) revert VaultInsufficientNetAssets();
        if (remainingSupply == 0 && assetsOut != gross) revert VaultFinalExitMustRedeemAll();
        burned = shares;
        _burn(owner, shares);
        uint256 fromIdle = Math.min(idle, assetsOut);
        if (fromIdle != 0) underlying.safeTransfer(receiver, fromIdle);
        if (assetsOut > fromIdle) strategy.withdraw(assetsOut - fromIdle, receiver);
        emit Withdraw(msg.sender, receiver, owner, assetsOut, shares);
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
