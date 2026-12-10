# Diagnose Vault Frontend Breakdown

Source: <https://chatgpt.com/share/6b19e850-6020-83e8-9d53-004d191c991e>

*Transcription of the three user/assistant exchanges exposed by the shared conversation in Opera. Markdown formatting has been reconstructed from the rendered page. Citation chip labels are preserved; their underlying source URLs were not exposed. The final response's visible suggested follow-ups are included in their displayed order.*

## User

regarding the instant withdraw amount, just adding anything to the ltv manager doesn't do anything.  we need to find out exactly how the ipor vault front end calculates available instant withdrawable liquidity

## ChatGPT

One key finding is already confirmed: **the cyWBTC vault's on-chain `maxWithdraw(address)` is not a liquidity calculation.** It derives a user's withdrawal limit from their shares and withdrawal fees, without consulting FXMint collateral or the instant-withdrawal fuse.

IPOR's vault code uses the configured instant-withdrawal fuses only when an actual `withdraw()` or `redeem()` needs to retrieve underlying assets from markets. The balance fuses independently determine the vault's accounting value. [IPOR Fusion Docs +1]

The missing piece is whether the **Fusion frontend** displays idle assets, `maxWithdraw`, a backend-computed liquidity figure, or a combination. That distinction determines what would actually need changing.

## User

the fusion frontend calculates the value of all assets that are setup with the instantwithdrawal fuse

## ChatGPT

That changes the solution significantly. **If the Fusion frontend calculates instant-withdrawable liquidity by summing the values of markets associated with configured instant-withdrawal fuses, then the balance-fuse accounting is indeed the mechanism we need to address.**

For cyWBTC, the current configuration is:

- `FXMintLTVManager` is the sole instant-withdrawal fuse, with `MARKET_ID = 49`.
- `FXMintBalanceFuse` reports the FXMint position's entire net value: collateral minus debt.
- Only part of that value—or potentially none—can be released instantly without violating your LTV policy.

Consequently, the frontend can classify **the entire FXMint net position value as instantly liquid**, even when the manager correctly refuses the withdrawal.

### The appropriate architecture

We could partition the FXMint position's value between two markets, without double-counting:

| Market | Balance fuse reports | Instant withdrawal? |
| --- | --- | --- |
| FXMint position | Total net position value minus instantly withdrawable value | No |
| FXMint instant liquidity | Collateral value actually releasable under the manager's LTV rules | Yes |

For example, if the position has $10,000 of net equity but only $1,500 can be withdrawn immediately, the two balance fuses would report $8,500 and $1,500 respectively. **Total NAV remains $10,000**, while the frontend sees only $1,500 as instant liquidity.

The instant-withdrawal fuse would have to reference the second market ID. Simply introducing another balance fuse while leaving the manager associated with market 49 would not solve the frontend calculation.

This would require careful integration with IPOR's market registry and the vault's balance-refresh dependencies. It also introduces code and gas overhead, so I wouldn't implement it without comparing a smaller alternative.

**One caveat:** I've verified IPOR's on-chain withdrawal architecture, but haven't independently located the frontend's exact calculation code. Your description supplies the missing frontend behavior; the proposed partition follows from it.

The important conclusion is that **we should not reduce FXMint's total accounting value to represent liquidity**. We need two distinct figures: the full economic value for share pricing and the genuinely instant-withdrawable value for frontend reporting.

## User

this is an excellent solution. lets impliment it. the instant withdrawable liquidity can be accounted for under the erc-20 token market simply as WBTC. i think that means that the fxmintmanager needs to be moved to that market too

## ChatGPT

*Page status: Stopped thinking.*

If you want, I can:

- Design a new balance fuse for instant WBTC liquidity
- Adjust FXMintLTVManager market registration

I found an important constraint in IPOR's actual source: **market 7's standard `ERC20BalanceFuse` explicitly excludes the vault's underlying token, WBTC**, and only counts tokens physically held by the vault. WBTC locked in an FXMint NFT therefore cannot be represented simply by adding WBTC to market 7's substrates. [IPOR Fusion Docs +1]

Moving `FXMintLTVManager` to market 7 alone would be misleading: it would associate instant withdrawals with that market's existing fxUSD, USDC and FXN balances, not the amount of WBTC the manager can actually release.

I'm preserving market 7 and the existing net-value accounting. The safe implementation needs a separate accounting classification for **instantly releasable FXMint collateral**, with the remaining position value reduced by precisely the same amount so total NAV doesn't change.