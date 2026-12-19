// Private/browser QA of the actual game UI. No state setters, fixture placement, or collision bypasses.
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
import {DISTRICT_ROADS} from '../src/beach-district.js';

const gpu=process.env.TEST_GPU==='1',night=process.env.TEST_NIGHT==='1',mobile=process.env.TEST_MOBILE==='1';
// A local QA semaphore allows long nightly cleanup runs to yield the shared software renderer.
if(night){const {access}=await import('node:fs/promises');while(await access('artifacts/sala/aguardar-renderizador.flag').then(()=>true,()=>false))await new Promise(r=>setTimeout(r,1300));}
const args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'];
if(gpu)args.push('--enable-unsafe-webgpu','--use-vulkan=swiftshader','--enable-features=Vulkan');
const {preview}=await import('vite');const host=await preview({preview:{host:'127.0.0.1',port:0,strictPort:false}});const base='http://127.0.0.1:'+host.httpServer.address().port;
const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/tmp/chromium',headless:true,args});
const page=await browser.newPage({viewport:mobile?{width:390,height:690}:{width:672,height:400},deviceScaleFactor:1,hasTouch:mobile}),errors=[],warnings=[];
page.on('pageerror',e=>{errors.push(e.message);console.log('Page error:',e.message);});page.on('console',m=>{if(m.type()==='warning'&&m.text().includes('THREE.'))warnings.push(m.text());if(m.text().startsWith('DISTRICT QA'))console.log(m.text());});
const art='artifacts/sala/'+[gpu?'webgpu':'webgl',night?'night':'day',mobile?'phone':'desktop'].join('-');await mkdir(art,{recursive:true});
const report={errors,warnings,route:[]};
const read=()=>page.evaluate(()=>({snapshot:window.__MARE__.snapshot(),life:window.__MARE__.life(),stats:window.__MARE__.stats()}));
async function go(points,eps=1.05){
  const progress=await page.evaluate(async({points,eps})=>{
    const held=new Set(),samples=[];let travel=0,previous=window.__MARE__.snapshot(),stalled=0;
    function keys(next){for(const k of held)if(!next.has(k)){dispatchEvent(new KeyboardEvent('keyup',{code:k,bubbles:true}));held.delete(k);}for(const k of next)if(!held.has(k)){dispatchEvent(new KeyboardEvent('keydown',{code:k,bubbles:true}));held.add(k);}}
    try{for(const p of points){let n=0;for(;;){const a=window.__MARE__.snapshot(),dx=p.x-a.x,dz=p.z-a.z,d=Math.hypot(dx,dz),diff=Math.atan2(Math.sin(Math.atan2(dx,dz)-a.yaw),Math.cos(Math.atan2(dx,dz)-a.yaw));travel+=Math.hypot(a.x-previous.x,a.z-previous.z);previous=a;
      if(d<eps){console.log('DISTRICT QA reached',p.x,p.z,'at',a.time.toFixed(2));samples.push({x:a.x,z:a.z,y:a.y,time:a.time,mode:a.mode});break;}
      if(n++>850||a.mode!=='walk'||a.paused)throw Error(`Movement did not reach ${p.x},${p.z}: ${JSON.stringify(a)}`);
      if(n>0&&n%180===0){console.log('DISTRICT QA seeking',p.x,p.z,'actual',a.x.toFixed(2),a.z.toFixed(2),a.time.toFixed(2));stalled++;}
      const out=new Set();if(Math.abs(diff)>.13)out.add(diff>0?'KeyA':'KeyD');if(Math.abs(diff)<.52)out.add('KeyW');keys(out);await new Promise(requestAnimationFrame);
    }}return{samples,travel,stalled};}finally{keys(new Set());}
  },{points,eps});report.route.push(progress);console.log('Route segment:',progress.travel.toFixed(2),'m',progress.samples.at(-1));
}
const click=async id=>{const el=page.locator(`[data-life-action="${id}"]`);await el.scrollIntoViewIfNeeded();if(mobile)await el.tap();else await el.click();};
await page.addInitScript(({night})=>{if(!localStorage.getItem('mare-da-ilha.island-life.v1'))localStorage.setItem('mare-da-ilha.island-life.v1',JSON.stringify({version:1,day:1,wallet:80,clock:night?510:352,kits:0,workshop:{sequence:1,lastServiceDay:1,kits:0,history:[],order:{id:'oficina:1',sequence:1,day:1,price:30,createdAt:34,readyAt:46}}}));},{night});
async function face(yaw){
 await page.evaluate(async yaw=>{const held=new Set();const change=(key,on)=>{if(on===held.has(key))return;dispatchEvent(new KeyboardEvent(on?'keydown':'keyup',{code:key,bubbles:true}));if(on)held.add(key);else held.delete(key);};
 try{for(let i=0;i<160;i++){const s=window.__MARE__.snapshot(),diff=Math.atan2(Math.sin(yaw-s.yaw),Math.cos(yaw-s.yaw));if(Math.abs(diff)<.125)return;change('KeyA',diff>0);change('KeyD',diff<0);await new Promise(requestAnimationFrame);}throw Error('giro incompleto');}finally{for(const k of held)change(k,false);}},yaw);
}
const shot=async name=>page.screenshot({path:`${art}/${name}.png`});
try{
 await page.goto(base+'/?qa=1'+(gpu?'':'&renderer=webgl'));await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:120000});
 report.backend=(await read()).stats.backend;assert.ok(gpu?report.backend==='WebGPU':report.backend.startsWith('WebGL2'));
 await page.getByRole('button',{name:'Visual: alto'}).click();await page.getByRole('button',{name:'Explorar a praia'}).click();
 const route=DISTRICT_ROADS[0].points;await go([{x:-10,z:12},{x:-15,z:14},{x:-23,z:22},route[0]]);await click('enter-home');assert.equal((await read()).life.atHome,true);await click('leave-home');await go(route.slice(1,6));
 const before=await read();assert.equal(before.life.workshop.kits,0);assert.equal(before.life.wallet,80);const revision=before.snapshot.motionRevision;
 await page.evaluate(()=>{window.__roomMotion=[];let prev=window.__MARE__.snapshot();const sample=()=>{const s=window.__MARE__.snapshot();if(s.time!==prev.time){window.__roomMotion.push({dt:s.time-prev.time,dx:Math.hypot(s.x-prev.x,s.z-prev.z),dy:Math.abs(s.y-prev.y),rev:s.motionRevision,x:s.x,z:s.z,y:s.y});prev=s;}requestAnimationFrame(sample);};requestAnimationFrame(sample);});
 if(!night){
  assert.equal(before.stats.district.doorOpen,true);await go([{x:-46,z:37.25},{x:-46,z:36.67},{x:-46,z:36.02},{x:-46,z:34.55},{x:-44.59,z:33.42}],.34);
  let r=await read();assert.equal(r.stats.district.inRoom,true);assert.equal(r.stats.district.roofHidden,true);assert.equal(r.snapshot.motionRevision,revision);assert.equal(await page.locator('[data-life-action^="workshop:collect:"]').count(),0);assert.equal(await page.locator('[data-life-action^="workshop:sample:"]').count(),3);
  const balances={wallet:r.life.wallet,history:r.life.workshop.history.length,kit:r.life.workshop.kits,actual:r.stats.surfer.boardDeck};await click('workshop:sample:goiaba');await page.waitForFunction(()=>window.__MARE__.stats().district.sampleColor==='bc604e');r=await read();assert.equal(r.stats.surfer.boardDeck,balances.actual);assert.equal(r.life.workshop.kits,balances.kit);assert.equal(r.life.wallet,balances.wallet);report.preview=r.stats.district;assert.equal(await page.locator('.minimap-wrap').isVisible(),false);assert.equal(await page.locator('[data-hold="pop"]').isVisible(),false);
  if(mobile){const b=await page.locator('.island-life').boundingBox(),p=page.viewportSize();assert.ok(b.x+b.width<p.width*.55&&b.y<p.height*.15);report.panelBounds=b;}
  assert.equal(await page.locator('#phase').textContent(),'Oficina das Quilhas');await shot('sala-aberta-amostra');
  await page.waitForFunction(()=>document.querySelector('[data-life-action="workshop:room-info"]'),null,{timeout:150000});await click('workshop:room-info');assert.match(await page.locator('.workshop-status').textContent(),/Saída livre/);assert.equal(await page.locator('#phase').textContent(),'Fim do expediente');await shot('sala-apos-fechar');
  await go([{x:-46,z:34.4},{x:-46,z:35.95},{x:-46,z:36.76},{x:-46,z:37.35}],.29);
  r=await read();assert.equal(r.stats.district.inRoom,false);assert.equal(r.stats.district.roofHidden,false);assert.equal(r.stats.district.sampleColor,'e4d7b1');assert.equal(r.life.workshopPreview,null);
 }else await go([{x:-46,z:37.25}],.36);
 await face(Math.PI);
 const holdForward=()=>page.evaluate(async()=>{const t=window.__MARE__.snapshot().time;while(window.__MARE__.snapshot().time<t+1.2)await new Promise(requestAnimationFrame);});
 if(mobile){
  const btn=page.locator('[data-hold="forward"]'),box=await btn.boundingBox();assert.ok(box?.width&&box?.height,'forward touch control is visible');
  const cdp=await page.context().newCDPSession(page);
  try{await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:box.x+box.width/2,y:box.y+box.height/2,id:1}]});assert.ok(await btn.evaluate(b=>b.classList.contains('held')));await holdForward();}
  finally{await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});await cdp.detach();}
  report.doorMovementInput='touch';
 }else{await page.keyboard.down('w');try{await holdForward();}finally{await page.keyboard.up('w');}report.doorMovementInput='keyboard';}
 const guard=await read();assert.equal(guard.stats.district.doorOpen,false);assert.equal(guard.stats.district.inRoom,false);assert.ok(guard.snapshot.z>=36.48&&guard.snapshot.z<36.88);report.closedStop={x:guard.snapshot.x,z:guard.snapshot.z};await shot('porta-fechada');
 await go([{x:-46,z:38.5}],.48);await click('workshop:collect:oficina:1');const paid=await read();assert.equal(paid.life.workshop.kits,1);assert.equal(paid.life.wallet,80);assert.equal(paid.life.workshop.history.length,1);assert.equal(paid.snapshot.motionRevision,revision);
 const motion=await page.evaluate(()=>window.__roomMotion);assert.ok(motion.every(s=>s.dt>0&&s.dx<=4.6*s.dt+.08&&s.rev===revision));report.motion={samples:motion.length,metres:motion.reduce((n,s)=>n+s.dx,0),maxStep:Math.max(...motion.map(s=>s.dx)),maxY:Math.max(...motion.map(s=>s.dy)),revision};
 if(!night){const floor=motion.filter(s=>s.z<35.95);assert.ok(floor.length>5);const diff=Math.max(...floor.map(s=>s.y))-Math.min(...floor.map(s=>s.y));assert.ok(diff<.012);report.motion.levelDelta=diff;}
 await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:90000});const loaded=await read();assert.equal(loaded.life.wallet,80);assert.equal(loaded.life.workshop.kits,1);assert.equal(loaded.life.workshop.order,null);assert.equal(loaded.life.workshop.history.length,1);assert.equal(loaded.stats.surfer.boardDeck,'ede9d9');report.reload={wallet:loaded.life.wallet,kits:loaded.life.workshop.kits,receipt:loaded.life.workshop.history[0].id};assert.deepEqual(errors,[]);assert.deepEqual(warnings,[]);report.ok=true;
}finally{await writeFile(`${art}/browser.json`,JSON.stringify(report,null,2));console.log('RESULT',JSON.stringify(report));await browser.close();await new Promise(r=>host.httpServer.close(r));}
