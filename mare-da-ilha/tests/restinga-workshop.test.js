import test from 'node:test';
import assert from 'node:assert/strict';
import { createIslandLife,serializeIslandLife,loadIslandLife,transactWorkshop,stepIslandLife,getLifeActions,interactIslandLife } from '../src/island-life.js';
import { WORKSHOP,getWorkshopActions,workshopOpen,workshopReady,restoreWorkshop } from '../src/restinga-workshop.js';
import { DISTRICT_PLACES } from '../src/beach-district.js';
import { dayAt } from '../src/world.js';
const actor=(minutes=600,extra={})=>({mode:'walk',...DISTRICT_PLACES.workshop.point,dayClock:{minuteOfDay:minutes,day:0},...extra});
const state=()=>{const s=createIslandLife();s.wallet=110;return s;};
function memory(){return{value:null,writes:0,setItem(k,v){this.value=v;this.writes++;}};}
function quote(s,a=actor(),store=memory()){assert.equal(transactWorkshop(s,'workshop:quote',a,store).ok,true);return getWorkshopActions(s,a)[0].id;}
function buy(s,a=actor(),store=memory()){const id=quote(s,a,store);assert.equal(transactWorkshop(s,id,a,store).ok,true);return store;}

test('shared clock opens at 08:00 and closes at 19:00, fails closed for missing/non-finite time',()=>{
 for(const [m,want] of [[479,false],[480,true],[1139,true],[1140,false],[1439,false],[0,false],[NaN,false],[Infinity,false]])assert.equal(workshopOpen(actor(m)),want,`${m}`);
 assert.equal(workshopOpen({}),false);
 for(const time of [0,100,500,900,2000])assert.equal(workshopOpen({...actor(),dayClock:dayAt(time)}),dayAt(time).hour>=8&&dayAt(time).hour<19);
});
test('quote costs nothing, explicit cancellation and stale quote have no side effects',()=>{
 const s=state(),store=memory();quote(s,actor(),store);assert.equal(s.wallet,110);assert.equal(store.writes,0);
 assert.equal(transactWorkshop(s,'workshop:cancel',actor(),store).ok,true);assert.equal(s.wallet,110);assert.equal(s.workshop.sequence,0);
 const stale=quote(s);s.clock=31;assert.equal(transactWorkshop(s,stale,actor(),store).ok,false);assert.equal(store.writes,0);
});
test('confirmation rechecks hours, funds, location, current day and vehicle instead of trusting old button',()=>{
 for(const badActor of [actor(1140),actor(600,{x:0}),actor(600,{vehicle:'bike'}),actor(600,{mode:'paddle'}),actor(600,{paused:true})]){
  const s=state(),id=quote(s);assert.equal(transactWorkshop(s,id,badActor,memory()).ok,false);assert.equal(s.wallet,110);assert.equal(s.workshop.order,null);
 }
 const s=state(),id=quote(s);s.wallet=29;assert.equal(transactWorkshop(s,id,actor(),memory()).ok,false);assert.equal(s.wallet,29);
 s.wallet=110;s.day=2;assert.equal(transactWorkshop(s,id,actor(),memory()).ok,false);
});
test('one charge, stable request id, receipt and kit once, no duplicate after reload',()=>{
 let s=state();const store=memory(),id=quote(s,actor(),store);
 assert.equal(transactWorkshop(s,id,actor(),store).ok,true);assert.equal(s.wallet,80);assert.equal(store.writes,1);assert.equal(s.workshop.order.id,'oficina:1');
 assert.equal(transactWorkshop(s,id,actor(),store).ok,false);assert.equal(s.wallet,80);assert.equal(store.writes,1);
 s=loadIslandLife(store.value);assert.equal(s.wallet,80);assert.equal(s.workshop.order.id,'oficina:1');assert.equal(s.workshopQuote,null);
 const collect='workshop:collect:oficina:1';assert.equal(transactWorkshop(s,collect,actor(),store).ok,false);
 s.clock=WORKSHOP.preparation;assert.equal(transactWorkshop(s,collect,actor(),store).ok,true);assert.equal(s.wallet,80);assert.equal(s.workshop.kits,1);assert.equal(s.workshop.history.length,1);
 s=loadIslandLife(store.value);assert.equal(transactWorkshop(s,collect,actor(),store).ok,false);assert.equal(s.workshop.kits,1);assert.equal(s.workshop.order,null);assert.equal(getWorkshopActions(s,actor())[0].id,'workshop:status');
});
test('save failure rolls back charge AND collection, allowing one safe retry',()=>{
 const s=state(),fail={setItem(){throw Error('disk full');}},id=quote(s);let before=JSON.stringify(s);
 assert.equal(transactWorkshop(s,id,actor(),fail).ok,false);assert.equal(JSON.stringify(s),before);
 assert.equal(transactWorkshop(s,id,actor(),memory()).ok,true);s.clock=15;before=JSON.stringify(s);
 assert.equal(transactWorkshop(s,'workshop:collect:oficina:1',actor(),fail).ok,false);assert.equal(JSON.stringify(s),before);
 assert.equal(transactWorkshop(s,'workshop:collect:oficina:1',actor(),memory()).ok,true);assert.equal(s.workshop.kits,1);assert.equal(s.wallet,80);
});
test('storage unavailable or damaged previous save cannot silently charge',()=>{
 const s=state(),id=quote(s);assert.equal(transactWorkshop(s,id,actor(),null).ok,false);assert.equal(s.wallet,110);
 for(const loadStatus of ['corrupt','unsupported']){s.loadStatus=loadStatus;assert.equal(transactWorkshop(s,id,actor(),memory()).ok,false);assert.equal(s.wallet,110);}
});
test('late service continues while walking, pickup outside after close never traps the actor',()=>{
 const s=state(),a=actor(1139),store=buy(s,a);assert.equal(s.atHome,false);assert.equal(s.activity,null);
 const before={...a};for(let i=0;i<60;i++)stepIslandLife(s,.25,actor(1141,{x:5,z:10}));assert.equal(workshopReady(s),true);
 const result=transactWorkshop(s,'workshop:collect:oficina:1',actor(1250),store);assert.equal(result.ok,true);assert.equal(s.workshop.kits,1);assert.deepEqual(a,before);assert.equal(s.atHome,false);assert.equal(s.activity,null);assert.notEqual(result.effect?.type,'teleport');
});
test('timer does not advance when paused and pickup waits for shared simulation time',()=>{
 const s=state();buy(s);for(let i=0;i<100;i++)stepIslandLife(s,.25,actor(600,{paused:true}));assert.equal(s.clock,0);assert.equal(workshopReady(s),false);
});
test('one service per day, pending order survives next day and sequence never reuses a prior token',()=>{
 const s=state();buy(s);s.day=2;assert.equal(getWorkshopActions(s,actor())[0].id,'workshop:status');s.clock=20;assert.equal(transactWorkshop(s,'workshop:collect:oficina:1',actor(),memory()).ok,true);
 buy(s);assert.equal(s.workshop.order.id,'oficina:2');assert.equal(s.wallet,50);assert.equal(s.workshop.lastServiceDay,2);
 assert.equal(transactWorkshop(s,'workshop:confirm:1:1',actor(),memory()).ok,false);
});
test('old save loads clean and malformed/duplicated orders are sanitized without granting rewards',()=>{
 const old=loadIslandLife(JSON.stringify({version:1,wallet:110,day:1}));assert.deepEqual(old.workshop,{sequence:0,lastServiceDay:0,order:null,kits:0,history:[]});
 const s=state();buy(s);s.clock=20;transactWorkshop(s,'workshop:collect:oficina:1',actor(),memory());
 const p=JSON.parse(serializeIslandLife(s));p.workshop.history.push({...p.workshop.history[0]});p.workshop.order=p.workshop.history[0];
 const restored=loadIslandLife(p);assert.equal(restored.workshop.history.length,1);assert.equal(restored.workshop.order,null);assert.equal(restored.wallet,80);
 p.workshop.history[0].price=-30;p.workshop.history[1].readyAt=Infinity;p.workshop.kits=Infinity;p.workshop.order={id:'oficina:999'};
 const bad=loadIslandLife(p);assert.equal(bad.workshop.kits,0);assert.equal(bad.workshop.history.length,0);assert.equal(bad.workshop.order,null);assert.equal(bad.wallet,80);
});
test('Copa, solo contest, survey job, scoring and movement attributes cannot be modified by workshop',()=>{
 const s=state(),a=actor(),beforeActor=structuredClone(a),record=JSON.stringify(s.cupRecords),records=JSON.stringify(s.records);buy(s,a);s.clock=20;transactWorkshop(s,'workshop:collect:oficina:1',a,memory());
 assert.deepEqual(a,beforeActor);assert.equal(JSON.stringify(s.cupRecords),record);assert.equal(JSON.stringify(s.records),records);assert.equal(s.heat,null);assert.equal(s.championship,null);
 for(const phase of ['countdown','active']){s.heat={phase};assert.deepEqual(getWorkshopActions(s,a,true),[]);assert.equal(getLifeActions(s,a).filter(x=>x.id.startsWith('workshop:')).length,0);}
 s.heat=null;s.job={kind:'cleanup',collected:[]};assert.deepEqual(getWorkshopActions(s,a),[]);
});
