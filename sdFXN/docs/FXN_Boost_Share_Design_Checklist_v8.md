# FXN Boost Share — design checklist v8

**Scope:** Atomic opening/closing, accountant pricing/settlement, single authoritative custody and lease ledgers. Supersedes v7, which is archived; prior requirements retained except the explicitly superseded forced epoch-delay flow. Source review only at publication; compilation/fork evidence must be recorded separately for the exact revision.

## Before / during / after review

| Requirement | Source implementation and review |
|---|---|
| Opening is one owner transaction | Merchant `openLease` collects eligibility/capacity/config once, accountant `open` prices and reserves using `quoteLease`, records pre-lease snapshots before sharing, returns ID/Price; merchant validates maxima, transfers both tokens to escrow, rechecks capacity and calls holder. No duplicate initial rate calculation or standalone merchant fee formula. |
| Closing is one owner transaction | Merchant `closeLease(id)` identifies owner, revokes through holder; accountant `closeLease(id,requester,refundBps)` checks authority, reconciles, confirms native working balance, saves compact closing obligation and returns authorization plus existing receipt snapshot. Merchant calls `_collect`, escrow checks live authorization and receipts, returns assets, merchant transfers to owner, accountant clears claim. Failure reverts all state and transfers. |
| Native update only when needed | Accountant checks permission and accepted owner, baseline and native current entitlement, including adjusted veFXN and any other accepted owner. If stale, already-approved minter or native kick; re-read current state. No forced 40% for independent boost; no epoch-delay mapping, no mandatory mint approval. Exact positive-LP fork scenarios remain unqualified. |
| Expiry and forced closure | Same finalization; unauthorized nonowner before expiry fails unless threshold applies, no persistent revocation if it fails. Nonowner cannot collect. Qualifying full liquidation remits in kind; other closed claims remain available for owner collection. |
| Actual FXN and LP are escrow-owned data | `bookkeeping` is sole actual receipt source. Lease terms/snapshots/rates and accrued/final obligations remain in accountant. No copied paid/deposited collateral amounts in accountant; `deposited` means external native gauge stake, not escrow collateral. Escrow has no economic calculations. |
| Common lease key/depositor retained | Explicit requirement. `Terms.customer` packed with `fee`; removing address alone would not remove this slot. Closed customer packed with reason. Escrow saved owner validates independent transfer boundary. No new permanent duplicate cache. |
| Read only what is needed | `openLease` no longer calls escrow; `leaseTerms` reads terms only; escrow `_open` and merchant closing/excess use it. Accountant close returns already-read receipt for merchant; `pay` uses exact receipt invariant and adds payment to snapshot rather than rereading. Escrow independently reads final disposition, as required. |
| Historical snapshots remain intact | Three original opening observations, epoch ring and reservation logic preserved. Early close now removes its pending epoch count; expired close already removed by accrual. |
| Final fees and custody | Ordinary final rent, refund/credit, debt and raw LP disposition derived on demand from closed obligation + escrow receipt. Prior completed epoch rent remittance only. Collateral valuation fetched once per closing decision; no repeated oracle calculation at collection. Closed top-up reduces due and tax; ordinary final tax transferred only at collection; no duplicate deduction after remittance. Full liquidation uses existing splitter route. |
| Open issues | Accountant still abstract: actual `_valuationInputs` oracle/pool binding, `_excessCharge` duration and `_unusedPrepayment` allocation between future unused prepay and full rate credits. Interim LP tax/credit policy, extensions, renewal, proof verifier, holder/allocator integration remain unfinished. Native update and economic behavior not qualified. |

## Redundancy ledger

| Data | Authoritative owner | Decision |
|---|---|---|
| Lease ID, depositor | Accountant + escrow | Shared join key and independent custody check; retain. |
| Purchased allocation, dates, fee, chargeable allocation, gauge, beneficiary, observations, rent, excess | Accountant | Do not store in escrow or merchant. |
| LP type, vault, actual deposited LP, paid FXN, remitted FXN, actual taxed/liquidated units | Escrow | Do not store copies in accountant. |
| Final rent and remaining excess, conditional closing value, liquidation reason | Accountant | Store for delayed settlement; derive raw returned amounts against live receipts. No stored duplicate authorization tuple. |
| Receipt read passed in close return | Transaction memory only | Reuse merchant-side; escrow rechecks independently. |
| Reserved capacity aggregate and membership | Accountant | Existing aggregate is a meaningful capacity read; no change to allocator formula. |
| Pre-lease LP amount and mutable observation | Accountant | Different time semantics; both required. |

## Decisions and evidence gaps

- `buy` and `close` replaced by merchant `openLease` and `closeLease`, existing `collect` retained for keeper-finalized claims. Accountant `open` ABI changes to price-and-reserve; `openLease` no longer returns paid amount; new `leaseTerms`. Replaced `closeExpired`, `finalizeCancellation`, abstract disposition/payment placeholders and pending-delay hook with shared close and concrete disposition/payment paths. Escrow transfer ABI/storage unchanged. No production vault changes.
- Ordinary delayed deductions use closure-time remaining collateral value and upward raw-unit rounding, instead of requiring a fresh oracle read long after expiry. Forced liquidation does not add a voluntary early-close fee. These are provisional implementation choices. Interim LP tax execution is not implemented in this increment; do not interpret current receipt counters as a complete excess-payment policy.
- No assertion that all update paths work; native source and live ABI verify selectors, but the earlier live zero-LP kick revert was not a useful lease test. No automatic mandatory wait or bypass of stale boost verification.
- Gas expectation: same-slot owner field does not add a separate SSTORE; independent cold cross-contract read can add cost. Smaller reads and removal of redundant external receipt reads are candidates, not measured savings. Measure same compiler/settings and state across opening, reading and closing; distinguish benchmark from full-suite qualification.
- Original OnlyBoost source zip remains pinned and unchanged. Exact source compile and isolated fork qualification are necessary before production deployment; full qualification cannot be claimed while the accountant remains abstract and the actual holder, valuation and proof integration are unfinished.
