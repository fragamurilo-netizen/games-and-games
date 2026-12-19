import test from 'node:test';
import assert from 'node:assert/strict';
import {createIslandLife,loadIslandLife,transactWorkshop} from '../src/island-life.js';
import {SHAPING_BAY,DISTRICT_PLACES,DISTRICT_ROADS,districtSolidAt} from '../src/beach-district.js';
import {FINISHES,getWorkshopActions,getWorkshopStatus,restoreWorkshop} from '../src/restinga-workshop.js';
import {createSurferRig} from '../src/surfer-rig.js';
const actor=(minutes=600,extra={})=>({mode:'walk',...SHAPING_BAY.point,dayClock:{minuteOfDay:minutes},...extra});
const life=()=>{const s=createIslandLife();Object.assign(s.workshop,{sequence:2,lastServiceDay:1,kits:2});s.wallet=80;return s;};
test('bench reachable from lane, outside counter reach, with physical solid furniture',()=>{
 const r=DISTRICT_ROADS.find(x=>x.id==='acesso-bancada');
 for(let i=1;i<r.points.length;i++)for(let k=0;k<=50;k++){const t=k/50,a=r.points[i-1],b=r.points[i];assert.equal(districtSolidAt(a.x+(b.x-a.x)*t,a.z+(b.z-a.z)*t,.45),false);}
 assert.equal(districtSolidAt(SHAPING_BAY.table.x,SHAPING_BAY.table.z),true);
 assert.ok(Math.hypot(DISTRICT_PLACES.workshop.point.x-SHAPING_BAY.point.x,DISTRICT_PLACES.workshop.point.z-SHAPING_BAY.point.z)>2.6+SHAPING_BAY.radius);
});
test('paint action is local, 08h–19h only, single-use, and no economy, score, judge or job effects',()=>{
 const l=life(),cup=structuredClone(l.cupRecords),records=structuredClone(l.records),id=getWorkshopActions(l,actor())[1].id,store={value:null,setItem(k,v){this.value=v;}};
 for(const m of [479,1140,NaN])assert.equal(transactWorkshop(l,id,actor(m),store).ok,false);
 for(const x of [{vehicle:'skate'},{mode:'ride'},{paused:true},DISTRICT_PLACES.workshop.point])assert.equal(transactWorkshop(l,id,actor(600,x),store).ok,false);
 assert.equal(getWorkshopActions(l,actor(),true).length,0);
 assert.equal(getWorkshopActions(l,actor(480)).length,3);assert.equal(getWorkshopActions(l,actor(1139)).length,3);
 assert.match(getWorkshopStatus(l,actor(1141)),/Volte às 08h/);assert.doesNotMatch(getWorkshopStatus(l,actor(1141)),/Escolha a cor/);
 const full=JSON.stringify(l);assert.equal(transactWorkshop(l,id,actor(),{setItem(){throw Error('full')}}).ok,false);assert.equal(JSON.stringify(l),full);
 assert.equal(transactWorkshop(l,id,actor(),store).ok,true);assert.equal(l.workshop.finish.key,'goiaba');assert.equal(l.workshop.kits,1);
 assert.equal(transactWorkshop(l,id,actor(),store).ok,false);assert.equal(getWorkshopActions(l,actor()).length,2);
 const re=loadIslandLife(store.value);assert.deepEqual(l.workshop,re.workshop);assert.deepEqual(re.cupRecords,cup);assert.deepEqual(re.records,records);assert.equal(re.wallet,80);assert.equal(re.job,null);
 assert.equal(transactWorkshop(re,id,actor(),store).ok,false);assert.equal(re.workshop.kits,1);
 assert.equal(transactWorkshop(re,getWorkshopActions(re,actor())[0].id,actor(),store).ok,true);assert.equal(re.workshop.kits,0);assert.equal(getWorkshopActions(re,actor())[0].id,'workshop:bench-info');
});
test('legacy and malformed livery rejected, only the player materials change',()=>{
 const s=life(),rig=createSurferRig(),other=createSurferRig();try{
 for(const f of [{key:'__proto__',day:1,sequence:1},{key:'enseada',day:3,sequence:1},{key:'enseada',day:1,sequence:3},null])assert.equal(restoreWorkshop({...s.workshop,finish:f},1,0).finish,undefined);
 const base=rig.getStats(),baseOther=other.getStats();rig.setFinish(FINISHES.enseada);const painted=rig.getStats();assert.equal(painted.boardDeck,'326e77');assert.equal(painted.boardStripe,'e9e0bf');assert.equal(painted.triangles,base.triangles);assert.deepEqual(other.getStats(),baseOther);rig.setFinish(null);assert.deepEqual(rig.getStats(),base);
 }finally{rig.dispose();other.dispose();}
});
