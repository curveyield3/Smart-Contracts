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
