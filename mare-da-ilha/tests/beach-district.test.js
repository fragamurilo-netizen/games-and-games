import test from 'node:test';
import assert from 'node:assert/strict';
import {DISTRICT_PLACES,DISTRICT_ROADS,DISTRICT_COLLIDERS,districtSolidAt,districtPathAt,districtReserveAt,restoreDistrictJob} from '../src/beach-district.js';
import {createBeachDistrictView} from '../src/beach-district-view.js';
import {terrainHeight,bathymetryAt,pavedPathAt} from '../src/world.js';
import {createState,placeOnFoot,step} from '../src/simulation.js';
import {createMobilityState,mountMobility,updateMobility,requestDismount} from '../src/mobility.js';
import {createIslandLife,stepIslandLife,getLifeActions,interactIslandLife,serializeIslandLife,getLifeObjective,LOCAL_CONTEST} from '../src/island-life.js';
const shoreWay=[{x:-10,z:12},{x:-15,z:14},{x:-23,z:22},...DISTRICT_ROADS[0].points];
const distance=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
const angle=(a)=>Math.atan2(Math.sin(a),Math.cos(a));
const baseActor=point=>({...point,mode:'walk',speed:0});
const use=(s,id,actor)=>interactIslandLife(s,id,actor);
const tick=(s,actor,seconds)=>{for(let i=0;i<Math.ceil(seconds*60);i++)stepIslandLife(s,1/60,actor);};
function sample(x,z){return{...bathymetryAt(x,z),depth:0,surface:pavedPathAt(x,z)?'pavement':'grass',blocked:districtSolidAt(x,z)};}

test('authored circulation is dry, reserves access, and leaves all three interactable approaches clear',()=>{
  for(const r of DISTRICT_ROADS)for(let i=1;i<r.points.length;i++){
    const a=r.points[i-1],b=r.points[i],n=Math.ceil(distance(a,b)/.15);for(let j=0;j<=n;j++){const t=j/n,x=a.x+(b.x-a.x)*t,z=a.z+(b.z-a.z)*t;assert.ok(districtPathAt(x,z));assert.ok(districtReserveAt(x,z));assert.ok(!districtSolidAt(x,z),`${r.id}: ${x},${z}`);assert.ok(terrainHeight(x,z)>1);}
  }
  for(const p of Object.values(DISTRICT_PLACES)){assert.ok(districtReserveAt(p.point.x,p.point.z));assert.ok(!districtSolidAt(p.point.x,p.point.z));}
  for(const b of DISTRICT_COLLIDERS)assert.ok(districtSolidAt((b.minX+b.maxX)/2,(b.minZ+b.maxZ)/2));
  assert.ok(!districtReserveAt(21,13));assert.ok(!districtSolidAt(-27,25.1));assert.ok(!districtSolidAt(-65,67));
});
test('real walking controller traverses from spawn through the beco to the former trail entrance without teleporting',()=>{
  const s=createState();for(const p of shoreWay){let i=0;for(;i<1000&&distance(p,s)>1.1;i++){
    const diff=angle(Math.atan2(p.x-s.x,p.z-s.z)-s.yaw);step(s,{throttle:Math.abs(diff)<.45?1:0,steer:Math.max(-1,Math.min(1,diff*3))},1/60,(x,z)=>!districtSolidAt(x,z));assert.equal(s.mode,'walk');}
    assert.ok(i<1000,JSON.stringify({p,s}));
  }
  assert.ok(s.z>80);assert.equal(s.motionRevision,1);
});
test('real bicycle controller follows the continuous dry slope from the workshop to the lookout',()=>{
  const s=createState(),m=createMobilityState(),start=DISTRICT_PLACES.workshop.point;placeOnFoot(s,start.x,start.z,Math.atan2(-5,4));m.vehicles.bike={...m.vehicles.bike,...start};assert.equal(mountMobility(m,s,'bike',sample).ok,true);
  for(const p of DISTRICT_ROADS[0].points.slice(6,13)){let i=0;for(;i<1350&&distance(p,s)>1.25;i++){
    const diff=angle(Math.atan2(p.x-s.x,p.z-s.z)-s.yaw);updateMobility(m,s,{throttle:Math.abs(diff)<.7?1:0,steer:Math.max(-1,Math.min(1,diff*2.4)),brake:Math.abs(diff)>.72||distance(p,s)<3&&s.speed>3.3},1/60,sample);
  }assert.ok(i<1350,JSON.stringify({p,s,m}));}
  assert.ok(m.distance>26);assert.ok(requestDismount(m,s,sample).ok);
});
test('survey is ordered, scoped by proximity and exclusivity, resumable, and pays shared wallet once',()=>{
  let s=createIslandLife();const {workshop,nursery,lookout}=Object.fromEntries(Object.entries(DISTRICT_PLACES).map(([k,p])=>[k,baseActor(p.point)]));
  assert.equal(use(s,'district:start',lookout).ok,false);
  assert.equal(use(s,'district:start',{...workshop,vehicle:'bike'}).ok,false);
  assert.ok(use(s,'district:start',workshop).ok);
  assert.equal(use(s,'district:check-marker',lookout).ok,false);
  assert.equal(getLifeObjective(s).target,DISTRICT_PLACES.nursery.point);
  assert.ok(use(s,'district:check-nursery',nursery).ok);tick(s,workshop,3);assert.equal(s.activity,null);assert.deepEqual(s.job.collected,[]);
  assert.ok(use(s,'district:check-nursery',nursery).ok);tick(s,nursery,2.45);assert.deepEqual(s.job.collected,['viveiro']);
  s=createIslandLife(serializeIslandLife(s));assert.deepEqual(s.job.collected,['viveiro']);assert.equal(s.wallet,0);
  assert.ok(use(s,'district:check-marker',lookout).ok);tick(s,lookout,2.45);assert.deepEqual(s.job.collected,['viveiro','vigia']);
  assert.equal(use(s,'district:sign-ledger',workshop).ok,false); // Teleports did not count as travel.
  const walk=(a,b)=>{const n=Math.ceil(distance(a,b)/.07);for(let j=0;j<=n;j++){const f=j/n;stepIslandLife(s,1/60,{...baseActor({x:a.x+(b.x-a.x)*f,z:a.z+(b.z-a.z)*f})});}};
  walk(lookout,nursery);walk(nursery,workshop);walk(workshop,nursery);walk(nursery,workshop);
  assert.ok(use(s,'district:sign-ledger',workshop).ok);tick(s,workshop,2.1);assert.equal(s.wallet,110);assert.equal(s.completedJobs,1);assert.equal(s.job,null);
  s=createIslandLife(serializeIslandLife(s));assert.equal(s.wallet,110);assert.equal(use(s,'district:start',workshop).ok,false);assert.equal(use(s,'district:sign-ledger',workshop).ok,false);
  s.day++;assert.ok(use(s,'district:start',workshop).ok);
});
test('legacy jobs/contest remain exclusive; malformed survey saves cannot skip mandatory checks',()=>{
  const s=createIslandLife(),p=baseActor(DISTRICT_PLACES.workshop.point);s.heat={phase:'active',elapsed:0,waves:[]};assert.equal(getLifeActions(s,p).length,0);
  s.heat=null;s.job={kind:'cleanup',collected:[]};assert.equal(getLifeActions(s,p).length,0);assert.ok(LOCAL_CONTEST.duration>0);
  assert.equal(restoreDistrictJob({kind:'district-survey',id:'district-survey:2',day:2},1,[]),null);
  const j=restoreDistrictJob({kind:'district-survey',id:'district-survey:2',day:2,collected:['vigia','invented'],distance:Infinity},2,[]);assert.deepEqual(j.collected,[]);assert.equal(j.distance,0);
});
test('district meshes are batched, finite, have UVs when textured, and release assets cleanly',()=>{
  const v=createBeachDistrictView(terrainHeight),stat=v.getStats();assert.ok(stat.meshes<=30);assert.ok(stat.triangles<20000);v.root.traverse(o=>{if(!o.isMesh)return;assert.ok(o.geometry.attributes.position.array.every(Number.isFinite));if(o.material.map)assert.ok(o.geometry.attributes.uv);});
  v.update({position:{x:0,z:851}},'leve');assert.equal(v.getStats().visible,false);v.dispose();
});
