# FXMint instant-liquidity accounting split — v2 candidate

This package is an isolated, **not yet deployed** accounting split. It preserves IPOR's standard market 7 ERC20 balance fuse, which excludes underlying WBTC and only counts held ERC20s.

- Market **49** continues hosting the functional `FXMintLTVManager` instant-withdrawal fuse and the FXMint action fuse. Its new FXMint balance-fuse instance returns **USD value of WBTC releasable immediately** through the manager's one-operation, no-debt-repayment path.
- A **second IPOR-approved, distinct market ID** (not yet assigned) hosts an instance of the *same* `FXMintBalanceFuse` with its constructor `marketId_` set to that ID. It returns **total net position USD value minus the liquid component**. No additional token is minted or moved.
- Combined FXMint market USD values equal the original net collateral-minus-debt valuation exactly; both positions are read against the same fxMINT NFT, but their accounting outputs do not overlap.
- `maxInstantWithdrawableWbtc()` is read-only and gives a conservative upper quote based on the same target LTV, rounding, withdrawal fee and pre-funding ratio as `instantWithdraw`. It excludes idle WBTC, which the PlasmaVault already counts. A quote is not an execution guarantee under asynchronous upstream state, pauses, or changed fees.
- Contract **interfaces and execution pathways are preserved** for all existing functions. The added view selector is not used by IPOR's frontend directly: it is consumed by the market 49 balance fuse so that configured instant-withdrawal market valuation reflects liquid position value.
- The manager remains `MARKET_ID=49`. Moving it to market 7 would advertise unrelated FXUSD, USDC and FXN assets as instant WBTC liquidity without providing a route to withdraw them and risks double accounting.
- The new market ID must be assigned/approved before deployment; there is no authorized numeric production ID. The candidate leaves it a constructor parameter. Never use an arbitrary test ID in production.
- Configuration requires (1) grant fxMINT pool substrate for both markets (49 currently empty in live state), (2) register balance-fuse market 49 and the residual market, (3) add dependency graph edge 49 → residual market (and preserve 49 → 7 and all existing edges), and (4) refresh both balances in the same transaction. The instant queue remains the manager under 49.
- **Acceptance is pending:** compiler bytecode and gas measurements, a live-fork proof of equal net NAV under nonzero collateral and debt, updater dependency readback, realistic exit-path edge cases, and confirmation of the frontend's precise market aggregation. Production vault and existing helper/fuse references remain unchanged.

No production source is replaced or mainnet transaction broadcast by this source artifact.
