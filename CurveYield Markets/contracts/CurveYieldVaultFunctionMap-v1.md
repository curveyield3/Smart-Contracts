# CurveYield Vault Function Correspondence v1

Source candidate: [CurveYieldProtectedVaultFactory-v2.sol](https://github.com/curveyield3/Smart-Contracts/blob/6a856cb5d3332b86a5bcf450bf322cb0c040dc94/CurveYield%20Markets/contracts/CurveYieldProtectedVaultFactory-v2.sol).
Native ABI: [verified Fraxtal VaultV2](https://fraxscan.com/address/0xa9d7ec2b070564c787dcf702f9d1e962819d6084#code), chain 252. 97 functions, including inherited ERC-20/ERC-4626 functions. Static source mapping; not a claim of runtime qualification.

`readVault(bytes)` accepts ABI-encoded native calldata and returns ABI-encoded return data. Curator actions encode the exact listed vault signature except for controller-only allocator grants. Native user operations must retain the user's caller identity and therefore use the vault returned by `vault()` directly. The controller never forwards native ownership or curator transfers, native fee-recipient changes, or arbitrary state-changing calls. Operator fees remain subject to existing v8 protocol fees and custody. For controller allocator grants, use the synthetic action selector for timelocks/abdication and encoded action for executableAt/revoke.

| Native VaultV2 function | Controller correspondence / exact route |
|---|---|
| `DOMAIN_SEPARATOR()` | readVault(bytes), encoding DOMAIN_SEPARATOR() |
| `_totalAssets()` | readVault(bytes), encoding _totalAssets() |
| `abdicate(bytes4)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding abdicate(bytes4) |
| `abdicated(bytes4)` | readVault(bytes), encoding abdicated(bytes4) |
| `absoluteCap(bytes32)` | readVault(bytes), encoding absoluteCap(bytes32) |
| `accrueInterest()` | vault() → native accrueInterest() directly (no controller write wrapper) |
| `accrueInterestView()` | readVault(bytes), encoding accrueInterestView() |
| `adapterRegistry()` | readVault(bytes), encoding adapterRegistry() |
| `adapters(uint256)` | readVault(bytes), encoding adapters(uint256) |
| `adaptersLength()` | readVault(bytes), encoding adaptersLength() |
| `addAdapter(address)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding addAdapter(address) |
| `allocate(address,bytes,uint256)` | allocate(address,bytes,uint256) |
| `allocation(bytes32)` | readVault(bytes), encoding allocation(bytes32) |
| `allowance(address,address)` | readVault(bytes), encoding allowance(address,address) |
| `approve(address,uint256)` | vault() → native approve(address,uint256) directly (no controller write wrapper) |
| `asset()` | readVault(bytes), encoding asset() |
| `balanceOf(address)` | readVault(bytes), encoding balanceOf(address) |
| `canReceiveAssets(address)` | readVault(bytes), encoding canReceiveAssets(address) |
| `canReceiveShares(address)` | readVault(bytes), encoding canReceiveShares(address) |
| `canSendAssets(address)` | readVault(bytes), encoding canSendAssets(address) |
| `canSendShares(address)` | readVault(bytes), encoding canSendShares(address) |
| `convertToAssets(uint256)` | readVault(bytes), encoding convertToAssets(uint256) |
| `convertToShares(uint256)` | readVault(bytes), encoding convertToShares(uint256) |
| `curator()` | curator() (controller curator); readVault(bytes) (native curator) |
| `deallocate(address,bytes,uint256)` | deallocate(address,bytes,uint256) |
| `decimals()` | readVault(bytes), encoding decimals() |
| `decreaseAbsoluteCap(bytes,uint256)` | decreaseCap(bytes), encoding decreaseAbsoluteCap(bytes,uint256) |
| `decreaseRelativeCap(bytes,uint256)` | decreaseCap(bytes), encoding decreaseRelativeCap(bytes,uint256) |
| `decreaseTimelock(bytes4,uint256)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding decreaseTimelock(bytes4,uint256) |
| `deposit(uint256,address)` | vault() → native deposit(uint256,address) directly (no controller write wrapper) |
| `executableAt(bytes)` | readVault(bytes), encoding executableAt(bytes) |
| `firstTotalAssets()` | readVault(bytes), encoding firstTotalAssets() |
| `forceDeallocate(address,bytes,uint256,address)` | vault() → native forceDeallocate(address,bytes,uint256,address) directly (no controller write wrapper) |
| `forceDeallocatePenalty(address)` | readVault(bytes), encoding forceDeallocatePenalty(address) |
| `increaseAbsoluteCap(bytes,uint256)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding increaseAbsoluteCap(bytes,uint256) |
| `increaseRelativeCap(bytes,uint256)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding increaseRelativeCap(bytes,uint256) |
| `increaseTimelock(bytes4,uint256)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding increaseTimelock(bytes4,uint256) |
| `isAdapter(address)` | readVault(bytes), encoding isAdapter(address) |
| `isAllocator(address)` | isAllocator(address) (controller role); readVault(bytes) (native role) |
| `isSentinel(address)` | isSentinel(address) (controller role); readVault(bytes) (native role) |
| `lastUpdate()` | readVault(bytes), encoding lastUpdate() |
| `liquidityAdapter()` | readVault(bytes), encoding liquidityAdapter() |
| `liquidityData()` | readVault(bytes), encoding liquidityData() |
| `managementFee()` | readVault(bytes), encoding managementFee() |
| `managementFeeRecipient()` | managementOperatorRecipient() (operator payout); readVault(bytes) (native custody) |
| `maxDeposit(address)` | readVault(bytes), encoding maxDeposit(address) |
| `maxMint(address)` | readVault(bytes), encoding maxMint(address) |
| `maxRate()` | readVault(bytes), encoding maxRate() |
| `maxRedeem(address)` | readVault(bytes), encoding maxRedeem(address) |
| `maxWithdraw(address)` | readVault(bytes), encoding maxWithdraw(address) |
| `mint(uint256,address)` | vault() → native mint(uint256,address) directly (no controller write wrapper) |
| `multicall(bytes[])` | multicall(bytes[]) for controller operations; native multicall(bytes[]) for user operations |
| `name()` | readVault(bytes), encoding name() |
| `nonces(address)` | readVault(bytes), encoding nonces(address) |
| `owner()` | operator() (controller owner); readVault(bytes) (native owner) |
| `performanceFee()` | readVault(bytes), encoding performanceFee() |
| `performanceFeeRecipient()` | operatorRecipient() (operator payout); readVault(bytes) (native custody) |
| `permit(address,address,uint256,uint256,uint8,bytes32,bytes32)` | vault() → native permit(address,address,uint256,uint256,uint8,bytes32,bytes32) directly (no controller write wrapper) |
| `previewDeposit(uint256)` | readVault(bytes), encoding previewDeposit(uint256) |
| `previewMint(uint256)` | readVault(bytes), encoding previewMint(uint256) |
| `previewRedeem(uint256)` | readVault(bytes), encoding previewRedeem(uint256) |
| `previewWithdraw(uint256)` | readVault(bytes), encoding previewWithdraw(uint256) |
| `receiveAssetsGate()` | readVault(bytes), encoding receiveAssetsGate() |
| `receiveSharesGate()` | readVault(bytes), encoding receiveSharesGate() |
| `redeem(uint256,address,address)` | vault() → native redeem(uint256,address,address) directly (no controller write wrapper) |
| `relativeCap(bytes32)` | readVault(bytes), encoding relativeCap(bytes32) |
| `removeAdapter(address)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding removeAdapter(address) |
| `revoke(bytes)` | revokeCuratorAction(bytes) |
| `sendAssetsGate()` | readVault(bytes), encoding sendAssetsGate() |
| `sendSharesGate()` | readVault(bytes), encoding sendSharesGate() |
| `setAdapterRegistry(address)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding setAdapterRegistry(address) |
| `setCurator(address)` | setCurator(address) — controller role only |
| `setForceDeallocatePenalty(address,uint256)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding setForceDeallocatePenalty(address,uint256) |
| `setIsAllocator(address,bool)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding setControllerAllocator(address,bool) — controller role only |
| `setIsSentinel(address,bool)` | setSentinel(address,bool) — controller role only |
| `setLiquidityAdapterAndData(address,bytes)` | setLiquidityAdapterAndData(address,bytes) |
| `setManagementFee(uint256)` | setOperatorManagementFee(uint256) — annual WAD, converted to native per-second rate |
| `setManagementFeeRecipient(address)` | setOperatorManagementFeeRecipient(address) — management share payout only |
| `setMaxRate(uint256)` | setMaxRate(uint256) |
| `setName(string)` | setVaultName(string) |
| `setOwner(address)` | proposeOperator(address) → acceptOperator() — controller ownership only |
| `setPerformanceFee(uint256)` | setOperatorPerformanceFee(uint256) |
| `setPerformanceFeeRecipient(address)` | setOperatorFeeRecipient(address) — performance share payout only |
| `setReceiveAssetsGate(address)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding setReceiveAssetsGate(address) |
| `setReceiveSharesGate(address)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding setReceiveSharesGate(address) |
| `setSendAssetsGate(address)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding setSendAssetsGate(address) |
| `setSendSharesGate(address)` | submitCuratorAction(bytes) → executeCuratorAction(bytes), encoding setSendSharesGate(address) |
| `setSymbol(string)` | setVaultSymbol(string) |
| `submit(bytes)` | submitCuratorAction(bytes) |
| `symbol()` | readVault(bytes), encoding symbol() |
| `timelock(bytes4)` | readVault(bytes), encoding timelock(bytes4) |
| `totalAssets()` | readVault(bytes), encoding totalAssets() |
| `totalSupply()` | readVault(bytes), encoding totalSupply() |
| `transfer(address,uint256)` | vault() → native transfer(address,uint256) directly (no controller write wrapper) |
| `transferFrom(address,address,uint256)` | vault() → native transferFrom(address,address,uint256) directly (no controller write wrapper) |
| `virtualShares()` | readVault(bytes), encoding virtualShares() |
| `withdraw(uint256,address,address)` | vault() → native withdraw(uint256,address,address) directly (no controller write wrapper) |

**Accrual:** controller `distribute()` also accrues interest, but changes fee share balances, so it is not an exact substitute for native `accrueInterest()`.
