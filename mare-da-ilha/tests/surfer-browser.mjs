/** Actual entry point and keyboard inputs. No game-state setters. */
import assert from 'node:assert/strict';import {chromium}from'playwright';import{mkdir,writeFile}from'node:fs/promises';
const out=process.env.TEST_ARTIFACT_DIR||'artifacts/surfer-gate';await mkdir(out,{recursive:true});
const b=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/tmp/chromium',headless:true,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--enable-unsafe-webgpu','--use-vulkan=swiftshader','--enable-features=Vulkan']});
const results=[];const base=process.env.TEST_URL||'http://127.0.0.1:4194';
try{for(const backend of(process.env.TEST_RENDERERS||'webgl,webgpu').split(','))for(const quality of(process.env.TEST_QUALITIES||'leve,alto').split(',')){
 const page=await b.newPage({viewport:{width:640,height:420}}),errors=[];page.setDefaultTimeout(180000);page.on('pageerror',e=>errors.push(e.message));page.on('console',e=>{if(e.type()==='error'&&!e.text().includes('favicon'))errors.push(e.text());});
 const id=backend+'-'+quality;console.log('START',id);
 await page.goto(base+'/?qa=1'+(backend==='webgl'?'&renderer=webgl':''));await page.waitForFunction(()=>window.__MARE__?.stats().frames>3);const initial=await page.evaluate(()=>window.__MARE__.stats());assert.equal(initial.backend,backend==='webgl'?'WebGL2 (compatibilidade)':'WebGPU');
 if(quality==='leve')await page.getByRole('button',{name:'Visual: alto'}).click();
 await page.getByRole('button',{name:'Explorar a praia'}).click();await page.keyboard.down('w');const start=await page.evaluate(()=>window.__MARE__.snapshot());await page.waitForFunction(z=>window.__MARE__.snapshot().z<z-1,start.z);await page.keyboard.up('w');
 await page.screenshot({path:`${out}/${id}-walk.png`});
 await page.keyboard.press('f');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='paddle');await page.keyboard.down('w');await page.keyboard.down('Space');
 await page.evaluate(()=>{window.__SURFER_PHASES=[];window.__SURFER_OBSERVER=setInterval(()=>{const a=window.__MARE__.stats().surfer,s=window.__MARE__.snapshot();if(window.__SURFER_PHASES.at(-1)?.phase!==a.phase)window.__SURFER_PHASES.push({phase:a.phase,time:s.time,speed:s.speed,mode:s.mode,x:s.x,z:s.z});},20);});
 await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='ride',null,{timeout:240000});await page.keyboard.up('Space');await page.waitForFunction(()=>window.__MARE__.snapshot().modeTime>.9);await page.screenshot({path:`${out}/${id}-ride.png`});const ride=await page.evaluate(()=>({state:window.__MARE__.snapshot(),stats:window.__MARE__.stats()}));
 await page.keyboard.down('a');await page.waitForFunction(()=>Math.abs(window.__MARE__.snapshot().lean)>.4);await page.screenshot({path:`${out}/${id}-carve.png`});
 await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='wipeout',null,{timeout:180000});await page.keyboard.up('a');await page.keyboard.up('w');await page.waitForFunction(()=>window.__MARE__.snapshot().modeTime>.85);await page.screenshot({path:`${out}/${id}-fall.png`});
 const fall=await page.evaluate(()=>({state:window.__MARE__.snapshot(),stats:window.__MARE__.stats(),phases:window.__SURFER_PHASES}));assert.ok(ride.state.speed>2);assert.ok(fall.state.wipeouts>0);assert.ok(fall.phases.some(p=>p.phase==='paddle'));assert.ok(fall.phases.some(p=>p.phase.startsWith('pop-')));assert.ok(fall.phases.some(p=>p.phase==='carve'));assert.deepEqual(errors,[]);
 await page.keyboard.press('r');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='walk');await page.keyboard.down('w');await page.waitForFunction(()=>window.__MARE__.snapshot().speed>1);await page.keyboard.up('w');
 const adapter=backend==='webgpu'?await page.evaluate(async()=>{const a=await navigator.gpu.requestAdapter();return{vendor:a.info.vendor,architecture:a.info.architecture,fallback:a.info.isFallbackAdapter};}):null;
 results.push({backend:initial.backend,quality,adapter,ride,fall,errors});await writeFile(out+'/results.json',JSON.stringify(results,null,2));console.log('PASS',id,fall.phases);await page.close();
 }}finally{await b.close();}
