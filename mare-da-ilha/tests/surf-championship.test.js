import test from 'node:test';
import assert from 'node:assert/strict';
import { createState, placeOnFoot, step, STEP } from '../src/simulation.js';
import { clamp, waveAt } from '../src/world.js';
import { createIslandCrowd, stepIslandCrowd, getCrowdPoses } from '../src/island-crowd.js';
import { CUP, RIVALS, createCup, beginCup, cupOpen, cupStandings, requestCupWave, stepCup, judgeRide } from '../src/surf-championship.js';
import { LIFE_PLACES, createIslandLife, getLifeActions, interactIslandLife, isHeatRunning, cancelLifeHeat, settleIslandCup, serializeIslandLife, loadIslandLife } from '../src/island-life.js';

const kiosk={...LIFE_PLACES.kiosk,mode:'walk',time:0,dayClock:{day:0,minuteOfDay:555}};
const wrap=a=>Math.atan2(Math.sin(a),Math.cos(a));
const ids=(s,a)=>getLifeActions(s,a).map(x=>x.id);

test('four uniquely authored entrants; local registration only in allowed hours and radius',()=>{
  const s=createIslandLife();assert.equal(RIVALS.length,3);assert.equal(new Set(RIVALS.map(a=>a.angle)).size,3);
  assert.deepEqual([CUP.open-1,CUP.open,CUP.close-1,CUP.close].map(minuteOfDay=>cupOpen({...kiosk,dayClock:{minuteOfDay}})),[false,true,true,false]);
  assert.ok(ids(s,kiosk).includes('signup-cup'));assert.ok(ids(s,kiosk).includes('signup'));
  assert.ok(!ids(s,{...kiosk,x:30}).includes('signup-cup'));assert.ok(!ids(s,{...kiosk,mode:'bike'}).includes('signup-cup'));
  assert.equal(interactIslandLife(s,'signup-cup',{...kiosk,dayClock:{minuteOfDay:CUP.close}}).ok,false);
  assert.equal(interactIslandLife(s,'signup-cup',kiosk).ok,true);assert.ok(!ids(s,kiosk).includes('signup'));
  assert.equal(interactIslandLife(s,'cancel-cup',kiosk).ok,true);assert.ok(ids(s,kiosk).includes('signup'));
});

test('preparation uses the real lineup positions, blocks capture, pauses and cannot restart after reload',()=>{
  const s=createIslandLife(),crowd=createIslandCrowd({time:0}),player=createState();
  interactIslandLife(s,'signup-cup',kiosk);interactIslandLife(s,'start-cup',{...kiosk,crowdActors:crowd.actors});
  assert.equal(isHeatRunning(s),true);assert.equal(s.championship.phase,'staging');
  const h=s.championship;
  assert.deepEqual(RIVALS.map(r=>h.bodies[r.id].x),crowd.actors.slice(0,3).map(a=>a.x));
  assert.equal(requestCupWave(h,'player',player,waveAt(0,-61,1),player).ok,false);
  const frozen=structuredClone(h);stepCup(h,player,STEP);assert.deepEqual(h,frozen);
  const loaded=loadIslandLife(serializeIslandLife(s));assert.equal(loaded.championship,null);assert.equal(loaded.wallet,0);assert.match(loaded.notice,/cancelada/);
  assert.equal(cancelLifeHeat(s),true);assert.equal(isHeatRunning(s),false);
});

function authority(seedDay=1) {
 const h=createCup('copa:2',seedDay), player=createState(), at=waveAt(0,-61,0);
 // Fixture uses observed world wave and verified real takeoff eligibility.
 let t=0,w=at;while(!(w.crestDistance>3.1&&w.crestDistance<4.8)){t+=STEP;w=waveAt(0,-61,t);}
 Object.assign(player,{x:0,z:-61,yaw:0,time:t,mode:'paddle',speed:2});
 h.phase='active';h.startedAt=0;h.deadline=200;
 RIVALS.forEach(r=>{h.bodies[r.id]={...player};});
 return {h,player,w};
}
test('priority is independent of caller order, one physical crest only, bounded skip then rotation',()=>{
 const {h,player,w}=authority();
 assert.equal(requestCupWave(h,'nara',h.bodies.nara,w,player).ok,false);
 assert.equal(requestCupWave(h,'player',player,w,player).ok,true);
 assert.equal(requestCupWave(h,'lia',h.bodies.lia,w,player).ok,false);
 assert.equal(h.waves[w.crestKey].claimed,'player');assert.equal(h.priority.at(-1),'player');
 const v=authority(),t=v.player.time;requestCupWave(v.h,'lia',v.h.bodies.lia,v.w,v.player);
 const later=t+1.20;v.player.time=later;v.h.bodies.lia.time=later;
 // Explicitly query the existing reservation after its lease ends while the crest is still near.
 v.h.waves[v.w.crestKey].until=later-.01;
 Object.assign(v.player,{z:-61+1.2*4.65});Object.assign(v.h.bodies.lia,{z:v.player.z});
 assert.equal(requestCupWave(v.h,'lia',v.h.bodies.lia,waveAt(v.player.x,v.player.z,later),v.player).ok,true);
});

test('the same measured ride always judges equally; clean control/turns improve the note and falls cap it',()=>{
 const base={takeoffEnergy:1.5,distance:32,duration:8,peakSpeed:6.9,turnAmount:.5,controlTime:6,success:true};
 assert.deepEqual(judgeRide(base),judgeRide({...base,id:'lia'}));
 assert.ok(judgeRide({...base,turnAmount:1.9}).score>judgeRide(base).score);
 assert.ok(judgeRide({...base,success:false}).score<judgeRide(base).score);
 assert.ok(judgeRide({...base,success:false}).score<=420);
 assert.ok(judgeRide({...base,turnAmount:1e30}).score<=1000);
});

function runHeat(start=0,day=1) {
 const player=createState();player.time=start;placeOnFoot(player,21,13,Math.PI);
 const crowd=createIslandCrowd({time:start}),h=createCup(`copa:${day}`,day);beginCup(h,start,crowd.actors);
 let onSpot=false,maxHop=0,launched=false;
 function input(a){
   if(a.mode==='ride')return{steer:clamp(wrap(.27*Math.sin(a.rideTime*1.1)-a.yaw)*2.5,-1,1)};
   if(a.mode==='landed'||a.mode==='wipeout')return{};
   if(a.mode==='paddle'&&Math.hypot(a.x,a.z+61)<2.4)onSpot=true;
   if(a.mode!=='paddle'||a.z>-37||a.z<-76||Math.abs(a.x)>7)onSpot=false;
   if(onSpot){const e=wrap(-a.yaw),w=waveAt(a.x,a.z,a.time),go=h.phase==='active'&&Math.abs(e)<.44&&w.crestDistance>2&&w.crestDistance<10.4;return{steer:clamp(e*2.4,-1,1),throttle:go?1:0,pop:go};}
   const e=wrap(Math.atan2(-a.x,-61-a.z)-a.yaw);return{steer:clamp(e*2.44,-1,1),throttle:Math.abs(e)<.7?1:0,pop:false};
 }
 let previous=new Map(getCrowdPoses(crowd).map(p=>[p.id,p]));
 for(let i=0;i<15500;i++){
   player.contestActive=true;step(player,input(player),STEP,()=>true,(a,w)=>requestCupWave(h,'player',a,w,player));
   stepCup(h,player,STEP);stepIslandCrowd(crowd,{time:player.time,dt:STEP,player,cupBodies:h.bodies});
   if(h.phase==='active')launched=true;
   for(const p of getCrowdPoses(crowd).slice(0,3)){
    const old=previous.get(p.id);maxHop=Math.max(maxHop,Math.hypot(p.x-old.x,p.z-old.z));previous.set(p.id,p);
   }
   if(['finished','cancelled'].includes(h.phase))break;
 }
 return{h,maxHop,launched};
}
test('actual controller plays a complete heat against three real rivals with continuous visible positions',()=>{
 for(const offset of [0,3.6,12,35]){
   const {h,maxHop,launched}=runHeat(offset);
   assert.equal(h.phase,'finished');assert.equal(launched,true);assert.ok(maxHop<.24,maxHop);
   assert.equal(cupStandings(h).filter(r=>r.waves>0).length,4);
   assert.equal(new Set(h.people.flatMap(p=>p.waves.map(w=>w.key))).size,h.people.reduce((n,p)=>n+p.waves.length,0));
   assert.ok(h.people.every(a=>a.waves.length<=CUP.maxRides));assert.ok(h.result.total>0);
 }
});

test('competitive history and daily reward settle once; old v1 saves remain compatible',()=>{
 const {h}=runHeat(0),s=createIslandLife('{ "version":1,"wallet":80,"completedJobs":1,"records":{"bestTotal":414,"firstPrizePaid":false} }');
 s.championship=h;s.cupSequence=1;assert.equal(s.wallet,80);assert.equal(s.records.bestTotal,414);
 assert.ok(h.result.award>0);assert.equal(settleIslandCup(s),true);assert.equal(s.wallet,80+h.result.award);assert.equal(settleIslandCup(s),false);
 const loaded=loadIslandLife(serializeIslandLife(s));assert.equal(loaded.wallet,s.wallet);
 assert.equal(loaded.completedJobs,1);assert.equal(loaded.cupRecords.recent[0].rankings.length,4);
 loaded.championship={...h,id:'copa:2',result:{...h.result,id:'copa:2'}};
 assert.equal(settleIslandCup(loaded),true);assert.equal(loaded.wallet,s.wallet);assert.equal(loaded.cupRecords.completed,2);
 assert.equal(loaded.cupRecords.recent[0].award,0);
});

test('judge excludes pre-siren ride, unclaimed or late event and preserves tied rank',()=>{
 const {h,player}=authority();h.startedAt=8;h.deadline=12;h.remaining=4;
 h.bodies={};h.lastStepAt=8;player.time=8.02;
 player.lastRun={id:1,startedAt:7,finishedAt:8,duration:1,distance:3,score:500,success:true,crestKey:7};
 h.waves[7]={claimed:'player'};
 stepCup(h,player,STEP);assert.equal(h.people[0].waves.length,0);
 player.time=9;player.lastRun={...player.lastRun,id:2,startedAt:8,finishedAt:9,crestKey:99};
 stepCup(h,player,STEP);assert.equal(h.people[0].waves.length,0);
 player.time=12.1;player.lastRun={...player.lastRun,id:3,startedAt:11,finishedAt:12.1,crestKey:7};
 stepCup(h,player,STEP);assert.equal(h.people[0].waves.length,0);assert.equal(h.result.award,0);
 assert.ok(cupStandings(h).every(r=>r.place===1));
});
