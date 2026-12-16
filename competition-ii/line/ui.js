(() => {
const $=id=>document.getElementById(id), C=globalThis.Combat, mode=globalThis.MODE, form=mode==='formation';
const art={protocol:'protocol-support.webp',rook:'rook.webp',bastion:'bastion.webp',saturn:'saturn.webp'};
const handles={protocol:'Protocol',switchback:'Switchback',relay:'Relay',bulkhead:'Bulkhead',sparks:'Sparks'};
const lookup=id=>[...s.units,...s.objects].find(o=>o.id===id);
const mk=(tag,cl,txt)=>{let el=document.createElement(tag);if(cl)el.className=cl;if(txt)el.textContent=txt;return el};
const svg={vehicle:'<svg viewBox="0 0 100 42" aria-hidden="true"><path fill="#efa05c" stroke="#24212e" stroke-width="3" d="M5 8h58l15 4 13 13 4 2v8H4Z"/><path fill="#314559" d="M68 14h9l11 11H68z"/><path fill="#f6d38f" d="M9 12h49v4H9z"/><circle fill="#17161d" cx="24" cy="34" r="7"/><circle fill="#17161d" cx="78" cy="34" r="7"/></svg>',object:'<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="#ffdc9c" stroke-width="2" d="M12 2l9 5v10l-9 5-9-5V7z M12 7v10 M7 12h10"/></svg>'};
let s, choice, busy=false, lock, last='', alert='';
function pos(u){
 if(!u||u.kind==='vehicle')return [50,58];
 if(u.kind)return [u.side==='enemy'?71:29,82];
 const right=u.side==='enemy', i=s.units.filter(x=>x.side===u.side).indexOf(u);
 const portrait=matchMedia('(orientation:portrait)').matches;
 if(!form){const x=[8,20,32,43][i];return [right?100-x:x,portrait?([48,55,69,76][i]):([68,75,87,94][i])];}
 const x=(u.rank==='front'?35:15)+(u.lane===0?-5:5);
 return [right?100-x:x,(portrait?48:64)+u.lane*25+(u.rank==='front'?4:0)];
}
function look(el,u){let [x,y]=pos(u);for(let [k,v] of Object.entries({x:x+'%',y:y+'%',w:form?'15%':'11%',h:form?'69%':'68%',z:Math.trunc(y),tint:((s.units.indexOf(u)-4)*43)+'deg'}))el.style.setProperty('--'+k,v)}
function init(){
 clearTimeout(lock); s=C.create(mode);choice='';busy=false;last='';alert='';$('fx').replaceChildren();$('result').hidden=true;
 $('mode').textContent=form?'B1 / Formation RPG':'A1 / Line RPG';$('units').replaceChildren();
 for(let u of s.units){let b=mk('button','piece '+u.side);b.dataset.unit=u.id;
 let img=mk('img');img.src='assets/'+(art[u.id]||'drill-rival.svg');img.alt='';let p=mk('span','plate');b.append(img,p);b.onclick=()=>target(u.id);$('units').append(b)}
 render();
}
function render(){
 const u=lookup(s.active), mine=u?.side==='ally'&&!busy, valid=mine&&choice?C.targets(s,choice):[], desc=C.abilities[choice];
 $('round').textContent='Round '+s.round+' · '+(s.order.indexOf(s.active)+1)+'/8';
 $('active').textContent=u?(handles[u.id]||u.name):'Match complete';
 $('hint').textContent=alert||(desc?desc.description:mine?(form?'Pick an ability. Frontlines screen melee; shifts change who is exposed.':'Pick an ability. Positions stay fixed; melee closes and returns.'):'Rival action · '+last);
 $('stage').dataset.result=s.result||'';
 for(let a of s.units){
 let b=$('units').querySelector('[data-unit="'+a.id+'"]');look(b,a);b.className='piece '+a.side+(a.hp?'':' dead')+(a.id===s.active?' current':'')+(valid.includes(a.id)?' legal':'');b.disabled=!valid.includes(a.id);
 const p=b.querySelector('.plate'), name=mk('span','',handles[a.id]||a.name), hp=mk('small','',a.hp+' HP'+(a.shield?' +'+a.shield:'')), meter=mk('span','hp');let bar=mk('i');bar.style.width=a.hp/a.maxHp*100+'%';meter.append(bar);p.replaceChildren(name,document.createElement('br'),hp,meter);
 b.setAttribute('aria-label',a.name+', '+a.rank+', lane '+(a.lane+1)+', '+a.hp+' health');}
 const v=lookup('vehicle'), vehicle=mk('button','vehicle'+(!v.hp?' wreck':'')+(valid.includes(v.id)?' legal':''));
 vehicle.dataset.target=v.id;vehicle.innerHTML=svg.vehicle;vehicle.append(mk('span','',v.hp?'Van · '+v.hp+' HP':'Wreck · Cover lost'));vehicle.disabled=!valid.includes(v.id);vehicle.onclick=()=>target(v.id);$('terrain').replaceChildren(vehicle);
 const aux=$('aux'), scroll=aux.scrollLeft;
 const constructs=s.objects.filter(o=>o.id!=='vehicle'&&o.hp>0);
 if(s.ring){let ring=mk('div','object');ring.innerHTML=svg.object;ring.append(mk('b','','Saturn’s ring'),mk('em','','Field · untargetable'));constructs.unshift(ring)}
 aux.replaceChildren(...constructs.map(o=>{if(o.nodeType)return o;let b=mk('button','object '+o.side+(valid.includes(o.id)?' legal':''));b.dataset.target=o.id;b.innerHTML=svg.object;b.append(mk('b','',o.name),mk('em','',o.hp+' HP · '+(handles[o.owner]||lookup(o.owner)?.name||'')));b.disabled=!valid.includes(o.id);b.onclick=()=>target(o.id);return b}));aux.scrollLeft=scroll;
 const keys=u?.side==='ally'?[...u.kit,'wait']:[];$('actions').style.setProperty('--count',keys.length);
 $('actions').replaceChildren(...keys.map(id=>{let a=C.abilities[id], b=mk('button',choice===id?'chosen':'',a.name);b.dataset.ability=id;b.disabled=!mine||!C.targets(s,id).length;b.onclick=()=>select(id);b.setAttribute('aria-pressed',choice===id);return b}));
}
function select(id){
 if(busy)return;alert='';choice=choice===id?'':id;render();
 const u=lookup(s.active);if(!choice)return;
 if(['spawn','self'].includes(C.abilities[id].type)){alert=C.abilities[id].description+' Tap '+(handles[u.id]||u.name)+' to confirm.';render();}
}
function target(id){if(!choice||busy)return;const a=choice;const r=C.act(s,a,id);if(!r.ok)return;choice='';animate(r,a);}
function animate(r,ability){
 const ms=matchMedia('(prefers-reduced-motion:reduce)').matches?100:560;
 busy=true;last=s.log[0]||'';alert=last;render();
 const shots=new Set(), effects=r.events.filter(o=>o.kind!=='cover').slice(0,12);
 function fx(o,j){
 let a=lookup(o.actor), t=lookup(o.target);if(!t)return;
 const actorEl=$('units').querySelector('[data-unit="'+o.actor+'"]'), victim=$('units').querySelector('[data-unit="'+o.target+'"]');
 const rect=$('stage').getBoundingClientRect(), [x,y]=pos(t), [ax,ay]=pos(a), kind=o.kind;
 if(kind==='approach'&&actorEl){actorEl.style.setProperty('--lunge',((x-ax)*rect.width/100*.74)+'px');actorEl.classList.add('strike');return;}
 if(kind==='damage'&&actorEl&&!actorEl.classList.contains('strike')&&a!==t&&!shots.has(o.actor)){
  shots.add(o.actor);let beam=mk('i','beam'), dx=(x-ax)*rect.width/100,dy=(y-ay)*rect.height/100;for(let [k,v] of Object.entries({x:ax+'%',y:(ay-20)+'%',d:Math.hypot(dx,dy)+'px',a:Math.atan2(dy,dx)+'rad'}))beam.style.setProperty('--'+k,v);$('fx').append(beam);
 }
 if(kind==='damage')victim?.classList.add('recoil');
 const words={damage:'−'+o.amount,heal:'+'+o.amount,shield:'GUARD',deploy:'ONLINE',destroy:'BROKEN',defeat:'K.O.',swap:'SWAP',shift:'SHIFT',disrupt:'JAM',cleanse:'CLEAR',replace:'RELAY'};
 if(!words[kind]||(kind==='heal'&&!o.amount))return;
 const p=mk('b','impact '+(['heal','shield','swap','deploy','cleanse'].includes(kind)?'support':''),words[kind]);p.style.setProperty('--x',x+'%');p.style.setProperty('--y',Math.min(78,y-17-j%3*7)+'%');$('fx').append(p);
 }
 effects.forEach(fx);
 window.dispatchEvent(new CustomEvent('combatframe',{detail:{ability,effects}}));
 lock=setTimeout(()=>{$('fx').replaceChildren();busy=false;alert='';render();
  if(s.result){$('outcome').textContent=s.result==='victory'?'VICTORY':'DEFEAT';$('after').textContent=s.result==='victory'?'Juniper Street exercise complete.':'The rival squad held the street.';$('result').hidden=false;return}
  if(lookup(s.active)?.side==='enemy'){busy=true;render();lock=setTimeout(()=>animate(C.ai(s),'AI'),150)}
 },ms);
}
$('reset').onclick=$('again').onclick=init;addEventListener('resize',()=>{if(s)render()});init();
})();
