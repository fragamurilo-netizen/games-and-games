import test from 'node:test';
import assert from 'node:assert/strict';
import { dayAt, DAY_LENGTH, bathymetryAt, sampleWave, waveAt, terrainGrip, terrainHeight, pavedPathAt, PAVING_POINTS, WORLD } from '../src/world.js';
import { createState, step, retryAtLineup, placeOnFoot } from '../src/simulation.js';

const eps=.002;
test('normals, velocities and practical wave slopes match the shared height function',()=>{
  for(let x=-46;x<50;x+=13)for(let z=-100;z<-9;z+=7)for(let t=0;t<6;t+=1.8){
    const w=waveAt(x,z,t);
    const ddx=(waveAt(x+eps,z,t).height-waveAt(x-eps,z,t).height)/(2*eps);
    const ddz=(waveAt(x,z+eps,t).height-waveAt(x,z-eps,t).height)/(2*eps);
    const ddt=(waveAt(x,z,t+eps).height-waveAt(x,z,t-eps).height)/(2*eps);
    for(const e of [Math.abs(w.slopeX-ddx),Math.abs(w.slopeZ-ddz),Math.abs(w.verticalSpeed-ddt)])assert.ok(e<.035);
    assert.ok(Math.abs(Math.hypot(w.nx,w.ny,w.nz)-1)<1e-8);
    assert.deepEqual(sampleWave({},x,z,t,bathymetryAt(x,z)),w);
  }
});
test('as swell shoals it slows, attenuates and produces foam mostly near shore',()=>{
  let offshore=0,inside=0;
  for(let t=0;t<14;t+=.1){offshore+=waveAt(0,-65,t).foam;inside+=waveAt(0,-26,t).foam;}
  assert.ok(inside>offshore+5);
  const d=waveAt(0,-88,3),s=waveAt(0,-22,3);
  assert.ok(d.phaseSpeed>s.phaseSpeed);assert.ok(d.energy>s.energy);
  assert.ok(terrainGrip(.68,-.34).resistance>terrainGrip(.03,.16).resistance);
});
test('trim reaches shore reliably across incoming swell phases and outcomes persist across retries',()=>{
  for(let i=0;i<40;i++){
    const s=createState();s.time=i*.21;retryAtLineup(s);
    for(let j=0;j<2000&&!s.lastRun;j++)step(s,{throttle:1,pop:true});
    assert.equal(s.lastRun?.reason,'shore');assert.ok(s.lastRun.peakSpeed>3);
    assert.ok(s.lastRun.startedAt<s.lastRun.finishedAt);assert.ok(s.lastRun.distance>10);
    const result=s.lastRun;retryAtLineup(s);assert.equal(s.lastRun,result);
  }
});
test('braking bleeds speed, cannot inflate score and can lose the wave',()=>{
  let lost=0;
  for(let i=0;i<20;i++){
    const a=createState();a.time=i*.36;retryAtLineup(a);
    while(a.mode==='paddle'&&a.time<24)step(a,{throttle:1,pop:true});
    assert.equal(a.mode,'ride');const b=structuredClone(a);
    for(let j=0;j<1400&&(!a.lastRun||!b.lastRun);j++){
      if(!a.lastRun)step(a);
      if(!b.lastRun)step(b,{brake:true});
    }
    assert.ok(a.lastRun.peakSpeed>b.lastRun.peakSpeed+.16);
    assert.ok(a.lastRun.score>b.lastRun.score);
    if(b.lastRun.reason==='wave-lost')lost++;
  }
  assert.ok(lost>0);
});
test('daylight is deterministic across dawn and dusk; clocks rollover',()=>{
  assert.equal(dayAt(0).minuteOfDay,555);
  assert.equal(dayAt(DAY_LENGTH).day,1);
  assert.ok(Math.abs(dayAt(0,720).sun-1)<1e-10);
  assert.equal(dayAt(0,0).sun,0);
  assert.ok(dayAt(0,420).sun<dayAt(0,580).sun);
  assert.ok(dayAt(0,1020).sun>dayAt(0,1080).sun);
});
test('walk can be blocked without teleporting; on-foot placement changes only motion attributes',()=>{
  const s=createState(80);const start=s.z;for(let i=0;i<45;i++)step(s,{throttle:1},1/60,()=>false);
  assert.equal(s.z,start);const rev=s.motionRevision;placeOnFoot(s,-27,26,0);assert.ok(s.motionRevision>rev);
  assert.equal(s.best,80);assert.ok(s.time>.70);assert.equal(s.mode,'walk');
});
test('the home apron is level and each visible walking-path node exposes pavement',()=>{
  assert.equal(terrainHeight(-30,26),terrainHeight(-24,35));
  for(const a of PAVING_POINTS)assert.equal(pavedPathAt(a.x,a.z),true);
  assert.equal(pavedPathAt(WORLD.lineup.x,WORLD.lineup.z),false);
});
