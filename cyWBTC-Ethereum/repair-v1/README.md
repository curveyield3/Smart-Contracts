# Ethereum cyWBTC custom Fusion integration — source and configuration v1

This directory contains source recovered from the **verified live Ethereum deployments**, with minimal source corrections. It is not a deployed replacement and does not imply the vault is yet fully IPOR-compliant.

## Vault and markets

- PlasmaVault: `0x45849CE33dd49dB664D37af44D0E0aa3d3Dd61de`; WBTC underlying: `0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599`.
- **Market 49** (currently labeled AAVE_V4 in IPOR): custom fxMINT WBTC NFT collateral minus fxUSD debt. Pool: `0xaB709E26FA6b0A30c119D8c55B887ded24952473`; PoolManager: `0x250893cA4bA5d05626c785E8da758026928fcd24`. Balance fuse: `FXMintBalanceFuse`; action fuse: `FXMintActionFuse`.
- **Market 16** (currently CURVE_POOL): idle fxSP shares. fxSP pool: `0x65c9a641aFceb9c0E6034E558A319488fa0Fa3be`. Action: `FxSPSupplyFuse`; balance: `FxSPCurveBalanceFuse`.
- **Market 17** (currently CURVE_LP_GAUGE): Convex f(x) PID 37 staked fxSP. Gauge: `0x215d87BD3C7482E2348338815e059DE07dAF798a`; registry: `0xdb95D646012bb87ac2e6cd63EAB2c42323c1f5AF`; booster: `0xAffe966B27Ba3E4ebB8A0Ec124c7B7019cC762f8`. Action: `ConvexFXGaugeSupplyFuse`; balance: `ConvexFXGaugeBalanceFuse`.
- Market 7 (standard ERC20) tracks only independently held fxUSD, USDC, FXN. The WBTC underlying is not separately counted as an ERC20 substrate. Market 12 token swapper has a zero balance fuse.

## Configuration crosswalk

A `grantMarketSubstrates` call **replaces** all substrates for that market: do not omit existing values when setting it.

| ID | Expected full `bytes32[]` substrates (address left-padded to 32 bytes) | Existing dependency edges |
| --- | --- | --- |
| 49 | `0x000000000000000000000000ab709e26fa6b0a30c119d8c55b887ded24952473` | 7 |
| 16 | `0x00000000000000000000000065c9a641afceb9c0e6034e558a319488fa0fa3be` | 7 |
| 17 | `0x000000000000000000000000215d87bd3c7482e2348338815e059de07daf798a` | 16, 7 |

**Live-state gap as of 2026-12-09:** market 49 has an **empty** substrate list; markets 16 and 17 have the correct single addresses. New FXMint code enforcing the granted pool will reject actions and valuation of an existing position until 49 is configured. Do not replace the live balance fuse before confirming the complete substrate configuration, live NFT position, and replacement accounting.

The named market IDs (49/16/17) are intentionally retained here to preserve deployed vault compatibility. Their protocol labels are not proof of third-party fuse recognition by IPOR's UI or Fuse Whitelist Registry. Official new-market registration and whitelist recognition are a distinct, external process; see IPOR's integration/whitelist documentation.

## Accounting ownership

- Underlying idle WBTC is the PlasmaVault's underlying-asset balance; it must not also appear in market 7.
- The fxMINT position is represented by one NFT ID stored in the vault's existing `curveyield.cywbtc.fxmint.positionId.v1` namespace. Market 49 reports **USD collateral less USD debt**; it must not silently return zero for unreadable or unexpectedly transferred NFTs.
- Market 16 reports fxSP shares **held by the vault**, at the pool's `nav()`.
- Market 17 reports fxSP staked in the vault-owned Convex personal vault, at the same `nav()`; it is not valued again under market 16.
- fxUSD, USDC and FXN held independently are tracked via market 7.
- Dependencies preserve current on-chain graph: 49→7, 16→7, 17→16 and 17→7. The graph controls refresh order, not duplication.

## Oracle requirements and unresolved differences

- Vault-specific FXUSD uses a fixed `USDPriceFeed` ($1), which is not proof that fxUSD cannot depeg.
- WBTC has a live middleware price path; FXN has an on-chain Curve EMA/ETH-USD price feed.
- fxSP balance fuses currently call the f(x) pool's `nav()` directly, not `getAssetPrice(fxSP)` on IPOR's price middleware. A verified, robust middleware feed for fxSP has **not** been established; do not claim full IPOR pricing compliance or change the valuation semantics blindly. Price feed safety, liquidity, oracle manipulation, depeg conditions and redeem-output correspondence require validation before any replacement.
- Inactive Convex gauges may still contain owned staked positions. Removing an `active==1` balance-reader gate preserves valuation while restricting new staking separately.

## Operations and venue risks

- The actual f(x) WBTC collateral pool is an NFT lending venue. Lending debt accrues, collateral ratios constrain exits, an NFT can be liquidated or transferred, and an unowned/unreadable NFT must not be hidden from NAV.
- fxSP exits require a separate request/redeem process and may be delayed by the external cooldown. The custom `finalizeExit` currently has no user-supplied minimum redemption outputs, so it **does not yet satisfy every IPOR action-limit requirement**. The current `FXMintLTVManager` calls its existing selector and must be updated in coordination if this interface changes.
- Convex PID 37 staking holds shares in a per-owner personal vault. Its deposit and withdraw calls are subject to the venue's pause, activation and liquidity rules. An inactive pool does not extinguish existing assets. The personal vault receives and returns tokens to the vault only.
- Functional fuse action selectors, transient keying and current market IDs are preserved. `FXMintActionFuse` verifies the granted pool before position operations. fxSP/Convex token approvals are cleared after a successful venue call.
- Current `RewardsClaimManager` reward-fuse list is empty; direct FXN harvesting and subsequent valuation are separate from IPOR's reward-claim-manager registration. This is not evidence that claim-manager rewards are configured.

## Build and qualification

Target: Solidity 0.8.30, Cancun, no `viaIR`, unchanged pinned build closure from the existing `cywbtc-ethereum-compile-v2.yml` workflow. Both baseline and modified sources must use identical settings.

The six custom fuses compile. **The expanded strict-source corrections are not yet accepted under the no-bytecode-growth requirement**: their measured runtime delta is positive. Do not deploy them or change the live vault until the size/gas and behavior requirements are reconciled, the corresponding manager interface is addressed, full live-fork qualification succeeds and on-chain readback verifies the configuration.

Official source guidance:
- https://ipor.io/docs/build-on-fusion/integrating-a-new-market/market-components
- https://ipor.io/docs/build-on-fusion/integrating-a-new-market/coding-standard
- https://ipor.io/docs/build-on-fusion/integrating-a-new-market/security-requirements
- https://ipor.io/docs/build-on-fusion/integrating-a-new-market/whitelist-review


## Current qualification evidence (2026-12-09)

- Source revision: the isolated branch `ethereum-custom-fuse-compliance-v1`; no mainnet deployment.
- Seven-contract baseline-versus-candidate build: successful under the pinned Foundry toolchain. Aggregate deployed runtime length **42,505 → 43,171 bytes (+666)**, so the strict no-runtime-growth goal is **NOT ACCEPTED**. This is necessary code under the official approval/substrate/slippage rules, but must not be called a byte saving or gas reduction.
- [Live-fork comparison at block 26,590,000](https://github.com/curveyield3/Smart-Contracts/actions/runs/48417272683): deployed source **17 passed, 19 failed**; corrected source **17 passed, 19 failed**; no corrected-only failing scenario names. This is *not* a passing qualification. Several historical scenarios assume an empty vault, unlike the already-populated 2026-12-09 vault; underlying production defects remain possible.
- Runtime gas per transaction has not been accepted/benchmarked on like-for-like passing scenarios.
- The official Ethereum IPOR FuseWhitelistProxy `0xF3d8785F351251f715c142132860dF53318C2867` returns an unregistered entry for each of the six original custom fuses. The same registry also does not list certain working standard Aave V4 fuses from another live vault, so **registry absence alone does not prove the frontend failure**. Official recognition/review is a separate process.
- Recovered, unedited companion source: `cyWBTCHarvestFuse`, `cyWBTCMigrateFuse`, `cyWBTCPublicActionFuse`, and `FXNPriceFeedEthereum`; the manager's two fxSP finalize selector call sites were updated in the proposed source.
- `CurveYieldGoldLoopFuse_v2.sol` in `Gold-PAXGy-Ethereum` on branch `gold-paxgy-live-fork-v1` was checked separately against its deployed Ethereum source and is character-for-character equal. It has **not** been independently certified against all current third-party fuse standards.

**Final state:** Source candidates exist, full IPOR compliance and bytecode/gas requirements are not established, current on-chain market-49 substrate remains unset, and production source/registry/frontends are unchanged. A complete verified replacement still requires targeted compatible qualification, a safe deployment/migration ordering, on-chain substrate grant and fuse configuration, and where applicable official IPOR review. Do not sign or execute deployment intents based solely on this source package.
