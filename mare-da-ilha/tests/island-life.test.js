import test from 'node:test';
import assert from 'node:assert/strict';
import { createIslandLife, stepIslandLife, getLifeActions, interactIslandLife, loadIslandLife, serializeIslandLife, saveIslandLife, LIFE_SAVE_KEY, LIFE_PLACES, CLEANUP_SPOTS, LOCAL_CONTEST, isHeatRunning, cancelLifeHeat } from '../src/island-life.js';
import { createState, step, retryAtLineup, STEP } from '../src/simulation.js';
const actorAt=p=>({x:p.x,z:p.z,y:0,mode:'walk',vehicle:null,time:0,runSerial:0,totalWaves:0});
function tick(life,actor,seconds){for(let t=0;t<seconds-1e-7;t+=.05){actor.time+=.05;stepIslandLife(life,.05,actor);}return life;}
function walk(life,actor,to,speed=4){const distance=Math.hypot(to.x-actor.x,to.z-actor.z),n=Math.ceil(distance/(speed*.05));const dx=(to.x-actor.x)/n,dz=(to.z-actor.z)/n;for(let i=0;i<n;i++){actor.x+=dx;actor.z+=dz;tick(life,actor,.05);}return actor;}
function action(life,id,actor){const r=interactIslandLife(life,id,actor);assert.equal(r.ok,true,`${id}: ${r.message}`);if(r.effect?.type==='teleport')Object.assign(actor,r.effect);return r;}
function beginHeat(){const life=createIslandLife(),actor=actorAt(LIFE_PLACES.kiosk);action(life,'signup',actor);action(life,'start-heat',actor);tick(life,actor,5);assert.equal(life.heat.phase,'active');return {life,actor};}
function finishRun(life,actor,id,score){actor.time+=5;actor.runSerial=id;actor.lastRun={id,score,duration:4,distance:22,startedAt:actor.time-4,finishedAt:actor.time,success:true};stepIslandLife(life,.05,actor);}

test('context action is revalidated: no remote, vehicle or stale-button activation',()=>{const l=createIslandLife(),a=actorAt({x:0,z:0});assert.equal(interactIslandLife(l,'job-cleanup',a).ok,false);Object.assign(a,LIFE_PLACES.kiosk,{vehicle:'bike'});assert.equal(getLifeActions(l,a).length,0);assert.equal(interactIslandLife(l,'job-cleanup',a).ok,false);a.vehicle=null;assert.ok(getLifeActions(l,a).some(v=>v.id==='job-cleanup'));a.x+=20;assert.equal(interactIslandLife(l,'job-cleanup',a).ok,false);});

test('home: approach, enter, walk to bed, rest, save, reload and exit',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.door);action(l,'enter-home',a);assert.equal(l.atHome,true);assert.equal(a.z,LIFE_PLACES.entrance.z);walk(l,a,LIFE_PLACES.bed);action(l,'rest',a);tick(l,a,7);assert.equal(l.day,1);tick(l,a,1);assert.equal(l.day,2);assert.equal(l.activity,null);walk(l,a,LIFE_PLACES.desk);assert.equal(action(l,'save',a).effect.type,'save');const mem=new Map(),storage={setItem:(k,v)=>mem.set(k,v)};assert.equal(saveIslandLife(l,storage).ok,true);const restored=loadIslandLife(mem.get(LIFE_SAVE_KEY));assert.equal(restored.day,2);assert.equal(restored.atHome,false);walk(l,a,LIFE_PLACES.entrance);action(l,'leave-home',a);assert.equal(l.atHome,false);assert.equal(a.z,LIFE_PLACES.door.z-1.2);});

test('timed object use cancels on departure and pauses with the world',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.door);action(l,'enter-home',a);walk(l,a,LIFE_PLACES.bed);action(l,'rest',a);tick(l,a,2);a.paused=true;tick(l,a,10);assert.ok(l.activity.elapsed<2.01);a.paused=false;a.x+=4;tick(l,a,.1);assert.equal(l.activity,null);assert.equal(l.day,1);});

test('cleanup requires actual route and all physical pickups; payout is exactly once',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.kiosk);action(l,'job-cleanup',a);assert.equal(l.wallet,0);assert.equal(interactIslandLife(l,'deposit-cleanup',a).ok,false);for(const p of CLEANUP_SPOTS){walk(l,a,p);action(l,`collect:${p.id}`,a);assert.equal(l.wallet,0);tick(l,a,1.5);}assert.equal(l.job.collected.length,3);walk(l,a,LIFE_PLACES.kiosk);action(l,'deposit-cleanup',a);assert.equal(l.wallet,0);tick(l,a,2);assert.equal(l.wallet,80);assert.equal(l.job,null);assert.equal(l.completedJobs,1);assert.equal(interactIslandLife(l,'deposit-cleanup',a).ok,false);assert.equal(interactIslandLife(l,'job-cleanup',a).ok,false);assert.equal(l.wallet,80);});

test('delivery needs pickup, physical distance, location and sustained handover',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.kiosk);action(l,'job-delivery',a);assert.equal(interactIslandLife(l,'finish-delivery',a).ok,false);action(l,'pickup-delivery',a);tick(l,a,1.2);assert.equal(l.job.stage,'carrying');walk(l,a,LIFE_PLACES.depot);assert.ok(l.job.distance>60);action(l,'finish-delivery',a);tick(l,a,2);assert.equal(l.wallet,140);assert.equal(l.completedJobs,1);assert.equal(interactIslandLife(l,'finish-delivery',a).ok,false);});

test('teleport to destination is not a paid delivery',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.kiosk);action(l,'job-delivery',a);action(l,'pickup-delivery',a);tick(l,a,1.2);Object.assign(a,LIFE_PLACES.depot);tick(l,a,.05);assert.equal(l.job.distance,0);assert.equal(interactIslandLife(l,'finish-delivery',a).ok,false);assert.equal(l.wallet,0);});

test('partial job resumes, but transient action never replays or pays twice on load',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.kiosk);action(l,'job-cleanup',a);walk(l,a,CLEANUP_SPOTS[0]);action(l,`collect:${CLEANUP_SPOTS[0].id}`,a);tick(l,a,1.5);const resumed=loadIslandLife(serializeIslandLife(l));assert.deepEqual(resumed.job.collected,[CLEANUP_SPOTS[0].id]);assert.equal(resumed.activity,null);assert.equal(resumed.job.previous,null);assert.equal(resumed.wallet,0);});

test('surf challenge registration, countdown and pause are real phases',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.kiosk);action(l,'signup',a);assert.equal(l.heat.phase,'ready');assert.equal(isHeatRunning(l),false);action(l,'start-heat',a);assert.equal(isHeatRunning(l),true);tick(l,a,2);a.paused=true;tick(l,a,8);assert.ok(l.heat.countdown>2.9);a.paused=false;tick(l,a,3);assert.equal(l.heat.phase,'active');assert.equal(l.heat.elapsed,0);});

test('three actual result events count once each; two best sum deterministically',()=>{const {life:l,actor:a}=beginHeat();finishRun(l,a,1,700);tick(l,a,1);assert.equal(l.heat.waves.length,1);finishRun(l,a,2,500);finishRun(l,a,3,900);assert.equal(l.heat.phase,'finished');assert.equal(l.heat.total,1600);assert.equal(l.heat.medal,'ouro');assert.equal(l.wallet,200);assert.equal(l.records.completed,1);tick(l,a,5);assert.equal(l.wallet,200);assert.equal(l.records.completed,1);const reloaded=loadIslandLife(serializeIslandLife(l));assert.equal(reloaded.records.bestTotal,1600);assert.equal(reloaded.records.firstPrizePaid,true);});

test('previous, malformed and post-deadline runs cannot score',()=>{const {life:l,actor:a}=beginHeat();a.lastRun={id:1,score:9999,duration:20,distance:99,startedAt:0,finishedAt:4};tick(l,a,.05);assert.equal(l.heat.waves.length,0);a.lastRun={id:2,score:NaN,duration:3,distance:20,startedAt:6,finishedAt:9};tick(l,a,.05);assert.equal(l.heat.waves.length,0);a.lastRun={id:3,score:9999,duration:20,distance:99,startedAt:190,finishedAt:210};tick(l,a,.05);assert.equal(l.heat.waves.length,0);tick(l,a,180);assert.equal(l.heat.phase,'finished');assert.equal(l.heat.total,0);assert.equal(l.wallet,0);});

test('heat auto-finishes at 180s, interruption/reload never creates a prize',()=>{const {life:l,actor:a}=beginHeat();finishRun(l,a,1,400);tick(l,a,180);assert.equal(l.heat.phase,'finished');assert.equal(l.wallet,0);const second=beginHeat();const restored=loadIslandLife(serializeIslandLife(second.life));assert.equal(restored.heat,null);assert.match(restored.notice,/cancelada/);assert.equal(restored.wallet,0);assert.equal(cancelLifeHeat(second.life,'Volta rápida'),true);assert.equal(second.life.heat.phase,'cancelled');assert.equal(cancelLifeHeat(second.life),false);});

test('storage corruption, unsupported schema, quotas and untrusted values are handled',()=>{assert.equal(loadIslandLife('{x').loadStatus,'corrupt');assert.equal(loadIslandLife('{"version":99}').loadStatus,'unsupported');assert.equal(loadIslandLife('null').loadStatus,'unsupported');const l=loadIslandLife({version:1,day:-3,wallet:Infinity,job:{kind:'x'},claimedJobs:['delivery:1','delivery:1',{},'attack'],records:{bestTotal:-99,medal:'diamond',recent:[null,{id:'bad'}]}});assert.equal(l.day,1);assert.equal(l.wallet,0);assert.equal(l.job,null);assert.deepEqual(l.claimedJobs,['delivery:1']);assert.equal(l.records.medal,null);assert.equal(saveIslandLife(l,null).ok,false);assert.equal(saveIslandLife(l,{setItem(){throw new Error('QuotaExceededError');}}).ok,false);});

test('integration fixture consumes a score produced by the actual surf simulator',()=>{const {life:l}=beginHeat();const actor=createState();actor.time=l.heat.startedAt;retryAtLineup(actor);for(let i=0;i<7200&&l.heat.waves.length===0;i++){step(actor,{throttle:1,pop:true},STEP);stepIslandLife(l,STEP,actor);}assert.ok(l.heat.waves.length>0,'core emitted no completed surf run');assert.equal(l.heat.waves[0].score,actor.lastRun.score);assert.ok(l.heat.waves[0].distance>0);});

test('day sync follows solar clock and preserves an overnight job',()=>{const l=createIslandLife(),a=actorAt(LIFE_PLACES.kiosk);action(l,'job-delivery',a);a.dayClock={day:1};tick(l,a,.05);assert.equal(l.day,2);const restored=loadIslandLife(serializeIslandLife(l));assert.equal(restored.job.id,'delivery:1');assert.equal(restored.job.day,1);});

test('explicit successful save recovers autosave eligibility after a malformed import',()=>{const l=loadIslandLife('{bad');assert.equal(l.loadStatus,'corrupt');assert.equal(saveIslandLife(l,{setItem(){}}).ok,true);assert.equal(l.loadStatus,'loaded');});

test('standing anywhere inside an advertised delivery radius completes the timed action',()=>{
  const l=createIslandLife(),a=actorAt({x:21,z:10});
  action(l,'job-delivery',a);action(l,'pickup-delivery',a);tick(l,a,1.2);
  assert.equal(l.job.stage,'carrying');
  // Keep the carried job active through an ordinary walking route, then approach at the visible edge.
  walk(l,a,{x:-65,z:64.3});
  action(l,'finish-delivery',a);tick(l,a,2);
  assert.equal(l.wallet,140);assert.equal(l.completedJobs,1);
});

test('v1 save without action metadata loads, leaves paid delivery locked and preserves prize and claims',()=>{
  const previous=JSON.stringify({version:1,day:1,wallet:340,clock:230,job:null,claimedJobs:['delivery:1'],completedJobs:1,heatSequence:1,records:{bestTotal:645,completed:1,medal:'bronze',firstPrizePaid:true,recent:[{id:'farol:1',day:1,total:645,medal:'bronze',waves:3}]},interruptedHeat:false,revision:12});
  const l=loadIslandLife(previous),a=actorAt(LIFE_PLACES.kiosk);
  assert.equal(l.wallet,340);assert.equal(l.records.firstPrizePaid,true);
  assert.equal(l.records.bestTotal,645);assert.equal(l.completedJobs,1);
  assert.equal(getLifeActions(l,a).some(x=>x.id==='job-delivery'),false);
  assert.deepEqual(loadIslandLife(serializeIslandLife(l)).claimedJobs,['delivery:1']);
});
