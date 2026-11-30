## Live Worker v225 — shared Ethereum/Fraxtal interface (2026-11-29)

Active version `8834d500-bc6c-4c86-a41b-a88cd8b92802`, deployment `0660928f-da34-48da-84ee-8d9a49f1a1c0` (100%). Exact source: [markets-worker-v225.mjs](site/markets-worker-v225.mjs). Both shared JS assets are pinned to commit `21524052ca183b747aedbe09de7a394f10ba53da`.

Ethereum now uses the same vault creation, vault management, allocation discovery, market creation, IRM configuration, portfolio and marketplace navigation layouts as Fraxtal. Network context persists in internal links. The mainnet discovery feed is filtered by exact token address; Morpho Blue market identity is preserved. Other catalog entries require supported adapter modes and verified protocol interfaces before execution. The official Ethereum Morpho discovery core is distinct from the future CurveYield market core.

### Ethereum activation after deployment

Update only the chain-1 values of `CY_VAULT_CHAINS` in the deployed Worker source using actual deployed addresses and verified ABI/chain state. Fill `protectedFactory`, `omniFactory`, `creationBlock`, applicable creation fee, `marketCore`, `marketCollateral`, `marketDefaultIrm`, `marketSplitter`, `irmFactory`, `irmGovernance`, and `standardIrm`; configure `legacyAdapterFactory` only if used. Native factory and official Morpho discovery core are already specified. Never substitute Fraxtal addresses. Complete Ethereum CurveYield market indexing, trading, position and activity read integration; the current chain-1 API returns explicit pending/unavailable states instead of Fraxtal data. The Ethereum public vault directory uses protected factory creations only. Activate protocol-specific allocation paths as supported by deployed adapters. Verify real deployed-vault setup stage 2, wallet-connected controls, populated positions and allocation, and actual on-chain read/write integration after deployment; no redesign is intended.

Live inspection: Ethereum creation wizard and vault app, market creation with real USDC metadata, market directory pending state, public vault directory, and preserved Ethereum navigation. Fraxtal creation and existing vault allocation discovery (15 listings) were inspected during this update. No transactions, Solidity changes or automated tests were performed.

# CurveYield Marketplace Web UI — Production v222 / Visual Reference v9

## Production v222 — same-asset vault market discovery (2026-11-29)

Worker v222 UUID `6fd4f5d8-4a59-4796-9deb-5d61fa26e6bb`, deployment `9ea9c0a4-9a1e-458d-b0bb-6ea0db24ba51` (100%). Exact source: [site/markets-worker-v222.mjs](site/markets-worker-v222.mjs). UI assets pinned to `f9b37c1438a9cf4d64fca63fb1ab69dbf9267025`.

- Allocation now automatically loads Fraxtal lending registry and Morpho discovery listings, filters by exact vault asset address and chain, distinguishes exact market addresses/IDs, and displays reported supply rates separately from allocated positions. Connect market opens existing curator cap configuration after live asset/interface checks. Apply absolute and relative caps through existing native controller submission/execution, then allocate through the connected Omni Adapter. No new adapter per market and no automatic transfer.
- The existing Morpho factory index now consolidates identical-topic factory log queries, batches up to 20 ranges per RPC request, and reuses the existing cache/R2 binding for its index checkpoint; incomplete coverage remains explicit.
- Production API read: head 44,599,081, scanned through 44,599,078, discoveryError null. Live frxUSD Allocation displayed 14 matching Fraxlend listings and one Morpho Blue listing, each with Connect market and exact market identifiers. All 14 Fraxlend previewDeposit(1) view calls returned successfully (some round to zero). No wallet signing, transactions or automated tests performed; dialog interaction and actual cap application remain unverified.
- Scope: Fraxtal protected vaults only. The existing Ethereum catalog is separate; the configured Fraxtal Omni deployer has no bytecode at its address on Ethereum, and Ethereum allocation execution is not connected by this change.

## Historical production v201 notes

## Production v201 — shared reference layout for vault setup (2026-11-29)

Worker v201 UUID `af5dbbb6-3485-4bd0-b2d9-3955ef58a26b`, deployment `0f1b8981-728b-4bd2-8c81-203433d88263` (100%). Source: [site/markets-worker-v201.mjs](site/markets-worker-v201.mjs). UI assets pinned to `52f753bbcbe3ebe8d1891594e00934649ac38344`.

- Align both setup pages with the reference screenshots: shared narrower column, left-aligned branded title, compact step indicators and form rows, differentiated widths for short inputs and role addresses, informational panels, and compact adapter accordion/progress card.
- Preserve the authorized changes: CurveYield branding, independent delegated roles and fee inputs, no registry abdication, batched gate abdication/dead deposit, single Omni Adapter deploy/connect flow. Worker transaction code is byte-for-byte unchanged from v200, aside from the UI commit pin.
- Live first-page accessibility tree confirms the role fields, combined confirmation and absence of registry abdication. Browser screenshot requests and second-page navigation timed out; pixel-perfect parity and final second-page rendering are not verified. No wallet transaction or test performed.

## Historical production v200 notes

## Production v200 — Omni Adapter Factory connected (2026-11-29)

Worker v200 UUID `6cd8052c-f755-44d2-a125-d2bfb42992c9`, deployment `2abb8d2c-96a6-4fe0-9b75-e738a3632565` (100%). Source: [historical v200 source](https://github.com/curveyield3/Smart-Contracts/blob/19ac295a80bab9ef41b8d0eb13ceec35fdc90d5d/CurveYield%20Markets/Marketplace%20Web%20UI/site/markets-worker-v200.mjs). Existing UI assets unchanged.

- Configured verified Fraxtal [CurveYieldOmniAdapterDeployerV8](https://fraxscan.com/address/0x6a1ba08a8ba3e470e9827511bfcfc58d8df912b1#code). Independently confirmed factory ABI, native Morpho factory address and current zero creation fee. Existing adapter creation and controller connection handlers are now enabled when the relevant live vault state and wallet permissions are available.
- No other frontend or contract changes. Live Worker source and rollout verified; no wallet signing or live adapter creation/connection performed.

## Historical production v199 notes (factory dependency resolved by v200)

## Production v199 — single Omni Adapter onboarding (2026-11-29)

Worker v199 UUID `59065b47-7bf1-4949-8af7-690e6d84bc8e`, deployment `b0c41d7b-ac68-475b-86f1-13f8863ead96` (100%). Source: [historical v199 source](https://github.com/curveyield3/Smart-Contracts/blob/298d641057d46bb989ec72d3cdb2d9031a4babd5/CurveYield%20Markets/Marketplace%20Web%20UI/site/markets-worker-v199.mjs). UI assets pinned to `7a97b6f0d6583844f8e9742ea38be4754e818fb1`.

- v197 removed the newly created vault's redundant frontend timelock waiting branch; native enforcement and batched gate/dead-deposit execution remain intact.
- v198/v199 replace per-market onboarding for v2 controllers with a single Omni Adapter deploy/connect page. The source-backed interface is CurveYieldOmniAdapterDeployerV8, `createAdapter(address)`, `adapterOf(address)`, `creationFee()`, and `vaultFactory()` in the OmniAdapter source on the ethereum-omniadapter-v8-compatibility-v1 branch. Connection uses the controller multicall with existing submitCuratorAction and executeCuratorAction for native addAdapter.
- **Unfinished:** No verified Fraxtal Omni deployer was located in the inspected operator/Safe history. CY_OMNI_FACTORY remains empty; creation and connection are disabled and status explicitly unavailable. The per-market factory is not substituted. Existing legacy vault management remains intact. No deployment of new Solidity, wallet signing or transaction tests performed. Live v198 accessibility tree confirmed the Omni steps; screenshot timed out. v199 source and deployment verified. Market caps are separate from adapter creation.

## Historical production v196 notes

## Production v196 — native Morpho batched setup (2026-11-29)

Worker v196 UUID `b2ca0f8a-6178-4bb4-bd8f-ef829dc778fd`, deployment `4d5c6a17-12c8-4f9c-80f1-53f19b96e583` (100%). Exact source: [historical v196 source](https://github.com/curveyield3/Smart-Contracts/blob/4f4ea1e161bf3003ee1c1cc48396725257abf2bd/CurveYield%20Markets/Marketplace%20Web%20UI/site/markets-worker-v196.mjs). UI assets pinned to `57746e245b03e3b5370e23ec8fe5bc8bc68a7616`.

- Removed registry abdication from setup controls and submission/execution paths. Registry configuration remains available at the contract level.
- The three reference gate abdications are submitted together through the delegated curator's controller multicall. Native executableAt and block timestamp determine maturity. After any needed ERC-20 approval, the selected matured abdicate calls and the dead-share mint execute together through the native Morpho vault multicall, retaining the depositor as caller. Existing dead deposit quote and balance readback are reused.
- Live desktop accessibility tree confirms no registry abdication, all three gate options, and combined confirmation. Deployed source and 100% rollout checked. No actual vault creation, signing, or batch execution was performed. No Solidity modifications.

## Historical production v195 notes

## Production v195 — verified factory and reference vault creation (2026-11-29)

Worker v195 UUID `179615a0-fb4f-49b6-b281-f9d603dd546d`, deployment `e6ad138b-107f-4132-b065-66c776029663` (100%). Exact source: [historical v195 source](https://github.com/curveyield3/Smart-Contracts/blob/406f44e83ebb0860d989a86cbcd8429573181a59/CurveYield%20Markets/Marketplace%20Web%20UI/site/markets-worker-v195.mjs). UI assets pinned to `3345d120c2870e4661769fc86d896cbcab4fc3b7`.

- Fraxtal Create Vault calls the verified [CurveYieldProtectedVaultFactory v2](https://fraxscan.com/address/0x304bbd0ac28e2c36c2e842a9680dc4193f4cc514#code) in one wallet transaction with the on-chain 0.1 FRAX creation fee. The embedded legacy v10 deployment bytecode and two-transaction new-creation path were removed. Native owner and curator remain the dedicated controller; owner, curator, allocator, sentinel, separate operator fee recipients and fee rates are passed in the exact verified factory ABI. Existing Ethereum creation is unchanged.
- Recover a submitted creation receipt by wallet-local transaction hash, decode ProtectedVaultCreated and verify the factory, controller/vault relationship, role assignments and fee parameters before redirecting to setup identity. Previously stored legacy v10 pending deployment records are not deleted; the old two-transaction creation handler is no longer exposed.
- The reference first page displays chain and asset, identity, all four roles, independent fee inputs, connected-address controls, creation action, registry/gate abdication and dead-deposit previews. Actual v2 post-deployment abdications use the controller's curator submit and permissionless matured execution. An unset registry is clearly disclosed. The dead deposit remains a separate wallet operation because the depositor's native vault caller identity must be retained. Per-market adapter onboarding uses controller-local delegated roles for v2.
- Production desktop render and accessibility tree confirmed all first-page controls, fee, reference sections and verified-factory link. Worker deployment, source pin and catalog binding checked. No live vault creation, signing, post-creation wallet transaction, or mobile QA was performed; exact pixel parity and populated v2 setup remain unverified. Existing market collection and Ethereum code retained.

## Historical production v193 notes

## Production v193 — vault identity and adapter setup (2026-11-29)

Worker v193 UUID `cca4db65-bd10-4ec0-b327-84ff9a06c06f`, 100% deployment `da5a12d9-c112-4879-99fa-3707d0250683`. Source: [historical v193 source](https://github.com/curveyield3/Smart-Contracts/blob/b31a5167441cb04d1dbbbd9b9fe28f42d3e8a2a4/CurveYield%20Markets/Marketplace%20Web%20UI/site/markets-worker-v193.mjs). Existing UI assets pinned to `9825d7b9179ed16642f985809b24eda9700706b9`.

- Five original creation screenshots inspected. Vault Identity now shows chain/asset, vault details, fee sections and Create Vault on stage 1; reference-style post-deployment protection sections follow. Confirmed creation and confirmed recovery redirect to the same existing vault manager with `?setup=identity`; the continuation opens `?setup=adapter`, with an explicit link to the permanent dashboard.
- Adapter setup exposes the existing selected-market deploy/submit/execute/cap handlers in progress steps and review dialogs. Progress derives from the existing selected adapter read; no fabricated active or complete status. Fraxtal market discovery refreshes when the vault asset becomes known.
- Existing protected controller v10 intentionally owns native owner/curator and fee custody. The initial recipient is the operator and initial operator management fee is zero; post-deployment edits use existing controller facilities. Registry/gate abdication is not exposed by the deployed controller's allowlist. No new contract privileges or transactions were introduced. Reference's single multi-market adapter differs from CurveYield's per-market adapters; original dead-deposit action is separate rather than an abdication multicall.
- Cloudflare deployment, active source pin, redirected confirmed creation/resume paths, and R2 binding verified. Opera repeatedly timed out; live visual rendering, dialogs, wallet transaction flow and exact screenshot parity remain unverified. Asset guard increased from 16,000 to 30,000 characters to fit existing expanded presentation assets. No automated tests or wallet signatures.

## Historical production v192 notes

## Production v192 — source-backed curator tables (2026-11-29)

Worker version 192 (UUID `032678f7-1837-4d64-8e25-f6fae008bf0b`), deployed 100% with deployment `3c75e4ef-837c-4f8e-96c1-087f8e456d50`. Current source: [site/markets-worker-v192.mjs](site/markets-worker-v192.mjs). Existing UI assets are pinned to `31adbf5b68b737588b1daca94daa44a58ebd9c67`.

- Added optional `detail=1` to existing factory-verified vault readiness API: public asset, total assets, idle balance, liquidity adapter, bounded adapter enumeration (32 maximum with incomplete coverage indicated), and allocation/caps for verified CurveYield lending adapters using their single adapter ID. Unknown adapters and failed calls are not treated as zero; no market discovery APR is substituted for vault allocation rates.
- Overview, Allocation, Caps, Timelocks and Sentinel use compact source-backed panels and tables; original wallet controls remain in the expandable configuration section. Original contract transaction handlers and R2 catalog preserved; leading indentation compacted to respect Worker upload limit.
- Production API read for vault `0xa9d7ec2b070564c787dcf702f9d1e962819d6084`: verified true, zero enabled adapters, no liquidity adapter configured, total assets and idle balance unavailable. Nonzero adapter rows remain unverified on a populated vault. Opera navigation timed out after successful API inspection; rendered v192 tables not visually verified. No wallet transactions or automated tests performed.
- Remaining: populated adapter validation, exact visual parity, grouped collateral/market caps where architecture supports them, adapter dialogs, pending-action enumeration and Sentinel emergency actions.

## Historical production v191 notes

## Production v191 — visual-authority refinement (2026-11-29)

Worker `markets` version 191 (UUID `7f61eed7-6453-4484-8045-e814a8b9d273`) is deployed at 100%, deployment `abf37d61-68aa-4820-ae53-99e35937d732`. The reference archive's Git blob SHA was verified against the recovered original ZIP, and all 16 distinct screenshots were inspected. Live v190/v191 changes use the existing pinned assets [vault-ui-v11.css](site/vault-ui-v11.css) and [vault-ui-v12.js](site/vault-ui-v12.js) at commit `862ccf2e9298e1ff0f41c3511b17354a96aa87d1`. The live Worker snapshot is [site/markets-worker-v191.mjs](site/markets-worker-v191.mjs).

- Narrow, single-column market and vault creation; two-step vault wizard starts at identity for a new visit.
- Compact dashboard header, breadcrumb and right-aligned tab navigation, direct `?tab=overview|allocation|caps|timelocks|sentinel` URLs; selected-market cap and allocation controls are separated by tab.
- Pending-action status above on-chain timelock rows; no invented allocations, caps, pending actions or sentinel permissions.
- Original wallet and transaction handlers, discovery catalog, scheduled handler and `MARKETS_CATALOG` R2 binding retained.
- Opera desktop rendering inspected: v190 market and vault creation and Overview; v191 Allocation, Caps, Timelocks and Sentinel. Complete adapter-level allocations/cap tables, pending-action indexing, sentinel emergency actions and full screenshot parity remain incomplete; wallet transactions and multi-viewport QA were not performed.

## Historical production v174 notes

**Start here for any CurveYield Markets website/curator page design work.**

## Production v174 — current functional status

Cloudflare Worker `markets` v171 added source-bound Fraxtal vault inventory, wallet-filtered market activity and live vault Timelocks/Sentinel reads. All changes are read-only; existing transaction and deployment handlers remain authoritative. Reinspect the active Worker before editing because other agents update it concurrently.

- **Vault directory:** `/vaults` uses `/api/vault-directory`. This reads the immutable historical factory event snapshot in [site/fraxtal-vault-factory-index.json](site/fraxtal-vault-factory-index.json), validated against the actual Fraxtal Vault V2 factory `0x711bCE12269a3a496eFaABB8B9AD5A4485E08A24`, plus newer on-chain factory `CreateVaultV2` logs. The snapshot covers blocks 30,000,000 through 44,101,401. One factory-created vault was found (`0xa9d7ec2b070564c787dcf702f9d1e962819d6084`) and independently checked using `isVaultV2`, `owner`, `asset`. The live API subsequently returned complete coverage through block 44,101,597. Preserve explicit scan coverage, tail gaps and errors; never claim an incomplete index is complete.
- **Do not rely on Morpho REST vaults-v2 with chain 252:** Morpho API `/v0/vaults-v2?chain_ids=252` returned HTTP 400 (`Unsupported chain_id`). The verified factory event source is required.
- **Portfolio Activity:** `/portfolio/activity` requests `/api/portfolio-activity?wallet=<address>`. It filters events by indexed position owner for the three primary Fraxtal Morpho markets across the last 24,000 blocks. Exact transaction hashes and blocks are returned; it is **not** complete wallet history.
- **Vault Timelocks/Sentinel:** `/vaults/<address>` uses `/api/vault-readiness?address=<address>` in the existing dashboard tabs for factory verification and direct `timelock(bytes4)`, `abdicated(bytes4)`, `isSentinel(address)`, owner/curator and adapter count reads. A supplied address can be checked as a sentinel. Pending-action enumeration and a complete sentinel roster are **not** implemented; no new transaction controls.
- **Current frontend JS:** [marketplace-live-v12.js](site/marketplace-live-v12.js) and [vault-ui-v12.js](site/vault-ui-v12.js); CSS stays [vault-ui-v11.css](site/vault-ui-v11.css). GitHub source files are pinned by exact commits in the live Worker, not automatically published by branch updates. Older marketplace v10/v11 and vault v11 JavaScript were replaced.
- **Live verification:** Production `/api/vault-directory` and `/vaults` displayed the same one-vault verified historical record; `/api/vault-readiness` returned on-chain roles and timelocks for it; `/api/portfolio-activity` returned a bounded empty record for a zero-address input. No wallet signing or blockchain transactions were executed. Full latest-build mobile and end-to-end wallet QA remains outstanding.

## Production v172–v174 frontend correctness updates

- **v172 — verified market data mapping:** The live market directory's `Supplied` column now reads `m.supply`, not `m.borrow`. Factory-created market position pages request `/api/positions?wallet=...&market=<marketId>` and require Fraxtal `chainId:252` before displaying positions.
- **v173 — vault directory index integrity:** The live directory now reads `coverage.complete` and `warning` from `/api/vault-directory`; lack of a next-page cursor is **not** treated as proof of full coverage. RPC scan failures and missing coverage remain visible.
- **v174 — Portfolio empty-state integrity:** When the per-market position API reports errors, the wallet view explicitly says coverage is incomplete rather than treating failed reads as zero balances. Portfolio totals warn when any market reads failed.
- All updates were made to the **existing** [site/marketplace-live-v12.js](site/marketplace-live-v12.js) source rather than creating duplicate frontend files. Worker `markets` pins the updated GitHub commit `15225f18a7069609837d5824b303069cc077d50e`. Previous pins included `afc4f31a8cf44846aadddf0b260849980fa380a9` (v173) and `c1a5eb296d7f8fed02d2767e22d8a0a01131e922` (v172).
- Cloudflare Worker version **174** was verified active after deployment; producer APIs, actual signing and creation handlers, and other agents' opportunity collectors were preserved. Automated live wallet transaction QA is **not** claimed.

## Where it runs

- Production host: https://markets.curveyield.org/
- **Curator visual preview:** https://markets.curveyield.org/curator-preview/#/vaults/create
- Market creation mockup: https://markets.curveyield.org/curator-preview/#/markets/create
- Portfolio: https://markets.curveyield.org/curator-preview/#/portfolio/positions
- Configured vault dashboard: https://markets.curveyield.org/curator-preview/#/vault/manage/overview
- New-vault setup dashboard: https://markets.curveyield.org/curator-preview/#/vault/new/overview
- Source of live delivery: Cloudflare Worker named **`markets`**, script routing `/curator-preview`, `/curator-preview/app.css`, `/curator-preview/app.js`.

## Historical production integration — Markets Worker v164 (superseded by v171)

The approved Morpho-inspired browsing design is now served on production routes, not merely /curator-preview. **Read this before editing the frontend.**

- `/` — Marketplace Home, live navigation.
- `/markets` and `/markets/<slug>` — Fraxtal market index and details backed by the existing `/api/markets` and `/api/activity/<slug>` on-chain API routes.
- `/portfolio`, `/portfolio/positions`, `/portfolio/vaults`, `/portfolio/activity` — portfolio design with explicit wallet connection, using `/api/positions?wallet=...` where available. Wallet positions cover only supported Fraxtal markets. Account activity indexing remains incomplete.
- `/vaults` — **at v164 only**, browser-saved recent vaults; **v171 uses the on-chain factory event snapshot plus live updates** as described above.
- `/create` — existing functional market creation, now in the same Morpho-style collapsible sidebar and responsive white/gold form shell as the other pages. Its original market-creation wallet and transaction generator remain unchanged.
- `/vaults/create` — original protected-controller deployment logic now appears inside the approved **two-step Fraxtal creation UI** (vault identity → adapter/review). The original v10 controller deployment, wallet signing, fee payment, receipt verification, and resume safeguards are still the authoritative handlers.
- `/vaults/0x...` — the approved permanent vault-management dashboard is live with Overview, Allocation, Caps, Timelocks, and Sentinel tabs. Existing on-chain fee/operator, dead-deposit, lending market discovery, adapter and cap actions remain in place; Timelocks/Sentinel were layout-only at v164; v171 includes factory-verified read-only ABI calls, but still no new permissioned actions.
- `/opportunities`, `/wfrax`, `/frxusd`, `/sfrxusd`, `/market/0x...` — preserved production discovery and trading flows.

**Historical v164 vault UI assets:** vault-ui-v11.js (replaced by v12) and [site/vault-ui-v11.css](site/vault-ui-v11.css), committed and loaded via the pinned GitHub revision through Worker routes `/assets/vault-ui-v11.js` and `.css`. These enhance layout only; the original `VAULT_CLIENT` still owns all wallet and contract interaction logic. The enhanced Fraxtal vault shell falls back to the original vault HTML when the template cannot be retrieved. The Ethereum legacy query variant is intentionally unchanged.

**Historical v164 live source:** marketplace-live-v10.js (replaced by v12) is the exact client-side live-data integration script. The Worker injects it after the approved v9 visual app, and serves it from a **commit-pinned GitHub raw URL**. The Worker version must be changed when new script commits are activated. Do not assume an updated GitHub main branch immediately changes production.


**Important asset pin:** Worker v164 serves vault and market-creation sidebar enhancements from exact GitHub revision `57d15cffe6c471d48e4ffbde856719d441b39eb9` through `CY_VAULT_UI_V11`. A previous deployment initially served an earlier asset which exposed preview Favorites; the pin and section hiding were corrected and independently verified on the live `/create` page. Always check the deployed asset response, not just the GitHub branch, after a visual update.

The live integration never substitutes sample APYs, rates, TVL, history, or personal holdings for chain-derived data. Unsupported features show honest empty or unavailable states. Keep existing wallet-signing and transaction code as the authority; production market details link to the preexisting verified trade routes.

**Production verification performed:** Worker v164 deployment and on-chain API route presence checked; live Opera rendering verified market index and detail, Portfolio, saved-vault index, market creation (including sidebar correction), and two-stage protected vault creation / management chrome. The dashboard was rendered using an explicitly non-deployed placeholder address to inspect layout only. No wallet signatures or transactions were executed, and no on-chain Timelocks/Sentinel actions were verified. Fresh mobile checks on the deployed build remain outstanding.

## Source files kept here

The **v9 visual preview assets** are stored as gzip-compressed Git blobs. These are the canonical page assets for the browsing preview (not a source of live financial data):

- `site/index.html.gz`
- `site/app.css.gz`
- `site/app.js.gz`

The new v9 `app.css.gz` already includes the approved v4-v8 layout styling and all new marketplace design styles. These legacy overlay stylesheets remain available as references, but should not be appended again when serving v9:

1. `site/dashboard-density-v4.css` — ~20% denser dashboard layout; do not tighten creation pages.
2. `site/dashboard-gutters-v5.css` — centered dashboard content with balanced side gutters.
3. `site/page-title-center-v6.css` — center only page-level title and adjacent subtitle; leave all module titles, labels, and operational content aligned normally.

To reconstruct an **editable, faithful standalone copy**, run from the `site` directory (Node or Python is not required for extraction):

```sh
gzip -dc index.html.gz > index.html
gzip -dc app.css.gz > app.css
gzip -dc app.js.gz > app.js
## v9 already includes the complete visual styles; do not append these twice.
```

Now open locally with a static HTTP server, e.g. `python3 -m http.server 8000`, and navigate to `http://localhost:8000/#/markets/create`. Browser mockups use example data; development should preserve their semantics when integrating APIs and wallet transactions.

**This folder is a captured UI source snapshot, not an automatic deployment pipeline.** Before making live changes, use the Cloudflare Ops connection to read the *current* `markets` Worker source, settings/bindings, version and deployment. Merge changes into the newest Worker version with the version concurrency guard. Never overwrite concurrent discovery collector changes or assume the snapshot is newer than the live deployment.

## Visual authority and required behavior

- Follow `visual-authority/README.md` and `visual-authority/filename-map-v1.csv`. The 18 originally supplied Morpho curator screenshots are the placement/layout authority. CurveYield should use white and gold, not Morpho's blue.
- The v9 design includes the existing two-page vault creation, market creation, persistent curator dashboard, plus **market directory, vault directory, individual market details, consumer-style vault details, Portfolio, Home**, collapsible sidebar and mobile menu.
- The dashboard navigation pages are Overview, Allocation, Caps, Timelocks, Sentinel.
- Responsive layouts must keep all buttons, controls, tables, and forms **within their parent bounds**, including the sidebar Create action. Tables may scroll *inside their own containers*, not overflow the page.
- Headers: center **only the page-level title and directly adjacent subtitle**; not table headings, module headings or field labels.
- Maintain compact dashboard density and side gutters, while leaving creation forms roomier.
- At narrower laptops, the Create text becomes an accessible icon when needed; never let it collide with the wordmark or project into the content panel.
- Browser viewport validation has previously covered 300–1920px (including 390, 768, 1024, 1280, 1440, 1920). Recheck at these sizes after editing both collapsed and expanded navigation.

## Functionality and honesty constraints

This `/curator-preview` experience is a **visual preview**, with example vaults/positions. It is *not* proof that market-creation transactions, vault management, portfolio indexing, transaction builders or wallet integration are complete. Do not display example amounts as real on-chain balances. The main production `/vaults`, `/api/opportunities` and market-discovery Worker routes are separate and must be preserved.

Fraxtal is the first target chain. New live transaction integration must use verified factory/controller contracts and actual ABI and receipt evidence; never assume a mock button submits on-chain.


## v9 browsing pages — routes and state

- `#/overview` — Home; `#/markets` — variable-rate market discovery; `#/vaults` — vault discovery.
- `#/markets/wfrax-frxusd` — example market detail (Overview / Positions / Risk / Activity).
- `#/vaults/wfrax-prime` — example vault detail (Overview / Allocation / Performance / Risk / Activity).
- `#/portfolio/positions`, `#/portfolio/vaults`, `#/portfolio/activity` — account portfolio visual surfaces.
- Filters and sorting on discovery tables work client-side with **illustrative preview rows**. There are no real on-chain metrics or wallet transactions in these demo routes. The links labeled live opportunities lead to the production market-discovery experience.
- Morpho's visual information architecture is the reference: compact page titles, directory summary and filters, dense tables, entity headers, tabs, detail panels and transaction-side rail. Brand colors are CurveYield white/gold.
- Browser render observations: six routes checked at 320, 390, 768, 1024, 1280, and 1920px (36 route/viewport pairs), with no page-wide overflow or script errors. New visual changes require fresh browser inspection; do not treat this as permanent test coverage.
- To avoid exceeding the large Markets Worker's ~500 KB source limit, the preview-only paths can proxy the versioned compressed assets from this GitHub folder, using Cloudflare cache. Keep regular opportunities, vault deployment, APIs and market-discovery routes unaffected. Before promoting or refactoring, confirm the currently deployed version and asset hashes.

## Editing handoff

1. Read this README, the visual manifest, and the current live Worker source; inspect relevant screenshot images before changing layout.
2. Decompress the three asset files above. Treat their resulting files as the **v9 visual source**; app.css includes the prior styling, so do not append the old CSS overlays.
3. Make the smallest necessary UI edits. Do not introduce redundant workflows, duplicate versions, or new contract source in Contract-Automation.
4. Browser-check reference fidelity, viewport overflow (especially Create button), collapsed/expanded sidebar, and the pages changed. No new automated test suites unless authorized.
5. Deploy via Cloudflare Ops only after merging with the latest Worker code and preserving bindings, APIs, wallet/transaction functions and other agents' collector changes.
6. Update the canonical source snapshot and this README when approved changes are live. Provide deployed Worker version and evidence, distinguishing preview-only from actual on-chain support.

Historical ZIP versions 1–9 and local preview screenshots were generated in the ChatGPT conversation. The **original visual authority screenshot archive is now committed in this repository** at [`visual-authority/Complete CurveYield MarketPlace Visual Authority Images.zip`](visual-authority/Complete%20CurveYield%20MarketPlace%20Visual%20Authority%20Images.zip), alongside the filename/checksum mapping. The archive was moved intact from the repository root (Git blob SHA `f1c0e802502c0eb60820562a0bbf1b2e3d1ef638`, 5,597,806 bytes). Extract the images to compare visual placement; do not confuse the demonstration screenshots with Morpho source authority.
