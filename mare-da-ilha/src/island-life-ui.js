import './island-life.css';
import { getLifeActions, getLifeObjective, LOCAL_CONTEST } from './island-life.js';

export function createIslandLifeUI({ root = document.body, onAction, onSave } = {}) {
  const panel=document.createElement('aside');panel.className='island-life';panel.hidden=true;panel.setAttribute('aria-label','Casa, trabalhos e competição da ilha');
  panel.innerHTML=`<div class="life-account"><span class="life-day"></span><strong class="life-wallet"></strong></div><h2 class="life-title"></h2><p class="life-objective"></p><div class="life-progress" hidden><span></span></div><div class="life-actions" aria-label="Ações próximas"></div><p class="life-feedback" role="status" aria-live="polite"></p><details class="life-records"><summary>Desafio e registro local</summary><p class="life-rules"></p><p class="life-best"></p><p class="life-results"></p></details>`;
  root.append(panel);const $=s=>panel.querySelector(s),actionsRoot=$('.life-actions');
  $('.life-rules').textContent=LOCAL_CONTEST.description+` Reme até o pico: atalhos ficam desligados na bateria. Só ondas encerradas dentro do tempo valem. Bronze ${LOCAL_CONTEST.bronze} · prata ${LOCAL_CONTEST.silver} · ouro ${LOCAL_CONTEST.gold}. Primeiro prêmio a partir de bronze: R$ 200.`;
  let available=[],currentKey='',visible=false,lastNotice='',lastRevision=-1,feedback='',feedbackUntil=0;
  function activate(id){
    const result=onAction?.(id);if(result?.message){feedback=result.message;feedbackUntil=performance.now()+5500;$('.life-feedback').textContent=feedback;}
    if(result?.ok&&result.effect?.type==='save') { const saved=onSave?.(); if(saved?.message){feedback=saved.message;$('.life-feedback').textContent=feedback;} }
  }
  const keydown=e=>{if(e.code==='KeyE'&&!e.repeat&&visible&&!['INPUT','TEXTAREA','SELECT'].includes(document.activeElement?.tagName)){if(available.length){e.preventDefault();activate(available[0].id);}}};
  addEventListener('keydown',keydown);
  function update(life,actor,options={}) {
    visible=options.visible!==false;panel.hidden=!visible;if(!visible)return;
    const objective=getLifeObjective(life);available=getLifeActions(life,actor);
    $('.life-day').textContent=`DIA ${life.day}`;$('.life-wallet').textContent=`R$ ${life.wallet.toLocaleString('pt-BR')}`;
    $('.life-title').textContent=objective.title;
    const distance=objective.target?Math.hypot(actor.x-objective.target.x,actor.z-objective.target.z):0;
    $('.life-objective').textContent=objective.detail+(distance>4?` · ${Math.round(distance)} m`:'');
    const progress=$('.life-progress');progress.hidden=!life.activity;if(life.activity)progress.firstElementChild.style.width=`${Math.min(100,100*life.activity.elapsed/life.activity.duration)}%`;
    const key=available.map(a=>`${a.id}:${a.label}`).join('|');
    if(currentKey!==key){currentKey=key;actionsRoot.replaceChildren();available.forEach((a,i)=>{const b=document.createElement('button');b.type='button';b.dataset.lifeAction=a.id;b.textContent=a.label;if(i===0){const k=document.createElement('kbd');k.textContent='E';b.append(k);}b.onclick=()=>activate(a.id);actionsRoot.append(b);});}
    if(life.revision!==lastRevision){lastRevision=life.revision;lastNotice=life.notice;}
    $('.life-feedback').textContent=performance.now()<feedbackUntil?feedback:lastNotice;
    $('.life-best').textContent=`Recorde: ${life.records.bestTotal.toLocaleString('pt-BR')} pts · ${life.records.completed} baterias concluídas${life.records.medal?` · melhor marca: ${life.records.medal}`:''}. Serviços: ${life.completedJobs}.`;
    $('.life-results').textContent=life.records.recent.length?life.records.recent.slice(0,3).map(r=>`Dia ${r.day}: ${r.total} pts (${r.waves} ondas)`).join(' · '):'Nenhum resultado ainda. A progressão fica só neste navegador.';
    panel.classList.toggle('has-actions',!!available.length);panel.classList.toggle('in-water',['paddle','ride','wipeout','landed'].includes(actor.mode));
  }
  return {update,element:panel,destroy(){removeEventListener('keydown',keydown);panel.remove();}};
}
