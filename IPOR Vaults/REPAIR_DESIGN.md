# Cross-chain IPOR repair design and progress — v1

Date: 2026-12-10. This is a source-bound engineering design, not a compiled replacement or deployment. The prior checklist remains authoritative.

## Verified Ethereum source baseline

[baseline-v69/SOURCE_MANIFEST_v1.json](ethereum/baseline-v69/SOURCE_MANIFEST_v1.json) binds all 31 Solidity source units and original foundry profile to the archive hashes. All 11 deployed custom contract source units match the exact explorer-verified files. The 32 Git blob hashes have been read back from main and matched individually. The archive's original 0.8.30 / Cancun / optimizer 200 / via_ir=true profile is preserved for historical reproducibility only. Current IPOR third-party fuse coding standard excludes via_ir; use a separate candidate profile for qualification.

Source evidence: [live Ethereum fuses](ethereum/deployed_sources), [live FXMint pool configuration](ethereum/live_fxmint_pool_v1.json). The verified FXMintActionFuse and public/harvest/migration fuses show the existing manager coupling, so the migration must preserve their legitimate operations and intentionally change only the references/authority paths made obsolete by manager replacement. In particular, registration of a new instant fuse alone does not replace the existing manager's responsibilities. Avoid adopting the old qualification branch source as live source; its checked-in manager differs from its reconstructed v69 build.

## IPOR compliance requirements

Sources: [market components](https://ipor.io/docs/build-on-fusion/integrating-a-new-market/market-components), [coding standard](https://ipor.io/docs/build-on-fusion/integrating-a-new-market/coding-standard), [security requirements](https://ipor.io/docs/build-on-fusion/integrating-a-new-market/security-requirements), [share-price calculation](https://ipor.io/docs/build-on-fusion/developer-guide/general-share-price-calculation-rules). IPOR core, access manager and withdraw manager remain unchanged. Use role-restricted vault operations, no new private privileged owner layer on a fuse. Preserve native withdraw lifecycle and any existing intentionally public functionality without adding unauthorized capabilities. Custom state requiring persistence belongs to ERC-7201 namespaced vault storage; preserve existing NFT ownership and state through any migration, rather than abandon old state. New fuses expose VERSION and MARKET_ID, use native granted substrates, observable actual operation results, appropriately constrained approvals, and actual underlying/middleware valuation. Select official production components unchanged wherever they fulfill the requirement. No speculative fallback pricing or zero valuations for held but unpriceable positions.

The published integration standard reserves 400001–400999 for third-party market IDs and requires IPOR confirmation for a new publicly reviewed integration. The existing Ethereum ID 49 is officially AAVE_V4; 16/17 are Curve-related IDs used by custom fxSP/Convex adapters. Document and reconcile these assignments rather than assuming they establish public frontend support. No new ID is selected by this analysis; no unnecessary protocol governance gate is imposed on local candidate design. The existing approved deployment's actual market associations remain evidence, not proof of compliance with the current third-party review standard.

## Accounting responsibility matrix

| Chain | Current market | Economic responsibility | Repair direction |
|---|---|---|---|
| Ethereum | 49 | FXMint NFT collateral less fxUSD debt | Preserve total economic value, distinguish non-liquid equity from dedicated instant liquidity exactly once; preserve NFT identity. |
| Ethereum | 16 | Idle fxSP including cooldown shares | Preserve valuation of all held shares. Price through properly configured middleware and validated fxSP valuation source. |
| Ethereum | 17 | Convex staked fxSP | Preserve personal-vault staked position valuation; no duplicate idle share accounting. |
| Ethereum | 7 | Idle fxUSD, USDC, FXN | Reuse official ERC20 balance implementation or the smallest compatible native adaptation. Exclude idle underlying. |
| Ethereum | 12, MAX | No separate position | Redeploy/reuse official ZeroBalanceFuse semantics under corresponding IDs; never value holdings at zero to hide exposure. |
| Katana | 14 | Morpho collateral, supply and accrued debt | Retain actual two market substrates and native Morpho valuation semantics. |
| Katana | 7 | Idle cyvbUSDC, vbUSDC, dUSD | Preserve native ERC20 valuation and existing dependency with market 14. |
| Katana | 12, 100001, MAX | No separately valued exposure | Preserve zero-balance semantics and avoid double counting the cyvbUSDC held under market 7. |
| Katana | 41 | Registered Morpho supply action with substrate, not an active balance-fuse market | Reconcile any actual position with market 14 before adding accounting. Do not count the same supply twice. |

The new instant-withdrawal balance fuse is **not** a replacement for the entire NFT net-equity valuation. If a liquidity slice is recognized by a dedicated market, the original position's reported residual and this slice must sum to the original total economic value, and both must refresh together. The slice must never represent a hypothetical additional asset. Do not reduce aggregate NAV to the amount immediately withdrawable. Official security standard specifically warns against capping the whole economic valuation at withdrawal limits. Market 7's standard ERC20 implementation excludes the underlying and counts physical non-underlying balances; merely adding WBTC to its substrates cannot represent NFT collateral. A new matched action/balance pair requires an appropriate market identity and independently established frontend recognition. Underlying idle cash is already counted by PlasmaVault.

## Scope of manager and withdrawal repair

- Keep each chain's native custody, economics and configured withdrawal fee model. Ethereum manager's live target is 60%, reserve 20 bps, and the deployed instant path includes a 25% liquidity margin. Do not apply those parameters to Katana.
- Preserve Ethereum's scheduled operations and repayment/rebalancing constraints while moving instant execution into a dedicated stateless fuse. Move privileged configuration to IPOR's actual role-restricted execution model. Review the existing call paths together, including harvest, migration and public action, because they depend on the manager and its current queue association.
- Restore zero-return behavior for the confirmed missing-personal-Convex-vault case in the existing exit path, without changing creation behavior or other exits. The current source contains an intended early return but the helper reverts first. No implementation patch applied yet.
- Use one shared authoritative liquidity policy for reporting and execution, including applicable rounding, fee, current collateral/debt, and execution constraints. Validate live counterpart interfaces and maintain IPOR accounting refresh dependencies.
- Katana is the user's working configuration reference, not a source-identical port. [Pinned Morpho positions](katana/live_morpho_positions_v1.json) show residual collateral and debt in the first market and zero vault position in the second; the historical f(x) NFT strategy source is not the current verified strategy. Do not replace the working Morpho path with an Ethereum NFT implementation.

## Source recovery and qualification status

Ethereum baseline complete for the 11 custom deployed contracts and all imports in the recovered v69 contract/library package. Exact historical deployment script and full external core dependency closure are not included in the baseline. Source/ABI evidence for the two unresolved Katana addresses is still missing; runtime and live read evidence are retained. Rechecked Sourcify v2 and the officially documented Katana Blockscout API, but both retrieval endpoints were inaccessible. Connected Opera list-tabs timed out with no usable browser result; no new tabs were opened by this attempt. Prior local files and historical conversation records contain no exact newer source. Historical v13 is not a valid substitute.

No production source modified, compiled, tested or deployed. The following remain unfinished: complete chain-specific counterpart ABI and role verification; final market/front-end classification; source-bound candidate implementation and qualified GitHub build/fork run; deployment and migration verification. These are engineering steps, not a claim that IPOR or the user has approved any particular new market identifier. Ethereum source recovery is no longer a blocker for independent Ethereum candidate work.
