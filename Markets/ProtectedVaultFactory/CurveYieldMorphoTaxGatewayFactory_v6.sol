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
// V6 gateway variant: native Morpho shares only; 90% tax donated to native vault.
import "@openzeppelin-4/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin-4/contracts/security/ReentrancyGuard.sol";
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
error UnauthorizedShareOwner();
error IncorrectAssetReceipt();
error InsufficientNetAssets();

contract CurveYieldMorphoTaxGatewayV6 is ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;

    IERC4626 public immutable morphoVault;
    IERC20 public immutable underlying;
    CurveYieldMorphoTaxGatewayFactoryV6 public immutable factory;
    uint256 private immutable _shareUnit;
    uint256 private immutable _assetUnit;
    bool private transient _receivingWithdrawal;
    address public adminFeeReceiver;
    uint8 private _withdrawalFeeBps;
    uint8 private _depositFeeBps;

    uint256 public constant FEE_DENOMINATOR = 10_000;
    uint256 public constant MAX_DEPOSIT_FEE_BPS = 150;

    // One vault-level ring; every observation contains its actual timestamp and PPS.
    // A checkpoint may be recorded at most once per 12 hours, including manual updates.
    struct APYSample { uint40 timestamp; uint216 pps; }
    APYSample[10] private apyHistory;
    uint40 public lastAPYCheckpoint;
    uint8 public apyNext;
    uint8 public apyCount;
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

    constructor(
        IERC4626 _morphoVault,
        uint256 _depositFeeBps,
        uint256 _withdrawalFeeBps,
        CurveYieldMorphoTaxGatewayFactoryV6 _factory,
        address _owner
    ) {
        if (_owner == address(0)) revert InvalidOwner();
        setDepositFeeBps(_depositFeeBps);
        setWithdrawalFeeBps(_withdrawalFeeBps);
        _transferOwnership(_owner);
        IERC20 _want = IERC20(_morphoVault.asset());
        morphoVault = _morphoVault;
        underlying = _want;
        factory = _factory;
        _cacheFeeRecipient(_factory.feeRecipient());
        _shareUnit = 10 ** uint256(_morphoVault.decimals());
        _assetUnit = 10 ** uint256(IERC20Metadata(address(_want)).decimals());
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

    function decimals() external view returns (uint8) { return morphoVault.decimals(); }
    function name() external view returns (string memory) { return morphoVault.name(); }
    function symbol() external view returns (string memory) { return morphoVault.symbol(); }
    function totalSupply() public view returns (uint256) { return morphoVault.totalSupply(); }
    function balanceOf(address account) public view returns (uint256) { return morphoVault.balanceOf(account); }

    /// @notice Morpho receive-assets gate, open only during this gateway's redemption.
    function canReceiveAssets(address receiver) external view returns (bool) {
        return receiver == address(this) && _receivingWithdrawal;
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

    function balance() public view returns (uint256) { return morphoVault.totalAssets(); }
    function available() public view returns (uint256) { return underlying.balanceOf(address(this)); }
    function getPricePerFullShare() public view returns (uint256) {
        return Math.mulDiv(morphoVault.convertToAssets(_shareUnit), WAD, _assetUnit);
    }
    function asset() external view returns (address) { return address(underlying); }
    function totalAssets() external view returns (uint256) { return balance(); }
    function convertToShares(uint256 assets) public view returns (uint256) { return morphoVault.convertToShares(assets); }
    function convertToAssets(uint256 shares) public view returns (uint256) { return morphoVault.convertToAssets(shares); }

    /// @dev Minimum gross amount whose net amount after a floor-rounded tax is `net`.
    function _grossFromNet(uint256 net, uint256 feeBps) private pure returns (uint256) {
        if (net == 0) return 0;
        return Math.mulDiv(net - 1, FEE_DENOMINATOR, FEE_DENOMINATOR - feeBps) + 1;
    }

    function previewDeposit(uint256 assets) public view returns (uint256) {
        return morphoVault.previewDeposit(assets - Math.mulDiv(assets, _depositFeeBps, FEE_DENOMINATOR));
    }
    function previewMint(uint256 shares) public view returns (uint256) {
        return _grossFromNet(morphoVault.previewMint(shares), _depositFeeBps);
    }
    function previewWithdraw(uint256 assets) public view returns (uint256) {
        return morphoVault.previewWithdraw(_grossFromNet(assets, _withdrawalFeeBps));
    }
    function previewRedeem(uint256 shares) public view returns (uint256) {
        uint256 gross = morphoVault.previewRedeem(shares);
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

    function _tryUpdateAPY() private {
        // The empty-vault transition invalidates earlier share-price history.
        if (totalSupply() == 0) { _resetAPY(); return; }
        if (apyCount != 0 && block.timestamp < uint256(lastAPYCheckpoint) + APY_MIN_INTERVAL) return;
        // A failing Morpho valuation must never block a user withdrawal/deposit.
        if (gasleft() > APY_HOOK_GAS + APY_HOOK_RESERVE) {
            try this.updateAPY{gas: APY_HOOK_GAS}() {} catch {}
        }
    }

    function _resetAPY() private {
        if (apyCount == 0) return;
        apyCount = 0;
        apyNext = 0;
        lastAPYCheckpoint = 0;
        emit APYHistoryReset();
    }

    function _updateAPY() private {
        if (totalSupply() == 0) { _resetAPY(); return; }
        if (apyCount != 0 && block.timestamp < uint256(lastAPYCheckpoint) + APY_MIN_INTERVAL) return;
        _recordAPY(getPricePerFullShare());
    }

    function _recordAPY(uint256 pps) private {
        if (pps == 0 || pps > type(uint216).max) return;
        apyHistory[apyNext] = APYSample(uint40(block.timestamp), uint216(pps));
        apyNext = uint8((uint256(apyNext) + 1) % APY_SAMPLES);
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
        if (a > MAX_FACTOR_WAD * WAD / b) return MAX_FACTOR_WAD;
        return a * b / WAD;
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

    /// @dev Native Morpho alone mints the user's shares. Transfer retained tax after mint.
    function _depositAssets(uint256 amount, address receiver, uint256 exactShares)
        private returns (uint256 shares, uint256 grossAssets)
    {
        if (receiver == address(0) || receiver == address(this)) revert InvalidReceiver();
        uint256 net;
        if (exactShares != 0) {
            net = morphoVault.previewMint(exactShares);
            amount = _grossFromNet(net, _depositFeeBps);
        }
        if (amount == 0) revert ZeroDeposit();
        uint256 beforeBalance = available();
        underlying.safeTransferFrom(msg.sender, address(this), amount);
        if (available() - beforeBalance != amount) revert IncorrectAssetReceipt();
        uint256 fee = Math.mulDiv(amount, _depositFeeBps, FEE_DENOMINATOR);
        if (exactShares == 0) {
            shares = morphoVault.deposit(amount - fee, receiver);
        } else {
            if (morphoVault.mint(exactShares, receiver) != net) revert IncorrectAssetReceipt();
            shares = exactShares;
        }
        if (shares == 0) revert ZeroShares();
        uint256 adminPayment = fee / 10;
        uint256 retained = fee - adminPayment;
        if (adminPayment != 0) underlying.safeTransfer(adminFeeReceiver, adminPayment);
        if (retained != 0) underlying.safeTransfer(address(morphoVault), retained);
        emit DepositFeeCharged(msg.sender, amount, retained, adminPayment);
        emit Deposit(msg.sender, receiver, amount, shares);
        _tryUpdateAPY();
        return (shares, amount);
    }

    /// @notice Donate accidentally transferred underlying to native Morpho shareholders.
    function earn() public nonReentrant {
        uint256 idle = available();
        if (idle != 0) underlying.safeTransfer(address(morphoVault), idle);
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

    /// @dev Users approve the gateway on the native share token. Only that owner may instruct it.
    function _withdrawShares(uint256 shares, address receiver, address owner, uint256 exactAssets)
        private returns (uint256 assetsOut, uint256 sharesBurned)
    {
        if (msg.sender != owner) revert UnauthorizedShareOwner();
        if (receiver == address(0) || receiver == address(this)) revert InvalidReceiver();
        uint256 gross;
        _receivingWithdrawal = true;
        if (exactAssets != 0) {
            gross = _grossFromNet(exactAssets, _withdrawalFeeBps);
            shares = morphoVault.withdraw(gross, address(this), owner);
        } else {
            if (shares == 0) revert ZeroShares();
            gross = morphoVault.redeem(shares, address(this), owner);
        }
        _receivingWithdrawal = false;
        uint256 fee = Math.mulDiv(gross, _withdrawalFeeBps, FEE_DENOMINATOR);
        uint256 adminPayment = fee / 10;
        uint256 retained = fee - adminPayment;
        assetsOut = gross - fee;
        if (exactAssets != 0 && assetsOut != exactAssets) revert InsufficientNetAssets();
        if (adminPayment != 0) underlying.safeTransfer(adminFeeReceiver, adminPayment);
        if (retained != 0) underlying.safeTransfer(address(morphoVault), retained);
        underlying.safeTransfer(receiver, assetsOut);
        emit WithdrawalFeeCharged(owner, gross, retained, adminPayment);
        emit Withdraw(msg.sender, receiver, owner, assetsOut, shares);
        _tryUpdateAPY();
        return (assetsOut, shares);
    }
}

/// @notice Permissionless deployment of native-share tax gateways.
/// @dev Factory owner controls shared fee recipient; each wrapper has its own designated owner.
contract CurveYieldMorphoTaxGatewayFactoryV6 is Ownable {
    address public feeRecipient;

    event FeeRecipientUpdated(address indexed previousRecipient, address indexed newRecipient);

    event VaultCreated(address indexed vault, address indexed morphoVault, uint256 depositFeeBps, uint256 withdrawalFeeBps);

    constructor(address initialFeeRecipient) {
        setFeeRecipient(initialFeeRecipient);
    }

    function setFeeRecipient(address newRecipient) public onlyOwner {
        if (newRecipient == address(0)) revert InvalidFeeReceiver();
        emit FeeRecipientUpdated(feeRecipient, newRecipient);
        feeRecipient = newRecipient;
    }

    function createVault(
        IERC4626 morphoVault,
        string calldata,
        string calldata,
        uint256 depositFeeBps,
        uint256 withdrawalFeeBps,
        address vaultOwner
    ) external returns (address vault) {
        vault = address(new CurveYieldMorphoTaxGatewayV6(
            morphoVault, depositFeeBps, withdrawalFeeBps, this, vaultOwner
        ));
        emit VaultCreated(vault, address(morphoVault), depositFeeBps, withdrawalFeeBps);
    }
}
