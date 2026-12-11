import hashlib, json, os, pathlib, sys, subprocess, time
from urllib.request import Request, urlopen

# Pins this rehearsal only. No Safe owner key or remote transaction submission.
ENDPOINT = "http://127.0.0.1:18548"
CHAIN_PIN = 26608533
CHAIN_HASH = "0xfb443f01b5304eeac7b5391269707bb1dc641e33c8f40ba8c1bade38c4a60ff5"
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
GUARD = 15_450_000

def load_rpc(method, args=None):
    data = json.dumps({"jsonrpc":"2.0","id":1,"method":method,"params":args or []}).encode()
    with urlopen(Request(ENDPOINT,data,{"Content-Type":"application/json"}),timeout=30) as resp:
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
def safe_exec(inner, gas=CAP):
    payload=dynamic(multisend(inner))
    signature=dynamic(aw(OWNER)+w(0)+"01")
    args=aw(MULTI)+w(0)+w(320)+w(1)+w(0)*5+w(320+len(payload)//2)
    r=send(OWNER,SAFE,"6a761202"+args+payload+signature,gas)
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
def trial(base,picks):
    s=snap()
    try: return safe_exec(combined(base,picks))
    except RuntimeError: return None
    finally: revert(s)

# Each full Safe stage is simulated including creation overhead. Estimates are
# incremental only for selection; strict verification uses actual sequential gas.
def stage(base,universe):
    s=snap()
    try: basegas=safe_exec(base)
    finally: revert(s)
    assert basegas
    print("BASE_STAGE",len(base),basegas,flush=True)
    picks=[]; rough=basegas
    for q in universe:
        # Single-transaction cost overstates marginal batch overhead by about 21k.
        cost=max(21000,q["gas"]-21000)
        if rough+cost+85000 <= GUARD:
            picks.append(q);rough+=cost
    exact=trial(base,picks)
    while picks and (exact is None or exact>GUARD):
        picks.pop(); exact=trial(base,picks)
    assert exact is not None and exact<=GUARD
    tested=0
    for q in universe:
        if q in picks or q["gas"]-25000>GUARD-exact+150000: continue
        if tested>=8: break
        tested+=1
        g=trial(base,picks+[q])
        if g is not None and g<=GUARD: picks.append(q);exact=g
    before=balances(); final=combined(base,picks)
    used=safe_exec(final); after=balances(); pay=delta(before,after)
    assert used<=GUARD
    assert all(a>=0 for a in pay) and (not picks or usd(pay)>0)
    return final, {"baseGas":basegas,"gas":used,"rewards":pay,"grossUsd":usd(pay),"picks":picks,
                    "creationCalldataBytes":sum(len(d)//2 for op,t,d in base if op=="01"),
                    "calldataBytes":len(multisend(final))//2,"calls":len(final),"refillTrials":tested}

def main():
    assert ENDPOINT=="http://127.0.0.1:18548"
    proc=subprocess.Popen(["anvil","--host","127.0.0.1","--port","18548","--fork-url",os.environ["ETH_FORK_RPC"],"--fork-block-number",str(CHAIN_PIN),"--chain-id","1","--silent"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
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
        # Candidate payout quotes measured in separate read-only latest-state balance-delta calls.
        # Only shortlisted batches accepted and measured by the actual sequential Safe fork.
        quote_cache=json.loads("{\"0xf61f22a1c79946932ebc3465cb5b3042dd5f1859\":{\"a\":[\"3090040723510\",\"0\"],\"g\":1268395},\"0x15f5afe9d57e1c0321fc875a9c9bb5170fdf4b0d\":{\"a\":[\"4578673373054\",\"0\"],\"g\":2046528},\"0x7cdb12711ee0b1551d27c71e0dd00515571bb051\":{\"a\":[\"36974234996286\",\"0\"],\"g\":1425151},\"0x44e139b83c450e22f9a2cae2910df5f17a51b511\":{\"a\":[\"56991504598009\",\"0\"],\"g\":2438611},\"0x2f1460b438d6a41066374de7bc6a4806ee77234f\":{\"a\":[\"46129976577713\",\"0\"],\"g\":2015772},\"0xa503cb8cca25f15439e15b4be08893bddaf5e69b\":{\"a\":[\"57044977133355\",\"0\"],\"g\":2528433},\"0xf69fb60b79e463384b40dbfdfb633ab5a863c9a2\":{\"a\":[\"0\",\"21598907572729751\"],\"g\":674617},\"0x4f9484c76466c810d255fd8616dc0835e3b35cc4\":{\"a\":[\"14435011442871\",\"0\"],\"g\":1892091},\"0x3fb835e01aa4e6c6db5fe1e6cfae28a159c0c1e3\":{\"a\":[\"36998340709522\",\"0\"],\"g\":1719670},\"0x869d21f6641bcd9833e452611c18d5625e82363f\":{\"a\":[\"61797970377117\",\"0\"],\"g\":2942551},\"0x7ef8ce6778525278f01688a826ee1ae028f81865\":{\"a\":[\"36618440393802\",\"0\"],\"g\":1859154},\"0x4e227d29b33b77113f84bcc189a6f886755a1f24\":{\"a\":[\"0\",\"56702607253651904\"],\"g\":760398},\"0x41a898203ba29739f936feb679a5de134124c21a\":{\"a\":[\"39334691430733\",\"0\"],\"g\":2065380},\"0xadcd9293f14297d23abc925008b84192b3643ebe\":{\"a\":[\"23465934114454\",\"0\"],\"g\":1319653},\"0xf0282ad59951c6921352327cd8ea788fb88aa324\":{\"a\":[\"56078752868598\",\"0\"],\"g\":3274198},\"0xe1fd4e1f6315c9ccfb2ecd596e8f832735da92d1\":{\"a\":[\"31443249701776\",\"0\"],\"g\":1713880},\"0xb069d59fddfe8e2e6e624951e306d4fdc056fa82\":{\"a\":[\"0\",\"137647600643405493\"],\"g\":724106},\"0xcfc25170633581bf896cb6cdee170e3e3aa59503\":{\"a\":[\"0\",\"126576228122404445\"],\"g\":664010},\"0x415f30505368fa1db82feea02eb778be04e75907\":{\"a\":[\"0\",\"157659752751956214\"],\"g\":826650},\"0xecbcf829742987c0600e0ee1117a32d09451882e\":{\"a\":[\"0\",\"12820284069885127\"],\"g\":763082},\"0x62db315a178b91ea3a7b82eb6aac5d21580ca709\":{\"a\":[\"0\",\"101759092304949835\"],\"g\":522189},\"0x2f2e7f97a3002d69908bf86e7284a5380d9c83f7\":{\"a\":[\"38611155891532\",\"0\"],\"g\":2465378},\"0x3fd407ce01f696d9edfe64c4f251f61852b6ced8\":{\"a\":[\"0\",\"124633778078828561\"],\"g\":610135},\"0xe63b50b44d18a63fcfc47f191837b49b046b6b18\":{\"a\":[\"0\",\"113380418838015979\"],\"g\":634407},\"0xc2075702490f0426e84e00d8b328119027813ac5\":{\"a\":[\"0\",\"125728208586279435\"],\"g\":739129},\"0x597ef18ce53fb03a43b740ab361e36d5eb69339d\":{\"a\":[\"0\",\"99508847268516048\"],\"g\":530896},\"0x7d6b0d7e8f5e78c0890f9e512ed70f57fd225cac\":{\"a\":[\"0\",\"162495879847799642\"],\"g\":753495},\"0xa198789952068ed1f1e55a66ff8ef8641915f992\":{\"a\":[\"0\",\"110574695097695145\"],\"g\":656670},\"0x4cca994645c406c709ce712960004d11c40a9282\":{\"a\":[\"0\",\"102030674035640113\"],\"g\":498920},\"0x8d867bef70c6733ff25cc0d1caa8aa6c38b24817\":{\"a\":[\"0\",\"104291848322775393\"],\"g\":671987},\"0xbc35b29e6100ea08f49a39cb0e4592d8425aa74e\":{\"a\":[\"23121385727815\",\"0\"],\"g\":1688586},\"0x479dfb03cddea20dc4e8788b81fd7c7a08fd3555\":{\"a\":[\"0\",\"114262917719737963\"],\"g\":744432},\"0x9d81d64a0e17d02ea8fd962fa13f4b89146d9a43\":{\"a\":[\"0\",\"33307047969405210\"],\"g\":627772},\"0xb84637ab9be835580821a67823f414ffd0bbf625\":{\"a\":[\"0\",\"182148323275390860\"],\"g\":681229},\"0xbe6228125448e40f5dcbb2dbdf7ff3f5721000b4\":{\"a\":[\"0\",\"38864309505709193\"],\"g\":747708},\"0x9be14cd78f3eb9aa8d8e324d5ab95519901ebf05\":{\"a\":[\"37708820710079\",\"0\"],\"g\":2844988},\"0x8abf0a7e4b59ace59cb214fcb158285cd7cf7c3f\":{\"a\":[\"0\",\"96247860495528522\"],\"g\":675851},\"0x978ba3517d1f0ffd8758b2e0d2187e7f63342421\":{\"a\":[\"0\",\"115931876896330035\"],\"g\":812144},\"0xd5be6a05b45aed524730b6d1cc05f59b021f6c87\":{\"a\":[\"0\",\"113290096294242702\"],\"g\":765769},\"0x3eee269d2e9c95584a9be30825ec38de2d9eef51\":{\"a\":[\"42748474783974\",\"0\"],\"g\":3201681},\"0xef346c46d648e654727b8280676e64bdf8e5654d\":{\"a\":[\"0\",\"97639321104844656\"],\"g\":724106},\"0x81d837437fd18736ffd3b5c9a5a2aa835c7637e7\":{\"a\":[\"0\",\"118280844149172856\"],\"g\":812691},\"0x6fe4b79ff8f6be2d28f05a09e59652626e64a388\":{\"a\":[\"23116577898780\",\"0\"],\"g\":1938712},\"0x478ce70159a534634b4a0cead98210a219409232\":{\"a\":[\"25069676003832\",\"0\"],\"g\":1902105},\"0xef861171cd2789fe2a4f3941be75a20cd4c4ec40\":{\"a\":[\"0\",\"5609917493039591\"],\"g\":498213},\"0x20004685096fe3ca477123fc2cc80315c92cd291\":{\"a\":[\"0\",\"94419912807180841\"],\"g\":524650},\"0x46b17b13490ff4dcd435d5d06f9bf8649e2911aa\":{\"a\":[\"0\",\"18623651123467950\"],\"g\":623357},\"0xf3f6d6d412a77b680ec3a5e35ebb11bbec319739\":{\"a\":[\"0\",\"21899292371194223\"],\"g\":631123},\"0xb52d57d928f6ef6a4d212caf6b9d4d4816358b37\":{\"a\":[\"0\",\"27981222493403869\"],\"g\":637458},\"0xd8b712d29381748db89c36bca0138d7c75866ddf\":{\"a\":[\"0\",\"58456464570222903\"],\"g\":656315},\"0xad6d1a4b1b2f33712a8b18bedc95c0a1f9832269\":{\"a\":[\"0\",\"48030471229689335\"],\"g\":657466},\"0x016c0930757671358eda5704ac0c156cec70ec30\":{\"a\":[\"0\",\"511964347711776\"],\"g\":659146},\"0x8f5e52be9b7bde850ba13e40284f63f14677058f\":{\"a\":[\"0\",\"77558496967838890\"],\"g\":660296}}")
        rows=[]; invalid=[]
        for k,target,vault,name in INVENTORY:
            z=quote_cache.get(target,{}); a=z.get("a")
            if a is None:
                invalid.append({"target":target,"why":"unavailable live quote"}); continue
            pay=list(map(int,a)); revenue=usd(pay); g=z["g"]
            if revenue<=0 or min(pay)<0:
                invalid.append({"target":target,"why":"nonpositive live quote"}); continue
            rows.append({"kind":k,"target":target,"name":name,"gas":g,"payout":pay,"usd":revenue,"usdPerGas":revenue/g})
        assert rows and len(rows)+len(invalid)==len(INVENTORY)
        rows.sort(key=lambda q:(-q["usdPerGas"],-q["usd"],q["target"]))
        print("HARVEST_RANK",json.dumps({"block":CHAIN_PIN,"evaluated":len(INVENTORY),"candidatePositive":len(rows),"top":rows[:5]}),flush=True)
        first,a=stage(inner[:6],rows)
        assert amt(SAFE,"affed0e0")==78
        assert amt(WBTC_VAULT,"01e1d114")==baseline_wbtc_nav and amt(GOLD_VAULT,"01e1d114")==baseline_gold_nav
        assert call(GOLD_VAULT,"0x4c49cc05".removeprefix("0x")+"a64099d2".ljust(64,"0")).endswith("7f066d22c6a915d5dce8a450afec3000d8698d62")
        used={(q["kind"],q["target"]) for q in a["picks"]}
        second,b=stage(inner[6:],[q for q in rows if (q["kind"],q["target"]) not in used])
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
