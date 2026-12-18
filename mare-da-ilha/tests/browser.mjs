import { chromium } from 'playwright';
import { mkdir,writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
await mkdir('artifacts',{recursive:true});
const browser = await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader',...(process.env.TEST_WEBGPU?['--enable-unsafe-webgpu','--use-vulkan=swiftshader','--enable-features=Vulkan']:[])]});
const artifactDir=process.env.TEST_ARTIFACT_DIR||'artifacts';await mkdir(artifactDir,{recursive:true});
const url=process.env.TEST_URL||'http://127.0.0.1:4180';
const results=[];
try{
 for(const mode of (process.env.TEST_RENDERERS||'webgl,auto').split(',')){
  const page=await browser.newPage({viewport:{width:900,height:570}}),errors=[];
  page.on('pageerror',e=>errors.push(e.message));page.on('console',m=>{if(m.type()==='error'&&!m.text().includes('favicon'))errors.push(m.text());});
  await page.goto(`${url}/?qa=1${mode==='webgl'?'&renderer=webgl':''}`);
  await page.waitForFunction(()=>window.__MARE__?.stats().frames>5,null,{timeout:60000});
  const stats=await page.evaluate(()=>window.__MARE__.stats());
  assert.equal(await page.evaluate(()=>window.__MARE__.crowd().length),6);console.log('Renderer iniciado:',mode,stats.backend);assert.ok(stats.drawCalls>0);if(mode==='webgl')assert.match(stats.backend,/WebGL2/);
  await page.screenshot({path:`${artifactDir}/${mode}-intro.png`});await page.getByRole('button',{name:'Visual: alto'}).click();
  await page.getByRole('button',{name:'Explorar a praia'}).click();
  await page.keyboard.down('w');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='paddle',null,{timeout:60000});await page.keyboard.up('w');
  assert.ok((await page.evaluate(()=>window.__MARE__.snapshot())).z<0);
  await page.keyboard.press('f');await page.keyboard.down('w');await page.keyboard.down('Space');
  await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='ride',null,{timeout:90000});await page.keyboard.up('Space');
  await page.waitForTimeout(1200);await page.screenshot({path:`${artifactDir}/${mode}-ride.png`});
  await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='landed',null,{timeout:60000});await page.keyboard.up('w');
  console.log('Onda concluída no navegador:',mode);const success=await page.evaluate(()=>window.__MARE__.snapshot());assert.ok(success.lastScore>0);
  await page.keyboard.press('Escape');const t=await page.evaluate(()=>window.__MARE__.snapshot().time);await page.waitForTimeout(250);assert.equal(await page.evaluate(()=>window.__MARE__.snapshot().time),t);await page.getByRole('button',{name:'Continuar',exact:true}).click();
  await page.keyboard.press('f');await page.keyboard.down('w');await page.keyboard.down('Space');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='ride',null,{timeout:90000});await page.keyboard.up('Space');await page.keyboard.down('a');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='wipeout',null,{timeout:45000});await page.keyboard.up('a');await page.keyboard.up('w');
  await page.keyboard.press('r');assert.equal(await page.evaluate(()=>window.__MARE__.snapshot().mode),'walk');
  await page.getByRole('button',{name:'Controles'}).click();await page.getByRole('button',{name:'Entendi. Vamos nessa.'}).click();
  await page.setViewportSize({width:390,height:844});await page.screenshot({path:`${artifactDir}/${mode}-mobile-layout.png`});
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),390);
  const best=await page.evaluate(()=>localStorage.getItem('mare-da-ilha.best.v2'));assert.ok(Number(best)>0);
  await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>3);assert.equal(await page.evaluate(()=>window.__MARE__.snapshot().best),Number(best));
  await page.goto(`${url}/?qa=1&dayPreview=1220${mode==='webgl'?'&renderer=webgl':''}`);await page.waitForFunction(()=>window.__MARE__?.stats().frames>5);
  assert.match(await page.locator('#island-time').textContent(),/^20:/);await page.screenshot({path:`${artifactDir}/${mode}-night.png`});
  const adapter=stats.backend==='WebGPU'?await page.evaluate(async()=>{const a=await navigator.gpu?.requestAdapter();return a?{vendor:a.info.vendor,architecture:a.info.architecture,fallback:a.info.isFallbackAdapter}:null;}):null;
  results.push({mode,backend:stats.backend,adapter,rendered:true,fullLoop:true,score:success.lastScore,errors});assert.deepEqual(errors,[]);await page.close();
 }
 const touch=await browser.newPage({viewport:{width:390,height:844},isMobile:true,hasTouch:true});await touch.goto(`${url}/?qa=1&renderer=webgl`);await touch.waitForFunction(()=>window.__MARE__?.stats().frames>3);await touch.getByRole('button',{name:'Explorar a praia'}).tap();
 const visible=await touch.locator('#touch').isVisible();assert.ok(visible);await touch.getByRole('button',{name:'Visual: alto'}).tap();const pad=await touch.locator('[data-hold="forward"]').boundingBox();const cdp=await touch.context().newCDPSession(touch);await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:pad.x+pad.width/2,y:pad.y+pad.height/2}]});const before=await touch.evaluate(()=>window.__MARE__.snapshot().z);await touch.waitForFunction(z=>window.__MARE__.snapshot().z<z-.5,before);await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});await touch.waitForFunction(()=>!document.querySelector('[data-hold="forward"]').classList.contains('held'));await touch.waitForFunction(()=>window.__MARE__.snapshot().speed<.1);await touch.screenshot({path:`${artifactDir}/touch-layout.png`});results.push({touch:true,visible,movement:true});await touch.close();
 await writeFile(`${artifactDir}/browser-results.json`,JSON.stringify(results,null,2));console.log(JSON.stringify(results,null,2));
}finally{await browser.close();}
