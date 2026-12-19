/** Replays one actual world/controller day; initial stored clock is a deliberate late-evening fixture. */
import test from 'node:test';
import assert from 'node:assert/strict';
import { DAY_LENGTH, clamp, dayAt, waveAt, terrainHeight } from '../src/world.js';
import { createState, step, STEP, placeOnFoot } from '../src/simulation.js';
import { createIslandLife, interactIslandLife, stepIslandLife, isHeatRunning, settleIslandCup, saveIslandLife, loadIslandLife, LIFE_PLACES, LIFE_SAVE_KEY } from '../src/island-life.js';
import { createIslandCrowd, stepIslandCrowd, getCrowdPoses } from '../src/island-crowd.js';
import { DISTRICT_ROADS, DISTRICT_PLACES, districtSolidAt } from '../src/beach-district.js';
import { isCupRunning, requestCupWave, stepCup } from '../src/surf-championship.js';

test('one physical day: house → district survey → genuine late Cup → rank, reward and reload',()=>{
 const clock=(18*60-555)*DAY_LENGTH/1440; // 18:00 simulated, after the free surf shift.
 const life=createIslandLife(JSON.stringify({version:1,clock,wallet:30,day:1}));
 const s=createState();s.time=life.clock;
 const crowd=createIslandCrowd({time:s.time});
 assert.ok(crowd.actors.slice(0,3).every(a=>a.mode==='rest'));
 const store=new Map(), storage={setItem:(k,v)=>store.set(k,v)};
 const homeWalls=[[-31.15,-30.85,25.85,35.15],[-23.15,-22.85,25.85,35.15],[-31.15,-22.85,34.85,35.15],[-31.15,-22.85,25.85,26.15],[-30.2,-28.4,31.55,34.45],[-24.3,-23.1,31.4,33.85],[-30.1,-28.9,27.8,29]];
 const canMove=(x,z)=>!districtSolidAt(x,z)&&!homeWalls.some(([a,b,c,d])=>x>=a-.20&&x<=b+.20&&z>=c-.20&&z<=d+.20);
 const yaw=a=>Math.atan2(Math.sin(a),Math.cos(a));
 let hops=0,travel=0,wasActive=false;
 function tick(input={}){
  const h=life.championship, running=isCupRunning(h);
  const x=s.x,z=s.z;s.contestActive=isHeatRunning(life);
  step(s,input,STEP,(x,z,a)=>canMove(x,z)&&(!running||Object.values(h.bodies).every(b=>Math.hypot(x-b.x,z-b.z)>1.37||Math.hypot(a.x-b.x,a.z-b.z)<=Math.hypot(x-b.x,z-b.z))),running?(a,w)=>requestCupWave(h,'player',a,w,s):null);
  travel+=Math.hypot(s.x-x,s.z-z);
  const old=getCrowdPoses(crowd).slice(0,3);
  if(running&&stepCup(h,s,STEP,{canMove}))settleIslandCup(life);
  stepIslandLife(life,STEP,{...s,dayClock:dayAt(s.time)});
  stepIslandCrowd(crowd,{time:s.time,player:s,canOccupy:canMove,cupBodies:running?h.bodies:null});
  const after=getCrowdPoses(crowd).slice(0,3);
  for(let k=0;k<3;k++)hops=Math.max(hops,Math.hypot(after[k].x-old[k].x,after[k].z-old[k].z));
 }
 function inputTo(x,z){const e=yaw(Math.atan2(x-s.x,z-s.z)-s.yaw);return{throttle:Math.abs(e)<.65?1:0,steer:clamp(e*2.45,-1,1)};}
 function walk(x,z,r=1.13){
   for(let i=0;i<1470&&Math.hypot(x-s.x,z-s.z)>=r;i++)tick(inputTo(x,z));
   assert.ok(Math.hypot(x-s.x,z-s.z)<r,`blocked route for ${x},${z} at ${s.x},${s.z}`);
   for(let i=0;i<17;i++)tick();
 }
 function click(id){
   const r=interactIslandLife(life,id,{...s,dayClock:dayAt(s.time),crowdActors:crowd.actors});
   assert.equal(r.ok,true,`${id}: ${r.message} @${s.x},${s.z}`);
   if(r.effect?.type==='teleport')placeOnFoot(s,r.effect.x,r.effect.z,r.effect.yaw);
   if(r.effect?.type==='save')assert.equal(saveIslandLife(life,storage).ok,true);
   for(let i=0;i<240&&life.activity;i++)tick();
 }
 [[-10,12],[-15,14],[-23,22],[-27,24.4]].forEach(p=>walk(...p));
 click('enter-home');assert.equal(life.atHome,true);
 walk(-27,30);walk(-24.9,31.8);click('save');
 walk(-27,28);click('leave-home');assert.equal(life.atHome,false);
 const road=DISTRICT_ROADS[0].points;
 const follow=(from,to)=>road.slice(from,to+1).forEach(p=>walk(p.x,p.z));
 follow(1,5);click('district:start');
 follow(6,8);click('district:check-nursery');assert.deepEqual(life.job.collected,['viveiro']);
 follow(9,12);click('district:check-marker');assert.deepEqual(life.job.collected,['viveiro','vigia']);
 road.slice(5,12).reverse().forEach(p=>walk(p.x,p.z));click('district:sign-ledger');
 assert.equal(life.wallet,140);assert.equal(life.completedJobs,1);assert.equal(life.job,null);
 road.slice(0,5).reverse().forEach(p=>walk(p.x,p.z));
 [[-23,22],[-15,14],[-10,12],[4,12],[15,12.8],[20.8,12.7]].forEach(p=>walk(...p));
 const late=dayAt(s.time).minuteOfDay;
 assert.ok(late>18*60&&late<21*60,`registration at ${late}`);
 click('signup-cup');click('start-cup');
 const h=life.championship;let ready=false;
 for(let i=0;i<13400&&isCupRunning(h);i++){
    if(h.phase==='active')wasActive=true;
    if(s.mode==='ride'){tick({steer:clamp(yaw(.27*Math.sin(s.rideTime*1.1)-s.yaw)*2.5,-1,1)});continue;}
    if(s.mode==='paddle'&&Math.hypot(s.x,s.z+61)<2.4)ready=true;
    if(s.mode!=='paddle'||s.z>-37||s.z<-76||Math.abs(s.x)>7)ready=false;
    if(s.mode==='landed'||s.mode==='wipeout'){tick();continue;}
    if(ready){
      const e=yaw(-s.yaw),w=waveAt(s.x,s.z,s.time),go=h.phase==='active'&&Math.abs(e)<.44&&w.crestDistance>2&&w.crestDistance<10.4;
      tick({steer:clamp(e*2.4,-1,1),throttle:go?1:0,pop:go});
    }else tick(inputTo(0,-61));
 }
 assert.equal(wasActive,true);assert.equal(h.phase,'finished');assert.ok(hops<.26,hops);
 assert.ok(h.result.rankings.every(r=>r.waves>=1),JSON.stringify(h.result.rankings));
 assert.ok(h.result.paid>0,JSON.stringify(h.result));assert.equal(life.wallet,140+h.result.paid);
 assert.equal(settleIslandCup(life),false);
 assert.equal(saveIslandLife(life,storage).ok,true);
 const loaded=loadIslandLife(store.get(LIFE_SAVE_KEY));assert.equal(loaded.wallet,life.wallet);assert.equal(loaded.completedJobs,1);
 assert.ok(loaded.claimedJobs.includes('district-survey:1'));assert.equal(loaded.cupRecords.recent[0].rankings.length,4);
 assert.equal(loaded.championship,null);assert.ok(travel>220);
});
