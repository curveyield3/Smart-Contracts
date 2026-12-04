const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const solc = require('solc');
const {ethers} = require('ethers');
const assert = require('node:assert/strict');
const dir = __dirname;
const sources = {};
const expected = {3:'4fa102c89c5b355b3f0038b568845456103f96d4ba524d6e9233095083d4b9ef',4:'af5a2f6c5b5030a633e52f1d40dfabffd1c4dc44cebba72b68d3026f49cd88ff'};
for(const v of [3,4]){
  const name='CurveYieldMorphoTaxVaultFactory_v'+v+'.sol';
  const content=fs.readFileSync(path.join(dir,name),'utf8');
  assert.equal(crypto.createHash('sha256').update(content).digest('hex'),expected[v]);
  sources[name]={content};
}
const input={language:'Solidity',sources,settings:{optimizer:{enabled:true,runs:200},evmVersion:'cancun',outputSelection:{'*':{'*':['abi','evm.bytecode.object','evm.deployedBytecode.object']}}}};
const output=JSON.parse(solc.compile(JSON.stringify(input),{import: p=>{
  try{return {contents:fs.readFileSync(require.resolve(p.replace('@openzeppelin-4/','@openzeppelin/')),'utf8')}}catch(e){return {error:String(e)}}
}}));
for(const e of output.errors||[]) console.log(e.formattedMessage);
assert(!(output.errors||[]).some(e=>e.severity==='error'));
const result={compiler:solc.version(),settings:input.settings,sourceHashes:expected,versions:{}};
function artifact(v, factory){
 const a=output.contracts['CurveYieldMorphoTaxVaultFactory_v'+v+'.sol']['CurveYieldMorphoTaxVault'+(factory?'Factory':'')+'V'+v];
 const runtime=a.evm.deployedBytecode.object.length/2, creation=a.evm.bytecode.object.length/2;
 assert(runtime<=24576 && creation<49152);
 return {a,runtime,creation};
}
for(const v of [3,4]){
 const vault=artifact(v,false),factory=artifact(v,true);
 result.versions[v]={vaultRuntime:vault.runtime,vaultCreation:vault.creation,factoryRuntime:factory.runtime,factoryCreation:factory.creation};
}
console.log('COMPILE',JSON.stringify(result));
fs.writeFileSync('morpho-tax-comparison.json',JSON.stringify(result,null,2));
async function main(){
 const rpc=new ethers.JsonRpcProvider('http://127.0.0.1:8545');
 assert.equal((await rpc.getNetwork()).chainId,1n);
 const block=await rpc.getBlock('latest');
 result.fork={chainId:1,number:block.number,hash:block.hash};
 const morpho='0xBEEF01735c132Ada46AA9aA4c54623cAA92A64CB';
 const native=new ethers.Contract(morpho,['function asset() view returns(address)','function maxDeposit(address) view returns(uint256)','function maxWithdraw(address) view returns(uint256)'],rpc);
 const usdc=await native.asset();
 assert.equal(usdc.toLowerCase(),'0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48');
 const signer=await rpc.getSigner(0), user=await signer.getAddress(), recipient=await (await rpc.getSigner(1)).getAddress();
 const token=new ethers.Contract(usdc,['function balanceOf(address) view returns(uint256)','function transfer(address,uint256) returns(bool)','function approve(address,uint256) returns(bool)'],signer);
 const whale='0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb';
 assert(await token.balanceOf(whale)>=1000000000n,'Morpho core USDC funding insufficient');
 await rpc.send('anvil_setBalance',[whale,'0x56BC75E2D63100000']);
 await rpc.send('anvil_impersonateAccount',[whale]);
 const tx=await rpc.send('eth_sendTransaction',[{from:whale,to:usdc,data:token.interface.encodeFunctionData('transfer',[user,1000000000n]),gas:'0x30d40'}]);
 assert.equal((await rpc.waitForTransaction(tx)).status,1);
 await rpc.send('anvil_stopImpersonatingAccount',[whale]);
 let snapshot=await rpc.send('evm_snapshot',[]);
 const gasLimit=2000000n;
 const amount=100000000n, fee=500000n;
 for(const v of [3,4]){
  if(v===4){assert(await rpc.send('evm_revert',[snapshot]));snapshot=await rpc.send('evm_snapshot',[]);}
  const fa=artifact(v,true).a,va=artifact(v,false).a;
  const f=await new ethers.ContractFactory(fa.abi,'0x'+fa.evm.bytecode.object,signer).deploy(recipient,{gasLimit:15000000n});
  const fr=await f.deploymentTransaction().wait();assert.equal(fr.status,1);
  const create=await (await f.createVault(morpho,'Benchmark vault','BM',50,50,{gasLimit:10000000n})).wait();
  const log=create.logs.map(x=>{try{return f.interface.parseLog(x)}catch{return null}}).find(x=>x?.name==='VaultCreated');
  assert(log);
  const vault=new ethers.Contract(log.args.vault,va.abi,signer);
  assert.equal((await rpc.getCode(await vault.getAddress())).slice(2).length/2,result.versions[v].vaultRuntime);
  assert.equal((await rpc.getCode(await f.getAddress())).slice(2).length/2,result.versions[v].factoryRuntime);
  await (await token.approve(await vault.getAddress(),ethers.MaxUint256)).wait();
  const metrics=result.versions[v];metrics.factoryDeployGas=fr.gasUsed.toString();metrics.createVaultGas=create.gasUsed.toString();metrics.scenarios={};
  async function measure(name,fn){const r=await (await fn()).wait();assert.equal(r.status,1);metrics.scenarios[name]={gas:r.gasUsed.toString(),hash:r.hash}; console.log('GAS',v,name,r.gasUsed.toString()); fs.writeFileSync('morpho-tax-comparison.json',JSON.stringify(result,null,2));}
  const recipientBefore=await token.balanceOf(recipient);
  await measure('firstDeposit',()=>vault['deposit(uint256,address)'](amount,user,{gasLimit}));
  assert(await vault.balanceOf(user)>0n);assert.equal(await token.balanceOf(recipient)-recipientBefore,fee/10n);
  const pps1=await vault.getPricePerFullShare();
  await measure('secondDeposit',()=>vault['deposit(uint256,address)'](amount,user,{gasLimit}));
  assert(await vault.getPricePerFullShare()>=pps1);
  const bal=await token.balanceOf(user);
  await measure('exactAssetWithdraw',()=>vault['withdraw(uint256,address,address)'](20000000n,user,user,{gasLimit}));
  assert.equal(await token.balanceOf(user)-bal,20000000n);
  const half=(await vault.balanceOf(user))/2n;
  const quote=await vault.previewRedeem(half);
  const prior=await token.balanceOf(user);
  await measure('partialRedeem',()=>vault.redeem(half,user,user,{gasLimit}));
  assert(await token.balanceOf(user)>prior);
  assert((await token.balanceOf(user)-prior)>=quote-2n);
  await measure('legacyDeposit',()=>vault['deposit(uint256)'](amount,{gasLimit}));
  await measure('legacyWithdraw',async()=>vault['withdraw(uint256)']((await vault.balanceOf(user))/4n,{gasLimit}));
  await measure('withdrawAll',()=>vault.withdrawAll({gasLimit}));
  assert.equal(await vault.totalSupply(),0n);
  metrics.passed=true; console.log('VERSION',v,JSON.stringify(metrics));
  fs.writeFileSync('morpho-tax-comparison.json',JSON.stringify(result,null,2));
 }
 console.log('COMPARISON',JSON.stringify(result));
}
main().catch(e=>{console.error(e);process.exitCode=1});
