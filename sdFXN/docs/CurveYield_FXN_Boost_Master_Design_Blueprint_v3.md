# CurveYield FXN Boost — Master Solidity Development Blueprint, Specifications and Qualification Requirements

**Version:** v3 (reverse-chronological transcript reconciliation, latest fee-split and final-security-qualification amendments)  
**Date:** December 17, 2026 (US Pacific)  
**Scope:** Complete the FXN merchant Solidity smart-contract suite using the three supplied v4 contracts and actual existing OnlyBoost holder/allocator/custody integrations.  
**Type:** Normative programming and engineering specification; not a presentation, pitch, production authorization or integrated audit.  
**Status:** Blueprint revision complete; contracts only partially implemented and qualified. Actual integrated implementation and comprehensive GitHub live-fork qualification remain to be performed.

## How to use this document

- **Part I (DEV-0–DEV-11)** is the controlling developer execution contract: exact definition of success, formulas, state/receipt ownership, missing implementation, minimal change requirements, actual GitHub fork workflow, accounting, exhaustive tests and trace.
- **Part II (§0–§14)** retains the prior detailed technical requirements and source/evidence baseline; DEV-0–11 clarify precise implementation when earlier summaries are less specific. Actual direct user requirements override any blueprint convention. Do not choose between contradictory historical proposals.
- **Part III (Appendices A–E)** preserves prior approved design, source-work evidence, scope-separated product directions and recovered conversation reconciliation. Historical artifacts describe what existed then, not newly implemented features.
- Begin with DEV-0, DEV-1 and D00 (source lock). Follow D00–D19: first prove the functional suite, then perform the entire final security qualification, remedies, regression and verified PDF under DEV-11. Use DEV-0.1 as the final success predicate. All task IDs, source status and test family IDs have stable meanings.
- No rewriting existing functioning code, new unrequested features, extra approval gates, speculative systems, duplicate economics, or marketing claims. Qualify the entire in-scope suite using the existing GitHub live fork simulation as instructed.

# Part I — Normative developer execution and acceptance contract

> **Scope locked by the user:** Complete the Solidity FXN merchant smart-contract suite using the three already-developed contracts supplied in `FXN_Boost_Lease_Integration_v4(3).zip`. Build on the exact source, do not replace working code, implement every previously specified merchant feature, and complete exhaustive deployment, configuration and functional qualification on an isolated Ethereum live fork through the existing GitHub simulation, then mandatory final full-stack CurveYield Security Intelligence qualification with Medium-or-higher remediation, retesting and verified complete PDF (DEV-11). This is a software-engineering specification, not a pitch, business forecast, presentation, or separate staking-product design.

## DEV-0. Definition of absolute success

Success is an evidence-backed implementation outcome, not a document, compiler receipt, workflow launch, unit fixture, or partial proof. The following conditions must **all** be satisfied on the same identified final source revision:

1. **Source preservation:** begin with exact v4 bytes listed in §1.1. Produce a minimal, reviewable diff; every changed Solidity line maps to a requirement or demonstrated dependency/failure; no replacement of working systems, new duplicate payment/economic records, unnecessary roles, arbitrary execution, unrelated refactors or speculative layers. Restore any unnecessary changes. Preserve upstream licensing, source headers and working public ABI/event behavior except explicitly required changes. Actual implementation must have every previously specified feature plus necessary holder/allocator/verifier integration. No abstract economic hook, dummy rate, unfinished extension, test-only override, false successful return or hidden fallback in final production artifact.
2. **Correct economics and authority:** all in-scope requirement IDs in §10 and Part I are implemented, independently tested, with all amounts, thresholds, units, fee receivers, storage ownership, permissions, event/call order, timing and edge conditions matching this blueprint and the original user decisions. No economically significant assistant-derived convention may silently replace a user rule.
3. **Actual deployed and configured system:** production-intended concrete bytecode for Merchant, Accountant, Escrow, exact primary holder commands, genuine rate verifier, reservation-aware allocator and associated existing vault/strategy/controller/sidecar counterparts; deploy/configure the actual suite on the specified live fork. Verify every immutable and constructor/configuration argument, deployed bytecode, actual native ABI, pool registration, roles, token routes, refund budget, fee destinations (including exact splitter code, owner, both Safe addresses and default 8000/2000 BPS), capacity, and share ownership. The three existing concrete/abstract source artifacts alone are not this.
4. **Exhaustive qualification via existing GitHub live fork simulation:** derive the exact complete ABI inventory from final compiled outputs. Execute **every public or external function/selector on every deployed in-scope contract**, including generated getters, inherited functions, overloads, authorization/configuration functions and views (read assertions on fork for views); cover every internal/private economic branch through callable paths. Exercise numerous relevant positive, negative, boundary, conflicting, repeated, state-dependent, cross-role, multi-account and multi-gauge conditions. Plan a substantive multi-hundred-case campaign (300 meaningful distinct cases as the prior engineering planning target, not a separately attested user numeric gate); actual acceptance depends on complete executed selector, condition, branch, requirement and accounting evidence, not an arbitrary count. Add more cases as necessary until all selectors, requirements and material branches are accounted for. No repeated empty tests, mock-only substitutions, skipped checks or inflated counts.
5. **Durable rigorous accounting proof:** save pre-state, receipt or view response, post-state, independently expected state/delta, actual state/delta, exact assertion result for **every balance-changing action** (including deployment/configuration movements, approvals, claims, remits, taxes, grants/revokes where appropriate, top-ups, extension, renewal, settlement, native vault deposit/redeem, configuration changing economic rights, and full exit). Expected reverts must prove no affected state/balance changes other than sender gas/nonce. Capture all changed accounts and all affected assets and liabilities. Preserve raw units and reproducible manifests under durable artifact/evidence storage, not a console summary. Require exact equality where deterministic and explicitly bounded rounding only where arithmetic establishes it.
6. **Full exit proof after functions:** under valid funded conditions, after each successful callable function usage/meaningful state transition, branch from the actual resulting fork state and prove all affected eligible principal and rent-refund entitlements can be completely collected/withdrawn, including original and unrelated users; test native, Convex, mixed routes where applicable; execute cross-contract sequences as well. For a legitimate full forfeiture assert zero eligible collateral remains, exact forfeiture recipient and all remaining eligible FXN returns. For a getter/view or administrative call that does not move principal, use a funded pre/post context and prove exit from that resulting state. For a call expected to revert, demonstrate exact rollback and original exit remains possible. No resetting state to before the tested action before demonstrating exit; snapshot branching is allowed after the tested action for isolation, with durable evidence of both branches. Scope exceptions only if logically impossible, explicitly identified (e.g. a never-funded invalid input has no withdrawable principal), not a way to skip a valid funded path.
7. **Genuine proof verification:** authenticated canonical Ethereum epoch-opening data reaches Accountant only through immutable Verifier. Verify an actual genuine proof over real authenticated rate inputs, independently rederive rates, and reject adversarially altered, forged, replayed, wrong-chain/block/gauge/root/output/order/program proofs. Synthetic rate inputs or a fixture verifier can test arithmetic but cannot qualify the real proof route. If full proof generation/anchoring is unavailable, report exact blocker and keep that required FXN proof path unqualified; complete unaffected work. No Merkl/EUD staking proof dependencies invented for this product.
8. **Keeper operability:** user-set-up persistent Cloudflare monitoring plus actual GitHub trigger path, correct on-chain authority, epoch opening/backfill, observation, expiry, liquidation, remittance and retries. Demonstrate automated threshold-triggered actions against fork, including duplicate jobs, missing rates, stale observations, restart, failures and receipt verification. Off-chain monitoring supplies trigger context, not authoritative accounting or a direct rate write. Continuous observation cannot reconstruct all changes between checks; consistent keeper coverage remains the practical solution the user approved.
9. **No open required failure:** no unimplemented, unsupported, failed or unexecuted in-scope requirement survives the final qualifier. If a required path genuinely cannot be exercised, distinguish it, identify why, do all other work, and mark overall qualification incomplete. Do not tell user "all done" on partial evidence. Report actual source status separately from actual runtime qualification, no independent-audit or production-launch claim unless established.

10. **Mandatory final security qualification:** only after the complete functional fork qualifier succeeds, execute DEV-11 in full on the exact integrated stack. Complete all applicable ordered plugin stages with actual scope and source evidence, repair all Medium/High/Critical findings, rerun affected and full required functional qualification and re-review the repaired exact revision for new security issues. The verified complete final security PDF and mandatory supporting record/workbook/operator report are the last qualification deliverables. A prior audit, scanner, partial report or green fork run cannot substitute.

### DEV-0.1 Mechanical completion predicate

A task is **DONE** only when its specified deliverable exists, the final diff proves the source obligation, each listed acceptance case has its required evidence, and all necessary linked tasks are done. A formerly passing result may be reused only to preserve history; final candidate acceptance must execute affected behavior on the same exact final revision. These are deliverable acceptance criteria, not new user approval gates. The security qualification is expressly required by the latest user amendment, after functional proof.

```text
implementation_complete =
  all(in_scope_requirements have actual concrete source/config mapping)
  AND all(required_contracts deployable, exact dependencies identified)
  AND no prohibited/redundant source behavior
functional_qualified_complete =
  implementation_complete
  AND github_run_completed_successfully_for_exact_final_source
  AND all(in_scope_contracts deployed and configuration asserted)
  AND ABI_inventory_count > 0
  AND actual_unique_executed_case_inventory_covers_all_required_conditions
  AND every applicable_selector exercised_under_relevant_conditions
  AND every requirement has at_least_one independent passing execution assertion
  AND every relevant internal branch has external execution evidence
  AND every balance-changing action has valid pre/receipt/post/expected evidence
  AND every required exit branch passes actual full eligible settlement
  AND all authentic proof and manipulated-proof cases pass
  AND all required keeper trigger/receipt/no-double-action cases pass
  AND no unclassified, missing, failed, blocked, or skipped_required rows
  AND source_preservation_review_passed
security_qualified_complete =
  functional_qualified_complete_for_exact_final_revision
  AND all_mandatory_security_intelligence_stages_completed_with_evidence
  AND complete_declared_source_scope_covers_entire_affected_stack
  AND no_open_substantiated_medium_high_or_critical_findings
  AND all_required_repairs_functionally_retested_and_security_revalidated
  AND final_security_record_and_detection_workbook_and_operator_report_delivered
  AND final_verified_complete_security_audit_PDF_delivered_for_exact_final_revision
absolute_success = functional_qualified_complete AND security_qualified_complete
```

A deliberately rejected operation is a **PASS** when the expected error and unchanged unrelated state are verified. A genuinely unavailable upstream operation is **BLOCKED**, not PASS. A scoped view with no transferable state has PASS on exact view response, no writes, and the funded exit checkpoint if an active position exists. Do not devise new arbitrary certification stages; execute the required final qualifier to completion, repair exact failures, rerun, and verify.

### DEV-0.2 Evidence integrity and scope

- Current task is document refinement only. No contract edits, new tests, workflows, deployment, or chain writes have been performed for this revision.
- All direct production transactions are outside this document. Work through GitHub's isolated localhost Anvil fork for qualification. Production execution requires the user's actual authorized deployment process; do not republish private OnlyBoost source. Originally supplied v4 base is the starting point; preserve private archive and retained Standard JSON provenance, not unnecessary public repo uploads.
- In scope: `FXNBoostShareMerchant.sol`, `FXNBoostAccountant.sol`, `FXNBoostEscrow.sol` in the current ZIP, minimal primary-holder integration, `FXNBoostVerifier` and its actual proof code, required reservation-aware allocator changes, actual registered corresponding vault/strategy/controller/sidecar integration, fee splitter and configured Stake DAO/CurveYield Safe destinations, and keeper workflow path.
- Test every function on every authored, modified, and deployed in-scope project contract. Call and verify exact upstream dependency selectors used by these paths at their actual fork addresses. There is no requirement to test every unrelated Ethereum protocol function, unrelated staking product, presentation or economic projection.
- The separate Stake DAO BoostHub/WantOwedLedger/Merkl/EUD staking stack is out of scope. Do not apply its caller bounties, ownership fee, proof program, staking share semantics or test exception to the FXN boost merchant. Prior commercial material and unrelated vault audit instructions are references only where the directly affected FXN interfaces need them.

## DEV-1. Source lock, baseline manifest and preservation rules

### 1.1 Verify before touching code

The latest user-supplied attachment is a byte-for-byte match to the earlier archive:

```text
FXN_Boost_Lease_Integration_v4(3).zip
SHA256 bfbd492b703159d9b6e5dcf33dc48d562d25cc82e4c365f57e2409d4a316554b
14 members; exact same bytes as v4, v4(1) and v4(2)
sdFXN/contracts/FXNBoostAccountant.sol    31784 bytes
sdFXN/contracts/FXNBoostEscrow.sol         8640 bytes
sdFXN/contracts/FXNBoostShareMerchant.sol 14162 bytes
```

The Git blobs recorded in §1.1 were rechecked on GitHub main at this review and all three match. The attached v1 blueprint also matches canonical v1 SHA-256 `bfb379b973fde38f84c04a3a294a80e4d6adffffa64cd401c785153b4ba633e9`. Preserve these exact source baselines and prior evidence. Resolve actual current project and workflow instructions before editing. Restrict edits to authorized scope/repository/branch. The later direct user instruction (transcript L825) requires the dedicated `sdFXN/` folder in `curveyield3/Smart-Contracts` for all project contracts and docs, plus local/versioned deliverables. The old `cyFXN Boost` directory is historical and preserved. For implementation, keep authoritative new files in `sdFXN/contracts/` and `sdFXN/docs/`, preserve superseded versions under the existing archive practice, verify exact GitHub and local bytes. This document revision changes only Markdown deliverables; no contract, workflow or test source is modified.

### 1.2 Contract-specific source preservation

| File | Already exists and MUST be retained | Smallest required additions/corrections | Acceptance |
|---|---|---|---|
| Merchant | Existing controller auth, config/cap, real gauge eligibility, capacity, quote, openLease, payment, excessLP, close, remit, collection, transient movement and exact approvals | Add narrow live compliance action forwarding to A.check, required extension and renewal credit path, exact atomic interim tax acknowledgement where needed, fix admission/config discrepancy only if proven; use existing internal transfer/collect/open paths | All existing selectors preserved, behavior regression comparison and every new path required. No duplicate economics/receipt, arbitrary holder execution or lasting custody. |
| Accountant | Existing Terms/Lease/Settlement, tagged16 epoch ring, pending protection, quote/fee/rent math, independent native entitlement verification, raw custody read, prepayment schedule, snapshot fields, closed disposition, valuation and actual rate interface | Make concrete by implementing sampled excess accrual with independent cursor, cumulative deductions/thresholds, extension prospective rate anchor/renewal credit, authentic ring dependencies for both cursors, exact interim disposition/ack and elapsed-epoch remittance across repricing | Existing five prepay scenarios preserved; no test-only hook; exact original snapshot and receipt authority retained. Cross-check every economic mutation. |
| Escrow | DepositRecord; single transferLeaseAssets action API and bookkeeping view, exact custody, protected heldFXN, existing Safe/splitter bindings (historical v4 routing), claim main/extra collateral yield, owner binding, cumulative checks, 1:1 shares | Surgically correct _remit partial-tax destination from SAFE to FEE_SPLITTER per H04; complete actual required interim tax/renewal authorization only where necessary. Current Remit/Return authority supports bounded cumulative transfers. Preserve working ABI, receipt protections and no generic payout. | Actual receipt ledger remains unique. No oracle, rent arithmetic, kick, new custody entrypoint, penalty rules or broad token sweep. |
| Fee splitter | Reuse actual existing compatible protocol splitter first; verify existing owner/recipient/ratio ABI and supported ERC20/vault shares | Required 80% Stake DAO Safe / 20% CurveYield Safe default, owner-configurable ratio, all merchant protocol proceeds; if actual existing authorized config cannot fulfill, minimal necessary implementation/add-on | Exact raw amounts and recipient balances for all protocol assets and ratio changes; no customer refund, reserve, custody or separate merchant fee ledger. |
| Holder | Existing primary locker/proxy implementation used by actual vault; native sharing allowed/accepted state | Exact two-state-specific commands as merchant, using real locker execution and state checks | Native grant/revoke originates same locker; no blind toggle, no general execution. |
| Existing OnlyBoost base | Existing deposits, withdrawals, sidecar routing, 1:1 shares, reward accounting, factory/strategy/controller, historical code | Surgical reservation constraint only where needed for all actual locker allocation routes. Fix affected observable defects at source if necessary; do not pursue unrelated code cleanup | Full original functional regression and actual reservation-aware tests. |
| Verifier | No concrete FXN lease verifier in ZIP; A already immutable VERIFIER-only | Actual proof verification/forwarding using proven cryptography and authentic opening-state binding | Real valid proof accepted; every altered/forged scenario rejected; no admin write fallback. |

Apply the full installed CurveYield Solidity Engineering process (including its governing production-reuse, minimality, ABI, security-boundary, compile and fork requirements). Maintain one living design compliance checklist derived from §10 and the canonical chat specification H01–H61; check it explicitly **before, during, and after** each implementation increment. Update actual requirement-to-source and qualification evidence as work proceeds; do not invent extra workflow gates.

Use existing project/compiler dependency settings (Solidity 0.8.28, Cancun, optimizer 200, viaIR false). If actual final inherited dependency requires a different setting, prove necessity, do not change just to pass a build. No local compilation/testing outside authorization. Prefer existing production mechanisms and current runner over another framework. Compare runtime bytes, storage layout, actual gas and full-path gas, not source character count. EIP-170 deployed runtime and actual initcode limits apply if applicable; don't add arbitrary size restrictions. v4 benchmark shows packed common customer key plus fee is not wasted and remote read is generally costlier: retain shared identity keys, not duplicated business ledger.

## DEV-2. Canonical arithmetic and representation conventions

All on-chain calculations use unsigned integer raw token units. For FXN and supported 18-decimal LP use WAD=10^18, BPS=10000, epoch length W=604800. For new eligible tokens only add decimal normalization if required and verified; do not assume every row is 18 decimals without actual token and ABI checks. Distinguish tokens, receipt shares, native working LP, adjusted veFXN and raw veFXN. Keep calculations inside A where economic. M sends actual current capacity/pricing inputs derived from native source, E uses only raw-unit bounds.

### 2.1 Capacity and pricing exact identities

```text
C = floor(T * V / S)                    # T total native gauge LP, V locker adjusted ve, S total ve
U = D + B + sum_i max(A_i - b_i, 0)    # b_i only if accepted owner == LOCKER
capBps = overridePlusOne == 0 ? universalCapBps : overridePlusOne - 1
limit = floor(C * capBps / 10000)
eligible new purchase requires A > 0, S > 0, U <= limit, A <= limit - U
independent = floor(T * currentAdjustedVe(beneficiary) / S)
chargeable = A - min(A, independent)
minCollateral = ceil(minLP_WAD * 10^LP_decimals / WAD)
collateral = max(minCollateral, ceil(A * collateralBps / 10000))
price curve interval = [floor(U*WAD/limit), floor((U+A)*WAD/limit)]
```

Use candidate `A._fee` and `_curve` exactly for existing purchases. Breakpoint trapezoidal integration is defined in §4.4; choose integer calculation as current source and compare independent high-precision rational plus documented integer truncation, not floating-point prices. `U` includes real native shared LP even where excess/non-merchant; only add each missing reserve. It is never `max(sum A,sum accepted)`. Quote does not mutate capacity. Order uses full A for curve interval even if some independent power earns a rent deduction. Same supplied asset/vault LP for collateral, reserve and actual sharing. After collateral funding, re-evaluate live total use and configured limit; if now insufficient revert all. Price calculated before own collateral funding as existing design.

**Deterministic capacity examples (whole LP, scale in actual test):**
- T=10000, V=200, S=1000 ⇒ C=2000. For cap 50%, limit=1000. D=100, native shared B=210, unused reserved=110 ⇒ U=420. New A=580 fits exactly; 581 reverts.
- Existing admitted leases 120 allocated/160 accepted; 100/40; 50/unaccepted; unrelated shared=10; D=100. U=100+210+60+50=420. A customer's changed deposited LP 40→0 increases unused reserve by 40 while native shared decreases by 40; U is invariant. 160→170 excess increases U by 10. Acceptance of a previously unaccepted 50 LP up to paid allocation changes native shared and unused oppositely.
- Cap zero rejects positive new lease; no change to legacy exit/collection. If capacity falls, keep purchased reservations until proper release and prohibit additional allocation that exceeds it.
- Native user owns independently supported 30 LP, purchases 100 LP ⇒ chargeable=70, collateral/reserve/compliance use 100. A quote with beneficiary independent >=100 has zero base rent but still collateral/grant/reservation.
- Default min/max 20/50%, whole curve average 35.675%; exact u points 0/.20/.85/1 produce 20/29/44/50%. Test cap50% with U=0..limit spans same curve. Amount spanning .15→.25 requires split at .20, not endpoint. Tiny incremental purchase may be below one WAD normalized unit; preserve industry's integer truncation and candidate zero-width fallback, no division by zero.

### 2.2 Fixed epoch rent and immutable history

Epoch e = floor(timestamp/W), start=e·W, end=(e+1)·W. The native full-boost per raw LP rate is based on epoch-opening inflation, normalized gauge weight and actual working supply; for 18-decimal supported LP/FXN candidate WAD-scaled rate is `floor(inflationWeiPerSecond * relativeWeightWad / workingSupplyRaw)`. Verify exact actual native types and selector behavior, rate unit conversions and active/disabled state before claiming proof. An authenticated genuine zero has a tagged entry; missing must revert, never become zero. Ineligible/zero-supply gauge must not quote where the rate or capacity is undefined. If the verified native model makes distributable per-LP rate exactly zero, explicitly authenticate that zero condition, never substitute arbitrary zero for missing/inconsistent data.

For each commercial fee tranche with fixed fee f, allocation a and epoch rate r:
```text
R(a,r,seconds,f) = floor(floor(a * r * seconds / WAD) * (3*f) / (5*WAD))
increment = R(a,r,to-origin,f) - R(a,r,from-origin,f)
origin = max(lease_start, epoch_start, tranche_start)
from,to within exact included elapsed interval, never beyond lease_end
```
Candidate integer formula is `A._rent`. Sum exact differences of cumulative values within each epoch/tranche. Repeated reconciliation in one segment must yield exactly same rent as one accounting call to same final time. Never price unrelated rewards, current live rate for past missing epoch, or flat dollar price. Future estimates use latest established fixed rate only as preview, not historical record. Opening: two epoch buckets: remaining seconds of opening epoch plus next full epoch (selected 2–8 makes both valid), with same established opening rate for estimate of next. No additional mandatory up-front entire term.

Packed rate history stays 16 entries, two tagged 128-bit records per slot (96-bit rate + 32-bit epoch+1), latest tag. Bounds on tag and value and safe arithmetic; never overwrite established valid entry. Preserve active dependency on earliest unaccrued regular rent **and earliest unaccounted excess interval** even if different. Suggested minimal implementation maintain pending count at min(rentThrough, excessThrough) for each active lease (when both finished remove dependency). Do not remove regular accounting debt by pruning. If missing active pool history, record only sequential authenticated opening entries, reconcile dependents before eviction, keeper retries promptly. For inactive pool with no active obligations gap may be skipped; quote still needs current entry. Late collection of final closed record never calls historical rates.

### 2.3 Attribution of actual paid FXN and refunds

Escrow cumulative received FXN amount is sole token receipt truth. A's economic prepayment words are nominal future schedule, not receipts. Preserve latest v7/v10 convention and exact fixture regression:
- In every payment, accrue actual elapsed rent up to time (using fixed proof rate) before receipt movement. Reject wrong owner, zero, invalid/overpaid closed debt. For active total actual receipts `P`, rent incurred `R`, remaining nominal unearned amounts `N`, next payment `x`: available for additional nominal attribution = min(x,max(P+x-R-N,0)). Use chronological future epoch bucket room under latest estimate; if already assigned greater than forecast do not reprice existing bucket. Attribution zero if no future billable time. Unassigned surplus remains ordinary refundable credit. Reanchor a partially filled bucket at actual allocation time consistently with existing source. Existing bucket amount before any top-up is `floor(amount * (end-t)/(end-anchor))`, zero after end. No per-second historical mapping.
- For voluntary early close (not forced reason), `credit=max(P-R,0)`; `unused=min(credit,sum unearnedBuckets)`; `refund=credit-unused+floor(unused*refundBps/10000)`. The retained rent obligation includes nonrefundable amount `unused-floor(unused*B/10000)`. At ordinary expiry all duration elapsed, no penalty. Forced forfeiture current candidate has no additional voluntary penalty, only actual accrued obligation and forced LP disposition. If receipts are below rent, there is no credit/haircut; deficit handled by payment or collateral. Do not conflate actual rent rate drop credit with unused duration.
- A.closedSettlement stores finalized rent obligation/excess/closing collateral value/customer/reason, no actual token receipt copy. E actual aggregate paid and remitted accessible at late collect; top-up reduces outstanding due and eligible final deduction; no need old rate history.
- Prior FXN remittance cannot spend actual attributed future fees belonging to a different lease. Retained <= actual receipts; refund = actualPaid-retained. Amount remitted earlier may exceed final retained only if actual legitimately calculated final disposition changes; escrow surplus-funded reimbursement cannot touch other leases.

### 2.4 Exact extension pricing convention and storage (engineering decision; no historical repricing)

User says extension updates lease rate according to current usage; second payment on existing lease does not update rate. This implementation convention is required for a deterministic development baseline, explicitly not a verbatim user selection of original-vs-added future scope:
- Existing active lease (not expired/finalized) owner initiates. Reconcile old rent and fresh compliance through extension timestamp with old fee. If it should be liquidated under existing rules, do not let extension erase reasons/debt; preserve lawful close path.
- New expiry must be a later native epoch-end, no greater than `(floor(now/W)+8)*W`. Preserve same purchased A, customer, beneficiary, gauge, deposit and original snapshots, no extra reservation or new ID. No reduction/duplicate of A. Additional purchased LP is a distinct feature **not** required by user; don't add resizing.
- Reprice fixed purchased allocation prospectively from extension timestamp. For active full U which already contains its footprint, price against `baselineUsed = U - A` (own purchased A counted exactly once, any actual excess remains in baseline); new interval [baselineUsed,U]. Do not use [U,U+A], which double-counts own reserve. Validate registered gauge/native eligible/current cap and proof; if current U already beyond limit do not prolong overbooked capacity; leave original obligations/exit intact. Use the existing chargeable allocation recorded at original opening; do not silently reduce or increase chargeable LP due to later independent changes. **Preserve chargeable LP through extension** unless a separately requested policy changes it; user said update rate, not allocation. Current independent ownership still matters to native removal verification.
- Set a minimal new current pricing anchor after reconciliation. Maintain total accrued amount already earned. Within new partial epoch, `origin=max(epoch_start,currentPricingAnchor)`. No unbounded history of rate tranches: record immutable events per extension and enough economic state to calculate only current unaccrued tranche. **Critical dependency:** open `assetDisposition` currently recomputes partial current-epoch rent from current term origin; after multiple fee changes it must instead exclude all accrued current-epoch rent across old and new tranches from prior-epoch remittable value. Retain a minimal carried current-epoch accrued total or equivalent cumulative finalized prior-epoch rent; rollover incorporates once. Do not subtract recomputed current fee from entire past current epoch; this could release unearned FXN or underflow. Same care for excess per pricing interval; reconcile observations before changing fee so no old-fee debt repriced.
- Re-evaluate future payment estimate against updated fee and end, count actual unearned old buckets/remaining credit once; do not recast old paid nominal amount as more FXN received or retroactive earned rent. Existing attributed future amounts preserve raw value, anchors, and expiry-of-bucket meaning; use additional actual FXN top-up or unallocated ordinary credit for new future estimates, respecting chronological distribution. User may extend without forced full-term payment; no new mandatory up-front fee beyond original purchase rule. Retain existing overdue logic. Extension quote explicitly shows any due/credit and revised terms; enforce requested maximum fee/payment where appropriate if adding a quote-bound selector. General fallback or unrelated price policy changes prohibited.
- On ordinary renew after expiry/finalization, provide a minimal atomic renewal option that applies actual available FXN refund/reimbursement as credit toward new lease's required initial FXN, with actual customer consent and no duplicate claim. Logical path: old valid owner close/finalized collect per existing native checks, obtain exact authorized FXN refund to M temporarily; same gauge/beneficiary new opening uses actual credit first and pulls any difference; E new receipt records actual transferred FXN, excess refund returned original owner or explicitly prepaid by owner; old record deleted only after successful old settlement, then new ID/reservation and native grant valid. Same LP principal returned or reused only with explicit customer consent and exact actual movement; not required to add arbitrary token reuse. If either leg fails revert both. Owner can still collect separately and make a new purchase. Forced-liquidated lease cannot restore forfeited LP via renewal; any legitimately available FXN refund may be collected for a new purchase. No autonomous renewal. Test atomic old/new balances (including wrong owner, stale quote, expired boost).
- Reconcile user overpayment credit toward renewal before charging new funds; actual raw moved between E→M→E with distribution bounds, never merely copying a balance in A and counting it twice.

**Do not conflate the design convention above with original written approval:** user gave lease extension and current-utilization reprice policy. Exact existing-unelapsed tranche interpretation was previously unspecified, now prospectively defined, no backdating, no extra obligations. Preserve raw facts and record any actual divergence if user later explicitly specifies a different future-scope rule.

## DEV-3. Excess-use settlement: implement the missing economics, not guessed historical truth

This is the principal unfinished part of the supplied Accountant, whose `_excessCharge` is abstract. The user explicitly clarified that changes between checks cannot be reconstructed, and that consistent persistent keeper oversight is the fix. The convention here makes the already selected sampled approach fully deterministic while disclosing its limitation. It is not proof of continuous LP balance or exact historical exposure; no new historical proof layer for ordinary balances.

### 3.1 Sample interval and state ownership

Define `rentThrough` (existing l.through) and `excessThrough` (reuse/interpret observation cursor or minimal separate cursor). Preserve opening snapshots and current observed LP. One billable interval starts at the last successfully accounted compliance cutoff, not the last generic view or ordinary rent reconciliation. Opening initializes both cursors at start and before change reads actual beneficiary LP. At any legitimate compliance action before/at expiry take a direct native `gauge.balanceOf(beneficiary)` within that transaction; *current observed excess* `x=max(s - purchased A,0)` is sampled proxy for the new unaccounted [excessThrough,min(now,end)) time. This is the v1 retrospective convention: neither retroactively claim exact history nor attempt to trace changes wholly between observations. At same-timestamp check x may update observation, new elapsed charge=0. No negative charge.
- Split new sampled interval on every crossed native epoch; fixed rate per actual epoch, commercial fee applicable to the interval, incremental 60% of full boost, x raw LP. Use same deterministic WAD rent formula, and difference-of-cumulative arithmetic across contiguous segments with identical sample x and current fee/rate (one minimal economic segment anchor if necessary) so repeated checks do not grow rounding error. If sample changes, that ends one sampled segment; new amount applies only to fresh elapsed interval. Ordinary rent reconciliation does **not** automatically consume excess cursor without actual sampling. Before fee extension, reconcile fresh excess on old terms so intervals never span unaccounted commercial fee changes.
- Case when check arrives **after** expiry: do not apply a post-expiry balance change to expired time. Bill only remainder up to `end` using last successfully observed pre-expiry balance; do not charge after end. At exact expiry a genuine current sample at that timestamp may be used. Persistent monitor should observe at/before expiry, close as soon as possible; retain reservation until cleared. This late-tail convention avoids applying post-lease deposits as past excess, and is a disclosed engineering convention.
- If any needed historical rate is missing, do not advance excess cursor or overwrite its accounted baseline with an unaccounted sample, do not invent rate. Either leave check unchanged (revert with clear missing/incomplete status) or only commit strictly proven completed intervals with their actual sample anchors and explicitly retain unpaid remainder. For lean integration prefer complete check atomicity: no advancement of compliance state until all elapsed segments verified, keeper backfills and retries promptly. Ordinary rent reconciliation may independently make proven progress. Before final settlement, extension or remittance requiring completed history, verify the relevant segments reconciled to required cutoff; an accrual cursor capped by missing history is not complete. Protect both cursors in rate ring until debt is persisted. A caller may not force eviction by advancing only rent cursor.
- Use one compliance path called from narrow keeper-triggered merchant state-changing action and required owner pay/extension/close flows; preserve existing public excess read (anyone can observe). Authorization of state-changing keeper check should reuse existing ProtocolController per-selector authority for keeper rather than invent standalone owner/keeper registry; this is an engineering boundary to reduce arbitrary timed billing by outsiders, not an extra gate on owner close or eligible nonowner close. Existing `closeLease` eligibility (owner, expiry, qualifying reason) remains enforced by A; no extra wait requirement.
- Do not use off-chain reported LP or monitoring timestamps as asserted actual on-chain deposit; monitor reads and triggers, chain measures. Store last on-chain observation timestamp and actual value; event emits raw sampled amount, interval, charged FXN, reason/disposition, enough to reproduce without unbounded storage. Existing historical snapshots remain immutable.
- Periodic LP checks detect over-allocation regardless of independent ve power: compliance uses full purchased allotment. No claim that user exclusively controls holder or actual LP deposits.

### 3.2 Cumulative threshold policy, partial deduction and one economic ledger

Original user rule: excess charges **exceed 90% of deposit value** ⇒ full collateral forfeiture + cancel; overdue rent **exceeds 85% of deposit value** ⇒ lease may cancel and liquidate; distinct causes. Escrow moves both ordinary partial LP taxes and full forfeitures in kind to the single fee splitter; splitter distributions follow DEV-4.4 (latest user amendment). The existing source compares unpaid excess and rent debt against remaining LP value; interim deductions were not yet implemented. We must not let a series of small interim taxes erase the historic excess-use forfeiture criterion.

Use original funded LP principal Q, already transferred active excess-tax LP q (read actual escrow `taxedLP`; active partial taxes are excess only), remaining principal `L=Q-q-liquidatedLP`, valuation `V_L` FXN for L, current outstanding uncollected economic excess X, actual elapsed rent R/payments P. All calculations A-only:
```text
dueRent = max(R-P,0)
excessUsedLP_exact = q + X*L/V_L   # compare as exact rational / checked mulDiv
excessReason = excessUsedLP_exact > (90*Q/100)
overdueReason = dueRent > floor(85*V_L/100)
if positive principal and valuation missing/zero: no fabricated value or unauthorized transfer
reason = excessReason ? 2 : overdueReason ? 1 : 0
```
This cumulative LP-equivalent test is the explicitly selected engineering interpretation for settling prior deductions; aligns “use exceeds 90% of deposit” with original principal and prevents fragmenting deductions to escape full forfeiture. At first check q=0, L=Q, matches user rule X>90% of value. Outstanding unpaid *rent* is compared to current **remaining** collateral value (existing candidate); do not add X to rent threshold or compare mixed causes. Use rational comparison before rounding to avoid exact-equality false triggers, use safe full precision multiplication/division predicate; do not overflow. If V_L=0 with positive collateral and positive obligations, stop with explicit missing/unavailable valuation, recover authorized route. If no principal remains following actual forced liquidation, preserve completed reason and refund rights. Ordinary pre-close active principal should not be exhausted by unchecked taxes; >90 criterion triggers first.

If reason!=0, no separate partial excess transfer during this trigger: merchant enters common close flow, clears native entitlement, A emits final disposition, all remaining shares transfer in kind to fee splitter when authorized. Already transferred ordinary excess taxes remain accounted once through the fee splitter; **do not claw them back or double-forfeit**. Only entire remaining eligible LP can be newly forfeited. Payer still entitled to any separately legitimate FXN refund under final obligation; keeper no payout for owner.

If reason==0 and X>0, authorize partial excess tax while active. Avoid repeated upward raw LP rounding harming small payments:
```text
taxDeltaLP = min(L, floor(X * L / V_L))
creditFXN = min(X, floor(taxDeltaLP * V_L / L))
if taxDeltaLP == 0 OR creditFXN == 0: no transfer, retain debt
else:
    authorized cumulative taxedLP = oldActualTaxedLP + taxDeltaLP
    actual successful escrow tax transfer goes in-kind to FEE_SPLITTER
    X := X - creditFXN precisely once after independently verified actual delta
```
Interim floor plus carry residual is a disclosed implementation choice, protects against overtax via repeated keeper checks; ordinary **final** raw LP deduction retains candidate ceil to whole raw LP capped to remaining collateral. Use same valuation snapshot for authorization and economic credit; do not revalue after transfer to compute credit. Do not duplicate cumulative actual tax in Accountant storage; derive from E's actual record, temporarily hold bounded authorization/expected delta/credited FXN only for atomic operation. New pending authorization must not remain usable at transaction end; use an in-transaction single-use authorization compatible with current Cancun state or minimal ephemeral accounting state strictly cleared atomically. No new persistent parallel escrow accounting.

Minimal transaction pattern: M invokes A check (A computes live observation, economic charge, reason, exact disposition); if reason=0 and taxDelta>0, M invokes E's existing Remit action (E independently reads A's current authorized cumulative disposition, validates exact raw amounts and actual depositor and vault); after actual receipt increase, A confirms authorized delta and decreases economic excess exactly once. Existing E.Remit can transfer active tax if A authorizes it (current A returns only existing taxedLP; change A authorization first); only add the smallest required acknowledgement/authorization to A/M, no open-ended transfer primitive. If acknowledgement fails, E and A changes revert; no charge/transfer remains. If no tax due, no zero-transfer redundant call solely to generate activity. If simultaneous prior matured FXN fee remittance is allowed, use the same cumulative disposition/one action, separately account exact deltas. Repeated check at same timestamp cannot retax settled FXN obligation. Ordinary unpaid rent still payable until final collection; this partial tax path does not automatically harvest rent collateral before owner may pay. For a valid active payer top-up, accrue rent/sample excess first without prematurely forcing a rent-only close, receive actual authorized FXN, then evaluate rent-overdue with increased actual receipt. Excess remains independent and cannot be erased by rent payment. A finalized forced closure cannot be reversed by paying. Preserve the ability to cure overdue rent before valid liquidation is mined.

Final ordinary close: A freezes value of remaining principal and final rent/excess obligations; before final return user may pay outstanding ordinary FXN rent if closed-ready, E executes final tax and returns remaining LP. Compute `remainingFinalDebt=max(finalRent-actualPaid,0)+unpaidExcess`; final `taxLP=min(L,ceil(debt*L/frozenValue))` for legitimate positive value; no already settled excess in unpaidExcess. Reward yields separate. Final tax, all remaining forfeited collateral and earned FXN go to the same fee splitter (DEV-4.4). No DEX swap, no arbitrary recipient.

### 3.3 Required numeric cases and double-charge proof

Use integer raw amounts and independent reference; examples expressed in whole LP/FXN for clarity (test exact scaled units and ±1 raw unit):
- Q=100 LP, value each=1 FXN. Initial X=89 ⇒ no force, partial tax 89 to fee splitter, X becomes 0, q=89. Later X=1 ⇒ at 90 exactly, ordinary not forced, may transfer 1. Later new excess >0 ⇒ cumulative raw-equivalent >90, all remaining shares liquidate and revoke. Previous deductions routed through splitter are not moved again. Compare against a single accrued >90 check (both reach required full forfeiture condition; actual prior split distributions are accounted once). Never use strict > based only on latest tiny debt to hide cumulative use.
- Q=100, value=100 FXN, due rent 85 ⇒ no forced rental liquidation; 85+1 raw FXN ⇒ reason 1 and all remaining shares. Overdue test independent of ordinary excess; q=20, V_L=80 ⇒ overdue 68 exactly does not trigger, >68 does. With both reasons true record reason 2 deterministic candidate priority, derive exact still-eligible remainder, no duplicate payout.
- No LP tax when debt converts to less than one raw LP / credit rounds zero; residual retained. Check repeated at same timestamp or same authorization replay yields no extra charge/tax. Final rounding ceil once.
- Native sample 0, below A, exactly A, A+1, several multiples, accepted versus unaccepted, initial snapshot before payment, same timestamp changes, a zero→over→zero sequence entirely between observations undetectable as user acknowledged, after-expiry changes ignored for tail, across epoch boundary with changing fixed rate, missing rate backfill, user top-up, extension fee change, long gap; record what was observed, not fictional historical schedule.
- Price variation between multiple checks: q uses actual raw deductions, X converted at current proper V; verify historical credited debt not recomputed after previous authorization. Wrong receipt/unauthorized tax/direct escrow attempt/replayed acknowledgement must revert and show exact unchanged state.

## DEV-4. Native sharing, actual custody and precise state transitions

### 4.1 State-transition executable contract (sources preserved)

State is derived from records, not a duplicate status registry. NONE (no active/closed/escrow record); OPEN (A active record, E funded, holder granted; acceptance may be pending); CLOSED_READY (A closed record, E receipt, reserve removed only after native cleared); COLLECTED (records deleted, event history remains). No intermediate externally observable funded-but-unreserved state and no mandatory cancellation wait.
| Call | Preconditions | Atomic postcondition / failure |
|---|---|---|
| M.quote | eligible actual gauge/vault, current valid proof, capacity and min/max | exact preview without write; eligible quote/open parity incl. metadata. |
| M.openLease | selected controller/gauge/beneficiary, valid quote bounds + caller balances/approval | A.open before collateral/native grant; snapshot raw beneficiary LP/ratio/native ve, reserve, E deposit and actual receipts, capacity recheck, holder state-specific grant. All-or-none. Lease id never reused, actual payer authenticated rather than just beneficiary. |
| Native accept | actual beneficiary and existing grant per actual native ABI | native owner association, capacity still paid reserve; no merchant on-behalf invented selector. |
| M.pay | saved payer, positive amount, active or ordinary closed debt | reconcile (fresh sample when required) actual historical proof, update only new future attribution; E exact FXN receive; no LP deposit or fee mutation. On closed ordinary positive due max exactly debt; forced close cannot resurrect forfeited principal. |
| M.checkLease (required new narrow action, name illustrative) | actual authorized keeper via controller for stateful checks; public view M.excessLP remains | direct A query/sample, recognize exact reason, authorized in-kind tax/credit or common close; no caller-selected economic amount or asset recipient. All atomic or state unchanged. |
| A.reconcile(ids) | existing permissionless bounded actual valid id list | regular earned rent progress; no arbitrary moves, no fabricated sample, protect dependency on excess. |
| M.extend/renew (required) | actual payer, current proof, horizon/valid eligibility/current combined cap and consent | DEV-2.4 quote/reprice prospective, no duplicate reserve or receipt; atomic actual credit and funds. |
| M.remit | exact A disposition read + E record | previous completed earned FXN only, eligible active excess tax if valid same check authority; no refund or ordinary final tax prematurely; no arbitrary recipient. |
| M.closeLease | actual owner anytime; nonowner only if real expiry or qualified reason | state-specific H revoke, A current native entitlement verification/update as necessary, final actual rent/excess, reserve release, compact closed settlement; owner E.Return and M forwards then A.collected same tx; keeper in-kind force remit if applicable, only owner later collects. Failure rolls all back. |
| M.collect | saved payer + closed-ready A/E matching actual receipt | E independently checks cumulative disposition, existing reserve backing, principal vault withdrawal and exact FXN. M forwards exact owner then calls A.collected; all records deleted at complete success; no repeat. |
| E.claimRewards | actual registered FXN vault, fixed recipient | main or extra vault reward claim exactly to fee splitter; no customer principal or rent movement. |

Native holder must be *same primary locker* as actual controller/factory/strategy. Verify holder's actual caller identity; no shortcut where helper contract alone calls gauge as its own staker. Implement `shareBoost(gauge,beneficiary)` and `cancelBoost(gauge,beneficiary)` as state-specific wrappers on actual native sharing; a native toggle must only execute if transition is needed, check allowed current state before/after, prevent accidentally enabling during cancel or disabling on grant. Verify actual supported native accept, `isStakerAllowed`, `getStakerVoteOwner`, `sharedBalanceOf`, `workingBalanceOf`, `veProxy`, `ve()`, minter permission and actual selector. M can only call exact intended holder commands, not arbitrary execution. A existing proof of current legitimate boosted entitlement is authoritative, not raw historical snapshot cap: H→A verifies grant no longer allowed and accepted owner no longer LOCKER; own or another legitimate native share uses actual current owner combined LP, global T/S, adjusted ve, 40% base + 60% contribution, proportional current beneficiary LP, capped to actual LP; safe if actual stored working balance ≤ lawful max. At zero/40% and already correct do not call kick merely for appearance. If stale positive excess, use existing approved native `mint_for` (beneficiary gets native rewards), otherwise correct native `kick`; reread and prove no rented excess. No new approval prerequisite, kick mandatory only if necessary, no forced epoch delay or arbitrary wait. If actual required update cannot work, fail atomically; fix actual legitimate native route or report unqualified. The forwarded older assistant text described retaining a pending-cancellation fallback, but the more recent committed atomic implementation removed the mandatory epoch-delay mechanism. Do not resurrect that removed mechanism or treat time passage as successful settlement. An independently authorized separate expiry/keeper closure can retry from a valid current state; no pending state may release collateral/reservations before native clearance. A failed atomic user close cannot persist a revocation by definition. No clearing reservations or returning principal on failed cancel/update.

### 4.2 Escrow and actual token flow invariants (every action)

E.bookkeeping(id) existing sole actual record. Common id and depositor intentionally repeated as identity, not duplicated economics; actual deposit/principal, cumulative paidFXN, remittedFXN, taxedLP, liquidatedLP exclusively E. Accountant reads once or derives new scope; M forwards exact tokens and clears allowances; no lasting M/A balances. E performs registered corresponding 1:1 vault deposit (raw LP loss from merchant / vault LP principal and matching E shares), exact receipt check, no earned yield belongs renter. For Return exact eligible shares redeemed to merchant raw LP and passed to original depositor; E independently reads A entitlement regardless of merchant inputs. The fee splitter receives ordinary deducted shares, compelled liquidated shares, collateral main+extra rewards and authorized earned FXN; all are then distributed under DEV-4.4. Neither Safe receives direct escrow protocol-proceeds transfers. Never interpret in-kind liquidation as DEX sell. Reserve formula:
```text
heldFXN = sum_active_or_closed(E.paidFXN - E.remittedFXN)
actualFXNEscrow >= heldFXN
surplus = actualFXNEscrow - heldFXN
per return R = actualPaid - finalRetained
incrementalFee = max(finalRetained - priorRemitted, 0)
needFromSurplus = max(priorRemitted - finalRetained, 0)
verify actualFXNEscrow - heldFXN >= needFromSurplus
returnLP = originalLP - cumulativeTaxLP - cumulativeLiquidatedLP
```
If existing E formula read is more direct, assert algebraic equivalence. Protect all other lease receipts, actual deposited principal, and unclaimed liabilities after every call. Direct protocol reserve funding above protected held amount is permitted, record contribution and unallocated surplus. No release of current/future prepaid rent as finalized earlier epoch. Before close, finalized prior-epoch rent cumulative must remain correct after extension; verify exact A.disposition and E.Remit deltas. After Return no E record, no A closed or active record, no lingering permission, correct unchanged unrelated liabilities. Include three simultaneous leases with different rates, some forced, some ordinary, some late collect. Failure (oracle, vault deposit/withdraw, grant/revoke, required kick, reserve shortfall, transfer, insufficient approval or slippage) retains all prior state; no generic fallback transfer or partial success. Do not add any "rescue" unrelated to specified custody.

### 4.3 Exact liability valuation and supported pool config

Keep actual native E/RV 1:1 principal, quote raw principal only. Stable pools: stable peg=USD1, use existing registered Curve pool `get_virtual_price()` and actual existing OmniRouter `price_oracle(FXN,USDC)` normalized WAD; kind 1. For FXN-containing pools, exact token index and actual signed int128 or unsigned uint256 `calc_withdraw_one_coin(one_whole_LP, fxnIndex)` (kinds 2/3); multiply for raw remaining principal. No actual swap/withdrawal for valuation. Current validated source assumes 18 decimals; verify the actual LP and FXN token per configured pool or normalize deliberately and test. Reject invalid pool/index/LP/vault mapping rather than silently guessing, document exact verified ABI/addresses. Existing actual stable FXN→USDC route missing at recorded fork: authorized configuration **on isolated fork using actual router control and real supported path**, no fake production oracle. For any future live configuration require actual authorized owner; current task no production change. If route cannot be established, stable pool path remains unqualified; no fake price. Oracle returns whole USDC per whole FXN at 1e18 despite USDC 6 decimals. Verify native stable virtual price/FXN one coin quotes on actual eligible pools. A deliberately configured invalid metadata must not lead to incorrect authorized quote/settlement; preserve original working code and apply narrow correctness check at actual registration/quote where needed.

### 4.4 Mandatory merchant fee splitter — latest direct user amendment

All **protocol proceeds** from this merchant suite route to one configured fee splitter (not directly to either Safe): finalized earned FXN rent and legitimately retained cancellation fees; ordinary paid collateral taxes/deductions; full in-kind liquidated/forfeited collateral shares; main FXN and all eligible extra collateral-generated rewards. User explicitly confirmed: **80% to the Stake DAO Safe / 20% to the CurveYield Safe by default, owner-configurable ratio**. This supersedes every older split-recipient rule. Do not apply the splitter to deposited principal, current/future protected FXN, dedicated reimbursement reserve, claimant refunds or returnable principal; those are not earned protocol proceeds. Do not change unrelated vault or staking fee policies.

Inspect actual existing CurveYield fee splitter, its verified owner/configuration ABI and exact actual Safe addresses. Reuse an existing compatible configured splitter before adding any code; if it cannot support the specified behavior, add only the necessary functionality in the authoritative splitter, not M/A/E. Escrow's supplied v4 `_remit` has `if (tax != 0) IERC20(vault).safeTransfer(SAFE, tax)`; the required surgical change is routing that ordinary tax to `FEE_SPLITTER`, leaving liquidation, FXN fee and reward paths to the same splitter. Keep existing public getter/constructor compatibility where required; don't gratuitously delete/restructure code. The splitter must support each actual reward/ERC20 and in-kind vault share token without forcing a sale. Its actual verified owner alone may adjust the ratio using its native existing auth; don't create broad new roles. Exact ratio arithmetic: one configured share in BPS (default Stake DAO 8000, CurveYield complement 2000); naturally bounded 0–10000 and total 10000. If existing correct distributor uses different precision, convert exactly. For each distributed raw token amount N, proposed deterministic integer convention: Stake DAO receives floor(N*stakeDAOBps/10000), CurveYield receives N minus that amount (no dust loss). Existing compatible mathematically conserving rounding is acceptable if documented. New ratio applies to future actual distributions; already completed transfers are immutable. No speculative retrospective allocation ledger. Record owner, destinations, current ratio, change events and actual per-token reconciliations using native existing functions. Verify balances before/after ingress and distribution; no commingling or use of protected escrow assets.

Qualification T20: verify all categories independently and mixed (earnings, retained cancellation fees, partial taxes, full forfeiture, each main/extra collateral reward, actual ERC20/vault shares), default 80/20, owner-authorized change and nonowner rejection, boundary/rounding including one raw unit and zero/100% allowed where actual ratio API supports them, multiple distributions and multi-user mixed receipts, prior completed distribution unaffected, no double pay, no direct tax transfers to either Safe, recipients preserve in-kind units, protected refund/principal/reimbursement budget unchanged. Check actual existing splitter ABI including every in-scope selector and exact two recipient balances, not only that Escrow sent funds. Test failure/rollback and eligible full exits. No already-implemented or runtime claim.

## DEV-5. Genuine rate verifier and keeper as specified

### 5.1 Exact proof statement, transport and acceptance

The user selected a separate ZK verifier that approves the keeper-supplied file/data before Accountant accepts it. Preserve `A.recordRates` immutable verifier-only write; no direct keeper/admin/mocked production bypass. Build verifier after A/E policies, proof program and exact source/chain anchor. Select a genuine established verifier/proof implementation suited to actual chain/state verification, reuse unchanged verified primitives; proof format/library is engineering choice, not user-specified technology. Do not add a general-purpose verification market or unrelated cross-chain relay. Required proof semantic inputs (canonical encoding, domain-specific, nonmalleable):
- Source chain and relevant protocol/contract identities; actual Ethereum canonical execution block/state root and timestamp at epoch opening; defined native epoch `e` and epoch_start; prove it is the first canonical qualifying execution block at or after boundary, using previous canonical block timestamp < boundary ≤ opening block timestamp. Use its authenticated block-end state matching actual archive `eth_call` at that block (implementation convention); if actual native gauge records use another exact boundary state, demonstrate counterpart semantics and preserve user epoch-opening timing, not arbitrary later sampling. Choose finality/reorg anchoring that is truly authenticated on chain: no trust in RPC-provided header/keeper assertion alone. Authentic consensus or appropriate on-chain canonical state-root anchor; document trust assumptions, verify root is valid for source block, not submitter-selected. If exact canonical anchor cannot be implemented with proven mechanism, mark proof path blocked rather than weakening requirement.
- Canonical eligible gauge identity list and ordering, verify deployed code/proxy storage and proper inflation/weight/working supply/active status reads (including needed source state and native computation). Prove exact rate formula, valid zero cases, range/units, source gauge identities and epoch. Proof of arithmetic over unauthenticated values is insufficient.
- Output binds exact encoded ordered array of gauges and uint96 rates plus epoch and domain/program/version/anchor; verifier decodes only verified payload and forwards verbatim via existing `recordRates`, no post-verification substitution or extra batch. Verify exact intended key/program on chain and proper invalid/malformed proof handling, duplicate and ordering constraints; A independently checks chronology, bounds, active continuity and pending eviction. Prevent stale/wrong-chain/epoch replay as relevant, no direct privileged override.
- Proof release qualifies actual positive genuine record(s) on actual authenticated Ethereum base states, independent raw rate calculation and actual A write/remain. For testing new local fork blocks with no mainnet consensus proof, create genuine test proof for that explicitly isolated fork history/authenticated anchor with domain separate from production, plus actual historical L1 anchor verification. A test trust anchor must not qualify production root binding. Use actual negative tests in §DEV-9 (at minimum alter each bound field, old epoch, missing/extra/reorder, fake storage value or block history etc.). No placeholder proof, test stub or only verifier accepts one canned proof represented as final. If no production proving program/key or actual canonical anchor, report blocker and complete unaffected tests, overall rate qualification not complete. User's acknowledged limitations of Merkl/EUD on unrelated staking product are not transplanted here.
- Retain keeper input artifact, canonical data/headers/state proof/witness digest, proof, public inputs, exact verified payload, independent per-gauge arithmetic, verifier/Accountant actual tx receipts and failed proofs with unchanged rate state. Save exact proving program/verifier/verification key hashes without secrets. Old epoch missing after downtime must reconstruct canonical original opening (not record a current approximate rate), sequential when dependencies, no overwritten history.

### 5.2 Persistent monitor → existing GitHub executor

User will set up persistent Cloudflare monitor connected to a GitHub workflow for real-time monitoring and on-chain contract activation when requirements met. This is **not** the historical temporary Cloudflare RPC tunnel in the existing fork runner. Define integration interface only as necessary for actual workflow, no separate unnecessary keeper stack. Monitor reads registered pools, active lease IDs (paginate), on-chain rates/current epoch, live native gauge LP, actual A/E views (as available), reservation usage, native entitlement, expiry, overdue/excess conditions; identify conditions for action. Near-threshold and changes observed via event-driven + regular polling as operator config. The user did not set exact cadence; document selected consistent interval and reason measured gas/latency/risk, do not invent a rigid user-mandated rate. No claim of detecting transient moves not observed. GitHub workflow revalidates actual inputs/state immediately before tx; M/A derive amounts on-chain, not off-chain caller values. Scheduler proof data at Thursday 00:00 UTC / canonical execution block, queue active missing proof/reconcile/close/check/remit only when needed.

Logical action types, not arbitrary new deployable systems: opening proof record; sequential missing rate recovery; bounded rent reconcile; stateful compliance check; eligible owner/keeper close; authorized remittance. M actual selectors and source role restrict actions. Workflow receives exact chain/artifact/version, target lease/gauges, expected condition and proof/reference; execute only allowed action target and real signer authority configured by operator. Signer secret never printed; no arbitrary external calldata, token destination or user principal control beyond contracts. Preserve current repo trigger mechanism or minimal new typed mode in existing workflow. Persistent dedupe by job/action/lease/epoch & chain state, per signer nonce coordination, idempotent contract conditions. Avoid emitting repeated unique charges for repeated job. Save input trigger, observed chain/block, precondition read and time, tx hash{confirmed}, receipt and postcheck, failures/rollback, retry result; resume from durable cursor after Cloudflare/GH restart. Detect chain mismatch/reorg/incomplete rate/failed native update, insufficient gas, no longer eligible, current LP changed, stale job and duplicate. Do not auto-call arbitrary or force threshold manually in qualification: configure valid state on fork, trigger monitor observed condition, execute through actual workflow/action logic, confirm state. Test explicit manual operation paths separately where approved.

## DEV-6. Programmatic implementation work breakdown (normative order and completion)

Paths are actual current archive/runner locations. Task IDs are handoff labels not new workflow gates or separate code files. All source work starts from existing exact three contracts and actual retained OnlyBoost base; no rewrite. Each task requires relevant tests in DEV-9 and durable outputs in DEV-8 before final qualification. Dependencies are logical, not merely numeric: finish D09 and D11 and the coordinated atomic opening/closing/custody source tasks D04/D06/D07 before implementing D08. Atomic path source completion and narrow integration verification may use existing authorized development fixtures when necessary; end-to-end qualification must use the genuine verifier, never a fixture. Tasks may be performed concurrently only if independently safe. User-approved broad multi-function qualification is scoped to this product. The current document itself authorizes no new production activity.

| Task | Dependency | Target and precise deliverable | Completion criteria |
|---|---|---|---|
| D00 Baseline/recovery | none | Read actual repo instructions/selected branch, hash user ZIP and every Solidity member, exact Git blobs, retained OnlyBoost Standard JSON/provenance, exact workflow/runner, previous JSON/ZIP evidence; generate baseline manifest, no code changes yet | All inputs match expected or reconcile changed identity, all predecessor evidence preserved, list exact missing functions. |
| D01 Authority/API trace | D00 | Source mapping A/E/M authority, every existing selector/inherited ABI and native counterpart in deployed fork; select minimal new check/extension/renewal/verifier/H interface paths; explicit storage ownership | Comparison checklist, actual interface signatures source and on-chain addresses, no duplicate ledger or new broad owner. |
| D02 Concrete sampled accrual | D01 | A._excessCharge or minimal replacement of only abstract/incompatible hook, separate observation cursor + direct native read; protect history dependence; compute per-epoch/tranche charge exactly per DEV-3, no dummy zero-cast | A concrete sampled rent/excess logic, repeated and boundary calculations exact, missing proof no silent debt loss, snapshots unchanged. |
| D03 Interim deduction & thresholds | D02 | A authorization/reconciliation and _reason, E existing transferLeaseAssets Remit & bookkeeping, M calls exact interim tax -> acknowledgement; cumulative excess criterion, independent overdue, all taxes/liquidation to configured fee splitter | Correct strict equality threshold, actual tax credited once, cumulative previous taxes accounted, allowed liquidations after native clearance, no double deduction, no duplicate receipt. |
| D04 Merchant compliance glue | D02,D03 | M narrow keeper action calls A.check, atomic authorized remit/qualified close through existing lifecycle helper; public excess read unchanged; pay/close/extend take needed fresh observations | Caller/auth/result verified; direct A state writes unauthorized revert, ordinary pay & owner close not blocked by invented keeper gate. Repeated triggers safe. |
| D05 Extension prospective accrual | D02,D03 | A anchor and minimal accounting changes incl. current-epoch accumulated rent across reprice, M quote/extension wrapper, retain old terms snapshot/receipt/reserve and enforce expiry/horizon current utilization, no double-count | Same ID; new rate effective only unelapsed term; original chargeable preserved; exact accrued rent/earned prior epoch remittance and bucket values across second extension; valid/invalid cases tested. |
| D06 Renewal & credit | D05 | Use M's existing close/collect/receive methods internally for actual refund transfer to new lease and eligible payer-controlled credit; no duplicate escrow ledger/API; old/new atomically consistent | Actual new receipts funded once; surplus returned or authorized prepay, old closed record successfully deleted, no owner/asset mismatch, full exits. |
| D07 Escrow integrity/regression | D03,D04,D06 | Preserve exact transfer API, receipt owner, protected aggregate and reward claims; minimally route ordinary tax to FEE_SPLITTER, reuse/configure verified owner-adjustable splitter according to DEV-4.4; enforce authorized cumulative transfer/raw deltas and real 1:1 custody | All three Action branches, both reward claim modes, and T20 actual split distributions and ratio access; no more actual refund than paid - retained, no other-lease drain, no double release, no new valuation or kick. |
| D08 Rate ring/proof integration | D01,D02,D04,D05,D06,D07,D09,D11 | Implement genuine FXN verifier/guest/anchor exact epoch opening, authenticated payload, rate sequence/ring pending min-cursor, correct native FXN rate and missing state | Actual positive and forged proof qualification, no direct writes, 16-ring eviction prevents lost unaccrued debt. |
| D09 Holder native commands | D01 | Add only two state-specific calls on actual primary boost holder path, exact native identity and accepted/allowed association, verify M calls correctly. A existing close entitlement calculation verify and repair minimally if counterpart actual semantics differ | Successful native grant/revoke and positive LP strict update qualification incl legitimate independent boost, wrong/failed required update atomic rollback, no stale boost released. |
| D10 Allocator reserve integration | D01,D09 | Existing OnlyBoostAllocator routing; add exact reserve accounting to all actual optimized/manual/locker-only/no-sidecar/rebalance + deposit/withdraw contexts; capacity quote/final check from M | All admission paths actual native allocated LP + unused sold reservations≤limit; when cap shrinks no new allocation, existing withdrawals always allowed. Runtime/gas measured at observed active counts, no approximate sum shortcut. |
| D11 Real pool/valuation config | D01,D07,D09 | Resolve exact registered eligible gauges, LP/vault/Curve pool, kind and index, tokens decimals, actual native ABI, router stable route (actual config in fork authorized), role and exact attached source config | Stable and FXN pool valuation exact; wrong config rejected; all eligible configured pools tested, no invented data/Oracle. |
| D12 Immutable deploy/config plan | D07,D08,D09,D10,D11 | Precompute mutually fixed M/A/E addresses with verified deployer creation sequence, H actual locker, verifier exact proof identity; actual registry and authorized selectors, refundBps explicit valid owner config, fee splitter actual code, exact owner and both Safe recipients, default 8000/2000 BPS, owner-configurable ratio, reimbursement reserve; deploy concrete exact bytecode via existing fork setup | Every constructor/init/config call confirmed mined; code/immutables/roles match; no zero, fixture stand-in or production tx. |
| D13 Monitor + workflow actions | D04,D08,D12 | Cloudflare integration contract/events/read surface, user-operated persistent service; GitHub action triggers on real conditions; deduped bounded rate/compliance/reconcile/close/remit, signer auth/retries | Automated trigger path actually tested on fork; duplicate/invalid conditions produce no extra actions; actual receipts durable, no "ran" claim from dispatch alone. |
| D14 Existing workflow extension | D00,D12 | Reuse Contract-Automation .github/workflows/sdfxn-interactive-fork.yml and github-native-sim/sdfxn-interactive-fork/run.cjs; add targeted qualification mode in same existing path, preserve normal interactive and lease-gas modes. Use actual pinned compilation, native forks+configuration implementation, full coverage driver | Existing triggers work, no rewrite of runner/normal mode; local fork pinned hash and chain, no public tunnel needed. Receipt manifests and failure collection. |
| D15 Full compile / source diff | D02–D14 as applicable | GitHub compile exact final deployable outputs (not abstract/probe); derive every ABI selector and actual runtime/size/storage layout, verify changed-line map, remove superseded code only where replacement directly authorized | 0 compile errors; concrete deployable source; exact hashes/ABI/mutability, no unjustified changes/test hooks; predecessor regression checks preserved. |
| D16 Full fork deploy/config qualifier | D15 | Execute D14 on exact final source through GitHub. Start with actual real Ethereum historical fork, deploy and configure all in-scope contracts, real counterpart routes, validate splitter ownership/default ratio and recipient configuration, fund multiple users via legitimate local fork fixture, prove configured getters, roles, token/asset amount invariants | Every deployment/configuration action logged, verify actual EOAs/contracts and deployed address code, fork-specific test config separately labeled, no source fake. |
| D17 Comprehensive selector/economic qualification | D16 | Execute entire DEV-9 family grid and generated exact ABI cross-case obligations, required proof variants, all interdependent operations and repeated complete eligible withdrawals after every callable operation on funded state. Use independent integer oracle and all balance maps | All expected success and expected revert receipts verified, meaningful distinct actual executed cases sufficient for 100% applicable selectors+requirements+balance-changing evidence+exit branches, no required blockers. |
| D18 Recovery/regression/final release package | D17 | Monitor run through completion; if failed diagnose actual logs, minimal authorized repair, rerun and reverify same exact source final. Save final candidate source ZIP, manifests/run artifacts/raw receipts/coverage and requirements status table, check checklist before/during/after and sync project docs/contracts to dedicated sdFXN repository paths with versioned local deliverables. Compare diff to baseline all working elements preserved; actual final proof verification not fixture | Only functional predicate true permits functional qualification claim; proceed to D19 mandatory final security qualification, not final release. Retain prior and final evidence. No extra artificial "qualification workflow" bureaucracy or manual review gate. |
| D19 Mandatory final Security Intelligence qualification | D18 | Entire ordered plugin process on functionally qualified exact stack per DEV-11; repair every Medium-or-higher finding, rerun affected and full final functional proof, re-review for new issues; deliver full record/workbook and verified complete audit PDF last | All mandatory stages source-bound and complete, no open Medium/High/Critical findings, exact final revision requalified and audited, verified PDF delivered. No substitute or omission. |

Complete actual mirrored atomic opening/closing A/E/M paths before verifier implementation per L1726/1749 (D08 dependency); final functional qualification still requires actual holder/verifier. Logical order keeper AFTER Accountant/Escrow and verifier, not prerequisite for D02/D03. Actual monitor infrastructure settings/production signer/initial refund value/recipient/pilot pool addresses are configuration decisions, not missing user-level design instructions. If implementation choice creates external tradeoff, document exact narrow issue and finish all unaffected work. Do not halt on broad redundant approval questions.


## DEV-7. Existing GitHub live-fork simulation — exact implementation instructions

**Modify the existing simulation base; do not replace it or add a redundant qualification system.** Verified current repository: curveyield3/Contract-Automation, workflow [.github/workflows/sdfxn-interactive-fork.yml](https://github.com/curveyield3/Contract-Automation/blob/main/.github/workflows/sdfxn-interactive-fork.yml) Git blob prefix ee67cb69deb7e1abbe52353dbe5520e0959b2dc7; runner [github-native-sim/sdfxn-interactive-fork/run.cjs](https://github.com/curveyield3/Contract-Automation/blob/main/github-native-sim/sdfxn-interactive-fork/run.cjs) Git blob ac012c887b5a1765804a480d5bfd13bd855fa680. Recheck actual current branch and instructions before implementation, do not overwrite later compatible user changes. Workflow supports dispatch and push on existing paths; existing lease-gas special mode uses [sdFXN-lease-gas]. Preserve normal interactive and gas modes. The temporary Cloudflare fork RPC tunnel and three-hour keepalive are not required for noninteractive qualification, and are not the user's persistent Cloudflare keeper.

1. Add one narrowly scoped full-merchant qualification mode in the existing workflow and runner. Suggested name fxn-merchant-qualification, use existing convention. Default and existing modes unchanged. Inspect trigger availability; when dispatch unavailable use existing file trigger path and minimal explicit request marker, commit/push only as authorized. Mode inputs: exact final source/artifact hashes, scope, actual historical fork block/hash, configured pool set, actors, proof identity, evidence destination. No private plaintext secrets in manifest/artifacts.
2. Reuse existing compiler/deploy/setup helpers and retained private OnlyBoost base and exact Standard JSON provenance, original revision 28748d66691b6b5df74d2e52bd7c476b1b1b8723. Existing pins: Node 22, ethers 6.15.0, solc 0.8.28, Foundry v1.5.1, Cancun, optimizer 200, viaIR false. Inspect actual inputs and preserve flags except demonstrated build necessity. Compile every final concrete contract on GitHub, save actual Standard JSON input hash, settings/dependency hashes, output diagnostics, creation/runtime bytecode/ABI hashes, size and layout. A concrete, not fixture subclass. No private source republication.
3. Reuse isolated Anvil startup/health checks and actual Ethereum archive RPC. Pin upstream chain ID 1, block number/hash/timestamp/stateRoot, local chain 31337; record tool versions/commands minus secrets. Validate upstream block and local fork identity before any write; all signers/RPC writes local Anvil only. No public-chain writes or public tunnel necessary. Record timestamp changes/snapshots. Snapshots isolate real actions, never replace them.
4. Determine exact actual native dependency addresses, their deployed code and ABI, role sources, pool metadata, gauge, LP, vault, holder, VE, gauge controller, actual minter/update, existing OmniRouter stable route. Precompute immutable-cycle deployments and verify actual receipts/codehash/getters. Configure accurate registry, holder selector auth, allocator, authorized fee destinations, explicit owner refundBps, authorized verifier/anchor and dedicated reimbursement reserve. On fork use impersonation only for legitimate setup authorities and funding, record source and purpose; no arbitrary production roles, hidden state overrides or fabricated token/share balances to pass actual paths. If missing route, use actual existing authorized configuration entrypoint on fork, label difference. Separate all fixture funding from tested actions.
5. Record and check every deploy/init/config/funding transaction, verify all immutable addresses, deployed runtime/code, exact role and before/after config, vault 1:1 shares on real deposit/redeem and native identity. Fund multiple independent users/beneficiaries and authority roles via actual fork asset flows. Establish independent raw reference accounting, not a production quote as expected oracle. Retain prior scoped gas and prepayment results as regression comparisons.
6. Execute DEV-9 and final compiler-derived ABI expansion across actual configured pools, routes, actors, amounts and times. Real native counterpart interactions and actual deployed candidate, not mock substitutions. Build authentic historical FXN rate proof and separate local fork proof domain. Demonstrate actual automated monitor trigger conditions resulting in authorized fork tx, including failures and retry; manual forcing alone is not proof. For every operation persist DEV-8 evidence and exit proof. For all expected reverts assert exact cause and economic rollback.
7. On failure persist actual call/log/receipt/error/state evidence; complete unaffected independent scenarios. Diagnose at source, fix surgically, recompile via same runner and rerun, including final entire required matrix on exact final revision. If job size necessitates partitions, reuse same existing workflow/runner, immutable inputs and fork identity; never split atomic lifecycle/exit chain across inconsistent sources. Aggregate actual confirmed evidence, never count a skipped test as success.
8. Preserve durable existing artifact/evidence mechanism, ensure failure artifacts also survive. Save full raw receipts, state vectors, independent expectations, selector/branch/requirement maps, run/job ID, commit and artifact hashes. Confirm dispatch/run appears, inspect logs/status through completion and retry, monitor at least ten minutes for substantial runs as instructed; verify actual artifact results after workflow success. A run launch, green UI without assertions, or scoped fixture is not acceptance. Current blueprint authoring itself does not dispatch tests.

Logical runner (not mandated function names): verify manifest/fork → compile → deploy/configure with existing helpers → assert bindings and initial balances → derive complete ABI and relevant branches → strictly expand scenario catalog → for every unique case set up real funded state → for every step capture actual pre-state, compute independent expected, execute real selector/view, capture actual receipt/post-state, persist and assert → branch from post-state and prove full eligible exit → aggregate requirement, function, branch, state-evidence and exit coverage → save exact source and artifacts → evaluate DEV-0.1. Do not build a second deploy system or test framework where existing harness suffices.

## DEV-8. Durable, rigorous accounting evidence contract

Every independent case has unique ID, source digest, initial state ID, exact target ABI/method, expected outcome declared before execution, steps, assertions and linked exit branches. Every action independently reconciles actual raw balances and stored liabilities. Views and failed cases also recorded. Read pre-state at concrete pre-action block and post-state at receipt block; mine separately where necessary or preserve transaction-isolated state. Record time, chain and fork identity, caller/target, calldata, raw return/error/revert data, nonce/native gas, tx hash/receipt block/hash/status/gasUsed/effectiveGasPrice/logs, contract code and configuration manifest. Save traces when nested transfer/ordering or revert cause requires them. Events alone do not prove balances.

| State | Required actual observations / independent assertions |
|---|---|
| FXN | Payer, beneficiary, unrelated users, M/E/A, vault/strategy/holder, Stake DAO Safe, CurveYield Safe, splitter, actual reward/fee recipients; raw FXN balances, received P, remitted F, heldFXN, protected liability, unprotected reimbursement budget, rent, excess/tax credits, unused and ordinary refundable balances. No hidden fixture mint/donation. |
| LP and vault shares | Underlying raw balances, escrow shares, user shares, total supply/assets, native and sidecar stake/unstaked, actual deposits/redemptions, taxed/liquidated/returned LP or shares; exact 1:1 receipts and correct recipient. Never mix unlike token units. |
| Native boost | Actual vote/adjusted VE/global supply, gauge total LP and working supply/balances, allowed/accepted share, native auth and update path, current legitimate entitlement after revoke. |
| Capacity and lease | C, U, cap, per-lease unused and native shared/nonmerchant LP, own locker and collateral LP once; active enumeration/id, owner/beneficiary, immutable prelease snapshots, terms/end, cursors, fixed rate records/pending, cumulative obligations, approved disposition. |
| Rewards | FXN and each eligible extra reward actual source/recipient balances, claimable/claimed, splitter, both actual Safes, exact current split ratio and per-token distributed amounts, legitimate fees, principal unchanged by claim. |
| Auth/approvals | Actual role and selector grants, immutable deps, exact allowances before/after, native holder state; rejected call no unauthorized economic change. |
| Time/proof | Observation time, actual chain timestamp/epoch, authentic opening and parent block hashes/state root, verified proof/program/payload, exact independent raw rate, ring tags and writes; denied mutations unchanged. |
| Unrelated parties | Independent other lease holders, protected funds and entitlements unaffected except legitimate time/global emissions and capacity changes. Trace unexpected third-party flow, not omit it. |

For every asset independently reconcile signed raw balance deltas of all changed accounts to documented mint/burn, transfer, rewards, fees or external protocol flow, with no unexplained difference. Check original funded collateral equals prior actual taxes + forfeited + eligible returned + currently held principal (1:1 share accounting); gross actual receipt FXN plus separately accounted reimbursement funding equals retained + actual remits/fees + actual refunds, accounting for baseline surplus; E heldFXN equals protected aggregate, never use other receipts as reimbursement. A records economic liability not actual paid tokens; M and A no enduring customer balances, no unintended allowances. Record deterministic expected vs actual exact integer equality, or explicitly proved per-operation raw-unit rounding bound; no generic tolerance or floating-point approximation. For a revert, check exact error and no protected/economic state movement except sender gas/nonce and independently explained time/block effects; RPC failure does not equal legitimate revert.

Logical artifact output (reuse current evidence format; no new evidence service required):

| Logical record | Required content |
|---|---|
| manifest | Exact repo/commit/source/compiler/dependency/ABI/bytecode hashes, deployed addresses and actual init/config receipts, historical fork block/hash/chain/time, roles/pools, proof identity, runner commit/mode, fixture configuration differences. |
| inventory | Row per deployed contract address + canonical signature/selector, inherited source, mutability/roles, relevant branch and positive/negative/boundary case IDs and actual result; constructors separately. |
| case results | Unique scenario ID, requirement IDs, exact inputs/clock, starting state, steps, independent expected states, linked exit branches, actual PASS/FAIL/BLOCKED/UNRUN. |
| action record | Pre, expected, receipt/response/error, post, actual deltas, assertion expected/actual/pass, trace/log refs, linked exit evidence. No placeholders in final. |
| coverage | Every in-scope req ID, selector, applicable branch and expected caller/state condition, every balance-changing action and required exit → actual case/receipt refs and result. |
| proofs | Authentic canonical block/state witness, program/key/proof/public inputs and raw rates; actual verifier + A tx and negative variants/rejections; explicit domain separation for local fork history. |
| run summary | Tested exact revision; defined/attempted/unique confirmed passing/failed/blocked/unrun cases, expected reverts, selector/branch/requirement/evidence/exit coverage; first failure; manifest/artifact hashes and exact final acceptance boolean. |

Case PASS only when its actual steps, independent assertions, required exit and durable evidence all pass. Multiple assertions in one case are not several cases. Expected reverts PASS only after rollback assertion. A truly unreachable alternative is N/A only with exact source/protocol rationale; required-but-unavailable remains BLOCKED. All required coverage must be 100%; any unrun, failed or blocked required row fails final qualification.

## DEV-9. Required scenario catalog and exhaustive selector expansion

Every semicolon-separated condition is a distinct meaningful condition to instantiate (not an already-executed case). Cover final actual ABI and relevant internal paths. For threshold tests use ±1 raw unit; for epoch transitions use ±1 second. Plan at least 300 meaningful distinct cases as an engineering coverage target, expanded until every function/branch/requirement/state/exit obligation passes; the direct user acceptance rule is exhaustive actual coverage, not a separate arbitrary numerical gate. Do not pad counts with repeated assertions. Each actual case uses independent expected state and actual raw token-flow evidence, with full eligible withdrawals after tested action.

| Family | Minimum concrete conditions to instantiate | Core expectation |
|---|---|---|
| T01 Deploy/config wiring | All concrete builds; exact verified source; valid M/A/E circular binding; correct H/Z/V/controller; wrong/zero dependencies where prohibited; wrong deployment order; wrong verifier; valid/invalid initialization; repeat; actual defaults and immutable getters | Actual code/roles, no abstract or mock stand-in. |
| T02 Configuration | min fee 499/500/501/4999/5000/5001; max 1999/2000/2001/7999/8000/8001; equal/inverted; collateral 9/10/11/499/500/501; cap 0/1/5000/9999/10000/10001; override unset, explicit zero, inheritance and independent pool; refund 6999/7000/7001/9999/10000/10001; configurable min LP bounds; unauthorized all mutators; changed config with active lease; getter before/after | Valid source/user boundaries, no unauthorized change or retroactive rent. |
| T03 Pools/valuation | Registered active exact LP/vault; unsupported gauge; wrong LP/vault/locker; shutdown; invalid beneficiary; duplicate share; real GHO/fxUSD; USDC/fxUSD; FXN/sdFXN; FXN/cvxFXN; ETH/FXN; exact token index/kind/decimals; invalid index/type; 0/0.125/1/3/large LP; stable route missing; zero/malformed quote; legitimate route configuration | Actual native value exact, no invented router rate, independently qualify every configured pool. |
| T04 Quotes/fee | zero allocation; 2/8 allowed; 1/9 invalid; partial epoch at -1s/equal/+1s; independent boost 0/partial/equal/exceed; missing vs zero fixed rate; S=0,V=0,T=0; curve 0/.20/.85/1; within each segment; boundary; crossing one/two; entire cap; cap 50%; tiny rounded interval; large amount; rent/collateral limits below/equal/above; changed state between quote/open | Independent exact FXN-only integral, full reservation, raw collateral and slippage. |
| T05 Capacity | Zero use; exact headroom/one raw over; cap lowered active; zero cap; override removed; two under/over leases; third unaccepted; unrelated native sharing; accepted LP deposit/withdraw below allotment; excess increase; independent boost; collateral raises own LP; post-funding cap failure; expired not closed; successful/failed revoke; many active IDs; pagination zero/last/out-of-range | Exact per-lease unused plus actual LP, paid reservation held until native release, full exits. |
| T06 Open/accept | Payer=beneficiary; payer≠beneficiary; same gauge two owners; different gauge same beneficiary; exact receipt; insufficient LP/FXN/allowances; missing route; failed 1:1; failed native grant; duplicate open; preexisting other sharing; invalid preexisting same holder; before/after native accept; zero/positive stake; snapshot once; failed postdeposit cap; quote slippage; actual token failure | Atomic reserve/deposit/receipt/grant, true identity, known prior boost. |
| T07 History/proof | Actual genuine canonical epoch opening proof; one/multi gauge; authentic zero; missing; first and next; duplicate/old/future/out of order; skip active/inactive gap; 16 slots; 17th rent-pending and excess-pending; reconcile and recycle; array 0/1/16/17; absent/pruned; unauthorized writer; late original opening; alter chain/epoch/block/hash/stateRoot/parent/time/gauge/order/rate/public input/program/key/proof byte/length/encoding; substitute verified payload; replay; forged witness/unanchored header/other program/local-domain proof | Only authentic result reaches A; all manipulated proofs reject and unchanged history; no fixture proof substitutes. |
| T08 Rent/prepay | First partial; exact opening; current+next; very late opening; 2/8; full week; final partial; rising/falling/zero rate; multiweek; no elapsed; repeated reconcile versus one; rounding dust; missing/backfill; exact five v10 fixture amounts now integrated; epoch boundary; late reconcile; multiple IDs/duplicates | Exact fixed rate seconds per epoch, receipts and future bucket attribution preserved. |
| T09 Payment | owner/nonowner; zero/one raw; under/exact/over due; current/next/future partial/full; beyond forecast ordinary credit; repeat partial topup; already vested bucket; rate up/down; anchor changes; pay not reprice; closed debt under/exact/over; missing rate; wrong id; transfer failure; multi-lease | Exact actual receipts, no duplicate attribution/credit. |
| T10 Refund/extension/renewal | 70/middle/100% early; exact expiry; forced; no excess payment; ordinary price drop credit; only unused prepay; both; paid debt/partial due; extend inside/to/past horizon; current utilization changes; no-op/repeat; epoch boundary; two extensions same epoch; prior accrued/previous remitted; missing rate; expired/nonowner; renewal actual credit exact/partial/surplus/zero; shortfall; wrong owner/gauge; old debt/taxes once; fail regrant rollback | Preserve historical fee/earned rent, prospective extension only, same-ID reserve, actual funded renewal not virtual credit. |
| T11 Sample/check | zero/below/equal/+1/large excess; accepted/unaccepted; independent boost; repeat no elapsed; same observed value later; over→under and reverse; invisible changes between checks; crossed epoch/rate; before expiry; first/repeated late check; pay/extend/finalization observe; long gap; missing/backfilled rate; reconcile not fake sample; failed keeper; unauthorized A | Nonduplicate sampled charge and cursor, no after-expiry new exposure, honest observation limits. |
| T12 Tax/liquidation | excess below/equal/above 90%; rent below/equal/above 85%; both; prior partial 89→90→above; price rise/fall; remaining zero; missing/zero quote; dust/no transfer/final ceil; same-block duplicate; stale auth; transfer failure; forged acknowledgement; prior tax credit; multi-lease; forced without voluntary refund haircut | Independent strict thresholds, actual taxed LP and remaining forfeited shares go once to splitter after appropriate authorization/native clearance; exact split T20. |
| T13 Remits/rewards | current partially earned not remittable; completed epoch; zero/noop/repeat; changed rate; previously remitted then extend; other lease; reimbursement sufficient/insufficient/donation; direct E denied; stale disposition; actual main and each extra reward; zero reward; wrong/unknown vault; multi-lease; claim failure | Exact earned delta, escrow protected, actual claims only protocol yield. |
| T14 Native close | Owner anytime; nonowner early no reason; expiry exact/+1; threshold; zero stake; positive already correct; required live read-only reverting positive depositor preflight then same-gauge holder/accept/kick/revoke/state-update sequence; zero stake not qualifying stale-positive scenario; unaccepted/accepted; needed kick; authorized minter update; independently boosted; legitimate other native owner; failed cancel/update; stale allowed/accepted; unrelated user; double; direct A denied | Native revoke and legitimate current entitlement proof against opening snapshots/current state, no blanket 40% or forced delay, atomic rollback. |
| T15 Collect | Atomic owner LP+FXN; LP only/FXN only/zero; full forfeiture; ordinary expiry/voluntary; keeper save and no keeper payout; closed topup; delayed after 16+ epochs; prior tax/remit; reserve sufficient/shortfall; transfer/withdraw failure; wrong owner/repeat/nonexistent; other receipts protected; deletion after successful collection | Frozen settlement not evicted history; correct recipient, conservation, no duplicate release. |
| T16 Allocator/vault | Native/balanced/Convex × five meaningful amount scenarios × deposit/mint × withdraw/redeem = existing 60-case grid; actual optimized/manual/locker-only/no-sidecar routes; rebalance all; reserve blocks new allocation; collateral reduces headroom; cap drop still exits; pause/shutdown; ERC20 transfer/approve/transferFrom, inherited states/getters; claim and fee selectors; multiple users; route failure; full exit after each | Original actual working paths, exact shares/principal, reservation enforced and exits safe. |
| T17 Holder/auth | Actual state-specific grant/revoke same locker; wrong selector/unauthorized caller; wrong gauge/beneficiary; duplicate grant/revoke; actual beneficiary accept; preexisting conflict; native failure; both products use same holder; selector grants; actual native update | No blind general toggle or generic execution, correct native identity. |
| T18 Monitor/GitHub | Automated proof/backfill; detect actual overuse; below/equal threshold; expiry; remit; duplicate webhook/run; same lease concurrent; stale read; reorg/receipt missing; restart cursor; RPC/backoff; missing rate; gas insufficient; unauthorized action; invalid proof; successful receipt; expected-revert retry; paginated backlog; repeated trigger after success | Actual condition-triggered fork actions not forced manually, on-chain revalidation, durable idempotence. |
| T19 Combined/regression | Open→accept→deposit→pay→rate update→claim→remit→extend→check→rebalance→close→all vault exits; multi user/gauge/native/Convex; prior taxes then forfeiture; expiry closes and late collect past ring; renew actual credit; unrelated independent exit after every operation; five previous prepay cases, native valuation and gas regressions; funded exits after configuration/role changes | Prove integrated economics and continuity, not isolated fixture or partial path. |
| T20 Merchant fee splitter | Actual earned FXN, retained cancellation fees, taxed/forfeited vault shares, every collateral main/extra reward, mixed distributions; default 8000/2000; authorized change, unauthorized rejection; raw dust, zero/maximum ratio boundary; repeated distribution, prior completed unchanged; exact both Safes and protected unrelated users; failure and exits | All protocol proceeds via splitter; conserved raw units to Stake DAO and CurveYield Safes; no direct Escrow tax bypass or split of protected assets, all actual splitter selectors covered. |

For each final compiled ABI selector, instantiate relevant caller role × reachable state × boundary × affected pool/mode. Positive path where possible, exact unauthorized/invalid-state cases when relevant, repeat/noop and malformed amounts/time where appropriate. Include inherited and overloaded functions, generated getters, constructors/init/config (separately indexed). View/pure via actual deployed ABI compare exact independent output and no writes; exercise getters before and after meaningful changes. For every material internal branch link external selector, case and receipt; test actual native upstream selectors used by integration. Add all missing cases regardless of planning count. Do not claim coverage of unrelated third-party ABI.

Minimum exit proof: normal eligible collateral and FXN, due & partial deduction, ordinary expiry, prior interim taxes, keeper closed settlement, legitimate full forfeiture zero eligible collateral plus any FXN, two unrelated receipts, actual native/Convex mixed vault principal, config/role/read operations with funded state, invalid/revert unchanged state. Branch from actual post-action state with snapshot; legally close, collect and redeem all eligible principal/rewards/refunds; prove native clearance, E and M balances, exact reserve decrement, actual recipient and other user solvency. If time or authorized native update required use actual permitted sequence, not storage override. Only restore after proving branch; never reset to pre-action to make exit pass.

## DEV-10. Requirement trace and acceptance mapping

The inherited matrix §10 remains stable ID inventory with source status as of v4. Every row below maps to exact development tasks and test families; developer expands these into actual unique executed case/receipt IDs. SRC or scoped V does not mean integrated qualified. DEV-0–9 acceptance requirements (actual minimal diff, all ABI and funded exit, genuine proof, isolated execution, durable state, failure recovery) remain independently mandatory regardless of old IDs.

| Requirement ID | Implementation task(s) | Qualification family (expand into actual receipt IDs) |
|---|---|---|
| ARCH-01 | D00,D15 | T01,T16,T19 |
| ARCH-02 | D09,D10 | T05,T17 |
| ARCH-03 | D09 | T14,T17 |
| ARCH-04 | D01,D04 | T02,T06,T14,T17 |
| ARCH-05 | D01,D02,D03,D05 | T08,T09,T10,T11,T12 |
| ARCH-06 | D07 | T06,T13,T15,T20 |
| ARCH-07 | D08 | T07 |
| ARCH-08 | D13,D14 | T18 |
| ARCH-09 | D01,D09 | T02,T17 |
| ARCH-10 | D00,D15,D18 | T01,T16,T19 |
| CAP-01 | D01,D10 | T04,T05 |
| CAP-02 | D10 | T04,T05 |
| CAP-03 | D10 | T05,T06 |
| CAP-04 | D10 | T05,T06 |
| CAP-05 | D10 | T05 |
| CAP-06 | D10 | T05,T16 |
| CAP-07 | D10,D09 | T05,T14 |
| CAP-08 | D10 | T02,T05 |
| CAP-09 | D10,D05 | T04,T05,T10 |
| CAP-10 | D10 | T05,T06 |
| CAP-11 | D10 | T05,T16 |
| CAP-12 | D10,D07 | T14,T15,T16 |
| CAP-13 | D10,D17 | T05,T16 |
| ELIG-01 | D11 | T03,T06 |
| ELIG-02 | D11,D09 | T03,T06,T17 |
| ELIG-03 | D09 | T06,T17 |
| ELIG-04 | D09 | T06,T17 |
| LEASE-01 | D01,D07 | T06,T09,T15 |
| LEASE-02 | D01,D05 | T04,T08,T10 |
| LEASE-03 | D05 | T10 |
| LEASE-04 | D05 | T09,T10 |
| LEASE-05 | D01,D09 | T06,T17 |
| LEASE-06 | D01,D07 | T06,T08,T15 |
| PRICE-01 | D01,D10 | T04,T05 |
| PRICE-02 | D02 | T04,T08 |
| PRICE-03 | D01 | T02,T04 |
| PRICE-04 | D01 | T04 |
| PRICE-05 | D01 | T04 |
| PRICE-06 | D01,D07 | T04,T06 |
| COLL-01 | D07,D11 | T02,T04,T06 |
| COLL-02 | D07 | T03,T06,T15,T16 |
| COLL-03 | D07,D12 | T13,T20 |
| COLL-04 | D11 | T03,T12,T15 |
| COLL-05 | D11 | T03 |
| COLL-06 | D11 | T03 |
| COLL-07 | D11 | T03,T06 |
| EPOCH-01 | D08 | T07,T08 |
| EPOCH-02 | D02,D08 | T04,T08,T09 |
| EPOCH-03 | D02,D05 | T08,T10 |
| EPOCH-04 | D08 | T07,T08 |
| EPOCH-05 | D08 | T07 |
| EPOCH-06 | D08,D02 | T07,T08,T11 |
| EPOCH-07 | D08 | T07 |
| EPOCH-08 | D08,D13 | T07,T18 |
| PAY-01 | D02 | T06,T08 |
| PAY-02 | D02,D07 | T09,T15 |
| PAY-03 | D07 | T06,T09,T13,T15 |
| PAY-04 | D07 | T06,T09,T15 |
| PAY-05 | D02,D07 | T08,T09,T15 |
| PAY-06 | D06 | T08,T10,T15 |
| PAY-07 | D02,D05 | T08,T09,T10 |
| PAY-08 | D03,D07 | T13 |
| PAY-09 | D07,D12 | T13,T15 |
| EX-01 | D02,D04 | T11 |
| EX-02 | D13 | T11,T18 |
| EX-03 | D02 | T08,T11 |
| EX-04 | D03,D07 | T11,T12,T15,T20 |
| EX-05 | D03 | T12,T14,T15 |
| EX-06 | D03 | T12,T14,T15 |
| EX-07 | D03,D07,D12 | T12,T15,T20 |
| EX-08 | D02,D13 | T11,T18 |
| CLOSE-01 | D04,D09 | T14,T15 |
| CLOSE-02 | D09 | T14,T17 |
| CLOSE-03 | D09 | T14 |
| CLOSE-04 | D09 | T14 |
| CLOSE-05 | D09 | T14,T15 |
| CLOSE-06 | D07 | T10,T15 |
| CLOSE-07 | D02,D07 | T08,T10,T15 |
| CLOSE-08 | D03,D07 | T12,T15 |
| CLOSE-09 | D07,D09 | T14,T15 |
| CLOSE-10 | D04,D07 | T14,T15,T18 |
| CLOSE-11 | D07,D08 | T07,T15 |
| CLOSE-12 | D07 | T13,T15 |
| CLOSE-13 | D07,D09 | T14,T15 |
| CLOSE-14 | D03,D07 | T12,T15 |
| KEEP-01 | D13,D14 | T18 |
| KEEP-02 | D13,D14 | T18,T19 |
| KEEP-03 | D04,D13 | T11,T14,T18 |
| KEEP-04 | D08,D13 | T07,T18 |
| OPS-01 | D00,D15,D18 | T01,T05,T19 |
| OPS-02 | D12,D14,D15,D16 | T01,T19 |
| OPS-03 | D17,D19 | T01–T20; DEV-11 final security audit |
| OPS-04 | D17,D18,D19 | T01–T20; DEV-11 final requalification |

BIZ-08 (evidence integrity) additionally maps to D18 / DEV-0 and DEV-8. BIZ-01–07 are retained verbatim as scope-separated product directions in Appendix C, not new merchant implementation obligations. Where actual vault interfaces/fee recipients affect the merchant, validate those actual interfaces; never import separate business revenue shares into merchant lease accounting.

### 10.1 Latest chat reconciliation requirements

Canonical direct-user list: [Our_FXN_Merchant_Canonical_Chat_Specifications_v1.md](https://chatgpt.com/library?file_id=libfile_9a16da991a048191a432f221fd67445f&account_id=personal), H01–H61. The reverse-chronological crosswalk in that document is mandatory together with the stable 93 technical IDs below. H01–03 bind DEV-11/D19; H04–05 override all old proceeds-destination text and bind DEV-4.4/D03/D07/D12/T12/T20; H58 binds checklist before/during/after. This extends original ID coverage, not a duplicate ledger or workflow.

## DEV-11. FINAL QUALIFICATION — entire CurveYield Security Intelligence process (mandatory, non-skippable)

User's latest explicit instruction: **after rigorous live-fork testing proves extreme functional reliability, perform the entire CurveYield Security Intelligence process, completing every step thoroughly in order, repair all Medium-or-higher issues and retest/re-review for new issues; the complete verified PDF report is the last step.** The functional proof is a prerequisite, not itself final release qualification. This is a required future task, not an audit performed by editing this blueprint.

### 11.1 Exact inputs and ordered process

Read the live installed CurveYield Security Intelligence plugin skill at execution time and its required companion references; use its binding then-current process, not a generic substitute. Current verified skill is Standalone Audit v15. Freeze the exact final successfully tested contract ZIP/version, source paths/hashes/commit, compiler/ABI/bytecode, actual dependency bindings, requirements H01–H61, trace IDs and complete fork evidence. Scope includes Merchant/Accountant/Escrow, actual affected holder, verifier/proof boundary, allocator/vault/strategy/controller/sidecar paths, actual splitter and critical external interactions and keeper authority; no out-of-scope staking product. Determine actual significant-contract count. Standalone skill is designed for fewer than ten significant interconnected contracts; helpers/interfaces still covered. If scope is larger, use supported correctly declared scopes under plugin rules and reconcile every cross-scope critical asset/authority path for the full stack; disclose any scope limitation. No pretending a smaller package covers omitted material paths, no automatic unrelated controller campaign. Complete actual full-stack required review or mark qualification incomplete.

Create/update the required single living Security Intelligence Record from the skill template before Phase 0; use the current exact collector, authorized ZIP intake, byte identity and readback under plugin/repository authority (never disclose private source without authorization). Execute the following sequence with actual distinct source-backed evidence, exact gate status and no skipping, not merely headings:

| Stage | Required actual investigation / evidence |
|---|---|
| Phase 0 | Mandatory source-intake and machine source intelligence; immutable source/manifest/collector evidence; all applicable eligible engine reports, justified source-bound inapplicability, diagnose/recover/resubmit/verify real failures per skill. |
| Phase 0R | Post-scan canonical detection reconciliation; living Detection Investigation Register (.xlsx), every observed detection/family and canonical identity; no native detector result silently discarded. |
| Round 1 (S) | System purpose, source-bound scope, asset and entitlement requirements, exact approved design and coverage. |
| Round 2 (F) | Connected execution and value-flow map, every relevant external/inherited entry and actual call/asset/authority path. |
| Round 3 (L) | Asset ownership, custody/claims and conservation model; exact unit-aware liabilities and custody boundaries. |
| Round 4 (T) | Full lifecycle and temporal state model: opening, expiry, epochs, partial prepayments, shared capacity, checks, deductions, extension, renewal, settlement, fee split. |
| Round 5 (C) | Capability, authority and control-plane model including actual owner/keeper permissions, splitter ratio, proof-only rate writer, native holder and recipient boundaries. |
| Round 6 (D) | External dependency and observability reality, actual ABI/address/proxy semantics, proof anchoring and native update state; characterize uncertainty, no guessed history. |
| Round 7 (H) | Cross-perspective invariant/contradiction search linking prior models to actual code and novel protocol-specific concerns. |
| Round 8 (W) | Defensive invariant preservation/control adequacy across every material applicable source condition, including failures, rollback and degraded dependencies. |
| Round 9 (E) | Quantified unit-aware economic and operational impact, actual conservation/availability/recovery, fees/rounding/claims, source-bound proof or explicit limitations. |
| Round 10 (J) | Independently challenge each supported concern and positive assurance against decisive source, design and counterstates; adjudicate/refute honestly. |
| Round 11 (R) | Minimal root-cause repairs, source-coverage/evidence and detection reconciliation, actual substantiated findings and severity, separate minor/gas recommendations, final Section 12 completeness verdict. |

One living record, complete detector-investigation workbook, actual source-linked observations/judgments, evidence statuses and mandatory inline operator report as required by the plugin. Every stage must be attempted in order; recover real failures and continue unaffected steps under the plugin's non-stop progression rule. A blocked/unattempted required investigation does not qualify. No scanner counts as proof of semantic coverage, no unverified green gate, no added arbitrary approval loops. A source-only limitation that is genuinely permitted by the skill must be explicitly bounded; do not use it to declare an actually omitted material contract or required stage complete. Final acceptance requires actual source-scope completeness over the entire affected stack.

### 11.2 Mandatory repair + retest + re-review loop

For every substantiated Medium, High or Critical finding, repair the exact demonstrated root cause with the smallest necessary source/config change. Preserve user intent and working code (no unsolicited refactor). Record finding ID, before/after source hash/diff, affected states, exact fix and preserved obligations. Recompile exact repaired stack in existing GitHub path, rerun targeted reproducer/negative and regression accounting, fork deployment/configuration and required full functional qualification on final identical revision. Verify actual receipts, all functions and exits; no claim of remediation from prose/build alone. Re-run security investigation on updated source and all affected models/detections/round evidence, independently challenge fix and possible newly introduced issues; run the entire ordered plugin process on final accepted source if revision differs from initial completed review (preserve original evidence and avoid reusing invalidated passes). Continue until **zero open Medium-or-higher substantiated issues** and every required functional and security acceptance claim is valid on the exact final revision. Record Low/minor/gas findings and disposition per skill, do not invent extra scope, do not misgrade or conceal issues to pass. Repair/retest/test authority is that of the user's requested implementation and qualification, not permission for public-chain activity. A real unresolved blocker means final qualification incomplete; finish all unaffected work and accurately report.

### 11.3 Final report is the last qualification deliverable

After final evidence reconciliation, activate the plugin's mandatory manual-audit-PDF skill. Deliver actual complete versioned Security Audit PDF from its approved template and field contract, verified page by page with current findings, remediations, evidence links, scope, severity and source identity; include all applicable stages once in methodology, exact final results. Deliver living Security Intelligence Record, detection investigation workbook and mandatory inline operator report as supporting outputs. Current plugin reference requires manually authored final PDF, not old audit PDF, automated publisher, placeholder, selection of only some rounds, or promise to later create. If an earlier full attempt has gaps, supply its truthful limited report as plugin requires but never treat it as final successful qualifier. After repairs and final successful regression/security review, final report must match exact final qualified revision, with actual evidence-backed repaired-finding disposition. Verify PDF rendering, links, actual required content, accessible versioned files; do not set absolute success until complete final report delivered. **No further development stage is allowed to silently change the audited source after final report; any source change invalidates affected qualification and must repeat appropriate functional/security steps and final PDF.**

# Part II — Inherited technical baseline, current source and evidence

## 0. Read this first: specification versus implementation

The user has already specified the product extensively. The recovered December 10 instructions, successive specifications and checklist revisions, exact candidate source code, and latest directly visible user messages have been reconciled here. Older assistant-created labels such as “unresolved” are not automatically user requirements or approval gates. Part I is the controlling executable elaboration of this technical baseline. In particular:

- **Product specification is sufficient to finish the engineering blueprint.** No new product questionnaire is required.
- **Balance sampling is the accepted operating model:** blockchain contracts do not execute themselves; the user explicitly clarified that intervening changes between checks cannot be recovered by ordinary checks, and that consistent keeper oversight is the remedy. The user will set up a persistent **Cloudflare monitor linked to a GitHub workflow**, with the workflow executing authorized on-chain transactions when triggered and requirements are met. This supersedes the notion that a new historical-balance proof system is required for ordinary excess-use checks. Separate authenticated *epoch-opening reward rate* proof requirements remain in force.
- An elapsed-time charge requires an operational sampling convention. This blueprint proposes attributing the newly measured excess to the elapsed interval since the previous compliance observation (capped to the lease's billable period, with the applicable fixed rate per epoch); this is an engineering convention explicitly disclosed, not a claim that exact exposure between samples is known. Do not double charge, charge a zero-length interval, or invent exposure beyond lease expiry. Maintaining frequent checks limits uncertainty. Validate this convention and its edge cases against the user's observed-balance requirement when implementing; it is not an added approval gate.
- The instruction to update the rate when extending a lease is clear. Interpret it as applying the new utilization-derived commercial fee to the **unelapsed lease term from extension onward**; preserve all earned/settled historical charges. This is the blueprint's disclosed interpretation of “extension updates the rate,” not a new user policy or permission to retroactively bill. A top-up alone never changes the fee.
- Combined vault and rented capacity is the operative utilization basis, including own and collateral vault LP; use the configured pool cap as the combined pricing denominator and admission ceiling in the existing candidate. Count additional purchased collateral in the post-funding capacity check, without revising the pre-funding quoted fee. This is consistent with recovered instructions and current source; do not create a second cap mechanism. Any later explicitly requested rental-only cap would be a distinct functional change.
- The exact initial early-refund percentage is an owner-provided deployment value in the approved 70–100% range, not a missing product requirement. No default is invented. Proof system, secure canonical-state anchoring, exact signer configuration, per-pool address registration, monitoring frequency and data sources are engineering/configuration work. No unauthorized configuration or public execution is implied.
- The scope is not the distinct vlBoost market, separate Stake DAO reward staking candidate, or unrelated CurveYield vault campaigns. Do not accidentally import their economics into FXN leases.

**Labels used throughout:** `REQ` = user-approved requirement; `SRC` = present in exact candidate source, not necessarily dynamically verified; `V` = measured/verified only within cited evidence scope; `PARTIAL` = source exists but counterpart/policy or qualification missing; `TODO` = not authored or not established; `CONFIG` = valid deployment/operational input, not a missing design requirement; `DESIGN` = blueprint implementation interpretation explicitly identified; `HIST` = superseded. Not an audit grading system. All requirements inherit the no-unnecessary-rewrite constraint.

## 1. Current source of truth and version lineage

| Artifact | Role and identity |
|---|---|
| [Lease Integration v4 ZIP](https://chatgpt.com/library?file_id=libfile_5d8ced0868788191b6bf2562386a63d0&account_id=personal) | Exact latest three lease contract sources and scoped evidence. Archive SHA-256 `bfbd492b703159d9b6e5dcf33dc48d562d25cc82e4c365f57e2409d4a316554b`. |
| [Lease specification v7](https://chatgpt.com/library?file_id=libfile_a2e42ea9f3fc81918dd9750427c51c40&account_id=personal) | Full pre-blueprint approved design baseline; incorporated below, with latest user clarifications taking precedence. |
| [Checklist v10](https://chatgpt.com/library?file_id=libfile_1e36b39291d08191b02e266cfbe725ca&account_id=personal) | Latest prepayment attribution increment; earlier checklist v4 includes preserved v1–v3 requirements. |
| [Checklist v4](https://chatgpt.com/library?file_id=libfile_7d7500822ae881918f618c1020dd802e&account_id=personal) | Historical trace of all originally specified functions; status text superseded by v7, v10 and this blueprint. |
| [Specification v2](https://chatgpt.com/library?file_id=libfile_a2f6278cd518819184c5f84ef175d77b&account_id=personal) | Historical specification for requirements cross-check. |
| [Prepayment evidence](https://chatgpt.com/library?file_id=libfile_3eee085404788191b427a9478454b9a4&account_id=personal) / [raw results](https://chatgpt.com/library?file_id=libfile_7037129784848191bba37ea2e782a0f0&account_id=personal) | Five independent arithmetic assertions on isolated fork fixture; not integrated custody. |
| [Latest stack source snapshot](https://chatgpt.com/library?file_id=libfile_82cb2a7ba0188191bfd83d55903e216c&account_id=personal) | Separate staking and lease tracks. |
| [Contract candidates and qualification bundle](https://chatgpt.com/library?file_id=libfile_522022b5174c8191925dc3a836419f37&account_id=personal) | OnlyBoost v4, 150-bps staking candidate, lease v4, detailed engineering review and isolated vault qualification harness. SHA-256 `462de3a7a6f17a07adcd5527af448fe01439e13f59eb1a54fca17324701db7bf`. |
| [OnlyBoost security audit v17](https://chatgpt.com/library?file_id=libfile_d4c75a34c8548191aec5bc335d706511&account_id=personal) | Internal source review of exact OnlyBoost v4, not newer lease/staking integration. |

### 1.1 Exact current lease sources

Repository: `curveyield3/Smart-Contracts`, path `sdFXN/contracts/`. Source revision [6ffc2e411f4430a028b4fe51680471a6d338e76f](https://github.com/curveyield3/Smart-Contracts/commit/6ffc2e411f4430a028b4fe51680471a6d338e76f), followed by documentation revision `d5dd50ca2ef120cfbbeec7a252641f4b6d389428`. On the preparation date the GitHub main branch was queried read-only: all three Git blob hashes matched the archive byte-for-byte (verified by local Git blob hashing). No code edits.

| Contract | Git blob SHA-1 | SHA-256 | Status |
|---|---|---|---|
| [FXNBoostAccountant.sol](https://github.com/curveyield3/Smart-Contracts/blob/6ffc2e411f4430a028b4fe51680471a6d338e76f/sdFXN/contracts/FXNBoostAccountant.sol) | `ee8493490466e90a9abf68b10fad5a0f8bb22a1a` | `5b77031d62199bb974ffdfaaf329ec904e14805db7de5ecebe2c86720d67dce8` | Abstract: `_excessCharge` unresolved. |
| [FXNBoostEscrow.sol](https://github.com/curveyield3/Smart-Contracts/blob/6ffc2e411f4430a028b4fe51680471a6d338e76f/sdFXN/contracts/FXNBoostEscrow.sol) | `d16d2b3cea3c801d1b332f3ea5a3694e0727570a` | `9c94a1b4392aef1a9b1bf026a46821d60a28a7108cff1571b548521200245f52` | Concrete, compiled, integrated custody not yet qualified. |
| [FXNBoostShareMerchant.sol](https://github.com/curveyield3/Smart-Contracts/blob/6ffc2e411f4430a028b4fe51680471a6d338e76f/sdFXN/contracts/FXNBoostShareMerchant.sol) | `dfa4a3c30d0c8b296fee2251f630cc53473f143d` | `e4fae5e8c7863a113160896b9bbd06c299ffc7c6a69432006a2c97e29bb5945e` | Concrete, compiled, end-to-end lease not qualified. |

OnlyBoost v4 base archive SHA-256 `1f6fc782af675389a7245400b9303415fafa82af1afe1fa4b511a8a9b9e629ad`; 55 Solidity source files preserved (28 project, 27 vendored), 60-entry manifest; original source revision `28748d66691b6b5df74d2e52bd7c476b1b1b8723`. The current source snapshot is **not** a replacement for that production-derived base.

### 1.2 Requirement precedence and historical corrections

Latest explicit routing and security-audit amendments in H01–05 → current direct user instructions and transcript → latest explicitly approved product directions → v7 plus v10 → earlier non-conflicting specification/checklist → exact code as implementation evidence (not authority to invent requirements). Key supersessions:

| Earlier draft | Current |
|---|---|
| Fixed dollar per arbitrary veFXN power | Pool-specific purchased LP; FXN-only rent on incremental rewards. |
| $0.30–$1.40 historical flat fees, old low $0.10–$2 and high $0.50–$5 | Superseded; min/max percentages below. No flat USD lease price. |
| Historical midpoint or quote-time sampling | Fixed proven weekly epoch-opening rate. Actual elapsed seconds per epoch. |
| Merchant owned all pricing and lease storage | Accountant authoritative for all economics/leases; merchant public coordinator/config. |
| Escrow pulled directly from payer with separate open/pay API | Merchant atomically receives/forwards assets; single escrow action-selector API and one bookkeeping read. |
| Older direct-to-Safe tax/liquidation or split destinations | Latest user: all merchant protocol proceeds to one fee splitter, 80% Stake DAO Safe / 20% CurveYield Safe by default, owner-configurable; no forced DEX swap. |
| Kick mandatory even when balance already correct; delayed cancellation gate | Revoke and independently verify native entitlement; update only as needed, use native kick or already authorized minter; atomic rollback when required update fails. No unconditional epoch delay. |
| Exact historical excess balance tracing required | Latest user clarifies sampled active-gauge balances and consistent keeper monitoring. Cloudflare continuously monitors and triggers GitHub transaction workflow. |
| Older partner-vault fee sharing | Distinct policy for collected vault performance fees, not total harvested FXN; merchant proceeds independently follow the user’s newer configurable default 80/20 policy in DEV-4.4. See Appendix C. |

## 2. Merchant contract boundary and user-facing integration surface

Lease pool-specific capacity to existing LP stakers (no requirement to migrate to a CurveYield vault). The merchant and existing vault allocation consume the same primary holder's combined per-gauge budget. Frontend is outside implementation scope, but the contract ABI must provide the complete intended user/operator surface: eligible gauge discovery and capacity; quote with constraints and expiry; payer-funded opening; distinct beneficiary acceptance; detailed lease and receipt views; top-up without rate change; prospective extension; authorized renewal credit; close and collection; keeper rate/proof status, observations and confirmed transactions. Preserve user product directions separately in Appendix C; do not import presentation, pitch, forecasts, separate staking economics or partner rollout into this engineering task. Yearn CRV+FXN double-boost strategy/manager/partnership work discussed before returning to the merchant is deferred, not an acceptance requirement here.

## 3. Architecture, roles and trust boundaries

```mermaid
flowchart LR
  U[LP depositor / beneficiary] -->|quote / buy / pay / extend / close / collect| M[FXNBoostShareMerchant]
  M -->|price, reserve, reconcile, authorize| A[FXNBoostAccountant]
  M -->|one bounded asset transfer API| E[FXNBoostEscrow]
  E -->|read exact disposition| A
  A -->|read actual bookkeeping| E
  M -->|shareBoost / cancelBoost| H[Primary boost holder]
  H -->|native state-specific sharing| G[Shared liquidity gauge]
  A -->|read LP and verify entitlement / update if needed| G
  E -->|deposit / withdraw exact LP| V[Existing OnlyBoost RewardVault]
  V -->|strategy and allocator| H
  V -.->|reservation-aware routing| A
  E -->|earned fees, rewards, taxed and forfeited collateral| S[Fee splitter]
  S -->|80% default| SD[Stake DAO Safe]
  S -->|20% default| SAFE[CurveYield Safe]
  CF[Persistent Cloudflare monitor] -->|trigger when conditions met| GH[GitHub keeper workflow]
  GH -->|authenticated opening rate data + proof| Z[FXNBoostVerifier]
  Z -->|only proven rate records| A
  GH -->|authorized compliance, close, remit| M
```

### 3.1 Component ownership and prohibitions

| Component | Authoritative state & responsibilities | Must not do |
|---|---|---|
| Merchant | Controller-backed admin commercial config, per-pool cap override, eligible pool/capacity lookup, public quote, caller authentication, opening/extension coordination, top-ups, revocation, receipt forwarding, close/collect/remit. | No persistent lease/paid ledger, no discretionary custody, no fee math duplicate, no arbitrary holder execution. |
| Accountant | One lease record, unique IDs, active IDs, reservation and unused reservation, pool metadata, 16 fixed rate history, price computation, rent accrual, snapshots, observation/overuse, deduction and liquidation eligibility, closed settlement, exact escrow authorization, native working-balance confirmation. | No user token custody, no arbitrary asset transfer, no direct keeper/admin rate write, no parallel receipts. |
| Escrow | One actual raw-token deposit record per lease, same customer and lease ID, original LP shares, paid FXN, remitted FXN, taxed/liquidated LP, aggregate protected remaining FXN; deposits/withdraws via exact vault, claims collateral rewards for protocol, executes accountant-approved transfer. | No pricing, collateral valuation, penalty determination, gauge revocation/kick, arbitrary withdrawal or user payout discretion. |
| Primary holder | Same address as used by existing vault strategy/controller. Two merchant-scoped state-specific holder commands: `shareBoost(gauge,beneficiary)`, `cancelBoost(gauge,beneficiary)`. | No blind toggle exposed as business action, generic execution interface, cascading native share, allowance over unrestricted calls. |
| Existing native gauge | Owns deposits, sharing acceptance and actual native working balances; gauge sharing and boost delegation mechanics remain native. | No fictional historical state read or modified gauge storage in production. |
| OnlyBoost vault/strategy/allocator | Existing 1:1 principal shares; reward rights separated; route native/Convex as justified; preserve user withdrawals and enforce lease reservations across allocator modes. | No unnecessary new vault stack, collateral accounting duplicate or capacity double-count. |
| FXNBoostVerifier | Authenticate canonical chain state, epoch opening, all rate inputs and exact ordered payload; forward only proven records. | No raw keeper trust, no arithmetic-only proof represented as state proof, no owner write bypass. |
| Cloudflare monitor + GitHub workflow | Persistent observations, threshold detection, rate proof orchestration, bounded on-chain work dispatch and receipt confirmation. | No arbitrary transfers, no bypass of immutable verifier/accountant rules, no assumption all intermediate LP changes are observed. |
| Safe / fee splitter | Fee splitter receives all protocol proceeds including ordinary taxes, full forfeitures, earned FXN and protocol collateral yield; configured owner-adjustable default 80% Stake DAO Safe / 20% CurveYield Safe (DEV-4.4). | No direct payout bypass, unauthorized ratio change, forced swap or mixing customer principal with fees. |

### 3.2 Authority matrix

| Action | Caller/control |
|---|---|
| Set config, cap, pool metadata | Merchant uses existing `ProtocolController.allowed(address(this),caller,msg.sig)`; no invented independent owner. Validate specific permission and route. |
| Quote/read | Public; view must not change user assets, reservation or history. |
| Open | Payer/customer is actual tx sender; beneficiary may differ. Customer owns refundable assets, not necessarily native staker. |
| Native accept | Beneficiary according to actual native gauge ABI. |
| Top-up | Saved depositor only in candidate; exact outstanding amount for already-closed ordinary rent. |
| Check active lease / reconcile | Accountant `reconcile(ids)` currently public; `check(id)` currently merchant-only. Implement merchant compliance relay or reuse appropriate narrow existing path, triggered by keeper; no asset recipient discretion. |
| Verifier rate write | Exact immutable `VERIFIER` only; authentic proof before forwarding. |
| Owner cancellation and immediate collection | Saved depositor, via merchant. |
| Nonowner close | At expiry or qualifying overdue/excess liquidation only. Keeper can finalize, not collect for owner; today public `closeLease` is protected through accountant's reason/expiry check, not an invented separate whitelist. |
| Remit | Merchant public caller, only verified accountant-authorized cumulative delta; ordinary final deductions reserved for collection. |
| Collect | Only saved depositor; readiness and exact amounts independently checked by escrow. |
| Claim collateral yield | Escrow public trigger for registered FXN vault, destination fixed to fee splitter. |
| Set protocol proceeds split | Actual authorized owner of existing compatible splitter; default 80/20 Stake DAO/CurveYield Safes, complementary owner-configurable share; nonowner denied. |
| Token release / accountant collected | Merchant only, within successful validated settlement. |
| Keeper signing | Deployment config must provide bounded appropriate executor and authorization. No keys in logs, no unauthorized public writes; monitor triggers workflow, not bypassing contract controls. |

## 4. Numeric specification and economics

### 4.1 Configuration (all percentages clear; no unstated defaults)

| Setting | User requirement/default | Candidate location/status |
|---|---|---|
| Minimum raw collateral | 3 whole LP tokens; admin configurable, exact pool LP | Merchant `minLP=3e18`, converted via token decimals `_pricing` (SRC); valuation restricted to qualified supported units. |
| Collateral fraction | 1%=100 bps; 0.1%=10 bps to 5%=500 bps | `configure`, accountant `quoteLease` (SRC). |
| Initial term | 2–8 epochs inclusive, partial current counts as first | `_pricing`, `quoteLease` (SRC). |
| Extended horizon | End no later than end of current + seven additional epochs; never more than 8 incl. current | Extension selector missing (TODO). |
| Voluntary early refund | Configurable 70–100% of eligible unused prepaid rent, no initial default provided | Explicit constructor input `refundBps`, config bounds; close-time config candidate (SRC/V fixture). |
| Excess full forfeiture | Strictly exceeds 90% collateral value (not ≥); separate excess ledger | `_reason` (SRC/PARTIAL: no excess-charge implementation). |
| Overdue rent liquidation | Strictly exceeds 85% collateral value, not combined with excess threshold | `_reason` (SRC/PARTIAL). |
| Min incremental-yield rental fee | Default 20%; 5–50% permitted | `minFeeBps` (SRC). |
| Max fee | Default 50%; 20–80% permitted | `maxFeeBps`; min strictly less than max (SRC). |
| Universal capacity cap | 100% default, configurable 0–100% | `capBps` (SRC). |
| Per-pool override | Override takes precedence; unset inherits; explicit zero disables new leases | `poolCapPlusOne`, 0 inherit, n+1 actual cap bps (SRC). |
| Lease currency | FXN only; collateral exact gauge LP | Three-contract candidate (SRC). |
| History depth | 16 native weekly epochs per gauge, compact packing | `History.rates[16]` (SRC). |
| Merchant protocol revenue split | 80% Stake DAO Safe / 20% CurveYield Safe default; owner configurable, all protocol proceeds through fee splitter | latest direct user requirement, DEV-4.4. Actual compatible splitter/config and routing repair required. |

### 4.2 Capacity model

For current total native gauge staked LP `T`, global native veFXN `S`, provider adjusted effective veFXN `V`:

```
full = floor(T * V / S)
used = ownNativeLP(LOCKER) + nativeSharedLP(LOCKER)
       + SUM per open lease max(purchasedLP_i - attributableAcceptedLP_i, 0)
limit = floor(full * effectiveCapBps / 10000)
newAllocation <= limit - used
```

- If native beneficiary's accepted vote owner is not LOCKER, attributable balance is zero; reserve full paid allotment.
- A reservation remains full even if customer's actual gauge deposit is zero, reduced or temporarily withdrawn. Already-shared actual balances are included in native aggregate; only unused reservations are added. Actual excess also uses capacity. Other native sharing and provider own boosted vault LP are counted once.
- Example: locker own 100 LP; accepted lease 1 allotment 120 actual 160; lease 2 allotment 100 actual 40; lease 3 allotment 50 actual zero/unaccepted; unrelated shared 10. Native shared=210; unused=0+60+50=110; used=420. Aggregate max would undercount; cannot independently allocate full provider capacity to each beneficiary.
- Supply can move as new LP enters. Additional LP into an initially unchanged gauge with initial total T0 and effective power fraction q satisfies `new <= T0*q/(1-q)` under fixed incumbents when comparing external deposit capacity; don't use this algebra as the live quote denominator (live T used there). Gauge-specific capacity is not one universal TVL amount or a sum of unrelated LP token units.
- Reserve before transferring collateral and granting sharing; recheck after same-gauge collateral deposit. The existing holder and all allocator modes (automatic/manual custom weights/locker-only/no-sidecar/fallback/rebalance) must protect active reservations; withdrawals must remain available. A decrease in sustainable capacity must stop new allocations inconsistent with the cap, not arbitrarily confiscate existing positions. Monitor and mitigate changing boost/expiry.
- Existing unused reservation view is O(number of active leases per pool), reading native vote owner and balance. Measure worst-case gas before pilot/scale. No arbitrary customer cap or aggregate approximation chosen without measured necessity.

### 4.3 Chargeable allocation

```
independentLP = floor(T * effectiveVe(beneficiary) / globalVe)
chargeableLP = purchasedLP - min(purchasedLP, independentLP)
requiredCollateralLP = max(minimumLP, ceil(purchasedLP * collateralBps/10000))
```

At 2.5× native full boost the base 1× share is 40% of fully boosted FXN. Thus incremental reward is 60%; apply commercial fraction to this incremental component only. The payer's independent ve balance is irrelevant when payer != beneficiary; check beneficiary. Full capacity reservation and compliance limit use purchased LP, not chargeable LP. Do not subtract independent boost twice. Opening snapshots preserve raw historical beneficiary veFXN separately from adjusted effective balance used in pricing.

### 4.4 Quick–slow–quick fee

Let u be used LP divided by **effective configured limit**, not raw theoretical uncapped capacity; L/H min/max. At prospective utilization x in [0,1]:

```
f(x) = 1.5*x                                0 <= x <= .20
     = .30 + (.50/.65)*(x-.20)              .20 < x <= .85
     = .80 + (.20/.15)*(x-.85)              .85 < x <= 1
fee(x) = L+(H-L)*f(x)
```

| Utilization band | Consumes price range | Default fee start→end |
|---|---:|---:|
| 0–20% | 30% | 20→29% |
| 20–85% | 50% | 29→44% |
| 85–100% | 20% | 44→50% |

A purchase occupies [u0,u1]; use allocation-weighted average, piecewise trapezoidal integration split on both breakpoints, with zero-width precision fallback. Full-range default average = 35.675%, not midpoint 35%. Example: purchase crosses 15→25% utilization; 5% of capacity at quick segment and 5% at slow segment; average the two respective trapezoids, not final endpoint 30.1538%. Cap 50% normalizes this 50% to 100% for fee curve. In source `quoteLease` delegates to `_fee/_curve`. New utilization affects **new** leases and extensions, not ordinary payments.

### 4.5 Weekly rent and fixed authenticated rates

For epoch e opening at Unix-week Thursday 00:00 UTC, native emission rate `I_e` raw FXN/sec, gauge relative weight `W_e` in WAD, working supply `WS_e` raw LP:

```
R_e = floor(I_e * W_e / WS_e)  # WAD-scaled FXN per second per raw LP at full boost
rent_e_raw = floor(floor(chargeableLP * R_e * actual_seconds_e / WAD) * (3*feeWad) / (5*WAD))
total_rent = SUM rent_e over elapsed billable epochs / pricing segments
```

Use consistent WAD normalization, actual seconds and integer rounding; inactive/nonqualifying gauge and zero supply have explicitly validated treatment; missing rate is not zero. Source `_rent` uses nested Math.mulDiv and _accrue uses differences of cumulative epoch calculations to avoid reconciliation-frequency rounding drift. Full week=604800 seconds, partial current/last epochs exact. No hourly/daily/monthly averaging, no repricing to intra-epoch rate movement. Use latest established rate as future estimate only; canonical historical proven rate is required for actual elapsed obligation.

- Open collects remaining first epoch plus full next epoch at opening fixed rate (regardless of unpaid future epochs). Minimum 2 epoch term ensures both apply.
- Longer leases may prepay future amounts, pay weekly or at collateral pickup; current rate estimates are not future history. At every additional payment and collection reconcile elapsed fixed rates. Later falls yield credit or refund; increases create debt; debtor may pay balance before settlement or have eligible LP deduction. No new mandatory upfront full-term rent.
- Epoch rate record ring: 16 tagged uint128 values (uint32 epoch+1, uint96 rate) two per slot; latest tag. Zero rate with nonzero tag is distinct from missing. `recordRates` checks verifier caller, nonempty equal arrays, no future epoch, strictly chronological per pool and no overwrite, active-pool sequence continuity. `pending[gauge][epoch]` prevents eviction while unaccounted lease depends on rate. Reconcile in bounded batches before write/rotation. Inactive pool may skip gaps per source; new open still requires current epoch entry, not fictitious zero.
- Historical native gauge exposes current working supply and snapshots, not arbitrary old working supply getter. Historical weights alone do not authenticate actual old rates. Use approved proof pathway; late reconstruction must anchor correct opening block rather than present reads.
- Expose one rate and bounded chronological array (`rewardRate`, `rewardRates`, count ≤16). Rate pruning shall not destroy final collection values or liabilities. Carry final economic obligations into compact closed record so late collection works after old rate rotation.

### 4.6 Prepayment/refund attribution already implemented

Latest source introduces economic attribution buckets `prepayments[id][epoch]` with uint192 amount + uint64 anchor, **not** actual receipt storage. Actual paid FXN remains escrow authority. Initial two quoted amounts are attributed to their respective epochs, no duplicate oracle read. At time t of bucket P, anchor a, epoch end b: unearned=`P` before a; `floor(P*(b−t)/(b−a))` from a to b; zero at/after b. Recompute from anchor, not repeated rounded deductions.

Top-up reconciles elapsed rent then covers actual debt/previous attribution, allocates new surplus chronologically to available future epoch estimates, proportionate partial funding; any beyond total forecast remains unallocated credit. No repricing past attributed amounts. At voluntary early cancellation:
```
credit = max(actualPaid - actualAccruedRent,0)
unused = min(credit, aggregateUnearnedAttributedRent)
refund = credit - unused + floor(unused * refundBps/10000)
```
At 100% refund, all eligible overpayment returned; at normal expiry all unused time has elapsed, no early haircut. Avoid double-returning rate-drop credit and unearned nominal prepay. Forced liquidation forfeits collateral in kind without extra voluntary haircut in the candidate (DESIGN, disclosed; preserve unless specifically changed). Delete completed buckets during accrual; remove remaining upon closure. Full actual receipts are still protected. Test independent rounding per raw wei and repayment after rate rise.

## 5. Lifecycle and state machine

| State | Transition | Conditions and observable effects |
|---|---|---|
| None | Owner requests `quote` | Read only: eligible gauge, cap, exact LP, duration, own boost, proven rate, commercial fee, collateral and payment. |
| None → Active | `openLease` | Auth actual payer, obtain price/reservation (unique ID and gauge/beneficiary pairing), snapshot BEFORE funding or sharing, enforce maxRent/maxCollateral, transfer assets atomically through merchant into escrow, escrow stakes LP 1:1 vault principal, recheck capacity, holder grants share, emit; any failure rolls back all. |
| Active, acceptance pending | Native vote acceptance | Beneficiary accepts with deployed native interface; reservation already held, no entitlement claim merely because grant was issued. |
| Active | Periodic observation/reconcile | Keeper checks native LP and conditions, account for elapsed rate segments, excess, debt and thresholds. No partial transaction failure changes state silently. |
| Active | `pay(id, amount)` | Depositor only, amount >0; accrue first then update prepay attribution and exact receipt. Fixed lease fee unchanged. |
| Active | `extend` (TODO) | Reconcile to extension time, confirm no off-horizon end, actual capacity/pool conditions, repriced future term, top-up/credit rules; preserve lease ID and custody/ownership, historical snapshots and past obligations. |
| Active | `remit(id)` | Only accountant-authorized earned finalized previous epoch fees and permitted disposition, not current/future unearned FXN. No user recipient discretion. |
| Active → closed → deleted (same tx) | Owner `closeLease` | Revoke holder grant; accountant reconciles/validates native no rented excess boost; computes final authorization/returns; escrow validates/executed; merchant forwards exact claimant assets; delete records only after success. |
| Active → Closed-ready | Keeper/nonowner `closeLease` | Expiry or true qualifying reason only. Clear native boost then release reservation, store settlement; full forfeiture transferred in kind if applicable, other claims await owner. |
| Closed-ready | `pay` | Ordinary unpaid rent only, ≤final due, saved owner; cannot pay forced liquidation to restore assets absent explicit rule. |
| Closed-ready → deleted | `collect` | Owner only; escrow independently validates final disposition and actual receipts, completes exact asset movement; merchant forwards; delete closed settlement and custody record. Repeat collection fails. |
| Any failed action | Remain prior | EVM rollback including grants, reserve, receipt, fee and LP movement. Keeper records failure/retry; no new mandatory artificial gating. |

### 5.1 Opening snapshots and storage

One `Lease` owned by accountant: `Terms` = gauge, start, beneficiary, end, customer, fee, purchased allocation, chargeable allocation; lease adds through cursor, observedAt, deposited, rent, excess, index, historical snapshots. Store once before any change:
- `preleaseDepositTotal`: native beneficiary LP (not customer's separate collateral, not later mutable compliance balance).
- `preleaseWorkingBalanceRate`: native stored workingBalance / opening LP amount × 1e18, zero if opening LP is zero; interpret with deposit total. 40%=0.4e18, full=1e18.
- `preleaseVeFXN`: raw native `gauge.ve().balanceOf(beneficiary)`, not proxy adjusted power. User originally said veFXS; FXN gauge actual token is veFXN (source/live read evidence).
At close, Accountant reads the stored prelease deposit, working-balance ratio and raw veFXN and compares these with actual current LP, native allowed/accepted owner, working balance, current independently entitled ve, and gauge conditions; use the observations to distinguish prior independent capacity and changes during the lease. They are historical reference, not a fixed authoritative cap on future independent legitimate entitlement. Current v4 captures all three at opening but _confirmRevocation/_boostCleared does not actually consume those stored snapshot fields; closing snapshot-use and corresponding proof remain required, without replacing the existing current-entitlement calculation. Verify unchanged and changed independent-power/deposit cases so no legitimate boost is removed. Do not overwrite on pay, extension, check; remove on final active closure. `openLease(id)` accountant read is full economic lease only, `leaseTerms(id)` narrower read; neither implicitly accesses receipts. Escrow `bookkeeping(id)` is separate actual custody read. `assetDisposition(id)` computes authorization from accountant obligations plus live receipt. Common depositor and lease ID intentionally repeated identity keys, not duplicated economics or payments.

### 5.2 Opening transaction exact sequencing

1. Merchant controller checks FXN protocol, registered reward vault, not shutdown, active gauge, exact staking asset, same locker, locker not inbound native share recipient; reject zero allocation/invalid duration/beneficiary=locker/existing active lease for gauge/beneficiary or already accepted holder share. Pool metadata registered.
2. Accountant quote with live capacity, independent ve, collateral, exact current fixed rate, integrated fee and expiry. Save ID, terms, snapshots, pending rate dependency and reservation.
3. Merchant checks tx provided user max amounts; pulls exact LP and FXN via SafeERC20; approves escrow for exact amount. Escrow verifies lease depositor, LP token/gauge/vault and reward token; exact LP balance delta, exact deposit and 1:1 receipt shares; LP principal held as vault receipt; FXN actual units credited. Reset approvals.
4. Merchant rechecks full/used/cap after collateral deposit; holder grants sharing through actual registered primary locker. Emit events; atomic failure of any call rolls back.
5. Beneficiary native acceptance separate if required; report accepted state, no synthetic grant. Monitor capacity/actual balance from then on.

### 5.3 Native closure must verify real working entitlement

Merchant calls state-specific holder cancellation; accountant verifies `getStakerVoteOwner(beneficiary) != LOCKER` and `!isStakerAllowed(LOCKER,beneficiary)`. Native balance already ≤ base 40% is certainly clear; otherwise compare actual with current legitimate independent/other share owner entitlement: combined owner deposit and shared LP, current adjusted veFXN of legitimate owner, native total gauge/ve supply, compute native formula and cap to beneficiary deposit. Never universally force customer to 40%. If no rental excess, no update needed. If stale balance above entitlement, use already-approved `minter.mint_for(gauge, beneficiary)` (rewards go to beneficiary), otherwise native `kick(beneficiary)`; verify again. A necessary update revert, or association still present, rolls back entire owner close (including revocation and disposition). Do not require new mint permission, dust transfer, blind toggle, permanent waiting period, or refusal based only on native KickNotNeeded when balance is already correct. Fully qualify all real positive-LP native scenarios incl. independently owned and other legitimate sharing, unaccepted lease, zero deposit and genuine failure. For the specifically requested native kick investigation, first use a read-only live eth_call against the exact deployed gauge for a **positive-LP** depositor with actual initial reverting kick (record gauge, balance, working balance, error and block). Do not substitute a zero-deposit revert. On existing GitHub Anvil fork use actual veFXN holder, share and accept for the same beneficiary in the same gauge, measure working balance and kick result before/while shared, revoke and verify post-revoke native update/entitlement. Test real deposit/withdraw checkpoint behavior if applicable; do not require a token dust transfer or extra approval as new exit gate. If no eligible live reverting positive depositor can be identified, record exact named coverage gap, continue all other cases; never fabricate an experiment. Expiry alone is not a native entitlement refresh. Source-backed native methods confirmed in AladdinDAO pinned LiquidityGauge source (see Appendix E): `kick` first checks KickNotAllowed, then KickNotNeeded; neither error alone establishes that rented boost remains. `user_checkpoint` restricts caller to account or minter; `deposit(amount,beneficiary)` updates the beneficiary, a withdrawal updates the depositor, and positive non-mint/non-burn gauge receipt transfers update both parties. Already-approved minter `mint_for` can checkpoint; confirm actual resultant working balance, never assume success from a nonreverting call. If required update still fails, prove rollback and assess the concrete native alternatives without mandating new approvals, protocol-funded dust transfers or unauthorized token movement.

### 5.4 Extensions (implementation-ready design interpretation, TODO)

User specified extension at any time, rate updates according to current use, no expiry beyond current epoch + 7, payment alone never reprices. Implement by retaining original paid allocation, original customer/beneficiary/ID, custody, snapshots; first reconcile elapsed old fee through exact extension timestamp. Preserve already accrued rent. Compute fee for existing allocation under current capacity without double-counting its own reservation as newly sold a second time; confirm effective capacity and eligibility. Apply new fee only from timestamp forward to unelapsed term, including added period (explicit blueprint interpretation). Actual epoch opening reward rate still fixed, unrelated to commercial fee change. Incorporate a narrowly scoped future-tranche/accrual anchor or equivalent minimal storage so boundary and rounding remain deterministic; avoid unbounded fee history; do not reset obligations, historical observations or receipt totals. Maintain reservation until extended end; reject shortening, nonowner, expired/not eligible or horizon exceeded as appropriate to lifecycle; no hidden automatic renewal. Renewal credit is actual reconciled surplus applied once to new/extended rent, otherwise payable refund. Require selected implementation to conserve total paid = retained + refunded (+ applicable balances still held). No pricing tranche code exists in v4. No mandatory new prepayment default beyond existing required opening payment; determine exact extension top-up from actual credit/owed and accepted renewal terms rather than inventing another policy.

## 6. Collateral custody, liability and exact settlement

### 6.1 The single escrow record and API

`DepositRecord { depositor, lpToken, vault, depositedLP, paidFXN, remittedFXN, taxedLP, liquidatedLP }`; key = lease ID. No stored valuation or duplicate commercial terms. `transferLeaseAssets(id,depositor,lpToken,lpAmount,fxnAmount,Action)` only merchant, with actions Receive, Remit, Return; exact native ERC20 delta validation, unique identity, no second principal funding, valid FXN-only top-up, direct fee/LP routing, exact combined opening/closing transfer. Emit `LeaseAssets` and for remittance `Remitted`; durable event history instead of unbounded on-chain tx arrays. `bookkeeping(id)` sole receipt view; when deleted record reads empty; accountant closed/open reads require valid identity. Merchant forwards to original owner atomically, no enduring asset custody. Account transfer approvals exact and reset.

- Collateral principal: `originalDepositedLP - cumulativeTaxedLP - cumulativeLiquidatedLP`. ESCROW owns vault shares at 1:1 principal, NOT compounding ERC4626 economics. All main and extra yield earned on collateral belongs to protocol; `claimRewards(vault,mainReward)` routes directly to fee splitter, native exact registered FXN vault only. Claiming rewards does not increase renter LP return.
- Earned prior-epoch rent can be paid to fee splitter only after accountant finalizes. Open lease remittable = min(actual paid, elapsed finalized prior epoch rent); exclude accrued partial current epoch. Never release future unearned FXN.
- `heldFXN` = aggregate outstanding unremitted receipts across records. Direct funding above that protected total is reimbursement budget. If previously remitted amount exceeds final retained fees, surplus alone funds difference; no consuming another user's unremitted receipt. Production funding/ownership of dedicated reserve must be verified; no generic sweep. Final check balance ≥ other lease held + final new fee + refund before paying.
- Partial LP taxation and full collateral liquidation both go as vault shares to fee splitter. Splitter distributes all protocol proceeds in actual token units using owner-configurable 80/20 default (DEV-4.4). No DEX liquidation sale, forced withdrawal or arbitrary token exchange. Any later authorized transfer recipients must be verified and not reconfigured without permission.
- Ordinary final deductions execute at final collection (escrow rejects early ordinary deductions in closed-ready Remit), so debtor has chance to top up; forced forfeiture may be remitted immediately on keeper closure. For interim excess tax, accountant must reconcile the liability exactly once with actual transferred deduction. Do not assume interim policy is already implemented.

### 6.2 Valuation

All valuation accountant-owned. Eligible principal only, exclude yield; compare obligations in FXN units. For stable pools virtual price normalized USD assuming stable parity: `principalLP_raw * get_virtual_price() / fxnUsdWad`. FXN-containing pools use direct one-LP native quote: `principalLP_raw * calc_withdraw_one_coin(1e18,fxnIndex) / 1e18`. No actual withdrawal or swap. Match ABI selector to registered pool kind: 1 stable virtual price, 2 signed int128 coin index, 3 unsigned uint256 native crypto-pool index. Actual pool may differ from LP token. Current valuation assumes 18-decimal LP and FXN; confirm exact pool/LP/coin index and decimal scale. Stablecoin depeg and state-dependent quotes are limitations; no new oracle chosen.

Existing CurveYieldOmniRouter Ethereum `0xA4a533025feF8d3446e7cB8A434824e1EE865b00` `price_oracle(address,address)`: FXN `0x365AccFCa291e7D3914637ABf1F7635dB165Bb09` → USDC `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48`. Oracle returns whole output units/whole input WAD regardless of USDC six decimals. Verified route absent on pinned fork, stable LP valuation reverts; configure only with explicit production authority and correct route, verify no substituted price or invented selector. Current FXN pool quote checks passed for three eligible pools, not all production pools.

### 6.3 Liability and threshold separation

The following is the historical v4 source calculation before interim excess taxes. **Apply the cumulative prior-tax-aware rule and rounding in DEV-3.2** for final implementation; original separate strict percentages and reason priority remain binding.

```
actualOverdueRent = max(accruedRent - actualPaidFXN,0)
remainingCollateralLP = originalLP - taxedLP - liquidatedLP
valueFXN = quoteValue(remainingCollateralLP)
excessForfeiture_v4 = outstanding excessCharge > floor(valueFXN*90/100) # historical; target DEV-3.2
rentLiquidation = actualOverdueRent > floor(valueFXN*85/100)
```

Actual excess charge and ordinary rent tracked separately. Draft reason code 2 excess takes priority if both exceed thresholds, reason 1 overdue, reason 0 ordinary (including voluntary nonforced close). Full forfeiture only after required holder revocation/native working balance verification; accountant authorizes all remaining vault shares to fee splitter. No summing percentages to form a new threshold. For ordinary close, due rent plus separately outstanding excess (net of already settled deductions) maps to raw LP deduction via closing valuation; ceil raw units, capped to remaining collateral. Example: value 100 FXN, unpaid 10 → deduct 10% eligible LP (rounded up); remaining principal returned. At 85/90 exact equality threshold not strictly exceeded. Zero collateral value with positive balance and outstanding debt must not be treated as safe silently. Closing valuation frozen for delayed collection in current design (DESIGN). If payer top-ups after ordinary keeper close, recomputed actual receipt reduces raw deduction, but may not exceed outstanding rent. Retain any ordinary FXN credit separately from unpaid excess; no double compensation/deduction.

### 6.4 Periodic excess monitoring — latest user decision

**Approved:** Check current customer active-gauge LP, excess=max(actualLP−purchased allocation,0), charge excess at current applicable rental rate, deduct from deposit, thresholds as above; consistent keeper oversight rather than impossibly tracking unobserved changes. Persistent Cloudflare monitor → GitHub triggered execution. No on-chain self-execution; monitor can observe off-chain, only mined transaction updates on-chain observations/obligations. No requirement for a separate ZK history proof of every deposit movement between compliance checks.

**Implementation specification (sampling convention, disclosed):**
- Opening saves original observation and cursor. At a compliance transaction obtain current actual LP directly from native gauge, not user-supplied amount or stale off-chain calldata. For each newly checked interval [previous observation, min(now, expiry)] use current observed excess as sampled proxy; integrate the appropriate current/retained per-epoch reward rates and lease fee through each segment. One fresh observation with zero elapsed interval has zero new charge; subsequent checks never overlap old charged intervals. Record observedAt/deposited/charged-through and outstanding liability atomically. Ensure accrual of ordinary rent is not used as a proxy for a compliance observation.
- This is a practical sampled-charge model, not proof of continuous LP balance. A temporary change wholly between observations may go undetected; a recent balance change may affect sampled retrospective bill. The remedy is frequent persistent checks, triggered especially on observed gauge balance/working-limit changes, threshold approach, before close/top-up/extension and at epoch boundaries, not a promised perfect history. The concrete final implementation must avoid extrapolating past expiry and clearly expose observation times. If first observation after expiry, use last successfully observed pre-expiry balance as defined in DEV-3.1; monitor expiry before/at boundary.
- Charge from user's purchased-limit excess, not chargeable allocation; use incremental FXN rental economics, current agreed commercial fee/rate applicable to interval. Minimize rounding drift using difference-of-cumulative or appropriate raw-unit rounding; test monotonic exact-once liability. Current candidate _accrue calls abstract _excessCharge per rent interval, while check observes balance afterward. Integrate sampled accrual carefully (surgical hook/cursor path) rather than blindly substituting current balance inside routine rent reconciliation.
- Apply authorized ordinary partial taxes to fee splitter, record raw deduction and reduce outstanding accounted excess using the same authorized valuation; ensure subsequent checks and final collection cannot charge already settled obligation again. Keep cumulative taxedLP in escrow only; accountant holds economic outstanding liability and necessary reconciliation cursor. Distinct full forfeiture criterion must remain enforceable against deposit value; validate effect of prior deductions to avoid fragmenting charges to bypass 90% rule. Do not fabricate current source implementation for this.
- If threshold reached, initiate closure through merchant in same authorized processing where feasible, respecting native revocation and checkpoint. Check-only processing must not transfer any assets without accountant authorization. Nonowner cannot collect owner's remainder. Absent qualifying threshold/expiry nonowner close reverts.
- Keeper scheduling, overlap handling, retries and freshness are operational work (§8). No arbitrary fixed monitoring delay or required number of checks was imposed by user. Estimate safe cadence from actual chain/activity, gas and threshold proximity; make monitoring durable and alert on stale checks. Higher frequency reduces risk without eliminating inter-check uncertainty.

### 6.5 Final settlement exact invariant and sequence

Accountant close returns `AssetDisposition {depositor, ready, retainedFXN, refundFXN,returnLP,taxedLP,liquidatedLP}` and receipt already read. Escrow independently reads assetDisposition for authority. Checks:
```
0 <= retainedFXN <= actualPaidFXN
refundFXN == actualPaidFXN - retainedFXN
taxedLP >= alreadyTaxedLP; liquidatedLP >= alreadyLiquidatedLP
taxedLP + liquidatedLP <= depositedLP
returnLP == depositedLP - taxedLP - liquidatedLP
actual incremental fee = max(retainedFXN - remittedFXN,0)
```
Before return, heldFXN decreases only by this lease's unremitted amount; ensure all others remain covered, fee + refund funded. For both LP and FXN due, one Return operation and merchant forwards to actual owner. Exact receipt balances, no release prior to native clearance and settlement readiness, no double claim. Final forced liquidation can transfer all shares separately while leaving refundable FXN for recorded depositor. Accountant closed settlement stores only owner/reason/rent/excess/closing collateral value; not full lease; late collection independent of expired history. Delete state after complete asset movement; log events durable. No external call capable of bypassing authenticated depositor or arbitrarily returning funds.

## 7. Reservation-aware vault integration

### 7.1 Preserve the existing vault suite

Exact admitted OnlyBoost v4 (not confused with lease integration v4): `RewardVault`, `Accountant`, `ProtocolController`, `ProtocolContext`, `Registrar`, `Factory`, `Allocator`, `Strategy`, `RewardReceiver`, `Sidecar`, `SidecarFactory`, FXN-specific factory/strategy/OnlyBoostAllocator/FXNConvexSidecar and its factory, project and pinned dependency interfaces. Keep the existing principal accounting, reward ownership, native/Convex routing, ERC20 transfer and authorized control functionality. It is not permitted to replace the working vault system to add boost leasing.

- Existing `OnlyBoostAllocator.getDepositAllocation`, `getRebalancedAllocation`, `getWithdrawalAllocation`, `getOptimalLockerBalance`, `getAllocationTargets`, `setLockerOnly`, `setLockerOnlyBatch`, `setGaugeWeights`, `clearGaugeWeights` and relevant internal optimizer and no-sidecar branches need reservation-aware review. Modify only necessary paths. Adding unused reservation to optimized locker-other calculation alone is insufficient: locker-only and manual weight paths can bypass optimum. Resolve capacity for all admissions, including rebalancing and collateral vault deposits; maintain withdrawals in existing routes. Confirm no negative/capped underflow, no accidental denial of exit due to capacity changes, no Double count.
- Reuse controller and native voting behavior. Same primary holder as vault strategy. Holder itself must not be native inbound gauge sharing recipient. Native vote sharing and VotingEscrowBoost delegation are distinct; adjustment includes native ve power − outgoing delegation + incoming delegation. Received VotingEscrowBoost can support gauge sharing through the actual receiver without onward *VotingEscrowBoost* delegation or cascading native share. Vote/lock control retained by Stake DAO, not conferred with boost. Verify exact native whitelist/allowed caller and deployed source/ABI.
- L-01 from internal v17: `maxDeposit/maxMint` constant can advertise capacity even when entry disabled or uint128 accounting headroom smaller. This is a low severity source finding; no realized loss established. Preserve working code; if demonstrated to affect the merchant/vault integration, repair only relevant entry/headroom behavior and requalify; preserve full withdrawal/redeem.
- Verify actual principal custody through native and supported Convex sidecars; do not equate compiled route or an old unrelated vault with this exact FXN candidate. Confirm reward claims, transfers, fee ownership and actual conserved user/protocol entitlements; separate commercial premium goals are not merchant development requirements.

The actual integrated existing vault fee destinations and reward accounting must be verified where invoked by the merchant; do not add a new commercial fee split, rewrite a working vault or implement a separate market. Specific partner-vault policies are preserved as out-of-scope historical directions in Appendix C, not applied to FXN lease fees.

## 8. Persistent Cloudflare monitoring, GitHub keeper, proof verification

### 8.1 Architecture and operational contract

The **user will set up a persistent Cloudflare monitor linked to a GitHub workflow**. The monitor observes chain state continuously via suitable RPC and triggers workflow execution when business/contract conditions are satisfied. GitHub workflow signs/submits authorized actions and confirms receipt; actual on-chain functions are inert until called. This is a new latest user requirement, replacing a GitHub scheduled-only monitoring plan. Preserve the previously required GitHub keeper and verifier: Cloudflare is its persistent detection/orchestration layer, not an economic oracle or privileged bypass.

| Concern | Implementation requirement |
|---|---|
| Real-time observation | Monitor registered permitted gauges, lease IDs and actual native beneficiary LP; use event/wake-up and periodic polling as appropriate. Read current chain and actual clock, separate observed snapshot time from mined compliance time. Check outstanding debt/excess, time to expiry, missing rate, available capacity, delegation expiry and route readiness. |
| Durable cursor | Keep last processed chain head/log identity, lease check and job IDs, epoch/proof status, errors and confirmed tx receipts across monitor restart using persistent storage selected by operator. On-chain accountant is authoritative for lease state/through cursor. No off-chain balance ledger replaces it. |
| Trigger | Fire the existing/appropriate GitHub workflow with minimal typed job: action, chain, gauge(s)/lease IDs, expected conditions, scoped evidence reference. Deduplicate overlapping jobs, avoid nonce contention between simultaneous jobs from the same signer, and verify fresh state immediately before execution; no direct cloud monitor token transfers. |
| Transaction workflow | Re-query state on target chain, verify correct addresses, action authorization, thresholds and actual receipt. Submit only authorized calldata and gas policy. Record revert and retry/backoff where appropriate; no bypass or arbitrary signer actions. Do not infer success from GitHub HTTP 200 or tx hash alone. |
| Concurrency/errors | Per-action/lease idempotency; duplicate triggers must never duplicate charges/fees/proof recording/withdrawal. Revalidate eligibility if state changed. Handle RPC staleness/reorg, missing epoch, expired delegation, insufficient signer gas, rejected transaction, stale lease, capacity shrink, lagged monitor. Surface health alerts and resume from durable cursor; no indefinite silent loss of checks. |
| Check frequency | Operator selects consistent high-frequency interval based on observed traffic, limits and cost, plus events and urgent near-threshold/expiry checks. No exact interval supplied by user. Greater frequency reduces sampling uncertainty. Do not automatically charge for an interval not yet observed. |
| Rate fixing | Prepare eligible pool list before Thursday 00:00 UTC; identify canonical first applicable block and proof data, submit exact batch once authenticated. Never overwrite after confirmation; late proof reconstructs original block, not current rate. |
| Billing | Separate periodic compliance transactions from ordinary rent reconciliation and authenticated rate recording. Accountant computes charges, native balance read authoritative at transaction; Cloudflare never sends unverified charge value. |
| Expiry and liquidation | On observed required conditions trigger compliant merchant check/close, revocation/native update, final settlement; preserve claimant access. Failure alerts and retry if necessary, no arbitrary seizure on monitor's say-so. |
| Remittance | Trigger prior finalized earnable FXN only after required actual accrual and destination confirmed; preserve reserve. |
| Reporting | Durable execution log for every balance-changing action: chain/block/time, lease/gauge, prior/post state, sender/contract selector, tx hash/receipt, gas, reason/threshold evidence, expected/actual token deltas and errors. Durable reporting from confirmed rewards/settlements. |
| Production protection | Fork qualification first; no live write until actual deployment/operations authorization. Workflow credentials kept secret; verify executor permissions, no PII or secrets in artifacts. User-provided actual account/config is required only at deployment, not to finish this blueprint. |

Suggested action names are descriptive planning labels, not new required selectors: `RATE_OPENING`, `RECONCILE`, `CHECK_LEASE`, `CLOSE_LEASE`, `REMIT`, `RETRY_PENDING`. Prefer minimal changes to any existing workflow; no unnecessary separate workflow per action. If manually invoked Actions unavailable, use authorized minimal file-trigger path, commit workfile, confirm run appears. Monitor through error recovery/completion and verify evidence. Keep on-chain history authoritative; monitor/wf logs are durable evidence.

### 8.2 Authenticated rate proof (distinct from sampled overuse)

- User requires genuine separate ZK verifier contract receiving authenticated keeper data and forwarding only proof-approved values. Accountant immutable VERIFIER accepts rates exclusively from it. Never use trusted keeper-supplied arithmetic without authenticated state, owner bypass, administrative substitute rate or fake placeholder proof in production.
- Engineer-select proof mechanism appropriate to Ethereum canonical state, immutable deployment and gas; choose proven verifier where reuse fits. Exact historic block identification (first applicable canonical block at epoch opening), finality/reorg strategy, canonical state root or authenticated equivalent, source gauge/controller/token identity and exact storage/call semantics must be proved. Historical working supply is not obtainable from current-state ordinary Solidity reads; archive RPC retrieval used off-chain and must be authenticated, not trusted alone.
- Required bound public inputs (logical, actual ABI chosen in implementation): protocol/chain domain, gauge list/ordering and identities, epoch, authenticated opening block number/hash/root/timestamp, native rate inputs (inflation applicable to block/epoch, normalized gauge weight, working supply and active status), exact output encoded rates, replay/domain separation, proof version/verifier identity. Verify result and forward exact array, no post-proof payload substitution. Valid zero distinguished from missing, wrong block/epoch/chain/gauge/data/order/canonical root proof fails.
- Missing rate: retry same epoch from authenticated history, preserve sequential order for pools with active leases, do not pretend late live observation is opening record. Reconcile pending earliest dependencies before ring rotates. Expose missing status; no silently fabricated rate; ensure keeper promptly prevents ordinary close becoming unnecessarily blocked by missing records. No new keeper-proof requirement for ordinary LP sampling.
- Verifier not yet authored in lease archive. The separate staking candidate's pinned SP1 verifier references do not automatically qualify this lease rate proof. Reuse an unmodified proven implementation only where chain support and authentic proof statement match; no invented verifying key or fabricated proof. Prove complete end-to-end actual valid witness and rejection of tampering, domain mismatch, malformed or replayed batch.

## 9. Completed-work ledger and measured evidence

### 9.1 Source work done

| Deliverable | What exists | Evidence boundary |
|---|---|---|
| Underlying OnlyBoost v4 | Original project preserved, pinned sources/dependencies, audit scope/manifest/repackaging, historical build artifacts context. Internal source audit v17. | 55 sources, 237 ABI signatures inventoried, 875 native records, 25 property assessments; 0 critical/high/medium and 1 low within exact audit scope. Does not cover merchant, new allocator changes, complete external dependencies or every runtime path. |
| Merchant | Concrete current contract; config defaults/ranges; capacity read and cap; eligibility; price delegation; opening; exact quote bounds; receipt movement; extra payment; excess read; native grant/revoke calls; final collection/remit. | Compiles against pinned base; counterpart holder/verifier/final accountant absent, functional integrated operations unqualified. |
| Accountant | Packed 16-epoch history + write auth, lease terms, reservations/index, quote, snapshots, fixed rates, rent accrual with dependency accounting, close/settlements, assetDisposition, native confirmation, valuation, prepayment schedule and refund. | Still abstract. _excessCharge hook no concrete implementation, extension/renewal/ordinary interim tax not done. |
| Escrow | Concrete ID/depositor/raw-unit record, one transfer API, exact LP vault and FXN reads, independent disposition checks, rewards, remittance/return, protected aggregate FXN and surplus budget. | Compiles; actual end-to-end custody not qualified. V4 sends tax to SAFE, which latest H04–05 supersedes: surgical routing correction plus compatible actual owner-configurable splitter and verification outstanding. |
| Valuation | Bound correct OmniRouter and per-pool native selector metadata; FXN raw quote scaled; stable virtual-price route. | Three native FXN pool checks passed; stable FXN→USDC route absent in pinned read. |
| Prepayment | Packed attribution and exact refund/ordinary credit distinction, no receipt duplicate. | Five fixture scenarios passed exact expected FXN, compiled. Not actual production ledger/custody. |
| Gas measurement | Common depositor+fee packed vs external escrow read fixture, source byte size. | Controlled gas only, not integrated lifecycle transaction quote. |
| Qualification harness | `qualification/compile-vault.cjs`, `qualify-vault.cjs`, `run-fork.sh`, `qualification-inputs.sha256` prepared in candidates ZIP; pinned archive fork/historical native and Convex fixture and 60-entry grid plus durable state evidence design. | Harness present, no new run result in package proving every selector; do not call 237 source ABI rows 237 executed functions. |
| Staking candidate | Separate packed want-receipt ledger/cutoff helper/BoostHub, 150 bps bounties (Appendix C). | Separate scope; synthetic proof tests/previous real custody smoke, not FXN lease qualification. |

### 9.2 Exact GitHub execution receipts

| Run | Evidence |
|---|---|
| [48518941814](https://github.com/curveyield3/Contract-Automation/actions/runs/48518941814) | Source candidate `864e40c7a2b1829f14f64f1d0caf139d50cb56f0`, runner `beeff42ce437ba9dd9fb34e761300ef66c6eb58a`, job `149056285166`, artifact `16390909208`. Ethereum pinned 26,599,018 hash `0x09dddef8819d811c13bcfafd58cc5e764847eefbb78b3f4994b5a6f2c56ab4f6`. Zero compiler errors, controlled local Anvil packed gas fixture. |
| [48522287031](https://github.com/curveyield3/Contract-Automation/actions/runs/48522287031) | Source `f2031ef25931588c691a369991b335478a25689e`, runner `551ac9e97f5503ea971cc69db8e3984135284b1c`, job `149067863161`, artifact `16391837205`. Ethereum 26,599,114 hash `0xc3b6d54b31a20fba03920786d89e5927dff073dcebfcb72f60a23c630d505a52`. Zero compiler errors; nine positive FXN native valuation checks, five zero-principal checks, two stable route blockers. |
| [48525246840](https://github.com/curveyield3/Contract-Automation/actions/runs/48525246840) | Latest source `6ffc2e411f4430a028b4fe51680471a6d338e76f`, runner `bd0fbd0e6ccf5b3cf3499b2a8d4692df1ee6f8d3`, job `149078154290`, artifact `16395345425`. Ethereum 26,599,198 hash `0x115e0ab0a794b518f815dba91b4a11c82c9bd3408c187cbb8e93900ac6571ba6`. Latest GitHub job status checked read-only and confirmed completed/success. Five accounting scenarios. |

All used isolated Anvil chain ID 31337 matching Ethereum chain 1 pinned block; compiler Solidity 0.8.28, optimizer 200, Cancun, viaIR false. No production transactions or public tunnel. Actual pool/gauge read evidence, test subclasses and synthetic epoch rates/receipts explicitly distinguished from deployed economic/custody behavior. In latest fixture unresolved excess hook returns zero; no proof of excess use or ZK. Job was monitored through completion; bounded runs were reported to complete in less than ten minutes, not evidence of prolonged observation. Exact artifact ZIP hashes preserved in evidence archive.

### 9.3 Measured results

| Contract | Runtime bytes | Creation bytes | Qualification |
|---|---:|---:|---|
| Merchant | 13,566 | 15,019 prior integration candidate, unchanged source thereafter | Concrete compiled. |
| Escrow | 8,653 | 9,242 prior integration candidate, unchanged source thereafter | Runtime down 215 bytes from baseline 8,868 (2.42%). |
| Accountant | N/A | N/A | Abstract, probe not production runtime size. |

Controlled fixture paired owner + uint64 fee slot versus fee-only/external owner read: packed and remote opening 92,023 vs 91,833 gas; cold check 25,536 vs 30,931; warm check 30,878 vs 33,791; already combining receipt 33,153 vs 33,074; close 31,993 vs 32,640. Illustrative one open/four cold checks/close 226,160 vs 248,197 (+22,037 external); warm 247,528 vs 259,637 (+12,109); combined 256,628 vs 256,769 (+141). Retain depositor common packed key: removal saves no slot because fee still there; use already fetched receipt in memory. No claim of actual full lease gas.

Native valuation at block 26,599,114:
| Pool | Per 1 LP actual quote/virtual price raw units | Outcome |
|---|---:|---|
| FXN/sdFXN | 988752015003886242 FXN wei | PASS |
| FXN/cvxFXN | 1010296932762208470 FXN wei | PASS |
| ETH/FXN | 23939362595330761269 FXN wei | PASS |
| GHO/fxUSD | 1016313521239725489 USD WAD | Blocked actual stable conversion; no FXN→USDC route |
| USDC/fxUSD | 1019027071370423098 USD WAD | Blocked actual stable conversion; no FXN→USDC route |

Three pools compared at 1, 3 and 0.125 LP (nine exact positive-principal assertions); all five zero-principal checks passed. Missing route native router revert selector `0x6b688b0a`. No production oracle changes.

Prepayment latest isolated fixture (FXN, exact compared expected values):
| Scenario | Paid | Actual rent | Unused prepay | Ordinary credit | Refund | Result |
|---|---:|---:|---:|---:|---:|---|
| Rate-drop / 70% | 16.146825 | 10.091265 | 4.03704 | 2.01852 | 4.844448 | PASS |
| Rate-rise / 70% | 16.146825 | 14.128305 | 2.01852 | 0 | 1.412964 | PASS |
| Future top-up / 70% | 18.165345 | 10.091265 | 6.05556 | 2.01852 | 6.257412 | PASS |
| Rate-drop / 100% | 16.146825 | 10.091265 | 4.03704 | 2.01852 | 6.05556 | PASS |
| Ordinary expiry | 16.146825 | 12.109785 | 0 | 4.03704 | 4.03704 | PASS |

Fixture also asserts reservation deletion and prepay bucket cleanup, native valuation regression and gas fixture. Source evidence v1 says no public transactions. This is the strongest verified lease evidence to date, with explicit fixture boundary.

## 10. Atomic requirements matrix — active specifications and source trace

Each of the 93 technical rows is independently testable and includes a source status, not a declaration that authored code is correct. See DEV-10 for the task/test mapping. All eight earlier BIZ rows remain preserved in Appendix C; evidence integrity remains applicable. No earlier requirement ID is discarded. References are the v7 full baseline (Appendix A), recovered user design messages, latest clarifications and candidate source. `M` merchant, `A` accountant, `E` escrow, `H` holder, `V` vault/allocator, `K` monitor/workflow, `Z` verifier.

| ID | Required observable behavior | Current code path / owner | State |
|---|---|---|---|
| ARCH-01 | Preserve existing OnlyBoost v4 working contracts | Exact base package intact | SRC; integration pending |
| ARCH-02 | Same primary holder for both products | M.LOCKER/controller.locker, H | PARTIAL holder implementation |
| ARCH-03 | Only `shareBoost(gauge,beneficiary)` and `cancelBoost(gauge,beneficiary)`, state-specific not blind toggle | M interface / H | TODO exact H integration |
| ARCH-04 | Merchant public coordination, config and authentication | M | SRC |
| ARCH-05 | Accountant sole economics/lease authority | A | SRC/PARTIAL abstract |
| ARCH-06 | Escrow sole actual token receipts/custody, no economics | E | SRC |
| ARCH-07 | Separate verifier approves keeper rates; immutable exclusive writer | A.recordRates, Z | PARTIAL Z absent |
| ARCH-08 | Cloudflare persistent monitor triggers GitHub actual execution | K | TODO user setup/engineering |
| ARCH-09 | Existing selector auth instead of gratuitous owner registry | M.onlyAllowed/controller | SRC |
| ARCH-10 | No unnecessary base restructuring, no unsolicited gates | All | REQ |
| CAP-01 | Sell specific gauge LP capacity, not general power | M.quote/openLease/A.Terms | SRC |
| CAP-02 | Native T*V/S sustainable full-boost formula | M._capacity | SRC |
| CAP-03 | Whole purchased allocation reserved before grant | A.open | SRC |
| CAP-04 | Customer deposited/withdrawn LP never shrinks purchased reservation | A.reserved, reservedUnused | SRC |
| CAP-05 | Sum per-lease unused, no aggregate max approximation | A.reservedUnused | SRC |
| CAP-06 | Count actual excess, unrelated share, all own holder LP and collateral vault TVL once | M._capacity | SRC/PARTIAL allocator |
| CAP-07 | Unaccepted reserve full, expired not yet closed reserve held | A.reservedUnused/_close | SRC |
| CAP-08 | Universal 100% default, configurable cap; override precedence, zero cap disabled | M.config, poolCapPlusOne | SRC |
| CAP-09 | Normalize fee to cap; combined utilized LP | M._limit/A._fee | SRC, blueprint interpretation |
| CAP-10 | Recheck capacity after own collateral funding | M.openLease | SRC |
| CAP-11 | All allocator deposit/rebalance modes honor outstanding reserve | V | TODO |
| CAP-12 | Preserve full exits even when capacity falls | V/M/E | PARTIAL test pending |
| CAP-13 | Measure exact active enumeration gas/scalability | A.reservedUnused/V | TODO |
| ELIG-01 | Registered eligible active FXN gauge, exact LP and vault | M._pricing, E._open | SRC |
| ELIG-02 | Reject shutdown, wrong protocol, mismatched locker, invalid beneficiary, prior active lease | M._pricing, A.open | SRC |
| ELIG-03 | Beneficiary native accept where required | H/G | PARTIAL |
| ELIG-04 | No invented conversion of preexisting same-locker share | M._pricing | SRC |
| LEASE-01 | Payer and beneficiary distinct; owner = payer | M/A/E | SRC |
| LEASE-02 | 2–8 epochs, partial current included | M._pricing, A.quoteLease | SRC |
| LEASE-03 | Extend anytime max current+7, fee update | A/M | TODO |
| LEASE-04 | Additional pay does not change commercial fee | A.beforePayment/M.pay | SRC |
| LEASE-05 | Pre-lease LP, working ratio, raw veFXN snapshot once | A.open | SRC |
| LEASE-06 | Full lease/no escrow read, narrow terms, separate receipts | A.openLease/leaseTerms/E.bookkeeping | SRC |
| PRICE-01 | Existing independent boost LP removed from chargeable not reservation | A.quoteLease | SRC |
| PRICE-02 | Incremental FXN =60% full boost, FXN-only | A._rent | SRC |
| PRICE-03 | Default fee min20 max50, allowed ranges5–50/20–80, strict min<max | M._configure | SRC |
| PRICE-04 | Quick-slow-quick precisely 20/65/15 util and 30/50/20 range | A._curve | SRC |
| PRICE-05 | Allocation-weighted segment integral, not endpoint | A._fee | SRC |
| PRICE-06 | User maxRent/maxCollateral bounds | M.openLease | SRC |
| COLL-01 | 3 LP min configurable; collateral max(min, allocation*%); 1% default .1–5% | M._pricing/A.quoteLease | SRC |
| COLL-02 | Deposit exact staked LP into matching OnlyBoost vault, 1:1 shares | E._open | SRC; live qualification pending |
| COLL-03 | Collateral yield protocol only, main + extra direct splitter | E.claimRewards | SRC |
| COLL-04 | All valuation accountant only | A._collateralValueFXN | SRC |
| COLL-05 | Stable parity virtual price via existing FXN→USDC OmniRouter | A kind 1 | PARTIAL route absent |
| COLL-06 | Other FXN LP one-coin native quote with exact index/type | A kind 2/3 | V three pools scoped |
| COLL-07 | Actual decimals, LP<>pool identity, gauge mapping validated | M/E/A metadata | PARTIAL |
| EPOCH-01 | Fixed Thursday opening native FXN rate, no intra-epoch repricing | A.recordRates, Z/K | PARTIAL authentic proof absent |
| EPOCH-02 | Current fixed rate used for future estimate, not final historical rate | A.quoteLease/_allocatePrepayment | SRC |
| EPOCH-03 | Correct actual partial/full seconds and per-epoch calculation | A._accrue/_rent | V scoped fixture |
| EPOCH-04 | Missing rate differs from zero | A.rewardRate | SRC |
| EPOCH-05 | 16 packed epochs; single and bounded array read | A.History/rewardRates | SRC |
| EPOCH-06 | Rate immutable, active sequence, protect dependent debt from recycle | A.recordRates/pending/_accrue | SRC |
| EPOCH-07 | Historical opening proof authenticates chain/state/gauge/inputs/payload | Z/K | TODO |
| EPOCH-08 | Late recovery, no current-rate fabricated historical value | Z/K/A | PARTIAL |
| PAY-01 | Initial current remainder + next epoch only | A.quoteLease | V scoped fixture |
| PAY-02 | Future prepay, weekly or at collection | M.pay/A.beforePayment | SRC |
| PAY-03 | Actual receipt escrow, no duplicate ledger; one transfer API + bookkeeping | E/A/M | SRC |
| PAY-04 | Exact receive amounts and allowance reset; merchant no enduring custody | M._receiveAssets/E._pull/_open | SRC |
| PAY-05 | Reconcile each payment and final close using actual rates/receipts | A.beforePayment/closeLease | V scoped arithmetic |
| PAY-06 | Rising rate creates due; falling rate credit fully refundable or renewal | A./M | V refund scoped; renewal TODO |
| PAY-07 | Chronological attribution, time-proportional buckets, no repricing; distinct surplus | A._allocatePrepayment/_unearned | V scoped fixture, design choice |
| PAY-08 | Current/future funds retained, prior completed earned remitted only | A.assetDisposition/E.Remit/M.remit | SRC |
| PAY-09 | Independent reimbursement surplus, never drain other users' protected balance | E.heldFXN/Return | SRC; multi-lease custody pending |
| EX-01 | Check live active balance, actual excess over purchased not chargeable | M.excessLP/A.check | SRC |
| EX-02 | Consistent keeper monitoring, no reconstruction between checks | K | REQ latest; TODO |
| EX-03 | Actual sampled interval charge once at applicable rental rate | A._excessCharge and observation | TODO concrete |
| EX-04 | Partial deductions against collateral to fee splitter, nonduplicated liabilities; current split DEV-4.4 | A/E._remit | TODO narrow tax recipient correction; PARTIAL interim absent |
| EX-05 | Excess strictly >90% deposit value → full forfeiture and cancel | A._reason/E | PARTIAL hook needed |
| EX-06 | Overdue rent strictly >85% independently permits liquidation and cancel | A._reason | SRC, full dynamic pending |
| EX-07 | Forfeited vault shares in kind to fee splitter, no forced swap, actual owner-configurable Stake DAO/CurveYield distribution | E._remit/A settlement/splitter | PARTIAL routing source exists; split verification outstanding |
| EX-08 | Explicit observation and carry-forward, no stale exact history claim | A.observedAt/deposited, K | PARTIAL |
| CLOSE-01 | Customer anytime cancel; actual expired/threshold caller close only | M.closeLease/A.closeLease | SRC |
| CLOSE-02 | Holder revoke then accountant verify current native entitlement | M/H/A._confirmRevocation | PARTIAL H and live qualification |
| CLOSE-03 | Existing own/other sharing legitimate, no forced 40% | A._boostCleared | SRC |
| CLOSE-04 | No kick if already correct; existing minter permission or native kick if needed; verify | A._confirmRevocation | SRC; real positive LP unqualified |
| CLOSE-05 | No mandatory epoch delay/extra dust/new approval, rollback needed failure | M/A/E atomic flow | SRC; live qualification pending |
| CLOSE-06 | Voluntary early refund configured 70–100%, earned amount retained | A.closeLease | V scoped fixture |
| CLOSE-07 | Refund ordinary rate credit separate from unused time, no duplicate | A._unearnedPrepayment/_closedDisposition | V scoped fixture |
| CLOSE-08 | Prior debt payable before eligible collateral return/deduction | A.beforePayment/_closedDisposition | SRC; live pending |
| CLOSE-09 | Owner close + collection atomic combined LP+FXN | M._collect/E.Return/A.collected | SRC |
| CLOSE-10 | Keeper closure saves final record, no other user payout | M.closeLease/A.settlements | SRC |
| CLOSE-11 | Late collect after rate pruning, exact original recipient | A.assetDisposition/M.collect/E | SRC |
| CLOSE-12 | Independent escrow checks, no over-release or duplicate collection | E.transferLeaseAssets | SRC |
| CLOSE-13 | Delete records only finalized, preserve events, release reserve only after cleared | M/A/E | SRC |
| CLOSE-14 | Ordinary unpaid rent deduction only at collection, preserving top-up option; authorized interim excess-use taxes and full liquidation may remit earlier per DEV-3 | A/E | PARTIAL; final path source exists, active excess pending |
| KEEP-01 | Persistent monitor real time, authorized workflow trigger | K | TODO/latest |
| KEEP-02 | Bounded checks/reconciliation, durable evidence and errors | K/A.reconcile | PARTIAL |
| KEEP-03 | Keeper executes due cancellation/expiry/remit with on-chain conditions, retry receipt | K/M | TODO |
| KEEP-04 | Epoch proof batches only verified records | K/Z/A | TODO |
| OPS-01 | Minimize code/gas; no duplicated financial ledger; common packed keys permitted | M/A/E, gas evidence | V controlled; integrated gas TODO |
| OPS-02 | Compile GitHub with pinned settings, isolated live fork deployment | Existing GH runner | V partial; complete suite TODO |
| OPS-03 | Every selector under numerous relevant states and roles, every balance change durable state checks | Full stack | TODO |
| OPS-04 | Full withdrawals after material function interactions, final cleanup and conservation | Full stack | TODO |

## 11. Remaining work — executable development sequence

The executable task schedule D00–D19 in DEV-6 supersedes the earlier high-level R1–R12 plan. It retains concrete accountant, sampled deductions, keeper relay, extension and renewal, genuine verifier, primary holder, reservation-aware allocator, native valuation/config, deploy wiring, actual GitHub fork compile/deploy/full functional qualification, mandatory final security review and verified PDF. Follow those dependencies; no extra stages or product sign-off invented. Preserve the current three contracts and original base. Only repair an actual observed existing vault defect affecting required integration. Unrelated frontend, partner-pilot and commercial fee changes are not tasks for the merchant development blueprint.

Technical selections/configuration, not missing product specifications: concrete chain and pool addresses, initial valid refundBps, reimbursement funding, deployed role/signers, exact proof implementation/anchor, monitor polling and job batching, stable router route. Make choices within the established rules; document precise evidence. Part I specifies prospective fee extension, sampled interval attribution, interim tax/rounding and cumulative threshold conventions; these are disclosed engineering conventions, not claims of verbatim user instructions.

## 12. Full functional qualification specification (remaining; no tests executed in preparing this document)

User explicitly requested live-fork deployment/functionality testing via GitHub for **every function on every contract**, under numerous conditions, with rigorous account-state checks saved durably on every balance-changing action, and complete withdrawals after uses of other functions. The existing archive's limited proof of custody or source ABI inventory is not fulfillment. Scope the full final integrated FXN stack (OnlyBoost v4 plus actual modified allocator/holder and leasing contracts/verifier); the distinct staking product is not part of this qualification. All tests only within authorized isolated fork; no public write.

### 12.1 Exact environment and deployment/config evidence

Use preexisting GitHub workflow and isolated Anvil historical archive RPC (real Ethereum external contracts state) not local synthetic replacements for actual production-intended path. Existing source settings 0.8.28/Cancun/optimizer 200/viaIR false. Freeze selected fork block/hash (earlier historical reference block 26,599,198; choose documented actual fixture block appropriate to live dependencies), chain ID match and upstream read-only endpoint; all write transactions local Anvil chain 31337. Deploy all production-intended concrete contracts with exact dependencies, pin source/git blob/bytecode, ABIs, compiler/build flags, deployer, constructor params, actual role grant and register actions, vault types/LPs/gauges/oracle route config, holder/controller and fee split, actual verifier public key/proof. Any test-only fixtures labeled distinct and cannot replace final actual path. If no live counterpart/route available, mark result BLOCKED rather than fabricate. Deployment record per contract and config action includes mined receipt and verified after-state.

### 12.2 Inventory and coverage rules

1. Generate canonical ABI inventory from **final actual compiler outputs** (name, canonical signature, selector, contract, inherited origin, mutability, role, initial/final state, dependencies). Include constructors separately and getters/views although they need not send balance-changing tx. No selection based solely on manually counted names. Every external selector either executed and confirmed or explicitly blocked/not applicable with concrete rationale; no omission. Audit 237 ABI rows from old v17 are starting inventory, not current coverage or number of tests.
2. For each selector, use appropriate positive role(s), negative/unauthorized, zero/min/max, edge timestamps/threshold, realistic normal, high size, multiple accounts/gauges, wrong token/gauge/lease/depositor, repeated calls, conflicting state, no-op and revert as applicable. Explicit expected state delta for each.
3. Execute interleaved multi-contract lifecycles with small/moderate/large funded amounts, native/Convex/balanced/mixed route, all allocator modes, accepted/unaccepted shared leases, prepay/top-up/renewal, keeper operations/fee claims and full principal exit after combinations. Route tests use actual deployed native dependencies at fork.
4. Count **actual confirmed independent assertions/transactions**, attempted and pass/revert as expected separately; report skipped/blocked/unrun. Existing 60-case vault grid: native / balanced / Convex × 5 amount scenarios × deposit/mint × withdraw/redeem =60 planned cases; check exact harness for configured amounts. Expand via compiled selector matrix and scenarios below, not a pretend completed multi-hundred count. Every function exercised at least once successfully where possible and all relevant negative variants; proper failures verified after-state unchanged.
5. Verify each stage by balance/state snapshots and receipts plus independent expected calculations; at any failure diagnose exact source, apply minimal authorized repair, rerun failure and regression cases, check all accepted work remains valid. Monitor Actions through completion (including retries), preserve artifact retention/durable evidence beyond ephemeral runner. No run launch ends work.

### 12.3 Durable state evidence contract (every balance-changing action)

Store machine-readable one record per attempted operation with raw bigint decimal strings and exact addresses. Preserve actual chain identity, block/time, source hashes and config revision, scenarioID, stepID, caller, target contract, canonical signature+selector, raw args/calldata (no secrets), expected effect/revert, prior state + immediately after receipt confirmed state, transaction hash/block/gas/status/logs and decoded event IDs; on revert expected no balance/state change except sender gas and nonce. At read-only calls store observed response and expected bound. The suite should persist downloadable evidence per test and aggregate coverage summary with exact source digest, not just console output. Example schema (logical, implementation can reuse existing format):
```json
{
  "scenario_id": "lease-close-mid-epoch-two-users",
  "step_id": "s07",
  "contract": "FXNBoostShareMerchant",
  "selector_name": "closeLease(uint256)",
  "chain_id": 31337,
  "fork_block_hash": "<actual fork hash>",
  "caller": "<actual fork account>",
  "target": "<actual deployed address>",
  "lease_id": "<actual raw id>",
  "pre": {"balances": {}, "allowances": {}, "vault_shares": {}, "gauge_state": {}, "lease_state": {}, "escrow_state": {}, "capacity": {}},
  "expected": {"status": 1, "deltas": {}, "assertions": []},
  "receipt": {"transaction_hash":"<actual hash>","block_number":"<actual number>","status":1,"gas_used":"<actual raw>"},
  "post": {"balances": {}, "allowances": {}, "vault_shares": {}, "gauge_state": {}, "lease_state": {}, "escrow_state": {}, "capacity": {}},
  "actual_deltas": {},
  "assertions": [],
  "pass": false
}
```
The above is a schema/example, not fabricated receipt. Fill pre/post sets with all material accounts/asset types: payer, beneficiary, another lease payer, merchant, escrow, accountant, vault, strategy, primary holder, native gauge, LP token, FXN, vault share token, Convex sidecar, fee splitter, both Stake DAO and CurveYield Safes, actual configured eligible fee recipients, reward distributor and any actual changed account. Read LP/FXN/reward tokens/native gas as appropriate, allowance deltas, vault supply/total assets, receipt balances, direct+shared LP, vote owner/allowed, working balances/gauge total supply, effective ve/global supply, reservation/active IDs, lease terms+historical snapshots+rent+excess/cursor, rate history/proof, escrow deposited/paid/remitted/taxed/liquidated/held FXN and surplus. Every meaningful moved token must conserve across known destinations including legitimate fees/deductions/rewards; if not, root-cause and explicitly account. Assert merchant/accountant do not retain customer assets after operation, allowlists no arbitrary custody/proof writes, no unresolved ERC20 allowances beyond intended, other lease balances/claims remain fully backed.

### 12.4 Scenario matrix (minimum planned, not executed)

| Family | Cases to expand across final selectors and multiple state/role/amount combinations | Key acceptance |
|---|---|---|
| Deployment & wiring | All constructors, wrong/zero dependencies; exact precomputed addresses/roles, signer allowed/forbidden, gauge registration, pool metadata, actual holder role, fee splitter, stable route, verifier | Real bytecode and counterpart bindings correct; invalid config rejected without unintended change. |
| Config | Min/max collateral (10/500 bps ±1), 500/5000/2000/8000 fee endpoints, strict ordering, cap 0/50/100%, override/unset/explicit zero, refund 7000/10000 ±1, min LP, unknown gauge | Proper authorized updates, quote behavior, no existing earned liability change. |
| Quote | 0 alloc, 2/8 epochs, 1/9 rejected, wrong gauge/LP/beneficiary, inactive/shutdown, missing and true zero rate, ve global zero, independent boost 0/partial/full, max bounds, cap cross | Same quote and opening formula, exact rounded LP and FXN; no state writes. |
| Fee curve | Five intervals within segment, exact 20/85 boundaries, across one/two boundaries, tiny rounding, full capacity mean, cap normalization | Independent math exact in WAD; no endpoint pricing. |
| Capacity | Zero, underfill, exact limit, attempted above; two/three leases under+over, unaccepted, own collateral increase, unrelated sharing, negative capacity shift; all allocator modes before/after close | Per lease unused formula exact, no double selling/counting; actual full exits. |
| Lease open | Payer=beneficiary and different, exact approvals and insufficient, bounds slippage, collateral min/percentage, vault deposit mismatch, duplicate, holder grant failure | All-or-nothing reserve/deposit/receipt/grant, native state correct, no enduring M balance. |
| Native acceptance | Unaccepted, accepted, pre-existing other sharing/invalid existing holder, zero/nonzero actual stake, independent ve, deposit before/after opening | Real native accepted state, historical snapshots retained, reservation unaffected by actual deposits. |
| Rate history/proof | Actual real opening-state proof, tamper rates/gauge/chain/block/root/payload/proof, unauthorized keeper/admin, duplicate/out-of-order, future, missing vs zero, skipped active, ring eviction dependent/unblocked, multiple pools | Genuine proof only; no unsafe overwrite or dependency loss; no placeholder in production test. |
| Rent | First partial, full week, last partial/cancel, multiweek rises/falls, repeated small accrual vs one equivalent call, boundary exact, missing state and backfill | Independent formula; no double rounding/loss. |
| Top-up | Underpayment, exact, overpayment, current+future partial, >forecast, falling/rising future proof, multiple payments, zero, wrong owner, closed due exact and over | Escrow exact actual receipt; no price change; ordinary credit preserved. |
| Prepay & early | 70%, middle configured, 100%; rate-drop credits and rate-rise shrink unused, future funded and unallocated credit, zero deposit, near expiry, expiry | No duplicated refund; zero ordinary expiry haircut; verify raw exact. |
| Extension and credit | At current time and epoch boundary, max horizon, invalid overmax, nonowner, near expiry, current usage changed, previously prepaid and due, same ID, repeat | Reprice future only as design, preserve accrued rent/snapshots/reserve and actual receipt authority. |
| Excess sampling | Under/equal/over, multiple checks no elapsed, monotonic time, observed changes, boundary, checked before expiry, late check, independent own boost, sample discrepancy, prior interim taxes | Actual data only; each sampled interval charged once; no historical certainty claim. |
| Thresholds | Values just below/equal/above 85% rent and 90% excess, both, no collateral value/missing oracle, previously taxed / topup | Correct separate threshold, reason, valid forfeiture and no unauthorized close at equality. |
| Active remittance | Current partial unearned not remittable, finalized previous rent, multi-user balances, repeat no extra, wrong actor direct E, source mismatch | Exact allowed delta, reserve held, no unearned movement. |
| Collateral yield | Main FXN and extra reward claims, zero reward, wrong vault, multiple leases and shares | Protocol receiver only, principal unchanged, real vault reward claim. |
| Native close | Zero balance; unaccepted; positive no excess; actual kick; already minter approved; independently boosted; other legitimate vote ownership; failed needed update; holder failure; repeated call | Must clear permission and rented working balance, preserve legitimate boost, revert atomically when necessary. |
| Owner early collection | All close scenarios; exact unpaid deductions; positive LP and FXN, only LP, only FXN, zero, forced | Correct LP/FXN recipient, exact user principal/fee conservation, state deletion and reservation release. |
| Keeper/expiry | Before expiry no qualifying reason rejected; after expiry valid; threshold qualified; forced in-kind, remaining refund later; caller cannot collect | Stored closed record, no payout to keeper, full approved liquidation, native release before reserve. |
| Delayed collection | After 16+ epochs and rotation, topup prior closed due, duplicate/wrong owner, reserve insufficient, other lease active, surplus sufficient | No dependence on evicted historical rates, independent bounds, other lease funds safe, atomic rollback. |
| Vault principal | Deploy/config native/Convex/balanced; 60-case deposit/mint × withdraw/redeem grid with appropriate amount sizes, transfer/transferFrom, ERC20 allowance, reward claim, fee claim, allocation/rebalance, shutdown, headroom | Full exits after combinations; actual principal and receipt conservation; no trapped collateral; actual live route compatibility. |
| Actual reward/fee recipients | Existing vault/harvester fee basis and destinations where invoked, actual claimed amounts, exact collateral yield, lease receipts, splitter and both Safes, 80/20 default/owner change | Exact per-asset route and distribution, no customer proceeds; T20. |
| Monitor/workflow | Duplicate jobs, overlap, stale observation, RPC lag, restart cursor, action forbidden, proof missing, expiry, confirmed tx, revert retry, backlog, signer gas | Durable state and receipts, threshold-triggered action not manual-force-only, no repeat deductions. |
| Security/accounting | Cross-lease isolation, malicious/incorrect ids, reentrancy and callback where supported, unexpected token behavior, shortfall, permission failure, no-effect getters | Expected reverts and state rollback, real backed liabilities, preserved existing functionality. |

For each function family create multiple distinct states and role conditions, then enumerate exact actual ABI in coverage output; use multi-hundred test cases naturally from meaningful cross-products, not copy redundant assertions solely to meet count. Critical end-to-end combinations: open→accept→LP change→pay→rate update→claim rewards→remit→extend→check→rebalance→close→full vault withdrawal; with both holder and customer native paths; native/balanced/Convex routes; multiple concurrent leases with partial deductions/refunds; keeper closes then user tops up/collects after rate pruning; repeated full exits after each independently material configuration and action, from snapshots or separate fresh funding as needed. Compare all balances against independently calculated results. In every failed necessary native close, no principal release or reservation clear.

### 12.5 Functional acceptance checklist, followed by mandatory final security qualification

- [ ] All production-intended contracts concrete, compile in GitHub using pinned inputs; exact deployment and selector inventory saved.
- [ ] Required monitor/workflow, genuine rate proof and custody routes exercised against actual fork and correct counterpart ABI; no source-only claim.
- [ ] Sampled excess / taxes / both thresholds / extension / renewal / refunds fully pass independent numeric cases and real integrated transactions.
- [ ] Stable and FXN pool conversion, actual fee recipients, reserve sufficiency and multiple user liabilities prove conservation.
- [ ] All allocator paths protect reserves, preserve exits; actual fee destinations used by merchant and integrated vault interfaces qualified.
- [ ] All functions incl. inherited ABI getters and permissioned roles accounted, every balance-changing action evidence durable, full withdrawals and cross-product interactions passing. Unrun/blocked explicitly shown.
- [ ] Relevant code diffs reviewed, unnecessary changes reverted; remaining defects fixed narrowly and requalified.
- [ ] No integrated production/security claim prior to scope-correct actual evidence; separate public-chain consent/deployment operations as appropriate.

- [ ] Verify D19/DEV-11 **after** the functional gate: every applicable required security stage, exact final source identity, all Medium or higher remediated/retested/re-reviewed for regressions, living record/detection workbook/operator report and complete verified PDF delivered. Do not label the stack finally qualified before this.

## 13. Detailed selector handoff — lease source inventory

This inventory is source-declared (not final compiled ABI coverage), for current exact lease candidate. It explicitly includes autogenerated public getters; final compiler output adds inherited selectors and resolves new implementation. No selector in this table is represented as fully end-to-end proven merely because source exists.

| Contract | Selector / getter | Role / current behavior | Specific remaining verification/change |
|---|---|---|---|
| M | constructor | immutable controller, VE, LOCKER, HOLDER, ESCROW, ACCOUNTANT, FXN, explicit refundBps, default config | Circular wiring, exact roles/signatures, invalid values |
| M | config() | admin config view | Defaults, after all bound mutations |
| M | poolCapPlusOne(gauge) | cap encoding | Inherit vs zero vs max |
| M | CONTROLLER/VE/LOCKER/HOLDER/ESCROW/ACCOUNTANT/FXN | public immutable address getters | Match actual deployed code and chain |
| M | configure(Config) | controller authorized, bounds | all valid/invalid edges, unauthorized |
| M | setPoolCap(gauge,capPlusOne) | authorized | overrides/inherit and invalid >10001 |
| M | configurePool(gauge,Pool) | authorized forwards to A | pool token/coin identity, source access |
| M | reservedUnused(gauge) | A exact read | all under/over/accepted cases, scalable gas |
| M | capacity(gauge) | real gauge current full/used | capacity after collateral deposit/vault rebalance |
| M | quote(gauge,beneficiary,allocation,epochs) | public preview | error equality to open, metadata and slippage |
| M | openLease(gauge,beneficiary,allocation,epochs,maxRent,maxCollateral) | public payer transaction | actual cross-contract native/custody atomicity |
| M | pay(id,amount) | depositor exact FXN | actual receipts, no repricing, closed due |
| M | excessLP(id) | measured actual vs allocation view | active invalid/closed, equal/over |
| M | closeLease(id) | owned atomic collect or nonowner eligible finalization | H/A/native vault positive balance attention |
| M | remit(id) | accountant-authorized remittance | no user fund drain and correct destination |
| M | collect(id) | owner late collect | repeat, late after history, debt topup |
| M | required compliance relay | **not present** | narrow on-chain keeper triggering A.check, action logic |
| M | required extension/renewal route | **not present** | add minimal user-facing path |
| A | constructor | fixed merchant/verifier/locker/escrow | actual deployed address binding |
| A | MERCHANT/VERIFIER/LOCKER/ESCROW | immutable getter | actual auth and chain |
| A | pools(gauge) | metadata | kind/index/lpPool exact |
| A | leaseOf(gauge,beneficiary) | active id | zero/unallocated & cleanup |
| A | reserved(gauge) | total allocation | preservation all life paths |
| A | lastId() | unique sequence | multiple openings, reverted opening no unintended change |
| A | configurePool(gauge,Pool) | M only | privilege/validating actual ABI |
| A | recordRates(epoch,gauges,rates) | Z only | genuine proof, no overwrite, zero/missing, history |
| A | rewardRate(gauge,epoch) | one tagged rate read | ring and missing errors |
| A | rewardRates(gauge,firstEpoch,count) | bounded chronological array | 0..16, missing, >16 |
| A | quoteLease(Pricing) | compute fee/collateral/chargeable/rate/rent/end | independent arithmetic and inputs |
| A | open(customer,Pricing) | M only reserve/snapshot | identity, no duplicates, exactly once |
| A | openLease(id) | full economics only | snapshots, deletion, no receipt copy |
| A | leaseTerms(id) | narrow read | match full common terms |
| A | closedLease(id) | compact settlement read | delayed collection, absent invalid |
| A | activeLeases(gauge,offset,count) | bounded pagination data | index removal, 0 count, out-of-range |
| A | reservedUnused(gauge) | live native enumeration | no stale sample, double counting |
| A | reconcile(ids) | permissionless bounded accrual | duplicate IDs, stale rate, cross gauges, pruning |
| A | check(id) | M only, accrue then sample/threshold | missing concrete excess and M relay |
| A | closeLease(id,requester,refundBps) | M only, complete accounting and native revocation clearance | real cases and unauthorized nonowner rollback |
| A | collected(id) | M only after E final return | correct lifecycle and once deletion |
| A | assetDisposition(id) | read live receipt + approved disposition | open/closed remittance/refund/deductions |
| A | beforePayment(id,amount) | M only | actual receipt, prior accrual, closed debt boundary |
| A | _excessCharge(internal) | **abstract** | implement sampled billing, no dummy hook |
| A | extension/renewal economic operation | **missing** | add minimal required route |
| E | constructor | fixed merchant, Safe, fee splitter, FXN, controller, A | actual roles and code identities |
| E | MERCHANT/SAFE/FEE_SPLITTER/FXN/CONTROLLER/ACCOUNTANT | immutable getters | actual addresses |
| E | heldFXN() | protected aggregate | multi-lease balance conservation |
| E | bookkeeping(id) | actual only raw record | before/after deletion, exact totals |
| E | transferLeaseAssets(id,depositor,lpToken,lpAmount,fxnAmount,action) | merchant only: Receive/Remit/Return | independent A read, exact LP/FXN amounts, unauthorized cases, actual vault deposit/withdraw/fee/tax/reimbursement |
| E | claimRewards(vault,mainReward) | permissionless fixed splitter destination on registered FXN vault | actual main+extra reward claim and no principal change |

H, Z, reservation-aware allocator, and keeper production API are not fully implemented; add their actual final compiled selector rows, plus all OnlyBoost/core dependencies and inherited selectors, to final machine-readable coverage. Do not use this hand-listed table as proof of complete ABI execution.

Add actual existing fee splitter complete compiled/inherited selector inventory and code/role bindings, including owner ratio configuration, configured two Safe recipients and per-token distribution entrypoints. Do not invent ABI names: use verified actual counterpart. T20 covers all. Source discrepancy: current supplied E._remit tax routes to SAFE while new direct H04 requires FEE_SPLITTER; fix only that necessary routing and actual splitter support, not the existing working custody mechanism.

## 14. Risks/engineering discrepancies explicitly observed

These are bounded engineering notes, not an exploit audit or new restrictions.

1. Accountant abstract due to _excessCharge; latest fixture sets hook to zero. Product cannot be deployed complete until real sampled charging and deductions implemented. M.check relay absent in source. Extension and renewal absent.
2. Rate verifier immutable exclusive writer exists as interface/permission check only, not actual verified proof pipeline. A compromised/unverified configured verifier would violate product. Ensure correct authenticated source and deployed program.
3. Current _accrue performs hook before updated current observation in check. If implementing retrospective sampled convention, do not accidentally bill old sample/new sample twice or charge ordinary `reconcile` as observation without fresh sample.
4. Candidate quote only checks valuation pool kind in A.open; a quote may exist even if valuation metadata not configured. Verify parity of quote/open for all admission preflights, and stable route readiness before taking actual user commitments. No new policy gate except correct supported vault/config requirements.
5. Source's posterior valuation and role parameters depend on registered correct pool/metadata. Misconfiguration can break valuation or release; ensure exact actual counterparts, not name-based guesses. Stable asset peg assumption disclosed and quotes state-dependent.
6. Existing holder/native `kick` can revert where native policy not satisfied. No unconditional waiting gate; demonstrate actual closure conditions and rollback. User must not be told collateral exits always work before native qualified.
7. Immutable address dependency cycles require proper deployment ceremony; cannot just deploy in arbitrary order. No actual production deployment plan/addresses in reviewed archive.
8. Remittance/settlement reserve must protect all users and correctly fund any previously remitted but reimbursable FXN; existing direct transfer reserve design needs live multi-lease tests.
9. Capacity enumeration O(active leases), potential high gas; verify measured actual allocator/monitor cost and safe batching. No arbitrary limits, no aggregation shortcut.
10. OnlyBoost L-01 read-vs-entry headroom discrepancy is relevant if it affects reservation-aware admissions or exits; verify actual affected integration and repair minimally if required. Separate fee/premium proposals are not merchant changes.
11. User clarification means periodic sampled balances and consistent supervision, not evading activity during gaps. Retrospective sampling is a disclosed implementation choice; exact within-interval historical overuse cannot be asserted. Explicitly test immediately after changes, long gaps, expiry and repeated no-time checks; balance monitoring must be reliable and frequent.
12. No proof of complete integrated deployment, production full lifecycle, public authorization, or independent integrated audit; compiled concrete contracts plus limited fixture receipts only. All residual work above remains actual engineering rather than user specification omission.


# Part III — Preserved source and requirement reconciliation

## Appendix A — Preserved lease specification v7 (original text; historical requirements evidence)

**ARCHIVAL ONLY:** preserved original historical source text and evidence unchanged. All references within Appendices A/B to old Safe/fee-splitter destinations, qualification as terminal at fork testing, or earlier tentative design choices are superseded by direct H01–05 and DEV-4.4/DEV-11. They are not alternative active instructions. Browser/GitHub work and original source evidence are historical, not newly executed.

This exact v7 text is embedded to prevent loss of earlier requirements. **Sections 0–14 of this master blueprint govern current interpretation and the latest user clarification.** In particular v7 referred to historical excess duration and other "open decisions"; those labels are historical development notes: periodic monitoring is now explicitly accepted, with Cloudflare→GitHub actions. The blueprint selects disclosed engineering interpretations and separates proof/config work. v7's old status does not override later evidence or imply a question must be asked. The source wording below has not been silently edited.

---

# cyFXN Boost — Merchant, Lease and Collateral Design Specification

**Version:** v7  
**Status:** Consolidated design requirements; not a production deployment or audit certificate.  
**Supersedes:** v6; previous specifications are historical references.  
**Base:** CurveYield sdFXN OnlyBoost v4, source archive SHA-256 `1f6fc782af675389a7245400b9303415fafa82af1afe1fa4b511a8a9b9e629ad`.

This specification consolidates the recovered merchant requirements and later approved accountant, escrow, keeper and verifier decisions, including the explicit escrow simplification of December 10, 2026. Explicitly unresolved details are listed separately. Existing working vault contracts must be preserved; make only necessary integration changes.

## 1. Product and architecture

- Sell pool-specific LP capacity that a customer already deposits or intends to deposit, not unrestricted veFXN voting power.
- The same primary boost holder that provides boost to the CurveYield vaults must grant and revoke customer gauge sharing. Its merchant-facing functions are restricted to the two state-specific commands `shareBoost(gauge, beneficiary)` and `cancelBoost(gauge, beneficiary)`, not blind toggles or arbitrary execution.
- **FXNBoostShareMerchant:** public interface, commercial configuration and gauge eligibility/capacity reads, purchases, extensions, customer authentication, revocation through the holder and collection. It delegates pricing and native working-balance confirmation to the accountant. Merchant executes all lease-asset movements through escrow and obtains the exact authorized amounts from the accountant. It receives assets from the customer, forwards them to escrow and forwards returned assets to the authenticated original depositor atomically. No enduring merchant custody or duplicate lease/payment ledger.
- **FXNBoostAccountant:** sole owner of authoritative lease records, pool capacity reservations, epoch reward rates, all rent/fee calculations, collateral valuation, deposited-LP observations, excess-use charges, reimbursement, refunds, outstanding obligations, raw LP deductions and liquidation eligibility. Executes the native checkpoint/kick when needed after merchant revokes sharing. Issues exact authorized dispositions to merchant and escrow; holds no customer assets.
- **FXNBoostEscrow:** token-unit bookkeeping, native collateral vault deposits/withdrawals, collateral reward harvesting and execution of authorized asset transfers. It does not calculate fees, value collateral, decide liquidation, cancel boost, kick or perform commercial collection logic. It binds every request to the saved depositor and lease ID, independently reads the accountant-approved amounts, checks actual receipts and authorized release with simple arithmetic, and prohibits double release. Merchant handles cancellation and confirms ownership of the withdrawing caller.
- **FXNBoostVerifier:** separate proof-verification contract; authenticates keeper-supplied data and forwards only the exact proven records to the accountant. Accountant accepts reward-rate writes only from this verifier, not directly from the keeper.
- **GitHub keeper:** built after accountant and escrow; collects epoch-opening data, generates/submits proofs, monitors open leases and performs bounded compliance and expiry processing.
- Preserve existing OnlyBoost v4 vaults, strategies, factories and other working components. Add the minimum required reservation-aware allocation and holder integration. All relevant allocator modes must respect reservations, including automatic, manual-weight and locker-only paths.

## 2. Administrative configuration

| Parameter | Default | Range or rule |
|---|---:|---|
| Minimum collateral | 3 LP tokens | Admin configurable; applies to every lease in its exact pool LP token |
| Collateral percentage | 1% | 0.1%–5% of purchased LP capacity |
| Initial lease duration | Customer chooses | 2–8 epochs inclusive |
| Maximum expiry after extension | Current epoch + 7 additional epochs | Never exceed that horizon |
| Early-cancellation refund | Not specified | Owner configurable: 70%–100% of eligible unused prepaid FXN |
| Excess-use forfeiture threshold | 90% | Full deposit forfeited and boost cancelled if excess-use charges exceed this share of deposit value |
| Overdue-rent threshold | 85% | Lease may be cancelled and deposit liquidated if overdue rent exceeds this share of deposit value |
| Minimum yield fee | 20% | 5%–50% |
| Maximum yield fee | 50% | 20%–80% |
| Universal rentable capacity cap | 100% | Configurable percentage of sustainable capacity |
| Per-pool capacity cap | Inherit universal cap | Configurable override takes precedence |

Minimum yield fee must be strictly below maximum; invalid ranges or ordering revert. Do not invent a cancellation-refund default.

## 3. Purchase, deposit and custody

1. Customer chooses eligible gauge, beneficiary, purchased LP amount and duration of 2–8 epochs, including the partial current epoch.
2. Collateral is paid in the same LP token used by the gauge:

   `requiredCollateralLP = max(minimumCollateralLP, purchasedAllocationLP × collateralPercentage)`.

3. Automatically deposit collateral into the corresponding CurveYield yield-boosting vault. Escrow holds the resulting vault token. All yield earned on this collateral belongs to CurveYield Protocol; customer retains the eligible collateral principal claim.
4. Merchant calls accountant `open(customer, pricing)` with live capacity/eligibility and configuration inputs. Accountant computes fee, chargeable LP, required collateral, epoch end and initial FXN payment using its fixed rate; records the complete purchased LP reservation and immutable pre-lease observations; returns the authoritative lease ID and price. Merchant enforces user-provided maxima, forwards the combined assets to escrow, rechecks capacity after the collateral deposit and commands the holder to share boost. All operations occur in one `merchant.openLease(...)` transaction and revert together on failure. Preview `quote` uses the same accountant formula without writing a reservation.
5. Collect FXN rent for the remainder of the current epoch plus the next epoch using the current fixed reward rate. Customer may prepay any remaining lease rent.
6. Merchant requests gauge-specific boost sharing from the primary holder. Native sharing acceptance by the beneficiary may be required; acceptance/deposit timing does not reduce the purchased reservation.
7. Maintain the lease's payer/customer, beneficiary, gauge/pool type, start and expiry, purchased allocation, pricing terms, accrued liabilities, observed gauge LP balance, and payment/collateral ownership and receipts. Escrow owns actual receipt records; accountant reads them, rather than duplicating the payment ledger.

### Pre-lease beneficiary observations

Before collateral funding or any boost-sharing grant, the accountant records three durable opening observations in the lease itself. Read the beneficiary (the gauge staker), not the payer when they differ:

- `preleaseDepositTotal`: actual deposited gauge LP units at opening; separate from the changing compliance observation `deposited` and from escrow collateral.
- `preleaseWorkingBalanceRate`: stored native gauge working balance divided by that opening LP amount, scaled by 1e18 (40% = 0.4e18, fully boosted = 1e18). A zero opening deposit makes the ratio undefined; encode zero and interpret with the original deposit amount.
- `preleaseVeFXN`: the raw voting-escrow balance at opening, read from `gauge.ve().balanceOf(beneficiary)`. The user referred to veFXS; the FXN gauge's actual native voting escrow is veFXN, as verified by the deployed gauge and the escrow's symbol. This is not the adjusted or delegated veFXN balance used for native boosting.

These observations are captured once by `accountant.open` and must not be overwritten by later compliance observations, payments, or lease extensions. They are returned through the accountant `openLease(id)` read (lease data only; no implicit escrow call) and removed with the open lease after verified closure. `leaseTerms(id)` is the narrower operational read for merchant and escrow; it avoids reading every historical observation and payment record. A historical working-balance ratio may include pre-existing sharing or stale state; do not treat it as proof of independently owned power or as a fixed upper bound on later legitimate boost. The original deposit amount is needed to interpret the ratio. The accountant's closure verification must account for current deposit size, current effective voting power, current gauge conditions, and any legitimate non-merchant sharing. Revoke the merchant holder's authorization and accepted association, then verify no excess rented working balance remains. A `KickNotNeeded()` result can be consistent with an already-correct balance; never require all customers to drop to 40% or rely solely on a kick return or epoch time. Accountant now executes the necessary native update and verifies current entitlement; merchant executes holder revocation and escrow remains record-only. The native formula uses current actual LP, vote owner, combined shared balances, adjusted veFXN and global ve supply. If no excess working balance exists, do not kick. If an update is necessary, use an already-approved native minter `mint_for` (rewards go to the beneficiary), or native `kick`. No new mandatory mint approval, dust transfer or arbitrary waiting period. Native update paths require live-fork qualification; an unexpected failure reverts the atomic transaction, not a new automatic epoch-delay requirement.

### 3.1. Revised escrow bookkeeping and transfer API

- Single authoritative per-lease deposit record: depositor address, lease ID (mapping key), LP token type, corresponding vault, original LP units, aggregate received FXN units, cumulative FXN remitted, cumulative taxed LP and cumulative liquidated LP. Remaining collateral is the original amount minus transferred deductions. Do not record collateral valuations, rental fees owed, reward rates or cancellation state in escrow.
- One `transferLeaseAssets(id,depositor,lpToken,lpAmount,fxnAmount,action)` entry point handles combined inbound funding, FXN-only top-ups, authorized remittances and combined final return. Only merchant executes it. At opening/closing transfer FXN and LP together in a single transaction whenever both are due. Each transfer is recorded in an event with the same ID, depositor, LP type and raw token amounts; additional rent increases the original aggregate. Penalty/liquidation transfers are recorded against that same ID and aggregate. Event history survives deletion without maintaining unbounded transaction arrays in storage.
- One `bookkeeping(id)` read replaces separate custody and paid-FXN reads. Merchant and accountant both read this record; the accountant owns fee and liability calculations, not a duplicate receipts ledger.
- Only the recorded depositor may request collection through merchant (withdrawing caller must equal saved depositor, not simply beneficiary). Merchant reads exact accountant-approved return amounts, calls escrow with the same ID/address/token/amounts, and forwards returned LP and FXN to that depositor atomically. Escrow independently reads accountant disposition and verifies identity, settlement readiness, cumulative receipt and deduction bounds. Delete escrow record and accountant closed-lease record only after complete successful settlement; transaction rollback preserves both on failure.
- For any early refund or end-of-lease reimbursement, accountant determines final retained FXN including the earned rent and any nonrefundable cancellation portion. Escrow requires requested refund = accountant-approved refund = actual aggregate FXN received minus final retained FXN. It must never refund more than that lease actually paid or release amounts owed for its open duration. Analogous raw LP check: return = original deposited LP minus accountant-authorized cumulative taxes and liquidation. Escrow performs no conversion or liability calculation. Exact amounts must be determined by accountant after resolving unpaid obligations by payment or authorized collateral disposition.
- Escrow holds current-epoch and future prepaid FXN until the accountant authorizes release of finalized earned fees, and maintains an independently funded FXN reimbursement budget. Prior-epoch remittances are cumulative and cannot exceed actual receipts. Draft reserve implementation: aggregate remaining unremitted lease FXN is protected; actual token balance in excess of that aggregate is the dedicated refund budget, fundable by direct FXN transfer. A final reimbursement after earlier remittance may use only this surplus, never other lease balances. Accountant defines earned/remittable amounts and release timing; escrow cannot decide those amounts.
- Collateral is staked in the existing 1:1 LP receipt vault; harvest main and extra collateral yield directly to the fee splitter, not the renter. Liquidated shares are transferred in kind directly to the fee splitter on accountant authorization. For ordinary partial deposit taxes, the latest instruction names the CurveYield Safe; keep that distinct recipient unless the owner later directs both to the splitter. Draft routes earned FXN remittances to the same fee splitter; exact recipient deployment configuration must be confirmed.
- `closeLease` and later `collect` belong to merchant. Escrow uses only accountant authorization and its own actual receipts. Merchant delivers assets to the saved depositor within the same transaction. Ordinary final collateral deductions execute only on final collection, not on a prior remittance, preserving the opportunity for a closed-lease top-up; keeper-triggered full liquidation may be transferred before later owner collection.


## 4. Sustainable capacity, reservations and utilization

For a gauge with total staked LP liquidity T, provider effective veFXN V and global veFXN supply S, the fixed-state combined full-boost capacity is `C = T × V / S`. Reevaluate against current gauge depositor conditions and voting power; do not allocate the full voting-power budget independently to each beneficiary.

Paid capacity is authoritative. A customer's deposit/withdrawal does not change their reservation. Include boosted protocol vault TVL, including collateral vault deposits where applicable, and outstanding reservations. Actual over-allocation also consumes capacity. Do not double count actual shared deposits already included in the native aggregate.

For holder deposits D, native shared balance B and each active lease's allocation A_i and accepted balance b_i attributable to that holder:

`used = D + B + sum(max(A_i - b_i, 0))`.

If the beneficiary has not accepted sharing, b_i is zero. This is equivalent to accounting for the greater of reserved and accepted actual amounts per lease, plus other shared liquidity. It is not equivalent to taking the maximum of aggregate reservations and aggregate deposits. Retain expired but unclosed reservations until the required revocation and working-balance update succeed. Reserve capacity before funding/sharing and protect reservations when directing new vault liquidity.

The effective configured cap is the pool override if present, otherwise the universal cap. Pricing normalizes that configured limit to 100% utilization. For example, a 50% cap reaches the maximum fee at the configured 50% limit. Protocol boosted vault TVL counts toward utilization. The exact combined-utilization versus external-rentals-only cap enforcement interpretation remains to be finalized; the merchant v1 draft uses the former provisionally.

## 5. Chargeable allocation and FXN-only yield

Before quoting, check the customer's independent effective working veFXN balance. If positive, calculate the amount of LP it independently supports at a 2.5× multiplier in that gauge. Deduct this amount from the chargeable allocation, not from the purchased reservation or compliance limit:

`A = max(0, purchasedAllocationLP - independentlyFullyBoostableLP)`.

Let R_e be the full-boost FXN reward per second per LP for epoch e. Use FXN-only yield, not total pool APR. The incremental yield from 1× to 2.5× at the same reward baseline is:

`incrementalRate_e = R_e - R_e / 2.5 = 0.6 × R_e`.

The native full-boost rate is based on FXN issuance per second times the gauge relative weight (as a fraction), divided by gauge working supply, with consistent units and disabled-gauge/zero-supply handling. The price of rent is a fraction of incremental FXN revenue, and the payment token is FXN.

## 6. Quick–slow–quick utilization pricing

Let L and H be the configured minimum and maximum yield fee fractions, and u the utilized fraction of the configured capacity (0 to 1).

| Segment | Utilization | Portion of total fee range | Default fee |
|---|---|---|---|
| Quick | 0–20% | First 30% | 20% → 29% |
| Slow | 20–85% | Next 50% | 29% → 44% |
| Quick | 85–100% | Last 20% | 44% → 50% |

Each segment is linear at a constant slope:

- `0 <= u <= 0.20: f(u) = 1.5u`
- `0.20 < u <= 0.85: f(u) = 0.30 + (0.50 / 0.65)(u - 0.20)`
- `0.85 < u <= 1: f(u) = 0.80 + (0.20 / 0.15)(u - 0.85)`

`fee(u) = L + (H - L) × f(u)`.

Orders spanning a range of utilization pay an allocation-weighted average across the occupied range, not a single endpoint rate. For fixed capacity C and utilization moving from u0 to u1, divide the integral of fee(u) over that interval by (u1 - u0). Equivalently, average each occupied segment's endpoint rates and weight by the portion of the allocation in that segment. Default full-range average is 35.675%.

Additional payments do not reprice an existing lease. Extensions update its lease fee under current utilization conditions. How to apply the new fee to original versus extended future time segments remains to be finalized; do not silently reprice settled historical amounts.

## 7. Epoch reward-rate records and rent

**Current approved timing:** establish the rate at the beginning of each native weekly epoch (Thursday 00:00 UTC boundary), not its midpoint. The original requirement used current-time calculation for the present epoch and midpoint observations for past epochs; that sampling rule is superseded by the later explicit epoch-opening decision. Each pool has one fixed authenticated rate per epoch, shared across leases. Intra-epoch reward changes do not trigger repricing.

For future epochs, estimate using the latest established current rate; estimates are not final historical entries. The accountant must provide single-epoch and multiple-epoch array reads. A missing entry is not a zero-rate entry.

For chargeable allocation A, agreed fee fraction F, epoch rate R_e and actual billable seconds t_e:

`epochRentFXN = A × 0.6 × R_e × t_e × F`

`accruedRentFXN = sum(epochRentFXN across billable epochs)`.

Do not use hourly, daily, monthly or generic weekly averaging. A full epoch is one week; first/last partial epochs use actual included seconds. Early cancellation bills only elapsed time through the effective cancellation. Where different pricing tranches apply, use the applicable allocation and fee per tranche.

The initial payment covers only the rest of the current epoch and the next epoch, estimated using the current established rate. Longer leases may be paid in full upfront, weekly, or at collection. At additional payment and deposit collection, reconcile actual current and historical epoch charges against escrow receipts. Falling later rates create refundable overpayments or renewal credits; rising later rates create amounts due. The customer may pay differences before collecting collateral, otherwise the outstanding amount is deducted from collateral.

**Prepayment attribution (v7 implementation decision).** Accountant records nominal future rent attributed to each prepaid epoch, separate from escrow's actual receipt totals. The initial two records are the quoted remainder of the opening epoch and the full following epoch. One packed word per funded epoch holds the attributed FXN amount and the start of its remaining duration; empty epochs use no record. An amount `P` anchored at `a` in an epoch ending at `e` has unearned value `floor(P × (e − t)/(e − a))` at time `t` between `a` and `e`, with the full amount before `a` and zero at/after `e`. Reconciliation does not repeatedly round this amount. New payments first cover accrued actual rent and fund previously attributed prepayment; only newly available surplus is allocated sequentially to still-unfunded remaining epoch estimates at the latest established rate. Partial funding is spread proportionally across the remaining interval. Amounts beyond the remaining estimate remain unallocated refundable credit. Already attributed amounts are not repriced. This attribution convention is an implementation choice, not a separately approved change to the rental rate. Actual historical rent remains calculated using the proven rate for each elapsed epoch.

At voluntary early close, let `credit = max(actual receipts − actual accrued rent, 0)` and `unused = min(credit, sum of unearned attributed prepayments)`. Return `credit − unused + floor(unused × refundBps / 10000)`; ordinary rate-reconciliation credit is not subject to the early-cancellation haircut. At expiry all prepayments have elapsed and no early penalty applies. Existing forced-liquidation refund treatment is unchanged. Delete completed epoch entries during accrual and all remaining entries on closure. No escrow or merchant receipt duplication, no new external write selector. Extensions and renewal are not implemented by this increment.

## 8. Compact accountant storage and lease lifecycle

- Retain a bounded, packed circular history of 16 epochs per pool (agreed design), with epoch tags and explicit missing-versus-zero semantics. Proposed two rate records per 32-byte slot; bytecode, gas and actual storage layout must be measured.
- Never overwrite an established rate. Before recycling an old slot, reconcile and carry forward any debt still dependent on it; no outstanding liability may be lost to pruning.
- Accountant tracks open leases, dates, purchased/reserved capacity, pool type, observed actual gauge LP, snapshots and obligations. Escrow exclusively tracks actual received and remitted FXN, deposited LP, LP/vault token identity and transferred deductions/liquidations. Lease ID and depositor address are deliberately common keys. No payment receipt copies in accountant and no rate/valuation/liability copies in escrow. `openLease` and `leaseTerms` read accountant state only; `bookkeeping` reads escrow state only; `assetDisposition` calculates from accountant obligations and live receipts. A packed depositor/fee slot is not saved by deleting the depositor field; measure any further consolidation using comparable lifecycle gas, not source length.
- Close-expired/forced and owner-close use the same accountant `closeLease` finalization. Reconcile final charges, verify merchant revocation and native entitlement, release reservation and remove open lease. The closed record stores only customer/reason, final rent obligation, unpaid excess and, if needed, closing collateral valuation. Derive due/credit and raw-token disposition from this record and the live escrow receipt; do not store a duplicate receipt ledger. Ordinary debt deductions use the closing valuation (provisional decision); owner may pay outstanding rent before later collection. Owner-initiated closure consumes this record immediately in the same transaction; keeper-triggered closure retains it for later owner collection.
- Collection may occur long after expiry without needing the old epoch records. After successful complete escrow settlement, delete the closed-lease record. No early deletion or duplicate claim.

## 9. Excess-use monitoring and liquidation

Provide a function to inspect any customer's active gauge LP balance. If it exceeds purchased allotment, charge the excess at the current applicable rental rate and deduct from collateral. Accountant performs accounting/compliance and may order merchant cancellation and liquidation. Repeated checks must not double-charge the same obligation.

If excess-use charges exceed 90% of the customer's deposit value, claim the entire deposit and cancel boost. Independently, if overdue rent exceeds 85% of deposit value, the lease may be cancelled and the deposit liquidated. These are separate thresholds.

**Liquidation is in kind:** forfeited vault shares transfer directly to the designated fee splitter contract (latest explicit direction); no forced token sale or DEX swap is required. Partial deposit taxes go to the CurveYield Safe unless the owner specifies otherwise. For partial deductions, return remaining eligible principal after satisfying applicable obligations; collateral yield remains protocol property. The exact duration and measurement of excess-use between observations, prior deduction treatment and partial deduction rounding need implementation definition.

## 10. Collateral valuation

All valuation belongs exclusively to the FXN boost accountant. Use the specified simple valuation methods:

- Stablecoin-only pools: LP virtual price multiplied by USD 1, assuming underlying dollar parity.
- Other eligible pools containing FXN: read the single-coin FXN withdrawal quote for one LP token; no actual withdrawal is required. This provides a direct LP-to-FXN conversion.
- FXN/USD: read the existing OmniSwapper `price_oracle` function when converting stable LP value to FXN.

The accountant binds the deployed Ethereum CurveYieldOmniRouter (`0xA4a533025feF8d3446e7cB8A434824e1EE865b00`) `price_oracle(address,address)` using FXN as input and USDC as the USD-parity output. The router returns whole output tokens per whole input token, scaled by 1e18 regardless of USDC's 6 decimals. The route must be configured before stable collateral valuation can operate; live reads on December 10, 2026 confirmed the FXN→USDC route is absent and the oracle call reverts. Do not configure a route or substitute another oracle without authorization.

`Pool.kind` selects the verified native ABI: 1 = stablecoin LP `get_virtual_price()`; 2 = FXN-containing LP `calc_withdraw_one_coin(uint256,int128)`; 3 = FXN-containing crypto LP `calc_withdraw_one_coin(uint256,uint256)`. Kind 3 does not introduce a new economic category: it selects the different native selector. `lpPool` is the actual Curve pool, which can differ from the staked LP token (ETH/FXN is one example). Register the verified FXN coin index and exact pool/LP relationship; the implemented conversion assumes 18-decimal LP and FXN units. No automatic selector probing or fallback. The quote is for one whole LP, multiplied by the remaining raw LP principal. Use exact deployed pool and oracle ABI, coin indices and decimal normalization; do not invent a selector or address. Value the eligible principal separately from protocol-owned yield. A stablecoin depeg may invalidate the parity assumption; single-coin withdrawal quotes depend on pool state. Valuation determines thresholds and deductions, not a requirement to sell assets.

## 11. Cancellation, extensions, refunds and collection

Customer may cancel at any time. Reconcile actual elapsed epoch charges and other obligations. Refund eligible remaining collateral and the configured 70%–100% of unused prepaid rent proportional to remaining eligible duration. Distinguish ordinary reward-rate overpayment credits from early-cancellation refunds to avoid returning the same FXN twice.

**Atomic owner close:** merchant `closeLease(id)` reads the accountant's lease terms and authenticates the actual caller as depositor for immediate collection. Merchant commands holder to revoke sharing on that gauge. Accountant `closeLease(id, requester, refundBps)` reconciles fees, verifies nonowner authority where applicable (expiry or liquidation criterion), confirms revoked association and current working balance, performs a native update only if needed, determines retained fees, refunds and collateral obligations, removes the open reservation and returns the exact `AssetDisposition` plus the escrow receipt already read in the calculation. Merchant forwards the disposition to escrow using `transferLeaseAssets`, escrow independently reads the accountant's authorization and checks its own receipt totals/owner, returns FXN and LP to merchant, merchant transfers them to depositor, and accountant deletes the closed record. Escrow deletes its receipt only upon final asset release. All actions are atomic. A failure leaves the entire transaction unchanged. There is no mandatory `cancellationAfter` timestamp or separate `confirmCancellation` gate.

Keeper/expiry callers may use the same finalization but may not collect for the owner. A qualifying full liquidation is sent in kind to the fee splitter; a remaining refund/claim may be collected later by the recorded owner through `collect`. No owner is forced to wait for an epoch boundary merely because a kick is unnecessary. Do not assert every native update succeeds until the exact positive-deposit scenarios are qualified. The source currently uses the minter path only with an existing beneficiary approval; otherwise it calls kick when the live balance is above the non-rented entitlement. A reverted indispensable update rolls back the transaction. The previous failed-kick epoch-delay design is superseded by the atomic flow.

Finalization calculates ordinary expiry credits and debt from actual receipts, and ordinary LP deductions using accountant-only valuation, rounding up to whole raw LP units. At 100% early refund, all eligible overpayment is refundable. For a lower early-refund setting, the implemented attribution and cap in section 7 distinguish unused future rent from ordinary rate credits. Forced liquidation provisionally applies the specified collateral forfeiture without an extra voluntary early-close penalty. The native pool/oracle binding is implemented; stable valuation requires a configured FXN→USDC oracle route. Excess duration measurement and interim excess-tax/credit policy remain unimplemented in the accountant; do not claim production qualification.

Customer may extend at any time, subject to current epoch + seven additional epochs maximum. Reprice the extension under current utilization; additional payments alone do not change the fee. Reimbursement may be paid at collateral collection or credited toward renewal. On an outstanding balance, allow payment of the difference or deduction from eligible collateral before the remainder is returned.

## 12. Keeper and proof pipeline

Historical gauge working supply is not exposed by the inspected native gauge as a contract-readable historical array. Historical relative weights can be read, but current working supply cannot establish historical full-boost reward rates. Ordinary on-chain calls cannot retroactively read arbitrary historical Ethereum state.

Use a GitHub workflow keeper after accountant and escrow development. At epoch opening, collect actual source data for each eligible gauge from the canonical Ethereum state; generate proof(s) and send the encoded batch plus proof to the verifier. The verifier must validate and forward the exact authenticated records to the accountant. The accountant must only accept proven data from the verifier. A proof of correct arithmetic alone is insufficient: it must authenticate actual source state, the epoch-opening block, gauge identity, chain, rate inputs and output payload. Select the actual proof system, canonical state-root anchoring and handling of missing epochs before claiming cryptographic verification. No direct keeper/admin rate-writing bypass.

The keeper also periodically queries/checks open leases, reconciles accrued obligations, detects excess use, initiates qualifying cancellation/liquidation through authorized functions, and closes expired leases. Use bounded batches. Keep lease and rate history on-chain; off-chain files are transport/evidence, not a substitute for authoritative contract records.

## 13. Open decisions and verification checklist

- [ ] Finalize combined versus external-only cap semantics, including treatment of collateral added during the same purchase.
- [ ] Define excess-use duration, sampling and nonduplicated charging; periodic balance reads do not prove continuous excess use.
- [ ] Finalize extension repricing tranches, refund accounting, renewal credit and the initial owner-configured cancellation refund value.
- [ ] Qualify exact holder commands and atomic close against native positive-LP cases: already-correct balance, successful kick, existing approved minter, independent veFXN, legitimate other sharing, and rollback on a genuinely unavailable update. Pre-lease snapshots remain historical reference rather than fixed cap. No epoch-delay gate. Confirm forced-cancellation economics and all end-to-end transfers.
- [ ] Qualify the bound collateral/oracle ABI and units on all eligible pools (including configuring the FXN→USDC route before stable-pool use); qualify the implemented prepayment attribution and implement excess-duration measurement, interim excess-tax/credit policy, renewal/extension. Ordinary final dispositions, top-up validation, prior completed-epoch FXN remittance and atomic wiring are authored but unqualified. Verify fee splitter and Safe deployment inputs.
- [ ] Specify proof system, authenticated historical state/epoch-opening block rule, finality and missed-epoch recovery. Confirm proof and rate-write paths in execution.
- [ ] Integrate reservations into all relevant existing allocator paths without rewriting unrelated working code; assess gas scalability.
- [ ] Finish remaining accountant policies, then verifier, holder/allocator and keeper; compile and qualify complete suite. Compare lifecycle gas for retained common keys versus external reads, and full versus narrow state reads, without duplicating payment or obligation ledgers. No production qualification claimed by this specification.

## 14. Historical pricing proposal (superseded)

The original flat-dollar discussion proposed default minimum $0.30 and maximum $1.40 (after rejecting $2.00 as too high), configurable low end $0.10–$2.00 and high end $0.50–$5.00, with low strictly below high. These dollar figures are **not active requirements**; the user replaced flat amounts with configurable incremental-yield fee percentages. The quick–slow–quick shape (20%/65%/15% utilization consuming 30%/50%/20% of the price range) survives unchanged.

## 15. Source and preservation references

- [Original lease specification v1](https://github.com/curveyield3/Smart-Contracts/blob/8fe49d8509545902b0d22d9021629a4c30d3232a/cyFXN%20Boost/cyFXN_Boost_Lease_Specification_v1.md).
- [OnlyBoost v4 admitted source archive](https://github.com/curveyield3/Audit-Controller/blob/5209178df35fa6194e927a5dd66bb74705c8caf9/campaigns/CurveYield_sdFXN_OnlyBoost_Phase0_v4.zip).
- [Pinned SharedLiquidityGauge](https://github.com/AladdinDAO/aladdin-v3-contracts/blob/981f766c01a2b7aee01d912020a23b21cb658200/contracts/voting-escrow/gauges/liquidity/SharedLiquidityGauge.sol).
- [Pinned LiquidityGauge](https://github.com/AladdinDAO/aladdin-v3-contracts/blob/981f766c01a2b7aee01d912020a23b21cb658200/contracts/voting-escrow/gauges/liquidity/LiquidityGauge.sol).
- Local development record: FXN_Boost_Share_Design_Checklist_v10.md, prepaid-rent attribution increment. These are incomplete development increments, not qualified implementations.

This document records requirements. The companion integration increment changes only the three boost leasing contracts and corresponding interface handoffs, not the underlying OnlyBoost vault system or chain configuration. See checklist v10 for implementation and evidence status.

---

## Appendix B — Detailed original increment status and verification evidence (historical status)

The following preserved companion evidence documents are from the exact v4 lease archive; refer to their own dated scope and the current interpretation above. Raw JSON and original evidence ZIPs are bundled in the linked integration archive. Never promote synthetic fixtures, test-only subclasses, read-only oracle observations or component microbenchmarks to completed integrated functionality.


---

# FXN Boost Share — design checklist v10

**Scope:** Replace the accountant's abstract unused-prepayment hook with bounded per-epoch economic attribution. Prior checklist v9 is archived; all unchanged requirements remain applicable. Existing merchant, escrow, native interfaces, rate history, fee curve and valuation code are preserved. This is an undeployed development increment, not a production qualification.

| Requirement | Implementation |
|---|---|
| Initial current + next epoch prepay | Opening records the exact existing quoted two amounts, without another oracle read or duplicated actual receipt ledger. |
| Time-proportional unused amount | A packed uint192 amount and uint64 anchor per funded epoch. Compute directly from anchor; no repeated rounding during keeper accrual. |
| Top-ups without repricing | Reconcile actual elapsed rent first. Use actual escrow receipts and allocate newly available surplus to remaining forecast epochs in chronological order. Partial prepayment is proportional to the remaining epoch. Existing nominal amounts are not repriced. |
| Rate-credit preservation | Early cancellation haircut applies only to min(actual surplus, unearned nominal prepayment). Unattributed surplus and elapsed-period rate credits remain fully refundable. Actual elapsed rent is paid first. |
| Actual receipt authority | Escrow still exclusively owns receipts; new schedule tracks future economic attribution, not another receipt total. Merchant/escrow API and source unchanged. |
| Bounded cleanup | Completed buckets deleted at reconciliation; remaining buckets deleted during close. No extra persistent settlement fields, no new external selector. New mapping appended after existing state. |
| Other economic rules | Existing expiry/forced cancellation, rent formula and custody flow preserved. No assumption that sampled LP balances prove continuous historical excess. |

## Decisions not separately specified

Partial top-ups are proportionally attributed over each funded remaining epoch; excess above estimated rent remains unallocated credit. Latest established rate is used for estimates even at an epoch boundary before the next rate is recorded. Actual rent still requires established proof rates. These choices are provisional implementation details recorded in specification v7. No new refund default. No public transactions.

## Outstanding

Excess-duration measurement and interim tax/credit reconciliation remain unresolved, so the accountant is still abstract. Current balance reads alone cannot establish elapsed excess duration; no new historical charging assumption was made. Extensions, renewal, stable oracle route configuration, holder/allocator/verifier/keeper, and full lease lifecycle qualification remain. Compile and test this exact increment with the existing bounded fork runner; test fixtures must not be represented as production qualification.

---

# FXN boost lease integration — compilation and gas evidence v1

**Status:** GitHub run completed successfully; compiler checks and isolated storage/read microbenchmark passed. **Not a production deployment, full lease lifecycle qualification, or native gauge cancellation execution proof.**

- Candidate source: [864e40c7a2b1829f14f64f1d0caf139d50cb56f0](https://github.com/curveyield3/Smart-Contracts/commit/864e40c7a2b1829f14f64f1d0caf139d50cb56f0).
- Baseline: [4f7372b177f0589573230e05b16a053a95c88e5a](https://github.com/curveyield3/Smart-Contracts/commit/4f7372b177f0589573230e05b16a053a95c88e5a).
- Existing [sdFXN interactive fork workflow run 48518941814](https://github.com/curveyield3/Contract-Automation/actions/runs/48518941814), execution commit `beeff42ce437ba9dd9fb34e761300ef66c6eb58a`, job `149056285166`, artifact `16390909208`. Normal interactive/tunnel steps skipped; local fork stopped successfully. The completed bounded run was monitored through terminal success; it finished in less than ten minutes.
- Artifact ZIP SHA-256 `d0b309f1f475634f58b6c84994c08b310d3b781e07a993bd6240f1e555ee5f0b`. Downloaded and verified. `FXN_Boost_Lease_Gas_Results_v1.json` retains the raw artifact JSON content with a terminal newline if needed; original ZIP is unchanged.
- Fork: Ethereum chain 1, block 26,599,018, hash `0x09dddef8819d811c13bcfafd58cc5e764847eefbb78b3f4994b5a6f2c56ab4f6`; isolated localhost Anvil chain 31337; upstream and local block hashes matched. Only ephemeral benchmark fixtures deployed, no public transaction, no private key access.
- Solc `0.8.28+commit.7893614a`, optimizer enabled/200, Cancun, viaIR false. Reuse retained v3 Standard JSON base whose exact SHA-256 is `1e4a57eb9bdf13b724423cead1aa331c08f7477fda47de8d3929a930c729c0c7`; v4 repackaging provenance establishes all 55 Solidity sources preserved byte-for-byte (import path remappings differ). Both revisions' exact three contract hashes checked before compile. Test-only compile probe supplies unresolved abstract hooks to force codegen, not deployed or used for economic testing. Zero compiler errors in both revisions.

## Actual mined gas receipts — packed owner and fee versus fee-only plus external owner read

The two fixtures have equivalent externally observed behavior and identical receipt bookkeeping, nonzero owner/fee, and event assertions. The first stores depositor and uint64 fee in the same slot; the second stores fee alone and reads depositor from the separate receipt contract. Both create and clear their own records. These are controlled component-level fixtures with no real tokens, proof rates or vault actions. The gas values include transaction overhead and applicable refunds, not actual full production open/close transaction gas. Warm means the receipt contract was accessed earlier in the same transaction; combined receipt mode reuses a depositor returned by that same call.

| Operation | Packed key gas | External read gas | Remote minus packed |
|---|---:|---:|---:|
| Open record | 92,023 | 91,833 | -190 |
| Identity check, cold escrow | 25,536 | 30,931 | +5,395 |
| Identity check, escrow already warm | 30,878 | 33,791 | +2,913 |
| Already reading combined receipt | 33,153 | 33,074 | -79 |
| Close and delete record | 31,993 | 32,640 | +647 |

| Example lifecycle (one open, four checks, one close) | Packed | Remote | Remote minus packed |
|---|---:|---:|---:|
| Four cold identity checks | 226,160 | 248,197 | +22,037 |
| Four warm separate identity checks | 247,528 | 259,637 | +12,109 |
| Four combined receipt checks | 256,628 | 256,769 | +141 |

**Decision:** Retain the explicit common depositor key in both accountant and escrow. Compiler storage layout confirms `Terms.customer` at slot 2 offset 0 and `Terms.fee` at slot 2 offset 20; removing customer alone does not remove that storage slot. The fixture finds a slightly cheaper opening for the remote variant, but higher cost on separate identity checks and closure. Reuse a combined receipt already present in transaction memory when appropriate; no new caches or duplicate economic or payment storage. This benchmark supports the key decision, not a production-gas forecast. Reevaluate additional caches only on qualified integrated lifecycle data.

## Measured compiled bytes

| Contract | Baseline runtime | Candidate runtime | Candidate creation | Change |
|---|---:|---:|---:|---:|
| FXNBoostEscrow | 8,868 | 8,653 | 9,242 | −215 runtime bytes (−2.42%) |
| FXNBoostShareMerchant | Abstract, no runtime | 13,566 | 15,019 | Not comparable |
| FXNBoostAccountant | Abstract, no runtime | Abstract, no runtime | Abstract | Not comparable |

No aggregate deployable suite footprint can be claimed because accountant policies and holder/allocator/verifier integrations are incomplete.

## Remaining dependencies and decisions

- Bind exact pool and OmniSwapper valuation interfaces and units; implement excess-duration measurement, unused-prepayment/ordinary-credit attribution and interim collateral-tax reconciliation. The final accountant remains abstract. This is not a full production implementation.
- Qualify positive-deposit native cancellation scenarios, including existing independently entitled boost, an already-correct working balance, and valid native updates. Existing minter approval is optional, not a new lease prerequisite. A needed update failure reverts the atomic transaction; no unconditional epoch waiting gate.
- Close-time collateral value is frozen for later ordinary collection; upward raw LP rounding; no extra voluntary penalty in forced liquidation. These provisional economic decisions are recorded in specification v5 and checklist v8.
- Current exact scope is compiler/source consistency and controlled gas evidence. Full open/close custody, holder and native-gauge transactions remain unqualified; no claim that the actual complete lease suite passed a live fork test.

---

# FXN boost lease collateral valuation — evidence v1

**Status:** Exact candidate compiled; native FXN pool valuation assertions passed; stable collateral valuation blocked by unconfigured production oracle route. Not complete accountant or full lease qualification.

- Source [f2031ef25931588c691a369991b335478a25689e](https://github.com/curveyield3/Smart-Contracts/commit/f2031ef25931588c691a369991b335478a25689e), baseline `864e40c7a2b1829f14f64f1d0caf139d50cb56f0`. Candidate accountant SHA-256 `9d4da141e8be6403e3fd962b3cdc5a4e113745707ae22b8702c6036e3f1fd126`. Merchant and escrow source hashes unchanged.
- Existing [sdFXN fork workflow run 48522287031](https://github.com/curveyield3/Contract-Automation/actions/runs/48522287031), execution commit `551ac9e97f5503ea971cc69db8e3984135284b1c`, job `149067863161`, artifact `16391837205`. Terminal success observed; completed within ten minutes, not a ten-minute observation interval. Only existing runner changed; workflow YAML and normal interactive branch unchanged. Local fork terminated, tunnel and interactive wait skipped.
- Downloaded ZIP SHA-256 `4ce7eb1b2ec84cb3378ac5e1f41c3f6e7ad030c19de3caa92355a4add8d8934a`; raw JSON retained in `FXN_Boost_Lease_Valuation_Results_v1.json` (terminal newline added). Ethereum source block 26,599,114, hash `0xc3b6d54b31a20fba03920786d89e5927dff073dcebfcb72f60a23c630d505a52`, matched isolated Anvil chain 31337 block hash. No public-chain transactions or oracle configuration changes.
- Solidity 0.8.28, optimizer 200, Cancun, viaIR false. Exact retained Standard JSON base and candidate/baseline hashes checked. Both revisions compiled with zero errors. Accountant remains abstract; a test-only subclass supplies the two unresolved policy hooks and exposes the actual inherited valuation function. Only native valuation and configuration reads are tested in this subclass, not customer economics, custody, or proof acceptance.

## Native valuation checks

| Pool | One-LP FXN quote (raw wei) or virtual price | Result |
|---|---:|---|
| FXN/sdFXN | 988752015003886242 FXN wei | PASS |
| FXN/cvxFXN | 1010296932762208470 FXN wei | PASS |
| ETH/FXN | 23939362595330761269 FXN wei | PASS |
| GHO/fxUSD | 1016313521239725489 USD WAD | BLOCKED_ROUTE_CONFIGURATION |
| USDC/fxUSD | 1019027071370423098 USD WAD | BLOCKED_ROUTE_CONFIGURATION |

All three FXN cases independently compared the accountant return against the actual pool quote scaled by 1, 3 and 0.125 LP: nine positive-principal comparisons passed exactly. All five zero-principal checks passed. Gauge staking asset, 18-decimal LP, pool identity and FXN coin index were checked for applicable cases. For the two stable pools, `routeLength(FXN,USDC)==0`; actual accountant calls reverted with native router selector `0x6b688b0a`. This is evidence of the missing configuration, not successful stable valuation. The test makes no production oracle writes or fabricated price substitutions. The prior controlled packed-key gas microbenchmark reproduced its original results.

## Scope and remaining work

Only the accountant's valuation implementation changed. The full original 60-entry OnlyBoost v4 manifest and ZIP SHA-256 were reverified; merchant and escrow source remain exact. Merchant compiled runtime remains 13,566 bytes; escrow remains 8,653 bytes; accountant has no final deployable runtime measurement while abstract. The fixture's successful tests do not qualify an actual accountant deployment. The remaining original policies for unused-prepayment attribution, excess-duration charging, interim taxes, extensions/renewal, proof verification, holder/allocator, and complete native open/close lifecycle are outstanding. Stable valuation requires authorized OmniRouter route configuration and successful requalification. USDC as the dollar-parity oracle denomination is the integration choice; no alternative oracle has been substituted.

---

# FXN boost lease — prepayment attribution evidence v1

**Status:** exact candidate compiled; all five accounting scenarios passed on isolated Anvil. Not production lifecycle qualification.

- Source revision: [6ffc2e411f4430a028b4fe51680471a6d338e76f](https://github.com/curveyield3/Smart-Contracts/commit/6ffc2e411f4430a028b4fe51680471a6d338e76f).
- Baseline: `f2031ef25931588c691a369991b335478a25689e`; same pinned dependencies, Solidity 0.8.28, optimizer 200, Cancun, viaIR false. Exact source SHA-256 values checked in the runner. Both compile with zero errors. Merchant runtime 13,566 bytes, escrow 8,653 bytes, unchanged. Accountant remains abstract; no production runtime size claim.
- Existing GitHub workflow [run 48525246840](https://github.com/curveyield3/Contract-Automation/actions/runs/48525246840), runner revision `bd0fbd0e6ccf5b3cf3499b2a8d4692df1ee6f8d3`, job `149078154290`, artifact `16395345425`. Completed successfully in less than ten minutes, monitored through completion. No public RPC tunnel or production transaction.
- Fork block 26,599,198, hash `0x115e0ab0a794b518f815dba91b4a11c82c9bd3408c187cbb8e93900ac6571ba6`; local chain 31337, verified against chain 1. Actual gauge/pool read-only calls, synthetic receipts and epoch rates, test subclass overrides unresolved excess hook with zero. These assertions do not prove custody, native boost cancellation, ZK or excess charging.
- Original ZIP SHA-256 `0673b807217aaa4688d191893ce0aeda619a1dbfeb429d9b0ccbf30cadf2880c` verified. Companion results JSON retains artifact bytes plus terminal newline.

## Scenario results (FXN, not gas)

| Scenario | Paid | Actual rent | Unused prepay | Ordinary credit | Refund | Result |
|---|---:|---:|---:|---:|---:|---|
| rate-drop-70 | 16.146825 | 10.091265 | 4.03704 | 2.01852 | 4.844448 | PASS |
| rate-rise-70 | 16.146825 | 14.128305 | 2.01852 | 0 | 1.412964 | PASS |
| future-topup-70 | 18.165345 | 10.091265 | 6.05556 | 2.01852 | 6.257412 | PASS |
| rate-drop-100 | 16.146825 | 10.091265 | 4.03704 | 2.01852 | 6.05556 | PASS |
| ordinary-expiry | 16.146825 | 12.109785 | 0 | 4.03704 | 4.03704 | PASS |

Each refund matched independently calculated expected values exactly. The tests check initial attribution, a future top-up, elapsed rent, time-proportional unused rent, the cancellation haircut, ordinary credit, reservation deletion and prepayment cleanup. Existing native valuation checks passed for the three FXN pools; stable pools remain blocked by the unconfigured FXN→USDC route. Existing gas fixture regression also passed. No full lifecycle gas extrapolation.

**Remaining:** Excess-use duration and interim taxation/credit reconciliation are not implemented; the abstract hook is deliberately not replaced with a guessed continuous-balance assumption. Extension repricing and renewal remain unresolved. The attribution convention (chronological new funding, proportional partial epoch amounts, excess beyond estimated remaining rent left as unallocated credit) is a provisional implementation decision recorded in specification v7. Full suite qualification remains required.

---

## Appendix C — Scope-separated product directions preserved from v1

The following eight original v1 requirement IDs are retained to avoid losing prior user specifications. BIZ-01–07 relate to product/frontend, partner policy, commercial projections and rollout; they are **not** instructions to implement new commercial systems in the FXN merchant suite. BIZ-08 remains a binding evidence-integrity requirement. The separate Stake DAO staking/BoostHub candidate's fee, Merkl/EUD, cutoff, bounty and proof logic is not this merchant. Do not import it. The full prior v1 attached blueprint preserves that separate candidate documentation; it is not repeated here.

| ID | Required observable behavior | Current code path / owner | State in v1 |
|---|---|---|---|
| BIZ-01 | Owned frontend, rent first then higher-yield vault growth | Product | REQ implementation rollout TODO |
| BIZ-02 | AladdinDAO free listing first, revenue share if needed; Convex pool-specific leases | Partnerships | REQ outreach/commitment not established |
| BIZ-03 | Public proposal/channel visibility funnel even without partner deal | Partnerships | REQ |
| BIZ-04 | 20–30% same-LP net FXN premium, capture residual spillover | Vault economics | PARTIAL cap/fee config discrepancy |
| BIZ-05 | 80/20 Stake DAO/CurveYield collected vault fee split | Payout | TODO actual designated receiver |
| BIZ-06 | Capped ≤30-day pilot, governance retained, no automatic renewal; full exit and actual reporting | Partner pilot | CONFIG/TODO |
| BIZ-07 | Scenario projection math transparent, top three gauge middle estimates, no false projections | Revenue v11/Proposal v6 | DOC; verify assumptions |
| BIZ-08 | No claim full audited built tested stack until correct integrated scope qualified | All | REQ evidence integrity |

### Earlier product directions (context only, not a development task)

The original v1 retains full product/pilot/forecast material; the above IDs preserve prior product direction. Do not import the separate 20–30% like-for-like vault net FXN target into merchant accounting. The earlier partner-vault fee policy remains separately recorded; however the latest direct user clarification independently establishes the **same 80% Stake DAO Safe / 20% CurveYield Safe default, owner-configurable ratio for all merchant protocol proceeds** (DEV-4.4), including rent, taxes, liquidations and collateral rewards. No unrequested frontend, business outreach, projection or partner deployment work. The separately proposed pilot was capped, boost-only, no longer than 30 days, retained governance rights and native week-aligned expiry, no automatic renewal; not evidence of authorized actual delegation. Reuse actual shared holder interfaces and report actual custody and rights, but do not let pilot terms alter individual 2–8 epoch lease rules.

## Appendix D — Conversation reconciliation and explicit engineering choices

Prior user instructions were recovered from the FXN Boost lease design discussion (December 10, 2026, 06:00, 07:16, 07:31, 07:42, 08:45, 09:21, 09:37 UTC) and from the direct user messages in this conversation through the latest request. The original design notes explicitly call for checking a customer's active gauge balance, charging over-allotment at current rate from deposit, full forfeiture when >90%, independent overdue threshold >85%, 2–8 epochs, current+next upfront, fixed per-epoch rate, repayment or collateral deduction, refund/credit, extension fee update and pay-only no update. Subsequent architecture messages establish beginning-of-epoch rates, separate verifier, GitHub keeper, accountant ownership, simplified custody escrow, atomic open/close. The current conversation expressly resolves practical excess monitoring: between-check changes cannot be captured by ordinary checking, consistent keeper oversight best remedy, persistent Cloudflare monitor linked to GitHub workflow performing on-chain actions at trigger. The current blueprint integrates these latest directions without creating an extra proof requirement for compliance observations.

| Choice | Source / interpretation | What is required now |
|---|---|---|
| Poll/sample actual active LP | Latest explicit user direction, do not reconstruct every intervening change | Implement & qualify consistent keeper observation. |
| Examine new observed excess over elapsed previously unchecked interval | Blueprint convention, not user-specified exact temporal attribution; current rate per crossed epoch, immutable obligation cursor; limitations disclosed | Implement with exact rounding, edge/expiry handling and repeated-check safety. No claim of real history. |
| Combined utilized cap incl. own vault and all leases | Recovered requirements explicitly say vault TVL included in utilization, cap denominator; source uses combined cap | Keep existing combined approach and post-collateral admission check, no second cap mechanism. |
| Extension fee on unelapsed term | Recovered user said extension updates the rate based on current usage, second payment does not. Interpret update prospectively without repricing earned charges | Finish extension and renewal; no new user questionnaire. |
| Early refund owner config 70–100% | Explicit user range, no initial default | Supply valid deployment config; no missing specification. |
| Early unused prepaid attribution | Previously implemented chronological and proportionate buckets from v7/v10, provisional implementation convention; exact fixture tests | Preserve, qualify actual custody and integration. |
| Forced no voluntary extra haircut; closing valuation; ceil raw LP | Existing candidate choices declared in v7; no contradiction established | Preserve, validate real actual edge cases and prior deduction reconciliation. |
| USDC oracle denomination | Existing verified selector/units and route absent; integration choice | Authorized actual route configuration and requalify. |
| Proof mechanism and signer/monitor implementation | User defined trusted result and proof exclusivity, not specific tooling or account | Engineer select proven verifier; user sets up monitor; securely configure actual execution. |
| Native cancellation update | Latest design not forced delay; current entitlement not historical fixed cap | Qualify exact production conditions, no blanket guarantee. |
| Interim excess deduction and cumulative 90% test | Original user requests partial collateral deductions and full forfeiture when excessive; concrete sequencing and accounting across prior deductions not fully prescribed | DEV-3 explicitly selects cumulative original-principal LP-equivalent threshold, floor interim with residual and ceil final; no duplicated liability or silent change to user percentages. |

**Conclusion:** The product-level specifications needed to continue are present. This is an engineering blueprint, not a request for more general user specifications. The details not independently set by the user are narrow implementation conventions or concrete deployment settings listed above. Completion rests on implementing the missing functions and integrations, verifying existing configuration and genuinely qualifying the entire stack, not repetitive requests for requirements.


### D.1 Review boundaries and supersessions

Cross-checked the exact user-supplied v1 blueprint against its canonical library revision, the exact three-contract v4 supplied archive, main Git file blobs, v7 full spec, v10 checklist, earlier v1/v2/v3/v4 design checklists and specification v2, plus the retrieved original pinned specification v1 and recoverable prior conversation. Earliest recovered relevant conversation excerpts from December 10, 2026, 06:00 UTC; current conversation direct messages through December 17 US Pacific. Earlier assistant descriptions and older code are evidence, not an instruction override. A complete raw transcript beyond available messages/recovered excerpts was not accessible; there is no claim that unseen text has been inspected. No unresolved user-level product specification emerged from accessible sources; technical interpretations and concrete config inputs are disclosed.

| Original conversation requirement / change | Retained normative implementation |
|---|---|
| 06:00–06:06: pool-specific boost leases and actual Stake DAO/primary holder capability | DEV-1, DEV-4; ARCH/CAP/ELIG; D09/T17. |
| 06:48: paid full reserve stays through actual qualified cancellation, not actual deposited LP | DEV-2, DEV-4; CAP-03–07; D10/T05. |
| 07:05: in-kind liquidation, no compelled swap | DEV-3/4; EX-07; latest H04–05: all proceeds to splitter, configurable default 80/20 to Stake DAO/CurveYield Safes. |
| 07:14: stable parity via native virtualPrice and existing OmniRouter, other FXN pools native one-coin quote; accountant owns per-pool packed rates/history | DEV-2/4/5; COLL-04–07 and EPOCH-01–08. |
| 07:16: fixed epoch-opening rates, not midpoint or late current quote | DEV-2/5; EPOCH-01–08. |
| 07:31: expiry saves closed settlement until actual collection; custody remains escrow; merchant forwards rightful assets; separate ZK verifier approves keeper file before A records | DEV-4/5; CLOSE-09–13, ARCH-07, KEEP-04. |
| 07:42: distinct excess >90% and overdue rent >85%, all original terms retained | DEV-3; EX-01–08; do not conflate thresholds. |
| 08:45: only escrow receipt bookkeeping and single transferLeaseAssets; separate reserve; never release more than actual paid minus approved fees | DEV-2/4; PAY-03–09, CLOSE-12. |
| 09:21: atomic owner closure | DEV-4; CLOSE-01–13. |
| 09:37: analogous atomic opening; common identity fields and on-chain live reads justified by controlled gas comparisons | DEV-1/4; ARCH-04–06, LEASE-05/06, OPS-01. |
| Current: between-check changes unobservable; consistent keeper oversight is practical solution | DEV-3/5; EX-02/08, KEEP-01–03, do not invent historical balance-proof requirement. |
| Current: user will set up persistent Cloudflare monitor and GitHub tx execution | DEV-5/7; ARCH-08, KEEP-01–04. |
| Current: preserve exact three worked-on contracts; final comprehensive GitHub live fork deployment/config/testing of every function with rigorous accounting; existing sim base only | DEV-0/1/6–10; OPS-01–04; no code rewritten. |
| Current: professional Markdown developer guide, no presentation, no bloat, every original design spec retained | Parts I–III, 93 technical IDs and 8 retained scope-separated IDs; exact task/test mapping; source preservation requirement. |

Original pinned specification v1 reference: curveyield3/Smart-Contracts revision 8fe49d8509545902b0d22d9021629a4c30d3232a, path cyFXN Boost/cyFXN_Boost_Lease_Specification_v1.md, Git blob 4b75d9a0093d91186dc46acf43e594045479f7d7. Recoverable earlier drafts are reconciled through Appendix A and matrix, not alternate options for developer to pick.

### D.2 Remaining ambiguities are disclosed engineering conventions, not evidence of missing user product specs

Part I defines cap semantics (combined capacity as present code), future-only extension repricing, one exact observation interval/expiry-tail convention (does not claim unknowable between-sample data), cumulative raw-LP-equivalent excess threshold with previous deductions, interim floor and final ceil to avoid repeated overtax, chronological nominal prepaid attribution, independent authentic block-opening proof binding. These are selected to resolve concrete implementation choices while preserving original semantics, and each has explicit acceptance cases. A new direct user correction overrides the convention; do not silently override user design. No user-level requirements questionnaire is needed. Concrete deployment values and operational proof implementation remain actual work.

### D.3 Revision audit

- Exact user v1 attachment SHA-256 bfb379b973fde38f84c04a3a294a80e4d6adffffa64cd401c785153b4ba633e9; exact current v4 ZIP SHA-256 bfbd492b703159d9b6e5dcf33dc48d562d25cc82e4c365f57e2409d4a316554b.
- All three original v4 Solidity files matched current main Git file identities (§1.1). No contracts, tests, GitHub workflows or live deployments modified by this revision.
- Every earlier 101 ID preserved: 93 technical in §10 and linked in DEV-10; eight product/evidence IDs retained under scope separation in Appendix C. CLOSE-14 clarified to allow expressly required interim excess taxes while ordinary unpaid rent remains final; no user thresholds overridden.
- Original full v7 and prior measured-checklist/evidence excerpts retained in Appendices A and B as historical records, not actual proof of new features. Technical tasks and absolute success conditions are now DEV-0–DEV-11. Functional and final security qualification remain NOT RUN; implementation INCOMPLETE.

## Appendix E — v3 reverse-chronological reconciliation and change audit

Read the entire exact three-block transcript from L2407 to L1; identified 61 consolidated direct/accepted requirement rows H01–H61 in the abbreviated companion, including three new security-amendment rows and two new routing-amendment rows. The original v2 SHA-256 was 0e04510730a1b3627ae82a14c4e54cc874a658ad5906fa372d5a8b4e37d6788c. Original 101 stable IDs remain accounted for, with EX-04/07 and all operative prose updated to new recipient authority. Two source user messages at L821 and L1082 are cut off after 2048 characters; targeted recovery did not establish exact omitted tails. No assistant recap overrides the latest explicit user answer. The older direct Safe versus splitter conflict is now conclusively resolved by the actual user: all protocol proceeds to the fee splitter, owner-configurable default 80% Stake DAO Safe / 20% CurveYield Safe. No actual source or workflow changed by blueprint reconciliation.

Corrected v2 gaps: mandatory dedicated sdFXN repository/versioned document lineage; explicitly run full Solidity engineering process and check all user specs before/during/after; complete atomic A/E/M flows before proof verifier; demonstrate exact positive-LP reverting live preflight and same-gauge native grant/accept/working-balance/cancel experiment under existing simulation; compare durable opening snapshots/current legitimate entitlement; explicitly defer Yearn partner design; distinguish engineering planning count from direct exhaustive function/condition proof; supersede all prior direct-to-Safe routing; include every splitter operation and exact distribution/accounting test; add D19 / DEV-11 mandatory ordered final audit after fork qualification, Medium-or-higher repair/regression/security revalidation and full verified PDF last. Earlier historical appendices are not rewritten as new evidence.

### E.1 Final forwarded-chat cross-check and source recency verification (December 17, 2026)

The separately forwarded chat block was reviewed in its supplied newest-to-oldest order. It corroborates H14–24/H25–32/H45–47. It contains both older assistant status descriptions and the later atomic implementation summary; the latter overrides the former as source status, but actual v4 code is independently authoritative evidence. No new commercial rule is inferred from an older assistant proposal.

| Forwarded topic | Binding blueprint destination / resolution |
|---|---|
| One customer transaction to open: Merchant eligibility/capacity → Accountant pricing, reserve and lease record → Merchant receives exact FXN/LP → Escrow receipts and collateral stake → native holder grant | DEV-4.1, §5.2, H14; post-deposit capacity check stays, exact tax/payment destination is DEV-4.4. |
| One original lease depositor transaction to close: Merchant authenticates depositor → holder cancels → Accountant checks actual live balance, native update when necessary, fees, penalties, entitlement and returns exact disposition + previously read receipt → Escrow independently verifies and releases → Merchant forwards all amounts to depositor and clears records | DEV-4.1/4.2, §5.3/6.5, H20/H25–32; owner early ordinary close fully atomic. V4 source routes nonowner expiry/qualified reason separately; no extra mandatory collection tx for a voluntary owner close. |
| Unique storage and common lease ID/depositor, live read between all three; reuse data already read; justify redundant key via comparative measured gas | DEV-1.2, DEV-4.2, §3/5.1/6.1/9.3, H15–16; no M lease or payment ledger, no E valuation/kick. |
| Opening snapshots: actual native LP, prelease working-balance ratio, actual raw veFXN before grant, never overwrite; user keeps legitimate independent boost | §5.1/5.3, H21–24, T14; V4 persists them, but current close formula does not explicitly consume all three; narrow completion required. |
| Native positive-LP initial kick failure; same gauge sharing activation/revocation; distinguish KickNotAllowed from KickNotNeeded; update only when needed; old unconditional epoch delay removed | DEV-4, §5.3, T14. Actual native state and successful balance verification control; do not use zero LP as a stale-rented-boost test. Necessary failed native update rolls back the atomic path; separate expiry/retry remains possible. |
| Complete atomic accounting/custody operations before separate ZK verifier; cryptographically authenticate correct Ethereum opening-state block, pool identities/rate calculation, exact forwarded output, write-once per epoch; keeper untrusted for data integrity | DEV-5, D08 after D04/D06/D07/D09/D11, H17/H45/H48, T07; reuse actual production-grade proof stack, not custom cryptography. No forged or direct keeper/admin rate writes. |
| Escrow 1:1 vault shares, separate collateral yield, authorized earned rent/forfeiture and taxes, no generic withdrawal or arbitrary transfer | DEV-4 and §6; latest H04–05 override the old direct Safe in forwarded early escrow description. |
| Development baseline vs outstanding work | DEV-1 and §9, D00–D19. Existing three sources are latest available, not deployed or fully qualified; final security process after functional proof required. |

**Actual source recency:** The newly attached `FXN_Boost_Lease_Integration_v4(3).zip` has exactly the same SHA-256 and three contract member bytes as the previous v4 copies, all three latest individual Library files (Accountant stored version 5, Merchant and Escrow stored version 2), local current stack/candidate snapshots and GitHub main at `784d1b4a590f82bff7f5a1f25800bee2f68e0944`. The complete SHA-256 and Git blobs appear in §1.1. No replacement ZIP is justified.

| Checked older source | Merchant bytes / SHA-256 prefix | Accountant bytes / SHA-256 prefix | Escrow bytes / SHA-256 prefix | Disposition |
|---|---|---|---|---|
| Git commit `6bf36725`, matches earlier Merchant v1/Accountant v1/Escrow v1 | 15402 / 2047fcad7a3584c6 | 15649 / 6a25d3bf6facedf2 | 10399 / 716cf7e39c198e08 | Superseded separate receipt methods / legacy merchant fee/kick logic. |
| Git commit `4f7372b177f0589573230e05b16a053a95c88e5a`, matches Accountant v3 and the Merchant/Escrow in Escrow v2 bundle | 17599 / f579046d675c0b92 | 19192 / c7fb5a4740010609 | 8509 / 185f7457f6e538e0 | Superseded legacy buy/close/finalize-cancellation and partial fee logic; snapshot lineage preserved. |
| Library Integration v3 | 14162 / e4fae5e8c7863a11 | 28729 / 9d4da141e8be6403 | 8640 / 9c94a1b4392aef1a | Same M/E as v4, older A before latest prepayment update. |
| Integration v4(3), GitHub main, current individual files | 14162 / e4fae5e8c7863a11 | 31784 / 5b77031d62199bb9 | 8640 / 9c94a1b4392aef1a | Current exact baseline. |

Also compared historical standalone v1 files, escrow v1/v2, accountant v1/v3, merchant v1, v3 integrated archive, all locally available v4 copies and candidate/stack source mirrors. The GitHub `sdfxn-onlyboost-v1` branch has no `sdFXN/` directory at its ref; no alternative lease source was surfaced by GitHub search or relevant branches. Two old attachment-only integration v1/v2 archives could not be materialized (content missing), so their raw ZIP bytes were not compared; old individual versions and referenced commits were recovered. This is not a claim to have reviewed unavailable bytes. The v4 ZIP is the most developed identifiable integrated candidate, not a claim of correctness based on file length.

Forwarded historical GitHub links checked: the `sdFXN/contracts` current tree, current A/E/M, `4f7372b1` and `6bf36725`; specification v4 and checklist v7 were recovered from [4f7372b1](https://github.com/curveyield3/Smart-Contracts/tree/4f7372b177f0589573230e05b16a053a95c88e5a/sdFXN/docs), checklist v5 from [6bf36725](https://github.com/curveyield3/Smart-Contracts/tree/6bf36725/sdFXN/docs) because their old main URLs now return 404. Current specification v7 and checklist v10 were fetched on main. The forwarded [native LiquidityGauge](https://github.com/AladdinDAO/aladdin-v3-contracts/blob/981f766c01a2b7aee01d912020a23b21cb658200/contracts/voting-escrow/gauges/liquidity/LiquidityGauge.sol) source at the exact linked commit was retrieved and used to distinguish native checkpoint/kick/transfer methods; actual proxy and minter address/behavior still require final live-fork qualification as specified. Older direct Safe routing and mandatory waiting language are superseded, not reinstated.

Final statuses: documentation requirements reconciled; implementation and fork testing still incomplete; new fee splitter destination/ratio not implemented or verified in this round; no security audit executed. No production release claim.
