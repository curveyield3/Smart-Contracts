#!/usr/bin/env bash
# All writes are scoped by a literal loopback RPC to a fresh, pinned Anvil.
set -Eeuo pipefail
trap 'printf "Anvil qualification stopped at line %s (status %s)\\n" "$LINENO" "$?" >&2' ERR
readonly local_rpc=http://127.0.0.1:18547
height=26600221
expected=0xa4a98161efc4831d2f05291d3fcae401d9c771ef5ad47143c8a958dc6070076d
if cast chain-id --rpc-url "$local_rpc" >/dev/null 2>&1; then exit 1; fi
anvil --host 127.0.0.1 --port 18547 --fork-url "${ETH_FORK_RPC:?}" --fork-block-number "$height" \
  --chain-id 1 --silent >"${RUNNER_TEMP:?}/cywbtc-anvil.log" 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for retry in {1..35}; do
  if cast chain-id --rpc-url "$local_rpc" >/dev/null 2>&1; then break; fi
  kill -0 "$pid"
  sleep 1
done
observed=$(cast rpc --rpc-url "$local_rpc" eth_getBlockByNumber 0x195e31d false | jq -r '.hash')
printf 'Loopback fork header %s: %s\n' "$height" "$observed"
test "$observed" = "$expected"
v=0x45849ce33dd49db664d37af44d0e0aa3d3dd61de
safe=0x47623c62f281807d615eeb4a2ceee9d97f9d3c49
old=0x4cc90788595992917f2c0177a8f83ba90f911fc8
old_action=0xc50ecef96d6ffe39c9424b364418a00e8f87080c
old_convex=0x5b27faf11abbbb814160364690177c7be6b1a9e0
old_harvest=0x817fbed2548b2ec7c01d8976dd32b7a88372eca6
old_migrate=0x8131a05c7480d80092feb847c911b230dfb39d33
fxn=0x365accfca291e7d3914637abf1f7635db165bb09
wm=0xbd48c3b8e4368dc97c27b2206a6c79fa3c9e16b8
access=0x63de0303fddf536c775c1006b8c8395333658b3f
oracle=0xf6b4484a3e1d727059a930ed9972e125bf8d6901
pool=0xab709e26fa6b0a30c119d8c55b887ded24952473
pm=0x250893ca4ba5d05626c785e8da758026928fcd24
wbtc=0x2260fac5e5542a773aa44fbcfedf7c193bc2c599
fxusd=0x085780639cc2cacd35e474e71f4d000e2405d8f6
fxsp=0x65c9a641afceb9c0e6034e558a319488fa0fa3be
fxsp_act=0x1ab18e86582ba37f52365023526093efd381dd8a
gauge=0x215d87bd3c7482e2348338815e059de07daf798a
booster=0xaffe966b27ba3e4ebb8a0ec124c7b7019cc762f8
registry=0xdb95d646012bb87ac2e6cd63eab2c42323c1f5af
swap=0xa301d6f34f2c8399e8564681cf675999cc1f1584
router=0xa4a533025fef8d3446e7cb8a434824e1ee865b00
usdc=0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48
erc20=0x9cb7d0f6c61ced1d3373f2332f9afc47d6b7c745
donor=0x7f86bf177dd4f3494b841a37e810a34dd56c829b
fxn_donor=0xc15f285679a1ef2d25f53d4cbd0265e1d02f2a92
fxusd_donor=0x5018be882dcce5e3f2f3b0913ae2096b9b3fb61f
user=0x000000000000000000000000000000000000b001
keeper=0x000000000000000000000000000000000000b002
zero=0x0000000000000000000000000000000000000000
rpc() { cast rpc --rpc-url "$local_rpc" "$@"; }
call() { cast call --rpc-url "$local_rpc" "$@"; }
one() { call "$@" | awk 'NR == 1 {print $1}'; }
tx() {
  local actor=$1 receipt; shift
  receipt=$(cast send --rpc-url "$local_rpc" --unlocked --from "$actor" --gas-limit 18000000 --json "$@")
  jq -c '{transactionHash,blockNumber,gasUsed,status}' <<<"$receipt" >>out/staged-fork-receipts.ndjson
  if ! jq -e '.status == "0x1"' <<<"$receipt" >/dev/null; then
    printf 'Fork transaction failed: %s\n' "$*" >&2
    cast run --rpc-url "$local_rpc" "$(jq -r '.transactionHash' <<<"$receipt")" >&2 || true
    return 1
  fi
  echo "$receipt"
}
create() {
  local name=$1 code data; shift
  code=$(forge inspect "$name" bytecode)
  if [ "$#" -gt 0 ]; then data=$(cast abi-encode "$@"); code+="${data#0x}"; fi
  tx "$safe" --create "$code" | jq -er '.contractAddress'
}
for actor in "$safe" "$donor" "$fxn_donor" "$fxusd_donor" "$user" "$keeper"; do
  rpc anvil_impersonateAccount "$actor" >/dev/null
  rpc anvil_setBalance "$actor" 0x56bc75e2d63100000 >/dev/null
done
: >out/staged-fork-receipts.ndjson
echo "Deploying exact candidate bytecode on loopback"
feed=$(create FxSPNavPriceFeedEthereum)
act=$(create FXMintActionFuse 'f(address,address,address,address)' "$pool" "$pm" "$wbtc" "$v")
bal=$(create FXMintBalanceFuse 'f(address,address,address,address)' "$v" "$pool" "$wbtc" "$fxusd")
sb=$(create FxSPCurveBalanceFuse 'f(uint256)' 16)
cb=$(create ConvexFXGaugeBalanceFuse 'f(uint256,address)' 17 "$registry")
ca=$(create ConvexFXGaugeSupplyFuse 'f(uint256,address,address)' 17 "$booster" "$registry")
ltv=$(create FXMintLTVManager \
  'f((address,address,address,address,address,address,address,address,address,address,address,address,address,address,address,address),uint256)' \
  "($v,$safe,$bal,$pool,$pm,$wbtc,$fxusd,$act,$fxsp_act,$fxsp,$ca,$gauge,$swap,$router,$usdc,$wm)" \
  "$(one "$old" 'targetLtvWad()(uint256)')")
instant=$(create FXMintInstantWithdrawFuse 'f(address,address)' "$v" "$ltv")
harvest=$(create cyWBTCHarvestFuse 'f(address,address,address,address)' "$ltv" "$ca" "$swap" "$fxn")
migrate=$(create cyWBTCMigrateFuse 'f(address,address,address,address,address,address)' "$ltv" "$harvest" "$ca" "$usdc" "$safe" "$swap")
dispatch=$(create cyWBTCPublicActionFuse 'f(address,address)' "$ltv" "$harvest")
tag=$(one "$act" 'RISK_MANAGER_SUBSTRATE_TAG()(uint96)')
risk=$(python3 -c 'import sys; print(f"0x{(int(sys.argv[1])<<160)|int(sys.argv[2],16):064x}")' "$tag" "$ltv")
echo "Installing native fork configuration"
tx "$safe" "$oracle" 'setAssetsPriceSources(address[],address[])' "[$fxsp]" "[$feed]" >/dev/null
tx "$safe" "$v" 'grantMarketSubstrates(uint256,bytes32[])' 49 "[$(cast abi-encode 'f(address)' "$pool"),$risk]" >/dev/null
tx "$safe" "$v" 'addFuses(address[])' "[$act,$ca,$ltv,$instant,$harvest,$migrate]" >/dev/null
for entry in "7:$erc20" "16:$sb" "17:$cb" "49:$bal"; do
  tx "$safe" "$v" 'addBalanceFuse(uint256,address)' "${entry%:*}" "${entry#*:}" >/dev/null
done
tx "$safe" "$v" 'configureInstantWithdrawalFuses((address,bytes32[])[])' "[($instant,[$(cast abi-encode 'f(uint256)' 0)])]" >/dev/null
tx "$safe" "$access" 'grantRole(uint64,address,uint32)' 800 "$user" 0 >/dev/null
tx "$safe" "$access" 'grantRole(uint64,address,uint32)' 200 "$ltv" 0 >/dev/null
tx "$safe" "$access" 'grantRole(uint64,address,uint32)' 1000 "$ltv" 0 >/dev/null
# These guards protect live state in a future configuration. In this pinned
# replay the old manager has no pending user, no released shares, no fxSP request.
test "$(one "$old" 'pendingRequest()(address,uint256,uint256,uint256,uint256,uint256,uint256,uint8)')" = "$zero"
test "$(one "$wm" 'getSharesToRelease()(uint256)')" = 0
test "$(one "$fxsp" 'redeemRequests(address)(uint128,uint128)' "$v")" = 0
tx "$safe" "$v" 'removeFuses(address[])' "[$old,$old_action,$old_convex,$old_harvest,$old_migrate]" >/dev/null
tx "$safe" "$access" 'revokeRole(uint64,address)' 200 "$old" >/dev/null
tx "$safe" "$access" 'revokeRole(uint64,address)' 1000 "$old" >/dev/null
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 200 "$old")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$old")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 200 "$dispatch")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$dispatch")" = false
# Dust-share cleanup on a separate snapshot of the pre-deposit configuration.
# Supply and the original owned NFT are unchanged; cover its real tiny debt.
m_snapshot=$(rpc evm_snapshot | jq -r '.')
m_receipts=$(wc -l < out/staged-fork-receipts.ndjson)
test "$(one "$v" 'totalSupply()(uint256)')" -lt 2000000
fee_wbtc_before=$(one "$wbtc" 'balanceOf(address)(uint256)' "$safe")
tx "$fxusd_donor" "$fxusd" 'transfer(address,uint256)' "$v" 3000000000000000000 >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($migrate,$(cast calldata 'migrate()'))]" >/dev/null
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$safe")" -gt "$fee_wbtc_before"
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$v")" = 0
readarray -t cleared < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' 1005 | awk '{print $1}')
test "${cleared[0]}" = 0 && test "${cleared[1]}" = 0
rpc evm_revert "$m_snapshot" | jq -e '. == true' >/dev/null
sed -i "$((m_receipts+1)),\$d" out/staged-fork-receipts.ndjson
echo 'Rebound dust-share migration settled the existing position and paid the configured receiver.'
tx "$donor" "$wbtc" 'transfer(address,uint256)' "$user" 10000000 >/dev/null
tx "$user" "$wbtc" 'approve(address,uint256)' "$v" 10000000 >/dev/null
tx "$user" "$v" 'deposit(uint256,address)' 10000000 "$user" >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($ltv,$(cast calldata 'rebalanceUp(uint256)' 0))]" >/dev/null
test "$(one "$ca" 'stakedBalanceOf(address)(uint256)' "$v")" != 0
# Smoke-test the authorized maintenance path on actual staked holdings while
# keeping the standalone staged-exit scenario unchanged.
snapshot=$(rpc evm_snapshot | jq -r '.')
before_fxn=$(one "$fxn" 'balanceOf(address)(uint256)' "$v")
before_wbtc=$(one "$wbtc" 'balanceOf(address)(uint256)' "$v")
tx "$safe" "$v" 'execute((address,bytes)[])' "[($harvest,$(cast calldata 'harvest()'))]" >/dev/null
after_fxn=$(one "$fxn" 'balanceOf(address)(uint256)' "$v")
test "$after_fxn" -gt "$before_fxn"
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$v")" = "$before_wbtc"
rpc evm_revert "$snapshot" | jq -e '. == true' >/dev/null
sed -i '$d' out/staged-fork-receipts.ndjson
echo 'Sub-satoshi harvest retained claimed FXN; old roles and fuses retired on the fork.'
h_snapshot=$(rpc evm_snapshot | jq -r '.')
h_receipts=$(wc -l < out/staged-fork-receipts.ndjson)
old_collateral=$(one "$pool" 'getPosition(uint256)(uint256,uint256)' 1005)
tx "$fxn_donor" "$fxn" 'transfer(address,uint256)' "$v" 1000000000000000000 >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($harvest,$(cast calldata 'harvest()'))]" >/dev/null
test "$(one "$fxn" 'balanceOf(address)(uint256)' "$v")" = 0
new_collateral=$(one "$pool" 'getPosition(uint256)(uint256,uint256)' 1005)
python3 -c 'import sys; assert int(sys.argv[2]) > int(sys.argv[1])' "$old_collateral" "$new_collateral"
rpc evm_revert "$h_snapshot" | jq -e '. == true' >/dev/null
sed -i "$((h_receipts+1)),\$d" out/staged-fork-receipts.ndjson
echo 'Regular harvest swapped real FXN and increased FXMint collateral.'
tx "$safe" "$v" 'transfer(address,uint256)' "$user" "$(one "$v" 'balanceOf(address)(uint256)' "$safe")" >/dev/null
tx "$user" "$wm" 'requestShares(uint256)' "$(one "$v" 'balanceOf(address)(uint256)' "$user")" >/dev/null
tx "$user" "$v" 'approve(address,uint256)' "$ltv" "$(one "$wm" 'requestInfo(address)(uint256,uint256,bool,uint256)' "$user")" >/dev/null
pending() { call "$ltv" 'pendingRequest()(address,uint256,uint256,uint256,uint256,uint256,uint256,uint8)' | awk '{print $1}'; }
advance() { tx "$keeper" "$dispatch" 'fulfillScheduledWithdrawal(address)' "$user" >/dev/null; }
advance
readarray -t before < <(pending)
test "${before[0],,}" = "$user"
test "${before[5]}" != 0
test "${before[7]}" = 0
test "${before[3]}" != 0
id=${before[2]}
rpc evm_setNextBlockTimestamp "$((before[6]+2))" >/dev/null
for n in {1..8}; do
  advance
  readarray -t state < <(pending)
  printf 'Advance %s: pending=%s stage=%s debtReduction=%s\n' "$n" "${state[0]}" "${state[7]}" "${state[3]}"
  if [ "${state[0],,}" = "$zero" ]; then break; fi
done
test "${state[0],,}" = "$zero"
test "$n" -ge 2
test "$(one "$v" 'balanceOf(address)(uint256)' "$user")" = 0
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$user")" != 0
readarray -t result < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' "$id" | awk '{print $1}')
test "${result[0]}" = 0
test "${result[1]}" = 0
jq -se 'map(.blockNumber)|length == (unique|length)' out/staged-fork-receipts.ndjson >/dev/null
echo "Unfunded FXMint exit finished after $n individually mined advances; shares, collateral and debt cleared."
