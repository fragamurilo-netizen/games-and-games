/** Optional actual before/after visual test. All game interactions use normal inputs. */
import assert from 'node:assert/strict';
import { mkdir, writeFile } from 'node:fs/promises';
import { chromium } from 'playwright';
const path = process.env.TEST_ARTIFACT_DIR || 'artifacts/v03';
await mkdir(path,{recursive:true});
const args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'];
if(process.env.TEST_WEBGPU)args.push('--enable-unsafe-webgpu','--use-vulkan=swiftshader','--enable-features=Vulkan');
const b=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args});
const root=process.env.TEST_URL||'http://127.0.0.1:4180';
const before=process.env.TEST_BEFORE_URL;
const runs=before?[['antes',before],['depois',root]]:[['depois',root]];
const result=[];
try{
  for(const [revision,base]of runs){
    const p=await b.newPage({viewport:{width:940,height:600}}),errors=[];
    p.on('pageerror',e=>errors.push(e.message));
    p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('favicon'))errors.push(m.text());});
    for(const [label,time,land]of [['praia-manha',570,false],['pico-tarde',1025,true]]){
      await p.goto(base+'/?qa=1&dayPreview='+time+(process.env.TEST_FORCE_WEBGL?'&renderer=webgl':''));
      await p.waitForFunction(()=>window.__MARE__?.stats().frames>15,null,{timeout:45000});
      if(land){await p.getByRole('button',{name:'Ir direto ao pico'}).click();await p.waitForFunction(()=>window.__MARE__?.snapshot().mode==='paddle');}
      await p.screenshot({path:`${path}/${revision}-${label}.png`});
      const stats=await p.evaluate(()=>window.__MARE__.stats());
      assert.ok(stats.drawCalls>0);assert.deepEqual(errors,[]);
      result.push({revision,label,time:await p.locator('#island-time').textContent(),stats});
    }
    if(revision==='depois'){
      await p.getByRole('button',{name:'Visual: alto'}).click();
      await p.keyboard.down('w');await p.keyboard.down('Space');
      await p.waitForFunction(()=>window.__MARE__?.snapshot().mode==='ride',null,{timeout:120000});await p.keyboard.up('Space');
      await p.waitForFunction(()=>window.__MARE__?.stats().wakeInstances>0,null,{timeout:35000});
      await p.screenshot({path:`${path}/depois-surf-rastro.png`});
      const wake=await p.evaluate(()=>window.__MARE__.stats());
      await p.waitForFunction(()=>window.__MARE__?.snapshot().lastRun?.success===true,null,{timeout:90000});await p.keyboard.up('w');
      const data=await p.evaluate(async()=>{const s=window.__MARE__.snapshot(),r=window.__MARE__.stats();const a=r.backend==='WebGPU'?await navigator.gpu?.requestAdapter():null;return{r,run:s.lastRun,adapter:a?{vendor:a.info.vendor,architecture:a.info.architecture,fallback:a.info.isFallbackAdapter}:null};});
      assert.ok(data.run.score>40);assert.ok(wake.wakeInstances>0);assert.deepEqual(errors,[]);
      result.push({revision,label:'surf-tarde',...data,wakeInstances:wake.wakeInstances});
    }
    await p.close();
  }
  await writeFile(`${path}/coastal-browser-results.json`,JSON.stringify(result,null,2));console.log(JSON.stringify(result,null,2));
}finally{await b.close();}
