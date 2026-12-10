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
