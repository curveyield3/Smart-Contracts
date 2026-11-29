'use strict';
/* CurveYield Vault UI: screenshot-aligned presentation for Markets Worker v192; original vaults.js owns all transactions. */
(()=>{
const root=document.getElementById('page'),frame=document.getElementById('appFrame');
if(!root||!frame)return;
const create=location.pathname==='/vaults/create',manage=/^\/vaults\/0x[a-f0-9]{40}$/i.test(location.pathname),marketCreate=location.pathname==='/create';
if((!create&&!manage&&!marketCreate)||new URLSearchParams(location.search).get('chain')==='ethereum')return;
const validTabs=['overview','allocation','caps','timelocks','sentinel'];const requestedTab=new URLSearchParams(location.search).get('tab');let stage=1,discoveryExpanded=false,tab=validTabs.includes(requestedTab)?requestedTab:'overview';
for(const a of frame.querySelectorAll('a[href^="#/"]')){const h=a.getAttribute('href'),map={'#/overview':'/','#/markets':'/markets','#/vaults':'/vaults','#/portfolio/positions':'/portfolio','#/markets/create':'/create','#/vaults/create':'/vaults/create'};if(map[h])a.href=map[h];else if(h==='#/oracles'||h==='#/liquidations'){a.hidden=true;a.style.display='none'}}
for(const section of frame.querySelectorAll('.side-section'))if(/Favorites|My Vaults/.test(section.querySelector('.section-label')?.textContent||'')){section.hidden=true;section.style.display='none'};
for(const a of frame.querySelectorAll('.wordmark,.collapsed-create,.side-head .gold-btn'))a.href=a.matches('.wordmark')?'/':'/vaults/create';
const toggle=document.getElementById('sidebarToggle');
const sync=()=>{toggle?.setAttribute('aria-expanded',String(!frame.classList.contains('sidebar-collapsed')));toggle?.setAttribute('aria-label',frame.classList.contains('sidebar-collapsed')?'Expand sidebar':'Collapse sidebar')};
try{if(localStorage.getItem('cy-sidebar-collapsed')==='1')frame.classList.add('sidebar-collapsed')}catch{}
toggle?.addEventListener('click',()=>{frame.classList.toggle('sidebar-collapsed');try{localStorage.setItem('cy-sidebar-collapsed',frame.classList.contains('sidebar-collapsed')?'1':'0')}catch{}sync()});sync();
document.getElementById('menuToggle')?.addEventListener('click',()=>frame.classList.toggle('menu-open'));
frame.addEventListener('click',e=>{if(e.target===frame)frame.classList.remove('menu-open')});
const el=(tag,cls,content)=>{const e=document.createElement(tag);e.className=cls;e.innerHTML=content;return e};
function wizard(page){page.classList.add('cy-create');
const h=page.querySelector('.v-heading'),g=page.querySelector('.create-grid'),f=page.querySelector('.create-form'),summary=page.querySelector('.create-summary');
if(!h||!g||!f||!summary)return;
h.querySelector('h1').textContent='Create a vault';
h.querySelector('p').textContent='Set vault identity first, then review compatible adapters and protected deployment on Fraxtal.';
const steps=el('nav','cy-stepper','<div data-step="1"><b>1</b> Vault identity</div><div data-step="2"><b>2</b> Adapter & review</div>');
steps.setAttribute('aria-label','Creation stages');h.after(steps);
const description=el('p','cy-stage-description','');steps.after(description);
const controls=el('div','cy-stage-controls','<button type="button" data-back>← Back to identity</button><button type="button" data-next>Continue to adapter & review →</button>');
g.after(controls);
const cards=[...f.children].filter(x=>x.matches('.create-card:not(.lm-panel)')),lm=f.querySelector('.lm-panel');
function show(n){stage=n;
page.dataset.stage=String(n);for(const c of cards)c.hidden=n===2;if(lm)lm.hidden=n===1;summary.hidden=n===1;g.classList.toggle('cy-full',n===1);
controls.querySelector('[data-back]').hidden=n===1;controls.querySelector('[data-next]').hidden=n===2;
for(const a of steps.children){a.classList.toggle('active',a.dataset.step===String(n));a.classList.toggle('done',n===2&&a.dataset.step==='1')}
description.textContent=n===1?'Choose the asset, vault name, share symbol, and operator fee. No transaction is submitted on this page.':'Discover eligible lending markets and review the controller and vault deployment. Adapter onboarding, caps, and allocations occur after deployment in the permanent dashboard.'}
controls.querySelector('[data-back]').onclick=()=>{show(1);scrollTo(0,0)};
controls.querySelector('[data-next]').onclick=()=>{show(2);scrollTo(0,0)};show(stage)}

const cySafe=x=>String(x??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));

const unknown='Unavailable';
const amount=(raw,d)=>{
 if(raw==null)return unknown;
 try{const n=BigInt(raw),dec=d.decimals;if(!Number.isInteger(dec)||dec<0||dec>36)return n.toLocaleString()+' raw units';const unit=10n**BigInt(dec),whole=n/unit,frac=(n%unit).toString().padStart(dec,'0').replace(/0+$/,'').slice(0,6);return whole.toLocaleString()+(frac?'.'+frac:'')+' '+(d.assetSymbol||'tokens');}catch{return unknown}
};
const relative=raw=>{if(raw==null)return unknown;try{return (Number(BigInt(raw))/1e16).toLocaleString(undefined,{maximumFractionDigits:4})+'%'}catch{return unknown}};
const ratio=(raw,total)=>{try{if(raw==null||total==null||BigInt(total)===0n)return '—';return (Number(BigInt(raw)*10000n/BigInt(total))/100).toLocaleString(undefined,{maximumFractionDigits:2})+'%'}catch{return '—'}};
const addr=a=>a&&/^0x[a-f0-9]{40}$/i.test(a)?a:null;
const addressLink=a=>addr(a)?'<a class="cy-address" href="https://fraxscan.com/address/'+cySafe(a)+'" target="_blank" rel="noopener" title="'+cySafe(a)+'">'+cySafe(a.slice(0,8)+'…'+a.slice(-5))+' ↗</a>':unknown;
const cell=x=>'<td>'+cySafe(x)+'</td>';
const table=(heads,body)=>'<div class="cy-table-wrap"><table class="cy-data-table"><thead><tr>'+heads.map(h=>'<th scope="col">'+cySafe(h)+'</th>').join('')+'</tr></thead><tbody>'+body+'</tbody></table></div>';
const block=(title,desc,body)=>'<section class="cy-config-block"><h2>'+cySafe(title)+'</h2>'+(desc?'<p>'+cySafe(desc)+'</p>':'')+body+'</section>';
const row=(name,val)=>'<div class="cy-config-row"><strong>'+cySafe(name)+'</strong><span>'+cySafe(val)+'</span></div>';
const empty=(message,n)=>'<tr><td colspan="'+n+'" class="cy-empty">'+cySafe(message)+'</td></tr>';
let pendingRead=null,readAt=0;
function readiness(check,detail){
 const u='/api/vault-readiness?address='+encodeURIComponent(location.pathname.split('/').pop())+(check?'&check='+encodeURIComponent(check):'')+(detail?'&detail=1':'');
 const load=async()=>{const r=await fetch(u,{cache:'no-store'}),d=await r.json();if(!r.ok||!d.verified)throw Error(d.error||'Live vault configuration unavailable');return d};
 if(check||!detail)return load();
 if(pendingRead&&Date.now()-readAt<4000)return pendingRead;
 readAt=Date.now();pendingRead=load().catch(e=>{pendingRead=null;throw e});return pendingRead;
}
function allocationTable(d,caps=false){
 const a=d.adapters||[],cols=caps?['Name','Allocation','Absolute cap','Relative cap']:['Allocation','Allocated amount','Effective abs. cap','Effective rel. cap','Rate','Liquidity','% allocated'];
 let rows='';
 if(caps)rows+='<tr class="cy-table-group"><td colspan="4">Adapters · '+cySafe(d.adaptersLength??'unknown')+'</td></tr>';
 for(const x of a){const label='<td><strong>'+(x.market?addressLink(x.market):addressLink(x.address))+'</strong><small>'+(x.verified?'CurveYield market adapter':'Unclassified adapter')+' · '+addressLink(x.address)+'</small></td>';
 rows+='<tr>'+label+cell(amount(x.allocation,d))+cell(amount(x.absoluteCap,d))+cell(relative(x.relativeCap))+(caps?'':cell(unknown)+cell(unknown)+cell(ratio(x.allocation,d.totalAssets)))+'</tr>'}
 if(!caps&&d.idle!=null)rows+='<tr><td>Idle</td>'+cell(amount(d.idle,d))+cell('—')+cell('—')+cell('—')+cell(amount(d.idle,d))+cell(ratio(d.idle,d.totalAssets))+'</tr>';
 if(!a.length)rows+=empty(d.adaptersLength==='0'?'No enabled adapters':'Adapter inventory unavailable',cols.length);
 return table(cols,rows);
}
async function cyVaultReadinessView(tab,host,check){
 host.innerHTML=block('Reading live Fraxtal configuration','Verifying the vault factory and on-chain state…','');
 try{
 const d=await readiness(check,tab!=='timelocks');if(!host.isConnected||host.closest('.v-page')?.dataset.tab!==tab)return;
 const partial=d.adaptersComplete===false?' Adapter coverage is incomplete; unavailable values are not treated as zero.':'';
 if(tab==='overview'){
  host.innerHTML=block('Vault state','Factory-verified Fraxtal Vault V2 · public reads',row('Deposit asset',d.assetSymbol||d.asset||unknown)+row('Total assets',amount(d.totalAssets,d))+row('Idle balance',amount(d.idle,d))+row('Enabled adapters',d.adaptersLength??unknown)+row('Vault owner',d.owner||unknown)+row('Curator',d.curator||unknown));
 }else if(tab==='allocation'){
  const active=(d.adapters||[]).find(x=>x.address?.toLowerCase()===d.liquidityAdapter?.toLowerCase());
  const liquidity=d.liquidityAdapter==='0x0000000000000000000000000000000000000000'?'None configured':d.liquidityAdapter||unknown;
  host.innerHTML=block('Reallocate funds','Current on-chain allocations and effective adapter caps. Rates and withdrawal liquidity are not inferred from discovery APRs.'+partial,allocationTable(d))+block('Liquidity adapter','The configured adapter receives new deposits when enabled.',row('Active adapter',liquidity)+row('Current allocation',active?amount(active.allocation,d):unknown));
 }else if(tab==='caps'){
  host.innerHTML=block('Vault caps','Verified adapter-level caps. Market and collateral grouping are not available for this adapter architecture.'+partial,allocationTable(d,true));
 }else if(tab==='timelocks'){
  const rows=(d.timelocks||[]).map(x=>'<tr>'+cell(x.name)+cell(x.selector)+cell(x.seconds==null?unknown:(Number(x.seconds)/86400).toLocaleString(undefined,{maximumFractionDigits:4})+' days')+cell(x.abdicated==null?unknown:x.abdicated?'Yes':'No')+'</tr>').join('');
  host.innerHTML=block('Vault pending actions','Pending-action enumeration is not connected.', '<div class="cy-empty-panel">Queue status unavailable</div>')+block('Vault timelocks','Factory-verified function delays and abdication status.',table(['Function','Selector','Delay','Abdicated'],rows))+block('Market adapter timelocks','Adapter-specific delays are not yet enumerated.','');
 }else{
  const checks=(d.sentinelChecks||[]).map(x=>'<tr><td>'+addressLink(x.address)+'</td>'+cell(x.address?.toLowerCase()===d.owner?.toLowerCase()?'Vault owner':x.address?.toLowerCase()===d.curator?.toLowerCase()?'Vault curator':'Checked address')+cell(x.isSentinel==null?unknown:x.isSentinel?'Yes':'No')+'</tr>').join('');
  host.innerHTML=block('Allocation overview','Current verified exposure.'+partial,allocationTable(d))+block('Pending actions','Pending-action enumeration is not connected.','<div class="cy-empty-panel">Queue status unavailable</div>')+block('Sentinel permissions','Checked addresses only; not a complete roster.',table(['Address','Role','Sentinel'],checks||empty('No addresses available',3))+'<label class="v-field"><span>Verify another address</span><input data-cy-check placeholder="0x…" autocomplete="off" spellcheck="false"></label><button type="button" class="v-secondary" data-cy-check-role>Check sentinel status</button><p data-cy-error></p>')+block('Emergency actions','Emergency transaction controls are not available in this interface.','');
  host.querySelector('[data-cy-check-role]')?.addEventListener('click',()=>{const val=host.querySelector('[data-cy-check]')?.value?.trim();if(!addr(val)){host.querySelector('[data-cy-error]').textContent='Enter a complete address.';return}void cyVaultReadinessView('sentinel',host,val)});
 }
 }catch(e){if(host.isConnected&&host.closest('.v-page')?.dataset.tab===tab)host.innerHTML=block('On-chain data unavailable',String(e.message||e),'')}
}
function dashboard(page){
 page.classList.add('cy-manage');const h=page.querySelector('.v-heading'),g=page.querySelector('.create-grid'),f=page.querySelector('.create-form'),summary=page.querySelector('.create-summary');if(!h||!g||!f)return;
 const name=h.querySelector('h1')?.textContent||'Vault',crumb=page.querySelector('.topcrumb'),nameLabel=document.createElement('span');nameLabel.className='cy-vault-name';nameLabel.textContent='✦ '+name+' · Fraxtal';crumb?.lastElementChild?.replaceWith(nameLabel);const sub=h.querySelector('p'),eyebrow=h.querySelector('.create-eyebrow');if(eyebrow)eyebrow.hidden=true;
 const explorer=h.querySelector('a');if(explorer&&crumb){explorer.classList.add('cy-vault-explorer');explorer.textContent='Explorer ↗';crumb.append(explorer)}const review=summary?.querySelector('.create-eyebrow');if(review)review.textContent='VAULT READINESS';
 const nav=el('nav','cy-dashboard-tabs',validTabs.map(x=>'<button type="button" data-section="'+x+'">'+x[0].toUpperCase()+x.slice(1)+'</button>').join(''));nav.setAttribute('aria-label','Vault management pages');h.after(nav);
 const cards=[...f.children].filter(x=>x.matches('.create-card:not(.lm-panel)')),lm=f.querySelector('.lm-panel'),data=el('section','cy-not-yet','');f.prepend(data);
 const lmToggle=el('button','v-secondary cy-discovery-toggle','');lmToggle.type='button';lm?.before(lmToggle);
 let expanded=discoveryExpanded;
 function show(v){
 tab=v;page.dataset.tab=v;h.querySelector('h1').textContent=v[0].toUpperCase()+v.slice(1);
 if(sub)sub.textContent=({overview:'Review vault state, permissions, fees and setup.',allocation:'Move vault liquidity between markets and adapters.',caps:'Supply caps limit exposure to each enabled adapter.',timelocks:'Review function delays and queued configuration changes.',sentinel:'Inspect sentinel permissions and emergency-action availability.'})[v];
 for(const b of nav.children){b.classList.toggle('active',b.dataset.section===v);b.setAttribute('aria-current',b.dataset.section===v?'page':'false')}
 for(const card of cards)card.hidden=v!=='overview';
 const useMarket=v==='allocation'||v==='caps';lmToggle.hidden=!useMarket;lmToggle.textContent=(expanded?'Hide':'Open')+(v==='caps'?' adapter cap configuration':' market and adapter operations');lmToggle.setAttribute('aria-expanded',String(expanded&&useMarket));
 if(lm){lm.hidden=!useMarket||!expanded;const title=lm.querySelector('h2');if(title)title.textContent=v==='caps'?'Market and adapter caps':'Market discovery and reallocation';for(const section of lm.querySelectorAll('.lm-controls')){const t=section.querySelector('h4')?.textContent||'';section.hidden=v==='caps'?t!=='Risk caps':v==='allocation'?t==='Risk caps':false}}
 if(summary)summary.hidden=v!=='overview';g.classList.toggle('cy-full',v!=='overview');void cyVaultReadinessView(v,data)
 }
 lmToggle.onclick=()=>{expanded=!expanded;discoveryExpanded=expanded;lm.hidden=!expanded;lmToggle.textContent=(expanded?'Hide':'Open')+(tab==='caps'?' adapter cap configuration':' market and adapter operations');lmToggle.setAttribute('aria-expanded',String(expanded))};
 nav.querySelectorAll('button').forEach(b=>b.onclick=()=>{const url=new URL(location.href);url.searchParams.set('tab',b.dataset.section);history.replaceState(history.state,'',url);expanded=false;discoveryExpanded=false;show(b.dataset.section);scrollTo(0,0)});show(tab)
}

function decorate(){const page=root.querySelector('.v-page');if(!page||page.dataset.cyDecorated==='11')return;page.dataset.cyDecorated='11';if(create)wizard(page);else dashboard(page)}
new MutationObserver(()=>{if(root.querySelector('.v-page:not([data-cy-decorated="11"])'))decorate()}).observe(root,{childList:true});
decorate();
})();