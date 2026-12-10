# IPOR vault repair checklist — v2

Scope: Ethereum cyWBTC (0x45849CE33dd49dB664D37af44D0E0aa3d3Dd61de) and Katana cyvbWBTC (0xBfC4f3E84637c67dbA95B856fcB1a4D98dbdcd3e). Katana is the user's correctly configured same-strategy reference; compare actual chain-specific implementation and configuration, do not blindly transplant economics. Preserve the existing PlasmaVaults, deposits, share supply, intentional strategy behavior, fees and accepted market IDs unless evidence demonstrates a defect. All balance fuses for both affected vaults must be remade; reuse official IPOR implementations/patterns wherever possible. IPOR is the sole authority for privileged vault operations. No unrelated rewrites.

## 1. Evidence and reference
- [ ] Inventory both live vaults at identified blocks: addresses, clone implementation/base, exact runtime hashes, compiler/ABI, active action/balance fuses, market IDs, substrates, dependency graphs, instant queue/parameters, hooks, access roles/delays, oracle sources, withdrawal/rewards managers, fees, limits, and current economic positions.
- [ ] Collect explorer-verified source for all live vault-specific contracts and relevant native dependencies; preserve original files, verification metadata and hashes. Mark missing/truncated sources explicitly.
- [ ] Compare Katana working configuration against Ethereum; reconcile source version drift and chain-specific dependencies.
- [x] Study the relevant official Fusion integration standards and local IPOR skills, recording source URLs and deployed-version differences in the source index and repair design. Full documentation review is not asserted.
## 2. Contract architecture
- [ ] Remake the FXMint LTV manager to conform to native IPOR execution/authority; preserve each chain's actual borrowing, repayment, rebalancing, scheduled-withdrawal and LTV behavior.
- [ ] Remake **all balance fuses** for both vaults; map every asset and liability to one accounting owner, preserve accounting units, rounding and pricing.
- [ ] Keep FXMint NFT net-equity accounting as a distinct responsibility; create a dedicated instant-withdrawal balance fuse. Deduct any separately recognized liquidity from NFT net equity so total NAV is not inflated.
- [ ] Create a dedicated instant-withdrawal action fuse, matching the liquidity balance fuse's market ID; remove obsolete queue registration from manager; preserve actual existing safe withdrawal semantics, not Ethereum-specific assumptions on Katana.
- [ ] Verify appropriate market ID and frontend recognition; retain existing market 7 token accounting and accepted IDs unless evidence warrants change. Do not double-count idle underlying or misclassify non-underlying idle balances.
- [ ] Correct confirmed Ethereum Convex no-personal-vault zero-balance behavior if present in live source; examine Katana equivalent only if applicable.
- [ ] Maintain existing roles, custody, fee logic, protocol one-operation constraints and dependent interfaces; no new privilege outside IPOR.
## 3. Configuration
- [ ] Inventory and preserve all surviving complete substrate lists, graphs, price feeds, roles, limits, prehooks and rewards.
- [ ] Register correct replacement fuses; configure dedicated instant queue and parameters; update mutually dependent accounting refresh paths and all necessary manager references; refresh affected market caches atomically.
- [ ] Compare NAV/PPS, supply, positions and fees before/after, accounting for only documented rounding and actual realized costs.
## 4. Qualification and deployment
- [ ] Review minimal source diff and exact ABIs; compile through existing GitHub workflow.
- [ ] Perform only authorized targeted live-state fork qualification, including deposits, leverage, liquidity reporting, instant and scheduled exits, rebalancing, rewards, and preservation of access/economic boundaries.
- [ ] Deploy qualified contracts only with required execution approvals; verify explorer sources; prepare authorized Safe configuration proposals, check actual execution and final configuration.
- [ ] Verify frontend instant liquidity and portfolio classification for both vaults and confirm no NAV distortion.
 
Status: source reconstruction and architecture review advanced on 2026-12-10. The Ethereum v69 baseline is now hash-verified in full (31 Solidity units + original compiler profile, 11/11 explorer primary source matches). Katana exact custom strategy and nested feed sources remain outstanding; inventory also requires full role and position/price closure. Do not treat partial progress as acceptance. See [repair design and progress](REPAIR_DESIGN.md). No replacement contracts compiled or deployed. This folder is shared repair evidence, not a replacement for existing production source directories. Existing working Katana behavior is the baseline.
