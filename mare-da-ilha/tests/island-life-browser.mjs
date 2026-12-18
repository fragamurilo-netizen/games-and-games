// Integrated entry-point test: keyboard/button input; QA is read-only, no setters.
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const page=await browser.newPage({viewport:{width:1365,height:768}}),errors=[];page.on('pageerror',e=>errors.push(e.message));
const snapshot=()=>page.evaluate(()=>window.__MARE__.snapshot()),life=()=>page.evaluate(()=>window.__MARE__.life());
const keys=new Set();
async function controls(wanted=[]){for(const key of [...keys])if(!wanted.includes(key)){await page.keyboard.up(key);keys.delete(key);}for(const key of wanted)if(!keys.has(key)){await page.keyboard.down(key);keys.add(key);}}
async function walk(x,z,epsilon=1.05){
 const until=Date.now()+90000;
 while(Date.now()<until){const s=await snapshot(),dx=x-s.x,dz=z-s.z,d=Math.hypot(dx,dz);if(d<epsilon){await controls([]);await page.waitForTimeout(160);return;}assert.equal(s.mode,'walk',`walking target(${x},${z}) mode=${s.mode} actual=${s.x},${s.z}`);const yaw=Math.atan2(dx,dz),diff=Math.atan2(Math.sin(yaw-s.yaw),Math.cos(yaw-s.yaw));const wanted=[];if(Math.abs(diff)>.08)wanted.push(diff>0?'a':'d');if(Math.abs(diff)<.42)wanted.push('w');await controls(wanted);await page.waitForTimeout(100);}
 await controls([]);throw new Error(`Route timed out (${x},${z}) ${JSON.stringify(await snapshot())}`);
}
async function click(id){await page.locator(`[data-life-action="${id}"]`).click();}
try{
 await mkdir('artifacts',{recursive:true});await page.goto((process.env.TEST_URL||'http://127.0.0.1:4180')+'/?qa=1&renderer=webgl');await page.waitForFunction(()=>window.__MARE__?.stats().frames>5,null,{timeout:90000});
 await page.getByRole('button',{name:'Visual: alto'}).click();await page.getByRole('button',{name:'Explorar a praia'}).click();
 for(const p of[[-10,12],[-15,14],[-27,24.3]])await walk(...p);
 await click('enter-home');assert.equal((await life()).atHome,true);
 await walk(-27,30.5);await walk(-28.2,30.6);await click('rest');const oldDay=(await life()).day;await page.waitForFunction(day=>window.__MARE__.life().day>day,oldDay,{timeout:45000});
 await page.screenshot({path:'artifacts/island-life-home.png'});
 await walk(-26.5,30.7);await walk(-25.5,31.5);await click('save');await walk(-27,28.1);await click('leave-home');assert.equal((await life()).atHome,false);
 for(const p of[[-15,14],[10,11],[21,12]])await walk(...p);await click('job-cleanup');assert.equal((await life()).wallet,0);
 await walk(9,8);await click('collect:linha-dagua');await page.waitForFunction(()=>window.__MARE__.life().job.collected.length===1);
 await walk(31,10.5);await click('collect:restinga');await page.waitForFunction(()=>window.__MARE__.life().job.collected.length===2);
 await walk(40,23);await click('collect:acesso-leste');await page.waitForFunction(()=>window.__MARE__.life().job.collected.length===3);
 await walk(31,10.5);await walk(21,12);await click('deposit-cleanup');await page.waitForFunction(()=>window.__MARE__.life().wallet===80);
 assert.equal((await life()).completedJobs,1);await page.screenshot({path:'artifacts/island-life-job-paid.png'});
 await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>5);assert.equal((await life()).wallet,80);assert.equal((await life()).completedJobs,1);
 await page.getByRole('button',{name:'Explorar a praia'}).click();await page.setViewportSize({width:390,height:844});await page.screenshot({path:'artifacts/island-life-mobile.png'});assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),390);
 assert.deepEqual(errors,[]);const result={entryPoint:'index.html',fixture:false,controls:'keyboard and real buttons, read-only QA',homeEntry:true,rest:true,localSave:true,cleanupRoute:true,payout:80,payoutRestored:true,mobileWidth390:true,errors,stats:await page.evaluate(()=>window.__MARE__.stats())};await writeFile('artifacts/island-life-browser-results.json',JSON.stringify(result,null,2));console.log(JSON.stringify(result,null,2));
}finally{await controls([]);await browser.close();}
