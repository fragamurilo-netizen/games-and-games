import test from 'node:test';
import assert from 'node:assert/strict';
import {createState,retryAtLineup,step} from '../src/simulation.js';
import {waveAt} from '../src/world.js';
import {sampleSurferPose} from '../src/surfer-pose.js';
import {Euler,Vector3} from 'three';
import {judgeRide} from '../src/surf-championship.js';
import {createWake,stepWake} from '../src/coastal-hydro.js';

function replay(side=1,style='line',observe=null){
 const s=createState();retryAtLineup(s);let sequence=[],frames=[],records=[],stage=0,beforeCount=0;
 for(let i=0;i<3000;i++){
  const r=s.railTurn,w=waveAt(s.x,s.z,s.time);
  if(s.mode==='ride'){
   if(stage===0&&s.rideTime>.84)stage=1;
   if(stage===1&&r.completed.bottom)stage=2;
   if(stage===2&&w.crestDistance<4.7)stage=3;
   if(stage===3&&r.completed.top)stage=4;
  }
  const steer=s.mode!=='ride'?0:style==='line'?(stage===1?side:stage===3?-side:0):style==='hold'?side:style==='wiggle'?side*(i%8<4?-1:1):0;
  const input={throttle:1,pop:true,steer}; sequence.push(input);step(s,input);observe?.(s);
  if(s.mode==='ride'&&s.railTurn.count>beforeCount){records.push(structuredClone(s.railTurn.last));beforeCount=s.railTurn.count;}
  if(s.mode==='ride'&&s.railTurn.stage==='drive'&&s.railTurn.age>.36&&!frames.some(f=>f.move===s.railTurn.move))frames.push({move:s.railTurn.move,s:structuredClone(s),index:sequence.length});
  if(s.lastRun)break;
 }
 return{s,sequence,frames,records};
}
for(const side of [-1,1]){
 test('load a bottom, unload the rail, pivot at the lip, then complete the actual wave: '+side,()=>{
  const {s,records,frames}=replay(side);assert.deepEqual(s.lastRun.maneuvers,{bottom:1,top:1});assert.ok(s.lastRun.clean);
  const [b,t]=records;assert.equal(b.side,side);assert.equal(t.side,-side);assert.ok(b.faceIn>=6.35&&t.faceIn<=4.65&&t.faceOut<2);
  assert.ok(b.arc>.48&&t.arc>.36);assert.equal(s.lastRun.maneuverPoints,b.points+t.points);
  const [low,high]=frames;assert.ok(high.s.railTurn.rear>low.s.railTurn.rear+.10);
  for(const frame of frames){const p=sampleSurferPose(frame.s),r=frame.s.railTurn;
   assert.ok(r.drive>0&&r.turnGain>1&&r.dragK>0&&r.spray>0&&Math.abs(r.slopeDelta)>1e-5);
   assert.equal(p.phase,frame.move+'-turn-drive');
   for(const side of ['left','right'])assert.ok(Math.abs(p[side+'Foot'][1]-.075)<1e-6);
   assert.equal(Math.sign(p.bodyYaw-p.pelvisYaw),r.side);
  }
  assert.ok(Math.abs(sampleSurferPose(high.s).headYaw)>Math.abs(sampleSurferPose(low.s).headYaw)+.12);
 });
}
test('serialized mid-turn replay uses same controls, scores and path (no hidden pose or renderer clock)',()=>{
 const {s,frames,sequence}=replay();for(const f of frames){
  const copy=JSON.parse(JSON.stringify(f.s));for(const i of sequence.slice(f.index))step(copy,i);
  assert.deepEqual(copy,s);
 }
});
test('a straight ride, wiggling A/D or holding a rail through the whole wave do not earn a two-move line',()=>{
 for(const style of ['straight','wiggle','hold']){const {s}=replay(1,style);assert.ok(s.lastRun);
 assert.equal(s.lastRun.maneuvers.top,0);assert.ok(s.lastRun.maneuvers.bottom<=(style==='hold'?1:0));
 if(style==='hold')assert.equal(s.lastRun.success,false);}
});
test('maneuvers cannot be completed by steering against a contact obstacle',()=>{
 const s=structuredClone(replay().frames[0].s);for(let i=0;i<180&&s.mode==='ride';i++)step(s,{throttle:1,steer:1},1/60,()=>false);
 assert.equal(s.railTurn.count,0);
});
test('Copa rubric remains impartial, independent of free-surf trick counters; neutral replay keeps old eligibility',()=>{
 const {s}=replay();const base=judgeRide(s.lastRun);
 const legacy={...s.lastRun};delete legacy.maneuvers;delete legacy.maneuverPoints;
 assert.deepEqual(judgeRide(legacy),base);assert.ok(base.score<=1000);
 retryAtLineup(s);assert.equal(s.railTurn.count,0);assert.equal(s.railTurn.last,null);assert.ok(s.lastRun.maneuvers.top===1);
});
test('loaded rail widens and pushes existing foam laterally, rather than adding draw calls',()=>{
 const {frames}=replay();const s=frames[0].s,neutral=createWake(8),loaded=createWake(8);
 for(const wake of [neutral,loaded])stepWake(wake,{...s,x:s.x-1,time:s.time-.13},waveAt);
 stepWake(neutral,{...s,railTurn:null},waveAt);stepWake(loaded,s,waveAt);
 const a=neutral.points[0],b=loaded.points[0];assert.ok(b.active&&a.active&&b.width>a.width);assert.ok(Math.hypot(b.x-a.x,b.z-a.z)>.007);
});

test('hull waterline, nose clearance and planted feet through both live trajectories',()=>{
 for(const side of [-1,1]){
  let steps=0;
  replay(side,'line',s=>{
   if(s.mode!=='ride'||s.modeTime<.82)return;
   const gap=point=>{const v=new Vector3(...point).applyEuler(new Euler(s.pitch,0,s.roll));
    v.applyAxisAngle(new Vector3(0,1,0),s.yaw);
    return s.y+s.boardSeat+v.y-waveAt(s.x+v.x,s.z+v.z,s.time).height;
   };
   const p=sampleSurferPose(s),skin=gap([0,-.010,0]);
   assert.ok(skin>-.008&&skin<.003);assert.ok(gap([0,.10,1.3])>.015);
   assert.ok(gap(p.leftFoot)>.012&&gap(p.rightFoot)>.012);steps++;
  });assert.ok(steps>=290);
 }
});

test('the same line in a real contest context executes the turns but never credits the free-surf bonus',()=>{
 const {s:free,sequence}=replay(),heat=createState();
 retryAtLineup(heat);heat.contestActive=true;
 for(const i of sequence)step(heat,i);
 assert.deepEqual(heat.lastRun.maneuvers,{bottom:1,top:1});
 assert.equal(heat.lastRun.maneuverPoints,0);
 assert.equal(heat.lastScore+free.lastRun.maneuverPoints,free.lastScore);
 assert.deepEqual(judgeRide(heat.lastRun),judgeRide(free.lastRun));
 assert.equal(heat.x,free.x);assert.equal(heat.z,free.z);assert.equal(heat.yaw,free.yaw);
});
