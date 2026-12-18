import './style.css';
import { createScene } from './scene.js';
import { createState, STEP, step, resetToShore, retryAtLineup, hintFor } from './simulation.js';
import { createInput } from './input.js';
import { createAudio } from './audio.js';
import { coastDistance, waveAt } from './world.js';

const app=document.querySelector('#app');
app.innerHTML=`
 <canvas id="world" aria-label="Ilha 3D e jogo de surf"></canvas>
 <div class="vignette" aria-hidden="true"></div>
 <header class="topbar"><a class="brand" href="#" aria-label="Maré da Ilha"><span class="brandmark">≈</span><span>MARÉ <small>DA ILHA</small></span></a><div class="place">PRAIA DO FAROL <span>23° S · BRASIL FICTÍCIO</span></div><button id="pause" class="quiet" aria-label="Pausar jogo">Ⅱ</button></header>
 <main id="intro" class="intro"><p class="eyebrow">UMA ILHA. SUA PRÓXIMA ONDA.</p><h1>Entre no<br>ritmo do mar.</h1><p class="lede">Deixe a areia para trás. Reme até o pico,<br>encontre a crista e desenhe sua linha.</p><div class="intro-actions"><button id="start" class="primary">Explorar a praia <span>↗</span></button><button id="quick-start" class="outline">Ir direto ao pico</button></div><div class="intro-footer"><span>01 / PRAIA DO FAROL</span><span>BASE JOGÁVEL · 0.1</span></div></main>
 <section id="hud" class="hud hidden" aria-label="Painel de surf"><div class="session"><div class="eyebrow" id="mode">NA AREIA</div><div class="score"><span id="score">0</span><small>PTS</small></div><div class="session-meta">MELHOR <b id="best">0</b><i></i><span id="speed">0 km/h</span></div><div class="balance-wrap"><span>EQUILÍBRIO</span><div class="balance-track"><div id="balance"></div></div></div></div><div id="notice" class="notice"></div><div class="minimap-wrap"><canvas id="minimap" width="170" height="170" aria-label="Mapa da ilha e sua posição"></canvas><span>PRAIA DO FAROL</span></div></section>
 <div id="guide" class="guide hidden"><div class="wave-icon">≈</div><div><strong id="phase">Encontre a próxima onda</strong><p id="hint"></p></div><button id="retry" title="F: ir ao pico">Pico ↗</button></div>
 <footer class="footer"><span id="backend">PREPARANDO O MAR…</span><div><button id="camera">Câmera <kbd>C</kbd></button><button id="sound">Som desligado</button><button id="quality">Visual: alto</button><button id="help">Controles <kbd>H</kbd></button></div></footer>
 <div id="touch" class="touch hidden"><div class="dpad"><button data-hold="left" aria-label="Virar esquerda">◀</button><button data-hold="forward" aria-label="Caminhar ou remar">↑</button><button data-hold="right" aria-label="Virar direita">▶</button><button data-hold="back" aria-label="Frear ou recuar">↓</button></div><button data-hold="pop" class="pop">SUBIR<br><small>NA ONDA</small></button></div>
 <section id="pause-panel" class="modal hidden" role="dialog" aria-modal="true" aria-label="Jogo pausado"><div class="modal-card"><p class="eyebrow">SEM PRESSA</p><h2>O mar espera.</h2><p>O jogo está pausado.</p><button id="resume" class="primary">Continuar</button><button id="return" class="outline">Voltar à praia</button><button id="menu" class="text-btn">Menu inicial</button></div></section>
 <section id="help-panel" class="modal hidden" role="dialog" aria-modal="true" aria-label="Como jogar"><div class="modal-card help-card"><p class="eyebrow">LEIA O MAR</p><h2>A primeira onda.</h2><ol><li><b>Saia da areia.</b> W / ↑ caminha ou rema; A D / ← → viram a prancha. S / ↓ reduz a velocidade.</li><li><b>Encontre o pico.</b> Reme para as duas boias amarelas. Se preferir, F começa lá.</li><li><b>Olhe para a ilha.</b> Vire a prancha em direção à praia. Segure W + Espaço: você sobe quando a crista passa.</li><li><b>Desenhe sua linha.</b> Toques curtos em A / D pontuam mais. Curvas exageradas desequilibram.</li><li><b>Tente outra vez.</b> F volta ao pico; R à areia. C alterna a câmera; Esc pausa.</li></ol><p class="muted">No toque, use o direcional e segure “Subir na onda”. Som opcional. Seu melhor placar fica neste navegador.</p><button id="close-help" class="primary">Entendi. Vamos nessa.</button></div></section>
 <section id="fatal" class="modal hidden" role="alert"><div class="modal-card"><h2>O mar não abriu.</h2><p id="error-text"></p><button id="try-webgl" class="primary">Tentar WebGL2</button></div></section>
`;
const $=id=>document.getElementById(id);
let best=0;try{const n=Number(localStorage.getItem('mare-da-ilha.best.v1'));if(Number.isFinite(n))best=Math.max(0,Math.min(n,1e9));}catch{}
const state=createState(best);let view,started=false,paused=false,helpOpen=false,wasPaused=false,last=performance.now(),accumulator=0,lastEvent='',savedBest=best,uiTime=0,low=false;
const sound=createAudio();
function show(el,on){$(el).classList.toggle('hidden',!on);}
function pause(on){paused=on;input.clear();accumulator=0;show('pause-panel',on);if(on){sound.pause();$('resume').focus();}else{last=performance.now();sound.resume();}}
function start(atPico=false){started=true;paused=false;show('intro',false);show('hud',true);show('guide',true);show('touch',true);show('pause-panel',false);input.clear();if(atPico)retryAtLineup(state);else resetToShore(state);sound.resume();last=performance.now();accumulator=0;}
function help(){wasPaused=paused;helpOpen=true;paused=true;input.clear();show('pause-panel',false);show('help-panel',true);$('close-help').focus();sound.pause();}
function action(a){if(a==='help'){if(helpOpen)closeHelp();else help();return;}if(a==='pause'){if(helpOpen)closeHelp();else if(started)pause(!paused);return;}if(!started||paused||helpOpen)return;if(a==='retry')retryAtLineup(state);if(a==='shore')resetToShore(state);if(a==='camera')view?.toggleCamera();}
function closeHelp(){helpOpen=false;show('help-panel',false);pause(wasPaused&&started);}
const input=createInput(action);
$('start').onclick=()=>start();$('quick-start').onclick=()=>start(true);$('retry').onclick=()=>action('retry');$('pause').onclick=()=>started?pause(!paused):help();$('resume').onclick=()=>pause(false);$('return').onclick=()=>{resetToShore(state);pause(false);};$('menu').onclick=()=>{started=false;pause(false);show('intro',true);show('hud',false);show('guide',false);show('touch',false);};$('help').onclick=help;$('close-help').onclick=closeHelp;$('camera').onclick=()=>view?.toggleCamera();
$('sound').onclick=async()=>{$('sound').textContent=await sound.toggle()?'Som ligado':'Som desligado';};
$('quality').onclick=()=>{low=!low;view?.setQuality(low?'leve':'alto');$('quality').textContent=`Visual: ${low?'leve':'alto'}`;};
$('try-webgl').onclick=()=>{const url=new URL(location);url.searchParams.set('renderer','webgl');location.href=url;};
addEventListener('blur',()=>{if(started&&!helpOpen)pause(true);});document.addEventListener('visibilitychange',()=>{if(document.hidden&&started&&!helpOpen)pause(true);});
const map=$('minimap').getContext('2d');
function drawMap(){map.clearRect(0,0,170,170);map.fillStyle='#123f49';map.fillRect(0,0,170,170);for(let py=0;py<170;py+=2)for(let px=0;px<170;px+=2){const x=(px-85)*2,z=240-py*2.2,d=coastDistance(x,z);if(d>0){map.fillStyle=d<12?'#cbb88a':'#688474';map.fillRect(px,py,2,2);}}
 const mx=85+state.x/2,my=(240-state.z)/2.2;map.fillStyle='#f2c36d';map.beginPath();map.arc(85,(240+66)/2.2,3,0,Math.PI*2);map.fill();map.save();map.translate(mx,my);map.rotate(-state.yaw);map.fillStyle='#fff2d7';map.beginPath();map.moveTo(0,5);map.lineTo(-4,-4);map.lineTo(4,-4);map.closePath();map.fill();map.restore();map.fillStyle='#dbe4d8';map.font='10px sans-serif';map.fillText('N',8,14);}
const labels={walk:'NA AREIA',paddle:'REMADA',ride:'NA ONDA',wipeout:'CALDO',landed:'BOA LINHA'};
function updateUI(){
 $('mode').textContent=labels[state.mode];$('score').textContent=Math.floor(state.score).toLocaleString('pt-BR');$('best').textContent=state.best.toLocaleString('pt-BR');$('speed').textContent=`${Math.abs(state.speed*3.6).toFixed(0)} km/h`;
 $('balance').style.width=`${Math.min(100,100-state.balance*100)}%`;$('balance').style.background=state.balance>.55?'#ed8b67':'#bcd5a5';document.querySelector('.balance-wrap').classList.toggle('visible',state.mode==='ride');
 $('hint').textContent=hintFor(state);$('phase').textContent=state.mode==='ride'?'Encontre sua linha.':state.catchReady?'Essa é sua onda.':state.mode==='landed'?`Onda completa · ${state.lastScore} pontos`:state.mode==='wipeout'?'Mais uma?':state.mode==='walk'?'O mar está logo ali.':'Leia o ritmo do mar.';
 $('guide').classList.toggle('ready',state.catchReady);$('guide').classList.toggle('riding',state.mode==='ride');
 if(state.event!==lastEvent){lastEvent=state.event;$('notice').textContent=state.event;$('notice').classList.remove('fade');setTimeout(()=>$('notice').classList.add('fade'),4500);}
 if(state.best!==savedBest){savedBest=state.best;try{localStorage.setItem('mare-da-ilha.best.v1',String(savedBest));}catch{}}
 drawMap();
}
try{
 view=await createScene($('world'),new URLSearchParams(location.search).get('renderer')==='webgl');$('backend').textContent=view.backend.toUpperCase();
 // Diagnostics are read-only and enabled explicitly for local QA. No setters/teleports.
 if(import.meta.env.DEV||new URLSearchParams(location.search).has('qa'))Object.defineProperty(window,'__MARE__',{value:Object.freeze({snapshot:()=>({...state,paused,started,helpOpen}),stats:()=>view.getStats(),wave:()=>waveAt(state.x,state.z,state.time)}),writable:false});
 view.renderer.setAnimationLoop(()=>{
  const now=performance.now(),dt=Math.min(Math.max((now-last)/1000,0),.08);last=now;
  if(!paused&&!helpOpen){if(started){accumulator+=dt;const controls=input.read();while(accumulator>=STEP){step(state,controls,STEP);accumulator-=STEP;}}else{state.time+=dt;}sound.update(state);}
  view.update(state,dt,!started);uiTime+=dt;if(uiTime>.08){updateUI();uiTime=0;}
 });
 updateUI();
}catch(e){console.error(e);$('error-text').textContent='Não foi possível iniciar a renderização. Use um navegador atualizado com aceleração gráfica. O modo de compatibilidade precisa de WebGL2. Detalhe: '+e.message;show('fatal',true);$('backend').textContent='RENDERIZAÇÃO INDISPONÍVEL';}
