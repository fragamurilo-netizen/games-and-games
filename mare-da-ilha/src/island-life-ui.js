import {inWorkshopRoom,atSampleTable} from './workshop-room.js';
import { atWorkshop, atShapingBay, getWorkshopStatus } from './restinga-workshop.js';
import './island-life.css';
import { getLifeActions, getLifeObjective, LOCAL_CONTEST } from './island-life.js';
import { CUP, RIVALS, cupStandings, cupScore, isCupRunning } from './surf-championship.js';

export function createIslandLifeUI({ root = document.body, onAction, onSave } = {}) {
  const panel=document.createElement('aside');panel.className='island-life';panel.hidden=true;panel.setAttribute('aria-label','Casa, trabalhos e competição da ilha');
  panel.innerHTML=`<div class="life-account"><span class="life-day"></span><strong class="life-wallet"></strong></div><h2 class="life-title"></h2><p class="life-objective"></p><div class="life-progress" hidden><span></span></div><section class="cup-board" hidden aria-label="Classificação da Copa do Farol"><div class="cup-board-head"><span>CLASSIFICAÇÃO</span><small>2 MELHORES</small></div><ol></ol><p class="cup-ruling"></p></section><p class="workshop-status" hidden></p><div class="life-actions" aria-label="Ações próximas"></div><p class="life-feedback" role="status" aria-live="polite"></p><details class="life-records"><summary>Regras e histórico</summary><p class="life-rules"></p><p class="life-best"></p><p class="life-results"></p><hr><p class="cup-rules"></p><p class="cup-history"></p><details class="cup-rivals"><summary>Quem disputa</summary><ul></ul></details></details>`;
  root.append(panel);const $=s=>panel.querySelector(s),actionsRoot=$('.life-actions');
  $('.life-rules').textContent=LOCAL_CONTEST.description+` Reme até o pico: atalhos ficam desligados na bateria. Só ondas encerradas dentro do tempo valem. Bronze ${LOCAL_CONTEST.bronze} · prata ${LOCAL_CONTEST.silver} · ouro ${LOCAL_CONTEST.gold}. Primeiro prêmio a partir de bronze: R$ 200.`;
  $('.cup-rules').textContent='Copa do Farol · 8h às 21h. Três ondas por pessoa, somam as duas melhores. Primeiro desempate: maior nota isolada.  Julgamento: onda, linha, manobras e controle. Prêmio do pódio uma vez por dia, com saída limpa e soma de pelo menos 4,00.';
  RIVALS.forEach(r=>{const li=document.createElement('li');li.textContent=r.name+' · '+r.style;$('.cup-rivals ul').append(li);});
  const list=$('.cup-board ol');
  const slots=Array.from({length:4},()=>{const li=document.createElement('li');for(const cls of ['cup-place','cup-name','cup-attempts','cup-points']){const el=document.createElement('span');el.className=cls;li.append(el);}list.append(li);return li;});
  const rankBoard=$('.cup-board'),cupNotice=$('.cup-ruling');
  let lastCup=null,lastCupRevision=-1;
  function drawCup(life){
    const h=life.championship;
    const visible=isCupRunning(h)||h?.phase==='finished';
    rankBoard.hidden=!visible;
    panel.classList.toggle('cup-on',visible);
    if(!visible)return;
    if(lastCup===h&&lastCupRevision===h.serial)return;
    lastCup=h;lastCupRevision=h.serial;
    cupStandings(h).forEach((p,i)=>{
      const li=slots[i];li.classList.toggle('mine',p.id==='player');
      const v=li.children;v[0].textContent=p.total>0?`${p.place}º`:'·';v[1].textContent=p.name;v[2].textContent=`${p.waves}/${CUP.maxRides}`;v[3].textContent=cupScore(p.total);
    });
    const u=h.people.find(p=>p.id==='player')?.waves.at(-1),parts=u?.sections;
    const marks=parts?`Última: ${cupScore(u.score)} · onda ${cupScore(parts.onda)} · linha ${cupScore(parts.linha)} · manobras ${cupScore(parts.manobras)} · controle ${cupScore(parts.controle)}.`:'';
    const policy=h.lastDecision||'Uma prancha por crista. A prioridade roda depois de cada captura.';
    cupNotice.textContent=policy+(marks?' '+marks:'');
  }
  let available=[],currentKey='',visible=false,lastNotice='',lastRevision=-1,feedback='',feedbackUntil=0;
  function activate(id){
    const result=onAction?.(id);if(result?.message){feedback=result.message;feedbackUntil=performance.now()+5500;$('.life-feedback').textContent=feedback;}
    if(result?.ok&&result.effect?.type==='save') { const saved=onSave?.(); if(saved?.message){feedback=saved.message;$('.life-feedback').textContent=feedback;} }
  }
  const keydown=e=>{if(e.code==='KeyE'&&!e.repeat&&visible&&!['INPUT','TEXTAREA','SELECT'].includes(document.activeElement?.tagName)){if(available.length){e.preventDefault();activate(available[0].id);}}};
  addEventListener('keydown',keydown);
  function update(life,actor,options={}) {
    visible=options.visible!==false;panel.hidden=!visible;if(!visible)return;
    const bench=atShapingBay(life,actor),room=inWorkshopRoom(actor.x,actor.z),table=atSampleTable(life,actor);panel.classList.toggle('at-bench',bench||table);
    const objective=getLifeObjective(life);available=getLifeActions(life,actor);
    const workshop=$('.workshop-status');workshop.hidden=!atWorkshop(life,actor)&&!atShapingBay(life,actor)&&!room&&!life.workshop.order;if(!workshop.hidden)workshop.textContent=getWorkshopStatus(life,actor);
    $('.life-day').textContent=`DIA ${life.day}`;$('.life-wallet').textContent=`R$ ${life.wallet.toLocaleString('pt-BR')}`;
    $('.life-title').textContent=table?'Mesa de amostras':room?'Salão de shape':bench?'Bancada de cor':objective.title;drawCup(life);
    const distance=objective.target?Math.hypot(actor.x-objective.target.x,actor.z-objective.target.z):0;
    $('.life-objective').textContent=objective.detail+(distance>4?` · ${Math.round(distance)} m`:'');
    const progress=$('.life-progress');progress.hidden=!life.activity;if(life.activity)progress.firstElementChild.style.width=`${Math.min(100,100*life.activity.elapsed/life.activity.duration)}%`;
    const key=available.map(a=>`${a.id}:${a.label}`).join('|');
    if(currentKey!==key){currentKey=key;actionsRoot.replaceChildren();available.forEach((a,i)=>{const b=document.createElement('button');b.type='button';b.dataset.lifeAction=a.id;b.textContent=a.label;if(a.swatch){b.classList.add('paint-swatch');b.style.setProperty('--swatch',a.swatch);b.setAttribute('aria-label',a.id.startsWith('workshop:sample:')?`Ver amostra ${a.label}, gratuita`:`Aplicar acabamento ${a.label} · 1 kit`);}if(i===0){const k=document.createElement('kbd');k.textContent='E';b.append(k);}b.onclick=()=>activate(a.id);actionsRoot.append(b);});}
    if(life.revision!==lastRevision){lastRevision=life.revision;lastNotice=life.notice;feedbackUntil=0;}
    $('.life-feedback').textContent=performance.now()<feedbackUntil?feedback:lastNotice;
    $('.life-best').textContent=`Recorde: ${life.records.bestTotal.toLocaleString('pt-BR')} pts · ${life.records.completed} baterias concluídas${life.records.medal?` · melhor marca: ${life.records.medal}`:''}. Serviços: ${life.completedJobs}.`;
    $('.life-results').textContent=life.records.recent.length?life.records.recent.slice(0,3).map(r=>`Dia ${r.day}: ${r.total} pts (${r.waves} ondas)`).join(' · '):'Nenhum resultado ainda. A progressão fica só neste navegador.';
    const history=life.cupRecords.recent;
    $('.cup-history').textContent=history.length?history.slice(0,3).map(r=>`Dia ${r.day}: ${r.place?r.place+'º lugar':'sem nota'} · ${cupScore(r.total)}${r.award?' · R$ '+r.award:''}`).join(' / '):'Nenhuma Copa concluída.';
    panel.classList.toggle('has-actions',!!available.length);panel.classList.toggle('in-water',['paddle','ride','wipeout','landed'].includes(actor.mode));
  }
  return {update,element:panel,destroy(){removeEventListener('keydown',keydown);panel.remove();}};
}
