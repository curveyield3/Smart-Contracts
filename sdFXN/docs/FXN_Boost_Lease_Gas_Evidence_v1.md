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
