/* Full Copa playtest through index.html. Reads diagnostics; never sets pose, timer or records. */
import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { chromium } from 'playwright';
import { DISTRICT_ROADS } from '../src/beach-district.js';
import { DAY_LENGTH } from '../src/world.js';
import { LIFE_SAVE_KEY } from '../src/island-life.js';
const root=process.env.TEST_URL||'http://127.0.0.1:4180',out=process.env.TEST_ARTIFACT_DIR||'artifacts/cup';
await mkdir(out,{recursive:true});
const browser=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM_PATH||undefined,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader',...(process.env.TEST_WEBGPU?['--enable-unsafe-webgpu','--use-vulkan=swiftshader','--enable-features=Vulkan']:[])]});
const p=await browser.newPage({viewport:{width:700,height:480}});
const fullDay=process.env.TEST_FULL_DAY==='1',smokeOnly=process.env.TEST_SMOKE_ONLY==='1';
if(fullDay)await p.addInitScript(({key,value})=>{if(!localStorage.getItem(key))localStorage.setItem(key,value);},{key:LIFE_SAVE_KEY,value:JSON.stringify({version:1,clock:(18*60-555)*DAY_LENGTH/1440,wallet:30,day:1})});
const errors=[];p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('favicon'))errors.push(m.text());if(m.text().startsWith('day route'))console.log(m.text());});
const frame=()=>p.evaluate(()=>({s:window.__MARE__.snapshot(),w:window.__MARE__.wave(),cup:window.__MARE__.life().championship}));
const yaw=a=>Math.atan2(Math.sin(a),Math.cos(a));let keys=[];
async function set(want=[]){
 for(const k of keys)if(!want.includes(k))await p.keyboard.up(k);
 for(const k of want)if(!keys.includes(k))await p.keyboard.down(k);
 keys=[...want];
}
function move(s,x,z,tol=.10){
 const t=yaw(Math.atan2(x-s.x,z-s.z)-s.yaw);
 return [...(Math.abs(t)>.64?[]:['w']),...(Math.abs(t)>tol?[t>0?'a':'d']:[])];
}
async function walkPath(points,r=1.15){
 await p.evaluate(async({points,r})=>{
   const held=new Set(),keys=next=>{for(const k of held)if(!next.has(k)){dispatchEvent(new KeyboardEvent('keyup',{code:k,bubbles:true}));held.delete(k);}for(const k of next)if(!held.has(k)){dispatchEvent(new KeyboardEvent('keydown',{code:k,bubbles:true}));held.add(k);}};
   const wrap=a=>Math.atan2(Math.sin(a),Math.cos(a));
   try{for(const [x,z] of points){
     const start=window.__MARE__.snapshot().time;
     while(true){
       const s=window.__MARE__.snapshot(),ex=x-s.x,ez=z-s.z;
       if(Math.hypot(ex,ez)<r){console.log('day route',x,z,'near',s.x.toFixed(2),s.z.toFixed(2),'t',s.time.toFixed(1));break;}
       if(s.mode!=='walk'||s.time-start>24)throw Error('walk to '+x+','+z+' stalled: '+JSON.stringify(s));
       const e=wrap(Math.atan2(ex,ez)-s.yaw),next=new Set();
       if(Math.abs(e)>.12)next.add(e>0?'KeyA':'KeyD');
       if(Math.abs(e)<.57)next.add('KeyW');
       keys(next);await new Promise(requestAnimationFrame);
     }
   }}finally{keys(new Set());}
 },{points,r});
}
const click=id=>p.locator(`[data-life-action="${id}"]`).click({timeout:30000});
const readLife=()=>p.evaluate(()=>window.__MARE__.life());
const walkTo=(x,z,r)=>walkPath([[x,z]],r);
const road=DISTRICT_ROADS[0].points.map(a=>[a.x,a.z]);

try{
 await p.goto(root+'/?qa=1'+(process.env.TEST_WEBGPU?'':'&renderer=webgl'));
 await p.waitForFunction(()=>window.__MARE__?.stats().frames>5,null,{timeout:60000});
 await p.getByRole('button',{name:'Visual: alto'}).click();
 await p.getByRole('button',{name:'Explorar a praia'}).click();
 if(fullDay){
  await walkPath([[-10,12],[-15,14],[-23,22],[-27,24.4]]);
  await click('enter-home');assert.equal((await readLife()).atHome,true);
  await walkPath([[-27,30],[-24.9,31.8]]);
  await click('save');
  await p.screenshot({path:out+'/day-home.png'});console.log('casa real e save');
  await walkTo(-27,28);await click('leave-home');
  await walkPath(road.slice(1,6));await click('district:start');
  await walkPath(road.slice(6,9));await click('district:check-nursery');
  await p.waitForFunction(()=>window.__MARE__.life().job.collected.includes('viveiro'),null,{timeout:30000});
  await walkPath(road.slice(9,13));await click('district:check-marker');
  await p.waitForFunction(()=>window.__MARE__.life().job.collected.includes('vigia'),null,{timeout:30000});
  await p.screenshot({path:out+'/day-lookout.png'});
  await walkPath(road.slice(5,12).reverse());await click('district:sign-ledger');
  await p.waitForFunction(()=>window.__MARE__.life().wallet===140,null,{timeout:30000});console.log('tarefa e pagamento reais');
  await walkPath(road.slice(0,5).reverse());
  await walkPath([[-23,22],[-15,14],[-10,12],[4,12],[15,12.8],[20.8,12.7]]);
 }else{await walkTo(13,9);await walkTo(20.5,12.3,1.7);}
 await p.locator('[data-life-action="signup-cup"]').click();
 assert.equal((await frame()).cup.phase,'registered');
 await p.locator('[data-life-action="start-cup"]').click();
 assert.equal((await frame()).cup.phase,'staging');await p.waitForFunction(()=>document.querySelector('#retry').disabled,null,{timeout:30000});console.log('chamada iniciada no balcão');
 const checkIn=(await frame()).s.time;
 if(fullDay)assert.ok(checkIn>(18*60-555)*DAY_LENGTH/1440&&checkIn<(21*60-555)*DAY_LENGTH/1440,checkIn);
 const before=(await frame()).s.motionRevision;await p.keyboard.press('f');assert.equal((await frame()).s.motionRevision,before);
 if(smokeOnly){
   await p.screenshot({path:out+'/cup-staging.png'});
   await p.setViewportSize({width:390,height:844});
   assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth),390);
   assert.equal(await p.locator('.cup-board ol li').count(),4);
   await p.screenshot({path:out+'/cup-staging-mobile.png'});
   await p.keyboard.press('Escape');const stopped=(await frame()).s.time;await p.waitForTimeout(350);assert.equal((await frame()).s.time,stopped);
   await p.getByRole('button',{name:'Voltar à praia'}).click();
   assert.equal((await frame()).cup.phase,'cancelled');assert.equal((await readLife()).wallet,fullDay?140:0);
   await p.reload();await p.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:60000});
   const loaded=await readLife();assert.equal(loaded.championship,null);assert.equal(loaded.cupRecords.completed,0);
   assert.deepEqual(errors,[]);const evidence={scope:'real kiosk UI / staging / F lock / paused / cancelled / reload, no ride or final',fullDay,checkIn,backend:(await p.evaluate(()=>window.__MARE__.stats())).backend,mobileWidth390:true,errors};await writeFile(out+'/cup-staging-browser.json',JSON.stringify(evidence,null,2));console.log(JSON.stringify(evidence,null,2));
 }else{
 let ready=false,reported='',pict=false,lastWaves=-1,pausedTested=false,done;
 const deadline=Date.now()+720000;
 while(Date.now()<deadline){
  const {s,w,cup}=await frame();
  if(cup.phase!==reported){console.log('fase',cup.phase,'t=',s.time.toFixed(1),'pico',cup.inPeak);reported=cup.phase;}
  if(cup.phase==='finished'||cup.phase==='cancelled'){done=cup;break;}
  if(cup.phase==='active'&&!pausedTested){
    await set();await p.keyboard.press('Escape');const t=(await frame()).s.time;await p.waitForTimeout(400);
    assert.equal((await frame()).s.time,t);await p.getByRole('button',{name:'Continuar',exact:true}).click();pausedTested=true;
  }
  if(s.mode==='paddle'&&Math.hypot(s.x,s.z+61)<3.1)ready=true;
  if(s.mode!=='paddle'||s.z>-37||s.z<-76||Math.abs(s.x)>8)ready=false;
  if(s.mode==='ride'){
    const d=yaw(.23*Math.sin(s.rideTime*1.07)-s.yaw);
    await set(Math.abs(d)>.13?[d>0?'a':'d']:[]);
    if(!pict){pict=true;await p.screenshot({path:out+'/cup-during-ride.png'});}
  }else if(s.mode==='landed'||s.mode==='wipeout'){await set();}
  else if(ready){
    const e=yaw(-s.yaw),go=cup.phase==='active'&&Math.abs(e)<.45&&w.crestDistance>2.0&&w.crestDistance<11.1;
    await set([...(go?['w','Space']:[]),...(Math.abs(e)>.12?[e>0?'a':'d']:[])]);
  }else await set(move(s,0,-61));
  const n=cup.people.reduce((k,a)=>k+a.waves.length,0);
  if(n!==lastWaves){lastWaves=n;console.log('notas reais',cup.people.map(a=>[a.id,a.waves.length]));}
  await p.waitForTimeout(145);
 }
 await set();
 assert.equal(done?.phase,'finished',JSON.stringify(await frame()));assert.equal(pausedTested,true);
 assert.ok(done.result.total>0,JSON.stringify(done.result));
 assert.equal(done.result.rankings.filter(x=>x.waves>0).length,4);
 await p.screenshot({path:out+'/cup-result.png'});
 await p.setViewportSize({width:390,height:844});
 assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth),390);
 const mobileResult=await p.locator('.cup-board ol li').count();assert.equal(mobileResult,4);
 await p.screenshot({path:out+'/cup-mobile.png'});
 const saved=(await p.evaluate(()=>window.__MARE__.life()));
 await p.reload();await p.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:60000});
 const loaded=await p.evaluate(()=>window.__MARE__.life());assert.equal(loaded.wallet,saved.wallet);assert.deepEqual(loaded.cupRecords,saved.cupRecords);
 if(fullDay){assert.equal(loaded.completedJobs,1);assert.ok(loaded.claimedJobs.includes('district-survey:1'));}
 assert.deepEqual(errors,[]);const body={result:done.result,fullDay,checkIn,backend:(await p.evaluate(()=>window.__MARE__.stats())).backend,pausedTested,controller:'keyboard and buttons; no setters',profile:'leve',mobileWidth390:true,persisted:true,errors};
 await writeFile(out+'/cup-browser.json',JSON.stringify(body,null,2));console.log(JSON.stringify(body,null,2));
 }
}finally{await browser.close();}
