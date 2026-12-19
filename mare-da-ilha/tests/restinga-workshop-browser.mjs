// Private/browser QA of the actual game UI. No state setters, fixture placement, or collision bypasses.
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
import {DISTRICT_ROADS} from '../src/beach-district.js';
const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/tmp/chromium',headless:true,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const page=await browser.newPage({viewport:{width:864,height:486},deviceScaleFactor:Number(process.env.TEST_DPR||1)}),errors=[],warnings=[];
page.on('pageerror',e=>{errors.push(e.message);console.log('Page error:',e.message);});page.on('console',m=>{if(m.type()==='warning'&&m.text().includes('THREE.'))warnings.push(m.text());if(m.text().startsWith('DISTRICT QA'))console.log(m.text());});
const art='artifacts/workshop';await mkdir(art,{recursive:true});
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
const click=id=>page.locator(`[data-life-action="${id}"]`).click({timeout:30000});
try{
 await page.goto((process.env.TEST_URL||'http://127.0.0.1:5221')+'/?qa=1&renderer=webgl');await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:90000});
 await page.getByRole('button',{name:'Visual: alto'}).click();await page.getByRole('button',{name:'Explorar a praia'}).click();
 const route=DISTRICT_ROADS[0].points;
 await go([{x:-10,z:12},{x:-15,z:14},{x:-23,z:22},...route.slice(0,6)]);
 await click('district:start');assert.equal((await read()).life.job.kind,'district-survey');
 await page.screenshot({path:`${art}/oficina.png`});
 await go(route.slice(6,9));await click('district:check-nursery');await page.waitForFunction(()=>window.__MARE__.life().job?.collected.includes('viveiro'),null,{timeout:60000});
 await page.screenshot({path:`${art}/viveiro.png`});
 await go(route.slice(9,13));await click('district:check-marker');await page.waitForFunction(()=>window.__MARE__.life().job?.collected.length===2,null,{timeout:60000});
 await page.screenshot({path:`${art}/mirante.png`});
 report.performance=await page.evaluate(async()=>{let prev=performance.now(),samples=[];for(let i=0;i<20;i++){await new Promise(requestAnimationFrame);const now=performance.now();if(i>2)samples.push(now-prev);prev=now;}samples.sort((a,b)=>a-b);return{softwareFrameMedianMs:samples[Math.floor(samples.length/2)],p95Ms:samples[Math.floor(samples.length*.95)]};});
 await go(route.slice(5,12).reverse());await click('district:sign-ledger');await page.waitForFunction(()=>window.__MARE__.life().wallet===110,null,{timeout:60000});
 await click('workshop:quote');
 const quoted=await read();assert.equal(quoted.life.wallet,110);assert.equal(quoted.life.workshop.sequence,0);
 await page.screenshot({path:`${art}/orcamento.png`});
 await click('workshop:confirm:1:1');
 const paid=await read();assert.equal(paid.life.wallet,80);assert.equal(paid.life.workshop.order.id,'oficina:1');
 report.paid={wallet:paid.life.wallet,order:paid.life.workshop.order};
 const durable=await page.evaluate(()=>JSON.parse(localStorage.getItem('mare-da-ilha.island-life.v1')));assert.equal(durable.wallet,80);assert.equal(durable.workshop.order.id,'oficina:1');
 await page.waitForFunction(()=>document.querySelector('.life-wallet')?.textContent==='R$ 80');
 await page.screenshot({path:`${art}/pago-preparando.png`});
 const final=await read();assert.equal(final.life.completedJobs,1);assert.equal(final.life.job,null);report.final=final;
 await page.screenshot({path:`${art}/pago.png`});await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:90000});
 const reload=await read();assert.equal(reload.life.wallet,80);assert.equal(reload.life.workshop.order.id,'oficina:1');assert.equal(reload.life.completedJobs,1);assert.ok(reload.life.claimedJobs.includes('district-survey:1'));report.reloaded={wallet:reload.life.wallet,claimedJobs:reload.life.claimedJobs};
 await page.getByRole('button',{name:'Visual: alto'}).click();await page.getByRole('button',{name:'Explorar a praia'}).click();
 await go([{x:-10,z:12},{x:-15,z:14},{x:-23,z:22},...route.slice(0,6)]);
 await click('workshop:collect:oficina:1');
 const collected=await read();assert.equal(collected.life.wallet,80);assert.equal(collected.life.workshop.kits,1);assert.equal(collected.life.workshop.order,null);report.collected=collected.life.workshop;
 await page.waitForFunction(()=>document.querySelector('.workshop-status')?.textContent.includes('inventário: 1'));
 await page.screenshot({path:`${art}/retirada.png`});
 await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:90000});
 const again=await read();assert.equal(again.life.wallet,80);assert.equal(again.life.workshop.kits,1);assert.equal(again.life.workshop.order,null);assert.equal(again.life.workshop.history.length,1);report.finalReload={wallet:again.life.wallet,workshop:again.life.workshop};
 assert.deepEqual(errors,[]);assert.deepEqual(warnings,[]);report.ok=true;
}finally{await writeFile(`${art}/browser.json`,JSON.stringify(report,null,2));console.log(JSON.stringify(report,null,2));await browser.close();}
