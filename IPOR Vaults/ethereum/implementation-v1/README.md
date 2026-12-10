# Ethereum implementation v1 — isolated candidate, incomplete

Branch: ipor-ethereum-repair-v1. Parent approved design: f4cfdce4bfc640600abfad4a49d081fd162817aa. Source commit before this record: 324c8a91cdf0a2b3faee668246f7bc14a920aed7. Main observed at f4cfdce4bfc640600abfad4a49d081fd162817aa; no mainnet mutations or Katana work.

## Actual source changes

- Existing v69 source units copied by exact Git blob identities into this isolated build tree; historical archive remains immutable. The original FXMint manager, action fuse and NFT balance fuse are **unchanged baseline copies**, NOT replacements. The dedicated instant action/balance pair is not yet implemented.
- Native ERC20BalanceFuse (market 7) and ZeroBalanceFuse (markets 12 and MAX) sources imported without custom modifications from the CurveYield IPOR fork: ERC20 blob a7ac821564a59a96228fee84428fc428af0a2d72 and Zero blob e0b6f1e667b6d194616704daa5eefc314aa524d7. Required OpenZeppelin interfaces from v4.9.6. No production contract replaced.
- FxSPCurveBalanceFuse and ConvexFXGaugeBalanceFuse preserve the existing idle/staked share ownership and valuation semantics but use the native oracle middleware, add VERSION and reject market id zero; Convex invalid gauge error now uses a custom error. Valuation formula for 18-decimal fxSP shares is floor(shares * price / 10^priceDecimals). This is equal to the previous formula when the registered USD feed reports the same 18-decimal venue NAV. No position double-counting is introduced by these source changes. This is a source-level comparison, **not** a fork NAV/PPS verification.
- Candidate Foundry profile sets via_ir=false as IPOR's published third-party coding standard requires. No compilation result is claimed.

## First concrete blocker

At Ethereum block 26600221, fxSP's direct nav() succeeds at 1012052811474018231 (18 decimals), but the vault PriceOracleMiddlewareManager getAssetPrice(fxSP) reverts, and the source mapping returns zero. The native-middleware replacement balance fuses cannot value a nonzero fxSP position with the current configuration. See evidence/fxsp_oracle_blocker.json. The venue price ABI is verified; the actual live FxUSDBasePool implementation 0x9cfefd90d4c8428d4cbac9baaa6d52c6ba7897f9 is verified but its explorer bundle is capped at 150000 chars (270058 bytes total); its primary NAV source was not recovered. Direct explorer web access failed. Official upstream FxUSDBasePool.sol at blob 5fd6641fc76d2f9bfe35f01b1dc75b04a8349bae was retrieved, but not established as exact deployed source. Do not substitute it for the live implementation or create a blind NAV oracle. Need to validate the actual live NAV pricing dependencies and register a matching robust feed **on an isolated fork only** before nonzero-position NAV/PPS qualification.

## Manager and withdrawal integration evidence

The exact deployed core source confirms execute() and redeemFromRequest() are nonReentrant; scheduled release and redemption cannot simply be nested in execute. Current permission matrix is recorded in evidence/native_role_matrix.json. The old manager has native ALPHA and UPDATE_MARKETS_BALANCES access; the current public dispatcher lacks those permissions. Any replacement must preserve native authority and the existing scheduled withdrawal/approval lifecycle. The current FXMintActionFuse depends on the first instant-withdrawal queue entry for its risk-manager binding; removing that coupling is required before a dedicated instant fuse can replace the queue entry. No manager/queue replacement was attempted yet. These are implementation dependencies, not new approval requirements.

## Status

This is an incomplete source candidate, not a deployment package. No GitHub compile or fork test has run. No tests, mainnet operations, or Katana changes. The archive source and evidence are preserved and exact source changes are enumerated in evidence/implementation_manifest_v1.json. Do not treat the candidate as qualified or deployable.
