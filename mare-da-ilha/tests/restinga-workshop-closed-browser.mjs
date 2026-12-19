// Private/browser QA of the actual game UI. No state setters, fixture placement, or collision bypasses.
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
import {DISTRICT_ROADS} from '../src/beach-district.js';
const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/tmp/chromium',headless:true,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const page=await browser.newPage({viewport:{width:390,height:844},deviceScaleFactor:Number(process.env.TEST_DPR||1)}),errors=[],warnings=[];
page.on('pageerror',e=>{errors.push(e.message);console.log('Page error:',e.message);});page.on('console',m=>{if(m.type()==='warning'&&m.text().includes('THREE.'))warnings.push(m.text());if(m.text().startsWith('DISTRICT QA'))console.log(m.text());});
const art='artifacts/workshop-closed';await mkdir(art,{recursive:true});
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

await page.addInitScript(()=>{if(!localStorage.getItem('mare-da-ilha.island-life.v1'))localStorage.setItem('mare-da-ilha.island-life.v1',JSON.stringify({version:1,day:1,wallet:80,clock:(19*60+5-555)/1.5,claimedJobs:['district-survey:1'],completedJobs:1,workshop:{sequence:1,lastServiceDay:1,kits:0,history:[],order:{id:'oficina:1',sequence:1,day:1,price:30,createdAt:47.8,readyAt:59.8}}}));});
try{
 await page.goto((process.env.TEST_URL||'http://127.0.0.1:5223')+'/?qa=1&renderer=webgl');await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:90000});
 await page.getByRole('button',{name:'Visual: alto'}).click();await page.getByRole('button',{name:'Explorar a praia'}).click();
 const route=DISTRICT_ROADS[0].points;await go([{x:-10,z:12},{x:-15,z:14},{x:-23,z:22},...route.slice(0,6)]);
 const button=page.locator('[data-life-action="workshop:collect:oficina:1"]');assert.match(await button.textContent(),/balcão externo 24h/);assert.equal(await page.locator('[data-life-action="workshop:quote"]').count(),0);
 await button.scrollIntoViewIfNeeded();const b=await button.boundingBox();assert.ok(b.x>=0&&b.x+b.width<=390&&b.y>=0&&b.y+b.height<=844);report.buttonBounds=b;
 await page.screenshot({path:`${art}/retirada-19h-mobile.png`});await click('workshop:collect:oficina:1');
 await page.waitForFunction(()=>document.querySelector('.workshop-status')?.textContent.includes('inventário: 1'));assert.equal((await read()).life.wallet,80);assert.equal((await read()).life.workshop.kits,1);
 await page.screenshot({path:`${art}/retirado-mobile.png`});
 // Walk away normally after closing; no automatic displacement or locked state.
 await go(route.slice(1,5).reverse());const out=await read();assert.equal(out.snapshot.mode,'walk');assert.equal(out.life.atHome,false);assert.equal(out.life.activity,null);report.exit=out.snapshot;
 await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:90000});const final=await read();assert.equal(final.life.wallet,80);assert.equal(final.life.workshop.kits,1);assert.equal(final.life.workshop.history.length,1);assert.equal(final.life.workshop.order,null);report.final=final.life;
 assert.deepEqual(errors,[]);assert.deepEqual(warnings,[]);report.ok=true;report.fixture='Previously paid order loaded at 19:05; no pose fixture or time setter in live gameplay.';
}finally{await writeFile(`${art}/browser.json`,JSON.stringify(report,null,2));console.log(JSON.stringify(report,null,2));await browser.close();}
