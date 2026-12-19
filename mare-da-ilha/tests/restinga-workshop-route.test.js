import test from 'node:test';
import assert from 'node:assert/strict';
import { createState,step,STEP,placeOnFoot } from '../src/simulation.js';
import { createIslandLife,stepIslandLife,interactIslandLife,transactWorkshop,loadIslandLife,LIFE_SAVE_KEY } from '../src/island-life.js';
import { DISTRICT_ROADS,districtSolidAt } from '../src/beach-district.js';
import { DAY_LENGTH,dayAt,clamp } from '../src/world.js';
import { getWorkshopActions } from '../src/restinga-workshop.js';

test('physical house → counter before close → lookout → exterior pickup after 19h → house, persisted once',()=>{
 const clock=(18*60+10-555)*DAY_LENGTH/1440;
 const life=createIslandLife(JSON.stringify({version:1,clock,wallet:30,day:1})),s=createState();s.time=clock;
 const values=new Map(),store={setItem:(k,v)=>values.set(k,v)};
 const actor=()=>({...s,dayClock:dayAt(s.time)});
 const walls=[[-31.15,-30.85,25.85,35.15],[-23.15,-22.85,25.85,35.15],[-31.15,-22.85,34.85,35.15],[-31.15,-22.85,25.85,26.15],[-30.2,-28.4,31.55,34.45],[-24.3,-23.1,31.4,33.85],[-30.1,-28.9,27.8,29]];
 const free=(x,z)=>!districtSolidAt(x,z)&&!walls.some(([a,b,c,d])=>x>=a-.2&&x<=b+.2&&z>=c-.2&&z<=d+.2);
 const yaw=a=>Math.atan2(Math.sin(a),Math.cos(a));let distance=0,maxStep=0,frames=0;
 function tick(input={}){const x=s.x,z=s.z;step(s,input,STEP,free);const d=Math.hypot(s.x-x,s.z-z);distance+=d;maxStep=Math.max(maxStep,d);stepIslandLife(life,STEP,actor());life.clock=s.time;frames++;}
 function walk(x,z){for(let i=0;i<1600&&Math.hypot(x-s.x,z-s.z)>1.1;i++){const e=yaw(Math.atan2(x-s.x,z-s.z)-s.yaw);tick({throttle:Math.abs(e)<.65?1:0,steer:clamp(e*2.45,-1,1)});}assert.ok(Math.hypot(x-s.x,z-s.z)<1.1,`blocked ${x},${z}`);for(let i=0;i<17;i++)tick();}
 function click(id){const r=id.startsWith('workshop:')?transactWorkshop(life,id,actor(),store):interactIslandLife(life,id,actor());assert.equal(r.ok,true,r.message);if(r.effect?.type==='teleport')placeOnFoot(s,r.effect.x,r.effect.z,r.effect.yaw);return r;}
 [[-10,12],[-15,14],[-23,22],[-27,24.4]].forEach(p=>walk(...p));click('enter-home');walk(-27,30);walk(-27,28);click('leave-home');
 const road=DISTRICT_ROADS[0].points;road.slice(1,6).forEach(p=>walk(p.x,p.z));
 assert.ok(dayAt(s.time).hour<19);click('workshop:quote');click(getWorkshopActions(life,actor())[0].id);assert.equal(life.wallet,0);
 const paidAt=dayAt(s.time).hour;
 road.slice(6,13).forEach(p=>walk(p.x,p.z));road.slice(5,12).reverse().forEach(p=>walk(p.x,p.z));
 assert.ok(dayAt(s.time).hour>=19,`must return after close, got ${dayAt(s.time).hour}`);click('workshop:collect:oficina:1');assert.equal(life.workshop.kits,1);assert.equal(life.wallet,0);
 const receipt=loadIslandLife(values.get(LIFE_SAVE_KEY));assert.equal(receipt.workshop.kits,1);assert.equal(receipt.workshop.history.length,1);assert.equal(receipt.wallet,0);
 const pickedAt=dayAt(s.time).hour;
 road.slice(0,5).reverse().forEach(p=>walk(p.x,p.z));click('enter-home');walk(-27,30);walk(-27,28);click('leave-home');assert.equal(life.atHome,false);
 assert.ok(maxStep<.2);assert.ok(distance>160);assert.ok(frames>1000);console.log(JSON.stringify({workshopRoute:{paidAt,pickedAt,distance,maxStep,frames,wallet:life.wallet,kits:life.workshop.kits}}));
});
