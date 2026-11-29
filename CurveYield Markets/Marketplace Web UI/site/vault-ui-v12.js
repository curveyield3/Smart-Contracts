'use strict';
(()=>{
const root=document.getElementById('page'),frame=document.getElementById('appFrame');
if(!root||!frame)return;
const create=location.pathname==='/vaults/create',manage=/^\/vaults\/0x[a-f0-9]{40}$/i.test(location.pathname),marketCreate=location.pathname==='/create';
const app=location.pathname==='/vaults/app';if((!create&&!manage&&!marketCreate&&!app)||new URLSearchParams(location.search).get('chain')==='ethereum')return;
const validTabs=['overview','allocation','caps','timelocks','sentinel'];const requestedTab=new URLSearchParams(location.search).get('tab');let stage=1,discoveryExpanded=false,tab=validTabs.includes(requestedTab)?requestedTab:'overview';
for(const a of frame.querySelectorAll('a[href^="#/"]')){const h=a.getAttribute('href'),map={'#/overview':'/','#/markets':'/markets','#/vaults':'/vaults','#/portfolio/positions':'/portfolio','#/markets/create':'/create','#/vaults/create':'/vaults/create'};if(map[h])a.href=map[h];else if(h==='#/oracles'||h==='#/liquidations'){a.hidden=true;a.style.display='none'}}
for(const section of frame.querySelectorAll('.side-section'))if(/Favorites|My Vaults/.test(section.querySelector('.section-label')?.textContent||'')){section.hidden=true;section.style.display='none'};
for(const a of frame.querySelectorAll('.wordmark,.collapsed-create,.side-head .gold-btn'))a.href=a.matches('.wordmark')?'/':'/vaults/create';
for(const a of frame.querySelectorAll('a'))if(a.textContent.trim().replace(/^▧\s*/,'')==='Vaults App'||a.getAttribute('aria-label')==='Vaults App')a.href='/vaults/app';
const toggle=document.getElementById('sidebarToggle');
const sync=()=>{toggle?.setAttribute('aria-expanded',String(!frame.classList.contains('sidebar-collapsed')));toggle?.setAttribute('aria-label',frame.classList.contains('sidebar-collapsed')?'Expand sidebar':'Collapse sidebar')};
try{if(localStorage.getItem('cy-sidebar-collapsed')==='1')frame.classList.add('sidebar-collapsed')}catch{}
toggle?.addEventListener('click',()=>{frame.classList.toggle('sidebar-collapsed');try{localStorage.setItem('cy-sidebar-collapsed',frame.classList.contains('sidebar-collapsed')?'1':'0')}catch{}sync()});sync();
document.getElementById('menuToggle')?.addEventListener('click',()=>frame.classList.toggle('menu-open'));
frame.addEventListener('click',e=>{if(e.target===frame)frame.classList.remove('menu-open')});
const el=(tag,cls,content)=>{const e=document.createElement(tag);e.className=cls;e.innerHTML=content;return e};
function setupTitle(page,h,n,identity){
page.classList.add('cy-create','cy-setup');page.dataset.setupStage=String(n);
const title=h.querySelector('h1');title.textContent='CurveYield Vault V2 Setup';const mark=document.createElement('span');mark.className='cy-setup-brand';mark.setAttribute('aria-hidden','true');mark.textContent='✦';title.prepend(mark);
const p=h.querySelector('p');if(p){p.textContent=identity||'';p.hidden=!identity}
h.querySelector('.create-eyebrow')?.remove();page.querySelector('.topcrumb')?.remove();
const steps=el('nav','cy-stepper','<div data-step="1"><b>1</b> Vault Identity</div><div data-step="2"><b>2</b> Adapter</div>');
steps.setAttribute('aria-label','Vault setup stages');for(const x of steps.children){x.classList.toggle('active',Number(x.dataset.step)===n);x.classList.toggle('done',Number(x.dataset.step)<n);if(Number(x.dataset.step)<n)x.querySelector('b').textContent='✓';if(Number(x.dataset.step)===n)x.setAttribute('aria-current','step')}
h.after(steps);
}
const setupRow=(label,desc,value)=>{const d=el('div','cy-setup-row','<div><strong></strong><small></small></div><span class="cy-setup-value"></span>');d.querySelector('strong').textContent=label;d.querySelector('small').textContent=desc;d.querySelector('.cy-setup-value').textContent=value;return d};
const setupSection=(title,body)=>{const s=el('section','cy-setup-section','<h2></h2>');s.querySelector('h2').textContent=title;s.append(body);return s};
const setupCard=()=>el('div','cy-setup-card','');
const setupNote=(message)=>{const d=el('div','cy-setup-note','<span aria-hidden="true">ⓘ</span><p></p>');d.querySelector('p').textContent=message;return d};
function protectionPreview(live){
const box=setupCard();
if(live){box.append(live);return setupSection('Abdicate Gates',box)}
for(const [label,desc,note] of [
['Abdicate Receive Shares Gate','The vault permanently retains its current receive-shares gate.','With an empty gate, any address may receive shares.'],
['Abdicate Send Shares Gate','The vault permanently retains its current send-shares gate.','With an empty gate, shares may move freely.'],
['Abdicate Receive Assets Gate','The vault permanently retains its current withdrawal-recipient gate.','With an empty gate, any address may receive underlying assets on withdrawal.']]){
const row=setupRow(label,desc,'');const check=document.createElement('input');check.type='checkbox';check.disabled=true;check.setAttribute('aria-label',label);row.querySelector('.cy-setup-value').replaceChildren(check);row.classList.add('cy-protection-row');box.append(row,setupNote(note))
}
const agree=el('label','cy-agreement','<input type="checkbox" disabled> I understand these actions are permanent and irreversible.');box.append(agree);box.classList.add('cy-before-deployment');return setupSection('Abdicate Gates',box)
}
function setupField(field,address=false){
if(!field)return null;
const label=field.querySelector('span')?.textContent||'',desc=field.querySelector('small')?.textContent||'';
const row=setupRow(label,desc,'');const dest=row.querySelector('.cy-setup-value'),inp=field.querySelector('input');if(!inp)return field;
const id=inp.id;if(address)inp.placeholder='0x000…000';else if(id==='v-name')inp.placeholder='Vault Name';else if(id==='v-symbol')inp.placeholder='exSmbl';row.querySelector('strong').replaceWith(Object.assign(document.createElement('label'),{htmlFor:id,textContent:label}));dest.replaceChildren(inp);dest.classList.add('cy-field-value');if(id==='v-opfee'||id==='v-management-fee'){const pct=document.createElement('span');pct.className='cy-percent-suffix';pct.textContent='%';dest.append(pct);dest.classList.add('cy-percent-value');inp.inputMode='decimal'}if(address){const btn=field.querySelector('button');if(btn)dest.append(btn);dest.classList.add('cy-address-value')}else row.classList.add('cy-compact-field');if(id==='v-controller-allocator'||id==='v-controller-sentinel'){const optional=document.createElement('span');optional.className='cy-optional';optional.textContent='Optional';row.querySelector('label').append(optional);row.querySelector('small').textContent=desc.replace(/^Optional\s*·\s*/,'')}return row
}
function wizard(page){
const h=page.querySelector('.v-heading'),g=page.querySelector('.create-grid'),f=page.querySelector('.create-form'),summary=page.querySelector('.create-summary');if(!h||!g||!f||!summary)return;
setupTitle(page,h,1,'');const cards=[...f.children].filter(x=>x.matches('.create-card:not(.lm-panel)'));if(cards.length!==3)return;
const [asset,details,fees]=cards;const assetControls=asset.querySelector('.v-tokens'),custom=asset.querySelector('#v-custom')?.closest('label'),assetCard=setupCard();
const chain=setupRow('Chain','Network for the vault','');const chainSelect=document.createElement('select');chainSelect.setAttribute('aria-label','Chain');for(const [label,value] of [['Fraxtal','/vaults/create'],['Ethereum','/vaults/create?chain=ethereum']]){const o=document.createElement('option');o.textContent=label;o.value=value;chainSelect.append(o)}chainSelect.onchange=()=>location.assign(chainSelect.value);chain.querySelector('.cy-setup-value').replaceChildren(chainSelect);chain.classList.add('cy-chain-row');assetCard.append(chain);page.querySelector('.lm-chain-tabs')?.setAttribute('hidden','');
const assetRow=setupRow('Asset Token','The ERC-20 token vault depositors will supply','');const holder=assetRow.querySelector('.cy-setup-value');
if(assetControls){const choices=[...assetControls.querySelectorAll('button')],select=document.createElement('select');select.setAttribute('aria-label','Asset token');for(const btn of choices){const opt=document.createElement('option');opt.value=btn.dataset.token;opt.textContent=btn.textContent.trim();opt.selected=btn.classList.contains('active');select.append(opt)}select.onchange=()=>choices.find(b=>b.dataset.token===select.value)?.click();holder.replaceChildren(select);assetControls.hidden=true;assetCard.append(assetControls)}
assetRow.classList.add('cy-compact-field');assetCard.append(assetRow);if(custom)assetCard.append(setupField(custom));
const detailCard=setupCard();for(const field of details.querySelectorAll('.v-field')){const id=field.querySelector('input')?.id;detailCard.append(setupField(field,id!=='v-name'&&id!=='v-symbol'));if(id==='v-controller-owner'||id==='v-controller-curator')detailCard.append(setupNote('We recommend using a Safe or equivalent multisig for this role. A compromised EOA key may lead to loss of administrative control.'))}
const feeCard=setupCard();for(const field of fees.querySelectorAll('.v-field'))feeCard.append(setupField(field,field.querySelector('input')?.id?.includes('recipient')));
const action=summary.querySelector('#v-deploy'),alert=summary.querySelector('#vault-alert'),actionBox=el('div','cy-setup-action','');
if(action){if(!action.disabled&&action.textContent!=='Connect Wallet')action.textContent='Create Vault';actionBox.append(action)}if(alert)actionBox.append(alert);const note=setupNote('Vault creation fee: 0.1 FRAX, plus network gas. The factory creates the controller and vault in one transaction. Enter delegated controller roles; native ownership stays with the controller. Fee inputs are operator rates, in addition to CurveYield protocol fees.');const link=document.createElement('a');link.href='https://fraxscan.com/address/0x304bbd0ac28e2c36c2e842a9680dc4193f4cc514#code';link.target='_blank';link.rel='noopener';link.textContent='Verified factory ↗';note.querySelector('p').append(document.createElement('br'),link);actionBox.append(note);
const dead=setupCard();dead.classList.add('cy-before-deployment');dead.append(setupNote('Mints shares to a dead address to protect against ERC-4626 inflation attacks. This is a permanent, one-time deposit.'),setupRow('Shares to mint','Calculated after deployment','—'),setupRow('Token amount required','Verified mint quote after deployment','—'),el('label','cy-agreement','<input type="checkbox" disabled> I understand this deposits tokens permanently.'));
const after=el('div','cy-setup-divider','<span>After Vault Deployment</span>'),end=el('div','cy-setup-action','<button class="action-primary" disabled>Confirm Abdicate + Dead Deposit</button><small>Available after deployment. The curator submits selected gate actions together; Morpho batches execution and dead deposit immediately after any required token approval.</small>');
f.replaceChildren(setupSection('Chain & Asset',assetCard),setupSection('Vault Details',detailCard),setupSection('Fees',feeCard),actionBox,after,protectionPreview(),setupSection('Dead Deposit',dead),end);summary.hidden=true;
}
function setupExisting(page,mode){
const h=page.querySelector('.v-heading'),g=page.querySelector('.create-grid'),f=page.querySelector('.create-form'),summary=page.querySelector('.create-summary');if(!h||!g||!f)return;
const name=h.querySelector('h1')?.textContent||'Vault';setupTitle(page,h,mode==='adapter'?2:1,'Vault · '+name+' · '+location.pathname.split('/').pop());
const cards=[...f.children].filter(x=>x.matches('.create-card:not(.lm-panel)')),lm=f.querySelector('.lm-panel'),dead=f.querySelector('.v-dead');
if(summary){const alert=summary.querySelector('#vault-alert');if(alert)f.append(alert);summary.hidden=true}
const end=el('div','cy-setup-action','');const back=document.createElement('a');back.className='v-secondary';back.href=location.pathname;back.textContent='Open vault dashboard';end.append(back);
if(mode==='identity'){
const details=cards[0];const identity=setupCard();if(details){for(const item of [...details.children])if(item.tagName!=='H2')identity.append(item)}
f.prepend(setupSection('Vault Details',identity));for(const c of cards)c.hidden=true;if(lm)lm.hidden=true;
const after=el('div','cy-setup-divider','<span>After Vault Deployment</span>');const protection=f.querySelector('.cy-live-protection');f.append(after,protectionPreview(protection));if(dead){const box=setupCard();box.append(dead);f.append(setupSection('Dead Deposit',box))}if(protection){const action=protection.querySelector('#cy-protect-confirm');if(action&&!action.hidden){action.className='action-primary';end.prepend(action)}}
back.remove();const ready=protection?.dataset.setupReady==='true';const next=document.createElement('button');next.className='action-primary';next.textContent='Continue to Adapter';next.disabled=!ready;next.onclick=()=>location.assign(location.pathname+'?setup=adapter');end.append(next);f.append(end);return;
}
const omni=f.querySelector('.cy-omni-setup');if(omni){for(const c of cards)c.hidden=true;if(lm)lm.hidden=true;const note=setupNote('Adapters connect your vault to external yield sources. Without an adapter, deposited assets remain idle.');const p=note.querySelector('p');for(const message of ['The CurveYield Omni Adapter connects a single vault to multiple compatible lending and yield markets, each with its own risk parameters.','Setup uses two on-chain transactions: deploy the adapter through its factory, then connect it through the delegated curator using the controller. Market-specific caps are configured separately.']){const para=document.createElement('span');para.className='cy-note-paragraph';para.textContent=message;p.append(para)}const learn=document.createElement('a');learn.href='https://docs.morpho.org/curate/';learn.target='_blank';learn.rel='noopener';learn.textContent='Learn more ↗';p.append(learn);note.classList.add('cy-adapter-intro');f.prepend(note);f.append(omni,end);return;}
for(const c of cards)c.hidden=true;
const note=setupNote('Adapters connect your vault to external yield sources. CurveYield uses one adapter per eligible lending market. Select a market, deploy its adapter, submit and execute enablement after the applicable timelock, then set its supply caps.');const learn=document.createElement('a');learn.href='https://docs.morpho.org/curate/';learn.target='_blank';learn.rel='noopener';learn.textContent='Learn more ↗';note.querySelector('p').append(document.createElement('br'),learn);f.prepend(note);
if(lm){
const detail=lm.querySelector('.lm-detail'),steps=setupCard(),head=el('div','cy-adapter-head','<h2>Variable Rate Market Adapter</h2><span>Not verified</span>'),progress=el('div','cy-adapter-progress','<small>Progress unavailable until a market is selected</small><progress max="3" value="0"></progress>');steps.append(head,progress);
const val=label=>[...detail?.querySelectorAll('.v-line')||[]].find(x=>x.querySelector('span')?.textContent===label)?.querySelector('b')?.textContent;
const deployed=!!val('Adapter'),enabled=val('Enabled')==='Yes';let capped=false;try{capped=enabled&&BigInt(val('Absolute cap (raw)'))>0n&&parseFloat(val('Relative cap'))>0}catch{}
const deploy=detail?.querySelector('[data-lm-action="deploy"]'),submit=detail?.querySelector('[data-lm-action="addSchedule"]'),execute=detail?.querySelector('[data-lm-action="addExecute"]'),cap=detail?.querySelector('#lm-cap')?.closest('.lm-controls');
const completed=Number(deployed)+Number(enabled)+Number(capped);if(deploy||deployed){progress.querySelector('small').textContent=Math.round(completed/3*100)+'% complete';progress.querySelector('progress').value=completed;head.querySelector('span').textContent=enabled?'Active':'Not active'}
function step(title,description,done,active,body){const d=el('details','cy-adapter-step','<summary></summary><div class="cy-step-body"></div>');d.open=active;d.classList.toggle('complete',done);d.querySelector('summary').textContent=(done?'✓  ':'○  ')+title;const bodyEl=d.querySelector('.cy-step-body');const p=document.createElement('p');p.textContent=description;bodyEl.append(p);if(body)bodyEl.append(body);steps.append(d)}
const modal=(title,content)=>{const d=document.createElement('dialog');d.className='cy-setup-dialog';const top=el('header','cy-dialog-head','<h2></h2><button type="button" aria-label="Close">×</button>');top.querySelector('h2').textContent=title;d.append(top,content);top.querySelector('button').onclick=()=>d.close();d.addEventListener('close',()=>{d.remove()},{once:true});page.append(d);d.showModal()};
function reviewAction(button,title){if(!button)return null;const wrap=el('div','cy-review-action','');const trigger=document.createElement('button');trigger.type='button';trigger.className='action-primary';trigger.textContent=title;trigger.disabled=button.disabled;const home=el('div','cy-review-native','');home.hidden=true;home.append(button);wrap.append(trigger,home);trigger.onclick=()=>{const content=setupCard();content.append(setupRow('Adapter address','Verified selected adapter',val('Adapter')||'Unavailable'));const originalText=button.textContent;button.classList.add('action-primary');content.append(button);modal('Review Add Adapter',content);const d=content.closest('dialog');d?.addEventListener('close',()=>{if(wrap.isConnected){button.textContent=originalText;home.append(button)}},{once:true})};return wrap}
step('Deploy adapter','Deploy a new market-specific adapter contract to the network.',deployed,!!deploy,deploy);
const add=el('div','cy-setup-actions','');const sub=reviewAction(submit,'Submit Adapter'),exe=reviewAction(execute,'Execute Adapter Enablement');if(sub)add.append(sub);if(exe)add.append(exe);
step('Submit adapter','Submit for timelock review, then execute enablement when eligible.',enabled,deployed&&!enabled,add);
let capBody=null;if(cap){capBody=el('div','cy-review-action','');const open=document.createElement('button');open.type='button';open.className='action-primary';open.textContent='Set Adapter Cap';const home=el('div','cy-review-native','');home.hidden=true;home.append(cap);capBody.append(open,home);open.onclick=()=>{const content=setupCard();content.append(cap);modal('Set Adapter Cap',content);content.closest('dialog')?.addEventListener('close',()=>{if(capBody.isConnected)home.append(cap)},{once:true})}}
step('Set adapter caps','Set the maximum absolute and relative allocation to this adapter.',capped,enabled&&!capped,capBody);
if(detail){for(const x of detail.querySelectorAll('.lm-controls'))if(x!==cap)x.hidden=true;detail.classList.add('cy-setup-market-state')}
lm.after(steps)
}
f.append(end);
}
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
function decorate(){const page=root.querySelector('.v-page');if(!page||page.dataset.cyDecorated==='11')return;page.dataset.cyDecorated='11';if(create)wizard(page);else if(manage&&['identity','adapter'].includes(new URLSearchParams(location.search).get('setup')))setupExisting(page,page.querySelector('.cy-live-protection[data-setup-ready="true"]')?new URLSearchParams(location.search).get('setup'):'identity');else if(manage)dashboard(page)}
new MutationObserver(()=>{if(root.querySelector('.v-page:not([data-cy-decorated="11"])'))decorate()}).observe(root,{childList:true});
decorate();
})();