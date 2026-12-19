import test from 'node:test';
import assert from 'node:assert/strict';
import {createState,retryAtLineup,step} from '../src/simulation.js';
import {waveAt} from '../src/world.js';
import {sampleSurferPose} from '../src/surfer-pose.js';
import {judgeRide} from '../src/surf-championship.js';

export function cutbackLine({side=1,phase=.55,flip=2.05,relief=.64,fail='',contest=false}={}){
 const s=createState(),tape=[],phases=new Set(),turnFrames=new Map(),visits=new Map();
 s.time=phase;s.contestActive=contest;retryAtLineup(s);
 let reliefStarted=false,record,recordFrame=null,cutEntered=false;
 for(let i=0;i<2800&&!s.lastRun;i++){
  const r=s.railTurn,w=waveAt(s.x,s.z,s.time),ride=s.mode==='ride',t=s.rideTime;
  if(ride&&r.move==='cutback'){
   phases.add(r.stage);cutEntered=true;
   const n=(visits.get(r.stage)??0)+1;visits.set(r.stage,n);
   if(n===14)turnFrames.set(r.stage,structuredClone(s));
  }
  if(r.last?.move==='cutback'&&!record){record=structuredClone(r.last);recordFrame=structuredClone(s);}
  if(r.stage==='return'&&r.move==='cutback'&&side*s.yaw< -relief)reliefStarted=true;
  let steer=0,throttle=1,brake=false;
  if(ride&&t>.82){
   if(fail==='top')steer=!r.completed.bottom?side:w.crestDistance<5.86&&!r.completed.top?-side:0;
   else if(fail==='wiggle')steer=i%8<4?side:-side;
   else if(fail==='hold'&&t>=flip)steer=-side;
   else if(record)steer=Math.abs(s.yaw)>.63?-Math.sign(s.yaw):0;
   else if(reliefStarted)steer=side*s.yaw<-.88?side:0;
   else steer=t<flip?side:-side;
   if(fail==='brake'&&r.move==='cutback'&&r.stage==='drive'){brake=true;throttle=-1;}
  }
  const input={throttle,steer,pop:true,brake};tape.push(input);
  const blocked=fail==='blocked'&&cutEntered;step(s,input,1/60,()=>!blocked);
 }
 return {s,tape,record,recordFrame,phases,turnFrames,cutEntered};
}
const fixtures=[{side:-1,phase:.85,flip:1.85},{side:1,phase:.55,flip:2.05}];
for(const f of fixtures)test('counterweight, return to the pocket and exit on the original crest ('+f.side+')',()=>{
 const {s,record,recordFrame,phases,turnFrames}=cutbackLine(f);
 assert.equal(s.lastRun.clean,true);assert.equal(s.lastRun.maneuvers.cutback,1);
 assert.equal(s.lastRun.maneuvers.top,0);assert.ok(record.arc>1.45);
 assert.ok(record.faceIn>6.45&&record.faceOut<6.11&&record.faceIn-record.faceOut>1);
 assert.ok(record.returnDistance>=1.45&&record.pocketHeld>=.18&&record.rebound>=.22);
 assert.ok(record.speedAtExit>2.55&&Math.sign(record.exitYaw)===-f.side);
 assert.ok(recordFrame.balance<.95&&recordFrame.railTurn.cutbackScoredEpoch===s.lastRun.crestKey);
 assert.deepEqual([...phases],['load','drive','return','recover']);
 const loading=sampleSurferPose(turnFrames.get('drive')),exiting=sampleSurferPose(turnFrames.get('return'));
 assert.equal(loading.phase,'cutback-drive');assert.equal(exiting.phase,'cutback-return');
 assert.ok(Math.abs(loading.bodyYaw-loading.pelvisYaw)>Math.abs(exiting.bodyYaw-exiting.pelvisYaw));
 for(const p of [loading,exiting])for(const side of ['left','right'])assert.ok(Math.abs(p[side+'Foot'][1]-.075)<1e-6);
});
test('a snap reversal, nursing a late board, a brake, and a blocked board never earn a cutback',()=>{
 for(const fail of ['top','wiggle','hold','brake','blocked']){
  const l=cutbackLine({fail});assert.equal(l.s.lastRun.maneuvers.cutback,undefined,fail);
  if(['hold','brake','blocked'].includes(fail))assert.ok(l.cutEntered,fail+' must reach attempt');
 }
});
test('same inputs replay from a plain JSON checkpoint with no second payout; competition never counts free bonus',()=>{
 const f=fixtures[1],free=cutbackLine(f),heat=cutbackLine({...f,contest:true});
 assert.deepEqual(free.tape,heat.tape);
 assert.deepEqual(free.s.lastRun.maneuvers,heat.s.lastRun.maneuvers);
 assert.equal(heat.s.lastRun.maneuverPoints,0);
 assert.equal(heat.s.lastScore+free.s.lastRun.maneuverPoints,free.s.lastScore);
 assert.equal(heat.s.x,free.s.x);assert.equal(heat.s.z,free.s.z);
 assert.deepEqual(judgeRide(heat.s.lastRun),judgeRide(free.s.lastRun));
 const mid=free.turnFrames.get('return'),resume=Math.round((mid.time-f.phase)*60);
 const restored=JSON.parse(JSON.stringify(mid));
 for(const input of free.tape.slice(resume))step(restored,input);
 assert.deepEqual(restored,free.s);
});
