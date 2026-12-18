import test from 'node:test';
import assert from 'node:assert/strict';
import { PlaneGeometry } from 'three/webgpu';
import { BAY, WORLD, bathymetryAt, waveAt } from '../src/world.js';
import { coastalFoam, createWake, shoreWetness, stepWake } from '../src/coastal-hydro.js';
import { prepareWaterGrid } from '../src/coastal-render.js';

test('high and light grids use exact physical elevation/normal at every sampled vertex',()=>{
  for(const [nx,nz]of[[13,17],[8,9]]){
    const g=new PlaneGeometry(BAY.halfWidth*2,BAY.halfLength*2,nx,nz);g.rotateX(-Math.PI/2);g.translate(0,0,BAY.centerZ);
    const w=prepareWaterGrid(g);w.update(23.68);
    const p=g.attributes.position,n=g.attributes.normal,a=g.attributes.waterData;
    for(let i=0;i<p.count;i++){
      const s=waveAt(p.getX(i),p.getZ(i),23.68);
      assert.ok(Math.abs(p.getY(i)-s.height)<2e-6);
      assert.ok(Math.abs(n.getY(i)-s.ny)<2e-6);
      assert.ok(Math.abs(a.getX(i)-s.depth)<3e-6);
      assert.ok(Math.abs(a.getY(i)-coastalFoam(s))<2e-6);
    }
    g.dispose();
  }
});
test('bay field fades smoothly to open-ocean surface without displacement discontinuity',()=>{
  for(const z of [-111,-40,21])for(const t of [0,9,22.4]){
    const a=waveAt(199.999,z,t), b=waveAt(200.001,z,t);
    assert.ok(Math.abs(b.height)<1e-10);assert.ok(Math.abs(a.height-b.height)<1e-5);
    assert.ok(Math.abs(a.slopeX-b.slopeX)<1e-3);
  }
  assert.equal(waveAt(-250,570,8.4).breaking,0);
});
test('depth-dependent foam remains behind the breaker and vanishes in open sea',()=>{
  let crest=0,trailing=0,offshore=0;
  for(let t=0;t<65;t+=.12){
    const w=waveAt(0,-24,t),d=w.crestDistance, f=coastalFoam(w);
    if(d>0&&d<2)crest=Math.max(crest,f);
    if(d<-2.4&&d>-9)trailing=Math.max(trailing,f);
    offshore=Math.max(offshore,coastalFoam(waveAt(0,-113,t)));
    assert.ok(f>=0&&f<=1);
  }
  assert.ok(crest>.22);assert.ok(trailing>.03);assert.ok(offshore<.06);
});
test('shore film recalls recent wash and never stains inland across the whole island',()=>{
  let memory=0;
  for(let x=-12;x<=12;x+=3)for(let z=-15;z<=-8;z+=.25)for(let t=0;t<10;t+=.1){
    const b=bathymetryAt(x,z),wet=shoreWetness(x,z,t,b,waveAt);
    if(waveAt(x,z,t,b).depth<.013&&wet>.23)memory++;
  }
  assert.ok(memory>20);
  assert.equal(shoreWetness(0,80,3,bathymetryAt(0,80),waveAt),0);
});
test('board wake advects, fades, freezes when paused, and does not stamp teleport jumps',()=>{
  const w=createWake(6),actor={time:0,x:0,z:WORLD.lineup.z,mode:'ride',speed:5.4,yaw:0,waterDepth:4,motionRevision:0};
  for(let i=0;i<30;i++){actor.time+=.031;actor.z+=.18;stepWake(w,actor,waveAt);}
  const stamp=w.points.find(p=>p.active);assert.ok(stamp);
  const frozen=structuredClone(w);stepWake(w,actor,waveAt);assert.deepEqual(w,frozen);
  const prev=stamp.z;actor.time+=.071;actor.mode='walk';stepWake(w,actor,waveAt);assert.notEqual(stamp.z,prev);
  const cursor=w.cursor;actor.time+=.013;actor.z=-4;actor.x=25;actor.mode='ride';actor.motionRevision++;stepWake(w,actor,waveAt);assert.equal(w.cursor,cursor);
  actor.time+=4;actor.mode='walk';stepWake(w,actor,waveAt);assert.ok(w.points.every(n=>!n.active));assert.equal(w.points.length,6);
});
