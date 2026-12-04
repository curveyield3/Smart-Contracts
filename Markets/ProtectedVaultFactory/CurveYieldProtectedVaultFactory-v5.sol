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
pragma solidity 0.8.28;

import "@openzeppelin-4/contracts/proxy/Clones.sol";

/// @title CurveYield Protected Morpho Vault V2 Factory and Controller v5 (immutable clone controllers)
/// @notice Standalone, immutable per-vault controller with CurveYield fees capped on-chain.
/// @dev Controller roles administer strategies within an allowlist. CurveYield governance can
///      ONLY schedule fee-rate changes (90-day delay), rotate protocol recipient and
///      rotate its fee-only governance key. Governance cannot move vault assets, replace
///      the controller, change the curator, or transfer Morpho ownership.
interface IVaultV2FactoryCY {
    function createVaultV2(address owner, address asset, bytes32 salt) external returns (address);
    function isVaultV2(address vault) external view returns (bool);
}

interface IVaultV2CY {
    function owner() external view returns (address);
    function curator() external view returns (address);
    function asset() external view returns (address);
    function performanceFee() external view returns (uint96);
    function performanceFeeRecipient() external view returns (address);
    function managementFee() external view returns (uint96);
    function managementFeeRecipient() external view returns (address);
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function timelock(bytes4 selector) external view returns (uint256);
    function executableAt(bytes calldata data) external view returns (uint256);
    function abdicated(bytes4 selector) external view returns (bool);

    function sendAssetsGate() external view returns (address);
    function setSendAssetsGate(address gate) external;
    function setOwner(address newOwner) external;
    function setCurator(address newCurator) external;
    function setIsAllocator(address account, bool enabled) external;
    function allocate(address adapter, bytes calldata data, uint256 assets) external;
    function deallocate(address adapter, bytes calldata data, uint256 assets) external;
    function setLiquidityAdapterAndData(address adapter, bytes calldata data) external;
    function setMaxRate(uint256 rate) external;
    function setName(string calldata newName) external;
    function setSymbol(string calldata newSymbol) external;
    function submit(bytes calldata data) external;
    function revoke(bytes calldata data) external;
    function abdicate(bytes4 selector) external;
    function setPerformanceFee(uint256 newPerformanceFee) external;
    function setPerformanceFeeRecipient(address recipient) external;
    function setManagementFee(uint256 newFeePerSecondWad) external;
    function setManagementFeeRecipient(address recipient) external;
    function accrueInterest() external;
    function transfer(address recipient, uint256 shares) external returns (bool);
}

interface ITaxVaultFactoryCY {
    function createVault(address morphoVault, string calldata name, string calldata symbol,
        uint256 depositFeeBps, uint256 withdrawalFeeBps, address vaultOwner) external returns (address);
}

interface ITaxVaultCY {
    function setDepositFeeBps(uint256 newBps) external;
    function setWithdrawalFeeBps(uint256 newBps) external;
}

/// @notice Minimal, non-discretionary custody of ONE category of Morpho fee shares.
/// @dev We deploy the SAME contract twice, once per independent Morpho fee category.
///      It has no upgradeability, configuration, public withdrawals or fee math.
contract CurveYieldFeeShareCustody {
    IVaultV2CY public immutable vault;
    address public immutable controller;

    error Unauthorized();
    error InvalidAddress();
    error TransferFailed();

    constructor(address _vault) {
        if (_vault == address(0)) revert InvalidAddress();
        vault = IVaultV2CY(_vault);
        controller = msg.sender;
    }

    function sendShares(address recipient, uint256 amount) external {
        if (msg.sender != controller) revert Unauthorized();
        if (!vault.transfer(recipient, amount)) revert TransferFailed();
    }
}

/// @notice Owns/curates one Morpho V2 vault and splits BOTH kinds of fee shares.
/// @dev One controller handles fee math, two tiny custody instances hold separate streams.
///      No general-purpose governance call, vault migration, proxy or replacement.
contract CurveYieldProtectedVaultController {
    uint256 public constant DEFAULT_FLAT_FEE_WAD = 2e15; // 0.20% of yield.
    uint256 public constant MAX_FLAT_FEE_WAD = 2e16; // 2.00% of yield.
    uint256 public constant DEFAULT_FLAT_MANAGEMENT_FEE_WAD = 5e14; // 0.05% of TVL APR.
    uint256 public constant MAX_FLAT_MANAGEMENT_FEE_WAD = 25e14; // 0.25% of TVL APR.
    uint256 public constant DEFAULT_MANAGEMENT_SURCHARGE_BPS = 200; // 2% of operator management fee.
    uint256 public constant MAX_MANAGEMENT_SURCHARGE_BPS = 1000; // 10% of operator management fee.
    uint256 public constant MAX_MANAGEMENT_FEE_ANNUAL_WAD = 5e16; // Morpho: 5% TVL APR.
    uint256 public constant YEAR = 365 days;
    uint256 public constant DEFAULT_OPERATOR_SURCHARGE_BPS = 200; // 2% of operator performance fee.
    uint256 public constant MAX_OPERATOR_SURCHARGE_BPS = 1000; // 10% of operator performance fee.
    uint256 public constant BPS = 10_000;
    uint256 public constant FEE_CHANGE_DELAY = 90 days;
    uint256 public constant MORPHO_MAX_PERFORMANCE_FEE_WAD = 5e17;

    address public constant MORPHO_VAULT_V2_FACTORY_FRAXTAL =
        0x711bCE12269a3a496eFaABB8B9AD5A4485E08A24;
    address public governance;
    uint256 public immutable maxVaultCreationFeeWei;
    uint256 public vaultCreationFeeWei;
    address public operator;
    address public pendingOperator;
    address public curator;
    mapping(address => bool) public isAllocator;
    mapping(address => bool) public isSentinel;
    // Each stream fits in one storage word; ABI getters retain uint256.
    uint64 private _operatorManagementFeeAnnualWad;
    uint64 private _flatManagementFeeAnnualWad;
    uint16 private _managementSurchargeBps;
    uint64 private _managementFeeRemainder;
    uint64 private _operatorFeeWad;
    uint64 private _flatProtocolFeeWad;
    uint16 private _operatorSurchargeBps;
    uint64 private _feeRemainder;
    bool public initialized;
    address public protocolRecipient;
    address public operatorRecipient;
    address public managementOperatorRecipient;
    IVaultV2CY public vault;
    address public taxVault;
    CurveYieldFeeShareCustody public performanceFeeCustody;
    CurveYieldFeeShareCustody public managementFeeCustody;
    uint256 private transient entered;
    address private immutable controllerFactory;
    address private immutable initialTreasury;

    struct PendingFeeRates {
        uint64 flatFeeWad;
        uint16 surchargeBps;
        uint64 flatManagementFeeAnnualWad;
        uint16 managementSurchargeBps;
        uint64 executableAt;
    }
    PendingFeeRates private _pendingFeeRates;

    event VaultCreationFeeUpdated(uint256 previousWei, uint256 nextWei);
    event VaultCreationFeePaid(address indexed payer, address indexed recipient, uint256 amountWei);
    event ProtectedVaultCreated(address indexed vault, address indexed operator,
        address indexed protocolRecipient, address asset, uint256 operatorFeeWad);
    event Distributed(uint256 performanceProtocolShares, uint256 performanceOperatorShares,
        uint256 managementProtocolShares, uint256 managementOperatorShares);
    event OperatorFeeUpdated(uint256 oldOperatorFeeWad, uint256 newOperatorFeeWad, uint256 newTotalFeeWad);
    event OperatorManagementFeeUpdated(uint256 oldAnnualWad, uint256 newAnnualWad, uint256 totalAnnualWad);
    event FeeRatesScheduled(uint256 flatFeeWad, uint256 surchargeBps,
        uint256 flatManagementAnnualWad, uint256 managementSurchargeBps, uint256 executableAt);
    event FeeRatesCancelled();
    event FeeRatesUpdated(uint256 oldFlatFeeWad, uint256 oldSurchargeBps,
        uint256 newFlatFeeWad, uint256 newSurchargeBps,
        uint256 oldFlatManagementAnnualWad, uint256 oldManagementSurchargeBps,
        uint256 newFlatManagementAnnualWad, uint256 newManagementSurchargeBps);
    event GovernanceTransferred(address indexed previousGovernance, address indexed newGovernance);
    event ProtocolFeeRecipientChanged(address indexed previousRecipient, address indexed newRecipient);
    event OperatorFeeRecipientChanged(address indexed previousRecipient, address indexed newRecipient);
    event ManagementOperatorFeeRecipientChanged(address indexed previousRecipient, address indexed newRecipient);
    event CuratorChanged(address indexed curator);
    event AllocatorChanged(address indexed account, bool allowed);
    event SentinelChanged(address indexed account, bool allowed);
    event OperatorProposed(address indexed newOperator);
    event OperatorUpdated(address indexed previousOperator, address indexed newOperator);
    event CuratorActionSubmitted(bytes data);
    event CuratorActionExecuted(bytes data);
    event CuratorActionRevoked(bytes data);

    error Unauthorized();
    error InvalidAddress();
    error InvalidFee();
    error InvalidOperation();
    error NotInitialized();
    error AlreadyInitialized();
    error UnsafeVault();
    error Reentrancy();
    error TransferFailed();
    error VaultOperationFailed(bytes returnData);
    error WrongChain();
    error DeploymentFailed();
    error InvalidCreationFeePayment();
    error CreationFeeForwardFailed();
    error FeeChangePending();
    error FeeChangeNotReady();

    modifier onlyOperator() {
        if (msg.sender != operator) revert Unauthorized();
        _;
    }

    modifier onlyCurator() {
        if (msg.sender != curator) revert Unauthorized();
        _;
    }

    modifier onlyCuratorOrSentinel() {
        if (msg.sender != curator && !isSentinel[msg.sender]) revert Unauthorized();
        _;
    }

    modifier onlyAllocator() {
        if (!isAllocator[msg.sender]) revert Unauthorized();
        _;
    }

    modifier onlyGovernance() {
        if (msg.sender != governance) revert Unauthorized();
        _;
    }

    modifier ready() {
        if (!initialized) revert NotInitialized();
        _;
    }

    modifier nonReentrant() {
        if (entered != 0) revert Reentrancy();
        entered = 1;
        _;
        entered = 0;
    }

    /// @param _operator Vault operator wallet/Safe.
    /// @param _protocolTreasury CurveYield's initial fee-only governance AND fee recipient.
    /// @param _maxVaultCreationFeeWei Immutable cap in native FRAX wei; Fraxtal deployment 1 ether.
    constructor(address _operator, address _protocolTreasury, uint256 _maxVaultCreationFeeWei) {
        if (block.chainid != 252) revert WrongChain();
        if (_operator == address(0) || _protocolTreasury == address(0)) revert InvalidAddress();
        controllerFactory = _operator;
        initialTreasury = _protocolTreasury;
        maxVaultCreationFeeWei = _maxVaultCreationFeeWei;
        // The implementation is never initialized as a working controller.
        initialized = true;
    }

    function initializeController() external {
        if (msg.sender != controllerFactory) revert Unauthorized();
        if (initialized || operator != address(0)) revert AlreadyInitialized();
        operator = controllerFactory;
        governance = initialTreasury;
        protocolRecipient = initialTreasury;
        vaultCreationFeeWei = maxVaultCreationFeeWei;
        _flatProtocolFeeWad = uint64(DEFAULT_FLAT_FEE_WAD);
        _operatorSurchargeBps = uint16(DEFAULT_OPERATOR_SURCHARGE_BPS);
        _flatManagementFeeAnnualWad = uint64(DEFAULT_FLAT_MANAGEMENT_FEE_WAD);
        _managementSurchargeBps = uint16(DEFAULT_MANAGEMENT_SURCHARGE_BPS);
    }

    function operatorManagementFeeAnnualWad() external view returns (uint256) { return _operatorManagementFeeAnnualWad; }
    function flatManagementFeeAnnualWad() external view returns (uint256) { return _flatManagementFeeAnnualWad; }
    function managementSurchargeBps() external view returns (uint256) { return _managementSurchargeBps; }
    function managementFeeRemainder() external view returns (uint256) { return _managementFeeRemainder; }
    function operatorFeeWad() external view returns (uint256) { return _operatorFeeWad; }
    function flatProtocolFeeWad() external view returns (uint256) { return _flatProtocolFeeWad; }
    function operatorSurchargeBps() external view returns (uint256) { return _operatorSurchargeBps; }
    function feeRemainder() external view returns (uint256) { return _feeRemainder; }
    function pendingFeeRates() external view returns (uint256 flatFeeWad, uint256 surchargeBps,
        uint256 flatManagementFeeAnnualWad, uint256 managementSurchargeBps, uint256 executableAt)
    {
        PendingFeeRates memory p = _pendingFeeRates;
        return (p.flatFeeWad, p.surchargeBps, p.flatManagementFeeAnnualWad, p.managementSurchargeBps, p.executableAt);
    }

    function _protocolPortion(uint256 op, uint256 flat, uint256 surcharge) private pure returns (uint256) {
        return flat + op * surcharge / BPS;
    }

    function _combinedFee(uint256 op, uint256 flat, uint256 surcharge,
        uint256 flatCap, uint256 surchargeCap, uint256 totalCap) private pure returns (uint256 total)
    {
        if (flat > flatCap || surcharge > surchargeCap || op > totalCap) revert InvalidFee();
        total = op + _protocolPortion(op, flat, surcharge);
        if (total > totalCap) revert InvalidFee();
    }

    function _totalFeeFor(uint256 opFee, uint256 flatRate, uint256 surchargeBps)
        internal pure returns (uint256)
    {
        return _combinedFee(opFee, flatRate, surchargeBps, MAX_FLAT_FEE_WAD,
            MAX_OPERATOR_SURCHARGE_BPS, MORPHO_MAX_PERFORMANCE_FEE_WAD);
    }

    function totalFeeFor(uint256 opFee) public view returns (uint256) {
        return _totalFeeFor(opFee, _flatProtocolFeeWad, _operatorSurchargeBps);
    }

    function protocolFeeWad() public view returns (uint256) {
        return _protocolPortion(_operatorFeeWad, _flatProtocolFeeWad, _operatorSurchargeBps);
    }

    function totalPerformanceFeeWad() external view returns (uint256) {
        return totalFeeFor(_operatorFeeWad);
    }

    /// @notice Annualized WAD fee rates; Morpho accepts a per-second WAD rate.
    function _managementAnnualFor(uint256 operatorAnnualWad, uint256 flatAnnualWad, uint256 surchargeBps)
        internal pure returns (uint256)
    {
        return _combinedFee(operatorAnnualWad, flatAnnualWad, surchargeBps, MAX_FLAT_MANAGEMENT_FEE_WAD,
            MAX_MANAGEMENT_SURCHARGE_BPS, MAX_MANAGEMENT_FEE_ANNUAL_WAD);
    }

    function managementAnnualFor(uint256 operatorAnnualWad) public view returns (uint256) {
        return _managementAnnualFor(operatorAnnualWad, _flatManagementFeeAnnualWad, _managementSurchargeBps);
    }

    function managementFeePerSecondFor(uint256 operatorAnnualWad) public view returns (uint256) {
        return managementAnnualFor(operatorAnnualWad) / YEAR;
    }

    function managementProtocolFeeAnnualWad() public view returns (uint256) {
        return _protocolPortion(_operatorManagementFeeAnnualWad, _flatManagementFeeAnnualWad, _managementSurchargeBps);
    }

    /// @notice CurveYield fee-only governance adjusts the native FRAX creation fee, capped forever.
    function setVaultCreationFeeWei(uint256 nextFeeWei) external onlyGovernance {
        if (nextFeeWei > maxVaultCreationFeeWei) revert InvalidFee();
        uint256 previous = vaultCreationFeeWei;
        vaultCreationFeeWei = nextFeeWei;
        emit VaultCreationFeeUpdated(previous, nextFeeWei);
    }

    /// @notice Create the only vault that this controller can manage.
    /// @dev Exact native FRAX fee is sent to the current CurveYield protocol recipient atomically.
    /// @notice Register the factory-created native vault before the ordinary initialization.
    function prepareTaxedVault(address nativeVault, address wrapper) external onlyOperator {
        if (initialized || address(vault) != address(0)) revert AlreadyInitialized();
        if (nativeVault == address(0) || wrapper == address(0)) revert InvalidAddress();
        IVaultV2CY v = IVaultV2CY(nativeVault);
        if (v.owner() != address(this) || v.sendAssetsGate() != address(this) ||
            !v.abdicated(IVaultV2CY.setSendAssetsGate.selector)) revert UnsafeVault();
        vault = v;
        taxVault = wrapper;
    }

    function createVault(
        address asset,
        address controllerOwner,
        address initialCurator,
        address initialAllocator,
        address initialSentinel,
        address _operatorRecipient,
        address _managementOperatorRecipient,
        uint256 initialOperatorFeeWad,
        uint256 initialOperatorManagementFeeAnnualWad,
        string calldata name,
        string calldata symbol,
        bytes32 salt
    ) external payable onlyOperator nonReentrant returns (address vaultAddress) {
        if (initialized) revert AlreadyInitialized();
        if (msg.value != vaultCreationFeeWei) revert InvalidCreationFeePayment();
        if (asset == address(0) || controllerOwner == address(0) ||
            _operatorRecipient == address(0) || _managementOperatorRecipient == address(0)) revert InvalidAddress();
        if (bytes(name).length == 0 || bytes(symbol).length == 0) revert InvalidOperation();

        uint256 total = totalFeeFor(initialOperatorFeeWad);
        IVaultV2FactoryCY morphoFactory = IVaultV2FactoryCY(MORPHO_VAULT_V2_FACTORY_FRAXTAL);
        vaultAddress = address(vault) == address(0)
            ? morphoFactory.createVaultV2(address(this), asset, salt) : address(vault);
        if (!morphoFactory.isVaultV2(vaultAddress)) revert DeploymentFailed();
        IVaultV2CY v = IVaultV2CY(vaultAddress);
        if (v.owner() != address(this) || v.asset() != asset || v.curator() != address(0) ||
            v.totalSupply() != 0 || v.performanceFee() != 0 || v.managementFee() != 0 ||
            v.performanceFeeRecipient() != address(0) ||
            v.managementFeeRecipient() != address(0) ||
            v.timelock(IVaultV2CY.setPerformanceFee.selector) != 0 ||
            v.timelock(IVaultV2CY.setPerformanceFeeRecipient.selector) != 0 ||
            v.timelock(IVaultV2CY.setManagementFee.selector) != 0 ||
            v.timelock(IVaultV2CY.setManagementFeeRecipient.selector) != 0 ||
            v.abdicated(IVaultV2CY.setPerformanceFee.selector) ||
            v.abdicated(IVaultV2CY.setPerformanceFeeRecipient.selector) ||
            v.abdicated(IVaultV2CY.setManagementFee.selector) ||
            v.abdicated(IVaultV2CY.setManagementFeeRecipient.selector)) revert UnsafeVault();

        vault = v;
        performanceFeeCustody = new CurveYieldFeeShareCustody(vaultAddress);
        managementFeeCustody = new CurveYieldFeeShareCustody(vaultAddress);
        _operatorFeeWad = uint64(initialOperatorFeeWad);
        operatorRecipient = _operatorRecipient;
        managementOperatorRecipient = _managementOperatorRecipient;
        uint256 initialManagementRate = managementAnnualFor(initialOperatorManagementFeeAnnualWad) / YEAR;
        _operatorManagementFeeAnnualWad = uint64(initialOperatorManagementFeeAnnualWad);
        curator = initialCurator;
        isAllocator[initialAllocator] = true;
        isSentinel[initialSentinel] = true;
        v.setName(name);
        v.setSymbol(symbol);
        v.setCurator(address(this));
        _submitAndExecute(abi.encodeCall(IVaultV2CY.setIsAllocator, (address(this), true)));
        _submitAndExecute(abi.encodeCall(IVaultV2CY.setPerformanceFeeRecipient, (address(performanceFeeCustody))));
        _setVaultPerformanceFee(total);
        _submitAndExecute(abi.encodeCall(IVaultV2CY.setManagementFeeRecipient, (address(managementFeeCustody))));
        _submitAndExecute(abi.encodeCall(IVaultV2CY.setManagementFee, (initialManagementRate)));

        // Known native setters enforce the queue and assign these values atomically.
        // Owner and curator are assigned explicitly and never exposed through the action allowlist.
        operator = controllerOwner;
        initialized = true;
        if (msg.value != 0) {
            (bool sent,) = payable(protocolRecipient).call{value: msg.value}("");
            if (!sent) revert CreationFeeForwardFailed();
            emit VaultCreationFeePaid(msg.sender, protocolRecipient, msg.value);
        }
        emit ProtectedVaultCreated(vaultAddress, operator, protocolRecipient, asset, initialOperatorFeeWad);
    }

    /// @notice Morpho send-assets gate: only the associated tax vault may supply assets.
    function canSendAssets(address account) external view returns (bool) {
        return account == taxVault && account != address(0);
    }

    function setDepositFeeBps(uint256 newBps) external onlyOperator ready {
        if (taxVault == address(0)) revert InvalidOperation();
        ITaxVaultCY(taxVault).setDepositFeeBps(newBps);
    }

    function setWithdrawalFeeBps(uint256 newBps) external onlyOperator ready {
        if (taxVault == address(0)) revert InvalidOperation();
        ITaxVaultCY(taxVault).setWithdrawalFeeBps(newBps);
    }

    /// @notice Permissionless distribution of both independently accrued fee-share streams.
    /// @dev Morpho can mint both kinds during unrelated transactions, so they have
    ///      distinct custody addresses. Controller alone calculates and directs payouts.
    function distribute() external ready nonReentrant
        returns (uint256 protocolShares, uint256 operatorShares)
    {
        return _distribute();
    }

    function _splitShares(uint256 shares, uint256 totalRate, uint256 protocolRate, uint256 carry)
        internal pure returns (uint256 protocolShares, uint256 operatorShares, uint256 newCarry)
    {
        if (shares == 0) return (0, 0, carry);
        if (totalRate == 0) return (0, shares, 0);
        uint256 numerator = (shares % totalRate) * protocolRate + carry;
        protocolShares = (shares / totalRate) * protocolRate + numerator / totalRate;
        newCarry = numerator % totalRate;
        operatorShares = shares - protocolShares;
    }

    function _distribute() internal returns (uint256 protocolShares, uint256 operatorShares) {
        vault.accrueInterest();
        uint256 perfRate = protocolFeeWad();
        (uint256 perfProtocol, uint256 perfOperator, uint256 perfCarry) = _splitShares(
            vault.balanceOf(address(performanceFeeCustody)),
            uint256(_operatorFeeWad) + perfRate, perfRate, _feeRemainder
        );
        _feeRemainder = uint64(perfCarry);
        uint256 mgmtRate = managementProtocolFeeAnnualWad();
        (uint256 mgmtProtocol, uint256 mgmtOperator, uint256 mgmtCarry) = _splitShares(
            vault.balanceOf(address(managementFeeCustody)),
            uint256(_operatorManagementFeeAnnualWad) + mgmtRate, mgmtRate, _managementFeeRemainder
        );
        _managementFeeRemainder = uint64(mgmtCarry);
        _sendFeeShares(performanceFeeCustody, perfProtocol, operatorRecipient, perfOperator);
        _sendFeeShares(managementFeeCustody, mgmtProtocol, managementOperatorRecipient, mgmtOperator);
        emit Distributed(perfProtocol, perfOperator, mgmtProtocol, mgmtOperator);
        protocolShares = perfProtocol + mgmtProtocol;
        operatorShares = perfOperator + mgmtOperator;
    }

    function _sendFeeShares(CurveYieldFeeShareCustody custody, uint256 protocolShares,
        address recipient, uint256 operatorShares) private
    {
        if (protocolShares != 0) custody.sendShares(protocolRecipient, protocolShares);
        if (operatorShares != 0) custody.sendShares(recipient, operatorShares);
    }

    function _submitAndExecute(bytes memory action) private {
        IVaultV2CY v = vault;
        v.submit(action);
        (bool ok, bytes memory result) = address(v).call(action);
        if (!ok) assembly ("memory-safe") { revert(add(result, 32), mload(result)) }
    }

    function _setVaultPerformanceFee(uint256 newTotal) internal {
        _submitAndExecute(abi.encodeCall(IVaultV2CY.setPerformanceFee, (newTotal)));
    }

    function _setVaultManagementFee(uint256 annualWad) internal {
        _submitAndExecute(abi.encodeCall(IVaultV2CY.setManagementFee, (annualWad / YEAR)));
    }

    function _rebaseRemainder(uint256 carry, uint256 oldTotal, uint256 newTotal) private pure returns (uint64) {
        // carry < oldTotal; both totals are capped below 2**64.
        return oldTotal == 0 ? 0 : uint64(carry * newTotal / oldTotal);
    }

    /// @notice Schedule four CurveYield fee components behind one immutable 90-day delay.
    /// @dev To leave any component unchanged, supply its current stored value.
    function scheduleProtocolFeeRates(
        uint256 newFlatPerformanceWad,
        uint256 newPerformanceSurchargeBps,
        uint256 newFlatManagementAnnualWad,
        uint256 newManagementSurchargeBps
    ) external onlyGovernance ready {
        if (_pendingFeeRates.executableAt != 0) revert FeeChangePending();
        _totalFeeFor(0, newFlatPerformanceWad, newPerformanceSurchargeBps);
        _managementAnnualFor(0, newFlatManagementAnnualWad, newManagementSurchargeBps);
        _pendingFeeRates = PendingFeeRates({
            flatFeeWad: uint64(newFlatPerformanceWad),
            surchargeBps: uint16(newPerformanceSurchargeBps),
            flatManagementFeeAnnualWad: uint64(newFlatManagementAnnualWad),
            managementSurchargeBps: uint16(newManagementSurchargeBps),
            executableAt: uint64(block.timestamp + FEE_CHANGE_DELAY)
        });
        emit FeeRatesScheduled(newFlatPerformanceWad, newPerformanceSurchargeBps,
            newFlatManagementAnnualWad, newManagementSurchargeBps, _pendingFeeRates.executableAt);
    }

    /// @notice Governance can cancel proposals before or after maturity but before execution.
    function cancelProtocolFeeRates() external onlyGovernance {
        if (_pendingFeeRates.executableAt == 0) revert InvalidOperation();
        delete _pendingFeeRates;
        emit FeeRatesCancelled();
    }

    /// @notice Anyone may apply a matured proposal. Failed calls can be retried.
    /// @dev Fully settles fees at old rates before changing either Morpho fee setting.
    function executeProtocolFeeRates() external ready nonReentrant {
        PendingFeeRates memory next = _pendingFeeRates;
        if (next.executableAt == 0 || block.timestamp < next.executableAt) revert FeeChangeNotReady();
        uint256 newPerfTotal = _totalFeeFor(_operatorFeeWad, next.flatFeeWad, next.surchargeBps);
        uint256 newMgmtTotal = _managementAnnualFor(_operatorManagementFeeAnnualWad,
            next.flatManagementFeeAnnualWad, next.managementSurchargeBps);
        uint256 oldPerfTotal = totalFeeFor(_operatorFeeWad);
        uint256 oldMgmtTotal = managementAnnualFor(_operatorManagementFeeAnnualWad);
        _distribute();
        _setVaultPerformanceFee(newPerfTotal);
        _setVaultManagementFee(newMgmtTotal);
        _feeRemainder = _rebaseRemainder(_feeRemainder, oldPerfTotal, newPerfTotal);
        _managementFeeRemainder = _rebaseRemainder(_managementFeeRemainder, oldMgmtTotal, newMgmtTotal);
        uint256 oldFlatPerf = _flatProtocolFeeWad;
        uint256 oldPerfBps = _operatorSurchargeBps;
        uint256 oldFlatMgmt = _flatManagementFeeAnnualWad;
        uint256 oldMgmtBps = _managementSurchargeBps;
        _flatProtocolFeeWad = next.flatFeeWad;
        _operatorSurchargeBps = next.surchargeBps;
        _flatManagementFeeAnnualWad = next.flatManagementFeeAnnualWad;
        _managementSurchargeBps = next.managementSurchargeBps;
        delete _pendingFeeRates;
        emit FeeRatesUpdated(oldFlatPerf, oldPerfBps, next.flatFeeWad, next.surchargeBps,
            oldFlatMgmt, oldMgmtBps, next.flatManagementFeeAnnualWad, next.managementSurchargeBps);
    }

    /// @notice Operator controls its own portion of the vault performance fee.
    function setOperatorPerformanceFee(uint256 newOperatorFeeWad)
        external onlyOperator ready nonReentrant
    {
        uint256 total = totalFeeFor(newOperatorFeeWad);
        uint256 old = _operatorFeeWad;
        if (old == newOperatorFeeWad) return;
        uint256 oldTotal = totalFeeFor(old);
        _distribute();
        _setVaultPerformanceFee(total);
        _feeRemainder = _rebaseRemainder(_feeRemainder, oldTotal, total);
        _operatorFeeWad = uint64(newOperatorFeeWad);
        emit OperatorFeeUpdated(old, newOperatorFeeWad, total);
    }

    function _settleRecipientChange(address nextRecipient) private {
        if (nextRecipient == address(0)) revert InvalidAddress();
        _distribute();
    }

    /// @notice Treasury rotation for fee collection only: never gains vault powers.
    function setProtocolFeeRecipient(address nextRecipient)
        external onlyGovernance ready nonReentrant
    {
        _settleRecipientChange(nextRecipient);
        address previous = protocolRecipient;
        protocolRecipient = nextRecipient;
        emit ProtocolFeeRecipientChanged(previous, nextRecipient);
    }

    /// @notice Change the CurveYield fee-only governance key without upgrading code.
    function transferGovernance(address nextGovernance) external onlyGovernance {
        if (nextGovernance == address(0)) revert InvalidAddress();
        address previous = governance;
        governance = nextGovernance;
        emit GovernanceTransferred(previous, nextGovernance);
    }

    /// @notice Operator's annualized management fee, also charged in losses or flat returns.
    /// @dev Hard-capped together with CurveYield's annualized TVL fee at Morpho's 5% limit.
    function setOperatorManagementFee(uint256 newOperatorAnnualWad)
        external onlyOperator ready nonReentrant
    {
        uint256 newTotal = managementAnnualFor(newOperatorAnnualWad);
        uint256 oldAnnual = _operatorManagementFeeAnnualWad;
        if (oldAnnual == newOperatorAnnualWad) return;
        uint256 oldTotal = managementAnnualFor(oldAnnual);
        _distribute();
        _setVaultManagementFee(newTotal);
        _managementFeeRemainder = _rebaseRemainder(_managementFeeRemainder, oldTotal, newTotal);
        _operatorManagementFeeAnnualWad = uint64(newOperatorAnnualWad);
        emit OperatorManagementFeeUpdated(oldAnnual, newOperatorAnnualWad, newTotal);
    }

    function setOperatorFeeRecipient(address nextRecipient)
        external onlyOperator ready nonReentrant
    {
        _settleRecipientChange(nextRecipient);
        address previous = operatorRecipient;
        operatorRecipient = nextRecipient;
        emit OperatorFeeRecipientChanged(previous, nextRecipient);
    }

    function setOperatorManagementFeeRecipient(address nextRecipient)
        external onlyOperator ready nonReentrant
    {
        _settleRecipientChange(nextRecipient);
        address previous = managementOperatorRecipient;
        managementOperatorRecipient = nextRecipient;
        emit ManagementOperatorFeeRecipientChanged(previous, nextRecipient);
    }

    /// @notice Two-step rotation of OPERATOR access only. Morpho ownership and
    ///         curatorship remain permanently assigned to this controller.
    function proposeOperator(address nextOperator) external onlyOperator {
        if (nextOperator == address(0)) revert InvalidAddress();
        pendingOperator = nextOperator;
        emit OperatorProposed(nextOperator);
    }

    function acceptOperator() external {
        if (msg.sender != pendingOperator) revert Unauthorized();
        address old = operator;
        operator = msg.sender;
        pendingOperator = address(0);
        emit OperatorUpdated(old, msg.sender);
    }

    function setVaultName(string calldata newName) external onlyOperator ready { vault.setName(newName); }
    function setVaultSymbol(string calldata newSymbol) external onlyOperator ready { vault.setSymbol(newSymbol); }
    function setCurator(address nextCurator) external onlyOperator ready {
        curator = nextCurator;
        emit CuratorChanged(nextCurator);
    }

    function setSentinel(address account, bool allowed) external onlyOperator ready {
        isSentinel[account] = allowed;
        emit SentinelChanged(account, allowed);
    }

    function allocate(address adapter, bytes calldata data, uint256 assets) external onlyAllocator ready {
        vault.allocate(adapter, data, assets);
    }

    function deallocate(address adapter, bytes calldata data, uint256 assets) external ready {
        if (!isAllocator[msg.sender] && !isSentinel[msg.sender]) revert Unauthorized();
        vault.deallocate(adapter, data, assets);
    }

    function setLiquidityAdapterAndData(address adapter, bytes calldata data) external onlyAllocator ready {
        vault.setLiquidityAdapterAndData(adapter, data);
    }

    function setMaxRate(uint256 rate) external onlyAllocator ready { vault.setMaxRate(rate); }

    function multicall(bytes[] calldata data) external {
        for (uint256 i; i < data.length; ++i) {
            (bool success, bytes memory result) = address(this).delegatecall(data[i]);
            if (!success) assembly ("memory-safe") { revert(add(result, 32), mload(result)) }
        }
    }

    /// @notice Stage an explicitly allowlisted Morpho curator operation.
    /// @dev Morpho's own timelock remains authoritative. After it expires, any caller
    ///      can execute the action either on the vault or via executeCuratorAction().
    ///      Controller allocator grants use the controller-only setControllerAllocator(address,bool)
    ///      action selector in the same native queue, without granting a native vault role.
    ///      Fee changes, native role assignments and ownership transfers cannot be submitted.
    function submitCuratorAction(bytes calldata action) external onlyCurator ready {
        _validateCuratorAction(action);
        vault.submit(action);
        emit CuratorActionSubmitted(action);
    }

    function executeCuratorAction(bytes calldata action) external ready {
        _validateCuratorAction(action);
        if (bytes4(action) == bytes4(keccak256("setControllerAllocator(address,bool)"))) {
            uint256 at = vault.executableAt(action);
            if (at == 0 || block.timestamp < at || vault.abdicated(bytes4(action))) revert InvalidOperation();
            vault.revoke(action);
            (address account, bool allowed) = abi.decode(action[4:], (address, bool));
            isAllocator[account] = allowed;
            emit AllocatorChanged(account, allowed);
        } else {
            _callVault(action);
        }
        emit CuratorActionExecuted(action);
    }

    /// @notice Direct, risk-reducing emergency cap decreases permitted to the curator.
    function decreaseCap(bytes calldata action) external onlyCuratorOrSentinel ready {
        if (action.length < 4) revert InvalidOperation();
        bytes4 selector = bytes4(action);
        if (selector != bytes4(keccak256("decreaseAbsoluteCap(bytes,uint256)")) &&
            selector != bytes4(keccak256("decreaseRelativeCap(bytes,uint256)"))) revert InvalidOperation();
        _callVault(action);
    }

    function revokeCuratorAction(bytes calldata action) external onlyCuratorOrSentinel ready {
        vault.revoke(action);
        emit CuratorActionRevoked(action);
    }

    function _validateCuratorAction(bytes calldata action) internal pure {
        if (action.length < 4) revert InvalidOperation();
        bytes4 selector = bytes4(action);
        if (selector == bytes4(keccak256("setControllerAllocator(address,bool)")) ||
            selector == bytes4(keccak256("setAdapterRegistry(address)")) ||
            selector == bytes4(keccak256("setReceiveSharesGate(address)")) ||
            selector == bytes4(keccak256("setSendSharesGate(address)")) ||
            selector == bytes4(keccak256("setReceiveAssetsGate(address)")) ||
            selector == bytes4(keccak256("setSendAssetsGate(address)")) ||
            selector == bytes4(keccak256("addAdapter(address)")) ||
            selector == bytes4(keccak256("removeAdapter(address)")) ||
            selector == bytes4(keccak256("increaseAbsoluteCap(bytes,uint256)")) ||
            selector == bytes4(keccak256("increaseRelativeCap(bytes,uint256)")) ||
            selector == bytes4(keccak256("setForceDeallocatePenalty(address,uint256)"))) return;

        if (selector == bytes4(keccak256("increaseTimelock(bytes4,uint256)")) ||
            selector == bytes4(keccak256("decreaseTimelock(bytes4,uint256)")) ||
            selector == IVaultV2CY.abdicate.selector) {
            bytes4 target = bytes4(action[4:8]);
            // Preserve the existing permanent protocol-fee configuration boundary.
            if (target == IVaultV2CY.setPerformanceFee.selector ||
                target == IVaultV2CY.setPerformanceFeeRecipient.selector ||
                target == IVaultV2CY.setManagementFee.selector ||
                target == IVaultV2CY.setManagementFeeRecipient.selector) revert InvalidOperation();
            return;
        }
        revert InvalidOperation();
    }

    /// @notice Read the native vault ABI without duplicating its view functions.
    function readVault(bytes calldata data) external view returns (bytes memory) {
        (bool ok, bytes memory result) = address(vault).staticcall(data);
        if (!ok) revert VaultOperationFailed(result);
        return result;
    }

    function _callVault(bytes calldata data) internal {
        (bool ok, bytes memory result) = address(vault).call(data);
        if (!ok) revert VaultOperationFailed(result);
    }
}

/// @notice Deploy one immutable controller and its native Morpho vault atomically.
contract CurveYieldProtectedVaultFactory {
    address public immutable protocolTreasury;
    uint256 public immutable maxVaultCreationFeeWei;

    ITaxVaultFactoryCY public immutable taxVaultFactory;
    address public immutable controllerImplementation;

    event TaxedVaultCreated(address indexed vault, address indexed controller, address indexed taxVault,
        uint256 depositFeeBps, uint256 withdrawalFeeBps);

    constructor(address _protocolTreasury, uint256 _maxVaultCreationFeeWei, address _taxVaultFactory) {
        protocolTreasury = _protocolTreasury;
        maxVaultCreationFeeWei = _maxVaultCreationFeeWei;
        taxVaultFactory = ITaxVaultFactoryCY(_taxVaultFactory);
        controllerImplementation = address(new CurveYieldProtectedVaultController(address(this), _protocolTreasury, _maxVaultCreationFeeWei));
    }

    function _newController() private returns (CurveYieldProtectedVaultController c) {
        c = CurveYieldProtectedVaultController(Clones.clone(controllerImplementation));
        c.initializeController();
    }

    function createVault(
        address asset,
        address controllerOwner,
        address curator,
        address allocator,
        address sentinel,
        address performanceFeeRecipient,
        address managementFeeRecipient,
        uint256 performanceFeeWad,
        uint256 managementFeeAnnualWad,
        string calldata name,
        string calldata symbol,
        bytes32 salt
    ) external payable returns (address vault, address controller) {
        CurveYieldProtectedVaultController c = _newController();
        controller = address(c);
        vault = c.createVault{value: msg.value}(
            asset, controllerOwner, curator, allocator, sentinel,
            performanceFeeRecipient, managementFeeRecipient, performanceFeeWad,
            managementFeeAnnualWad, name, symbol, salt
        );
    }

    struct TaxedVaultConfig {
        address asset;
        address controllerOwner;
        address curator;
        address allocator;
        address sentinel;
        address performanceFeeRecipient;
        address managementFeeRecipient;
        uint256 performanceFeeWad;
        uint256 managementFeeAnnualWad;
        string name;
        string symbol;
        bytes32 salt;
        uint256 depositFeeBps;
        uint256 withdrawalFeeBps;
    }

    /// @notice Atomically create a Morpho vault, its tax wrapper and their common controller.
    function createTaxedVault(TaxedVaultConfig calldata cfg)
        external payable returns (address vault, address controller, address taxVault)
    {
        CurveYieldProtectedVaultController c = _newController();
        controller = address(c);
        vault = IVaultV2FactoryCY(c.MORPHO_VAULT_V2_FACTORY_FRAXTAL()).createVaultV2(
            address(this), cfg.asset, keccak256(abi.encode(controller, cfg.salt))
        );
        taxVault = taxVaultFactory.createVault(
            vault, cfg.name, cfg.symbol, cfg.depositFeeBps, cfg.withdrawalFeeBps, controller
        );

        IVaultV2CY v = IVaultV2CY(vault);
        v.setCurator(address(this));
        v.submit(abi.encodeCall(IVaultV2CY.setSendAssetsGate, (controller)));
        v.setSendAssetsGate(controller);
        v.submit(abi.encodeCall(IVaultV2CY.abdicate, (IVaultV2CY.setSendAssetsGate.selector)));
        v.abdicate(IVaultV2CY.setSendAssetsGate.selector);
        v.setCurator(address(0));
        v.setOwner(controller);

        c.prepareTaxedVault(vault, taxVault);
        c.createVault{value: msg.value}(
            cfg.asset, cfg.controllerOwner, cfg.curator, cfg.allocator, cfg.sentinel,
            cfg.performanceFeeRecipient, cfg.managementFeeRecipient, cfg.performanceFeeWad,
            cfg.managementFeeAnnualWad, cfg.name, cfg.symbol, cfg.salt
        );
        emit TaxedVaultCreated(vault, controller, taxVault, cfg.depositFeeBps, cfg.withdrawalFeeBps);
    }
}
