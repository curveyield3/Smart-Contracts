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
