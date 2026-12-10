# cyvbWBTC deployed-contract salvage inventory — v1

Evidence collected 2026-11-01 (America/Los_Angeles). Live Katana chain ID 747474. This is a source-recovery inventory, **not** a deployment or source-verification receipt. No contracts were changed, deployed, or verified by this investigation.

- Original IPOR vault: `0xbfc4f3e84637c67dba95b856fcb1a4d98dbdcd3e` — KatanaScan verified `PlasmaVault`, 45-byte EIP-1167 minimal proxy to `0xe0873c4f498ad4fd3ba9515ee69c545be084a3b8`. IPOR core does not need rewriting.
- GitHub: https://github.com/curveyield3/Smart-Contracts/tree/main/cyvbWBTC
- Original factory clone tx: https://katanascan.com/tx/0xd386c073ee0d46fade5fa24821add89ebf096b7c0c944eca7b689edf18e2983d
- Original source: `DeployCyvbWBTC_v15.s.sol` and six custom `.sol` files in `cyvbWBTC/contracts/`. Last relevant source build dated October 4–5, 2026; several changes were deployed later onchain.

## A. Custom Solidity source present in GitHub

| Source file | Role and recovery | Live/original onchain evidence |
|---|---|---|
| `contracts/FxMintCyvbWbtcFuse_v13.sol` | f(x)-based strategy; full original source. **Not** the active Morpho-aware strategy. | Original `0x6d5451a96abe53cef104f6c0a97a8237b4d930b6` unverified; old runtime 18,427 bytes. |
| `contracts/CyvbWbtcWithdrawManager_v1.sol` | Original 1h scheduled withdrawal + fee handler, usable as baseline for later altered version. | Original `0x151a8b871bb9486179ef9d1ddb955eedbefb0133` unverified; runtime 8,432 bytes. Current one is different. |
| `contracts/FxMintVbWbtcPriceFeed_v1.sol` | vbWBTC fxMINT oracle price adapter. | `0x30fb2371f4947c02167b5ace0ff8c50d2b5a0863` **verified**, still price source. |
| `contracts/CyvbWbtcIndicatorToken_v1.sol` | Four original dashboard indicator token instances; also contains `CyvbWbtcOneWeiPriceFeed_v1` source. | Four **verified** indicators `0xb1896036c9c95844bfc2c87620306ea1c55f7500`, `0xa962bf3430845e1ce135c78c99710f70d4f616bf`, `0x52194120f5ca81f5f8a5af2af5c87872ef38a85a`, `0xe8bf42675948d4079a2944af2c09823223c35c51`; one-wei feed **verified** `0x555bb9e1006747017ce52621cb6f26b73250740c`. Market 7 no longer uses these as substrates. |
| `contracts/IporBurnRequestFeeFuse_v1.sol` | Locally modified IPOR fee-burning fuse, original source available. | Original `0x69b7299cd566a21ccb20cc1b79cd120766ff4870` unverified; current fuse registry uses separate **verified upstream** IPOR BurnRequestFeeFuse `0x44d368e85f419c59ac01b7270d234d8bf19df36e`. |
| `contracts/IporUpdateWithdrawManagerFuse_v1.sol` | Maintenance fuse installing custom withdraw manager, original source available. | Original `0xecdaec937a6da7ccab625f9d941ab9ecf4fa2c37` unverified; not in current `getFuses()` list. |

Also recovered: `script/DeployCyvbWBTC_v15.s.sol`, `script/ConfigureCyvbWbtcRoutes_v2.s.sol`, `README_v1.md`, `EARN_POOL_SPEC_v1.md`, build/test records under `test-results/`, and the historical GitHub commits. Source in GitHub does **not** imply its corresponding unverified deployment can already be verified: constructor args, compiler build settings, source remappings and bytecode identity still require matching.

## B. Current live custom components without exact confirmed source

| Priority | Address | Identification, evidence, action |
|---|---|---|
| 1 / **RECREATE** | `0x40036425f36149b5c6e12d371620aae1bc693275` | Active custom **Morpho-aware strategy/instant-withdraw fuse**; `getFuses()` and `getInstantWithdrawalFuses()` both reference it. Unverified, 22,383 bytes. Returns `VAULT()`=original vault, `MORPHO()`=`0xd50f2dfffd62f94ee4aed9ca05c61d0753268abc`, `MARKET_ID()`=7, `CYVBUSDC()`=`0xdf9cbcb8b57a031e91cae673a6a5786d85ce2ec5`, `EARN_BPS()`=0, `EARN_GAUGE()`=`0x76a84525c5f61136cf562dc1bd5abb19fb8b53fc`. **Distinct** from GitHub f(x) v13 (old API getters do not respond, bytecode is larger). Created tx `0x7b2c07dff927d1720ca6ae309f057654345d7771686d3ddec1a2ccebe913fd13`. Must recover exact newer source from another source location or implement Morpho-specific changes using v13 plus audited upstream components. |
| 2 / **RECREATE** | `0xb15ea091a73c7ed0755bc0cc872a3598c53dd562` | Active custom **withdraw manager** from vault's WithdrawManager storage slot. Unverified, 8,605 bytes. Original GitHub source matches an earlier 8,432-byte deployment, not this implementation. Calls: `PLASMA_VAULT()`=vault; `ASSET()`=vbWBTC; `strategyFuse()`=active `0x400...`; `burnFuse()`=zero; `scheduledWithdrawalsEnabled()`=false; withdraw fee 1%; request fee 0.5%; window 604,800 seconds (7 days). Created tx `0x461df48c7d52b1dcbc542640241ccb02e3dd7bd3aaef7b4131d0558e5ea2b469`. Reconstruct the modifications to v1 and verify constructor/config. |
| 3 / **LIKELY REUSABLE** | `0x5b8607ca98f8428e8f17ad095c3b7d7fe05e63a2` | Current unverified **ERC-4626 nested cyvbUSDC price feed**, 1,626 bytes. Getter `vault()` (selector `0xfbfa77cf`) returns `0xdf9cbcb8b57a031e91cae673a6a5786d85ce2ec5`, `decimals()`=18, `latestRoundData()` implemented (direct non-middleware call reverts, consistent with IPOR's middleware-dependent feed). The exact class/interface is available in GitHub at `cyavKAT/ipor-fusion/contracts/price_oracle/price_feed/ERC4626PriceFeed.sol`. Use this **existing IPOR upstream source** and check bytecode match before classifying it as truly missing; may not require any rewrite. Created tx `0x647a3cfec55123d974bcf49879d668620436840240ae0ca93e06efe310d71b2c`, installed via price manager. |

## C. Extra unverified historical components (not active in current vault registry)

| Address | Purpose, disposition |
|---|---|
| `0x7506fced27b1d62bf5860da65dc75672cbedeb6c` | 564-byte Morpho collateral/price-oracle adapter, used by the Morpho market helper below. Exposes a getter returning original vbWBTC oracle feed `0x30fb...`. No source found in `cyvbWBTC`; likely only needed if recreating the Morpho market/oracle. |
| `0xc752bab6997fd6202fecb1233c034cac61d86c77` | 748-byte Morpho market-parameter helper: `loanToken=0xf6870cda4a368a837160145665c54b68fc83b797` (fxUSD), `collateralToken=0x0de355cce7b9a95d7904827377c5bf292435a315` (vbWBTC), `oracle=0x7506...`, `morpho=0xd50f2dfffd62f94ee4aed9ca05c61d0753268abc`, `marketId=0xb3e4e34f40ade271b92919cdcf9fcf404a891fb095deb39265f9da01942793ed`. The Morpho market already exists, so may not need redeploying on Katana. |
| `0x42c367eead691a0587243955dd79599702b5cb38` | 1,770-byte custom balance fuse for market 100001; installed and subsequently removed from vault in tx `0xc36e43820b1727e6dbf04b22be1837fc3d92ca10efb8b125b326af2735590fde`. Obsolete in latest live config. |
| `0xaaf5e0461f1762bce3b556559a197545c7904b3a` | 4,864-byte custom fuse for market 100001, installed previously and removed in tx `0x92cf5c281a7e0d571f77e0ab42513bae1fe2ddad34aafb85cbaf383439448de5`. Obsolete in latest live config. |

Other upstream components are already verified and reusable: IPOR `BurnRequestFeeFuse` (`0x44d3...`), `MorphoBorrowFuse` (`0x08095...`), `MorphoCollateralFuse` (`0xda9a...`), `MorphoBalanceFuse` (`0x83790...`), and `USDPriceFeed` (`0x64518...`). The existing IPOR factory, PlasmaVault core, Morpho core, nested cyvbUSDC and underlying tokens do not need recreating merely to replicate this vault architecture.

## D. Current vault configuration collected via RPC

- Vault `getFuses()`: `0x44d368e85f419c59ac01b7270d234d8bf19df36e`, `0x40036425f36149b5c6e12d371620aae1bc693275`, `0x08095aef82a5b33b5b478d254052618a5366cd78`, `0xda9a20690a185daa3b0fd198c6232234835b6929`.
- Vault `getInstantWithdrawalFuses()`: only `0x40036425f36149b5c6e12d371620aae1bc693275`.
- Vault market 7 substrates: only cyvbUSDC `0xdf9cbcb8b57a031e91cae673a6a5786d85ce2ec5` (original four dashboard indicators removed).
- Vault market 14 substrates: Morpho market ID `0xb3e4e34f40ade271b92919cdcf9fcf404a891fb095deb39265f9da01942793ed`.
- Market 100001 substrates empty and its custom balance fuse removed.
- vbWBTC price source remains `0x30fb2371f4947c02167b5ace0ff8c50d2b5a0863` (verified GitHub source). cyvbUSDC price source = `0x5b8607ca98f8428e8f17ad095c3b7d7fe05e63a2` (candidate official IPOR ERC4626PriceFeed).
- Current withdrawal manager fee = 1%, request fee = 0.5%, window = 7 days; scheduled withdrawals are disabled.

## E. Deployment bytecode compiler metadata CIDs (potential source recovery)

Solidity 0.8.30 runtime CBOR contained the following IPFS metadata content identifiers. Existence is confirmed *inside deployed bytecode*, **not** on a working IPFS gateway; retrieval attempts were blocked by network/gateway errors. Metadata may point to exact source files and compile settings if retrievable.

| Contract | Solidity metadata CIDv0 |
|---|---|
| Current strategy `0x400364...` | `QmcF2FBXDQTXVvPznitL86cD6b4yragz8Dst82vu5Vv2Te` |
| Current manager `0xb15ea...` | `QmemfEw1S9FofZaW6j4KA4pKqb8srn2FCxfmFXrD4YBUBY` |
| Nested price feed `0x5b860...` | `QmWYbPUaa8HPYqNrDuksHuvNxbHj6gCNTZk3j1S3cLn317` |
| Original strategy `0x6d545...` | `Qmb6Yz2TvuxVgX7emd3BcyndRiv9JnsSNY7z8PGTMRMoA3` |
| Original manager `0x151a...` | `QmdFxRvBPEWhnftPCtAHiND2Y9zzoUrDvhTjpzFparzjCs` |
| Morpho oracle adapter `0x7506...` | `Qmc4kgaRQ1oce8Ne5LfEmGT9JfKBBdesXjAMLSKaGmkUJo` |
| Morpho market helper `0xc752...` | `QmQb8kBX6xv67MCGGQL7L6Kxr1pdXEUM1xLbFe5jzmad9Z` |
| Removed balance fuse `0x42c...` | `QmbfJqy842zEWTq7jtNdJNdq96gLyZdLFic9gq2R1Zwpii` |
| Removed market fuse `0xaaf...` | `QmR5xiyLBFtapoY5UjzXcfZLKJQfNCW6puNR4BskhCGZyB` |

## F. Exact rebuild vs re-verification

1. Before deploying a second vault, try matching published GitHub sources to original unverified deployments, using exact compiler/optimizer/EVM target, source path, imported dependencies and ABI-encoded constructor arguments. Having source somewhere is not the same as successful verification.
2. For active unverified `0x400...` and `0xb15...`, first try the metadata CIDs, historical deployment artifacts, and other repo/source backups. Absent exact source, recreate the missing Morpho-aware logic based on older GitHub code and IPOR verified production source, then perform independent security review. A functional remake generally cannot verify a preexisting deployment unless its bytecode matches exactly, so it may require a new address/vault.
3. For `0x5b860...`, prioritize attempting verification from the existing upstream `ERC4626PriceFeed.sol`; its runtime 3-function interface matches. No exact bytecode comparison has yet been performed.
4. Only rebuild `0x7506...`, `0xc752...`, or the removed market-100001 fuses if the new architecture actually needs them. Avoid rebuilding the existing IPOR factory/core or standard Morpho components.

All relevant blockchain findings were read using the deployed contract bytecode, RPC calls, vault storage, transaction history and KatanaScan/Etherscan source-status APIs; source repository content was read using the connected GitHub integration. Current settings may change with future governance transactions.