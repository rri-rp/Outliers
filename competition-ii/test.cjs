const C=require('./engine');const A=require('assert/strict'); let n=0;
const test=(label,f)=>{f();n++;console.log('PASS',label)};
for(const mode of ['line','formation']){
const mk=()=>C.create(mode), find=(s,id)=>s.units.find(u=>u.id===id), run=(s,who,id,t)=>{s.active=who;s.turn=s.order.indexOf(who);return C.act(s,id,t)};
test(mode+' 4v4, no movement',()=>{const s=mk();A.equal(s.units.length,8);A.deepEqual(C.targets(s,'move'),[]);A.equal(C.act(s,'pulse','missing').ok,false);A.equal(s.active,'protocol')});
test(mode+' frontline screen',()=>{const s=mk();s.active='bastion';A.equal(C.targets(s,'strike').includes('switchback'),mode==='line')});
test(mode+' support reposition',()=>{const s=mk();const rook=find(s,'rook');A.equal(run(s,'rook','castle','bastion').ok,true);A.equal(rook.rank,mode==='line'?'back':'front')});
test(mode+' simultaneous constructs despite full roster',()=>{const s=mk();for(const id of ['patch','disrupt','guard'])A.equal(run(s,'protocol',id,'protocol').ok,true);run(s,'rook','reserve','rook');run(s,'bastion','barrier','bastion');A.equal(s.objects.filter(o=>o.hp>0&&o.owner).length,5);A.equal(s.units.filter(x=>x.hp>0).length,8);const rook=find(s,'rook');rook.hp=11;s.active='sparks';s.turn=7;const r=C.act(s,'wait','sparks');A.ok(r.events.some(e=>e.kind==='heal'));A.ok(r.events.some(e=>e.kind==='disrupt'))});
test(mode+' destruction, including vehicle cover',()=>{const s=mk();for (const [who,id] of [['protocol','patch'],['rook','reserve'],['bastion','barrier']])run(s,who,id,who);
for(const o of s.objects){o.hp=1;const r=run(s,'switchback','enemyShot',o.id);A.ok(r.events.some(e=>e.kind==='destroy'&&e.target===o.id));s.active='switchback';A.ok(!C.targets(s,'enemyShot').includes(o.id))}const r=run(s,'switchback','enemyShot','protocol');A.ok(!r.events.some(e=>e.kind==='cover'))});
test(mode+' defeated owner cleanup',()=>{const s=mk();run(s,'protocol','patch','protocol');find(s,'protocol').hp=1;run(s,'switchback','enemyShot','protocol');A.ok(!s.objects.some(o=>o.owner==='protocol'&&o.hp>0))});
test(mode+' impossible attacks rejected and restart',()=>{const s=mk(); A.equal(run(s,'protocol','pulse','protocol').ok,false);A.equal(mk().round,1)});
for(const goal of ['victory','defeat'])test(mode+' '+goal+' through turn loop',()=>{const s=mk();let turns=0;while(!s.result&&turns++<250){const u=find(s,s.active);if(u.side==='enemy'){A.ok(C.ai(s).ok);continue}if(goal==='defeat'){C.act(s,'wait',u.id);continue}let skills=u.kit.flatMap(i=>C.targets(s,i).filter(t=>find(s,t)?.side==='enemy').map(t=>[i,t,C.abilities[i].p-find(s,t).hp/25])).sort((a,b)=>b[2]-a[2]);const pick=skills[0]||['wait',u.id];A.ok(C.act(s,pick[0],pick[1]).ok)}A.equal(s.result,goal);A.equal(s.active,null)});
}
console.log(n+' checks passed');

