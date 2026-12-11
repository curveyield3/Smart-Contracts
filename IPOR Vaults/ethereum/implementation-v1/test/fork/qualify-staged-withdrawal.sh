#!/usr/bin/env bash
# All writes are scoped by a literal loopback RPC to a fresh, pinned Anvil.
set -Eeuo pipefail
trap 'printf "Anvil qualification stopped at line %s (status %s)\\n" "$LINENO" "$?" >&2' ERR
readonly local_rpc=http://127.0.0.1:18547
height=26608018
expected=0x6997234a8a6bb9a6b0ab873675f872e402ebc7e9b4d6f73beb2a5eb14924e99d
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
observed=$(cast rpc --rpc-url "$local_rpc" eth_getBlockByNumber 0x1960192 false | jq -r '.hash')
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
old_swap=0xa301d6f34f2c8399e8564681cf675999cc1f1584
swap=0x5b7e4c3a3036159a3e40b34d7879ff167be5bc83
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
readonly create_call=0x9b35af71d77eaf8d7e40252370304687390a1a52
readonly full_multi=0xa238cbeb142c10ef7ad8442c6d1f9e89e07e7761
pending_deploy="$RUNNER_TEMP/cywbtc-deploy-intents.tsv"
: > "$pending_deploy"
create() {
  local name=$1 code args salt hash predicted data
  shift
  code=$(forge inspect "$name" bytecode)
  if [ "$#" -gt 0 ]; then
    args=$(cast abi-encode "$@")
    code+="${args#0x}"
  fi
  salt=$(cast keccak "CYWBTC-ERC20-Accounting-v1:$name")
  hash=$(cast keccak "0xff${safe#0x}${salt#0x}$(cast keccak "$code" | cut -c3-)")
  predicted="0x${hash: -40}"
  test "$(cast code --rpc-url "$local_rpc" "$predicted")" = 0x
  data=$(cast calldata 'performCreate2(uint256,bytes,bytes32)' 0 "$code" "$salt")
  printf '%s\t%s\t%s\n' "$name" "$predicted" "$data" >> "$pending_deploy"
  printf '%s\n' "$predicted"
}
safe_run() {
  local target=$1 calldata=$2 receipt
  receipt=$(tx "$owner" "$safe" 'execTransaction(address,uint256,bytes,uint8,uint256,uint256,uint256,address,address,bytes)' "$target" 0 "$calldata" 1 0 0 0 "$zero" "$zero" "$sig")
  jq -e --arg safe "$safe" --arg topic "$success_topic" 'any(.logs[]; ((.address|ascii_downcase)==$safe and .topics[0]==$topic))' <<<"$receipt" >/dev/null
  printf '%s\n' "$receipt"
}
deploy_group() {
  local stage=$1 raw data receipt name predicted ignored
  raw=$(python3 - "$pending_deploy" "$create_call" <<'PY'
from pathlib import Path
import sys
target=sys.argv[2].removeprefix("0x")
s=""
for line in Path(sys.argv[1]).read_text().splitlines():
    _,_,data=line.split()
    payload=data.removeprefix("0x")
    s+="01"+target+"0"*64+f"{len(payload)//2:064x}"+payload
assert s
print("0x"+s)
PY
  )
  data=$(cast calldata 'multiSend(bytes)' "$raw")
  receipt=$(safe_run "$full_multi" "$data")
  while IFS=$'\t' read -r name predicted ignored; do
    test "$(cast code --rpc-url "$local_rpc" "$predicted")" != 0x
    printf 'CREATE2 %s %s\n' "$name" "$predicted"
  done < "$pending_deploy"
  cut -f1,2 "$pending_deploy" > "out/cywbtc-deploy-$stage-addresses.tsv"
  printf '%s\n' "$data" > "out/cywbtc-deploy-$stage-calldata.txt"
  jq -c --arg stage "$stage" '{stage:$stage,gasUsed,transactionHash}' <<<"$receipt"
  : > "$pending_deploy"
}
owner=0x0b0f96d1d0c9eef6265285f33056ed46eab05825
fee=0x3be66678baac9ec9f2514a2e31b18a186173c15c
max=0xbc2907d76964510a4232878e7ac6e2b18c474efb
multi=0x40a2accbd92bca938b02010e17a5b8929b49130d
multidata=0x8d80ff0a000000000000000000000000000000000000000000000000000000000000002000000000000000000000000000000000000000000000000000000000000002240045849ce33dd49db664d37af44d0e0aa3d3dd61de000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000440c63abc600000000000000000000000000000000000000000000000000000000000000070000000000000000000000009cb7d0f6c61ced1d3373f2332f9afc47d6b7c7450045849ce33dd49db664d37af44d0e0aa3d3dd61de000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000440c63abc6ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff000000000000000000000000bc2907d76964510a4232878e7ac6e2b18c474efb003be66678baac9ec9f2514a2e31b18a186173c15c00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000024490ae210000000000000000000000000000000000000000000000000000e35fa931a000000bd48c3b8e4368dc97c27b2206a6c79fa3c9e16b800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000024daf635de000000000000000000000000000000000000000000000000000e35fa931a000000000000000000000000000000000000000000000000000000000000
for actor in "$owner" "$safe" "$donor" "$fxn_donor" "$fxusd_donor" "$user" "$keeper"; do
  rpc anvil_impersonateAccount "$actor" >/dev/null
  rpc anvil_setBalance "$actor" 0x56bc75e2d63100000 >/dev/null
done
: >out/staged-fork-receipts.ndjson

# Exact production-capable subset: public Safe MultiSend, only the two compatible
# official balance fuses plus deposit/instant-withdraw fees. Do not submit from CI.
echo "Rehearsing only the compatible official balance pair and 40 bp rates"
test "$(one "$safe" 'getThreshold()(uint256)')" = 1
owner_found=$(one "$safe" 'isOwner(address)(bool)' "$owner")
if [[ "$owner_found" != true ]]; then call "$safe" 'getOwners()(address[])'; exit 1; fi
test "$(one "$max" 'MARKET_ID()(uint256)')" = 115792089237316195423570985008687907853269984665640564039457584007913129639935
test "$(one "$erc20" 'MARKET_ID()(uint256)')" = 7
pre_assets=$(one "$v" 'totalAssets()(uint256)')
pre_supply=$(one "$v" 'totalSupply()(uint256)')
pre_request_fee=$(one "$wm" 'getRequestFee()(uint256)')
pre_deposit_fee=$(one "$fee" 'getDepositFee()(uint256)')
pre_withdraw_fee=$(one "$wm" 'getWithdrawFee()(uint256)')
zero_word=$(printf '%064d' 0)
sig="0x000000000000000000000000${owner#0x}${zero_word}01"
subset_snapshot=$(rpc evm_snapshot | jq -r '.')
success_topic=$(cast keccak 'ExecutionSuccess(bytes32,uint256)')
receipt=$(safe_run "$multi" "$multidata")
jq -e --arg safe "$safe" --arg topic "$success_topic" 'any(.logs[]; ((.address|ascii_downcase)==$safe and .topics[0]==$topic))' <<<"$receipt" >/dev/null
test "$(one "$fee" 'getDepositFee()(uint256)')" = 4000000000000000
test "$(one "$wm" 'getWithdrawFee()(uint256)')" = 4000000000000000
test "$(one "$wm" 'getRequestFee()(uint256)')" = "$pre_request_fee"
test "$(one "$v" 'totalAssets()(uint256)')" = "$pre_assets"
test "$(one "$v" 'totalSupply()(uint256)')" = "$pre_supply"
test "$(one "$v" 'isBalanceFuseSupported(uint256,address)(bool)' 7 "$erc20")" = true
test "$(one "$v" 'isBalanceFuseSupported(uint256,address)(bool)' 115792089237316195423570985008687907853269984665640564039457584007913129639935 "$max")" = true
printf 'Official subset preserved NAV=%s and supply=%s; deposit=%s and instant=%s now 4000000000000000; request unchanged=%s\n' "$pre_assets" "$pre_supply" "$pre_deposit_fee" "$pre_withdraw_fee" "$pre_request_fee"
printf '%s\n' "$multidata" > out/official-subset-safe-calldata.txt
rpc evm_revert "$subset_snapshot" | jq -e '. == true' >/dev/null
: > out/staged-fork-receipts.ndjson
# Save pristine live state so all deployment and cutover calls can be tested in one exact transaction.
rollout_snapshot=$(rpc evm_snapshot | jq -r '.')
test "$(one "$swap" 'MARKET_ID()(uint256)')" = 12
# New accounting setup is tested atomically on the fork, not submitted.
echo "Deploying cyavKAT-style market 7 accounting adapters on loopback"
feed=$(create FxSPNavPriceFeedEthereum)
act=$(create FXMintActionFuse 'f(address,address,address,address)' "$pool" "$pm" "$wbtc" "$v")
bal=$(create FXMintNetEquityAccountingAdapter 'f(address,address,address,address)' "$v" "$pool" "$wbtc" "$fxusd")
sb=$(create ZeroBalanceFuse 'f(uint256)' 16)
ca=$(create ConvexFXGaugeSupplyFuse 'f(uint256,address,address)' 17 "$booster" "$registry")
cb=$(create ConvexFxSPAccountingAdapter 'f(address,address)' "$v" "$ca")
# Reuse IPOR's deployed USDPriceFeed already wired for fxUSD on this vault.
usd=0x02b2f2809ce74563cb4b2eca1adafb188e4ed8d7
test "$(one "$oracle" 'getSourceOfAssetPrice(address)(address)' "$fxusd" | tr '[:upper:]' '[:lower:]')" = "$usd"
test "$(one "$oracle" 'getAssetPrice(address)(uint256,uint256)' "$fxusd")" = 1000000000000000000
deploy_group 1
ltv=$(create FXMintLTVManager \
  'f((address,address,address,address,address,address,address,address,address,address,address,address,address,address,address,address),uint256)' \
  "($v,$safe,$bal,$pool,$pm,$wbtc,$fxusd,$act,$fxsp_act,$fxsp,$ca,$gauge,$swap,$router,$usdc,$wm)" \
  "$(one "$old" 'targetLtvWad()(uint256)')")
instant=$(create FXMintInstantWithdrawFuse 'f(address,address)' "$v" "$ltv")
harvest=$(create cyWBTCHarvestFuse 'f(address,address,address,address)' "$ltv" "$ca" "$swap" "$fxn")
migrate=$(create cyWBTCMigrateFuse 'f(address,address,address,address,address,address)' "$ltv" "$harvest" "$ca" "$usdc" "$safe" "$swap")
dispatch=$(create cyWBTCPublicActionFuse 'f(address,address)' "$ltv" "$harvest")
deploy_group 2
tag=$(one "$act" 'RISK_MANAGER_SUBSTRATE_TAG()(uint96)')
risk=$(python3 -c 'import sys; print(f"0x{(int(sys.argv[1])<<160)|int(sys.argv[2],16):064x}")' "$tag" "$ltv")
echo "Installing native fork configuration"
# Three slots remain usable by the strategy, but contribute zero to NAV.
# Market 7 receives original substrates PLUS idle fxSP and both views.
substrates7="[$(cast abi-encode 'f(address)' "$fxusd"),$(cast abi-encode 'f(address)' "$usdc"),$(cast abi-encode 'f(address)' "$fxn"),$(cast abi-encode 'f(address)' "$fxsp"),$(cast abi-encode 'f(address)' "$cb"),$(cast abi-encode 'f(address)' "$bal")]"
old49=$(cast abi-encode 'f(address)' "$pool")
# Preserve all unrelated role holders; a temporary Safe update role covers only the atomic refresh.
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$safe")" = false
test "$(one "$old" 'pendingRequest()(address,uint256,uint256,uint256,uint256,uint256,uint256,uint8)')" = "$zero"
test "$(one "$wm" 'getSharesToRelease()(uint256)')" = 0
test "$(one "$fxsp" 'redeemRequests(address)(uint128,uint128)' "$v")" = 0
accounting_inputs=(
  "$v" "$(cast calldata 'addBalanceFuse(uint256,address)' 7 "$erc20")"
  "$v" "$(cast calldata 'addBalanceFuse(uint256,address)' 115792089237316195423570985008687907853269984665640564039457584007913129639935 "$max")"
  "$fee" "$(cast calldata 'setDepositFee(uint256)' 4000000000000000)"
  "$wm" "$(cast calldata 'updateWithdrawFee(uint256)' 4000000000000000)"
  "$oracle" "$(cast calldata 'setAssetsPriceSources(address[],address[])' "[$fxsp,$cb,$bal]" "[$feed,$feed,$usd]")"
  "$v" "$(cast calldata 'grantMarketSubstrates(uint256,bytes32[])' 49 "[$old49,$risk]")"
  "$v" "$(cast calldata 'addBalanceFuse(uint256,address)' 16 "$sb")"
  "$v" "$(cast calldata 'addBalanceFuse(uint256,address)' 17 "$cb")"
  "$v" "$(cast calldata 'addBalanceFuse(uint256,address)' 49 "$bal")"
  "$v" "$(cast calldata 'grantMarketSubstrates(uint256,bytes32[])' 7 "$substrates7")"
  "$v" "$(cast calldata 'addFuses(address[])' "[$act,$ca,$ltv,$instant,$harvest,$migrate,$swap]")"
  "$access" "$(cast calldata 'grantRole(uint64,address,uint32)' 200 "$ltv" 0)"
  "$access" "$(cast calldata 'grantRole(uint64,address,uint32)' 1000 "$ltv" 0)"
  "$v" "$(cast calldata 'configureInstantWithdrawalFuses((address,bytes32[])[])' "[($instant,[$(cast abi-encode 'f(uint256)' 0)])]")"
  "$v" "$(cast calldata 'removeFuses(address[])' "[$old,$old_action,$old_convex,$old_harvest,$old_migrate,0x2fb9dc217595957309c1d9a3ae277ad4bea15a92,$old_swap]")"
  "$access" "$(cast calldata 'revokeRole(uint64,address)' 200 "$old")"
  "$access" "$(cast calldata 'revokeRole(uint64,address)' 1000 "$old")"
  "$access" "$(cast calldata 'grantRole(uint64,address,uint32)' 1000 "$safe" 0)"
  "$v" "$(cast calldata 'updateMarketsBalances(uint256[])' '[7,12,16,17,49]')"
  "$access" "$(cast calldata 'revokeRole(uint64,address)' 1000 "$safe")"
)
accounting_raw=$(python3 - "${accounting_inputs[@]}" <<'PY'
import sys
pairs=zip(sys.argv[1::2],sys.argv[2::2])
print("0x"+"".join("00"+target[2:]+"0"*64+f"{(len(data)-2)//2:064x}"+data[2:] for target,data in pairs))
PY
)
accounting_data=$(cast calldata 'multiSend(bytes)' "$accounting_raw")
receipt=$(tx "$owner" "$safe" 'execTransaction(address,uint256,bytes,uint8,uint256,uint256,uint256,address,address,bytes)' "$multi" 0 "$accounting_data" 1 0 0 0 "$zero" "$zero" "$sig")
jq -e --arg safe "$safe" --arg topic "$success_topic" 'any(.logs[]; ((.address|ascii_downcase)==$safe and .topics[0]==$topic))' <<<"$receipt" >/dev/null
printf '%s\n' "$accounting_data" > out/market7-accounting-safe-calldata.txt
jq -c '{stage:"cutover",gasUsed,transactionHash}' <<<"$receipt"
# The separate fork executions generated and checked the three component payloads.
# Now rewind all of them, flatten only the inner calls into a single full MultiSend,
# and use the real Safe path before the investor lifecycle below.
python3 - <<'PY'
from pathlib import Path
names=("cywbtc-deploy-1-calldata.txt","cywbtc-deploy-2-calldata.txt","market7-accounting-safe-calldata.txt")
out=[]
for name in names:
    text=(Path("out")/name).read_text().strip()
    assert text.startswith("0x8d80ff0a")
    arg=text[10:]
    assert int(arg[:64],16)==32
    size=int(arg[64:128],16)
    chunk=arg[128:128+2*size]
    assert len(chunk)==2*size
    out.append(chunk)
raw="".join(out)
data="0x8d80ff0a"+f"{32:064x}{len(raw)//2:064x}"+raw.ljust((len(raw)+63)//64*64,"0")
Path("out/cywbtc-single-safe-calldata.txt").write_text(data+"\n")
PY
rpc evm_revert "$rollout_snapshot" | jq -e '. == true' >/dev/null
: > out/staged-fork-receipts.ndjson
# The combined calldata exceeds Linux's single argv limit. Build Safe ABI
# calldata from the file and submit to the impersonated localhost Anvil only.
whole_tx=$(python3 - "$local_rpc" "$owner" "$safe" "$full_multi" "$sig" <<'PY'
from pathlib import Path
from urllib.request import Request, urlopen
import json, sys
url,owner,safe,multi,sig=sys.argv[1:]
assert url=="http://127.0.0.1:18547"
def word(n): return f"{n:064x}"
def addr(n): return n.removeprefix("0x").rjust(64,"0")
def dyn(n):
    n=n.removeprefix("0x")
    return word(len(n)//2)+n.ljust((len(n)+63)//64*64,"0")
payload=dyn(Path("out/cywbtc-single-safe-calldata.txt").read_text().strip())
signature=dyn(sig)
args=addr(multi)+word(0)+word(320)+word(1)+word(0)+word(0)+word(0)+word(0)+word(0)+word(320+len(payload)//2)
params=[{"from":owner,"to":safe,"gas":hex(16000000),"data":"0x6a761202"+args+payload+signature}]
req=Request(url,data=json.dumps({"jsonrpc":"2.0","id":1,"method":"eth_sendTransaction","params":params}).encode(),headers={"Content-Type":"application/json"})
with urlopen(req,timeout=40) as response:
    result=json.load(response)
assert "result" in result,result
print(result["result"])
PY
)
receipt=$(cast receipt "$whole_tx" --rpc-url "$local_rpc" --json)
jq -e --arg safe "$safe" --arg topic "$success_topic" '.status == "0x1" and any(.logs[]; ((.address|ascii_downcase)==$safe and .topics[0]==$topic))' <<<"$receipt" >/dev/null
jq -c '{transactionHash,blockNumber,gasUsed,status}' <<<"$receipt" >> out/staged-fork-receipts.ndjson
gashex=$(jq -r .gasUsed <<<"$receipt")
test "$((gashex))" -le 16000000
for file in out/cywbtc-deploy-1-addresses.tsv out/cywbtc-deploy-2-addresses.tsv; do
  while IFS=
for market in 16 17 49; do
  test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' "$market")" = 0
done
test "$(one "$bal" 'balanceOf(address)(uint256)' "$user")" = 0
test "$(one "$cb" 'balanceOf(address)(uint256)' "$user")" = 0
echo "Atomic accounting cutover verified; the original strategy markets contribute zero to NAV."
# Only the fork-only depositor is granted outside the production batch.
tx "$safe" "$access" 'grantRole(uint64,address,uint32)' 800 "$user" 0 >/dev/null
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$safe")" = false
test "$(one "$v" 'isFuseSupported(address)(bool)' "$swap")" = true
test "$(one "$v" 'isFuseSupported(address)(bool)' "$old_swap")" = false
test "$(one "$fee" 'getDepositFee()(uint256)')" = 4000000000000000
test "$(one "$wm" 'getWithdrawFee()(uint256)')" = 4000000000000000
test "$(one "$wm" 'getRequestFee()(uint256)')" = "$pre_request_fee"
test "$(one "$v" 'totalAssets()(uint256)')" = "$pre_assets"
test "$(one "$v" 'totalSupply()(uint256)')" = "$pre_supply"
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 200 "$old")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$old")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 200 "$dispatch")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$dispatch")" = false
# Dust-share cleanup on a separate snapshot of the pre-deposit configuration.
# Supply and the original owned NFT are unchanged; cover its real tiny debt.
 : >out/staged-fork-withdraw-logs.ndjson
m_snapshot=$(rpc evm_snapshot | jq -r '.')
m_receipts=$(wc -l < out/staged-fork-receipts.ndjson)
test "$(one "$v" 'totalSupply()(uint256)')" -lt 2000000
fee_wbtc_before=$(one "$wbtc" 'balanceOf(address)(uint256)' "$safe")
tx "$fxusd_donor" "$fxusd" 'transfer(address,uint256)' "$v" 3000000000000000000 >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($migrate,$(cast calldata 'migrate()'))]" >/dev/null
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$safe")" -gt "$fee_wbtc_before"
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$v")" = 0
readarray -t cleared < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' 1005 | awk '{print $1}')
test "${cleared[0]}" = 0
test "${cleared[1]}" = 0
rpc evm_revert "$m_snapshot" | jq -e '. == true' >/dev/null
sed -i "$((m_receipts+1)),\$d" out/staged-fork-receipts.ndjson
echo 'Rebound dust-share migration settled the existing position and paid the configured receiver.'
tx "$donor" "$wbtc" 'transfer(address,uint256)' "$user" 10000000 >/dev/null
tx "$user" "$wbtc" 'approve(address,uint256)' "$v" 10000000 >/dev/null
tx "$user" "$v" 'deposit(uint256,address)' 10000000 "$user" >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($ltv,$(cast calldata 'rebalanceUp(uint256)' 0))]" >/dev/null
staked_after=$(one "$ca" 'stakedBalanceOf(address)(uint256)' "$v")
readarray -t levered < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' 1005 | awk '{print $1}')
test "$staked_after" != 0
test "$(one "$cb" 'balanceOf(address)(uint256)' "$v")" = "$staked_after"
net_usd=$(one "$bal" 'balanceOf(address)(uint256)' "$v")
test "$net_usd" != 0
test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 49)" = 0
test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 17)" = 0
test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 7)" != 0
printf 'Market 7 reports real Convex shares and net f(x) equity in USD WAD: %s\n' "$net_usd"
test "${levered[1]}" != 0
printf 'Real f(x) leverage: collateralRaw=%s debtRaw=%s Convex-staked fxSP raw=%s\n' "${levered[0]}" "${levered[1]}" "$staked_after"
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
old_collateral=$(one "$pool" 'getPosition(uint256)(uint256,uint256)' 1005)
tx "$fxn_donor" "$fxn" 'transfer(address,uint256)' "$v" 1000000000000000000 >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($harvest,$(cast calldata 'harvest()'))]" >/dev/null
test "$(one "$fxn" 'balanceOf(address)(uint256)' "$v")" = 0
new_collateral=$(one "$pool" 'getPosition(uint256)(uint256,uint256)' 1005)
python3 -c 'import sys; assert int(sys.argv[2]) > int(sys.argv[1])' "$old_collateral" "$new_collateral"
echo 'Regular harvest used fork-seeded FXN and compounded into FXMint collateral in the same lifecycle.'
tx "$safe" "$v" 'transfer(address,uint256)' "$user" "$(one "$v" 'balanceOf(address)(uint256)' "$safe")" >/dev/null
tx "$user" "$wm" 'requestShares(uint256)' "$(one "$v" 'balanceOf(address)(uint256)' "$user")" >/dev/null
tx "$user" "$v" 'approve(address,uint256)' "$ltv" "$(one "$wm" 'requestInfo(address)(uint256,uint256,bool,uint256)' "$user")" >/dev/null
pending() { call "$ltv" 'pendingRequest()(address,uint256,uint256,uint256,uint256,uint256,uint256,uint8)' | awk '{print $1}'; }
advance() {
  local receipt
  receipt=$(tx "$keeper" "$dispatch" 'fulfillScheduledWithdrawal(address)' "$user")
  jq -c '.logs[]' <<<"$receipt" >> out/staged-fork-withdraw-logs.ndjson
}
before_7=$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 7)
advance
readarray -t before < <(pending)
test "${before[0],,}" = "$user"
test "${before[5]}" != 0
test "${before[7]}" = 0
test "${before[3]}" != 0
id=${before[2]}
readarray -t queued < <(call "$fxsp" 'redeemRequests(address)(uint128,uint128)' "$v" | awk '{print $1}')
test "${queued[0]}" = "${before[5]}"
test "${queued[1]}" = "${before[6]}"
held_during_cooldown=$(one "$fxsp" 'balanceOf(address)(uint256)' "$v")
cooldown_7=$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 7)
test "$(one "$cb" 'balanceOf(address)(uint256)' "$v")" = 0
for market in 16 17 49; do
  test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' "$market")" = 0
done
python3 -c 'import sys; held,locked,before,after=map(int,sys.argv[1:]); assert held >= locked > 0 and before > 0 and abs(before-after) <= 1, (held,locked,before,after)' "$held_during_cooldown" "${queued[0]}" "$before_7" "$cooldown_7"
printf 'Cooldown accounting: held/locked fxSP raw=%s/%s, market 7 WBTC sats %s -> %s; legacy slots stayed zero.\n' "$held_during_cooldown" "${queued[0]}" "$before_7" "$cooldown_7"
request_time_hex=$(rpc eth_getBlockByNumber latest false | jq -r .timestamp)
test "$((queued[1] - request_time_hex))" -ge 3600
if early=$(call --from "$keeper" "$dispatch" 'fulfillScheduledWithdrawal(address)' "$user" 2>&1); then
  echo 'Early fulfillment unexpectedly succeeded'; exit 1
fi
echo "Early scheduled fulfillment rejected; request shares=${queued[0]} unlockAt=${queued[1]}."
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
final_investor_wbtc=$(one "$wbtc" 'balanceOf(address)(uint256)' "$user")
test "$final_investor_wbtc" != 0
test "$(one "$fxsp" 'redeemRequests(address)(uint128,uint128)' "$v")" = 0
test "$(one "$ca" 'stakedBalanceOf(address)(uint256)' "$v")" = 0
test "$(one "$bal" 'balanceOf(address)(uint256)' "$v")" = 0
test "$(one "$cb" 'balanceOf(address)(uint256)' "$v")" = 0
printf 'Final test investor payout: %s satoshis. Pending fxSP request and Convex stake both zero.\n' "$final_investor_wbtc"
readarray -t result < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' "$id" | awk '{print $1}')
test "${result[0]}" = 0
test "${result[1]}" = 0
jq -se 'map(.blockNumber)|length == (unique|length)' out/staged-fork-receipts.ndjson >/dev/null
normal_topic=$(cast keccak 'Redeem(address,address,uint256,uint256,uint256)')
instant_topic=$(cast keccak 'InstantRedeem(address,address,uint256,uint256,uint256)')
jq -se --arg pool "$fxsp" --arg scheduled "$normal_topic" --arg instant "$instant_topic" '([.[] | select((.address|ascii_downcase)==$pool and .topics[0]==$scheduled)] | length) == 1 and ([.[] | select((.address|ascii_downcase)==$pool and .topics[0]==$instant)] | length) == 0' out/staged-fork-withdraw-logs.ndjson >/dev/null
printf 'Verified fxSP scheduled Redeem event and zero InstantRedeem events. Configured instant fee WAD: %s.\n' "$(one "$fxsp" 'instantRedeemFeeRatio()(uint256)')"
echo "Unfunded FXMint exit finished after $n individually mined advances; shares, collateral and debt cleared."
\t' read -r name predicted; do
    test "$(cast code --rpc-url "$local_rpc" "$predicted")" != 0x
  done < "$file"
done
printf 'Verified exact single Safe rollout: gas=%s calldataHash=%s\n' "$((gashex))" "$(cast keccak < out/cywbtc-single-safe-calldata.txt)"

for market in 16 17 49; do
  test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' "$market")" = 0
done
test "$(one "$bal" 'balanceOf(address)(uint256)' "$user")" = 0
test "$(one "$cb" 'balanceOf(address)(uint256)' "$user")" = 0
echo "Atomic accounting cutover verified; the original strategy markets contribute zero to NAV."
# Only the fork-only depositor is granted outside the production batch.
tx "$safe" "$access" 'grantRole(uint64,address,uint32)' 800 "$user" 0 >/dev/null
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$safe")" = false
test "$(one "$v" 'isFuseSupported(address)(bool)' "$swap")" = true
test "$(one "$v" 'isFuseSupported(address)(bool)' "$old_swap")" = false
test "$(one "$fee" 'getDepositFee()(uint256)')" = 4000000000000000
test "$(one "$wm" 'getWithdrawFee()(uint256)')" = 4000000000000000
test "$(one "$wm" 'getRequestFee()(uint256)')" = "$pre_request_fee"
test "$(one "$v" 'totalAssets()(uint256)')" = "$pre_assets"
test "$(one "$v" 'totalSupply()(uint256)')" = "$pre_supply"
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 200 "$old")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$old")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 200 "$dispatch")" = false
test "$(one "$access" 'hasRole(uint64,address)(bool,uint32)' 1000 "$dispatch")" = false
# Dust-share cleanup on a separate snapshot of the pre-deposit configuration.
# Supply and the original owned NFT are unchanged; cover its real tiny debt.
 : >out/staged-fork-withdraw-logs.ndjson
m_snapshot=$(rpc evm_snapshot | jq -r '.')
m_receipts=$(wc -l < out/staged-fork-receipts.ndjson)
test "$(one "$v" 'totalSupply()(uint256)')" -lt 2000000
fee_wbtc_before=$(one "$wbtc" 'balanceOf(address)(uint256)' "$safe")
tx "$fxusd_donor" "$fxusd" 'transfer(address,uint256)' "$v" 3000000000000000000 >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($migrate,$(cast calldata 'migrate()'))]" >/dev/null
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$safe")" -gt "$fee_wbtc_before"
test "$(one "$wbtc" 'balanceOf(address)(uint256)' "$v")" = 0
readarray -t cleared < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' 1005 | awk '{print $1}')
test "${cleared[0]}" = 0
test "${cleared[1]}" = 0
rpc evm_revert "$m_snapshot" | jq -e '. == true' >/dev/null
sed -i "$((m_receipts+1)),\$d" out/staged-fork-receipts.ndjson
echo 'Rebound dust-share migration settled the existing position and paid the configured receiver.'
tx "$donor" "$wbtc" 'transfer(address,uint256)' "$user" 10000000 >/dev/null
tx "$user" "$wbtc" 'approve(address,uint256)' "$v" 10000000 >/dev/null
tx "$user" "$v" 'deposit(uint256,address)' 10000000 "$user" >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($ltv,$(cast calldata 'rebalanceUp(uint256)' 0))]" >/dev/null
staked_after=$(one "$ca" 'stakedBalanceOf(address)(uint256)' "$v")
readarray -t levered < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' 1005 | awk '{print $1}')
test "$staked_after" != 0
test "$(one "$cb" 'balanceOf(address)(uint256)' "$v")" = "$staked_after"
net_usd=$(one "$bal" 'balanceOf(address)(uint256)' "$v")
test "$net_usd" != 0
test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 49)" = 0
test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 17)" = 0
test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 7)" != 0
printf 'Market 7 reports real Convex shares and net f(x) equity in USD WAD: %s\n' "$net_usd"
test "${levered[1]}" != 0
printf 'Real f(x) leverage: collateralRaw=%s debtRaw=%s Convex-staked fxSP raw=%s\n' "${levered[0]}" "${levered[1]}" "$staked_after"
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
old_collateral=$(one "$pool" 'getPosition(uint256)(uint256,uint256)' 1005)
tx "$fxn_donor" "$fxn" 'transfer(address,uint256)' "$v" 1000000000000000000 >/dev/null
tx "$safe" "$v" 'execute((address,bytes)[])' "[($harvest,$(cast calldata 'harvest()'))]" >/dev/null
test "$(one "$fxn" 'balanceOf(address)(uint256)' "$v")" = 0
new_collateral=$(one "$pool" 'getPosition(uint256)(uint256,uint256)' 1005)
python3 -c 'import sys; assert int(sys.argv[2]) > int(sys.argv[1])' "$old_collateral" "$new_collateral"
echo 'Regular harvest used fork-seeded FXN and compounded into FXMint collateral in the same lifecycle.'
tx "$safe" "$v" 'transfer(address,uint256)' "$user" "$(one "$v" 'balanceOf(address)(uint256)' "$safe")" >/dev/null
tx "$user" "$wm" 'requestShares(uint256)' "$(one "$v" 'balanceOf(address)(uint256)' "$user")" >/dev/null
tx "$user" "$v" 'approve(address,uint256)' "$ltv" "$(one "$wm" 'requestInfo(address)(uint256,uint256,bool,uint256)' "$user")" >/dev/null
pending() { call "$ltv" 'pendingRequest()(address,uint256,uint256,uint256,uint256,uint256,uint256,uint8)' | awk '{print $1}'; }
advance() {
  local receipt
  receipt=$(tx "$keeper" "$dispatch" 'fulfillScheduledWithdrawal(address)' "$user")
  jq -c '.logs[]' <<<"$receipt" >> out/staged-fork-withdraw-logs.ndjson
}
before_7=$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 7)
advance
readarray -t before < <(pending)
test "${before[0],,}" = "$user"
test "${before[5]}" != 0
test "${before[7]}" = 0
test "${before[3]}" != 0
id=${before[2]}
readarray -t queued < <(call "$fxsp" 'redeemRequests(address)(uint128,uint128)' "$v" | awk '{print $1}')
test "${queued[0]}" = "${before[5]}"
test "${queued[1]}" = "${before[6]}"
held_during_cooldown=$(one "$fxsp" 'balanceOf(address)(uint256)' "$v")
cooldown_7=$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' 7)
test "$(one "$cb" 'balanceOf(address)(uint256)' "$v")" = 0
for market in 16 17 49; do
  test "$(one "$v" 'totalAssetsInMarket(uint256)(uint256)' "$market")" = 0
done
python3 -c 'import sys; held,locked,before,after=map(int,sys.argv[1:]); assert held >= locked > 0 and before > 0 and abs(before-after) <= 1, (held,locked,before,after)' "$held_during_cooldown" "${queued[0]}" "$before_7" "$cooldown_7"
printf 'Cooldown accounting: held/locked fxSP raw=%s/%s, market 7 WBTC sats %s -> %s; legacy slots stayed zero.\n' "$held_during_cooldown" "${queued[0]}" "$before_7" "$cooldown_7"
request_time_hex=$(rpc eth_getBlockByNumber latest false | jq -r .timestamp)
test "$((queued[1] - request_time_hex))" -ge 3600
if early=$(call --from "$keeper" "$dispatch" 'fulfillScheduledWithdrawal(address)' "$user" 2>&1); then
  echo 'Early fulfillment unexpectedly succeeded'; exit 1
fi
echo "Early scheduled fulfillment rejected; request shares=${queued[0]} unlockAt=${queued[1]}."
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
final_investor_wbtc=$(one "$wbtc" 'balanceOf(address)(uint256)' "$user")
test "$final_investor_wbtc" != 0
test "$(one "$fxsp" 'redeemRequests(address)(uint128,uint128)' "$v")" = 0
test "$(one "$ca" 'stakedBalanceOf(address)(uint256)' "$v")" = 0
test "$(one "$bal" 'balanceOf(address)(uint256)' "$v")" = 0
test "$(one "$cb" 'balanceOf(address)(uint256)' "$v")" = 0
printf 'Final test investor payout: %s satoshis. Pending fxSP request and Convex stake both zero.\n' "$final_investor_wbtc"
readarray -t result < <(call "$pool" 'getPosition(uint256)(uint256,uint256)' "$id" | awk '{print $1}')
test "${result[0]}" = 0
test "${result[1]}" = 0
jq -se 'map(.blockNumber)|length == (unique|length)' out/staged-fork-receipts.ndjson >/dev/null
normal_topic=$(cast keccak 'Redeem(address,address,uint256,uint256,uint256)')
instant_topic=$(cast keccak 'InstantRedeem(address,address,uint256,uint256,uint256)')
jq -se --arg pool "$fxsp" --arg scheduled "$normal_topic" --arg instant "$instant_topic" '([.[] | select((.address|ascii_downcase)==$pool and .topics[0]==$scheduled)] | length) == 1 and ([.[] | select((.address|ascii_downcase)==$pool and .topics[0]==$instant)] | length) == 0' out/staged-fork-withdraw-logs.ndjson >/dev/null
printf 'Verified fxSP scheduled Redeem event and zero InstantRedeem events. Configured instant fee WAD: %s.\n' "$(one "$fxsp" 'instantRedeemFeeRatio()(uint256)')"
echo "Unfunded FXMint exit finished after $n individually mined advances; shares, collateral and debt cleared."
