import test from 'node:test';
import assert from 'node:assert/strict';
import { createState,step,retryAtLineup,resetToShore,STEP } from '../src/simulation.js';
import { terrainHeight,waveAt,SWELL,WORLD } from '../src/world.js';
function advance(s,n,input={}){for(let i=0;i<n;i++)step(s,input);return s;}
function catchWave(s){retryAtLineup(s);for(let i=0;i<1800&&s.mode==='paddle';i++)step(s,{throttle:1,pop:true});assert.equal(s.mode,'ride');}
test('deterministic terrain and waves are finite and continuous',()=>{for(let x=-100;x<=100;x+=13)for(let z=-160;z<230;z+=17){const a=waveAt(x,z,30);assert.ok(Number.isFinite(a.height));assert.ok(Math.abs(a.height-waveAt(x,z,30.001).height)<.01);assert.ok(Number.isFinite(terrainHeight(x,z)));assert.deepEqual(a,waveAt(x,z,30));}});
test('beach spawn is on land; lineup is in deep water',()=>{assert.ok(terrainHeight(WORLD.shore.x,WORLD.shore.z)>0);assert.ok(terrainHeight(WORLD.lineup.x,WORLD.lineup.z)<-3);});
test('same fixed-step input history produces identical states',()=>{let a=createState(),b=createState();for(let i=0;i<3000;i++){let input={throttle:i%300<250?1:0,steer:i%130<15?.7:0,pop:true};step(a,input);step(b,input);}assert.deepEqual(a,b);});
test('can walk naturally from sand into water',()=>{let s=createState();advance(s,600,{throttle:1});assert.equal(s.mode,'paddle');assert.ok(s.z<-20);});
test('cannot pop on land, facing offshore or without paddling',()=>{let s=createState();advance(s,120,{pop:true});assert.equal(s.mode,'walk');retryAtLineup(s);advance(s,1200,{pop:true});assert.equal(s.mode,'paddle');s.yaw=Math.PI;advance(s,250,{throttle:1,pop:true});assert.equal(s.mode,'paddle');});
test('full loop: catch, ride, score, finish, return and retry',()=>{let s=createState();catchWave(s);assert.equal(s.totalWaves,1);for(let i=0;i<1800&&s.mode==='ride';i++)step(s,{throttle:1});assert.equal(s.mode,'landed');assert.ok(s.lastScore>50);assert.ok(s.lastRideDistance>10);assert.equal(s.best,s.lastScore);let best=s.best;advance(s,220);assert.equal(s.mode,'walk');assert.equal(s.best,best);retryAtLineup(s);assert.equal(s.mode,'paddle');assert.equal(s.best,best);});
test('aggressive turn causes wipeout with recovery',()=>{let s=createState();catchWave(s);for(let i=0;i<1000&&s.mode==='ride';i++)step(s,{throttle:1,steer:1});assert.equal(s.mode,'wipeout');assert.equal(s.wipeouts,1);advance(s,220);assert.equal(s.mode,'walk');});
test('reset preserves time and persistent score, but clears active ride',()=>{let s=createState(120);retryAtLineup(s);advance(s,100);let t=s.time;resetToShore(s);assert.equal(s.time,t);assert.equal(s.best,120);assert.equal(s.score,0);assert.equal(s.speed,0);});
test('long frame is clamped and invalid dt ignored',()=>{let s=createState(),before=structuredClone(s);step(s,{},NaN);assert.deepEqual(s,before);step(s,{},1e6);assert.equal(s.time,STEP);});
test('scene wave and catch eligibility use same swell phase',()=>{let s=createState();retryAtLineup(s);for(let i=0;i<1200&&!s.catchReady;i++)step(s,{throttle:1});assert.equal(s.catchReady,true);assert.ok(Math.abs(waveAt(s.x,s.z,s.time).crestDistance)<SWELL.crestWidth);});
test('paddling near every initial wave phase yields a catch',()=>{for(let i=0;i<20;i++){let s=createState();s.time=i*.36;catchWave(s);assert.ok(s.z<-18);}});
test('world boundary cannot be crossed after prolonged inputs',()=>{let s=createState();retryAtLineup(s);s.yaw=Math.PI;advance(s,30000,{throttle:1});assert.ok(Math.hypot(s.x,s.z-30)<=WORLD.playableRadius);});
