import { DISTRICT_NAME, DISTRICT_PLACES, DISTRICT_ROADS } from './beach-district.js';
import './style.css';
import {ROOM,openRoom,inWorkshopRoom,closedDoorBlocks,shopWalkHeight} from './workshop-room.js';
import { FINISHES } from './restinga-workshop.js';
import { createScene } from './scene.js';
import { createState, STEP, step, resetToShore, retryAtLineup, hintFor, placeOnFoot } from './simulation.js';
import { createInput } from './input.js';
import { createAudio } from './audio.js';
import { DAY_LENGTH, WORLD, LANDMARKS, coastDistance, dayAt, bathymetryAt, pavedPathAt, terrainHeight, waveAt } from './world.js';
import { createIslandLife, stepIslandLife, interactIslandLife, transactWorkshop, saveIslandLife, cancelLifeHeat, isHeatRunning, getLifeObjective, settleIslandCup, LIFE_PLACES, LIFE_SAVE_KEY } from './island-life.js';
import { createIslandLifeUI } from './island-life-ui.js';
import { createIslandLifeScene } from './island-life-scene.js';
import { createMobilityState, nearestMobility, mountMobility, requestDismount, updateMobility, mobilityHint } from './mobility.js';
import { createMobilityVisuals } from './mobility-visuals.js';
import { createSandTrailState, updateSandTrails } from './sand-trails.js';
import { createIslandCrowd, stepIslandCrowd, getCrowdPoses } from './island-crowd.js';
import { createIslandCrowdView } from './island-crowd-view.js';
import { isCupRunning, requestCupWave, stepCup } from './surf-championship.js';


const app=document.querySelector('#app');
app.innerHTML=`
 <canvas id="world" aria-label="Ilha 3D e jogo de surf"></canvas>
 <div class="vignette" aria-hidden="true"></div>
 <header class="topbar"><a class="brand" href="#" aria-label="Maré da Ilha"><span class="brandmark">≈</span><span>MARÉ <small>DA ILHA</small></span></a><div class="place">PRAIA DO FAROL <span>23° S · <b id="island-time">09:15</b></span></div><button id="pause" class="quiet" aria-label="Pausar jogo">Ⅱ</button></header>
 <main id="intro" class="intro"><p class="eyebrow">UMA ILHA. SUA PRÓXIMA ONDA.</p><h1>Entre no<br>ritmo do mar.</h1><p class="lede">Deixe a areia para trás. Reme até o pico,<br>encontre a crista e desenhe sua linha.</p><div class="intro-actions"><button id="start" class="primary">Explorar a praia <span>↗</span></button><button id="quick-start" class="outline">Ir direto ao pico</button></div><div class="intro-footer"><span>01 / PRAIA DO FAROL</span><span>BASE JOGÁVEL · 0.4</span></div></main>
 <section id="hud" class="hud hidden" aria-label="Painel de surf"><div class="session"><div class="eyebrow" id="mode">NA AREIA</div><div class="score"><span id="score">0</span><small>PTS</small></div><div class="session-meta">MELHOR <b id="best">0</b><i></i><span id="speed">0 km/h</span></div><div class="balance-wrap"><span>EQUILÍBRIO</span><div class="balance-track"><div id="balance"></div></div></div></div><div id="notice" class="notice"></div><div class="minimap-wrap"><canvas id="minimap" width="170" height="170" aria-label="Mapa da ilha e sua posição"></canvas><span id="map-area">PRAIA DO FAROL</span></div></section>
 <div id="guide" class="guide hidden"><div class="wave-icon">≈</div><div><strong id="phase">Encontre a próxima onda</strong><p id="hint"></p></div><button id="retry" title="F: ir ao pico">Pico ↗</button></div>
 <button id="mobility" class="mobility-button hidden"></button>
 <footer class="footer"><span id="backend">PREPARANDO O MAR…</span><div><button id="camera">Câmera <kbd>C</kbd></button><button id="sound">Som desligado</button><button id="quality">Visual: alto</button><button id="help">Controles <kbd>H</kbd></button></div></footer>
 <div id="touch" class="touch hidden"><div class="dpad"><button data-hold="left" aria-label="Virar esquerda">◀</button><button data-hold="forward" aria-label="Caminhar ou remar">↑</button><button data-hold="right" aria-label="Virar direita">▶</button><button data-hold="back" aria-label="Frear ou recuar">↓</button></div><button data-hold="pop" class="pop">SUBIR<br><small>NA ONDA</small></button></div>
 <section id="pause-panel" class="modal hidden" role="dialog" aria-modal="true" aria-label="Jogo pausado"><div class="modal-card"><p class="eyebrow">SEM PRESSA</p><h2>O mar espera.</h2><p>O jogo está pausado.</p><button id="resume" class="primary">Continuar</button><button id="return" class="outline">Voltar à praia</button><button id="menu" class="text-btn">Menu inicial</button></div></section>
 <section id="help-panel" class="modal hidden" role="dialog" aria-modal="true" aria-label="Como jogar"><div class="modal-card help-card"><p class="eyebrow">LEIA O MAR</p><h2>A primeira onda.</h2><ol><li><b>Saia da areia.</b> W / ↑ caminha ou rema; A D / ← → viram a prancha. S / ↓ reduz a velocidade também em pé na prancha.</li><li><b>Encontre o pico.</b> Reme para as duas boias amarelas. Se preferir, F começa lá.</li><li><b>Olhe para a ilha.</b> Vire a prancha em direção à praia. Segure W + Espaço: você sobe quando a crista passa.</li><li><b>Desenhe sua linha.</b> Na parte baixa, carregue uma borda com A ou D para voltar à parede. Solte e inverta junto à crista para apontar de volta à praia. Segurar a mesma curva pode dar caldo.</li><li><b>Na Copa.</b> Inscreva-se no balcão das 8h às 21h. Reme às boias; a sirene espera a chegada dos quatro. Uma prancha por crista, com prioridade alternada.</li><li><b>Em terra.</b> Vá aos suportes a oeste: V monta a bicicleta ou o skate próximo; S freia, V desce. E usa o primeiro objeto próximo.</li><li><b>Tente outra vez.</b> F volta ao pico; R à areia. C alterna a câmera; Esc pausa.</li></ol><p class="muted">No toque, use o direcional e segure “Subir na onda”. Som opcional. Seu melhor placar fica neste navegador.</p><button id="close-help" class="primary">Entendi. Vamos nessa.</button></div></section>
 <section id="fatal" class="modal hidden" role="alert"><div class="modal-card"><h2>O mar não abriu.</h2><p id="error-text"></p><button id="try-webgl" class="primary">Tentar WebGL2</button></div></section>
`;
const $=id=>document.getElementById(id);
const SCORE_KEY='mare-da-ilha.best.v2';let best=0;try{const n=Number(localStorage.getItem(SCORE_KEY));if(Number.isFinite(n))best=Math.max(0,Math.min(n,1e9));}catch{}
const state=createState(best);const query=new URLSearchParams(location.search),previewValue=query.has('qa')?query.get('dayPreview'):null;if(previewValue!==null&&Number.isFinite(Number(previewValue)))state.dayOffset=Math.max(0,Math.min(1439,Number(previewValue)));let view,started=false,paused=false,helpOpen=false,wasPaused=false,last=performance.now(),accumulator=0,lastEvent='',savedBest=best,uiTime=0,low=false;
let data=null,storage=null;
try{if(previewValue===null){storage=localStorage;data=storage.getItem(LIFE_SAVE_KEY);}}catch{}
const life=createIslandLife(data);
state.time=life.clock;
let lifeScene,lifeLastSavedRevision=life.revision,lifeLastSavedClock=life.clock,lifeBlockers=[];
const mobility=createMobilityState(),trails=createSandTrailState();let mobilityVisuals,crowdView,trailElapsed=0;const crowd=createIslandCrowd({time:state.time,dayOffset:state.dayOffset});
const blocked=(x,z)=>!!view?.solidAt(x,z)||(z>=ROOM.front-.32&&z<=ROOM.front+.15&&Math.abs(x-ROOM.doorX)<1.08&&closedDoorBlocks(state.x,state.z,x,z,mobility.active?NaN:dayAt(state.time,state.dayOffset).minuteOfDay))||lifeBlockers.some(b=>x>=b.minX-.20&&x<=b.maxX+.20&&z>=b.minZ-.20&&z<=b.maxZ+.20);
function sampleTerrain(x,z,time=state.time){
 const b=bathymetryAt(x,z),depth=b.ground>.26?0:waveAt(x,z,time,b).depth;
 return {...b,depth,surface:depth>.12?'water':pavedPathAt(x,z)?'pavement':depth>.012||b.ground<.34?'wet-sand':coastDistance(x,z)<15?'dry-sand':'grass',
   blocked:Math.hypot(x,z-30)>=WORLD.playableRadius||blocked(x,z)};
}
const mobilityErrors={
 'slow-down':'Pare antes de montar.',
 'too-far':'Aproxime-se da bicicleta ou do skate no calçadão.',
 'water':'Saia da água para usar o veículo.',
 'obstacle':'Libere espaço ao redor do veículo.',
 'slope':'Procure chão mais nivelado.',
 'unsafe-ground':'Desça apenas num lugar firme e seco.'
};
function toggleMobility(){
 if(inWorkshopRoom(state.x,state.z)){state.event='Saia do salão para usar o veículo.';return;}
 if(life.atHome){state.event='Saia de casa para usar o veículo.';return;}
 if(isHeatRunning(life)){state.event='A bateria é só de surf. Deixe o veículo para depois.';return;}
 const near=nearestMobility(mobility,state);
 const outcome=mobility.active?requestDismount(mobility,state,sampleTerrain):near?mountMobility(mobility,state,near.id,sampleTerrain):{ok:false,reason:'too-far'};
 if(!outcome.ok)state.event=mobilityErrors[outcome.reason]||'Só dá para montar a pé, junto ao veículo.';
 state.vehicle=mobility.active;
 if(outcome.ok)input.clear();
}
const actorAtClock=()=>({...state,dayClock:dayAt(state.time,state.dayOffset)});
const lifeUI=createIslandLifeUI({
 root:app,
 onAction:id=>{
  if(!started||paused||helpOpen)return{ok:false,message:'Volte ao jogo para interagir.'};
  const actor={...actorAtClock(),...(id==='start-cup'?{crowdActors:crowd.actors}:{})};
  const result=id.startsWith('workshop:')?transactWorkshop(life,id,actor,storage):interactIslandLife(life,id,actor);
  if(result.ok&&result.effect?.type==='teleport'){input.clear();placeOnFoot(state,result.effect.x,result.effect.z,result.effect.yaw);}
  return result;
 },
 onSave:()=>saveIslandLife(life,storage)
});
function tickLife(dt){
 const beforeDay=life.day,beforeActivity=life.activity?.id;
 stepIslandLife(life,dt,actorAtClock());
 if(life.day>beforeDay&&beforeActivity==='rest'){
   const d=dayAt(state.time,state.dayOffset);
   state.time+=(1440-d.minuteOfDay+480)*DAY_LENGTH/1440;
 }
 life.clock=state.time;
 if(!['corrupt','unsupported'].includes(life.loadStatus)&&(lifeLastSavedRevision!==life.revision||life.clock-lifeLastSavedClock>25)){
   const saved=saveIslandLife(life,storage);if(saved.ok){lifeLastSavedRevision=life.revision;lifeLastSavedClock=life.clock;}
 }
}

const sound=createAudio();
function show(el,on){$(el).classList.toggle('hidden',!on);}
function pause(on){paused=on;input.clear();accumulator=0;show('pause-panel',on);if(on){sound.pause();$('resume').focus();}else{last=performance.now();sound.resume();}}
function start(atPico=false){life.atHome=false;started=true;paused=false;show('intro',false);show('hud',true);show('guide',true);show('touch',true);show('pause-panel',false);input.clear();if(atPico)retryAtLineup(state);else resetToShore(state);sound.resume();last=performance.now();accumulator=0;}
function help(){wasPaused=paused;helpOpen=true;paused=true;input.clear();show('pause-panel',false);show('help-panel',true);$('close-help').focus();sound.pause();}
function action(a){if(a==='help'){if(helpOpen)closeHelp();else help();return;}if(a==='pause'){if(helpOpen)closeHelp();else if(started)pause(!paused);return;}if(!started||paused||helpOpen)return;if(a==='retry'||a==='shore'){if(isHeatRunning(life)){state.event='Durante a bateria, volte remando. Os atalhos ficam desligados.';return;}life.atHome=false;if(a==='retry')retryAtLineup(state);else resetToShore(state);}if(a==='camera')view?.toggleCamera();if(a==='mobility')toggleMobility();}
function closeHelp(){helpOpen=false;show('help-panel',false);pause(wasPaused&&started);}
const input=createInput(action);
$('mobility').onclick=()=>action('mobility');$('start').onclick=()=>start();$('quick-start').onclick=()=>start(true);$('retry').onclick=()=>action('retry');$('pause').onclick=()=>started?pause(!paused):help();$('resume').onclick=()=>pause(false);$('return').onclick=()=>{if(isHeatRunning(life))cancelLifeHeat(life,'Voltou à praia pelo menu');life.atHome=false;resetToShore(state);pause(false);};$('menu').onclick=()=>{if(isHeatRunning(life))cancelLifeHeat(life,'Voltou ao menu');life.atHome=false;started=false;pause(false);show('intro',true);show('hud',false);show('guide',false);show('touch',false);};$('help').onclick=help;$('close-help').onclick=closeHelp;$('camera').onclick=()=>view?.toggleCamera();
$('sound').onclick=async()=>{$('sound').textContent=await sound.toggle()?'Som ligado':'Som desligado';};
$('quality').onclick=()=>{low=!low;view?.setQuality(low?'leve':'alto');mobilityVisuals?.setQuality(low?'leve':'alto');$('quality').textContent=`Visual: ${low?'leve':'alto'}`;};
$('try-webgl').onclick=()=>{const url=new URL(location);url.searchParams.set('renderer','webgl');location.href=url;};
addEventListener('blur',()=>{if(started&&!helpOpen)pause(true);});document.addEventListener('visibilitychange',()=>{if(document.hidden&&started&&!helpOpen)pause(true);});
const map=$('minimap').getContext('2d');
function mapLayer(scale, north, zScale){
 const c=document.createElement('canvas');c.width=170;c.height=170;
 const g=c.getContext('2d'), mx=x=>85+x/scale,mz=z=>(north-z)/zScale;
 g.fillStyle='#123f49';g.fillRect(0,0,170,170);
 for(let py=0;py<170;py+=2)for(let px=0;px<170;px+=2){
   const x=(px-85)*scale,z=north-py*zScale,d=coastDistance(x,z);
   if(d>0){g.fillStyle=d<13?'#cbb88a':'#688474';g.fillRect(px,py,2,2);}
 }
 g.fillStyle='#dbe4d8';g.font='10px sans-serif';g.fillText('N',8,14);
 return{c,mx,mz};
}
const mapBay=mapLayer(2,240,2.2),mapIsland=mapLayer(6.6,1040,6.8);
function drawMap(){
 const wide=state.z>115||Math.abs(state.x)>145,layer=wide?mapIsland:mapBay;
 map.drawImage(layer.c,0,0);
 const mapPin=(x,z,r,c)=>{map.fillStyle=c;map.beginPath();map.arc(layer.mx(x),layer.mz(z),r,0,Math.PI*2);map.fill();};
 if(wide)for(const p of LANDMARKS.filter(p=>p.z>92))mapPin(p.x,p.z,2.3,'#dcceb0');
 else{
   mapPin(WORLD.lineup.x,WORLD.lineup.z,2.1,'#f2c36d');
   mapPin(LIFE_PLACES.home.x,LIFE_PLACES.home.z,2.1,'#e3a487');
   mapPin(LIFE_PLACES.kiosk.x,LIFE_PLACES.kiosk.z,1.6,'#d8cdab');mapPin(LIFE_PLACES.depot.x,LIFE_PLACES.depot.z,1.6,'#d8cdab');
   map.strokeStyle='#a38e6c';map.lineWidth=1.15;for(const road of DISTRICT_ROADS){map.beginPath();road.points.forEach((p,i)=>map[i?'lineTo':'moveTo'](layer.mx(p.x),layer.mz(p.z)));map.stroke();}
   for(const p of Object.values(DISTRICT_PLACES))mapPin(p.point.x,p.point.z,1.8,'#e5d1a7');
 }
 const goal=getLifeObjective(life).target;if(goal)mapPin(goal.x,goal.z,2.6,'#eec76d');
 map.save();map.translate(layer.mx(state.x),layer.mz(state.z));map.rotate(state.yaw);map.fillStyle='#fff2d7';
 map.beginPath();map.moveTo(0,-6);map.lineTo(-4,4);map.lineTo(4,4);map.closePath();map.fill();map.restore();
 $('map-area').textContent=wide?'MAPA DA ILHA':state.x<-38&&state.x>-85&&state.z>30&&state.z<79?DISTRICT_NAME.toUpperCase():'PRAIA DO FAROL';
}
let eventTimer;
const labels={walk:'NA AREIA',paddle:'REMADA',ride:'NA ONDA',wipeout:'CALDO',landed:'BOA LINHA',bike:'BICICLETA',skate:'SKATE'};
function updateUI(){
 const minute=Math.floor(dayAt(state.time,state.dayOffset).minuteOfDay);$('island-time').textContent=String(Math.floor(minute/60)).padStart(2,'0')+':'+String(minute%60).padStart(2,'0');
 $('mode').textContent=labels[state.mode];$('score').textContent=Math.floor(state.score).toLocaleString('pt-BR');$('best').textContent=state.best.toLocaleString('pt-BR');$('speed').textContent=`${Math.abs(state.speed*3.6).toFixed(0)} km/h`;
 $('balance').style.width=`${Math.min(100,100-state.balance*100)}%`;$('balance').style.background=state.balance>.55?'#ed8b67':'#bcd5a5';document.querySelector('.balance-wrap').classList.toggle('visible',state.mode==='ride');
 const ridingWheels=mobility.active&&state.mode===mobility.active;
 const room=state.mode==='walk'&&!life.atHome&&inWorkshopRoom(state.x,state.z);
 app.classList.toggle('inside-workshop',!!started&&room);
 const nearby=nearestMobility(mobility,state);
 show('mobility',started&&!paused&&!helpOpen&&!isHeatRunning(life)&&(!!ridingWheels||(state.mode==='walk'&&!!nearby)));
 $('mobility').textContent=ridingWheels?'Descer do veículo · V':nearby?.id==='bike'?'Montar bicicleta · V':'Montar skate · V';
 $('hint').textContent=ridingWheels?mobilityHint(mobility):hintFor(state);$('phase').textContent=ridingWheels?'Percorra a orla.':state.mode==='ride'?'Encontre sua linha.':state.catchReady?'Essa é sua onda.':state.mode==='landed'?`Onda completa · ${state.lastScore} pontos`:state.mode==='wipeout'?'Mais uma?':state.mode==='walk'?'O mar está logo ali.':'Leia o ritmo do mar.';
 if(room){
   const aberto=openRoom(minute);
   $('mode').textContent='NA OFICINA';
   $('phase').textContent=aberto?'Oficina das Quilhas':'Fim do expediente';
   $('hint').textContent=aberto?'Compare as cores na mesa. Sua prancha continua como está.':'Saia pela porta da frente. O balcão de retirada fica do lado de fora.';
 }
 const cup=life.championship;
 $('hud').classList.toggle('on-foot',state.mode==='walk');$('hud').classList.toggle('in-cup',state.mode!=='walk'&&(isCupRunning(cup)||cup?.phase==='finished'&&state.time-cup.finishedAt<22));
 if(cup?.phase==='staging'||cup?.phase==='countdown'){
   $('phase').textContent=cup.phase==='countdown'?'Prepare a largada.':'Chegue às boias da Copa.';
   $('hint').textContent='Reme ao pico e vire para a praia. A sirene espera os quatro surfistas.';
 }
 $('guide').classList.toggle('ready',state.catchReady&&!(cup?.phase==='staging'||cup?.phase==='countdown'));$('guide').classList.toggle('riding',state.mode==='ride');
 if(state.event!==lastEvent){lastEvent=state.event;$('notice').textContent=state.event;$('notice').classList.remove('fade');clearTimeout(eventTimer);eventTimer=setTimeout(()=>$('notice').classList.add('fade'),4500);}
 if(state.best!==savedBest){savedBest=state.best;try{if(previewValue===null)localStorage.setItem(SCORE_KEY,String(savedBest));}catch{}}
 $('retry').disabled=isHeatRunning(life);const h=life.championship,lifeRelevant=state.mode==='walk'||!!life.job||isHeatRunning(life)||(h?.phase==='finished'&&state.time-h.finishedAt<22);
 lifeUI.update(life,actorAtClock(),{visible:started&&!paused&&!helpOpen&&lifeRelevant});
 drawMap();
}
try{
 view=await createScene($('world'),new URLSearchParams(location.search).get('renderer')==='webgl');
 lifeScene=createIslandLifeScene(terrainHeight);lifeBlockers=lifeScene.blockers(life);view.scene.add(lifeScene.root);
 mobilityVisuals=createMobilityVisuals(view.scene,terrainHeight);crowdView=createIslandCrowdView(crowd);view.scene.add(crowdView.root);$('backend').textContent=view.backend.toUpperCase();
 // Diagnostics are read-only and enabled explicitly for local QA. No setters/teleports.
 if(import.meta.env.DEV||new URLSearchParams(location.search).has('qa'))Object.defineProperty(window,'__MARE__',{value:Object.freeze({snapshot:()=>({...state,railTurn:structuredClone(state.railTurn),paused,started,helpOpen}),stats:()=>view.getStats(),life:()=>structuredClone(life),mobility:()=>structuredClone(mobility),sand:()=>mobilityVisuals.stats(),crowd:()=>getCrowdPoses(crowd),wave:()=>waveAt(state.x,state.z,state.time)}),writable:false});
 view.renderer.setAnimationLoop(()=>{
  const now=performance.now(),dt=Math.min(Math.max((now-last)/1000,0),.08);last=now;
  if(!paused&&!helpOpen){if(started){accumulator+=dt;const controls=input.read();while(accumulator>=STEP){state.contestActive=isHeatRunning(life);const h=life.championship,running=isCupRunning(h);
 if(!updateMobility(mobility,state,controls,STEP,sampleTerrain)){
  step(state,controls,STEP,(x,z,b)=>!blocked(x,z)&&(!running||Object.values(h.bodies).every(a=>!a||Math.hypot(x-a.x,z-a.z)>1.37||Math.hypot(b.x-a.x,b.z-a.z)<=Math.hypot(x-a.x,z-a.z))),running?(a,w)=>requestCupWave(h,'player',a,w,state):null);
 }
 if(state.mode==='walk'&&!mobility.active){const y=shopWalkHeight(state.x,state.z,terrainHeight);if(y!==null)state.y=y;}
 if(life.workshopPreview&&!inWorkshopRoom(state.x,state.z))life.workshopPreview=null;
 if(running){
   const result=stepCup(h,state,STEP,{canMove:(x,z)=>!blocked(x,z)});
   if(result)settleIslandCup(life);
 }
 state.vehicle=mobility.active;
 trailElapsed+=STEP;if(trailElapsed>.04){updateSandTrails(trails,state,sampleTerrain,trailElapsed);trailElapsed=0;}
 tickLife(STEP);stepIslandCrowd(crowd,{time:state.time,dt:STEP,dayOffset:state.dayOffset,player:state,canOccupy:(x,z)=>!blocked(x,z),cupBodies:running?h.bodies:null});accumulator-=STEP;}}else{state.time+=dt;}sound.update(state);}
  view.setBoardFinish(FINISHES[life.workshop.finish?.key]??null);view.setShopSample(FINISHES[life.workshopPreview]??null);lifeScene.update(life,state);mobilityVisuals.update(mobility,state,trails);crowdView.update(crowd);view.update(state,dt,!started);uiTime+=dt;if(uiTime>.08){updateUI();uiTime=0;}
 });
 updateUI();
}catch(e){console.error(e);$('error-text').textContent='Não foi possível iniciar a renderização. Use um navegador atualizado com aceleração gráfica. O modo de compatibilidade precisa de WebGL2. Detalhe: '+e.message;show('fatal',true);$('backend').textContent='RENDERIZAÇÃO INDISPONÍVEL';}
