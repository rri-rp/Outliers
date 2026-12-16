(function(g){
const abilities={};const add=(id,name,description,type,p=0,cd=0,extra={})=>abilities[id]={name,description,type,p,cd,...extra};
add('pulse','Utility Pulse','Ranged damage to an enemy, construct or vehicle.','shot',13);
add('disrupt','Disruptor Drone','Deploys a targetable drone that disrupts a foe each round.','spawn',18,2,{kind:'disrupt'});
add('patch','Patch Drone','Deploys a targetable drone that heals its most injured ally each round.','spawn',18,2,{kind:'patch'});
add('guard','Guard Drone','Deploys a targetable drone that shields its most exposed ally each round.','spawn',18,2,{kind:'guard'});
add('override','Emergency Override','Restore and cleanse a selected ally.','over',8,3);
add('bolt','Spatial Bolt','Ranged spatial strike.','shot',14);
add('reserve','Reserve','Places a destructible medical station; it heals nearby personnel each round.','spawn',25,2,{kind:'station'});
add('triage','Triage','Restore health to an ally. Formation: self or adjacent only.','heal',23,2);
add('castle','Castle','Heals and lightly shields an ally. Formation: swap Rook and the ally.','castle',14,2);
add('strike','Shield Ram','Automatic approach, then strike. Formation: the frontline screens the backline.','melee',19);
add('barrier','Projected Barrier','Create a targetable barrier absorbing incoming damage. Formation: lanes matter.','spawn',26,2,{kind:'barrier'});
add('interpose','Interpose','Shield an ally. Formation: swap positions to take their place.','castle',19,2);
add('ringHit','Ring Strike','Automatic approach; stronger while the ring is carried.','melee',17);
add('cast','Cast Ring','Ranged strike that anchors a non-targetable ring at the target.','ring',14,2);
add('slip','Slip','Strike using the ring. Formation: move Saturn between ranks if the lane is open.','slip',13,2);
add('collapse','Collapse','Collapse the ring for damage. Formation: also hits adjacent enemies.','collapse',21,2);
add('enemyShot','Street Shot','Ranged enemy strike.','shot',11);
add('enemyMelee','Close In','Enemy melee hit.','melee',15);
add('enemyHeal','Field Aid','Enemy heal.','heal',13,2);
add('enemyBarrier','Field Barricade','Enemy targetable barrier.','spawn',16,3,{kind:'barrier'});
add('wait','Wait','Pass this turn.','self');
const kits=[['pulse','disrupt','patch','guard','override'],['bolt','reserve','triage','castle'],['strike','barrier','interpose'],['ringHit','cast','slip','collapse']];
const kindNames={patch:'Patch Drone',guard:'Guard Drone',disrupt:'Disruptor Drone',station:'Medical Station',barrier:'Projected Barrier'};
const all=s=>s.units.concat(s.objects), get=(s,id)=>all(s).find(x=>x.id===id), living=x=>x.hp>0, side=(s,u)=>s.units.filter(x=>x.side===u.side&&living(x)), spatial=s=>s.mode==='formation';
const adjacent=(a,b)=>Math.abs(a.lane-b.lane)+(a.rank===b.rank?0:1)<=1;
function create(mode){
if(!['line','formation'].includes(mode))throw Error('mode');
let names=['Protocol Support','Rook','Bastion','Saturn','Switchback','Relay','Bulkhead','Sparks'], hp=[57,58,83,67,53,52,67,49], ids=['protocol','rook','bastion','saturn','switchback','relay','bulkhead','sparks'];
let units=ids.map((id,i)=>({id,name:names[i],side:i<4?'ally':'enemy',hp:hp[i],maxHp:hp[i],shield:0,lane:i%2,rank:i%4<2?'back':'front',kit:kits[i]||[['enemyShot'],['enemyShot','enemyHeal'],['enemyMelee','enemyBarrier'],['enemyShot']][i-4],cooldowns:{}}));
return {mode,units,objects:[{id:'vehicle',name:'Delivery Van',side:'neutral',hp:31,maxHp:31,lane:0,rank:'front',kind:'vehicle'}],order:[0,4,1,5,2,6,3,7].map(i=>units[i].id),turn:0,round:1,active:ids[0],result:null,ring:null,log:[],serial:0};
}
function screened(s,u,t){return spatial(s)&&t.rank==='back'&&s.units.some(x=>living(x)&&x.side===t.side&&x.rank==='front'&&x.lane===t.lane)}
function targets(s,id){
const u=get(s,s.active), a=abilities[id];if(s.result||!u||!a||(!u.kit.includes(id)&&id!=='wait')||u.cooldowns[id]>s.round)return [];
if(['self','spawn'].includes(a.type))return [u.id];
if(a.type==='collapse'&&!s.ring)return [];
if(a.type==='heal'||a.type==='castle'||a.type==='over')return side(s,u).filter(x=>a.type==='heal'&&id==='triage'&&spatial(s)?adjacent(u,x):a.type==='castle'?x.id!==u.id:true).map(x=>x.id);
return all(s).filter(x=>living(x)&&x.side!==u.side&&(a.type!=='melee'||!screened(s,u,x))&&(a.type!=='collapse'||x.id===s.ring||(!living(get(s,s.ring)||{})&&x.side!=='neutral'))).map(x=>x.id);
}
function apply(s,u,t,a,id,e){
const emit=(kind,actor,target,amount)=>e.push({kind,actor:actor.id,target:target.id,amount});
const guard=(x,n)=>{x.shield=Math.min(30,(x.shield||0)+n);emit('shield',u,x,n)};
const heal=(x,n)=>{n=Math.min(n,x.maxHp-x.hp);x.hp+=n;emit('heal',u,x,n)};
const damage=(x,n,protect=true)=>{
if(!living(x))return;
if(protect&&!x.kind){let b=s.objects.find(o=>living(o)&&o.kind==='barrier'&&o.side===x.side&&(!spatial(s)||o.lane===x.lane));if(b){let use=Math.min(n,b.hp);damage(b,use,false);n-=use;}
if(a.type==='shot'){let d=s.objects.find(o=>living(o)&&o.kind==='guard'&&o.side===x.side);if(d){let use=Math.min(5,n,d.hp);damage(d,use,false);n-=use;emit('intercept',d,x,use)}}
let v=get(s,'vehicle');if(a.type==='shot'&&living(v)&&x.lane===v.lane){n=Math.max(0,n-4);emit('cover',u,x,4)}}
const q=Math.min(x.shield||0,n);x.shield=(x.shield||0)-q;n-=q;x.hp=Math.max(0,x.hp-n);emit('damage',u,x,n);if(!x.hp){emit(x.kind?'destroy':'defeat',u,x,0);for(let o of s.objects)if(o.owner===x.id&&living(o)){o.hp=0;emit('destroy',u,o,0)}}
};
if(a.type==='spawn'){
let old=s.objects.find(x=>x.owner===u.id&&x.kind===a.kind&&living(x));if(old){old.hp=0;emit('replace',u,old,0);}
let o={id:a.kind+'-'+(++s.serial),name:kindNames[a.kind],kind:a.kind,side:u.side,owner:u.id,hp:a.p,maxHp:a.p,lane:u.lane,rank:'aux'};
s.objects.push(o);emit('deploy',u,o,a.p);
}else if(a.type==='heal')heal(t,a.p);
else if(a.type==='castle'){if(id==='castle')heal(t,9);guard(t,a.p);if(spatial(s)&&id!=='tick'){[u.lane,t.lane]=[t.lane,u.lane];[u.rank,t.rank]=[t.rank,u.rank];emit('swap',u,t,0)}}
else if(a.type==='over'){heal(t,18);t.disrupted=0;emit('cleanse',u,t,0)}
else if(a.type!=='self'){
if(a.type==='melee')emit('approach',u,t,0);
damage(t,Math.max(0,a.p-(u.disrupted?4:0))+(id==='ringHit'&&!s.ring?6:0));
if(a.type==='ring')s.ring=t.id;
if(a.type==='slip'&&spatial(s)){let r=u.rank==='front'?'back':'front';if(!side(s,u).some(x=>x.rank===r&&x.lane===u.lane)){u.rank=r;emit('shift',u,u,0)}}
if(a.type==='collapse'){s.ring=null;if(spatial(s))for(let x of s.units.filter(x=>x!==t&&x.side===t.side&&adjacent(x,t)))damage(x,9)}
}
}
function tick(s,o,e){
if(!living(o))return;
let team=s.units.filter(x=>x.side===o.side&&living(x)&&(o.kind!=='station'||!spatial(s)||x.lane===o.lane));
let weakest=team.slice().sort((a,b)=>(a.hp/a.maxHp)-(b.hp/b.maxHp))[0];
if(weakest&&['patch','station','guard'].includes(o.kind)){apply(s,o,weakest,{type:o.kind==='guard'?'castle':'heal',p:o.kind==='station'?(team.some(x=>x.id===o.owner&&x.lane===o.lane)?12:6):6},'tick',e)}
if(o.kind==='disrupt'){let t=s.units.find(x=>living(x)&&x.side!==o.side);if(t){t.shield=Math.max(0,t.shield-5);t.disrupted=1;apply(s,o,t,{type:'special',p:5},'tick',e);e.push({kind:'disrupt',actor:o.id,target:t.id,amount:5})}}
}
function end(s){if(!s.units.some(x=>x.side==='enemy'&&living(x)))s.result='victory';else if(!s.units.some(x=>x.side==='ally'&&living(x)))s.result='defeat';if(s.result)s.active=null;return !!s.result}
function act(s,id,tid){
let valid=targets(s,id);if(!valid.length||!valid.includes(tid))return {ok:false,events:[]};let u=get(s,s.active),t=get(s,tid),a=abilities[id],events=[];
apply(s,u,t,a,id,events);u.disrupted=0;if(a.cd)u.cooldowns[id]=s.round+a.cd;s.log.unshift(u.name+' · '+a.name+(u.id!==t.id?' · '+t.name:''));
if(!end(s))do {s.turn=(s.turn+1)%s.order.length;if(!s.turn){s.round++;for(const o of s.objects)tick(s,o,events);if(end(s))break;}s.active=s.order[s.turn]}while(!living(get(s,s.active)));
return {ok:true,events};
}
function ai(s){
let u=get(s,s.active);if(!u||u.side!=='enemy')return {ok:false,events:[]};
let opts=u.kit.flatMap(id=>targets(s,id).map(tid=>{let t=get(s,tid),a=abilities[id];return {id,tid,n:a.type==='heal'?(t.maxHp-t.hp>13?40:-1):a.type==='spawn'?(s.objects.some(o=>living(o)&&o.owner===u.id)?-1:32):t.kind==='vehicle'?(s.round%3===0?20:1):t.kind?(s.round>1?28:5):25-t.hp/8} })).sort((a,b)=>b.n-a.n);
return opts.length&&opts[0].n>=0?act(s,opts[0].id,opts[0].tid):act(s,'wait',u.id);
}
g.Combat={create,abilities,targets,act,ai};if(typeof module!=='undefined')module.exports=g.Combat;
})(globalThis);
