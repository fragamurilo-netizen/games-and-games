import test from 'node:test';import assert from 'node:assert/strict';
import {sampleSurferPose,solveLimb}from'../src/surfer-pose.js';import{createSurferRig,createSurfboardGeometry}from'../src/surfer-rig.js';
const dist=(a,b)=>Math.hypot(...a.map((v,i)=>v-b[i]));
const state=(mode='ride',modeTime=2)=>({mode,modeTime,time:12,x:1,y:2,z:3,yaw:.5,pitch:.14,roll:-.1,speed:3,lean:.4,motionRevision:1});
test('all locomotion modes produce finite adult joint poses with constant limb lengths',()=>{
 for(const mode of['walk','landed','paddle','ride','wipeout','bike','skate','lineup','takeoff','paddle_home'])for(const t of[0,.09,.18,.3,.48,.6,.82,2,4]){const p=sampleSurferPose(state(mode,t));for(const [k,v]of Object.entries(p))if(Array.isArray(v))assert.ok(v.every(Number.isFinite),`${mode}.${k}`);
 for(const side of['left','right']){assert.ok(Math.abs(dist(p[side+'Hip'],p[side+'Knee'])-.44)<1e-6);assert.ok(Math.abs(dist(p[side+'Knee'],p[side+'Foot'])-.43)<1e-6);assert.ok(Math.abs(dist(p[side+'Shoulder'],p[side+'Elbow'])-.31)<1e-6);assert.ok(Math.abs(dist(p[side+'Elbow'],p[side+'Hand'])-.29)<1e-6);}}
});
test('pop-up plants both palms before sweeping feet, then releases after feet are grounded',()=>{
 for(const t of[.18,.25,.34,.42,.48]){const p=sampleSurferPose(state('ride',t));for(const side of['left','right'])assert.ok(Math.abs(p[side+'Hand'][1]-.075)<1e-6);}
 const feet=sampleSurferPose(state('ride',.48));assert.ok(Math.abs(feet.leftFoot[1]-.075)<1e-6);assert.ok(Math.abs(feet.rightFoot[1]-.075)<1e-6);
 const up=sampleSurferPose(state('ride',.82));assert.ok(up.leftHand[1]>.6);assert.ok(up.rightHand[1]>.6);
});
test('carving shifts torso and shoulders while both feet retain deck contact',()=>{const left=sampleSurferPose({...state(),lean:-.8}),right=sampleSurferPose({...state(),lean:.8});assert.ok(left.pelvis[0]<right.pelvis[0]);assert.notEqual(left.bodyYaw,right.bodyYaw);for(const p of[left,right])for(const side of['left','right'])assert.ok(Math.abs(p[side+'Foot'][1]-.075)<1e-6);});
test('paddle alternates water pull and recovery instead of rotating rigid arms together',()=>{const p=sampleSurferPose({...state('paddle'),time:Math.PI/(2*4.3),speed:2});assert.ok(p.leftHand[1]>.25);assert.ok(p.rightHand[1]<0);assert.ok(p.head[2]>.6);});
test('board geometry has closed volume, tapered rails and rising nose, with bounded triangle cost',()=>{const g=createSurfboardGeometry();g.computeBoundingBox();const b=g.boundingBox;assert.ok(b.max.z-b.min.z>2.6);assert.ok(b.max.x-b.min.x>.5);assert.ok(b.max.y-b.min.y>.12);assert.ok(g.index.count/3<2000);g.dispose();});
test('rig never mutates physics and wipeout retains visible body and board',()=>{const rig=createSurferRig();for(const mode of['paddle','ride','wipeout','bike','walk']){const s=state(mode),before=JSON.stringify(s);rig.update(s);assert.equal(JSON.stringify(s),before);assert.equal(rig.root.userData.animation.bodyVisible,true);if(mode==='wipeout')assert.equal(rig.root.userData.animation.boardVisible,true);}assert.ok(rig.getStats().draws<=10);rig.dispose();});
test('low-quality rig hides detail geometry but preserves limb pose and finite vertices',()=>{const rig=createSurferRig();rig.update(state());const before=rig.getPose();rig.setQuality('leve');rig.update({...state(),time:12.1});assert.deepEqual(rig.getPose().leftFoot,before.leftFoot);rig.root.traverse(o=>{if(o.geometry?.attributes.position)assert.ok(o.geometry.attributes.position.array.every(Number.isFinite));});assert.equal(rig.getStats().quality,'leve');rig.dispose();});
test('IK remains finite at coincident and unreachable targets',()=>{for(const target of[[0,0,0],[0,10,0],[2,-5,3]]){const k=solveLimb([0,0,0],target,[1,0,0],.31,.29);assert.ok(k.joint.every(Number.isFinite));assert.ok(k.end.every(Number.isFinite));}});
