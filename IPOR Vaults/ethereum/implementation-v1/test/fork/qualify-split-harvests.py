import hashlib, json, os, pathlib, sys, subprocess, time
from urllib.request import Request, urlopen

# Pins this rehearsal only. No Safe owner key or remote transaction submission.
ENDPOINT = "http://127.0.0.1:18548"
CHAIN_PIN = 26608847
CHAIN_HASH = "0xf0f7201a43ff6f48ba49b90a392f411737e380790e7eb87465a61cf73619aefc"
INVENTORY = json.loads("[[\"B\",\"0xf61f22a1c79946932ebc3465cb5b3042dd5f1859\",\"0x6d6947aed08c3407bdff56cfa509eda98df2e996\",\"FXN/WETH\"],[\"B\",\"0x15f5afe9d57e1c0321fc875a9c9bb5170fdf4b0d\",\"0x8cfe2f46052efe1a0784b0a28c802474c1dfd9d0\",\"ETH+/WETH\"],[\"B\",\"0x7cdb12711ee0b1551d27c71e0dd00515571bb051\",\"0x4fb81f52e8606f5eaf5e840dcabf8611286cc46b\",\"USDC (Steakhouse, High Yield V2)\"],[\"B\",\"0x44e139b83c450e22f9a2cae2910df5f17a51b511\",\"0xef1bb941c31e832d76c3a59d18753ffd5d880c55\",\"msETH/WETH\"],[\"B\",\"0x2f1460b438d6a41066374de7bc6a4806ee77234f\",\"0x26f44884d9744c0edab6283930df325c200020a3\",\"alETH/frxETH\"],[\"B\",\"0xa503cb8cca25f15439e15b4be08893bddaf5e69b\",\"0xd5bad7c89028b3f7094e40dcce83d4e6b3fd9aa4\",\"MIM/DAI/USDC/USDT\"],[\"S\",\"0xf69fb60b79e463384b40dbfdfb633ab5a863c9a2\",\"0x0f67c05a034fec0183ad74d3be42c8ba27f6c4c4\",\"PYUSD/crvUSD\"],[\"B\",\"0x4f9484c76466c810d255fd8616dc0835e3b35cc4\",\"0xc4c68922058f45952c05296abef16d8b5bd2190f\",\"USDT/WBTC/WETH\"],[\"B\",\"0x3fb835e01aa4e6c6db5fe1e6cfae28a159c0c1e3\",\"0xaa5e4eedfec704c0f4c63a35cf34b4ec62c737cc\",\"USDC (Armitage, Pendle Ecosystem High Yield V2)\"],[\"B\",\"0x869d21f6641bcd9833e452611c18d5625e82363f\",\"0xa26984caf7cefdd30613b1bb58e2ee656e67167d\",\"pmUSD/iREET\"],[\"B\",\"0x7ef8ce6778525278f01688a826ee1ae028f81865\",\"0x65c004260add26d87ee692992af7781a7317bded\",\"RSUP-WETH\"],[\"S\",\"0x4e227d29b33b77113f84bcc189a6f886755a1f24\",\"0x7053fa875c478045124ce3ef740a189b6037df91\",\"msETH/WETH\"],[\"B\",\"0x41a898203ba29739f936feb679a5de134124c21a\",\"0xbe2d808c30e45b445cad2aa147b2c6ba7c56a5d7\",\"WETH\"],[\"B\",\"0xadcd9293f14297d23abc925008b84192b3643ebe\",\"0x4fc424a840b5fb1baf195963ec3737904440df1d\",\"FRAX/USDC\"],[\"B\",\"0xf0282ad59951c6921352327cd8ea788fb88aa324\",\"0xc4fa3d52ac82b00c45020dfabfce6826a76942e4\",\"evaUSDT/evaUSDC\"],[\"B\",\"0xe1fd4e1f6315c9ccfb2ecd596e8f832735da92d1\",\"0xd1bead7cadccc6b6a715a6272c39f1ec54f6ec99\",\"TriCryptoUSDC\"],[\"S\",\"0xb069d59fddfe8e2e6e624951e306d4fdc056fa82\",\"0x66cf1b341b26b96d2a52bc75b0e74371f70a2e51\",\"alUSD/frxUSD\"],[\"S\",\"0xcfc25170633581bf896cb6cdee170e3e3aa59503\",\"0xb939aaa079a1ce28193f9bbc1290763bfb044953\",\"LFRAX/USDC\"],[\"S\",\"0x415f30505368fa1db82feea02eb778be04e75907\",\"0xb97aa2c3fed9e2cd1805a6a97546884d362dff33\",\"alETH/frxETH\"],[\"S\",\"0xecbcf829742987c0600e0ee1117a32d09451882e\",\"0x3c69c2f6852c65cdd8e02c4fda1a7221cb79ddd5\",\"WBTC/cbBTC/hemiBTC\"],[\"S\",\"0x62db315a178b91ea3a7b82eb6aac5d21580ca709\",\"0xa6c27f7ce933c46baee25e0fe69325f74490827d\",\"Llamalend v2 fxSAVE\"],[\"B\",\"0x2f2e7f97a3002d69908bf86e7284a5380d9c83f7\",\"0x1a3eab69e4149848768fd843d86859c033ae842e\",\"reUSD/sfrxUSD\"],[\"S\",\"0x3fd407ce01f696d9edfe64c4f251f61852b6ced8\",\"0xccd643cc3ffa0f745a27c7503c198c939018e3c5\",\"bdUSD/MUSD\"],[\"S\",\"0xe63b50b44d18a63fcfc47f191837b49b046b6b18\",\"0x5171a0a933b9e9e5b3e461c9f84b8faa58227ee6\",\"Llamalend v2 sUSG\"],[\"S\",\"0xc2075702490f0426e84e00d8b328119027813ac5\",\"0xce6d49abcd716a67368c84290397f4abe711016a\",\"frxETH/CVX\"],[\"S\",\"0x597ef18ce53fb03a43b740ab361e36d5eb69339d\",\"0xeeba57ae36971005d22d3bec0c4171d8432148e5\",\"USDC/WETH\"],[\"S\",\"0x7d6b0d7e8f5e78c0890f9e512ed70f57fd225cac\",\"0x912ad922be2899c5160bf2cd1ea62071f387f608\",\"MUSD/crv2pool\"],[\"S\",\"0xa198789952068ed1f1e55a66ff8ef8641915f992\",\"0xc0c1fc998339b4a458fe45e47b91cc5150efcf8f\",\"sVUSD/VUSD\"],[\"S\",\"0x4cca994645c406c709ce712960004d11c40a9282\",\"0x6a7dc1325679560ac7683f6e1f3d9ca3fb13b574\",\"MET/WETH\"],[\"S\",\"0x8d867bef70c6733ff25cc0d1caa8aa6c38b24817\",\"0x22d6af8d893557d54e40b49cae140e83f37a8ecb\",\"crvUSD/WETH/CRV\"],[\"B\",\"0xbc35b29e6100ea08f49a39cb0e4592d8425aa74e\",\"0x1a85938bc4719f9a6bcabda377bdd42b584be678\",\"USDC (Armitage, Pendle Ecosystem V2)\"],[\"S\",\"0x479dfb03cddea20dc4e8788b81fd7c7a08fd3555\",\"0x8841909aef61357d7a05e7f24f40f0adc8b28150\",\"USDC/USDT\"],[\"S\",\"0x9d81d64a0e17d02ea8fd962fa13f4b89146d9a43\",\"0xfb77f231d8006a5da17503aa3ef38bfd2092453f\",\"DOLA/SwanUSD\"],[\"S\",\"0xb84637ab9be835580821a67823f414ffd0bbf625\",\"0x39390d24f1ef9fab3ca8e68c1937230bf75d53c5\",\"WETH/SDT\"],[\"S\",\"0xbe6228125448e40f5dcbb2dbdf7ff3f5721000b4\",\"0x08c5e4f760cb2efdb69865ed2d3a6eb2796be799\",\"evaUSDT/evaUSDC\"],[\"B\",\"0x9be14cd78f3eb9aa8d8e324d5ab95519901ebf05\",\"0x25afc8b0536bc3c04a177b64ad60dd6c26b4152d\",\"USG/USDC\"],[\"S\",\"0x8abf0a7e4b59ace59cb214fcb158285cd7cf7c3f\",\"0xa04df91eb547fa897914cc32e6576edf0db79420\",\"ftUSD/USDC\"],[\"S\",\"0x978ba3517d1f0ffd8758b2e0d2187e7f63342421\",\"0x963ead1d35db36e28497a505ba8a09a16174f69f\",\"YB/sdYB\"],[\"S\",\"0xd5be6a05b45aed524730b6d1cc05f59b021f6c87\",\"0x73808f91982c544fa5c5e51697a8de0e2aa9f83e\",\"ALCX/crvFRAX\"],[\"B\",\"0x3eee269d2e9c95584a9be30825ec38de2d9eef51\",\"0x2a2b182e5a05626489eb4874b19158c728705746\",\"pmUSD/frxUSD\"],[\"S\",\"0xef346c46d648e654727b8280676e64bdf8e5654d\",\"0xbb886f52e28544d65da224e4f0ea1aafe43ca2ff\",\"FT/ftUSD\"],[\"S\",\"0x81d837437fd18736ffd3b5c9a5a2aa835c7637e7\",\"0xd0fd4b4141de8d021df1c15e6eafde2d276fe116\",\"pmUSD/frxUSD\"],[\"B\",\"0x6fe4b79ff8f6be2d28f05a09e59652626e64a388\",\"0x7eaea98668f1c062266b4c186f57eafb6df6fbe4\",\"CLEV/WETH\"],[\"B\",\"0x478ce70159a534634b4a0cead98210a219409232\",\"0x94acd52edde27357dab8fabdf9db4bbd54f1e85e\",\"GHO/crvUSD\"],[\"S\",\"0xef861171cd2789fe2a4f3941be75a20cd4c4ec40\",\"0x05208017289549cec1550b0941b4f4956ffffd1d\",\"Llamalend v2 WOUSD\"],[\"S\",\"0x20004685096fe3ca477123fc2cc80315c92cd291\",\"0x91bc6b28d865ae5f163caff131dbf273c634afef\",\"Llamalend v2 USD3\"],[\"S\",\"0x46b17b13490ff4dcd435d5d06f9bf8649e2911aa\",\"0xe26a53ead0132e30d0636730c2521a34ffe4104b\",\"WETH/SPC\"],[\"S\",\"0xf3f6d6d412a77b680ec3a5e35ebb11bbec319739\",\"0xc29e24341e9385a8be59001f6d47b57e595e2a72\",\"Llamalend WETH\"],[\"S\",\"0xb52d57d928f6ef6a4d212caf6b9d4d4816358b37\",\"0x709e495ecc9680d9b9ef4914e74dabea08216149\",\"evaUSDC/USDC\"],[\"S\",\"0xd8b712d29381748db89c36bca0138d7c75866ddf\",\"0x441572cf85af159caef9d6508801dc690de6ca7b\",\"MIM/3Crv\"],[\"S\",\"0xad6d1a4b1b2f33712a8b18bedc95c0a1f9832269\",\"0x7d3db01a4ac4aa27534d2951e58d59992686ea5c\",\"ETH+/WETH\"],[\"S\",\"0x016c0930757671358eda5704ac0c156cec70ec30\",\"0xc197f52aab4d7d40c8ad4c8213fddcbfb4d38c05\",\"WETH/SQUILL\"],[\"S\",\"0x8f5e52be9b7bde850ba13e40284f63f14677058f\",\"0x0c36ad1a68cdbbbfafad7d03bb97cbab24174e55\",\"DOLA/sUSDe\"]]")
PRICES = [1442.65145234,0.12726618964002456]
SAFE = "0x47623c62f281807d615eeb4a2ceee9d97f9d3c49"
OWNER = "0x0b0f96d1d0c9eef6265285f33056ed46eab05825"
MULTI = "0xa238cbeb142c10ef7ad8442c6d1f9e89e07e7761"
REGISTRY = "0x93b4b9bd266ffa8af68e39edfa8cfe2a62011ce0"
WBTC_VAULT = "0x45849ce33dd49db664d37af44d0e0aa3d3dd61de"
GOLD_VAULT = "0x6db4ffa715d13ad2c3b8381db0e2e30ca7bf0fc6"
TOKENS = ["0xc02aaa39b223fe8d0a0e5c4f27ead9083c756cc2","0xd533a949740bb3306d119cc777fa900ba034cd52"]
SUCCESS = "0x442e715f626346e8c54381002da614f62bee8d27386535b2521ec8540898556e"
CAP = 15_500_000
# Keep room for live gas drift while using exact total receipt gas.
GUARD = CAP
FIT_LIMIT = 15_300_000
PRIOR = ["0x7cdb12711ee0b1551d27c71e0dd00515571bb051 0x44e139b83c450e22f9a2cae2910df5f17a51b511 0x2f1460b438d6a41066374de7bc6a4806ee77234f 0xa503cb8cca25f15439e15b4be08893bddaf5e69b 0x3fb835e01aa4e6c6db5fe1e6cfae28a159c0c1e3 0x7ef8ce6778525278f01688a826ee1ae028f81865 0xb84637ab9be835580821a67823f414ffd0bbf625 0x7d6b0d7e8f5e78c0890f9e512ed70f57fd225cac 0x4cca994645c406c709ce712960004d11c40a9282 0x3fd407ce01f696d9edfe64c4f251f61852b6ced8".split(), "0x869d21f6641bcd9833e452611c18d5625e82363f 0x41a898203ba29739f936feb679a5de134124c21a 0xe1fd4e1f6315c9ccfb2ecd596e8f832735da92d1 0xadcd9293f14297d23abc925008b84192b3643ebe 0x62db315a178b91ea3a7b82eb6aac5d21580ca709".split()]

def load_rpc(method, args=None):
    data = json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":args or []}).encode()
    with urlopen(Request(ENDPOINT,data,{"Content-Type":"application/json"}),timeout=120) as resp:
        res = json.load(resp)
    if "error" in res: raise RuntimeError(str(res["error"]))
    return res["result"]
def w(n): return f"{n:064x}"
def prefix(a): return a.lower().removeprefix("0x")
def aw(a): return prefix(a).rjust(64,"0")
def padded(a): return a.ljust((len(a)+63)//64*64,"0")
def dynamic(a): return w(len(a)//2)+padded(a)
def call(to, data, frm=SAFE): return load_rpc("eth_call",[{"from":frm,"to":to,"data":"0x"+prefix(data)},"latest"])
def amt(to,data): return int(call(to,data),16)
def balances(): return [amt(t,"70a08231"+aw(SAFE)) for t in TOKENS]
def delta(before,after): return [y-x for x,y in zip(before,after)]
def usd(amounts): return sum(n*p for n,p in zip(amounts,PRICES))/10**18
def snap(): return load_rpc("evm_snapshot")
def revert(s): assert load_rpc("evm_revert",[s])
def send(frm,to,data,gas):
    # Snapshot rollback resets state and height, not the host wall clock.
    # Make identical candidates run at the same next-slot timestamp.
    parent=load_rpc("eth_getBlockByNumber",["latest",False])
    load_rpc("evm_setNextBlockTimestamp",[int(parent["timestamp"],16)+12])
    h=load_rpc("eth_sendTransaction",[{"from":frm,"to":to,"data":"0x"+prefix(data),"gas":hex(gas),"value":"0x0"}])
    deadline=time.monotonic()+100
    while time.monotonic()<deadline:
        r=load_rpc("eth_getTransactionReceipt",[h])
        if r is not None: return r
        time.sleep(0.25)
    raise RuntimeError("local fork receipt still pending after 100 seconds")
def beneficiary(q):
    if q["status"]!="0x1": raise RuntimeError("harvest reverted on fork")
    return int(q["gasUsed"],16)
def encode_stake(gauges):
    a=w(len(gauges))+"".join(aw(g) for g in gauges)
    # Exact Hub payload: each gauge receives abi.encode(uint256(0)).
    b=w(len(gauges))+"".join(w(32*len(gauges)+64*j) for j,_ in enumerate(gauges))+(w(32)+w(0))*len(gauges)
    return "8f9493c4"+w(96)+w(96+len(a)//2)+aw(SAFE)+a+b
def harvest(k,t):
    return ("00",t,"0e5c011e"+aw(SAFE)) if k=="B" else ("00",REGISTRY,encode_stake([t]))
def multisend(inner):
    raw = "".join(op+prefix(t)+w(0)+w(len(d)//2)+d for op,t,d in inner)
    return "8d80ff0a"+w(32)+dynamic(raw)
def decode(d):
    assert d[:8]=="8d80ff0a" and int(d[8:72],16)==32
    size=int(d[72:136],16); raw=d[136:136+size*2]
    i=0; inner=[]
    while i<len(raw):
        n=int(raw[i+106:i+170],16); assert int(raw[i+42:i+106],16)==0
        inner.append((raw[i:i+2],"0x"+raw[i+2:i+42],raw[i+170:i+170+n*2]));i+=170+n*2
    assert i==len(raw)
    return inner
def safe_data(inner):
    payload=dynamic(multisend(inner))
    signature=dynamic(aw(OWNER)+w(0)+"01")
    args=aw(MULTI)+w(0)+w(320)+w(1)+w(0)*5+w(320+len(payload)//2)
    return "6a761202"+args+payload+signature

def check_exec(inner,gas):
    try:
        out=load_rpc("eth_call",[{"from":OWNER,"to":SAFE,"data":"0x"+safe_data(inner),"gas":hex(gas)},"latest"])
    except RuntimeError as e:
        m=str(e).lower()
        if not any(key in m for key in ("gs013","gs010","out of gas","gas required exceeds","intrinsic gas","execution reverted")):
            raise
        return False
    return int(out,16)==1

def safe_exec(inner, gas=FIT_LIMIT):
    if not check_exec(inner,gas): raise RuntimeError("Safe stage failed: bounded eth_call "+str(gas))
    r=send(OWNER,SAFE,safe_data(inner),gas)
    if r["status"]!="0x1" or not any(t["address"].lower()==SAFE and t["topics"][0]==SUCCESS for t in r["logs"]):
        # Expose original revert from the same Safe context, not a retry.
        sim="b4faba09"+aw(MULTI)+w(64)+dynamic(multisend(inner))
        try: raw=call(SAFE,sim,OWNER)
        except RuntimeError as e: raw=str(e)
        raise RuntimeError("Safe stage failed: "+str(r["status"])+" "+str(r["gasUsed"])+" "+str(raw)[:500])
    return beneficiary(r)
def combined(base,picked):
    beef=[harvest(q["kind"],q["target"]) for q in picked if q["kind"]=="B"]
    stake=[q["target"] for q in picked if q["kind"]=="S"]
    return base+beef+([("00",REGISTRY,encode_stake(stake))] if stake else [])
def measure(base,picks):
    s=snap()
    try:
        before=balances()
        g=safe_exec(combined(base,picks))
        pay=delta(before,balances())
        if g>GUARD or min(pay)<0: return None
        return (g,pay)
    except RuntimeError as e:
        if not str(e).startswith("Safe stage failed:"): raise
        return None
    finally: revert(s)

def quote(kind,target,vault,selector):
    if kind=="B" and call(vault,selector)[-40:]!=prefix(target):
        return None, "strategy changed"
    op,to,data=harvest(kind,target)
    s=snap()
    try:
        before=balances()
        r=send(SAFE,to,data,5_000_000)
        if r["status"]!="0x1": return None, "harvest reverted"
        pay=delta(before,balances())
        val=usd(pay)
        if min(pay)<0 or val<=0: return None, "no positive caller payout"
        gas=beneficiary(r)
        return {"gas":gas,"payout":pay,"usd":val,"usdPerGas":val/gas},None
    finally: revert(s)

def knap(rows,budget):
    quantum=5000
    b=max(0,int(budget)//quantum)
    dp=[(0,0)]*(b+1)
    for i,q in enumerate(rows):
        cost=(max(21000,q["gas"]-21000)+quantum-1)//quantum
        for j in range(b,cost-1,-1):
            val,bits=dp[j-cost]
            val+=round(q["usd"]*10**12)
            if val>dp[j][0]: dp[j]=(val,bits|(1<<i))
    return [q for i,q in enumerate(rows) if (dp[b][1]>>i)&1]

def stage(base,universe,seed):
    b0=measure(base,[])
    assert b0 is not None
    basegas=b0[0]
    best=([],b0); seen=set(); tested=0
    def test(rows):
        nonlocal best,tested
        key=tuple(sorted(q["target"] for q in rows))
        if not key or key in seen or tested>=40: return None
        seen.add(key);tested+=1
        r=measure(base,rows)
        if r and (usd(r[1]),r[0])>(usd(best[1][1]),best[1][0]): best=(list(rows),r)
        return r
    seed_rows=[q for q in universe if q["target"] in seed]
    print("SAFE_STAGE_SEARCH",len(base),basegas,"seed",len(seed_rows),flush=True)
    baseline=test(seed_rows)
    if baseline:
        picks=list(seed_rows); exact=baseline[0]
        for q in universe:
            if tested>=18: break
            if q in picks or q["gas"]-21000>CAP-exact+220000: continue
            r=test(picks+[q])
            if r and usd(r[1])>=usd(baseline[1]):
                picks.append(q);exact=r[0]
    for change in [-600000,-300000,0,180000,360000,540000,720000,900000,1080000,1260000,1440000,1620000]:
        test(knap(universe,CAP-basegas+change))
    # Check exact single additions and swaps near the boundary, never exchange
    # measured caller payout for a fuller transaction.
    for q in universe:
        picks,r=best
        if q in picks: continue
        if q["gas"]-21000 <= CAP-r[0]+180000:
            test(picks+[q])
        for old in sorted(picks,key=lambda p:p["usdPerGas"])[:2]:
            if q["usd"]<=old["usd"]: continue
            if q["gas"]-old["gas"] > CAP-r[0]+180000: continue
            test([p for p in picks if p!=old]+[q])
        if tested>=40: break
    picks,proof=best
    final=combined(base,picks)
    # Bound the gas limit required before refunds by executing the same candidate
    # with successively tighter gas limits on snapshot-restored local state.
    low=proof[0];high=FIT_LIMIT
    for _ in range(6):
        mid=(low+high)//2
        if check_exec(final,mid): high=mid
        else: low=mid+1
    before=balances()
    used=safe_exec(final);pay=delta(before,balances())
    assert used<=CAP and used==proof[0] and pay==proof[1], (used,pay,proof)
    assert min(pay)>=0 and picks and usd(pay)>0
    return final, {"baseGas":basegas,"gas":used,"headroom":CAP-used,"requiredGasUpper":high,"requiredGasLower":low,"forkGasLimit":FIT_LIMIT,"rewards":pay,"grossUsd":usd(pay),"picks":picks,
                    "previousOnSameFork":None if baseline is None else {"gas":baseline[0],"rewards":baseline[1]},
                    "creationCalldataBytes":sum(len(d)//2 for op,t,d in base if op=="01"),
                    "calldataBytes":len(multisend(final))//2,"calls":len(final),"refillTrials":tested}

def main():
    assert ENDPOINT=="http://127.0.0.1:18548"
    proc=subprocess.Popen(["anvil","--host","127.0.0.1","--port","18548","--fork-url","https://eth.drpc.org","--fork-block-number",str(CHAIN_PIN),"--chain-id","1","--silent"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    try:
        for _ in range(120):
            try: assert load_rpc("eth_chainId")=="0x1"; break
            except (OSError, RuntimeError): time.sleep(.25)
        block=load_rpc("eth_getBlockByNumber",[hex(CHAIN_PIN),False])
        assert block["hash"]==CHAIN_HASH
        for a in [SAFE,OWNER]:
            assert load_rpc("anvil_impersonateAccount",[a]) is not False
            load_rpc("anvil_setBalance",[a,hex(100*10**18)])
        assert amt(SAFE,"affed0e0")==77
        baseline_gold_nav=amt(GOLD_VAULT,"01e1d114")
        baseline_wbtc_nav=amt(WBTC_VAULT,"01e1d114")
        f=pathlib.Path("out/cywbtc-single-safe-calldata.txt")
        one=prefix(f.read_text().strip())
        inner=decode(one)
        assert len(inner)==32 and len([x for x in inner if x[0]=="01"])==9
        # First six creates are independent of the manager; the last three create
        # manager, harvest fuse, and dispatcher in dependency order before cutover.
        assert all(a[0]=="01" for a in inner[:9]) and all(a[0]=="00" for a in inner[9:])
        assert len({(k,t) for k,t,*_ in INVENTORY})==len(INVENTORY)
        # Search weights are the 53 individually fork-measured gas and rewards in
        # run 48851792781 (block 26608847); finalists use this run's exact full
        # sequential calls and newly measured total rewards, not the weights.
        weights=json.loads("{\"0x7cdb12711ee0b1551d27c71e0dd00515571bb051\":[1050088,\"39169942364245\",\"0\"],\"0xb84637ab9be835580821a67823f414ffd0bbf625\":[588525,\"0\",\"233604758509789920\"],\"0x2f1460b438d6a41066374de7bc6a4806ee77234f\":[1462542,\"46614628223759\",\"0\"],\"0x44e139b83c450e22f9a2cae2910df5f17a51b511\":[1812450,\"57656006968972\",\"0\"],\"0xa503cb8cca25f15439e15b4be08893bddaf5e69b\":[1853878,\"57282113013767\",\"0\"],\"0x3fb835e01aa4e6c6db5fe1e6cfae28a159c0c1e3\":[1235628,\"38063940538679\",\"0\"],\"0x869d21f6641bcd9833e452611c18d5625e82363f\":[2185544,\"62421213654066\",\"0\"],\"0x7ef8ce6778525278f01688a826ee1ae028f81865\":[1382401,\"37004543626805\",\"0\"],\"0x7d6b0d7e8f5e78c0890f9e512ed70f57fd225cac\":[618817,\"0\",\"186035880481170208\"],\"0xf0282ad59951c6921352327cd8ea788fb88aa324\":[2150573,\"56487751371682\",\"0\"],\"0xe1fd4e1f6315c9ccfb2ecd596e8f832735da92d1\":[1262218,\"33080220162573\",\"0\"],\"0x41a898203ba29739f936feb679a5de134124c21a\":[1644000,\"41333622356187\",\"0\"],\"0x4f9484c76466c810d255fd8616dc0835e3b35cc4\":[1402829,\"35212270614926\",\"0\"],\"0xadcd9293f14297d23abc925008b84192b3643ebe\":[995547,\"24014030492556\",\"0\"],\"0x3fd407ce01f696d9edfe64c4f251f61852b6ced8\":[536676,\"0\",\"136862332202453424\"],\"0x415f30505368fa1db82feea02eb778be04e75907\":[646306,\"0\",\"162883533275310336\"],\"0x2f2e7f97a3002d69908bf86e7284a5380d9c83f7\":[1842534,\"38526420012283\",\"0\"],\"0x9be14cd78f3eb9aa8d8e324d5ab95519901ebf05\":[1897726,\"38318398521095\",\"0\"],\"0x20004685096fe3ca477123fc2cc80315c92cd291\":[533785,\"0\",\"121276113994571072\"],\"0xcfc25170633581bf896cb6cdee170e3e3aa59503\":[576601,\"0\",\"129240206798782768\"],\"0xb069d59fddfe8e2e6e624951e306d4fdc056fa82\":[629641,\"0\",\"139793528186086064\"],\"0x4e227d29b33b77113f84bcc189a6f886755a1f24\":[626063,\"0\",\"138936231385911472\"],\"0x3eee269d2e9c95584a9be30825ec38de2d9eef51\":[2331273,\"44997145407420\",\"0\"],\"0x4cca994645c406c709ce712960004d11c40a9282\":[536664,\"0\",\"116898924317496864\"],\"0xbc35b29e6100ea08f49a39cb0e4592d8425aa74e\":[1214656,\"23213135644628\",\"0\"],\"0x478ce70159a534634b4a0cead98210a219409232\":[1419515,\"27099454799911\",\"0\"],\"0xe63b50b44d18a63fcfc47f191837b49b046b6b18\":[550897,\"0\",\"116828943724200768\"],\"0x62db315a178b91ea3a7b82eb6aac5d21580ca709\":[533797,\"0\",\"107511961923172096\"],\"0x479dfb03cddea20dc4e8788b81fd7c7a08fd3555\":[578356,\"0\",\"116011948529830688\"],\"0xc2075702490f0426e84e00d8b328119027813ac5\":[643835,\"0\",\"126034146869337360\"],\"0x81d837437fd18736ffd3b5c9a5a2aa835c7637e7\":[645895,\"0\",\"124975749954712448\"],\"0x597ef18ce53fb03a43b740ab361e36d5eb69339d\":[556304,\"0\",\"106746758072508736\"],\"0x6fe4b79ff8f6be2d28f05a09e59652626e64a388\":[1404592,\"23636423988603\",\"0\"],\"0x978ba3517d1f0ffd8758b2e0d2187e7f63342421\":[615527,\"0\",\"116449631196016704\"],\"0xd5be6a05b45aed524730b6d1cc05f59b021f6c87\":[630573,\"0\",\"118238203628967696\"],\"0xa198789952068ed1f1e55a66ff8ef8641915f992\":[613189,\"0\",\"112365787436160032\"],\"0x8d867bef70c6733ff25cc0d1caa8aa6c38b24817\":[584862,\"0\",\"104518724853981776\"],\"0xef346c46d648e654727b8280676e64bdf8e5654d\":[571556,\"0\",\"98006767753668208\"],\"0x8abf0a7e4b59ace59cb214fcb158285cd7cf7c3f\":[586761,\"0\",\"96457954107245264\"],\"0xbe6228125448e40f5dcbb2dbdf7ff3f5721000b4\":[578344,\"0\",\"94731754420166128\"],\"0x9d81d64a0e17d02ea8fd962fa13f4b89146d9a43\":[563754,\"0\",\"81185929425425616\"],\"0x8f5e52be9b7bde850ba13e40284f63f14677058f\":[616588,\"0\",\"78016133538497952\"],\"0xad6d1a4b1b2f33712a8b18bedc95c0a1f9832269\":[578356,\"0\",\"61600008684612024\"],\"0xd8b712d29381748db89c36bca0138d7c75866ddf\":[577087,\"0\",\"59021997356650584\"],\"0x15f5afe9d57e1c0321fc875a9c9bb5170fdf4b0d\":[1539641,\"11169182780223\",\"0\"],\"0xf61f22a1c79946932ebc3465cb5b3042dd5f1859\":[1120814,\"7571379453074\",\"0\"],\"0xb52d57d928f6ef6a4d212caf6b9d4d4816358b37\":[582150,\"0\",\"27981222493403868\"],\"0xecbcf829742987c0600e0ee1117a32d09451882e\":[692524,\"0\",\"31249442420345000\"],\"0xf3f6d6d412a77b680ec3a5e35ebb11bbec319739\":[528697,\"0\",\"21899292371194224\"],\"0x46b17b13490ff4dcd435d5d06f9bf8649e2911aa\":[594883,\"0\",\"23879681393681912\"],\"0xf69fb60b79e463384b40dbfdfb633ab5a863c9a2\":[604234,\"0\",\"17977297526950392\"],\"0xef861171cd2789fe2a4f3941be75a20cd4c4ec40\":[550570,\"0\",\"5751152185257603\"],\"0x016c0930757671358eda5704ac0c156cec70ec30\":[595373,\"0\",\"511964347711776\"]}")
        selector=subprocess.check_output(["cast","sig","strategy()"],text=True).strip()
        rows=[]; invalid=[]
        for k,target,vault,name in INVENTORY:
            if k=="B" and call(vault,selector)[-40:]!=prefix(target):
                invalid.append({"target":target,"why":"strategy changed"});continue
            gas,*old=weights[target];pay=list(map(int,old));val=usd(pay)
            rows.append({"kind":k,"target":target,"name":name,"gas":gas,"usd":val,"payout":pay,"usdPerGas":val/gas})
        assert rows and len(rows)+len(invalid)==len(INVENTORY)
        rows.sort(key=lambda q:(-q["usdPerGas"],-q["usd"],q["target"]))
        print("HARVEST_RANK",json.dumps({"block":CHAIN_PIN,"evaluated":len(INVENTORY),"candidatePositive":len(rows),"top":rows[:5]}),flush=True)
        first,a=stage(inner[:6],[q for q in rows if q['target'] not in PRIOR[1]],PRIOR[0])
        assert amt(SAFE,"affed0e0")==78
        assert amt(WBTC_VAULT,"01e1d114")==baseline_wbtc_nav and amt(GOLD_VAULT,"01e1d114")==baseline_gold_nav
        assert call(GOLD_VAULT,"0x4c49cc05".removeprefix("0x")+"a64099d2".ljust(64,"0")).endswith("7f066d22c6a915d5dce8a450afec3000d8698d62")
        used={(q["kind"],q["target"]) for q in a["picks"]}
        second,b=stage(inner[6:],[q for q in rows if (q["kind"],q["target"]) not in used],PRIOR[1])
        assert amt(SAFE,"affed0e0")==79
        assert amt(WBTC_VAULT,"01e1d114")==baseline_wbtc_nav and amt(GOLD_VAULT,"01e1d114")==baseline_gold_nav
        assert call(GOLD_VAULT,"0x4c49cc05".removeprefix("0x")+"a64099d2".ljust(64,"0")).endswith("7846bed0b55048db0e6a5388b89e92f091984d59")
        for i,data,summ in [(1,first,a),(2,second,b)]:
            z="0x"+multisend(data)
            pathlib.Path(f"out/cywbtc-harvest-split-{i}.txt").write_text(z+"\n")
            summ["calldataSha256"]=hashlib.sha256(z.encode()).hexdigest()
        proof={"block":CHAIN_PIN,"header":CHAIN_HASH,"evaluated":len(INVENTORY),"positiveRows":len(rows),"phases":[a,b],"ranked":rows,"excluded":invalid}
        pathlib.Path("out/cywbtc-harvest-split-proof.json").write_text(json.dumps(proof,indent=2)+"\n")
        print("HARVEST_SPLIT",json.dumps({k:proof[k] for k in ["block","header","evaluated","positiveRows","phases"]}),flush=True)
    finally:
        proc.terminate(); proc.wait(timeout=15)
if __name__=="__main__": main()
