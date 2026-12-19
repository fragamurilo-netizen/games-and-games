import test from 'node:test';import assert from 'node:assert/strict';
import {ROOM,shopWalkHeight,shopFloorDatum,openRoom,inWorkshopRoom,closedDoorBlocks} from '../src/workshop-room.js';
import {districtSolidAt,DISTRICT_PLACES} from '../src/beach-district.js';import {terrainHeight} from '../src/world.js';
import {getWorkshopActions,createWorkshop,getWorkshopStatus,atWorkshop} from '../src/restinga-workshop.js';
import {createIslandLife,transactWorkshop,serializeIslandLife,loadIslandLife,getLifeActions} from '../src/island-life.js';
import {createBeachDistrictView} from '../src/beach-district-view.js';
const a=(x,z,m)=>({mode:'walk',x,z,dayClock:{minuteOfDay:m}}), inside=m=>a(ROOM.bench.x,ROOM.bench.z,m);
test('surveyed threshold and level floor provide a continuous radial approach, with real walls and furniture',()=>{
 const h=shopFloorDatum(terrainHeight);for(let x=-48;x<=-44;x+=.23)for(let z=32.1;z<36.47;z+=.23)assert.ok(Math.abs(shopWalkHeight(x,z,terrainHeight)-h)<1e-8);
 for(let x=-46.63;x<=-45.37;x+=.15){let old=null;for(let z=37.25;z>32.7;z-=.02){const yy=shopWalkHeight(x,z,terrainHeight)??terrainHeight(x,z);assert.equal(districtSolidAt(x,z),false);if(old!==null)assert.ok(Math.abs(old-yy)<.02,Math.abs(old-yy));old=yy;}}
 for(const [x,z] of [[ROOM.left,34],[ROOM.right,34],[-46,ROOM.back],[-43.7,ROOM.front],[-48.25,ROOM.front],[-48.98,33.5],[-43.31,32.44]])assert.equal(districtSolidAt(x,z),true);
 assert.equal(shopWalkHeight(-51.5,36.2,terrainHeight),null);assert.equal(shopWalkHeight(-46,39,terrainHeight),null);
});
test('door closes only to incoming footsteps, allows outbound steps across closing and keeps outside pickup',()=>{
 for(const m of [479,480,1139,1140,1440,NaN]){const closed=!openRoom(m);assert.equal(closedDoorBlocks(-46,36.65,-46,36.60,m),closed);assert.equal(closedDoorBlocks(-46,36.46,-46,36.51,m),false);assert.equal(closedDoorBlocks(-46,36.51,-46,36.57,m),false);}
 assert.equal(inWorkshopRoom(-46,36.47),true);assert.equal(atWorkshop(createIslandLife(),a(-46,36.47,1150)),false);
 const s=createIslandLife(),store={value:null,setItem(k,v){this.value=v;}};s.wallet=110;
 const counter=m=>a(DISTRICT_PLACES.workshop.point.x,DISTRICT_PLACES.workshop.point.z,m);
 assert.ok(transactWorkshop(s,'workshop:quote',counter(1139),store).ok);assert.ok(transactWorkshop(s,'workshop:confirm:1:1',counter(1139),store).ok);s.clock=20;
 assert.ok(!transactWorkshop(s,'workshop:collect:oficina:1',inside(1141),store).ok);assert.ok(transactWorkshop(s,'workshop:collect:oficina:1',counter(1141),store).ok);assert.equal(loadIslandLife(store.value).wallet,80);
});
test('interior trials show three swatches without kit, payment, receipt, alteration of the player or duplicate job',()=>{
 const s=createIslandLife(),saves=[];s.wallet=35;s.workshop=createWorkshop();const store={setItem(k,v){saves.push(v);}};
 assert.equal(getLifeActions(s,a(-46,36.47,650)).some(x=>x.id.startsWith('district:')),false);
 const old=serializeIslandLife(s);for(const k of ['goiaba','duna','enseada']){const action='workshop:sample:'+k;assert.ok(transactWorkshop(s,action,inside(650),store).ok);assert.equal(s.workshopPreview,k);assert.match(getWorkshopStatus(s,inside(650)),/Nenhum kit usado/);}
 assert.deepEqual(serializeIslandLife(s),old);assert.equal(saves.length,0);assert.deepEqual(s.workshop,createWorkshop());assert.equal(s.wallet,35);
 assert.ok(!transactWorkshop(s,'workshop:sample:duna',inside(1140),store).ok);assert.ok(getWorkshopActions(s,inside(1140)).some(x=>x.id==='workshop:room-info'));assert.match(getWorkshopStatus(s,inside(1140)),/Saída livre/);
});
test('roof, sample mesh and closing door follow actor without camera or game-state teleport',()=>{
 const v=createBeachDistrictView(terrainHeight),c={position:{x:-46,z:37}};
 try{v.update(c,'leve',inside(650),{minuteOfDay:650});assert.equal(v.getStats().roofHidden,true);assert.equal(v.getStats().doorOpen,true);
 v.setSample({deck:'#bc604e',stripe:'#412d41'});assert.equal(v.getStats().sampleColor,'bc604e');
 v.update(c,'leve',inside(1141),{minuteOfDay:1141});assert.equal(v.getStats().doorOpen,true);
 v.update(c,'leve',a(-46,37,1141),{minuteOfDay:1141});assert.equal(v.getStats().doorOpen,false);assert.equal(v.getStats().roofHidden,false);
 v.setSample(null);assert.equal(v.getStats().sampleColor,'e4d7b1');}finally{v.dispose();}
});
