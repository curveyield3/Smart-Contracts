# cyvbWBTC Katana — operational contract inventory v2

**Verification snapshot:** 2026-11-01, after Etherscan API V2 source publication. **Network:** Katana mainnet (chain ID 747474).
**Root live vault:** `0xbfc4f3e84637c67dba95b856fcb1a4d98dbdcd3e` — `name() = CurveYield vbWBTC`, `symbol() = cyvbWBTC`, `asset() = 0x0913da6da4b42f538b445599b46bb4622342cf52`.

> **Result: 50 unique identified deployed contract addresses; 6 remain unverified on KatanaScan; 44 verified (6 newly verified in this update).** These 50 include shared protocol implementations, the root vault clone, and the factory-created nested cyvbUSDC vault. They do not include bytes32 market IDs, nonexistent contracts, historical removed fuses, unknown transient counterparties, or every recursively reachable external module.

## Remaining unverified contracts — priority source-recovery list (6)

| Unverified contract | Address | Source recovery | KatanaScan |
|---|---|---|---|
| Custom withdrawal manager | `0xb15ea091a73c7ed0755bc0cc872a3598c53dd562` | Likely `CyvbWbtcWithdrawManager_v1.sol`; deployment-version comparison required | [Unverified](https://katanascan.com/address/0xb15ea091a73c7ed0755bc0cc872a3598c53dd562#code) |
| Custom f(x) / Morpho strategy fuse (market 7) | `0x40036425f36149b5c6e12d371620aae1bc693275` | Likely `FxMintCyvbWbtcFuse_v13.sol`; configuration/bytecode differ from GitHub revision | [Unverified](https://katanascan.com/address/0x40036425f36149b5c6e12d371620aae1bc693275#code) |
| Additional vbWBTC token; Morpho market collateral | `0x0de355cce7b9a95d7904827377c5bf292435a315` | No source match established; distinct deployed vbWBTC-denominated token | [Unverified](https://katanascan.com/address/0x0de355cce7b9a95d7904827377c5bf292435a315#code) |
| Additional fxUSD token; Morpho market loan asset | `0xf6870cda4a368a837160145665c54b68fc83b797` | No source match established; distinct deployed fxUSD-denominated token | [Unverified](https://katanascan.com/address/0xf6870cda4a368a837160145665c54b68fc83b797#code) |
| Nested cyvbUSDC price feed | `0x5b8607ca98f8428e8f17ad095c3b7d7fe05e63a2` | No matching local source file established | [Unverified](https://katanascan.com/address/0x5b8607ca98f8428e8f17ad095c3b7d7fe05e63a2#code) |
| Morpho fxUSD/vbWBTC market oracle | `0x7506fced27b1d62bf5860da65dc75672cbedeb6c` | No matching local source file established | [Unverified](https://katanascan.com/address/0x7506fced27b1d62bf5860da65dc75672cbedeb6c#code) |

### Classification method

Visited the actual KatanaScan `#code` tab of each address via connected Opera browser. **Unverified** means KatanaScan offers **“Verify and Publish”** without published Solidity source; **Verified** means KatanaScan displays its contract name/source and compiler match. For shared IPOR/f(x) contracts, direct verification established during the parallel cyvbETH inventory was reused when the exact deployed address matched. Temporary KatanaScan tab-loading failures were retried or cross-checked against previous direct verification; they are not counted as evidence of unverified source.

### Live fuse and substrate configuration

- `getFuses()` returns exactly **four execution fuses** (see section B).
- The vault balance-fuse reader returns exactly **three balance fuses** for market IDs `uint256.max`, `7`, and `14`.
- `getInstantWithdrawalFuses()` returns exactly **one fuse**: `0x40036425f36149b5c6e12d371620aae1bc693275`.
- `RewardsClaimManager.getRewardsFuses()` returns an **empty** array; no currently registered rewards claim fuse.
- `getPreHookSelectors()` returns an **empty** array.
- `getMarketSubstrates(7)` returns one exact bytes32 entry: `0x000000000000000000000000df9cbcb8b57a031e91cae673a6a5786d85ce2ec5` — nested cyvbUSDC vault.
- `getMarketSubstrates(14)` returns one exact bytes32 Morpho Blue market ID: `0xb3e4e34f40ade271b92919cdcf9fcf404a891fb095deb39265f9da01942793ed`.
- Morpho `idToMarketParams` for the above ID resolves loan token `0xf6870cda4a368a837160145665c54b68fc83b797`, collateral token `0x0de355cce7b9a95d7904827377c5bf292435a315`, oracle `0x7506fced27b1d62bf5860da65dc75672cbedeb6c`, zero IRM, and LLTV approximately 98%. The market ID is **not a contract address**.
- The withdrawal manager was read from the corrected IPOR `PlasmaVaultStorageLib.WITHDRAW_MANAGER` slot `0x465d2ff0062318fe6f4c7e9ac78cfcd70bc86a1d992722875ef83a9770513100`. `strategyFuse()` points at the custom fuse, and the withdraw window is 604800 seconds (7 days).

## Full contract inventory — all 50 addresses

### A. Vault and operational managers (9)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| cyvbWBTC IPOR Fusion PlasmaVault (factory clone) | `0xbfc4f3e84637c67dba95b856fcb1a4d98dbdcd3e` | [Verified](https://katanascan.com/address/0xbfc4f3e84637c67dba95b856fcb1a4d98dbdcd3e#code) | Root name CurveYield vbWBTC; symbol cyvbWBTC |
| Access Manager (clone) | `0xc7a910512e398f1d4d0019a9d030c9d5be11a287` | [Verified](https://katanascan.com/address/0xc7a910512e398f1d4d0019a9d030c9d5be11a287#code) | Vault.getAccessManagerAddress() |
| Rewards Claim Manager (clone) | `0x38ef001b228eb678de4e48b73fea2ca30869f548` | [Verified](https://katanascan.com/address/0x38ef001b228eb678de4e48b73fea2ca30869f548#code) | Vault.getRewardsClaimManagerAddress(); zero registered reward fuses |
| Price Manager (clone) | `0x459d12701f88ce8dcc49c24a9fa747c5fe07e3d7` | [Verified](https://katanascan.com/address/0x459d12701f88ce8dcc49c24a9fa747c5fe07e3d7#code) | Vault.getPriceOracleMiddleware(); 9 configured price assets |
| Custom withdrawal manager | `0xb15ea091a73c7ed0755bc0cc872a3598c53dd562` | [Unverified](https://katanascan.com/address/0xb15ea091a73c7ed0755bc0cc872a3598c53dd562#code) | Vault corrected withdraw-manager storage slot; strategyFuse() resolves to 0x40036425... |
| Fee Manager | `0xc9c565954a05503c42a4b1a8a6ceec97ea5ae305` | [Verified](https://katanascan.com/address/0xc9c565954a05503c42a4b1a8a6ceec97ea5ae305#code) | Embedded in both FeeAccount bytecodes |
| Management-fee account | `0xdf3123247d2e32ac99ff4f0a3c668af5e90d325a` | [Verified](https://katanascan.com/address/0xdf3123247d2e32ac99ff4f0a3c668af5e90d325a#code) | Vault.getManagementFeeData() |
| Performance-fee account | `0x36ec91f0f4c3e167bc341d4a40e5926e137078cf` | [Verified](https://katanascan.com/address/0x36ec91f0f4c3e167bc341d4a40e5926e137078cf#code) | Vault.getPerformanceFeeData() |
| Shared IPOR price oracle middleware (proxy) | `0x700bad7fa21147fc341ef0706cce53253ed15494` | [Verified](https://katanascan.com/address/0x700bad7fa21147fc341ef0706cce53253ed15494#code) | Price Manager.getPriceOracleMiddleware() |

### B. Registered execution and balance fuses (7)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| BurnRequestFeeFuse (execution; sentinel market) | `0x44d368e85f419c59ac01b7270d234d8bf19df36e` | [Verified](https://katanascan.com/address/0x44d368e85f419c59ac01b7270d234d8bf19df36e#code) | getFuses()[0] |
| Custom f(x) / Morpho strategy fuse (market 7) | `0x40036425f36149b5c6e12d371620aae1bc693275` | [Unverified](https://katanascan.com/address/0x40036425f36149b5c6e12d371620aae1bc693275#code) | getFuses()[1]; sole instant-withdrawal fuse; MARKET_ID=7 |
| Morpho Borrow Fuse (market 14) | `0x08095aef82a5b33b5b478d254052618a5366cd78` | [Verified](https://katanascan.com/address/0x08095aef82a5b33b5b478d254052618a5366cd78#code) | getFuses()[2]; KatanaScan source identifies MorphoBorrowFuse |
| Morpho action fuse (market 14) | `0xda9a20690a185daa3b0fd198c6232234835b6929` | [Verified](https://katanascan.com/address/0xda9a20690a185daa3b0fd198c6232234835b6929#code) | getFuses()[3]; exact class not reconfirmed |
| BurnRequestFee Balance Fuse (sentinel market) | `0xe3e28f04499470bac1dac842aee424a185d14d42` | [Verified](https://katanascan.com/address/0xe3e28f04499470bac1dac842aee424a185d14d42#code) | Vault readMarketIdsAndFuseAddressesForBalanceFuses() |
| ERC20 Balance Fuse (market 7) | `0xb81c00eb71a3d629e6f7ba66a26218c418d438b8` | [Verified](https://katanascan.com/address/0xb81c00eb71a3d629e6f7ba66a26218c418d438b8#code) | Vault balance-fuse reader; distinct from cyvbETH market-7 balance fuse |
| Morpho Balance Fuse (market 14) | `0x83790d83c23461cd22429276406c4f09db885a85` | [Verified](https://katanascan.com/address/0x83790d83c23461cd22429276406c4f09db885a85#code) | Vault balance-fuse reader |

### C. Nine price-configured assets / market tokens (9)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| vbWBTC, vault underlying | `0x0913da6da4b42f538b445599b46bb4622342cf52` | [Verified](https://katanascan.com/address/0x0913da6da4b42f538b445599b46bb4622342cf52#code) | Vault.asset() / first configured asset |
| fxMINT-vbWBTC collateral indicator | `0xb1896036c9c95844bfc2c87620306ea1c55f7500` | [Verified](https://katanascan.com/address/0xb1896036c9c95844bfc2c87620306ea1c55f7500#code) | Configured price asset; symbol fxMINT-vbWBTC |
| fxBASE-TVL earn indicator | `0xa962bf3430845e1ce135c78c99710f70d4f616bf` | [Verified](https://katanascan.com/address/0xa962bf3430845e1ce135c78c99710f70d4f616bf#code) | Configured price asset; symbol fxBASE-TVL |
| cyvbUSDC-TVL indicator | `0x52194120f5ca81f5f8a5af2af5c87872ef38a85a` | [Verified](https://katanascan.com/address/0x52194120f5ca81f5f8a5af2af5c87872ef38a85a#code) | Configured price asset; symbol cyvbUSDC-TVL |
| fxUSD-DEBT indicator | `0xe8bf42675948d4079a2944af2c09823223c35c51` | [Verified](https://katanascan.com/address/0xe8bf42675948d4079a2944af2c09823223c35c51#code) | Configured price asset; symbol fxUSD-DEBT |
| Additional vbWBTC token; Morpho market collateral | `0x0de355cce7b9a95d7904827377c5bf292435a315` | [Unverified](https://katanascan.com/address/0x0de355cce7b9a95d7904827377c5bf292435a315#code) | Configured price asset; Morpho idToMarketParams() collateralToken |
| Additional fxUSD token; Morpho market loan asset | `0xf6870cda4a368a837160145665c54b68fc83b797` | [Unverified](https://katanascan.com/address/0xf6870cda4a368a837160145665c54b68fc83b797#code) | Configured price asset; Morpho idToMarketParams() loanToken; distinct from 0x4c03... |
| vbUSDC / Katana USDC underlying | `0x203a662b0bd271a6ed5a60edfbd04bfce608fd36` | [Verified](https://katanascan.com/address/0x203a662b0bd271a6ed5a60edfbd04bfce608fd36#code) | Configured price asset; symbol vbUSDC |
| Nested cyvbUSDC vault (factory clone) | `0xdf9cbcb8b57a031e91cae673a6a5786d85ce2ec5` | [Verified](https://katanascan.com/address/0xdf9cbcb8b57a031e91cae673a6a5786d85ce2ec5#code) | Configured price asset and market-7 substrate |

### D. Price feeds (4)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| vbWBTC / fxMINT-vbWBTC price feed | `0x30fb2371f4947c02167b5ace0ff8c50d2b5a0863` | [Verified](https://katanascan.com/address/0x30fb2371f4947c02167b5ace0ff8c50d2b5a0863#code) | Used for vbWBTC and collateral indicator |
| One-wei or dollar indicator feed | `0x555bb9e1006747017ce52621cb6f26b73250740c` | [Verified](https://katanascan.com/address/0x555bb9e1006747017ce52621cb6f26b73250740c#code) | Used for fxBASE-TVL and fxUSD-DEBT; do not assume exact valuation from label |
| Shared fixed USD feed | `0x64518f821cd07a9471711eba5d8fef9c75063b01` | [Verified](https://katanascan.com/address/0x64518f821cd07a9471711eba5d8fef9c75063b01#code) | Used for cyvbUSDC-TVL, Morpho fxUSD, vbUSDC |
| Nested cyvbUSDC price feed | `0x5b8607ca98f8428e8f17ad095c3b7d7fe05e63a2` | [Unverified](https://katanascan.com/address/0x5b8607ca98f8428e8f17ad095c3b7d7fe05e63a2#code) | Configured for nested cyvbUSDC |

### E. Morpho market dependencies (2)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| Morpho Blue singleton | `0xd50f2dfffd62f94ee4aed9ca05c61d0753268abc` | [Verified](https://katanascan.com/address/0xd50f2dfffd62f94ee4aed9ca05c61d0753268abc#code) | idToMarketParams() confirmed market parameters |
| Morpho fxUSD/vbWBTC market oracle | `0x7506fced27b1d62bf5860da65dc75672cbedeb6c` | [Unverified](https://katanascan.com/address/0x7506fced27b1d62bf5860da65dc75672cbedeb6c#code) | Returned by Morpho idToMarketParams() |

### F. Direct f(x) protocol integrations (7)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| f(x) fxUSD token | `0x4c03ff0f44a55e7098a09016e02a01d3cdc2fdf9` | [Verified](https://katanascan.com/address/0x4c03ff0f44a55e7098a09016e02a01d3cdc2fdf9#code) | Embedded in strategy fuse runtime; distinct from 0xf687... |
| f(x) vbWBTC long pool / proxy | `0x49150f136c5a5af361ecb06cb38a6205461e33cd` | [Verified](https://katanascan.com/address/0x49150f136c5a5af361ecb06cb38a6205461e33cd#code) | Embedded in strategy fuse runtime and deploy-script FX_POOL |
| f(x) pool manager / proxy | `0x27b3ee81df2dd7356d5ac282e2416991a616f96a` | [Verified](https://katanascan.com/address/0x27b3ee81df2dd7356d5ac282e2416991a616f96a#code) | Embedded in strategy fuse runtime |
| fxBASE token / proxy | `0xde2e0736ee813c425b0ee1a6e0627233b3b1eef8` | [Verified](https://katanascan.com/address/0xde2e0736ee813c425b0ee1a6e0627233b3b1eef8#code) | Embedded in strategy fuse runtime; earn leg |
| fxBASE gauge / proxy | `0x76a84525c5f61136cf562dc1bd5abb19fb8b53fc` | [Verified](https://katanascan.com/address/0x76a84525c5f61136cf562dc1bd5abb19fb8b53fc#code) | Earn gauge; embedded in strategy fuse runtime |
| CurveYield swap router | `0x01f9894f92ea9224fecc8c35482e20a05de13582` | [Verified](https://katanascan.com/address/0x01f9894f92ea9224fecc8c35482e20a05de13582#code) | Embedded in strategy fuse runtime; configured in deployed script |
| f(x) pool price oracle | `0x8244bdfb7e7fa52e05b725e6d5fbc2bcaeafc52b` | [Verified](https://katanascan.com/address/0x8244bdfb7e7fa52e05b725e6d5fbc2bcaeafc52b#code) | Deploy script FX_PRICE_ORACLE; feed dependency |

### G. Shared IPOR implementation contracts (6)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| PlasmaVault clone implementation | `0xe0873c4f498ad4fd3ba9515ee69c545be084a3b8` | [Verified](https://katanascan.com/address/0xe0873c4f498ad4fd3ba9515ee69c545be084a3b8#code) | Decoded EIP-1167 root clone target |
| PlasmaVaultBase helper | `0x6d73e66a5486c8aa7dd8a3231f89087ce1d74b49` | [Verified](https://katanascan.com/address/0x6d73e66a5486c8aa7dd8a3231f89087ce1d74b49#code) | Vault.PLASMA_VAULT_BASE() |
| Access Manager clone implementation | `0x8b86d30814f261630511f68948aca1ad28772522` | [Verified](https://katanascan.com/address/0x8b86d30814f261630511f68948aca1ad28772522#code) | Decoded EIP-1167 clone target |
| Rewards Manager clone implementation | `0xc211159ceb30aa14c8df862f20534b4802033cd5` | [Verified](https://katanascan.com/address/0xc211159ceb30aa14c8df862f20534b4802033cd5#code) | Decoded EIP-1167 clone target |
| Price Manager clone implementation | `0xa3f2c6261b594a64252f772282a7c25d00812d9a` | [Verified](https://katanascan.com/address/0xa3f2c6261b594a64252f772282a7c25d00812d9a#code) | Decoded EIP-1167 clone target |
| IPOR price middleware implementation | `0x52d2cc2c3c5fdd939e3cc148f10f8df0dffc05d7` | [Verified](https://katanascan.com/address/0x52d2cc2c3c5fdd939e3cc148f10f8df0dffc05d7#code) | EIP-1967 implementation slot for shared pricing proxy |

### H. f(x) and vbWBTC proxy implementations (6)

| Contract / role | Address | KatanaScan publication | Grounding |
|---|---|---|---|
| f(x) fxUSD proxy implementation | `0xa61174248c8a649c80c964fdb670a603b2748247` | [Verified](https://katanascan.com/address/0xa61174248c8a649c80c964fdb670a603b2748247#code) | EIP-1967 slot of 0x4c03... |
| f(x) vbWBTC long pool proxy implementation | `0x591044203a4af217e31f210a26cf57575cc66230` | [Verified](https://katanascan.com/address/0x591044203a4af217e31f210a26cf57575cc66230#code) | EIP-1967 slot of 0x49150... |
| f(x) pool manager proxy implementation | `0x06727c93ce6b42f265a5be51872897b9c952356b` | [Verified](https://katanascan.com/address/0x06727c93ce6b42f265a5be51872897b9c952356b#code) | EIP-1967 slot of 0x27b3... |
| fxBASE token proxy implementation | `0x25c726355abd96201c2eff0fddf1e47ecaeac82f` | [Verified](https://katanascan.com/address/0x25c726355abd96201c2eff0fddf1e47ecaeac82f#code) | EIP-1967 slot of 0xde2e... |
| fxBASE gauge proxy implementation | `0xbf0b85df2a92d84634cef31e7245c16e530d0586` | [Verified](https://katanascan.com/address/0xbf0b85df2a92d84634cef31e7245c16e530d0586#code) | EIP-1967 slot of 0x76a... |
| vbWBTC underlying proxy implementation | `0x58bb667d48152c1931cc1a2bf84ba6a68b07f2f1` | [Verified](https://katanascan.com/address/0x58bb667d48152c1931cc1a2bf84ba6a68b07f2f1#code) | EIP-1967 slot of 0x0913... |

## GitHub source counterparts and caveats

The live deployment is a strongly related implementation of the user-supplied `cyvbWBTC` source tree; it is **not evidence that the current GitHub HEAD is byte-for-byte identical to every unverified deployed runtime**. Some current file getters are missing from the deployed custom strategy fuse. To publish on KatanaScan, the exact compiler version/settings, source revision, constructor parameters and linked libraries/immutable values must match the deployed contract.

- [Custom strategy fuse Solidity](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/contracts/FxMintCyvbWbtcFuse_v13.sol)
- [Custom withdrawal manager Solidity](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/contracts/CyvbWbtcWithdrawManager_v1.sol)
- [Indicator tokens and one-wei price feed Solidity](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/contracts/CyvbWbtcIndicatorToken_v1.sol)
- [vbWBTC f(x)-compatible price feed Solidity](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/contracts/FxMintVbWbtcPriceFeed_v1.sol)
- [Burn-request-fee fuse port Solidity](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/contracts/IporBurnRequestFeeFuse_v1.sol): present as source, but the vault currently registers the *standard* `0x44d368...` fuse. Do not misrepresent an unlocated port deployment as currently registered.
- [Withdrawal-manager maintenance fuse source](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/contracts/IporUpdateWithdrawManagerFuse_v1.sol): installation-stage helper; it is **not** in the current `getFuses()` array, and an active address was not established.
- [Deployment script](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/script/DeployCyvbWBTC_v15.s.sol): authoritative description of contract types; resulting deployed addresses are generated, not hardcoded.
- [Vault README](https://github.com/curveyield3/Smart-Contracts/blob/main/cyvbWBTC/README_v1.md)

## J. Successful source-verification submissions (new in v2)

All six entries below were submitted through the existing Blockchain Operations Hub Worker to Etherscan API V2 with `chain=katana` (`chainid=747474`). The receipts were checked and returned **`Pass - Verified`**; the verification-status action also independently queried the public source metadata. The source files came directly from `curveyield3/Smart-Contracts`.

| Contract | Address | Source contract | Verification receipt / GUID | Outcome |
|---|---|---|---|---|
| One-wei feed | [`0x555bb9e1006747017ce52621cb6f26b73250740c`](https://katanascan.com/address/0x555bb9e1006747017ce52621cb6f26b73250740c#code) | `CyvbWbtcOneWeiPriceFeed_v1` | `gsl7zcdii71hkvnkcxkqddncseblbl85kxsulu11z2piz5nnqa` | **Verified and published** |
| vbWBTC price feed | [`0x30fb2371f4947c02167b5ace0ff8c50d2b5a0863`](https://katanascan.com/address/0x30fb2371f4947c02167b5ace0ff8c50d2b5a0863#code) | `FxMintVbWbtcPriceFeed_v1` | `xhswd3d9ekcshyywnn4tz8xjhbp53mrew1esdqkpgdefqhjrjd` | **Verified and published** |
| Collateral indicator | [`0xb1896036c9c95844bfc2c87620306ea1c55f7500`](https://katanascan.com/address/0xb1896036c9c95844bfc2c87620306ea1c55f7500#code) | `CyvbWbtcIndicatorToken_v1` | `irin2pjidcey6swnvgjxiydfcvuhkahxkr5rvazqhvc8aiymb2` | **Verified and published** |
| Earn indicator | [`0xa962bf3430845e1ce135c78c99710f70d4f616bf`](https://katanascan.com/address/0xa962bf3430845e1ce135c78c99710f70d4f616bf#code) | `CyvbWbtcIndicatorToken_v1` | `ldyckbmea6wtnekgcfn4smhuqnvvvup76jnfr95udhqtmfzymt` | **Verified and published** |
| cyvbUSDC indicator | [`0x52194120f5ca81f5f8a5af2af5c87872ef38a85a`](https://katanascan.com/address/0x52194120f5ca81f5f8a5af2af5c87872ef38a85a#code) | `CyvbWbtcIndicatorToken_v1` | `xsr8arv4nxfh8hinm4qgq4burawn7apxicxxhyjpjnl7em9ibz` | **Verified and published** |
| Debt indicator | [`0xe8bf42675948d4079a2944af2c09823223c35c51`](https://katanascan.com/address/0xe8bf42675948d4079a2944af2c09823223c35c51#code) | `CyvbWbtcIndicatorToken_v1` | `tw973thwirw8xn9haxkcfpktwuiup41ed8gjpbawelgjtcqxym` | **Verified and published** |

**Verified compiler:** Solidity `v0.8.30+commit.73712a01`; optimizer enabled, **200 runs**; EVM version `cancun`. Constructor parameters for the price feed and indicator instances were recovered from the GitHub deployment script and independently cross-checked against on-chain immutables and names. These were submitted using Etherscan's single-file verification mode. The one-wei feed has no constructor parameters.

### Withdrawal manager — unsuccessful source-match attempts

Contract `0xb15ea091a73c7ed0755bc0cc872a3598c53dd562` remains **unverified**. Its original creation transaction is [`0x461df48c7d52b1dcbc542640241ccb02e3dd7bd3aaef7b4131d0558e5ea2b469`](https://katanascan.com/tx/0x461df48c7d52b1dcbc542640241ccb02e3dd7bd3aaef7b4131d0558e5ea2b469). The constructor args were recovered from that creation bytecode and agree with the repository script (vault address, 604800-second window, 1% instant withdrawal fee, 0.5% request fee). Etherscan rejected two publication submissions using `CyvbWbtcWithdrawManager_v1.sol`:

- Single-file receipt: `mdxzjvahaz9n7eqfwp7puywfxu71zk4kwthngdpba7r1ksecud`
- Standard JSON receipt: `7br9sngi3qp99qwpifm2zs1wfmywuxgv7veuwmauhzbqm1ybvx`

Both returned: **"Fail - Unable to verify. Compiled contract deployment bytecode does NOT match the transaction deployment bytecode."** This is a source/build mismatch, not a successful verification. Do not resubmit an unchanged build or represent it as published source. Other remaining unverified contracts similarly require authoritative matching source and full compiler/deployment settings.

### Worker correction used to enable actual publication

The existing Worker verification POST originally sent Etherscan V2 `chainid` only in the form body, which produced the Etherscan error `Missing or unsupported chainid parameter`. The live Worker was surgically repaired to put `chainid`, module, action and API key in the URL query while keeping source parameters in the POST form body. The Worker still returns the backwards-compatible REST version `v10`; the patched source was deployed as **Worker source v14**. The installed connector and existing RPC/signing/dRPC operations were preserved. No new infrastructure or tests were created.

## Important boundaries

- **Unverified on an explorer** means source is not published/verified *there*. It does not prove source code is unavailable elsewhere, nor prove a contract malicious.
- Six formerly unverified contracts now have **actual KatanaScan-published Solidity source**, with Etherscan GUID acceptance and verification checks. The remaining six deployments lack a confirmed matching source/build package. The current repository source for the custom withdrawal manager has been submitted twice (single-file and Standard JSON) but rejected for a deployment-bytecode mismatch; it must not be called verified.
- Raw strategy fuse bytecode was disassembled at the EVM `PUSH20`/`PUSH32` level to ground fixed address references. Presence of a reference does not mean that route was used in a historical transaction.
- The vault root and nested cyvbUSDC are **factory-generated** instances shown for completeness, not custom non-factory source files.
- This is a bounded, source-grounded live stack: the actively registered fuses, active market substrates, price manager, core managers, directly referenced protocol targets, and proxy implementations. It is not an exhaustive inventory of every external contract reachable through arbitrarily deep execution paths.