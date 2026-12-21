// Gera arte original para os diálogos. Execute com Node e sharp instalados:
// node tools/content/retratos.cjs [pasta de saída] [números de ficha opcionais]
// A silhueta, os traços e o figurino usam o mesmo cadastro dos modelos 3D.
const fs = require("node:fs")
const path = require("node:path")
const sharp = require("sharp")
const cast = require("../../data/personagens.json")
const out = process.argv[2] || path.join(__dirname, "../../assets/retratos")
const subset = process.argv.slice(3).map(Number)
const expressions = ["neutra", "feliz", "brava", "triste"]

function mix(a,b,t) {
  return "#" + [1,3,5].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-t)+parseInt(b.slice(i,i+2),16)*t).toString(16).padStart(2,"0")).join("")
}
const dark = (c,k=.4) => mix(c,"#211623",k)
const light = (c,k=.4) => mix(c,"#ffddaa",k)
const p = (d,c,a=1) => `<path d="${d}" fill="${c}" opacity="${a}"/>`
const line = (d,c,w=1,a=1) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" opacity="${a}"/>`
const e = (x,y,w,h,c,a=1) => `<ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" fill="${c}" opacity="${a}"/>`
const group = (t,s) => `<g transform="${t}">${s}</g>`
const paint = key => `url(#${key})`
function gradient(key,colors,opts='x1="0" y1="0" x2="1" y2="0"',type="linearGradient") {
  return `<${type} id="${key}" ${opts}>${colors.map((c,i)=>`<stop offset="${i/(colors.length-1)}" stop-color="${c}"/>`).join("")}</${type}>`
}

function portrait(row,expr) {
  const a=row.aparencia, f=a.rosto
  const female=a.sexo==="f", mature=a.idade>=46, elder=a.idade>=60
  const skin=a.pele, hair=a.cabelo_cor, top=a.cor_blusa, accent=a.cor_calca
  const style=a.cabelo, detail=a.marca, curls=["cacheado","crespo"].includes(a.textura)
  const grin=expr==="feliz", mad=expr==="brava", sad=expr==="triste"
  const age=Math.max(0,Math.min(1,(a.idade-32)/38))
  let seed=row.ficha*92821+17
  const rand=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296)
  const ink=dark(skin,.79), shade=dark(skin,.48), glow=light(skin,.32)
  const brow=dark(hair,elder?.56:.29)
  const sky = {orla:"#7397a4",torre:"#8491a7",rio:"#63909b",serra:"#74858f",capital:"#676e8b",campo:"#a8977c"}[row.fundo]
  const lip=mix(skin,"#882f38",female?.57:.37)
  const defs=[
    gradient("sky",[sky,"#e8b795","#facc92"],'x1=".2" y1="0" x2=".75" y2=".75"'),
    gradient("coat",[dark(top,.68),dark(top,.22),top,light(top,.18),dark(top,.42)]),
    gradient("neck",[dark(skin,.62),dark(skin,.36),skin,light(skin,.26)]),
    gradient("skin",[light(skin,.48),light(skin,.21),skin,dark(skin,.33),dark(skin,.58)],'cx=".77" cy=".35" r=".82"',"radialGradient"),
    gradient("lip",[shade,lip,light(lip,.15)]),
    gradient("hair",[dark(hair,.47),hair,light(hair,.12),hair,dark(hair,.42)],'x1=".1" y1=".6" x2=".7" y2=".1"'),
    gradient("curls",[light(hair,.2),hair,dark(hair,.58)],'cx=".73" cy=".2" r=".78"',"radialGradient"),
    gradient("eye",[mix(skin,"#f7e8d0",.63),"#fff0d9",mix(skin,"#f7e8d0",.68)]),
    '<filter id="distance"><feGaussianBlur stdDeviation="7"/></filter>'
  ].join("")
  // Horizonte e reflexos fora de foco.
  let horizon=e(368+rand()*81,100+rand()*62,58,58,"#fff4c9",.85)
  if (["rio","serra","campo"].includes(row.fundo)){
    horizon+=p("M-5 182 L62 132 L177 238 L320 104 L446 207 L532 126 V512 H-5Z","#648485",.69)
    horizon+=p("M-5 142 L118 232 L197 205 L365 329 L518 227 V512 H-5Z","#2d635a",.68)
  }
  if(row.fundo==="capital"){
    horizon+=p("M0 280 H68 V102 H102 V280 H394 V102 H432 V280 H520 V516 H0Z","#ece0cc",.62)
    horizon+=e(443,265,94,49,"#f4eddc",.9)
  }
  if(["torre","orla"].includes(row.fundo))for(let i=0;i<18;i++){
    const x=i*32-20,y=(row.fundo==="torre"?66:173)+rand()*145,w=25+rand()*55
    const c=mix("#466070",sky,rand())
    horizon+=p(`M${x} ${y} h${w} v280 h-${w}z`,c,.73)
    for(let j=0;j<3;j++) horizon+=line(`M${x+4} ${y+10+j*19}h${w*.53}`,"#fff0bf",5,.54)
  }
  if(row.fundo==="orla"||row.fundo==="rio"){
    horizon+=p("M-10 285 H533 V518 H-10Z","#498394")
    for(let i=0;i<20;i++)horizon+=line(`M${340+rand()*110} ${290+rand()*120}h${rand()*110}`,"#ffe6ae",5,.87)
  }
  horizon+=p("M-10 366 Q203 310 537 378 V540 H-10Z","#2c5463",.76)
  for(let i=0;i<65;i++) horizon+=e(rand()*512,230+rand()*190,rand()*13,rand()*8,"#ffdd94",rand()*.84)
  let bg=p("M0 0 H512 V512 H0Z",paint("sky"))+`<g filter="url(#distance)">${horizon}</g>`

  // Tecido, ombros, pescoço e detalhes de costura.
  const hero=paint("coat")
  let wear=p("M-40 540 Q-4 441 39 420 L170 364 Q232 338 289 359 L442 416 Q506 439 546 540Z",hero)
  wear+=p("M0 524 Q49 465 88 452 L52 514 M116 512 L105 431 L157 522 M441 423 L394 514 H407Z",dark(top,.61),.42)
  wear+=line("M28 437 Q82 403 164 380 M432 414 Q491 431 508 491",light(top,.42),4,.71)
  wear+=p("M171 247 Q197 328 147 377 Q157 429 251 452 Q305 445 322 399 Q290 374 299 318Z",paint("neck"))
  wear+=p("M179 292 L298 330 L295 362 Q279 385 259 400 Q219 382 169 331Z",shade,.82)
  wear+=p("M175 343 L244 437 L192 394Z",ink,.24)
  wear+=line("M305 384 Q293 404 268 419",glow,4,.5)
  const collar=["farda","camisa","camisa_curta","camisa_polo"].includes(a.blusa)
  if(collar||detail==="terno"||detail==="jaqueta"){
    const coat=detail==="terno"||detail==="jaqueta", shirt=coat?mix(accent,"#f6eee0",.88):light(top,.14)
    wear+=p("M145 358 L255 435 L308 373 L347 414 L276 535 L208 522 L100 412Z",shirt)
    wear+=p("M145 352 Q181 404 259 431 L207 469 L126 386Z M304 365 L263 431 L318 461 L329 403Z",light(shirt,.09))
    wear+=line("M142 354 L122 389 L206 470 L259 432 L281 530 M308 373 L331 405 L320 462 L264 434",dark(shirt,.45),3,.74)
    if(coat){
      wear+=p("M89 379 L143 349 L251 522 H201 L98 449 L124 429Z M306 366 L371 401 L344 430 L382 446 L297 526 H274Z",hero)
      wear+=line("M143 353 L252 526 M307 373 L276 519",light(top,.32),3)
    }
    if(detail==="terno")wear+=p("M238 437 L277 432 L284 451 L272 467 L285 515 L252 524 L260 463Z",accent)
    else for(let y=458;y<512;y+=34)wear+=e(278,y,4.5,4.5,light(top,.76))
  } else {
    wear+=p("M151 365 Q182 423 256 432 Q296 432 315 389 L333 399 Q323 462 250 461 Q169 456 128 377Z",hero)
    wear+=line("M149 368 Q183 424 256 432 Q295 431 315 391",light(top,.32),4)
    wear+=line("M135 376 Q167 441 254 452 Q304 454 326 394",dark(top,.59),2,.7)
  }
  if(a.blusa==="farda") wear+=p("M49 414 L117 388 L130 404 L62 432Z M342 389 L417 415 L400 427 L335 401Z",accent)
  if(a.estampa_blusa)for(let i=0;i<10;i++){
    const x=14+i*54
    if(detail==="floral")for(let k=0;k<6;k++)wear+=e(x+Math.sin(k)*7,478+i%2*25+Math.cos(k)*7,5,5,accent,.67)
    else wear+=line(`M${x} 469l-6 63`,accent,detail==="pinta"?5:13,.57)
  }
  if(detail==="alianca"||detail==="apito") wear+=line("M150 375 Q247 531 280 477 Q313 430 314 392","#e6bf72",3)+e(277,474,13,15,"#dca347")+e(277,474,8,10,top)
  if(detail==="caneta") wear+=line("M262 437 L272 483 L236 481 L229 443 M258 440 L271 481 L303 476 L299 439","#342636",5)
  if(detail==="toalha"||detail==="avental")wear+=p("M90 398 L122 381 L194 522 H129Z",accent)
  const arm=1+(a.peso-.4)*.45+(a.musculo-.35)*.35
  wear=group(`translate(236 0) scale(${arm} 1) translate(-236 0)`,wear)

  // Cabelo atrás do crânio, com mechas que avançam sobre os ombros.
  let back="",front=""
  const long=["longo","chanel","cacheado","trancas","medio"].includes(style)
  const end=style==="chanel"?339:style==="medio"?309:style==="trancas"?519:446
  if(long){
    back+=p(`M110 ${end} Q127 298 122 157 C125 33 344 20 362 148 Q389 259 378 ${end} L313 ${end-18} L290 282 L190 248 L192 ${end}Z`,paint("hair"))
    if(style!=="trancas") for(let i=0;i<27;i++){
      const x=118+68*rand(), y=end-rand()*43
      back+=line(`M151 142 Q${x-25} 275 ${x} ${y}`,light(hair,.32),.8+rand()*3,rand()*.44)
    }
  }
  if(style==="coque"){
    back+=e(145,102,64,60,paint("hair"))
    for(let j=0;j<14;j++)back+=line(`M${104+3*j} 62 Q${44+9*j} 111 146 154`,light(hair,.19),3,.55)
    if(detail==="caneta")back+=line("M81 62 L202 153","#006382",7)+line("M82 62 L107 81","#d7cdc3",4)
  }

  // Contorno em três quartos, luz quente e sombra fria na têmpora.
  const jaw=182-18*f.mandibula-(a.peso-.4)*28+(female?11:0)
  let face=p(`M145 235 Q124 136 191 91 C245 54 348 74 358 147 L362 195 L356 218 L363 249 Q363 273 348 301 Q343 329 304 350 Q273 363 241 347 L${jaw} 311 Q172 297 165 258Z`,paint("skin"))
  face+=p(`M157 180 L204 151 L195 195 L221 219 L192 243 L226 264 L216 299 L256 345 L${jaw} 308 L167 262Z`,shade,.38)
  face+=p("M185 280 L218 307 L248 341 L307 347 Q279 364 239 345Z",dark(skin,.6),.58)
  face+=p("M228 174 Q257 115 335 133 L349 167 L327 155 L291 177Z",glow,.53)
  face+=p("M224 246 Q244 228 278 239 L256 267 L221 257Z",light(skin,.5),.33)
  face+=p("M305 250 L327 235 L356 236 L347 259Z",glow,.36)
  face+=p("M202 241 Q224 241 235 271 L199 260Z",mix(skin,"#9a3d3b",.69),.29)
  face+=p("M166 211 C126 174 126 251 153 262 Q174 272 181 248Z",dark(skin,.18))
  face+=line("M143 231 Q136 201 153 214 Q165 223 154 235 L164 249",shade,6)
  face+=line("M135 228 C133 194 155 198 168 223",glow,2,.65)
  if(["brincos","argolas"].includes(detail)) face+=line("M150 257 C121 316 188 315 166 259",detail==="argolas"?"#aa6344":"#f1ba63",6)
  if(mature){
    for(let i=0;i<3;i++) face+=line(`M239 ${147+10*i} q39 6 78 0`,shade,1.7,age*.72)
    face+=line("M264 268 Q243 282 242 309 M329 278 Q345 304 331 316 M282 192 L287 180",shade,2,age*.68)
    face+=line("M194 219 l18 3 M192 231 l22 -6 M201 237 l15 -7",ink,1.5,age*.73)
  }
  if(a.barba==="cheia"||a.barba==="rala"){
    face+=p(`M161 212 Q195 282 232 284 Q251 266 295 275 Q338 284 346 274 Q346 326 308 352 Q279 370 240 347 L${jaw} 308Z`,hair,a.barba==="cheia"?.61:.24)
    for(let k=0;k<194;k++){
      const x=194+rand()*134,y=283+rand()*Math.min(54,16+(x-194)*.39)
      face+=line(`M${x} ${y}l${(270-x)*.06} 6`,k%3?hair:light(hair),1.5,.68)
    }
  } else if(a.barba==="cavanhaque"){
    face+=p("M251 291 Q270 277 292 284 L329 283 Q338 308 319 342 Q295 369 267 350 L253 329Z",paint("hair"))
  }

  // Íris, pálpebras e sobrancelhas. Expressões preservam os traços e a pose.
  function eye(x,y,flip){
    const factor=flip?-0.71:1
    const open=(grin?7:mad?8:sad?9:11)*(1-.20*age)*(female?1.14:.95)
    let v=p("M-34 -10 Q-20 -34 21 -23 L32 -6 L19 11 L-22 10Z",shade,.42)
    v+=p(`M-24 0 Q-8 ${-1.72*open} 20 1 Q-3 ${open*1.52} -24 0Z`,paint("eye"))
    if(female)v+=p("M-17 -6 L-34 -10 L-26 -5 L-32 -6 L-20 0Z",ink)
    const u=flip?-3:3
    v+=e(u,-1,open*.79,open*.77,ink)+e(u,-1,open*.67,open*.68,a.olhos_cor)
    v+=e(u,-1,open*.41,open*.47,"#1d1521")+e(u+2*Math.sign(factor),-4,2.1,2.1,"#fff6df",.96)
    v+=p(`M-32 -5 Q-11 ${-2.2*open} 14 -5 L22 2 Q-8 ${-1.55*open} -26 1Z`,ink)
    v+=line(`M-24 -9 Q-8 ${-2.1*open-5} 15 -8`,shade,1.7)
    v+=line(`M-20 4 Q0 ${open*1.38} 17 4`,shade,1.6,.8)
    v+=line("M-22 9 Q-8 18 9 12",ink,2,age*.74+(["olheiras","cansado"].includes(detail)?.24:0))
    const lift=mad?13:sad?-14:grin?-4:0
    const dy=f.sobrancelha_grossa*4-(female?3:0)
    v+=p(`M-39 -16 Q-26 ${-36+lift*.2} 2 ${-30+lift*.58} L25 ${-28+lift} Q29 ${-17+lift+dy} 18 ${-18+lift+dy} L-16 ${-24+lift*.22+dy} Z`,brow)
    if(!flip&&detail==="falha")v+=line("M-9 -33l-4 11",skin,4)
    return group(`translate(${x} ${y}) scale(${factor} 1) rotate(${f.olhos_incl*9})`,v)
  }
  face+=eye(240+f.cabeca_larg*9,219+f.rosto_comp*4,false)+eye(337-f.cabeca_larg*5,216+f.rosto_comp*4,true)
  const nw=1+f.nariz_larg*.27+(female?-.06:.08)
  let nose=p("M0 -45 Q-6 -13 -27 4 L-22 14 Q-7 26 12 15 L22 9Z",shade,.59)
  nose+=p("M0 -46 Q9 -9 23 5 Q25 19 -4 13 L-13 6 L-4 -11Z",light(skin,.23))
  nose+=p("M-25 9 Q-18 3 -7 10 Q-17 10 -19 13Z M10 14 Q17 9 22 11 L18 15Z",ink,.89)
  nose+=line("M1 -30 L7 -4 M9 2 l5 3",light(skin,.65),3,.63)
  if(detail==="nariz")nose+=line("M0 -31l-6 11 4 9",shade,3,.6)
  face+=group(`translate(302 252) scale(${nw} 1)`,nose)
  if(detail==="pinta")face+=e(209,237,3.6,3.6,ink)
  if(detail==="cicatriz")face+=line("M269 325l17 10","#efb99a",3)
  if(detail==="sardas"||detail==="acne")for(let i=0;i<26;i++)face+=e(222+rand()*128,238+rand()*24,1+rand(),1.5,shade,.69)

  // Lábios e sulco do queixo.
  const lift=grin?-12:sad?10:mad?5:3
  let lips=p(`M-36 ${lift} Q-12 -11 0 -6 Q8 -10 29 ${lift} Q-2 10 -36 ${lift}Z`,paint("lip"))
  lips+=p(`M-34 ${lift} Q0 ${grin?12:3} 28 ${lift} Q-4 ${grin?34:mad?11:22} -34 ${lift}Z`,light(lip,.23))
  lips+=line(`M-36 ${lift} Q-6 ${grin?13:mad?-1:3} 30 ${lift}`,ink,2.7)
  if(grin){
    lips+=p("M-35 -11 Q-4 2 28 -11 Q-2 17 -35 -11Z","#fff2d6")
    if(detail==="aparelho")lips+=line("M-26 -6 Q0 3 20 -6","#878998",2)
  }
  lips+=line(`M-14 ${grin?14:7}l15 1`,light(lip,.58),2,.69)
  lips+=line("M-19 23 Q-7 19 8 23",shade,3,.75)
  lips+=line(`M-39 ${lift-4} l1 9`,ink,2,.53)
  face+=group(`translate(294 293) scale(${1+.22*f.boca_larg} ${1+.27*f.labios+(female?.12:0)})`,lips)
  if(["bigode","cheia","cavanhaque"].includes(a.barba))face+=p("M252 292 Q268 264 295 274 Q311 268 332 286 L330 294 L296 282 Q276 290 252 292",paint("hair"))
  if(a.oculos){
    face+=line("M149 208 L200 213 M279 213 Q292 206 309 211",a.cor_oculos,6)
    for(const [x,size] of [[198,1],[306,.74]]){
      const rim="M0 -3 Q33 -10 77 -5 Q87 35 51 39 Q0 44 0 -3Z"
      face+=group(`translate(${x} 202) scale(${size} 1)`,p(rim,"#bcddf0",.14)+line(rim,a.cor_oculos,5)+line("M10 8l11 -8 M18 10l13 -10","#ffeacc",2,.63))
    }
  }

  // Implantação, mechas, fios brancos, tranças e acessórios.
  if(style==="careca"){
    front+=p("M139 213 Q111 115 206 87 Q163 136 182 215 L163 200Z",paint("hair"))
  } else {
    const close=["raspado","militar"].includes(style)
    const cut=close?"M141 204 C108 96 190 55 263 58 Q351 58 359 146 Q314 101 237 134 L207 131 Q189 199 167 217 L162 197Z":
      "M143 212 C83 123 156 44 233 45 C312 24 378 81 363 154 Q331 99 275 115 Q257 129 208 133 L184 186 L173 226 L161 204Z"
    front+=p(cut,paint("hair"),style==="raspado"?.76:1)
    if(curls&&style!=="raspado"){
      const size=close?7:style==="coque"?14:23
      for(let i=0;i<148;i++){
        const ang=-.22+rand()*3.62
        const r=.7+rand()*.3
        const x=245+115*Math.cos(ang)*r,y=153-95*Math.sin(ang)*r
        if(x>188&&y>136)continue
        const radius=size*(.54+rand()*.61)
        front+=e(x,y,radius,radius*.95,paint("curls"),.92)
        front+=line(`M${x-radius*.58} ${y}q${radius*.56} ${-radius*1.4} ${radius*1.17} ${-.3*radius}`,light(hair,.47),1.3,.34)
      }
    } else if(style!=="raspado") {
      for(let i=0;i<27;i++){
        const t=rand()
        front+=line(`M${155+t*30} ${184-t*52} Q${124+t*36} ${37+t*75} ${273+t*54} ${60+t*39}`,light(hair,.35),.7+rand()*3,rand()*.57)
      }
    }
    if(style==="topete"||style==="medio"){
      front+=p("M151 109 Q169 25 310 55 Q365 50 371 102 Q340 83 326 110 Q239 153 151 109Z",paint("hair"))
      for(let i=0;i<9;i++)front+=line(`M183 ${83+i*4} Q242 ${104+i*7} 339 ${69+i*2}`,light(hair,.25),3,.56)
    }
    if(style==="trancas"||detail==="trancas_altas"){
      for(let i=0;i<6;i++){
        front+=line(`M${154+8*i} 159 Q169 ${72+i*5} ${220+24*i} 66`,light(hair,.2),4)
        if(style==="trancas") for(let k=0;k<24;k++){
          const x=(i<4?128+i*10:331+i*10)+Math.sin(k*.42+i)*8
          front+=e(x,201+k*15,10,14,paint("curls"))
        }
      }
    }
    if(detail==="mecha")front+=p("M245 58 Q188 84 177 163 Q164 113 199 71Z","#dfdddb")
    if(detail==="temporas"||detail==="toalha")front+=line("M163 184 Q158 152 175 138","#b4aba1",7)
    if(a.chapeu==="bone")front+=p("M129 179 Q102 55 235 54 Q355 44 364 123 Q443 99 461 146 Q390 125 316 146 Q213 134 129 179Z",paint("coat"))
  }

  const width=1+f.cabeca_larg*.1+(a.peso-.41)*.18+(female?-.025:.015)
  const height=1+f.rosto_comp*.088
  const bust=group(`translate(248 240) scale(${width} ${height}) translate(-248 -240)`,back+face+front)
  return `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><defs>${defs}</defs>${bg}${wear}${bust}</svg>`
}

async function main() {
  fs.mkdirSync(out,{recursive:true})
  for(const row of cast){
    if(subset.length&&!subset.includes(row.ficha))continue
    for(const expr of expressions) {
      const svg=portrait(row,expr)
      await sharp(Buffer.from(svg),{density:144}).resize(512,512).removeAlpha()
        .png({compressionLevel:7}).toFile(path.join(out,row.id+"_"+expr+".png"))
    }
  }
}
main().catch(error=>{console.error(error);process.exitCode=1})
