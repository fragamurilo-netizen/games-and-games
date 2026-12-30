// CPS1. Medidas bidimensionais de uma pose frontal com máscara da pessoa.
// A imagem e os pontos não são serializados.
const bodySample='__BODY_SAMPLE__'
const scanCanvas=$('scanCanvas'), pen=scanCanvas.getContext('2d')
const rows={
 shoulder:['Ombros',.17,.395],chest:['Tórax',.128,.309],waist:['Cintura',.108,.31],hips:['Quadris',.14,.322],
 neck:['Pescoço',.052,.14],arm:['Braço',.035,.108],forearm:['Antebraço',.028,.092],
 wrist:['Punho',.018,.059],thigh:['Coxa',.052,.157],calf:['Panturrilha',.035,.11],ankle:['Tornozelo',.02,.07],
 hip_level:['Altura do quadril¹',.393,.565],arm_split:['Ombro até cotovelo²',.41,.66],leg_split:['Quadril até joelho³',.392,.64]
}
let scans=[],bodyURL='',scanning=false
function mode(photo){
  if(busy||scanning)return
  stop()
  $('movement').hidden=photo;$('scan').hidden=!photo
  $('showScan').setAttribute('aria-pressed',String(photo))
  $('showVideo').setAttribute('aria-pressed',String(!photo))
}
$('showScan').onclick=()=>mode(true)
$('showVideo').onclick=()=>mode(false)
$('scanExample').hidden=!bodySample
$('scanExample').onclick=()=>{$('photos').value='';scanFiles([new Blob([bytes(bodySample)],{type:'image/png'})])}
$('photos').onchange=()=>scanFiles([...$('photos').files])
const median=values=>{
  const a=[...values].sort((a,b)=>a-b)
  return (a[Math.floor(a.length/2)]+a[Math.floor((a.length-1)/2)])/2
}
const dist=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y)
const blend=(a,b,t)=>({x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t})
const validRatio=(key,n)=>Number.isFinite(n)&&n>=rows[key][1]&&n<=rows[key][2]
function measureBody(res,photo){
  if(res.landmarks.length!==1||!res.segmentationMasks?.length)throw Error('Isole um único atleta de corpo inteiro.')
  const mask=res.segmentationMasks[0], w=mask.width,h=mask.height
  const m=mask.getAsFloat32Array()
  const inside=(x,y)=>x>=0&&y>=0&&x<w&&y<h&&m[Math.floor(y)*w+Math.floor(x)]>.55
  const pts=res.landmarks[0].map(p=>({x:p.x*w,y:p.y*h,v:p.visibility,z:p.z*w}))
  const pair=i=>blend(pts[i],pts[i+1],.5)
  const S=pair(11), H=pair(23), A=pair(27)
  if([0,11,12,23,24,25,26,27,28].some(i=>pts[i].v<.52||pts[i].y<=1||pts[i].y>=h-2))
    throw Error('Mostre a cabeça, os ombros, os joelhos e os tornozelos.')
  let top=h,base=0
  for(let y=0;y<h;y++){
    let count=0
    for(let x=0;x<w;x++)if(m[y*w+x]>.55)count++
    if(count>=Math.max(3,w*.007)){top=Math.min(top,y);base=y}
  }
  const height=base-top
  if(height<260||top<2||base>h-3||A.y<top+height*.81||S.y<top+height*.09||A.y>base+.02*height)
    throw Error('Afaste a câmera e deixe margem acima da cabeça e abaixo dos pés.')
  if(pts[11].x-pts[12].x<.127*height||Math.abs(S.x-H.x)>.055*height||
    Math.abs(pts[11].y-pts[12].y)>.046*height||Math.abs(pts[11].z-pts[12].z)>.134*height||
    Math.abs(A.x-H.x)>.1*height||!(S.y<H.y&&H.y<A.y))
    throw Error('Fique de frente para a câmera, em pé, com os dois ombros nivelados.')
  const measures={}, sections=[]
  const keep=(key,n)=>{if(validRatio(key,n))measures[key]=n}
  // Uma régua transversal à direção local. A primeira saída da máscara
  // impede que o espaço entre os membros entre na soma.
  function section(p,normal,key){
    if(!inside(p.x,p.y))return
    let ends=[]
    for(const sign of [-1,1]){
      let j=0
      while(j<height*.29&&inside(p.x+normal.x*sign*j,p.y+normal.y*sign*j))j+=.5
      if(j>=height*.29)return
      ends.push({x:p.x+normal.x*sign*j,y:p.y+normal.y*sign*j})
    }
    const n=dist(...ends)/height
    return validRatio(key,n)?{n,ends}:null
  }
  function sample(a,b,at,delta,key,horizontal=false){
    const v=dist(a,b)
    if(v<1)return
    const normal=horizontal?{x:1,y:0}:{x:(b.y-a.y)/v,y:(a.x-b.x)/v}
    const cuts=[]
    for(let i=-3;i<=3;i++){
      const s=section(blend(a,b,at+i*delta),normal,key)
      if(s)cuts.push(s)
    }
    if(cuts.length<4)return
    cuts.sort((a,b)=>a.n-b.n)
    const cut=cuts[Math.floor(cuts.length/2)]
    if(cuts.at(-2).n-cuts[1].n>cut.n*.28)return
    return cut
  }
  function combineCuts(key,parts){
    const cuts=parts.filter(Boolean)
    if(!cuts.length)return
    if(cuts.length===2&&Math.abs(cuts[0].n-cuts[1].n)>.25*Math.max(cuts[0].n,cuts[1].n))return
    keep(key,median(cuts.map(c=>c.n)));sections.push(...cuts.map(c=>c.ends))
  }
  for(const [key,at] of [['neck',-.215],['shoulder',.09],['chest',.415],['waist',.76],['hips',1.05]])
    combineCuts(key,[sample(S,H,at,.015,key,true)])
  const armRatios=[],legRatios=[],limbs={}
  for(let i=0;i<2;i++){
    for(const [first,key,list] of [[11,'arm',armRatios],[23,'thigh',legRatios]]){
      const [a,b,c]=[pts[first+i],pts[first+2+i],pts[first+4+i]]
      // A projeção z de uma só câmera não determina a profundidade do pé.
      // Testamos alinhamento, simetria bilateral e retidão no plano visível.
      const u=dist(a,b),v=dist(b,c)
      if(Math.min(a.v,b.v,c.v)<.62||b.y<=a.y||c.y<=b.y||dist(a,c)<.92*(u+v)||
         Math.min(u,v)<.09*height||Math.abs(c.y-pts[first+5-i].y)>.072*height)continue
      const ratio=u/(u+v)
      if(validRatio(first===11?'arm_split':'leg_split',ratio))list.push(ratio)
      const specs=key==='arm'?[['arm',.67,0],['forearm',.29,1],['wrist',.85,1]]:[['thigh',.56,0],['calf',.37,1],['ankle',.86,1]]
      for(const [label,t,lower] of specs)
        (limbs[label]??=[]).push(sample(lower?b:a,lower?c:b,t,.024,label))
    }
  }
  for(const [key,parts] of Object.entries(limbs))combineCuts(key,parts)
  // Para estimar o ponto de flexão, exigir duas cadeias completas e concordantes.
  for(const [key,ratios] of [['arm_split',armRatios],['leg_split',legRatios]]){
    if(ratios.length===2&&Math.abs(ratios[0]-ratios[1])<.058)keep(key,median(ratios))
  }
  keep('hip_level',(H.y-top)/height)
  if(Object.keys(measures).length<6||!measures.hip_level||!measures.shoulder)
    throw Error('Poucas seções visíveis. Afaste os braços do corpo e separe um pouco os pés.')
  return {photo,measures,pts,sections,w,h}
}
function paintScan(which){
  const shot=scans[which]
  if(!shot){
    scanCanvas.width=620;scanCanvas.height=850
    pen.fillStyle='#a1a9b9';pen.font='23px system-ui';pen.textAlign='center'
    pen.fillText('Escolha uma foto de corpo inteiro',310,421)
    return
  }
  for(const [i,b] of [...$('scanTabs').children].entries())b.setAttribute('aria-pressed',String(i===which))
  const {photo,pts,sections,w,h}=shot
  scanCanvas.width=w;scanCanvas.height=h
  pen.drawImage(photo,0,0,w,h)
  pen.fillStyle='rgba(6,10,17,.19)';pen.fillRect(0,0,w,h)
  function line(a,b,color,width){
    pen.strokeStyle=color;pen.lineWidth=width;pen.beginPath();pen.moveTo(a.x,a.y);pen.lineTo(b.x,b.y);pen.stroke()
  }
  for(const [i,j] of lines)if(Math.min(pts[i].v,pts[j].v)>.52)line(pts[i],pts[j],'#70ead3',h*.002)
  for(const [a,b] of sections)line(a,b,'#ffce62',h*.0035)
  for(const i of new Set(lines.flat()))if(pts[i].v>.52){
    pen.fillStyle='#fff';pen.beginPath();pen.arc(pts[i].x,pts[i].y,h*.0045,0,radians);pen.fill()
  }
}
function consensusBody(shots){
  const measures={}
  for(const key of Object.keys(rows)){
    const values=shots.map(s=>s.measures[key]).filter(Number.isFinite)
    if(!values.length)continue
    const center=median(values)
    const accepted=values.filter(x=>Math.abs(x-center)<(key.endsWith('_split')?.031:center*.12))
    if(accepted.length<=values.length/2)continue
    measures[key]=+median(accepted).toFixed(5)
  }
  return measures
}
async function scanFiles(files){
  if(!files.length||busy||scanning)return
  scanning=true
  for(const el of [$('showVideo'),$('photos'),$('scanExample')])el.disabled=true
  for(const shot of scans)shot.photo.close()
  scans=[];paintScan(-1)
  if(bodyURL)URL.revokeObjectURL(bodyURL)
  const save=$('scanSave'),status=$('scanStatus')
  save.hidden=true;save.removeAttribute('href');$('scanTable').replaceChildren();$('scanTabs').replaceChildren()
  const issues=[]
  let detector
  try{
    if(files.length>4)throw Error('Escolha até quatro fotos.')
    status.textContent='Abrindo o estimador local…'
    detector=await engine(true)
    for(const [i,file] of files.entries()){
      status.textContent='Medindo a foto '+(i+1)+' de '+files.length+'…'
      let photo,output
      try{
        if(file.size>32*1024*1024)throw Error('Use uma foto de até 32 MB.')
        const img=await createImageBitmap(file)
        const k=Math.min(1,1056/Math.max(img.width,img.height))
        work.width=Math.round(img.width*k);work.height=Math.round(img.height*k)
        wc.fillStyle='#343a46';wc.fillRect(0,0,work.width,work.height)
        wc.drawImage(img,0,0,work.width,work.height);img.close()
        photo=await createImageBitmap(work)
        output=detector.detect(work)
        const entry=measureBody(output,photo)
        if(scans.some(s=>JSON.stringify(s.measures)===JSON.stringify(entry.measures)))throw Error('Foto repetida.')
        scans.push(entry);photo=null
        const button=document.createElement('button'),index=scans.length-1
        button.textContent='Foto '+(i+1);button.onclick=()=>paintScan(index)
        $('scanTabs').append(button);paintScan(index)
      }catch(e){issues.push('Foto '+(i+1)+' · '+e.message)}
      finally{photo?.close();output?.close()}
    }
    if(!scans.length)throw Error(issues.join('\n'))
    const measures=consensusBody(scans)
    if(!measures.hip_level||!measures.shoulder||Object.keys(measures).length<6)
      throw Error('Medidas divergentes. Confira se as fotos são da mesma pessoa e repita.')
    const table=$('scanTable')
    for(const [key,n] of Object.entries(measures)){
      const item=document.createElement('div'),num=document.createElement('strong')
      num.textContent=(100*n).toFixed(1).replace('.',',')+'%'
      item.append(rows[key][0],num);table.append(item)
    }
    const note=document.createElement('small')
    note.textContent='Larguras em relação à estatura. ¹ Do topo da cabeça ao quadril. ² Fração do braço até o punho. ³ Fração da perna até o tornozelo.'
    table.append(note)
    const data={format:'CPS1',photos:scans.length,measures}
    bodyURL=objectURL(JSON.stringify(data),'application/json')
    save.href=bodyURL;save.hidden=false
    status.textContent=[Object.keys(measures).length+' proporções · '+scans.length+' de '+files.length+' fotos aceitas',...issues].join('\n')
  }catch(e){status.textContent=e.message}
  finally{
    detector?.close();scanning=false
    for(const el of [$('showVideo'),$('photos'),$('scanExample')])el.disabled=false
  }
}
paintScan(-1)
