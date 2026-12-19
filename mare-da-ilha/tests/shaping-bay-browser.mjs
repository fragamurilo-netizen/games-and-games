// Private/browser QA of the actual game UI. No state setters, fixture placement, or collision bypasses.
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
import {DISTRICT_ROADS} from '../src/beach-district.js';

const gpu=process.env.TEST_GPU==='1',night=process.env.TEST_NIGHT==='1',mobile=process.env.TEST_MOBILE==='1';
const args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'];
if(gpu)args.push('--enable-unsafe-webgpu','--use-vulkan=swiftshader','--enable-features=Vulkan');
const {preview}=await import('vite');const host=await preview({preview:{host:'127.0.0.1',port:0,strictPort:false}});const base='http://127.0.0.1:'+host.httpServer.address().port;
const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/tmp/chromium',headless:true,args});
const page=await browser.newPage({viewport:mobile?{width:390,height:690}:{width:672,height:400},deviceScaleFactor:1,hasTouch:mobile}),errors=[],warnings=[];
page.on('pageerror',e=>{errors.push(e.message);console.log('Page error:',e.message);});page.on('console',m=>{if(m.type()==='warning'&&m.text().includes('THREE.'))warnings.push(m.text());if(m.text().startsWith('DISTRICT QA'))console.log(m.text());});
const art='artifacts/bancada/'+[gpu?'webgpu':'webgl',night?'night':'day',mobile?'phone':'desktop'].join('-');await mkdir(art,{recursive:true});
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
await page.addInitScript(({night})=>{if(!localStorage.getItem('mare-da-ilha.island-life.v1'))localStorage.setItem('mare-da-ilha.island-life.v1',JSON.stringify({version:1,day:1,wallet:80,clock:night?510:60,claimedJobs:['district-survey:1'],completedJobs:1,workshop:{sequence:1,lastServiceDay:1,kits:0,history:[],order:{id:'oficina:1',sequence:1,day:1,price:30,createdAt:34,readyAt:46}}}));},{night});
try{
 await page.goto(base+'/?qa=1'+(gpu?'':'&renderer=webgl'));await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:120000});
 const backend=(await read()).stats.backend;assert.ok(gpu?backend==='WebGPU':backend.startsWith('WebGL2'));report.backend=backend;
 await page.getByRole('button',{name:'Visual: alto'}).click();await page.getByRole('button',{name:'Explorar a praia'}).click();
 if(mobile){
  const held=page.locator('[data-hold="forward"]'),bb=await held.boundingBox();assert.ok(bb);
  const before=(await read()).snapshot,c=await page.context().newCDPSession(page),finger={x:bb.x+bb.width/2,y:bb.y+bb.height/2,id:1};
  try{await c.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[finger]});await page.waitForFunction(([x,z])=>{const a=window.__MARE__.snapshot();return Math.hypot(a.x-x,a.z-z)>.28;},[before.x,before.z],{timeout:15000});}
  finally{await c.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});await c.detach();}
  const after=(await read()).snapshot;report.touchForwardMetres=Math.hypot(after.x-before.x,after.z-before.z);
 }
 const route=DISTRICT_ROADS[0].points,bay=DISTRICT_ROADS.find(r=>r.id==='acesso-bancada').points;
 await go([{x:-10,z:12},{x:-15,z:14},{x:-23,z:22},route[0]]);
 await click('enter-home');assert.equal((await read()).life.atHome,true);await click('leave-home');assert.equal((await read()).life.atHome,false);
 await go(route.slice(1,6));await click('workshop:collect:oficina:1');assert.equal((await read()).life.workshop.kits,1);
 await go(bay.slice(1),.48);
 const selector=night?'workshop:bench-info':'workshop:paint:1:1:enseada';await page.locator(`[data-life-action="${selector}"]`).waitFor({timeout:20000});
 await page.locator(`[data-life-action="${selector}"]`).scrollIntoViewIfNeeded();const b=await page.locator(`[data-life-action="${selector}"]`).boundingBox(),size=page.viewportSize();assert.ok(b.x>=-.5&&b.y>=-.5&&b.x+b.width<=size.width+.5&&b.y+b.height<=size.height+.5);report.button=b;
 if(!night){
   const bounds=await page.locator('.life-actions .paint-swatch').evaluateAll(els=>els.map(el=>{const r=el.getBoundingClientRect(),p=el.closest('.island-life').getBoundingClientRect();return {name:el.textContent,y:r.y,h:r.height,visible:r.top>=p.top&&r.bottom<=p.bottom&&r.right<=p.right&&r.left>=p.left};}));
   assert.equal(bounds.length,3);assert.ok(bounds.every(x=>x.visible&&x.h>=44));assert.ok(bounds.every(x=>Math.abs(x.y-bounds[0].y)<1));report.swatchBounds=bounds;
 }
 await page.screenshot({path:`${art}/bancada.png`});
 if(night){assert.equal(await page.locator('[data-life-action^="workshop:paint:"]').count(),0);await click(selector);assert.match(await page.locator('.workshop-status').textContent(),/fechada.*Volte às 08h/);}
 else {assert.equal(await page.locator('[data-life-action^="workshop:paint:"]').count(),3);await click(selector);await page.waitForFunction(()=>window.__MARE__.stats().surfer.boardDeck==='326e77');assert.match(await page.locator('.life-feedback').textContent(),/Enseada/);}
 const end=await read();assert.equal(end.life.workshop.kits,night?1:0);assert.equal(end.life.wallet,80);assert.equal(end.life.workshop.history.length,1);assert.equal(end.life.job,null);assert.equal(end.life.championship,null);report.finish={minute:await page.locator('#island-time').innerText(),deck:end.stats.surfer.boardDeck,kits:end.life.workshop.kits};
 await page.screenshot({path:`${art}/resultado.png`});await go([bay[2],bay[1],route[5]],.65);assert.equal(await page.locator('[data-life-action^="workshop:paint:"]').count(),0);
 await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:120000});const saved=await read();assert.equal(saved.life.wallet,80);assert.equal(saved.life.workshop.kits,night?1:0);assert.equal(saved.stats.surfer.boardDeck,night?'ede9d9':'326e77');report.reload={wallet:saved.life.wallet,kits:saved.life.workshop.kits,deck:saved.stats.surfer.boardDeck};assert.deepEqual(errors,[]);assert.deepEqual(warnings,[]);report.ok=true;
}finally{await writeFile(`${art}/browser.json`,JSON.stringify(report,null,2));console.log('RESULT',JSON.stringify({ok:report.ok,backend:report.backend,finish:report.finish,errors,warnings}));await browser.close();await new Promise(r=>host.httpServer.close(r));}
