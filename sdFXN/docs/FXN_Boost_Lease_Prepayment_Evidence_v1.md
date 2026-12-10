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
