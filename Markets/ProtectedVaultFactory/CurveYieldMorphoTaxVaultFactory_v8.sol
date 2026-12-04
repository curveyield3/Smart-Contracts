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
 * https://curveyield.dao
 *
 * Note: curveyield.dao may require a Brave Browser or an Unstoppable Domains browser plugin to use.
 */
pragma solidity ^0.8.20;

// Based on beefyfinance/beefy-contracts/contracts/BIFI/vaults/BeefyVaultV7.sol
// Original blob SHA: ac3e92ec59a18d728ae57575202c4f31d05a4786
// Morpho tax vault v8: immutable EIP-1167 clone variant of V7 with per-vault state.
import "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin-4/contracts/proxy/Clones.sol";
import "@openzeppelin-4/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin-5/contracts/utils/ReentrancyGuardTransient.sol";
import "@openzeppelin-4/contracts/access/Ownable.sol";
import "@openzeppelin-4/contracts/utils/math/Math.sol";
import "@openzeppelin-4/contracts/interfaces/IERC4626.sol";
import "@openzeppelin-4/contracts/token/ERC20/extensions/IERC20Metadata.sol";

error InvalidOwner();
error DepositFeeTooHigh();
error WithdrawalFeeTooHigh();
error InvalidFeeReceiver();
error APYSampleOutOfBounds();
error ZeroShares();
error ZeroAssets();
error ZeroDeposit();
error InvalidReceiver();
error NoNetAssetsAdded();
error MintExecutionShortfall();
error InsufficientNetAssets();

contract CurveYieldMorphoTaxVaultV8 is ERC20Upgradeable, ReentrancyGuardTransient, OwnableUpgradeable {
    using SafeERC20 for IERC20;

    IERC4626 public morphoVault;
    IERC20 public underlying;
    CurveYieldMorphoTaxVaultFactoryV8 public immutable factory;

    address public adminFeeReceiver;
    uint8 private _withdrawalFeeBps;
    uint8 private _depositFeeBps;
    uint40 public lastAPYCheckpoint;
    uint8 public apyNext;
    uint8 public apyCount;
    uint8 private _shareDecimals;

    uint256 public constant FEE_DENOMINATOR = 10_000;
    uint256 public constant MAX_DEPOSIT_FEE_BPS = 150;

    // One vault-level ring; every observation contains its actual timestamp and PPS.
    // A checkpoint may be recorded at most once per 12 hours, including manual updates.
    struct APYSample { uint40 timestamp; uint216 pps; }
    APYSample[10] private apyHistory;
    uint256 public constant APY_MIN_INTERVAL = 12 hours;
    uint256 public constant APY_SAMPLES = 10;
    uint256 private constant APY_HOOK_GAS = 300_000;
    uint256 private constant APY_HOOK_RESERVE = 250_000;
    uint256 private constant WAD = 1e18;
    uint256 private constant YEAR = 365 days;
    // Saturation prevents an extreme PPS movement from reverting public APY reads.
    uint256 private constant MAX_APY_WAD = 1_000_000e18;
    uint256 private constant MAX_FACTOR_WAD = WAD + MAX_APY_WAD;

    // Standard ERC-4626 events; assets denote user-supplied/user-received amounts.
    event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);
    event Withdraw(address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares);

    event APYUpdated(uint256 indexed timestamp, uint256 pps, uint8 observations);
    event APYHistoryReset();

    event DepositFeeCharged(address indexed account, uint256 grossUnderlying, uint256 shareholderRetention, uint256 administratorPayment);
    event WithdrawalFeeCharged(address indexed account, uint256 grossUnderlying, uint256 shareholderRetention, uint256 administratorPayment);

    event DepositFeeUpdated(uint256 previousBps, uint256 newBps);
    event WithdrawalFeeUpdated(uint256 previousBps, uint256 newBps);

    constructor(CurveYieldMorphoTaxVaultFactoryV8 _factory) {
        factory = _factory;
        _disableInitializers();
    }

    function initialize(
        IERC4626 _morphoVault,
        string memory _name,
        string memory _symbol,
        uint256 initialDepositFeeBps,
        uint256 initialWithdrawalFeeBps,
        address _owner
    ) external initializer {
        if (msg.sender != address(factory)) revert InvalidOwner();
        __ERC20_init(_name, _symbol);
        __Ownable_init();
        if (_owner == address(0)) revert InvalidOwner();
        setDepositFeeBps(initialDepositFeeBps);
        setWithdrawalFeeBps(initialWithdrawalFeeBps);
        _transferOwnership(_owner);
        IERC20 _want = IERC20(_morphoVault.asset());
        morphoVault = _morphoVault;
        underlying = _want;
        _cacheFeeRecipient(factory.feeRecipient());
        _shareDecimals = IERC20Metadata(address(_want)).decimals();
        _want.safeApprove(address(_morphoVault), type(uint256).max);
    }

    function depositFeeBps() public view returns (uint256) { return _depositFeeBps; }
    function withdrawalFeeBps() public view returns (uint256) { return _withdrawalFeeBps; }

    function setDepositFeeBps(uint256 newBps) public onlyOwner {
        if (newBps > MAX_DEPOSIT_FEE_BPS) revert DepositFeeTooHigh();
        emit DepositFeeUpdated(_depositFeeBps, newBps);
        _depositFeeBps = uint8(newBps);
    }

    function setWithdrawalFeeBps(uint256 newBps) public onlyOwner {
        if (newBps > MAX_DEPOSIT_FEE_BPS) revert WithdrawalFeeTooHigh();
        emit WithdrawalFeeUpdated(_withdrawalFeeBps, newBps);
        _withdrawalFeeBps = uint8(newBps);
    }

    function decimals() public view override returns (uint8) {
        return _shareDecimals;
    }

    /// @notice Anyone may refresh the cached recipient from the immutable factory.
    function updateFeeRecipient() public {
        _cacheFeeRecipient(factory.feeRecipient());
    }

    function _cacheFeeRecipient(address receiver) private {
        if (receiver == address(0) || receiver == address(this)) revert InvalidFeeReceiver();
        adminFeeReceiver = receiver;
    }

    function want() public view returns (IERC20) {
        return underlying;
    }

    function balance() public view returns (uint256) {
        return _balance(available());
    }

    function _balance(uint256 idle) private view returns (uint256) {
        return idle + morphoVault.convertToAssets(morphoVault.balanceOf(address(this)));
    }

    function available() public view returns (uint256) {
        return want().balanceOf(address(this));
    }

    function getPricePerFullShare() public view returns (uint256) {
        uint256 supply = totalSupply();
        return supply == 0 ? 1e18 : Math.mulDiv(balance(), 1e18, supply);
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
        return supply == 0 ? assets : Math.mulDiv(assets, supply, balance());
    }

    /// @notice Underlying assets represented by shares, excluding withdrawal tax.
    function convertToAssets(uint256 shares) public view returns (uint256) {
        uint256 supply = totalSupply();
        return supply == 0 ? shares : Math.mulDiv(shares, balance(), supply);
    }

    /// @dev Minimum gross amount whose net amount after a floor-rounded tax is `net`.
    function _grossFromNet(uint256 net, uint256 feeBps) private pure returns (uint256) {
        if (net == 0) return 0;
        return Math.mulDiv(net - 1, FEE_DENOMINATOR, FEE_DENOMINATOR - feeBps) + 1;
    }

    /// @notice Conservative entry quote including native Morpho share rounding.
    function _previewDepositCredit(uint256 assets) private view returns (uint256) {
        uint256 fee = Math.mulDiv(assets, _depositFeeBps, FEE_DENOMINATOR);
        uint256 adminPayment = fee / 10;
        uint256 invested = assets - adminPayment;
        uint256 retained = fee - adminPayment;
        uint256 credited = morphoVault.convertToAssets(morphoVault.previewDeposit(invested));
        if (credited <= retained) return 0;
        return Math.min(assets - fee, credited - retained);
    }

    function previewDeposit(uint256 assets) public view returns (uint256) {
        uint256 credited = _previewDepositCredit(assets);
        return credited == 0 ? 0 : convertToShares(credited);
    }

    /// @notice Exact-share entry quote; adds native share-rounding headroom only if needed.
    function previewMint(uint256 shares) public view returns (uint256) {
        if (shares == 0) return 0;
        uint256 supply = totalSupply();
        return _previewMint(shares, supply, supply == 0 ? 0 : balance());
    }

    function _previewMint(uint256 shares, uint256 supply, uint256 pool) private view returns (uint256) {
        uint256 netAssets = supply == 0 ? shares : Math.mulDiv(shares, pool, supply, Math.Rounding.Up);
        uint256 gross = _grossFromNet(netAssets, _depositFeeBps);
        uint256 credited = _previewDepositCredit(gross);
        if ((supply == 0 ? credited : Math.mulDiv(credited, supply, pool)) < shares) {
            gross = _grossFromNet(netAssets + morphoVault.previewMint(1) + 1, _depositFeeBps);
        }
        return gross;
    }

    /// @notice Minimum share burn to receive exactly `assets` after the withdrawal fee.
    function previewWithdraw(uint256 assets) public view returns (uint256) {
        uint256 gross = _grossFromNet(assets, _withdrawalFeeBps);
        uint256 supply = totalSupply();
        return supply == 0 ? gross : Math.mulDiv(gross, supply, balance(), Math.Rounding.Up);
    }

    /// @notice Assets delivered after the immutable withdrawal fee, rounded downward.
    function previewRedeem(uint256 shares) public view returns (uint256) {
        uint256 gross = convertToAssets(shares);
        return gross - Math.mulDiv(gross, _withdrawalFeeBps, FEE_DENOMINATOR);
    }

    function maxDeposit(address receiver) public pure returns (uint256) {
        return receiver == address(0) ? 0 : type(uint256).max;
    }

    function maxMint(address receiver) external pure returns (uint256) {
        return maxDeposit(receiver);
    }

    function maxRedeem(address owner) public view returns (uint256) {
        return balanceOf(owner);
    }

    /// @notice Advertised vault-wide withdrawal ceiling, not an owner-specific liquidity guarantee.
    function maxWithdraw(address) external view returns (uint256) {
        return balance();
    }

    /// @notice Permissionless vault-only PPS snapshot. Never more than once every 12 hours.
    /// @dev All vault accounting actions also best-effort call this same updater.
    function updateAPY() external { _updateAPY(); }

    /// @notice Chronological observations, index zero is oldest retained checkpoint.
    function apySample(uint256 index) external view returns (uint256 timestamp, uint256 pps) {
        if (index >= apyCount) revert APYSampleOutOfBounds();
        uint256 oldest = (uint256(apyNext) + APY_SAMPLES - uint256(apyCount)) % APY_SAMPLES;
        APYSample memory sample = apyHistory[(oldest + index) % APY_SAMPLES];
        return (sample.timestamp, sample.pps);
    }

    function _checkpointDue() private view returns (bool) {
        return apyCount == 0 || block.timestamp >= uint256(lastAPYCheckpoint) + APY_MIN_INTERVAL;
    }

    function _tryUpdateAPY() private {
        // The empty-vault transition invalidates earlier share-price history.
        if (totalSupply() == 0) { _resetAPY(); return; }
        if (!_checkpointDue()) return;
        // A failing Morpho valuation must never block a user withdrawal/deposit.
        if (gasleft() > APY_HOOK_GAS + APY_HOOK_RESERVE) {
            try this.updateAPY{gas: APY_HOOK_GAS}() {} catch {}
        }
    }

    // The post-deposit NAV is already validated. No external valuation is needed.
    function _tryUpdateAPYFromNAV(uint256 nav, uint256 supply) private {
        if (!_checkpointDue()) return;
        if (gasleft() <= APY_HOOK_GAS + APY_HOOK_RESERVE) return;
        // Reject an unrepresentable PPS without risking a revert in the optional checkpoint.
        if (nav / supply > type(uint216).max / WAD) return;
        _recordAPY(Math.mulDiv(nav, WAD, supply));
    }

    function _resetAPY() private {
        if (apyCount == 0) return;
        apyCount = 0;
        apyNext = 0;
        lastAPYCheckpoint = 0;
        emit APYHistoryReset();
    }

    function _updateAPY() private {
        uint256 supply = totalSupply();
        if (supply == 0) { _resetAPY(); return; }
        if (!_checkpointDue()) return;
        _recordAPY(Math.mulDiv(balance(), WAD, supply));
    }

    function _recordAPY(uint256 pps) private {
        if (pps == 0 || pps > type(uint216).max) return;
        uint8 next = apyNext;
        apyHistory[next] = APYSample(uint40(block.timestamp), uint216(pps));
        apyNext = next == APY_SAMPLES - 1 ? 0 : next + 1;
        if (apyCount < APY_SAMPLES) ++apyCount;
        lastAPYCheckpoint = uint40(block.timestamp);
        emit APYUpdated(block.timestamp, pps, apyCount);
    }

    function _oldestAPY() private view returns (APYSample memory) {
        uint256 oldest = (uint256(apyNext) + APY_SAMPLES - uint256(apyCount)) % APY_SAMPLES;
        return apyHistory[oldest];
    }

    /// @dev Returns the net share-price appreciation per second (WAD units),
    ///      plus a usable-state flag; negative performance is represented as zero.
    function _growthPerSecond(uint256 ppsNow) private view returns (bool ready, uint256 growthWad, uint256 elapsed) {
        if (totalSupply() == 0 || apyCount == 0 || ppsNow == 0) return (false, 0, 0);
        APYSample memory sample = _oldestAPY();
        if (sample.pps == 0 || sample.timestamp >= block.timestamp) return (false, 0, 0);
        elapsed = block.timestamp - uint256(sample.timestamp);
        growthWad = Math.mulDiv(ppsNow, WAD, uint256(sample.pps));
        return (true, growthWad, elapsed);
    }

    function _readGrowth() private view returns (bool, uint256, uint256) {
        // Preserve an always-safe read if an external Morpho PPS valuation reverts.
        try this.getPricePerFullShare() returns (uint256 pps) {
            return _growthPerSecond(pps);
        } catch { return (false, 0, 0); }
    }

    /// @notice True once at least one stored PPS and a later live PPS can be compared.
    /// @dev APY remains readable when fewer than all 10 history slots are filled.
    function apyReady() external view returns (bool) {
        (bool ready,,) = _readGrowth();
        return ready;
    }

    function _boundedMulWad(uint256 a, uint256 b) private pure returns (uint256) {
        if (a >= MAX_FACTOR_WAD || b >= MAX_FACTOR_WAD) return MAX_FACTOR_WAD;
        // Both operands are below MAX_FACTOR_WAD; their product fits in uint256.
        return Math.min(a * b / WAD, MAX_FACTOR_WAD);
    }

    function _boundedPowWad(uint256 base, uint256 exponent) private pure returns (uint256 result) {
        result = WAD;
        while (exponent != 0) {
            if ((exponent & 1) != 0) result = _boundedMulWad(result, base);
            exponent >>= 1;
            if (exponent != 0) base = _boundedMulWad(base, base);
        }
    }

    /// @notice Vault-wide compounded annual percentage yield; 1e18 represents 100% APY.
    /// @dev Annualizes the oldest available retained PPS vs current live PPS.
    ///      Complete elapsed periods compound geometrically; the fractional
    ///      remainder is linearly interpolated (negligible at ordinary yields).
    function getAPY() public view returns (uint256) {
        (bool ready, uint256 factorWad, uint256 elapsed) = _readGrowth();
        if (!ready || factorWad <= WAD) return 0;
        uint256 fullPeriods = YEAR / elapsed;
        uint256 remainder = YEAR % elapsed;
        uint256 annualFactor = _boundedPowWad(factorWad, fullPeriods);
        if (remainder != 0) {
            uint256 extra = WAD + Math.mulDiv(factorWad - WAD, remainder, elapsed);
            annualFactor = _boundedMulWad(annualFactor, extra);
        }
        return annualFactor - WAD;
    }

    /// @notice Simple per-second realized PPS growth, retained for lending-oracle compatibility.
    /// @dev This is a per-second rate, NOT an APR-labelled public reading. Use getAPY for APY.
    function rate() external view returns (uint256) {
        (bool ready, uint256 factorWad, uint256 elapsed) = _readGrowth();
        return !ready || factorWad <= WAD ? 0 : (factorWad - WAD) / elapsed;
    }

    function depositAll() external {
        deposit(want().balanceOf(msg.sender));
    }

    /// @notice Legacy Beefy deposit; no change to its original selector.
    function deposit(uint256 assets) public nonReentrant {
        _depositAssets(assets, msg.sender, 0);
    }

    /// @notice ERC-4626 exact-asset deposit, shares minted to `receiver`.
    function deposit(uint256 assets, address receiver) external nonReentrant returns (uint256 shares) {
        (shares,) = _depositAssets(assets, receiver, 0);
    }

    /// @notice ERC-4626 exact-share mint; reverts if NAV after investing is insufficient.
    function mint(uint256 shares, address receiver) external nonReentrant returns (uint256 assets) {
        if (shares == 0) revert ZeroShares();
        (, assets) = _depositAssets(0, receiver, shares);
    }

    /// @dev Mint only against new net NAV, excluding the tax retained for shareholders.
    function _depositAssets(uint256 _amount, address receiver, uint256 exactShares) private returns (uint256 shares, uint256 grossAssets) {
        if (_amount == 0 && exactShares == 0) revert ZeroDeposit();
        if (receiver == address(0)) revert InvalidReceiver();
        uint256 wantBefore = available();
        uint256 _pool = _balance(wantBefore);
        uint256 supply = totalSupply();
        if (exactShares != 0) {
            _amount = _previewMint(exactShares, supply, _pool);
            if (_amount == 0) revert ZeroAssets();
        }
        grossAssets = _amount;
        underlying.safeTransferFrom(msg.sender, address(this), _amount);
        _amount = underlying.balanceOf(address(this)) - wantBefore;
        uint256 fee = Math.mulDiv(_amount, _depositFeeBps, FEE_DENOMINATOR);
        uint256 adminPayment = fee / 10;
        uint256 retained = fee - adminPayment;
        if (adminPayment != 0) underlying.safeTransfer(adminFeeReceiver, adminPayment);
        morphoVault.deposit(_amount - adminPayment, address(this));
        uint256 afterPool = balance();
        if (afterPool <= _pool || afterPool - _pool <= retained) revert NoNetAssetsAdded();
        uint256 credited = Math.min(_amount - fee, afterPool - _pool - retained);
        uint256 affordableShares = supply == 0 ? credited : Math.mulDiv(credited, supply, _pool);
        if (affordableShares == 0) revert ZeroShares();
        shares = exactShares == 0 ? affordableShares : exactShares;
        if (shares > affordableShares) revert MintExecutionShortfall();
        _mint(receiver, shares);
        emit DepositFeeCharged(msg.sender, _amount, retained, adminPayment);
        emit Deposit(msg.sender, receiver, grossAssets, shares);
        _tryUpdateAPYFromNAV(afterPool, supply + shares);
    }

    /// @notice Invest any directly transferred underlying in the same immutable Morpho vault.
    function earn() public nonReentrant {
        uint256 _bal = available();
        if (_bal != 0) morphoVault.deposit(_bal, address(this));
        _tryUpdateAPY();
    }

    function withdrawAll() external {
        withdraw(balanceOf(msg.sender));
    }

    /// @notice Legacy Beefy share withdrawal, preserving its original selector.
    function withdraw(uint256 shares) public nonReentrant {
        _withdrawShares(shares, msg.sender, msg.sender, 0);
    }

    /// @notice ERC-4626 exact-net-asset withdrawal, burning the required shares.
    function withdraw(uint256 assets, address receiver, address owner)
        external nonReentrant returns (uint256 shares)
    {
        if (assets == 0) revert ZeroAssets();
        (, shares) = _withdrawShares(0, receiver, owner, assets);
    }

    /// @notice ERC-4626 exact-share redemption, transferring net assets to receiver.
    function redeem(uint256 shares, address receiver, address owner)
        external nonReentrant returns (uint256 assets)
    {
        (assets,) = _withdrawShares(shares, receiver, owner, 0);
    }

    /// @dev The retained 90% stays invested; only the payout and external fee are withdrawn.
    function _withdrawShares(uint256 _shares, address receiver, address owner, uint256 exactAssets)
        private returns (uint256 assetsOut, uint256 sharesBurned)
    {
        if (receiver == address(0)) revert InvalidReceiver();
        uint256 b = available();
        uint256 r;
        {
            uint256 supply = totalSupply();
            uint256 pool = supply == 0 ? 0 : _balance(b);
            if (exactAssets != 0) {
                uint256 gross = _grossFromNet(exactAssets, _withdrawalFeeBps);
                _shares = supply == 0 ? gross : Math.mulDiv(gross, supply, pool, Math.Rounding.Up);
            }
            if (_shares == 0) revert ZeroShares();
            if (msg.sender != owner) _spendAllowance(owner, msg.sender, _shares);
            r = supply == 0 ? _shares : Math.mulDiv(_shares, pool, supply);
        }
        sharesBurned = _shares;
        _burn(owner, _shares);
        {
            uint256 fee = Math.mulDiv(r, _withdrawalFeeBps, FEE_DENOMINATOR);
            uint256 adminPayment = fee / 10;
            uint256 netAssets = r - fee;
            assetsOut = exactAssets == 0 ? netAssets : exactAssets;
            if (assetsOut > netAssets) revert InsufficientNetAssets();
            uint256 payout = assetsOut + adminPayment;
            if (b < payout) morphoVault.withdraw(payout - b, address(this), address(this));
            if (adminPayment != 0) underlying.safeTransfer(adminFeeReceiver, adminPayment);
            underlying.safeTransfer(receiver, assetsOut);
            emit WithdrawalFeeCharged(owner, r, fee - adminPayment, adminPayment);
        }
        emit Withdraw(msg.sender, receiver, owner, assetsOut, _shares);
        _tryUpdateAPY();
    }
}

/// @notice Permissionless deployment of independent, non-upgradeable Morpho tax wrappers.
/// @dev Factory owner controls shared fee recipient; each wrapper has its own designated owner.
contract CurveYieldMorphoTaxVaultFactoryV8 is Ownable {
    address public feeRecipient;
    address public immutable implementation;

    event FeeRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);

    event VaultCreated(address indexed vault, address indexed morphoVault, uint256 depositFeeBps, uint256 withdrawalFeeBps);

    constructor(address initialFeeRecipient) {
        setFeeRecipient(initialFeeRecipient);
        implementation = address(new CurveYieldMorphoTaxVaultV8(this));
    }

    function setFeeRecipient(address newRecipient) public onlyOwner {
        if (newRecipient == address(0)) revert InvalidFeeReceiver();
        emit FeeRecipientUpdated(feeRecipient, newRecipient);
        feeRecipient = newRecipient;
    }

    function createVault(
        IERC4626 morphoVault,
        string calldata name,
        string calldata symbol,
        uint256 depositFeeBps,
        uint256 withdrawalFeeBps,
        address vaultOwner
    ) external returns (address vault) {
        vault = Clones.clone(implementation);
        CurveYieldMorphoTaxVaultV8(vault).initialize(
            morphoVault, name, symbol, depositFeeBps, withdrawalFeeBps, vaultOwner
        );
        emit VaultCreated(vault, address(morphoVault), depositFeeBps, withdrawalFeeBps);
    }
}
