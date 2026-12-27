// O empacotador incorpora o modelo e a biblioteca para uso sem servidor.
const $=id=>document.getElementById(id)
const video=$('video'), canvas=$('frame'), ctx=canvas.getContext('2d')
const work=document.createElement('canvas'), wc=work.getContext('2d',{willReadFrequently:true})
const bytes=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0))
const objectURL=(data,type)=>URL.createObjectURL(new Blob([data],{type}))
const radians=Math.PI*2
const example='__EXAMPLE__'
let demo=false,playing=false,animation
let lib, runtime, model, busy=false, loaded=false, src='', fileURL='', frames=[], crop, drag, take
let view={x:0,y:0,w:960,h:540}
const points=['start','hit','end']
const lines=[[11,12],[11,13],[13,15],[12,14],[14,16],[11,23],[12,24],[23,24],[23,25],[25,27],[27,31],[24,26],[26,28],[28,32]]
const vector=(p,q)=>[q.x-p.x,q.y-p.y,q.z-p.z]
const center=(p,q)=>({x:(p.x+q.x)/2,y:(p.y+q.y)/2,z:(p.z+q.z)/2})
const unit=v=>{const n=Math.hypot(...v);return n>.001?v.map(x=>x/n):null}
const clamp=(x,a,b)=>Math.min(Math.max(x,a),b)
const message=(text,ok=false)=>{$('message').textContent=text;$('message').classList.toggle('ok',ok)}
const seconds=t=>t.toFixed(2).replace('.',',')+' s'
function controls(){
  document.querySelectorAll('#movement button,#movement input,#movement select').forEach(i=>i.disabled=busy || (!loaded&&!['file','example'].includes(i.id)))
  $('clear').disabled=busy||!crop
  $('analyze').textContent=busy?'Medindo o movimento…':'Extrair movimento'
}
function stop(){
  cancelAnimationFrame(animation)
  video.pause();playing=false;$('review').textContent='Rever em câmera lenta'
}
function invalidate(){
  stop();$('review').hidden=true
  if(fileURL) URL.revokeObjectURL(fileURL)
  fileURL='';frames=[];take=null;$('save').hidden=true;$('metrics').textContent='';$('progress').value=0
}
function draw(){
  ctx.fillStyle='#080a0e';ctx.fillRect(0,0,canvas.width,canvas.height)
  if(!loaded){ctx.fillStyle='#a7adbb';ctx.font='500 28px system-ui';ctx.textAlign='center';ctx.fillText('Selecione um vídeo de treino',480,267);return}
  ctx.drawImage(video,view.x,view.y,view.w,view.h)
  const rect=crop||view
  if(crop){
    ctx.beginPath();ctx.rect(0,0,960,540);ctx.rect(rect.x,rect.y,rect.w,rect.h)
    ctx.fillStyle='rgba(0,0,0,.57)';ctx.fill('evenodd');ctx.strokeStyle='#ffcc60';ctx.lineWidth=3
    ctx.strokeRect(rect.x,rect.y,rect.w,rect.h)
  }
  const pose=frames.reduce((best,f)=>Math.abs(f.t-video.currentTime)<.022 && (!best||Math.abs(f.t-video.currentTime)<Math.abs(best.t-video.currentTime))?f:best,null)
  if(pose?.marks){
    for(const [a,b] of lines){
      const f=pose.marks[a],s=pose.marks[b]
      ctx.lineWidth=4;ctx.strokeStyle=Math.min(f.visibility,s.visibility)>.55?'#51f9d2':'#ffbf43'
      ctx.beginPath();ctx.moveTo(rect.x+rect.w*f.x,rect.y+rect.h*f.y);ctx.lineTo(rect.x+rect.w*s.x,rect.y+rect.h*s.y);ctx.stroke()
    }
    for(const i of new Set(lines.flat())){
      const p=pose.marks[i];ctx.fillStyle=i%2?'#fff':'#ffc234';ctx.beginPath()
      ctx.arc(rect.x+rect.w*p.x,rect.y+rect.h*p.y,5,0,radians);ctx.fill()
    }
  }
  $('clock').value=seconds(video.currentTime);$('time').value=video.currentTime
}
function pt(e){
  const b=canvas.getBoundingClientRect()
  return [clamp((e.clientX-b.left)*960/b.width,view.x,view.x+view.w),clamp((e.clientY-b.top)*540/b.height,view.y,view.y+view.h)]
}
canvas.onpointerdown=e=>{if(loaded&&!busy){drag=pt(e);canvas.setPointerCapture(e.pointerId)}}
canvas.onpointermove=e=>{
  if(!drag)return
  const [x,y]=pt(e),[a,b]=drag;invalidate()
  crop={x:Math.min(a,x),y:Math.min(b,y),w:Math.abs(a-x),h:Math.abs(b-y)}
  draw()
}
canvas.onpointerup=canvas.onpointercancel=()=>{
  drag=null;if(crop&&(crop.w<30||crop.h<60))crop=null;draw();controls()
}
$('clear').onclick=()=>{crop=null;invalidate();draw();controls()}
$('example').hidden=!example
$('example').onclick=()=>{
  $('file').value=''
  openVideo(new Blob([bytes(example)],{type:'video/mp4'}),true)
}
$('file').onchange=()=>openVideo($('file').files[0],false)
function openVideo(file,exampleMode){
  if(!file)return
  loaded=false;demo=exampleMode;crop=null;invalidate();draw();controls()
  if(src)URL.revokeObjectURL(src)
  video.src=src=URL.createObjectURL(file)
}
video.onloadeddata=()=>{
  if(!Number.isFinite(video.duration)||video.duration<.30){message('Escolha um trecho com pelo menos 0,3 s.');return}
  const k=Math.min(960/video.videoWidth,540/video.videoHeight)
  view={x:(960-video.videoWidth*k)/2,y:(540-video.videoHeight*k)/2,w:video.videoWidth*k,h:video.videoHeight*k}
  loaded=true;$('time').max=video.duration;$('start').value=0
  $('end').value=Math.min(1,video.duration).toFixed(3);$('hit').value=(Number($('end').value)*.45).toFixed(2)
  message('Marque início, contato e fim com os botões ou os tempos. Se houver dois atletas, isole um antes da extração.')
  if(demo){
    $('arm').value='left';$('facing').value='1';$('move').value='gancho'
    $('start').value='0.90';$('hit').value='1.067';$('end').value='1.31'
  }
  controls();draw()
  if(demo)analyze()
}
video.onerror=()=>{loaded=false;controls();draw();message('O navegador não conseguiu ler o arquivo. Experimente MP4 com H.264 ou WebM.')}
video.onseeked=draw
for(const key of ['back','time','next','frame'])$(key).addEventListener('pointerdown',stop)
$('review').onclick=async()=>{
  if(playing){stop();return}
  const end=Number($('end').value)
  function tick(){
    if(!playing)return
    draw()
    if(video.currentTime>=end||video.ended){stop();video.currentTime=Number($('hit').value);return}
    animation=requestAnimationFrame(tick)
  }
  try{
    video.playbackRate=.35;video.currentTime=Number($('start').value)
    playing=true;$('review').textContent='Pausar'
    await video.play();tick()
  }catch(err){stop()}
}
$('time').oninput=()=>video.currentTime=Number($('time').value)
$('back').onclick=()=>video.currentTime=Math.max(0,video.currentTime-1/30)
$('next').onclick=()=>video.currentTime=Math.min(video.duration,video.currentTime+1/30)
document.querySelectorAll('[data-point]').forEach(b=>b.onclick=()=>{$(b.dataset.point).value=video.currentTime.toFixed(3);invalidate();draw()})
for(const key of [...points,'arm','facing','move'])$(key).oninput=()=>{invalidate();draw()}
async function engine(photoMode=false){
  if(!lib){
    const moduleURL=objectURL(bytes('__VISION__'),'text/javascript')
    lib=await import(moduleURL)
    runtime={wasmLoaderPath:objectURL(bytes('__LOADER__'),'text/javascript'),wasmBinaryPath:objectURL(bytes('__WASM__'),'application/wasm')}
    model=bytes('__POSE__')
  }
  return lib.PoseLandmarker.createFromOptions(runtime,{baseOptions:{modelAssetBuffer:model,delegate:'CPU'},runningMode:photoMode?'IMAGE':'VIDEO',outputSegmentationMasks:photoMode,numPoses:2,minPoseDetectionConfidence:.45,minPosePresenceConfidence:.45,minTrackingConfidence:.55})
}
function seek(t){
  if(Math.abs(video.currentTime-t)<.0001&&!video.seeking)return Promise.resolve()
  return new Promise((resolve,reject)=>{
    const done=()=>{clearTimeout(timer);video.removeEventListener('seeked',done);resolve()}
    const timer=setTimeout(()=>{video.removeEventListener('seeked',done);reject(Error('O vídeo não respondeu ao avanço por tempo.'))},7000)
    video.addEventListener('seeked',done);video.currentTime=t
  })
}
// De uma pose no espaço da câmera para o referencial do atleta.
// Nenhuma coordenada de rosto, posição da sala ou dado de áudio é gravado.
function directions(res,kick,left,dir){
  if(res.landmarks.length!==1)return null
  const l=res.landmarks[0],p=res.worldLandmarks[0],s=left?0:1
  const important=kick?[23+s,25+s,27+s]:[11+s,13+s,15+s]
  const ids=[11,12,23,24,...important]
  if(ids.some(i=>l[i].visibility<.34||l[i].x<-.06||l[i].x>1.06||l[i].y<-.06||l[i].y>1.06))return null
  const vec=[vector(center(p[23],p[24]),center(p[11],p[12])),vector(p[11],p[12])]
  for(const a of [12,11,24,23]){
    vec.push(vector(p[a],p[a+2]),vector(p[a+2],p[a+4]))
    if(a>20)vec.push(vector(p[a+4],p[a+8]))
  }
  const axes=vec.map(([x,y,z])=>unit([dir*x,-y,-dir*z]))
  if(axes.some(v=>!v||!v.every(Number.isFinite))||axes[0][1]<.27)return null
  return {axes,quality:ids.reduce((a,i)=>a+l[i].visibility,0)/ids.length}
}
function smooth(all){
  let first=all.findIndex(v=>v), last=all.findLastIndex(v=>v)
  if(first<0||first>2||last<all.length-3)throw Error('Não consegui acompanhar o início ou o fim. Reveja o recorte e os tempos.')
  let i=0
  while(i<all.length){
    if(all[i]){i++;continue}
    let a=i
    while(i<all.length&&!all[i])i++
    if(i-a>3)throw Error('O atleta ficou oculto por mais de três amostras. Escolha um trecho sem corte ou sobreposição.')
    const lo=all[Math.max(a-1,first)],hi=all[Math.min(i,last)]
    for(let j=a;j<i;j++){
      const w=(j-a+1)/(i-a+1)
      all[j]=lo.map((v,n)=>unit(v.map((x,k)=>x*(1-w)+hi[n][k]*w))||v)
    }
  }
  return all.map((row,i)=>row.flatMap((v,n)=>{
    const a=all[Math.max(0,i-1)][n],b=all[Math.min(all.length-1,i+1)][n]
    const out=unit(v.map((x,k)=>.6*x+.2*(a[k]+b[k])))||v
    return out.map(x=>Math.round(10000*x)/10000)
  }))
}
async function analyze(){
  const [a,hit,b]=points.map(id=>Number($(id).value))
  invalidate()
  if(points.some(id=>$(id).value==='')||![a,b,hit].every(Number.isFinite)||a<0||b>video.duration+.002||b-a<.299999||b-a>3.000001||hit-a<.06||b-hit<.06){
    message('Marque entre 0,3 e 3 s. Deixe pelo menos 0,06 s antes e depois do contato.');return
  }
  busy=true;controls();message('Abrindo o estimador local de pose…')
  const key=$('move').value, kick=['frontal','circular','lateral'].includes(key)
  const left=$('arm').value==='left',dir=Number($('facing').value)
  const rect=crop||view,x=(rect.x-view.x)/view.w*video.videoWidth,y=(rect.y-view.y)/view.h*video.videoHeight
  const w=rect.w/view.w*video.videoWidth,h=rect.h/view.h*video.videoHeight
  const k=Math.min(1,760/Math.max(w,h));work.width=Math.round(w*k);work.height=Math.round(h*k)
  const n=Math.round((b-a)*30)+1, rows=[]
  let detector,valid=0,confidence=0,multiple=0
  try{
    detector=await engine()
    for(let i=0;i<n;i++){
      const t=Math.min(video.duration-.0002,a+(b-a)*i/(n-1))
      await seek(t)
      wc.drawImage(video,x,y,w,h,0,0,work.width,work.height)
      const res=detector.detectForVideo(work,Math.round((t-a)*1000)+1)
      const pose=directions(res,kick,left,dir)
      if(pose){valid++;confidence+=pose.quality}
      if(res.landmarks.length>1)multiple++
      rows.push(pose?.axes);frames.push({t,marks:pose?res.landmarks[0]:null})
      $('progress').value=(i+1)/n
      message('Medindo a pose · '+(i+1)+' de '+n+' amostras'); draw()
      if(i%4===0)await new Promise(r=>setTimeout(r,1))
    }
    if(multiple>1)throw Error('Encontrei mais de uma pessoa. Recorte o atleta e repita a extração.')
    if(valid/n<.8)throw Error('Somente '+valid+' de '+n+' amostras confiáveis. Centralize um único atleta e mostre os apoios.')
    if(!rows[Math.round((hit-a)/(b-a)*(n-1))])throw Error('O membro ficou oculto no contato. Ajuste o instante ou o recorte.')
    const track=smooth(rows)
    const active=kick?(left?27:18):(left?12:6)
    const travel=Math.max(...track.map(row=>Math.hypot(...row.slice(active,active+6).map((x,i)=>x-track[0][active+i]))))
    if(travel<.22)throw Error('Movimento insuficiente no lado escolhido. Confira o membro e os tempos.')
    take={format:'CPM1',technique:key,side:left?'L':'R',duration:+(b-a).toFixed(4),contact:+((hit-a)/(b-a)).toFixed(5),measured:valid,frames:track}
    const link=$('save')
    fileURL=objectURL(JSON.stringify(take),'application/json')
    link.download=key+'.cpm.json';link.href=fileURL;link.hidden=false;$('review').hidden=false
    $('metrics').textContent=valid+' de '+n+' poses medidas · '+(n-valid)+' preenchidas · visibilidade média de '+Math.round(100*confidence/valid)+'%'
    await seek(hit);draw()
    message('Confira se os pontos acompanham o golpe. Use a barra de tempo para revisar o trecho antes de salvar.',true)
  }catch(err){message('Falha na captura. '+err.message);console.warn(err)}
  finally{detector?.close();busy=false;controls()}
}
$('analyze').onclick=analyze
draw();controls()
