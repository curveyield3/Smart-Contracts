# cyFXN Boost — Lease and Collateral Design Specification

**Version:** v1  
**Status:** Design requirements; implementation not yet authorized by this document.  
**Scope:** Pool-specific FXN boost leasing, pricing, collateral, epoch accounting, cancellation and settlement.

## 1. Purpose and operating model

CurveYield will monetize spare FXN boosting capacity in eligible f(x) liquidity gauges while preserving the boost required by its own yield-boosting vaults. A customer purchases an allocation of gauge LP tokens that they already deposit or intend to deposit during a lease, rather than purchasing unrestricted voting power. A lease identifies the customer, beneficiary address, gauge, purchased LP allocation, pricing terms, collateral, start and end, payment credits and outstanding obligations.

Native gauge sharing is address- and pool-specific. The provider's own staked balance and accepted recipients' staked balances use a common boost budget. The provider must therefore account for its own boosted vault TVL and customer allocations. Native sharing does not itself enforce the purchased LP allocation; compliance is checked through the lease system.

## 2. Administrative configuration

| Parameter | Default | Permitted range or rule |
|---|---:|---|
| Minimum collateral deposit | 3 LP tokens | Admin configurable; applies to all leases, in the leased pool's LP token |
| Collateral percentage of purchased LP allocation | 1% | 0.1%–5% |
| Initial lease duration | Customer selected | 2–8 epochs inclusive |
| Maximum extended expiry | Current epoch + 7 additional epochs | Must not exceed this horizon |
| Early cancellation refund percentage | Not specified | Owner configurable, 70%–100% of eligible unused prepaid rent |
| Excess-use collateral forfeiture threshold | 90% | As specified below |
| Overdue-payment collateral liquidation threshold | 85% | As specified below |
| Minimum rental charge, share of incremental FXN yield | 20% | 5%–50% |
| Maximum rental charge, share of incremental FXN yield | 50% | 20%–80% |
| Universal rentable capacity cap | 100% | Configurable percentage of sustainable capacity |
| Per-pool rentable capacity cap | Inherit universal cap | Configurable override; overrides universal value for that pool |

The minimum yield charge must be strictly less than the maximum yield charge, as in the previously agreed utilization-pricing configuration rule. Invalid ranges or ordering must revert. The precise default for the early-cancellation refund percentage has not been specified and is not chosen here.

## 3. Lease creation and collateral

1. The customer selects an eligible gauge, a beneficiary address, their desired LP allocation, and a lease duration of 2–8 epochs.
2. The customer supplies collateral in the exact LP token used for depositing into the selected gauge. Required collateral is the greater of the configured minimum LP amount and the configured percentage of the purchased LP allocation:

   `requiredCollateralLP = max(minimumCollateralLP, purchasedAllocationLP × collateralPercentage)`

3. Collateral is automatically deposited into the corresponding CurveYield yield-boosting vault. The escrow holds the resulting vault tokens. Yield earned on this collateral belongs to CurveYield Protocol, not the customer.
4. The beneficiary receives the gauge-specific sharing permission under the applicable boost-owner arrangement. The lease system records the purchased LP allocation, not an exclusive transfer of veFXN units.
5. At creation, payment is required only for the remainder of the current epoch and the following epoch, estimated at the current FXN reward rate. The customer may prepay more of the lease.
6. Rent is denominated and paid in FXN, the reward token of the leased pool. Collateral remains denominated in that pool's LP token or its associated vault shares.

A lease may not extend beyond the current epoch and seven additional epochs. The first epoch may be partial; its billable seconds are the seconds actually included in the lease.

## 4. Sustainable capacity and utilization

Each gauge has its own rental inventory. Capacity is evaluated using current gauge depositor conditions, the protocol's effective boost power, and the aggregate liquidity that can sustain a 2.5x raw boost.

Under the documented shared-liquidity model, let T be total gauge LP liquidity, V the provider's effective veFXN and S the global veFXN supply. At a fixed gauge state, maximum fully boosted combined liquidity is T × V / S. The provider's own gauge deposits and accepted shared deposits draw on this same limit. Changes to gauge deposits and voting power require capacity to be re-evaluated. The calculation must not treat a shared boost as an independent allocation of voting power to every customer.

The effective rentable cap is the pool-specific configuration when present, otherwise the universal configuration. Default: 100%. Pricing treats the effective configured limit as 100% utilization, so a 50% limit reaches the maximum rental price at that limit rather than at the gauge's full physical capacity.

The used-allocation calculation includes the protocol's boosted vault TVL and outstanding leased LP allocations. New allocations must be evaluated against the relevant sustainable capacity and configured cap. Capacity already reserved for protocol vaults must not be treated as unused rental inventory.

The exact accounting interpretation of the configured cap (whether it limits external rental allocation alone or the combined utilized capacity including protocol vault TVL) needs to be finalized before implementation; in either interpretation, the user's specified requirement that boosted protocol TVL count toward pricing utilization must be preserved.

## 5. Existing customer boost and chargeable allocation

Before quoting a lease, read the customer's current effective working veFXN balance. If positive, determine the LP quantity that the customer's own existing boost can support at 2.5x in that gauge. Do not charge rent for that quantity.

`chargeableAllocationLP = max(0, purchasedAllocationLP − independentlyFullyBoostableLP)`

The remaining allocation is priced on the projected increase in FXN rewards from 1x to 2.5x. The customer's entire purchased allocation is still relevant to their compliance limit; the independently boostable portion is a pricing deduction, not an increase in their permitted allocation.

At the applicable gauge state, obtain the FXN reward-per-second per LP token at 2.5x. If this value is R2.5, the corresponding 1x rate on the same reward baseline is R2.5 / 2.5. The projected incremental rate is therefore:

`incrementalFXNPerSecondPerLP = R2.5 − R2.5 / 2.5 = 0.6 × R2.5`

The rate must be FXN-only, not total pool APR or unrelated rewards. The provider must use a consistent reward baseline and account for the gauge's working-supply conditions when estimating the reward rate.

## 6. Quick–slow–quick utilization pricing

The rental fee is a percentage of projected incremental FXN rewards. Let L be the configured minimum fee fraction, H the configured maximum fee fraction and u the fraction of effective capacity utilized, from zero to one.

| Segment | Utilization interval | Portion of full fee range | Default fee movement |
|---|---|---|---|
| Initial acceleration | 0%–20% | First 30% | 20% → 29% |
| Steady middle | 20%–85% | Next 50% | 29% → 44% |
| Final acceleration | 85%–100% | Last 20% | 44% → 50% |

Within each segment the increase is linear and constant:

- For 0 ≤ u ≤ 0.20: f(u) = 1.5u.
- For 0.20 < u ≤ 0.85: f(u) = 0.30 + (0.50 / 0.65)(u − 0.20).
- For 0.85 < u ≤ 1: f(u) = 0.80 + (0.20 / 0.15)(u − 0.85).

`fee(u) = L + (H − L) × f(u)`

As agreed in the preceding rental discussion, a purchase spanning a range of utilization pays the rates across the portion of the curve it consumes, not solely the rate at the start of the order. With fixed capacity C and an order moving utilization from u0 to u1, the allocation-weighted rate is the integral of fee(u) over that interval divided by (u1 − u0). This is equivalent to summing each occupied linear segment at its average endpoint rate, weighted by the allocation in that segment.

The quoted rate for an existing lease is not reset merely by making another payment. An extension updates the lease rate under current utilization conditions. The treatment of original versus extended time segments when repricing an extension must be specified before implementation, so previously settled amounts are not silently repriced.

## 7. Epoch-based rent accounting

Each epoch is calculated independently. Do not use hourly, daily, monthly or generic weekly averages in place of the individual epoch calculation. A complete epoch is normally one week; partial first and last epochs use their actual included seconds.

For each epoch e, use:

- Current epoch: its reward-per-second per LP at 2.5x obtained at the current on-chain calculation time.
- Historical epoch: its reward-per-second per LP at 2.5x at the middle of that epoch, subject to the fixed-rate rule below.
- Future epoch: estimate using the current reward rate until its own rate is established.

Once an epoch's rate is established by its on-chain calculation, it is fixed for the purposes of that lease accounting; intra-epoch changes are not reconciled. An already established rate must not be replaced by a later sample. Historical midpoint sampling is for past epochs whose rate has not already been established.

For the chargeable allocation A, locked lease fee fraction F, epoch rate R2.5,e and billable seconds t_e:

`epochRentFXN = A × (0.6 × R2.5,e) × t_e × F`

`totalAccruedRentFXN = sum(epochRentFXN for billable epochs)`

If a charge is split into multiple pricing tranches, the calculation uses the applicable tranche rates and quantities. No projected future epoch estimate is treated as a final historical charge.

Initial mandatory payment covers the remainder of the current epoch and the next epoch using the current rate. For longer leases the customer may pay the remainder upfront, make weekly payments, or settle the outstanding balance at collateral collection.

Whenever additional payment is made, or the customer claims collateral, reconcile the lease using the current and historical epoch rates. Prepaid FXN is credited against the revised rent. Falling epoch reward rates generate an overpayment credit; rising rates generate an amount due. Reimburse overpayments when collecting the deposit, or apply them as credit toward renewal. The customer may pay additional FXN due before claiming collateral; otherwise the shortfall is deducted from collateral before the remainder is returned.

## 8. Allocation compliance and excess use

The contract must provide a function to check a customer's active deposited LP gauge balance against their purchased allocation. If the active balance exceeds the allotment, charge the excess at the current applicable rental rate and deduct that charge from the customer's collateral.

If charges attributable to excess use exceed 90% of the customer's deposit amount, claim the deposit in full and cancel the customer's boost. This threshold is distinct from the overdue-rent threshold.

Repeated compliance checks must not double-charge an already accounted obligation. The specification requires the excess charge to reflect the current rate, but the precise measurement of excess-use duration and its settlement frequency remain to be finalized.

## 9. Overdue rent and collateral liquidation

If overdue rent exceeds 85% of the customer's deposit value, the lease can be cancelled and the deposit liquidated. This is independent of the 90% excess-use forfeiture rule.

Before collateral collection, account for unpaid rent and other outstanding charges. If the customer does not pay the outstanding difference in FXN, deduct it from the collateral and return the remaining eligible principal. Yield earned by collateral belongs to CurveYield Protocol.

Collateral is denominated in LP tokens while liabilities are denominated in FXN. Implementation must establish a reliable valuation and conversion method, including how vault shares, principal, earned yield and realizable liquidation proceeds are distinguished. The user has not specified an oracle, swap venue, slippage policy or liquidation pricing method.

## 10. Customer cancellation, refunds and release

Customers may cancel their boost at any time. On early cancellation they are entitled to their remaining collateral, subject to applicable deductions, and an owner-configurable 70%–100% of remaining prepaid rent, proportional to the unused lease duration.

Determine actual billable time through the effective cancellation, reconcile the individual epoch charges, outstanding amounts and overpayment credits, then calculate the eligible unused prepaid rent refund. Accounting must distinguish rate-reconciliation credits from early-cancellation refunds so the same prepaid amount is not returned twice.

**No funds or collateral may be released until boost cancellation and the required kick/working-balance update have both succeeded.** This applies to the customer's return of collateral and unused payment. Cancellation must revoke the native gauge sharing association and the required update must establish that the former shared boost is no longer being applied to the customer.

On expiry, reconcile all epoch charges and terminate the sharing arrangement before returning eligible collateral and refunds. Any customer extension must obey the current-epoch-plus-seven maximum horizon.

## 11. Native gauge integration facts and implementation dependencies

The deployed shared-liquidity gauge exposes pool-specific sharing and acceptance, and its documented formula includes both the provider's own liquidity and the combined accepted staker liquidity. Revocation removes the sharing association immediately in the inspected source; cached working balances are updated separately.

Relevant sources:
- [SharedLiquidityGauge implementation](https://github.com/AladdinDAO/aladdin-v3-contracts/blob/981f766c01a2b7aee01d912020a23b21cb658200/contracts/voting-escrow/gauges/liquidity/SharedLiquidityGauge.sol)
- [LiquidityGauge implementation](https://github.com/AladdinDAO/aladdin-v3-contracts/blob/981f766c01a2b7aee01d912020a23b21cb658200/contracts/voting-escrow/gauges/liquidity/LiquidityGauge.sol)
- [Inspected deployed SharedLiquidityGauge implementation](https://etherscan.io/address/0xf62f458d2f6dd2ad074e715655064d7632e136d6#code)

The following dependencies must be resolved before treating the specification as executable:

- Native gauge-level sharing does not support cascaded sharing. Confirm that the StakeDAO arrangement provides authority for the lease system to grant and revoke sharing in each eligible gauge.
- A mandatory successful kick is a user requirement. The deployed gauge's ordinary checkpoint is caller-restricted, and kick eligibility is conditional. A successful read-only kick against an eligible existing recipient does not prove that every cancellation can be followed by a successful kick. Define a compatible settlement path without weakening the release condition or trapping collateral.
- Historical midpoint reward-rate observations cannot generally be read retroactively by an ordinary on-chain contract without an appropriate recorded or authenticated historical-data mechanism. Select the mechanism and timing for fixing epoch rates.
- Define FXN-to-LP collateral valuation, treatment of vault-share appreciation or losses, and the precise liquidation and conversion accounting.
- Finalize cap semantics, excess-use accrual timing, extension repricing scope, refund accounting, and the initial cancellation refund setting. No default is inferred where the requirements do not supply one.
- The collateral vault's own boosted deposits must be counted in protocol utilization where applicable. Actual lease economics depend on changing gauge working supply, the provider's effective veFXN and available capacity.

These dependencies are open design matters, not additional approvals or implementation gates imposed by this document.

## 12. Scope of this deliverable

This document records the requested economic and functional design. It does not deploy, modify or test any smart contract. The previous fixed dollar-per-veFXN rental pricing proposal is superseded for cyFXN Boost by the incremental FXN yield pricing mechanism described above. The existing cyvlSDT contracts are unchanged.
