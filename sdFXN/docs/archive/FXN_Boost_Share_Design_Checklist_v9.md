# FXN Boost Share — design checklist v9

**Scope:** Implement the verified Ethereum collateral valuation reads in the accountant only. Supersedes v8, which is preserved in archive. All other v8 requirements and open decisions remain applicable. No new production contract, custody path, or per-lease storage.

| Requirement | Implementation and verification |
|---|---|
| Stable LP value in FXN | `get_virtual_price()` × remaining LP / OmniRouter FXN→USDC WAD rate. Uses the specified USD parity assumption. Deployed router ABI and rate units verified; route is not configured, so a positive stable-collateral valuation currently cannot complete. No oracle fallback. |
| FXN-containing LP value | Read exactly one LP's single-coin FXN withdrawal quote; scale by remaining LP. Signed `int128` selector (kind 2), unsigned `uint256` selector (kind 3). Exact live read results below. |
| One authoritative valuation | `_collateralValueFXN` now implements the native reads and removes the abstract `_valuationInputs` hook. `_reason` no longer forwards an unused lease ID. Escrow and merchant unchanged. |
| Pool identity | Existing packed `Pool.kind` distinguishes two native quote ABIs. No new state slot or constructor argument. Configured pool/coin identity and 18-decimal LP/FXN assumptions must be verified for each eligible gauge. |
| Existing lifecycle | No changes to fee math, thresholds, atomic opening/closing, or custody. Zero principal still avoids external valuation calls. |

## Read-only Ethereum observations (2026-12-10)

| Pool | Address | Verified native read | Result |
|---|---|---|---:|
| FXN/sdFXN | `0x28ca243dc0ac075dd012fcf9375c25d18a844d96` | `calc_withdraw_one_coin(1e18,int128(0))` | 988752015003886242 FXN wei |
| FXN/cvxFXN | `0x1062fd8ed633c1f080754c19317cb3912810b5e5` | `calc_withdraw_one_coin(1e18,int128(0))` | 1010296932762208470 FXN wei |
| ETH/FXN | `0xc15f285679a1ef2d25f53d4cbd0265e1d02f2a92` | `calc_withdraw_one_coin(1e18,uint256(1))` | 23937658935707094506 FXN wei |
| GHO/fxUSD | `0x74345504eaea3d9408fc69ae7eb2d14095643c5b` | `get_virtual_price()` | 1016313521239725489 USD WAD |
| USDC/fxUSD | `0x5018be882dcce5e3f2f3b0913ae2096b9b3fb61f` | `get_virtual_price()` | 1019026919962861635 USD WAD |

FXN coin indices and 18-decimal LP units checked for the two FXN derivative pools and two stable pools. ETH/FXN LP token `0xe06a65e09ae18096b99770a809ba175fa05960e2` reports the pool as its `minter()`. The ETH/FXN token/pool separation is intentional.

[Verified OmniRouter](https://etherscan.io/address/0xa4a533025fef8d3446e7cb8a434824e1ee865b00#code) exposes `price_oracle(address,address)` with 1e18 whole-token normalization, and `routeLength(FXN,USDC)` returned 0. Live FXN→USDC oracle reads returned contract revert `0x6b688b0a`. FXN→fxUSD, FXN→WETH, and WETH→USDC are likewise unconfigured. Route configuration and stable oracle functionality are deployment dependencies, not claimed complete. USDC as USD-parity denomination is an explicit integration choice. No public transaction or route change.

## Remaining

Excess-duration attribution and unused-prepayment split are still abstract. Interim taxation, extensions, renewal, holder/allocator, verifier, full native lifecycle and exact integrated gas qualification remain unfinished. This source increment is not production-qualified. Retain the exact prior source compile and gas evidence for its original revision; recompile this changed revision before relying on it.
