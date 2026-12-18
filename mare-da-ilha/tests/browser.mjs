import { chromium } from 'playwright';
import { mkdir,writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
await mkdir('artifacts',{recursive:true});
const browser = await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader',...(process.env.TEST_WEBGPU?['--enable-unsafe-webgpu']:[])]});
const url=process.env.TEST_URL||'http://127.0.0.1:4180';
const results=[];
try{
 for(const mode of ['webgl','auto']){
  const page=await browser.newPage({viewport:{width:1365,height:768}}),errors=[];
  page.on('pageerror',e=>errors.push(e.message));page.on('console',m=>{if(m.type()==='error'&&!m.text().includes('favicon'))errors.push(m.text());});
  await page.goto(`${url}/?qa=1${mode==='webgl'?'&renderer=webgl':''}`);
  await page.waitForFunction(()=>window.__MARE__?.stats().frames>5,null,{timeout:60000});
  const stats=await page.evaluate(()=>window.__MARE__.stats());console.log('Renderer iniciado:',mode,stats.backend);assert.ok(stats.drawCalls>0);if(mode==='webgl')assert.match(stats.backend,/WebGL2/);
  await page.screenshot({path:`artifacts/${mode}-intro.png`});await page.getByRole('button',{name:'Visual: alto'}).click();
  await page.getByRole('button',{name:'Explorar a praia'}).click();
  await page.keyboard.down('w');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='paddle',null,{timeout:60000});await page.keyboard.up('w');
  assert.ok((await page.evaluate(()=>window.__MARE__.snapshot())).z<0);
  await page.keyboard.press('f');await page.keyboard.down('w');await page.keyboard.down('Space');
  await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='ride',null,{timeout:90000});await page.keyboard.up('Space');
  await page.waitForTimeout(1200);await page.screenshot({path:`artifacts/${mode}-ride.png`});
  await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='landed',null,{timeout:60000});await page.keyboard.up('w');
  console.log('Onda concluída no navegador:',mode);const success=await page.evaluate(()=>window.__MARE__.snapshot());assert.ok(success.lastScore>0);
  await page.keyboard.press('Escape');const t=await page.evaluate(()=>window.__MARE__.snapshot().time);await page.waitForTimeout(250);assert.equal(await page.evaluate(()=>window.__MARE__.snapshot().time),t);await page.getByRole('button',{name:'Continuar',exact:true}).click();
  await page.keyboard.press('f');await page.keyboard.down('w');await page.keyboard.down('Space');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='ride',null,{timeout:90000});await page.keyboard.up('Space');await page.keyboard.down('a');await page.waitForFunction(()=>window.__MARE__.snapshot().mode==='wipeout',null,{timeout:45000});await page.keyboard.up('a');await page.keyboard.up('w');
  await page.keyboard.press('r');assert.equal(await page.evaluate(()=>window.__MARE__.snapshot().mode),'walk');
  await page.getByRole('button',{name:'Controles'}).click();await page.getByRole('button',{name:'Entendi. Vamos nessa.'}).click();
  await page.setViewportSize({width:390,height:844});await page.screenshot({path:`artifacts/${mode}-mobile-layout.png`});
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),390);
  const best=await page.evaluate(()=>localStorage.getItem('mare-da-ilha.best.v1'));assert.ok(Number(best)>0);
  await page.reload();await page.waitForFunction(()=>window.__MARE__?.stats().frames>3);assert.equal(await page.evaluate(()=>window.__MARE__.snapshot().best),Number(best));
  results.push({mode,backend:stats.backend,rendered:true,fullLoop:true,score:success.lastScore,errors});assert.deepEqual(errors,[]);await page.close();
 }
 const touch=await browser.newPage({viewport:{width:390,height:844},isMobile:true,hasTouch:true});await touch.goto(`${url}/?qa=1&renderer=webgl`);await touch.waitForFunction(()=>window.__MARE__?.stats().frames>3);await touch.getByRole('button',{name:'Explorar a praia'}).tap();
 const visible=await touch.locator('#touch').isVisible();assert.ok(visible);const pad=await touch.locator('[data-hold="forward"]').boundingBox();const cdp=await touch.context().newCDPSession(touch);await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:pad.x+pad.width/2,y:pad.y+pad.height/2}]});const before=await touch.evaluate(()=>window.__MARE__.snapshot().z);await touch.waitForFunction(z=>window.__MARE__.snapshot().z<z-.5,before);await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});await touch.screenshot({path:'artifacts/touch-layout.png'});results.push({touch:true,visible,movement:true});await touch.close();
 await writeFile('artifacts/browser-results.json',JSON.stringify(results,null,2));console.log(JSON.stringify(results,null,2));
}finally{await browser.close();}
