# IPOR Vaults — repair evidence and handoff (v2)

**2026-12-10.** User-authorized shared work folder for Ethereum cyWBTC and Katana cyvbWBTC. Katana is the correctly configured strategy reference specified by the user. This folder archives evidence; no active Solidity files, tests, workflows, live contracts or configuration have been changed by the collection.

## Start here
- [REPAIR_CHECKLIST.md](REPAIR_CHECKLIST.md): approved scope, including remake of **all balance fuses**, remake of the FXMint manager and dedicated instant-withdraw action and accounting fuses.
- [SOURCE_INDEX.md](references/SOURCE_INDEX.md): source authorities, historical materials, recovery gaps and documentation.
- Chain directories contain pinned live configuration, manager/fuse and operational settings JSON, and address-keyed explorer source evidence. Use the block tags in the JSON rather than mixing later observations.

## Current reference snapshot

| Item | Ethereum cyWBTC | Katana cyvbWBTC |
|---|---|---|
| Chain ID | 1 | 747474 |
| Block | 26600221 | 50167997 |
| Vault | 0x45849ce33dd49db664d37af44d0e0aa3d3dd61de | 0xbfc4f3e84637c67dba95b856fcb1a4d98dbdcd3e |
| Asset | WBTC 0x2260fac5e5542a773aa44fbcfedf7c193bc2c599 | vbWBTC 0x0913da6da4b42f538b445599b46bb4622342cf52 |
| Clone implementation | 0x0eda7e3d48e5c91c82e33c499711d9e4d3e960be | 0xe0873c4f498ad4fd3ba9515ee69c545be084a3b8 |
| Vault base | 0xac9850758243a57f90b3e0f1b38b8e87caa25b34 | 0x6d73e66a5486c8aa7dd8a3231f89087ce1d74b49 |
| Native withdraw manager | 0xbd48c3b8e4368dc97c27b2206a6c79fa3c9e16b8 | 0x10ef8913b382406303345e0471c93174afae1d3c |
| Access manager | 0x63de0303fddf536c775c1006b8c8395333658b3f | 0xc7a910512e398f1d4d0019a9d030c9d5be11a287 |
| Price manager | 0xf6b4484a3e1d727059a930ed9972e125bf8d6901 | 0x459d12701f88ce8dcc49c24a9fa747c5fe07e3d7 |
| Reward manager | 0xc82bbf6650ae3f7f05b5263763463fee01c01bf8 | 0x38ef001b228eb678de4e48b73fea2ca30869f548 |
| Instant queue (single entry) | 0x4cc90788595992917f2c0177a8f83ba90f911fc8, market 49 | 0x40036425f36149b5c6e12d371620aae1bc693275, market 7 |
| Registered execution fuses | 9 | 8 |
| Active balance fuse IDs | MAX, 49, 17, 16, 7, 12 | MAX, 7, 14, 12, 100001 |
| Share decimals | 10 | 10 |
| Cached totalAssets (raw) | 926 | 172 |
| Share supply (raw) | 92700 | 13902 |
| Native withdraw fee | 0.45% | 1% |
| Request fee | 0.35% | 0.5% |
| Withdraw window | 86400 seconds | 604800 seconds |
| Redemption delay | 0 | 0 |
| Registered reward fuses / prehooks | none / none | none / none |

Source: [Ethereum live configuration](ethereum/live_configuration_v1.json), [Katana live configuration](katana/live_configuration_v1.json), [Ethereum manager reads](ethereum/live_manager_and_fuse_reads_v1.json), [Katana manager reads](katana/live_manager_and_fuse_reads_v1.json), [Ethereum operational settings](ethereum/live_operational_settings_v1.json), [Katana operational settings](katana/live_operational_settings_v1.json). The 49 Ethereum and 44 Katana base configuration queries succeeded, including independent confirmation of all eleven balance fuse registrations. Operational settings also record unsuccessful queries rather than suppressing them.

## Balance-fuse crosswalk (every active registration)

| Chain | ID | Contract | Address |
|---|---:|---|---|
| Ethereum | MAX | ZeroBalanceFuse | 0x1da8ba6a01084bb9446c40a548d038a6ef87526f |
| Ethereum | 49 | FXMintBalanceFuse | 0x2fb9dc217595957309c1d9a3ae277ad4bea15a92 |
| Ethereum | 17 | ConvexFXGaugeBalanceFuse | 0xe704c12a2eb8e0dc383af728b6163bdb0b7dd1f9 |
| Ethereum | 16 | FxSPCurveBalanceFuse | 0x482dbddfe30c0fe610cab2a45ad269f0092592cd |
| Ethereum | 7 | ERC20BalanceFuse | 0x6cebf3e3392d0860ed174402884b941dcbb30654 |
| Ethereum | 12 | ZeroBalanceFuse | 0xe9562d7bd06b43e6391c5be4b3c5f5c2bc1e06bf |
| Katana | MAX | ZeroBalanceFuse | 0xe3e28f04499470bac1dac842aee424a185d14d42 |
| Katana | 7 | ERC20BalanceFuse | 0xb81c00eb71a3d629e6f7ba66a26218c418d438b8 |
| Katana | 14 | MorphoBalanceFuse | 0x83790d83c23461cd22429276406c4f09db885a85 |
| Katana | 12 | ZeroBalanceFuse | 0x96393acf49769a8c2318635fd27ab69f9c92bd1c |
| Katana | 100001 | ZeroBalanceFuse | 0x71a4c890596d044c6bf52d2d5ffd8879f3637d6f |

MAX denotes uint256.max. Zero balance fuse semantics must be preserved where no independent economic exposure is held. Remaking all balance fuses does not authorize inventing additional NAV or altering accepted market IDs.

## Cross-chain configuration differences

- Ethereum market 49 (FXMint position) has **no substrates**, dependency 49 -> 7. The custom FXMint action and manager have fixed external addresses. The manager also owns the sole instant queue entry, and its live target LTV is 60%, slippage reserve 20 bps; source confirms the existing 25% prefunding logic. The empty substrate list is a confirmed observation, not proof on its own that a fixed-target action is invalid or that the frontend will recognize a replacement.
- Ethereum market 17 is bound to a Convex gauge, refreshes 16 and 7. Market 16 binds fxSP, refreshes 7. Market 12 also refreshes 7. Market 7 holds fxUSD, USDC and FXN. All cached market balances are zero at the evidence block; 926 raw underlying is idle. Direct fxSP pricing via the oracle reverted; its custom balance fuse must be evaluated against the actual conversion path before classifying this as a defect.
- Katana market 7 contains cyvbUSDC, vbUSDC and dUSD; market 14 has two Morpho market identifiers, with **7 -> 14 and 14 -> 7** reciprocal refresh edges. Market 100001 is configured for the nested cyvbUSDC but uses ZeroBalanceFuse; this avoids counting that exposure again via a second active valuation. Market 41 has a registered action fuse and a substrate, but no active balance-fuse registration at the sampled block. Confirm actual economic exposure and do not assign new valuation without reconciliation. Cached market 7 = 10, market 14 = 16 raw underlying units; idle underlying = 146.
- The Katana custom instant/strategy fuse has MARKET_ID=7, references Morpho and cyvbUSDC, and returns EARN_BPS=0. Older GitHub FXMint v13 does not match this live source. Live Katana withdrawal manager is the native implementation listed above, **not** the unverified historical custom withdrawal manager. Treat Katana as the user's configuration reference, but do not assume economic or execution semantics match Ethereum's NFT path one-for-one.
- Neither vault has a material nonzero exposure at the snapshot. Frontend recognition, actual instant-withdrawable capacity at a meaningful position, complete role/delay and dependency closure, and nonzero NAV/PPS qualification remain unfinished. No tests were created or run.

## Source coverage

| Chain | Address records | Complete primary source units | Complete explorer bundles | Truncated explorer bundles |
|---|---:|---:|---:|---:|
| Ethereum | 24 | 24 | 9 | 15 |
| Katana | 23 | 21 | 6 | 15 |

All registered action and balance-fuse addresses and the core/operational manager addresses are archived. Additional Ethereum v69 price feed/public-action source and current custom feed sources are included. Each metadata.json records the actual explorer verification flag, ABI, bytecode hash/size, compiler information and constructor arguments when published; primary_source.sol.txt is an unmodified complete source unit extracted from the explorer response. Full dependency packages exceeding the connector's 150000-character response cap are saved explicitly as explorer_source.partial.txt and are **not** complete compiler inputs. Clone records point to their implementation; source may be repeated in the explorer response.

Katana gaps: 0x40036425f36149b5c6e12d371620aae1bc693275 (22,383-byte custom strategy/instant fuse) and 0x5b8607ca98f8428e8f17ad095c3b7d7fe05e63a2 (nested cyvbUSDC feed) remain explorer-unverified. Runtime bytecode is saved; it is not Solidity source. The historical source candidate is separately marked nonmatching. Source recovery attempts and remaining uninspected external dependencies are indexed in references/SOURCE_INDEX.md.

## Status

Collection and configuration comparison completed for the recorded scope. Exact full source recovery remains partial, so implementation, recompilation, frontend validation and migration are still unchecked. No existing source or live configuration was changed.

## Continuation — 2026-12-10
The [repair design](REPAIR_DESIGN.md) records IPOR standards and the exposure ownership matrix. The [Ethereum v69 source baseline](ethereum/baseline-v69/SOURCE_MANIFEST_v1.json) is now reconstructed and 32/32 files hash-matched, including all 31 Solidity source units. The original 11 custom deployed source files match explorer source exactly. New [Ethereum pool reads](ethereum/live_fxmint_pool_v1.json) and [Katana Morpho position reads](katana/live_morpho_positions_v1.json) extend the pinned configuration evidence. See the updated checklist for remaining work; no candidate production repair or compilation has been performed.
