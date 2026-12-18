import {chromium} from 'playwright';
import assert from 'node:assert/strict';
import {mkdir,writeFile} from 'node:fs/promises';
const out=process.env.ARTIFACTS_DIR||'artifacts/mobility';await mkdir(out,{recursive:true});
const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const url=process.env.TEST_URL||'http://127.0.0.1:4180';
const results=[],errors=[];
const wrap=a=>Math.atan2(Math.sin(a),Math.cos(a));
try{
 const p=await browser.newPage({viewport:{width:850,height:530},hasTouch:true});
 p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('favicon'))errors.push(m.text());});
 await p.goto(`${url}/?qa=1&renderer=webgl`);await p.waitForFunction(()=>window.__MARE__?.stats().frames>3,null,{timeout:60000});
 await p.getByRole('button',{name:'Visual: alto'}).click();await p.getByRole('button',{name:'Explorar a praia'}).click();
 const state=()=>p.evaluate(()=>window.__MARE__.snapshot());
 async function release(){for(const k of ['w','a','d','s'])await p.keyboard.up(k);}
 async function seconds(n){const t=(await state()).time;await p.waitForFunction(t=>window.__MARE__.snapshot().time>=t,t+n,{timeout:30000});}
 async function face(yaw){await release();for(let i=0;i<80;i++){const s=await state(),e=wrap(yaw-s.yaw);if(Math.abs(e)<.07){await release();return;}await p.keyboard.up(e>0?'d':'a');await p.keyboard.down(e>0?'a':'d');await p.waitForTimeout(80);}throw new Error('face timeout');}
 async function walkTo(x,z){await release();for(let i=0;i<180;i++){const s=await state(),distance=Math.hypot(x-s.x,z-s.z),e=wrap(Math.atan2(x-s.x,z-s.z)-s.yaw);if(distance<.7){await release();await seconds(.5);return;}for(const k of ['a','d'])await p.keyboard.up(k);if(Math.abs(e)>.06)await p.keyboard.down(e>0?'a':'d');if(Math.abs(e)<.65)await p.keyboard.down('w');else await p.keyboard.up('w');await p.waitForTimeout(100);}throw new Error(`walk timeout ${JSON.stringify(await state())}`);}
 for(const [kind,x,label] of [['bike',-10,'Montar bicicleta · V'],['skate',-14,'Montar skate · V']]){
  await walkTo(x,12);await face(Math.PI/2);await seconds(.3);const before=await state();
  await p.getByRole('button',{name:label,exact:true}).click();const start=await state();assert.equal(start.mode,kind);assert.ok(Math.hypot(start.x-before.x,start.z-before.z)<.1);
  await p.keyboard.down('w');await seconds(2.5);await p.keyboard.up('w');const moving=await state();assert.ok(moving.speed>1,`${kind} speed ${moving.speed}`);assert.ok(moving.x>start.x+2);
  await p.keyboard.down('a');await p.keyboard.down('w');await seconds(.3);await release();const curved=await state();assert.ok(curved.yaw>moving.yaw);
  await p.screenshot({path:`${out}/${kind}-ride.png`});
  await p.keyboard.down('s');await seconds(2);await release();const braked=await state();assert.ok(braked.speed<.1);
  await p.getByRole('button',{name:'Descer do veículo · V',exact:true}).click();const off=await state();assert.equal(off.mode,'walk');assert.ok(Math.hypot(off.x-braked.x,off.z-braked.z)<.1);
  results.push({kind,mountNoJump:true,speedKmh:moving.speed*3.6,turnRadians:curved.yaw-moving.yaw,braked:braked.speed,dismount:true});console.log('PASS',kind,JSON.stringify(results.at(-1)));
 }
 await p.keyboard.press('f');await seconds(.3);assert.equal((await state()).mode,'paddle');assert.equal(await p.evaluate(()=>window.__MARE__.mobility().active),null);
 await p.keyboard.press('r');await walkTo(-10,12);await face(Math.PI/2);await seconds(.3);
 // The parked bicycle may have moved; use its verified location, never mutate simulation state.
 const bike=await p.evaluate(()=>window.__MARE__.mobility().vehicles.bike);await walkTo(bike.x,bike.z);
 await p.getByRole('button',{name:'Montar bicicleta · V',exact:true}).click();await p.keyboard.down('w');await seconds(1);await p.keyboard.up('w');
 await p.keyboard.press('Escape');const t=(await state()).time;await p.waitForTimeout(300);assert.equal((await state()).time,t);await p.getByRole('button',{name:'Continuar',exact:true}).click();
 await p.keyboard.press('v');for(let i=0;i<80&&(await state()).mode!=='walk';i++)await p.waitForTimeout(100);assert.equal((await state()).mode,'walk');
 // Phone-size actual touch button: mount + hold/release throttle + dismount.
 const at=await state();await p.setViewportSize({width:390,height:844});await p.screenshot({path:`${out}/mobile-mobility.png`});assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth),390);
 await p.getByRole('button',{name:'Montar bicicleta · V',exact:true}).click();const pad=await p.locator('[data-hold="forward"]').boundingBox();const cdp=await p.context().newCDPSession(p);
 await cdp.send('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:1});await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:pad.x+pad.width/2,y:pad.y+pad.height/2}]});await seconds(1);await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
 const touch=await state();assert.ok(touch.speed>.1);await p.getByRole('button',{name:'Descer do veículo · V',exact:true}).click();await p.waitForFunction(()=>window.__MARE__.snapshot().mode==='walk',null,{timeout:20000});
 results.push({pause:true,surfOwnershipTransfer:true,mobileOverflow:false,touchSpeed:touch.speed,sand:await p.evaluate(()=>window.__MARE__.sand()),errors});assert.deepEqual(errors,[]);
 await writeFile(`${out}/browser-results.json`,JSON.stringify(results,null,2));console.log(JSON.stringify(results,null,2));
}finally{await browser.close();}
