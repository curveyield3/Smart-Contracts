# FXN Boost Share Merchant — design checklist v2

**Status: first development increment; source review only. NOT COMPILED, NOT DEPLOYABLE, NOT QUALIFIED.** The merchant is intentionally abstract until its missing counterpart implementations and open economic requirements are resolved. This is an additive overlay for the exact uploaded v4 OnlyBoost project, not a replacement for the existing suite.

## v2 design decisions — accountant and in-kind collateral forfeiture

**Design-only revision.** The v1 merchant source is unchanged; the implementation statuses below refer to that source, not completed v2 code. This section supersedes conflicting v1 architecture proposals or open decisions below.

| ID | Requirement / decision | Ownership and planned implementation | Status |
|---|---|---|---|
| A07 | Separate historical reward-rate accounting from merchant | New `FXNBoostAccountant`, distinct from the existing OnlyBoost vault `Accountant`; one authoritative record per gauge and epoch | Design agreed; not coded |
| E07 | Read current and any recorded historical epoch reward rate for one pool | `rewardRate(gauge, epoch)`; distinguish unrecorded from a genuine zero | Proposed interface |
| E08 | Return multiple epoch rates in an array | `rewardRates(gauge, firstEpoch, count)` for contiguous epochs in chronological order; no separate history array in storage | Proposed interface |
| E09 | Query native FXN gauge/controller data and maintain epoch history | Accountant performs observation and stores fixed rates; keeper may batch eligible pools; historical observations must not be fabricated from present state | Observation ABI, timing and historical proof mechanism pending |
| E10 | Avoid per-lease duplication of identical epoch records | Merchant reads accountant during quoting/reconciliation; remove v1 per-lease epoch-rate mapping and observation hook only when concrete accountant and rate-fixing semantics are established | Planned source change; v1 remains unchanged |
| X06 | Liquidation means collateral becomes transferable to CurveYield multisig | Escrow transfers forfeited vault shares or applicable LP collateral in kind, to the designated multisig; no mandatory sale, swap or unstaking | User-confirmed design; settlement implementation pending |
| X07 | Preserve partial deductions and existing liquidation thresholds | Merchant still determines FXN-denominated liabilities and collateral value; escrow enforces authorized disposition. 90% excess-use forfeiture and 85% overdue-rent liquidation unchanged | Valuation and partial-deduction accounting pending |
| R06 | Preserve revocation and required working-balance update before asset release | In-kind forfeiture does not waive existing cancellation/checkpoint requirement; independent escrow enforcement remains planned | Unchanged requirement |

### Lean accountant plan

- Store one rate per `(gauge, epoch)` using a mapping, with an unset sentinel that distinguishes a recorded zero. No per-customer rates, separate historical arrays, enumerable all-epoch storage or duplicated merchant ledger.
- Rates are FXN-only, expressed in the existing merchant's units: FXN smallest units per second per raw LP unit, scaled by 1e18, at 2.5x boost. Verify exact deployed native gauge/controller/minter ABIs, reward-rate derivation and working-supply/epoch boundary semantics before writing production observations. No address or selector is inferred from a name.
- Proposed epoch policy: one fixed rate for all leases on a given gauge/epoch, recorded at the first valid observation in that epoch; if never recorded, use the required historical midpoint observation only through a verified historical data mechanism. This is a proposed clarification of v1's per-lease first-observation rule, not a claim that the user explicitly selected the global fixing time. A scheduled midpoint collection is useful, but an ordinary contract cannot retroactively query historical state or run itself. Define authorized observation timing and verifiable backfill before implementation. Never use a fabricated zero or current rate for a missing historical epoch.
- A view quote can use a current live observation if not yet fixed; a purchase or reconciliation that establishes a rate must ensure it is fixed consistently with the accountant's final policy. Future estimates use the current rate and are not persisted as final historical rates. Prefer one bounded read for a lease's relevant epochs when gas measurements support it; retain single reads for one-epoch requests.
- Maintain actual token custody and transfer authority in escrow, commercial decisions in merchant, native boost grant/revoke in the same primary locker, and rate data in accountant. Existing OnlyBoost vault and its reward accountant remain unchanged. Escrow may transfer vault shares without a liquidation swap; source inspection of `RewardVault.sol` confirms ERC20 inheritance and `_update` routes transfer accounting through the existing vault accountant and strategy. Transfer success and effects still require integration qualification.
- No new workflow, deployment, source modification or test performed in v2. Existing merchant source remains abstract and not qualified. No gas/bytecode measurement claimed.

## 1. Authority and source identity

- Base: `CurveYield_sdFXN_OnlyBoost_Phase0_v4 (1).zip`, SHA-256 `1f6fc782af675389a7245400b9303415fafa82af1afe1fa4b511a8a9b9e629ad`; all original manifest members checked against their hashes.
- Requirements: [cyFXN Boost Lease Specification v1, pinned](https://github.com/curveyield3/Smart-Contracts/blob/8fe49d8509545902b0d22d9021629a4c30d3232a/cyFXN%20Boost/cyFXN_Boost_Lease_Specification_v1.md), plus the subsequent user decisions: one boost holder for vaults and rentals, two narrow grant/revoke commands, merchant owns commercial logic/public interface, separate escrow owns all tokens/collateral with independent safeguards, and paid capacity rather than actual deposits defines the reservation.
- New source: `src/integrations/fxn/FXNBoostShareMerchant.sol`, SHA-256 `2047fcad7a3584c6bce2f96460eb1f469e186a8f83595d102b4858bbd3c1a29b`.
- Existing source changes: none. No GitHub writes, tests, transactions, deployments or compilation executed. No current deployment addresses chosen.
- Source profile retained: Solidity 0.8.28, Cancun, optimizer 200, viaIR false; imports use the existing vendored libraries and project interfaces. These are source settings, not observed compilation results.

## 2. Before / during / after design trace

Status legend: **C** = present in draft source, statically checked only; **P** = partial, not complete; **D** = deferred by scope or unresolved specification. None denotes compiled or fork-qualified behavior. The pre-design column captures the requirement; during-development column identifies its implementation/ownership; after-review column records actual coverage and remaining work.

| ID | Before: requirement | During: implementation or responsibility | After: status and review |
|---|---|---|---|
| A01 | Reuse v4 OnlyBoost unchanged wherever possible | Merchant imports existing controller, gauge, ve proxy, balance provider and OZ library interfaces | C: additive source only; zero original-file changes |
| A02 | Same address provides vault boost and gauge sharing | Immutable `LOCKER`; quote verifies registered FXN locker and no inbound gauge share | P: holder command implementation and actual caller identity pending |
| A03 | Only two holder commands | `IFXNBoostHolderCommands.shareBoost(gauge,beneficiary)` and `cancelBoost(gauge,beneficiary)` | C: proposed ABI; no arbitrary execute, delegation or payment command in merchant |
| A04 | Separate merchant commercial logic/public interface | `FXNBoostShareMerchant` | C: drafted; not all functionality complete |
| A05 | Separate escrow holds all payments and deposits | `IFXNBoostEscrow.open`, `pay`, `paidFXN`; merchant does not receive tokens | P: proposed ingress ABI; concrete escrow deferred |
| A06 | Independent escrow safeguards | Custody/release plan in section 5 | D: escrow not implemented |
| C01 | Pool-specific LP allocation, not transferable veFXN units | Gauge/beneficiary/customer/LP allocation in `Lease` | C |
| C02 | Paid allocation reserved immediately | `buy` records lease before escrow funding or grant; transaction atomic | C: source path; external implementations pending |
| C03 | Deposits/withdrawals do not reduce reservation | `reservedUnused` + live gauge aggregate shared balance | C: full purchased allocation reserved independent of actual deposit |
| C04 | Do not double-count paid and deposited amounts; count excess and unrelated sharing | `capacity`: own actual + aggregate shared + sum of each lease's unused allocation | C: includes excess native sharing; exact computation scales linearly with active leases |
| C05 | Count existing provider vault LP and collateral deposits | `capacity`, post-escrow capacity recheck in `buy` | P: existing allocator must respect reservation on every deposit/rebalance path |
| C06 | Fully boosted capacity T*V/S per gauge | `_capacity` uses same native total supply and adjusted voting power reads as v4 allocator | C: fixed-current-state capacity, not a guarantee against subsequent state changes |
| C07 | Default universal 100% cap, pool override | `Config.capBps`, `poolCapPlusOne`, `_limit` | C: zero disables purchases, unset inherits; combined cap interpretation is provisional |
| C08 | Reserve until cancellation and required working balance update succeed | `close` calls holder and checkpoint hook, then settlement, then removes reservation | P: required checkpoint proof and settlement hooks are abstract |
| C09 | Allocator respects outstanding paid capacity | Read-only `reservedUnused` interface | D: allocator not edited. Automatic optimizer, manual weights, locker-only and no-sidecar paths need consistent enforcement |
| L01 | Registered eligible gauge, exact LP and corresponding reward vault | `quote` uses controller `gauge()` and native staking token/activity | C: registered FXN gauges only; actual deployed ABI/addresses remain to be reconciled |
| L02 | Customer, beneficiary, lease duration, allocation and terms recorded | `Lease`, `leaseOf` and `Opened` | C: one active record per gauge/beneficiary reflects native single sharing owner |
| L03 | Initial duration 2–8 epochs, horizon current + 7 | `quote` counts current partial epoch as first; end at `(epoch+epochs)*week` | C |
| L04 | Extension obeys same horizon and reprices under current utilization | Not coded | D: original-vs-extension tranche repricing remains unspecified |
| L05 | Beneficiary accepts native share | Holder grant interface and native `acceptSharedVote(address)` expectation | P: beneficiary must perform native acceptance; no invented on-behalf selector |
| L06 | Customer's existing independent boost excluded from rent | `quote` uses adjusted ve balance and gauge supply; chargeable=max(0,allocation-independent capacity) | C: full allocation still reserved; native sharing behavior requires fork validation |
| P01 | Minimum 3 LP tokens, admin configurable | `Config.minLP=3e18`, converts from normalized token amount to LP native decimals | C: LP decimals call still needs target-specific ABI verification |
| P02 | Collateral max(minimum, allocated LP * 1%); configurable 0.1–5% | `quote`, `configure`; rounds required collateral upward | C |
| P03 | Collateral deposited into corresponding OnlyBoost vault | Pass registered `vault` and exact LP amount to escrow | P: actual escrow deposit, vault share custody, claim and unwind not implemented |
| P04 | Collateral yield belongs to CurveYield, not customer | Escrow design uses separate reward claim; v4 vault is 1:1 principal shares, not automatic compounding | D: claim routing, fee and insolvency handling not implemented |
| P05 | FXN payment only, no merchant custody | Escrow ingress interface, initial and additional payment in FXN units | P: escrow must bind actual FXN token and verify received amounts |
| P06 | Mandatory initial payment only remaining current epoch and next | `quote` sums two separate epoch rent estimates | C |
| P07 | Customer may prepay additional rent or pay over time | `pay(id,amount)` | P: paid credit read from escrow; full refund/settlement logic not present |
| F01 | Min charge 20% default, range 5–50% | `_configure`, `_fee` | C |
| F02 | Max charge 50% default, range 20–80%; min strictly less than max | `_configure` | C |
| F03 | Utilization anchors 0/20/85/100%, rates 20/29/44/50% at defaults | `_curve`, `_fee` | C: source formula inspected against exact slopes 3/2, 10/13, 4/3 |
| F04 | Allocation-weighted charge for orders spanning pricing segments | `_fee` trapezoid sum across boundaries | C: analytic full-curve average is 35.675% at defaults; no executed test |
| F05 | Pricing utilization includes protocol vault and rented LP | `_capacity`, `_limit`, `_fee` | C: fixed quote snapshot before collateral deposit; final post-deposit capacity checked |
| F06 | Rent based on 60% incremental FXN reward from 1x to 2.5x; no unrelated rewards | `_rent`; rate interface explicitly requires FXN-only 2.5x baseline | P: reward-rate observation implementation missing |
| F07 | Quoted fee remains fixed on additional payments | Fee stored with lease; `pay` uses stored fee | C |
| E01 | Each epoch calculated independently, partial seconds used | `_reconcile`, `_rent` | C |
| E02 | Current epoch rate observed at calculation time and fixed once established | `epochRatePlusOne`, `_observeRate` abstract | P: rate locking implemented; production rate observation unresolved |
| E03 | Historical unknown rate from midpoint observation, not arbitrary present value | `_observeRate` contract requires historical observation | D: authenticated historical data mechanism not selected |
| E04 | Future epoch uses current estimate until actual rate established | Initial next-epoch estimate not stored as final | P: current rate hook missing; no extended future quote yet |
| E05 | Reconcile on additional payment or collection | `_reconcile` called in `pay` and `close`, elapsed rent calculated and actual paid read on `pay` | P: actual payment credit/debt/refund settlement and excess charges pending |
| E06 | Rising rates create due, falling rates create credit; credit applied to renewal or refunded | No duplicate paid ledger; proposed `paidFXN` view | D: full credit reconciliation and renewal settlement not implemented |
| X01 | Check actual LP against purchased allocation | `excessLP` | C: current observed excess only |
| X02 | Charge excess at current applicable rental rate without double charging | Not implemented | D: excess duration, sampling and settlement frequency open |
| X03 | Excess charges above 90% collateral => full forfeiture and cancel boost | Not implemented | D: valuation and excess accounting needed |
| X04 | Overdue rent above 85% collateral value => liquidation and cancel | Not implemented | D: valuation and settlement code needed; liquidation method now in-kind transfer to multisig per v2 |
| X05 | FXN obligations deducted from LP collateral where unpaid, yield separated | Escrow and merchant settlement design | D: valuation, in-kind partial deduction, debt and share accounting unresolved; no liquidation swap/slippage dependency under v2 |
| R01 | Customer can cancel at any time; terminate after expiry | `close` customer before expiry, permissionless processing after expiry | P: cancellation and settlement hooks required; permissionless expiry is a draft implementation choice |
| R02 | Early-cancel unused prepaid rent refund 70–100%, default not specified | Required explicit constructor `refundBps`, configurable | P: actual refund calculation and rounding not implemented; current config at settlement is provisional |
| R03 | Distinguish rate-reconciliation credits from unused time refund | Settlement design | D: prevent overlapping refund bases; not yet coded |
| R04 | No funds/collateral release until boost cancelled and required kick/working-balance update succeeds | `close` sequence, `_requireRevocationAndCheckpoint` abstract | P: no release bypass in draft; native `kick` is conditional; independent escrow verification pending |
| R05 | Reconcile expiry and return only remaining eligible principal/refund | `_settleEscrow` abstract | D: actual settlement pending |
| O01 | Minimum code, bytecode, gas; no unnecessary base rewrite | Existing permission registry, Math, transient guard; single rate/price/settlement path, packed config and lease data, no duplicate paid token balance | C: source minimality review; bytecode and gas not measured |
| O02 | Full compile and live-fork function coverage | Reviewed GitHub workflow definitions and repository policy | D: abstract first increment, no deployable suite/counterparts; no compatible merchant-specific workflow established |

## 3. Integration ownership and subtractive review

| Responsibility | Existing owner / proposed owner | Disposition |
|---|---|---|
| LP principal, vault shares, reward distribution | Existing RewardVault, Strategy, Accountant, Convex sidecars | Retain byte-for-byte; do not duplicate |
| Vault routing and optimized boost allocation | Existing OnlyBoostAllocator | Retain now; future surgical reservation constraint required in every allocation path |
| Native voting delegation and gauge-share balances | Native f(x) VotingEscrowProxy and SharedLiquidityGauge | Retain; no parallel voting-power ledger |
| Sharing authorization | Same existing primary locker, via only two state-specific commands | Proposed narrow command interface; no arbitrary call surface added |
| Business terms, price, reservations, claims entitlement | Merchant | One lease record and one authoritative pricing/accrual calculation; v1 still holds per-lease rate snapshots, to be replaced by the v2 accountant |
| Actual FXN receipts, LP collateral/vault shares | Escrow | Proposed authoritative custody balances; merchant reads paid amount, no duplicate paid ledger |
| Admin authority | Existing ProtocolController.allowed | Reused, no new owner role/state |
| Reentrancy protection | Vendored OZ transient guard, Cancun profile | Retained for merchant lifecycle external calls; escrow independent guard to be assessed |

Subtractive review performed during drafting: reused the native controller and existing interfaces instead of new copies; reused a capacity snapshot instead of repeated gauge supply/ve reads; used a single piecewise curve and area calculation; consolidated pay/close accrued rent into one loop; separated first/next epoch billing; packed configuration into one storage word and paired addresses with 64-bit timestamps/fee; retained only one active-list removal path (swap-and-pop). No fallback oracle, catch-and-continue, generic router, arbitrary execution, upgrade system, redundant token custody or test-only production function added. Fee WAD fits uint64 under the specified 80% upper limit. Source-level packing does not establish measured gas savings.

Exact capacity identity: `own + nativeShared + sum(max(allocation_i - acceptedBalance_i,0))`. The native aggregate already includes accepted actual balances. If a beneficiary has not accepted our sharing, its entire allocation is still reserved. An expired, unclosed lease remains reserved. The native gauge gives no per-lease deposit notification to merchant; therefore the exact unused calculation currently enumerates active leases. Gas scalability of this view, especially when called within the allocator, is unresolved and must be measured before deployment. Replacing it with `max(sum allocations, sum deposits)` is not equivalent when some customers overuse and others underuse. No arbitrary customer-count cap chosen.

## 4. Production reuse and ABI evidence

- The uploaded base is the user's explicit production-derived starting point. Source files inspected: `ProtocolContext.sol`, `ProtocolController.sol`, `RewardVault.sol`, `Allocator.sol`, `integrations/fxn/FXNStrategy.sol`, `integrations/fxn/OnlyBoostAllocator.sol`, `interfaces/IFxn.sol`, `interfaces/IBalanceProvider.sol`, `interfaces/IProtocolController.sol`, vendored `Math`, `IERC20Metadata` and transient guard.
- The v4 vault deposit is 1:1 share issuance; rewards are separate claims. Future escrow must use the actual RewardVault behavior rather than assuming a compounding vault.
- [SharedLiquidityGauge, exact pinned upstream source](https://github.com/AladdinDAO/aladdin-v3-contracts/blob/981f766c01a2b7aee01d912020a23b21cb658200/contracts/voting-escrow/gauges/liquidity/SharedLiquidityGauge.sol): confirms `sharedBalanceOf`, `getStakerVoteOwner`, `toggleVoteSharing`, `acceptSharedVote`, and live aggregate updates. Native toggle is not an idempotent share/cancel command.
- [LiquidityGauge, same revision](https://github.com/AladdinDAO/aladdin-v3-contracts/blob/981f766c01a2b7aee01d912020a23b21cb658200/contracts/voting-escrow/gauges/liquidity/LiquidityGauge.sol): confirms restricted `user_checkpoint` and conditional `kick`. Required successful checkpoint after cancellation cannot be assumed for all recipients.
- Existing-market reuse search: [StakeDAO vlSDT integration](https://docs.stakedao.org/developers/vlsdt), [StakeDAO deployed addresses](https://docs.stakedao.org/addresses), [Paladin Warden marketplace](https://docs.paladin.vote/warden-boost/boost-market), [Warden v2 source repo](https://github.com/TreveeXYZ/Warden-v2), [StakeDAO audit index](https://github.com/stake-dao/audits). These markets sell voting-power delegation rather than the specified gauge-specific paid LP reservation plus collateral, dynamic epoch-rent and revocation scheme. Configuration alone is not established as sufficient. Actual deployed marketplace source and contract-specific TVL/audit coverage were not fully verified; do not claim exhaustive production-base qualification. Existing native gauge and OnlyBoost suite remain unchanged; new commercial behavior is an add-on.
- New merchant-to-holder and merchant-to-escrow interfaces are proposals, not verified deployment ABIs. Final implementation must reconcile them to real source/artifacts and qualify them on Ethereum fork. Existing local interfaces inspected; no current deployment-time counterpart addresses/ABI are asserted verified by this increment.

## 5. Escrow design handoff (not source implementation)

Merchant owns all pricing, liabilities, collateral requirement, lease state, eligibility, penalty and settlement calculations. Escrow holds FXN receipts and LP/vault shares, pulls directly from payer on the merchant's instructions, and returns assets only to the recorded entitled recipient. The merchant does not hold funds in transit or have unrestricted token-transfer power. Under v2, the escrow also has the narrow ability to transfer forfeited vault shares or LP collateral in kind to the designated CurveYield multisig, subject to independently enforced disposition and release requirements. The concrete escrow should independently verify authorized merchant, unique lease/custody binding, exact supported token/vault association, actual receipts, custody liability and allowed recipient, no principal double release, and native revocation/required working-balance update before release. It should not recompute commercial pricing or maintain a second full lease ledger. Actual escrow release ABI must be designed after final settlement terms; no generic rescue/sweep of user principal or arbitrary execution proposed.

The two holder commands must be state-specific, not blind toggles, must execute as the same primary locker address used by vault strategy, and must have no public arbitrary-target execution authority. The actual holder/module implementation is separate from this increment.

## 6. Open design decisions and verification gaps

1. **Cap semantics:** draft interprets configured cap as a combined utilization cap. Prior spec expressly leaves combined vs external-only cap open. No production policy selected here.
2. **Collateral pricing snapshot:** v1 prices before collateral deposit, then reserves and checks capacity again after funding; whether a purchase's own collateral affects that purchase's price remains unconfirmed.
3. **Existing sharing:** one active lease per gauge/beneficiary; an already accepted, non-merchant share from this locker is not silently converted into a new lease. Migration/conversion policy is open. Permissionless expiry processing is a draft choice; no recipient payout to keeper.
4. **Epoch rates:** exact FXN-only reward-rate source and authenticated past midpoint observations remain to be implemented in the v2 accountant; current v1 `_observeRate` remains abstract. Zero rate distinguished from missing rate. Rate units explicitly documented.
5. **Cancellation:** native kick is conditional; successful revocation alone is not proof of successful required update. No weakening of no-release requirement. The concrete checkpoint/settlement hooks remain abstract. The open issue applies to expired, early-cancelled and liquidated leases.
6. **Refund:** no default invented; refund percentage passed explicitly, currently reads config at settlement (not a finalized per-lease policy). Final rate-reconciliation credit vs early-cancel unused time refund, renewal and extension tranche treatment outstanding.
7. **Excess/overdue:** duration and sampling policy, nonduplicated charges, FXN/LP valuation, partial deductions and principal/yield distinction outstanding. The v2 in-kind forfeiture decision removes the liquidation swap/slippage dependency. Thresholds 90% excess and 85% overdue retained in checklist, not implemented.
8. **Allocator:** the current allocator includes manual weights, locker-only mode and no-sidecar fallback paths that bypass optimized allocation. A future surgical change must protect paid reservations on all relevant paths, including rebalances; merely adding to optimized `lockerOther` is insufficient.
9. **Scalability and asset migration:** exact `reservedUnused` linear gas growth and how to migrate a pinned holder/active leases require review. No new arbitrary limits or migration infrastructure imposed.
10. **Compilation/qualification:** inspected `Smart-Contracts/AGENTS.md` (prohibits local compilation/dependency downloads), current Smart-Contracts main and sdfxn-onlyboost-v1 workflow inventory, and `Contract-Automation/.github/workflows/sdfxn-interactive-fork.yml`. That workflow is bound to the old v3 input at commit `28748d66691b6b5df74d2e52bd7c476b1b1b8723`, SHA-256 `1e4a57eb9bdf13b724423cead1aa331c08f7477fda47de8d3929a930c729c0c7`, and starts a three-hour interactive fork. It does not compile or exercise this merchant. The draft lacks concrete escrow/holder/rate/checkpoint/settlement implementations and cannot be deployed as-is. No workflow started, no fabricated qualification. Rule 9 remains unfinished. Runtime bytes, creation bytes, deployment gas, execution gas and function coverage are all UNKNOWN. No baseline merchant existed to compare.

## 7. Process record and final static preservation check

Solidity Engineering coordinator and Development, DeFi Integration, Architecture Consolidation, Specification Compliance, Security Analysis, Bytecode/Gas Optimization and Foundry Compilation skills were opened, plus the compile/measurement runbook. Scope of security review was defensive design/invariants, not an exploit reproduction. Before writing: mapped source, requirement ownership and native capabilities. During writing: performed the reductions and explicit failure handling above. After writing: re-read final source and mapped each item in the checklist; verified original package member hashes and additive overlay paths. No compiler, gas test, deployment or independent audit result claimed. The draft is deliberately not a production release.
