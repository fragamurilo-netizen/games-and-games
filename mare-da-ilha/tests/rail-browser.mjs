// Browser inputs only. The public QA read-only view observes state; it never drives it.
import assert from 'node:assert/strict';
import {chromium} from 'playwright';
import {mkdir,writeFile} from 'node:fs/promises';
const out=process.env.TEST_ARTIFACT_DIR||'artifacts/rail';await mkdir(out,{recursive:true});
const b=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/tmp/chromium',headless:true,
 args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--enable-unsafe-webgpu','--use-vulkan=swiftshader','--enable-features=Vulkan']});
try{for(const backend of (process.env.TEST_RENDERERS||'webgl,webgpu').split(',')){
 const page=await b.newPage({viewport:{width:480,height:350}});page.setDefaultTimeout(135000);
 const errors=[];console.log('abrindo',backend);page.on('pageerror',e=>errors.push(e.message));
 await page.goto((process.env.TEST_URL||'http://127.0.0.1:4297')+'/?qa=1'+(backend==='webgl'?'&renderer=webgl':''));
 await page.waitForFunction(()=>window.__MARE__?.stats().frames>=2);
 const view=await page.evaluate(()=>window.__MARE__.stats().backend);
 assert.equal(view, backend==='webgl'?'WebGL2 (compatibilidade)':'WebGPU');
 console.log('renderer pronto',view);await page.getByRole('button',{name:'Visual: alto'}).click();
 await page.getByRole('button',{name:'Ir direto ao pico'}).click();
 await page.evaluate(()=>{const phaseLog=[];let lastPhase=null;window.railTrace=phaseLog;
  function record(){const s=window.__MARE__.snapshot(),p=window.__MARE__.stats().surfer.phase;
    if(p!==lastPhase){phaseLog.push({phase:p,t:s.time,mode:s.mode,speed:s.speed,x:s.x,z:s.z,pressure:s.railTurn.pressure,rear:s.railTurn.rear});lastPhase=p;}
    requestAnimationFrame(record);}record();});
 await page.keyboard.down('w');await page.keyboard.down('Space');
 await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='ride');
 console.log('takeoff',backend);await page.keyboard.up('Space');
 await page.waitForFunction(()=>window.__MARE__.snapshot().rideTime>=.82);
 await page.keyboard.down('a');await page.waitForFunction(()=>{const s=window.__MARE__.snapshot();return s.railTurn.stage==='drive'&&Math.abs(s.yaw)>.83;});
 await page.keyboard.up('a');await page.waitForFunction(()=>window.__MARE__.snapshot().railTurn.completed.bottom>0);console.log('bottom confirmado',backend);await page.waitForFunction(()=>window.__MARE__.wave().crestDistance<5.9);
 await page.keyboard.down('d');
 await page.waitForFunction(()=>{const r=window.__MARE__.snapshot().railTurn;return r.completed.top||window.__MARE__.snapshot().mode!=='ride';});
 console.log('retorno ao topo',backend);await page.keyboard.up('d');await page.keyboard.up('w');
 const snapshot=await page.evaluate(()=>window.__MARE__.snapshot());
 const trace=await page.evaluate(()=>window.railTrace);console.log(backend,'counts',snapshot.railTurn.completed,'phase',trace.map(x=>x.phase));
 await writeFile(out+'/'+backend+'.json',JSON.stringify({view,trace,snapshot,errors},null,2));
 assert.equal(snapshot.railTurn.completed.bottom,1);assert.equal(snapshot.railTurn.completed.top,1);
 assert.ok(trace.some(x=>x.phase==='bottom-turn-drive')&&trace.some(x=>x.phase==='top-turn-drive'));
 assert.ok(trace.some(x=>x.phase?.startsWith('pop-')));assert.deepEqual(errors,[]);await page.close();
}}finally{await b.close();}
