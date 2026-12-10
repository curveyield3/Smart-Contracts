# FXN Boost Share — design checklist v7

**Scope:** Add three durable pre-lease beneficiary observations to the existing accountant (v3 source increment), update specification v4. No merchant, escrow, or underlying OnlyBoost source changes. Prior checklist v6 is preserved intact in `docs/archive/`; all unchanged requirements and open items remain applicable. Source review only, not compiled or qualified.

## Before / during / after

| Requirement | Implementation | Review result |
|---|---|---|
| Durable pre-lease LP deposit total | `Lease.preleaseDepositTotal` receives existing opening `balanceOf(beneficiary)` read; same value initializes mutable `deposited` | One native LP read, original field never reassigned; subsequent `check` changes only `deposited` |
| Durable pre-lease working-balance rate | `Lease.preleaseWorkingBalanceRate`, WAD-scaled `workingBalanceOf / preleaseDepositTotal`, `uint64` stored beside timestamps | Native working balance bounded by LP balance; zero-deposit case avoids division and uses zero sentinel with original deposit amount |
| Actual voting-escrow balance | `Lease.preleaseVeFXN` uses `IBalanceProvider(g.ve()).balanceOf(beneficiary)` | Deployed gauge `ve()` returns voting escrow with symbol veFXN; raw native balance rather than delegated/adjusted ve power. Interpreted user ticker veFXS as veFXN because this is an FXN lease; no unrelated Frax token read |
| Capture before boost starts | `open` called by existing merchant before `_receiveAssets` and `HOLDER.shareBoost` | Capture tied to gauge beneficiary, not payer; no extra setter, storage map or duplicate ledger |
| Preserve observations until closure | Existing `openLease` returns extended `Lease`; existing deletion at `_close` removes these fields with all other open state | No changes to mutable compliance observations, reservations, pricing, or settlement math; no permanent snapshot storage after closure |
| Properly verify removal without stripping legitimate boost | Specification v4 requires live entitlement check in addition to historical observations; distinguish `KickNotNeeded` from genuine stale boost, and allow native update paths | Design recorded; merchant/accountant closure integration still incomplete. Do not treat historical rate as a fixed cap, or a zero balance or epoch boundary as proof for every user |

## Evidence and scope

- Native `SharedLiquidityGauge` implementation at `0xf62f458d2f6dd2ad074e715655064d7632e136d6` exposes `ve()`, `workingBalanceOf(address)`, and `balanceOf(address)`. Example live gauge `0x5b1D12365BEc01b8b672eE45912d1bbc86305dba` returns native escrow `0xec6b8a3f3605b083f7044c0f31f2cac0caf1d469`, whose `symbol()` returned `veFXN`. Explorer verified `balanceOf(address)` returns uint256. Native source at AladdinDAO/aladdin-v3-contracts commit `981f766c01a2b7aee01d912020a23b21cb658200`. Existing v4 `IBalanceProvider` interface reused. No native source changes.
- Struct ABI output of `openLease` changes; inputs and selector unchanged. Merchant and escrow already use the same imported accountant `Lease` type. This is an undeployed development increment; no upgrade/migration of existing live state authorized. Two extra full storage slots and a packed uint64 field expected from Solidity layout; no measured gas or bytecode claims.
- Only accountant source updated, plus specification/checklist versioning. Production base unchanged; no new dependencies beyond existing v4 interface and verified native getters. Full compilation and fork qualification remain outstanding: the suite still has abstract financial/cancellation hooks, and existing interactive workflow is pinned to older inputs. No tests, compilation, public transactions, or workflow mutations were performed in this increment. Retain all unresolved v6 items.
