import { createWorkshop, getWorkshopActions, interactWorkshop, restoreWorkshop } from './restinga-workshop.js';
import { districtActivityReach,finishDistrictActivity,getDistrictActions,getDistrictObjective,interactDistrict,restoreDistrictJob } from './beach-district.js';
import { CUP, RIVALS, LANE, createCup, beginCup, cancelCup, isCupRunning, cupOpen, cupScore } from './surf-championship.js';

/** Vida da ilha: regras determinísticas. Sem DOM, relógio de parede ou acesso à rede. */
export const LIFE_SAVE_KEY = 'mare-da-ilha.island-life.v1';
export const LIFE_SAVE_VERSION = 1;
export const LIFE_PLACES = Object.freeze({
  home: { x: -27, z: 30.5, width: 8, depth: 9 },
  door: { x: -27, z: 25.1 },
  entrance: { x: -27, z: 27.5 },
  bed: { x: -29, z: 31 },
  desk: { x: -24.5, z: 32.5 },
  kiosk: { x: 21, z: 13 },
  depot: { x: -65, z: 67 },
});
export const CLEANUP_SPOTS = Object.freeze([
  { id: 'linha-dagua', label: 'Faixa da maré', x: 9, z: 8 },
  { id: 'restinga', label: 'Borda da restinga', x: 31, z: 12 },
  { id: 'acesso-leste', label: 'Acesso leste', x: 40, z: 23 },
]);
export const LOCAL_CONTEST = Object.freeze({
  id: 'desafio-farol', name: 'Desafio do Farol', duration: 180, countdown: 5,
  maxWaves: 3, countedWaves: 2, bronze: 500, silver: 800, gold: 1100,
  description: 'Bateria individual local. Até 3 ondas; somam as 2 melhores. Pontos do jogo, sem adversários simulados.',
});
const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
const number = (v, fallback = 0, max = 1e9) => Number.isFinite(v) ? clamp(v, 0, max) : fallback;
const integer = (v, fallback = 0, max = 1e9) => Math.floor(number(v, fallback, max));
const closeTo = (a, b, radius = 2.6) => a && Number.isFinite(a.x) && Number.isFinite(a.z) && Math.hypot(a.x - b.x, a.z - b.z) <= radius;
const REACH = Object.freeze({ kiosk: 3.2, depot: 2.8, collect: 2.5, bed: 2.3 });
const activityReach = id => districtActivityReach(id) ?? (id === 'pickup-delivery' || id === 'deposit-cleanup' ? REACH.kiosk : id === 'finish-delivery' ? REACH.depot : id === 'rest' ? REACH.bed : REACH.collect);
const onFoot = a => a?.mode === 'walk' && !a.vehicle;
const makeResult = (ok, message, effect) => ({ ok, message, ...(effect ? { effect } : {}) });
function announce(s, text) { s.notice = text; s.revision++; }
function baseState() {
  return { version: LIFE_SAVE_VERSION, day: 1, wallet: 0, clock: 0, atHome: false, workshop:createWorkshop(), workshopQuote:null,
    job: null, activity: null, claimedJobs: [], completedJobs: 0, heat: null, heatSequence: 0,
    records: { bestTotal: 0, completed: 0, medal: null, firstPrizePaid: false, recent: [] },
    championship:null, cupSequence:0,
    cupRecords:{completed:0,wins:0,bestPlace:null,settledThrough:0,paidThroughDay:0,recent:[]},
    revision: 0, notice: 'Sua casa fica a oeste do quiosque. Trabalhos e desafio de surf no balcão da orla.',
    loadStatus: 'new' };
}
export function createIslandLife(saved = null) { return saved == null ? baseState() : loadIslandLife(saved); }
export function isHeatRunning(s) { return isCupRunning(s.championship)||['countdown', 'active'].includes(s.heat?.phase); }
export function cancelLifeHeat(s, reason = 'Bateria interrompida') {
  if(cancelCup(s.championship,reason)){announce(s,`${reason}. Copa cancelada sem prêmio.`);return true;}
  if (!s.heat || !['ready', 'countdown', 'active'].includes(s.heat.phase)) return false;
  s.heat.phase = 'cancelled'; s.heat.reason = reason; s.heat.total = sumBest(s.heat.waves);
  announce(s, `${reason}. Não houve premiação.`); return true;
}
function sumBest(waves) { return [...waves].map(w => w.score).sort((a, b) => b - a).slice(0, LOCAL_CONTEST.countedWaves).reduce((a, b) => a + b, 0); }
function medalFor(score) { return score >= LOCAL_CONTEST.gold ? 'ouro' : score >= LOCAL_CONTEST.silver ? 'prata' : score >= LOCAL_CONTEST.bronze ? 'bronze' : null; }
function medalRank(m) { return ['bronze', 'prata', 'ouro'].indexOf(m); }
function finishHeat(s) {
  const h = s.heat; if (h?.phase !== 'active') return;
  h.phase = 'finished'; h.total = sumBest(h.waves); h.medal = medalFor(h.total);
  s.records.bestTotal = Math.max(s.records.bestTotal, h.total); s.records.completed++;
  if (medalRank(h.medal) > medalRank(s.records.medal)) s.records.medal = h.medal;
  h.prize = 0;
  if (h.medal && !s.records.firstPrizePaid) { s.wallet += 200; s.records.firstPrizePaid = true; h.prize = 200; }
  s.records.recent.unshift({ id: h.id, day: s.day, total: h.total, medal: h.medal, waves: h.waves.length });
  s.records.recent = s.records.recent.slice(0, 12);
  announce(s, `Bateria encerrada: ${h.total} pontos${h.medal ? ` · marca ${h.medal}` : ` · tente a marca de ${LOCAL_CONTEST.bronze} pontos`}.${h.prize ? ' Primeiro prêmio: R$ 200.' : ''}`);
}
/** Combined wallet/history mutation happens once, and the caller persists it as one save. */
export function settleIslandCup(s) {
  const h=s.championship,r=h?.result, n=Number(h?.id?.split(':')[1]);
  if(h?.phase!=='finished'||!r||r.id!==h.id||!Number.isSafeInteger(n)||n<=s.cupRecords.settledThrough)return false;
  const rec=s.cupRecords;rec.settledThrough=n;rec.completed++;
  if(r.total>0){
    rec.bestPlace=rec.bestPlace===null?r.place:Math.min(rec.bestPlace,r.place);
    if(r.place===1&&r.award>0)rec.wins++;
  }
  const award=r.award>0&&r.day>rec.paidThroughDay?r.award:0;
  if(award){s.wallet+=award;rec.paidThroughDay=r.day;}
  const row={id:r.id,day:r.day,place:r.total>0?r.place:null,total:r.total,award,rankings:r.rankings.map(p=>({id:p.id,place:p.place,total:p.total,best:p.best,waves:p.waves}))};
  rec.recent=[row,...rec.recent].slice(0,12);r.paid=award;
  const position=r.total>0?`${r.place}º lugar · ${cupScore(r.total)} pts`:'sem onda pontuada';
  announce(s,`Copa do Farol encerrada: ${position}.${award?` R$ ${award} recebidos.`:r.award>0?' O prêmio de hoje já foi pago.':''}`);
  return true;
}
function beginActivity(s, id, target, duration) { s.activity = { id, target: { ...target }, elapsed: 0, duration }; s.revision++; }
function payJob(s) {
  const j = s.job; if (!j || s.claimedJobs.includes(j.id)) return;
  const payout = j.kind === 'cleanup' ? 80 : 140;
  s.wallet += payout; s.claimedJobs.push(j.id); s.claimedJobs = s.claimedJobs.slice(-128); s.completedJobs++;
  s.job = null; announce(s, `Serviço concluído. R$ ${payout} recebidos uma única vez. Saldo: R$ ${s.wallet}.`);
}
function completeActivity(s) {
  const a = s.activity; s.activity = null; if (!a || finishDistrictActivity(s,a)) return;
  if (a.id.startsWith('collect:') && s.job?.kind === 'cleanup') {
    const id = a.id.slice(8); if (!s.job.collected.includes(id)) s.job.collected.push(id);
    announce(s, s.job.collected.length === CLEANUP_SPOTS.length ? 'Sacola completa. Leve-a ao coletor do quiosque.' : `Resíduo recolhido: ${s.job.collected.length}/${CLEANUP_SPOTS.length}.`);
  } else if (a.id === 'pickup-delivery' && s.job?.kind === 'delivery') {
    s.job.stage = 'carrying'; s.job.distance = 0; announce(s, 'Encomenda na mão. Leve o material ao depósito junto do farol.');
  } else if (a.id === 'deposit-cleanup' || a.id === 'finish-delivery') payJob(s);
  else if (a.id === 'rest') {
    s.day++; announce(s, `Descansou em casa. Dia ${s.day}: novos serviços disponíveis. O progresso foi preparado para salvar.`);
  }
}
/** Uma chamada por tick real de simulação, após o controlador de movimento. */
export function stepIslandLife(s, dt, actor) {
  if (!Number.isFinite(dt) || dt <= 0 || actor?.paused) return s;
  dt = Math.min(dt, .25); s.clock += dt;
  if (Number.isFinite(actor?.dayClock?.day)) s.day = Math.max(s.day, Math.floor(actor.dayClock.day) + 1);
  if (s.job) {
    const p = s.job.previous;
    if (p && Number.isFinite(actor?.x) && Number.isFinite(actor?.z)) {
      const d = Math.hypot(actor.x - p.x, actor.z - p.z);
      // Mudanças instantâneas de posição não contam como percurso de trabalho.
      if (d <= dt * 30 + .1) s.job.distance += d;
    }
    s.job.previous = { x: actor?.x ?? 0, z: actor?.z ?? 0 };
  }
  if (s.activity) {
    if (!onFoot(actor) || !closeTo(actor, s.activity.target, activityReach(s.activity.id) + .15) || (s.activity.id === 'rest' && !s.atHome)) {
      s.activity = null; announce(s, 'Ação interrompida: volte ao objeto e tente novamente.');
    } else { s.activity.elapsed += dt; if (s.activity.elapsed + 1e-6 >= s.activity.duration) completeActivity(s); }
  }
  const h = s.heat;
  if (h?.phase === 'countdown') {
    h.countdown = Math.max(0, h.countdown - dt);
    if (h.countdown <= 1e-6) {
      h.phase = 'active'; h.startedAt = number(actor?.time); h.baselineRunId = integer(actor?.runSerial);
      h.startWave = integer(actor?.totalWaves); announce(s, 'Bateria valendo! Reme da praia até o pico. Você tem 3 minutos.');
    }
  } else if (h?.phase === 'active') {
    h.elapsed = Math.min(LOCAL_CONTEST.duration, h.elapsed + dt);
    const r = actor?.lastRun;
    if (r && Number.isSafeInteger(r.id) && r.id > h.baselineRunId && !h.waves.some(w => w.id === r.id)) {
      const end = Number.isFinite(r.finishedAt) ? r.finishedAt : r.endsAt;
      const start = Number.isFinite(r.startedAt) ? r.startedAt : end - r.duration;
      if (Number.isFinite(start) && Number.isFinite(end) && start + 1e-6 >= h.startedAt && end <= h.startedAt + LOCAL_CONTEST.duration + .1 && Number.isFinite(r.score) && r.duration > 0 && r.distance > 0) {
        h.waves.push({ id: r.id, score: Math.round(number(r.score, 0, 100000)), success: r.success === true, duration: number(r.duration, 0, 600), distance: number(r.distance, 0, 5000) });
        h.total = sumBest(h.waves); announce(s, `Onda ${h.waves.length}/${LOCAL_CONTEST.maxWaves}: ${h.waves.at(-1).score} pontos. As duas melhores somam ${h.total}.`);
      }
    }
    if (h.elapsed >= LOCAL_CONTEST.duration - 1e-6 || h.waves.length >= LOCAL_CONTEST.maxWaves) finishHeat(s);
  }
  return s;
}
function add(actions, id, label, extra = {}) { actions.push({ id, label, ...extra }); }
export function getLifeActions(s, actor) {
  const a = []; if (!onFoot(actor)) return a;
  if (s.activity) { add(a, 'cancel-action', 'Cancelar ação'); return a; }
  if (s.atHome) {
    if (closeTo(actor, LIFE_PLACES.entrance)) add(a, 'leave-home', 'Sair para a ilha');
    if (closeTo(actor, LIFE_PLACES.bed, REACH.bed) && !isHeatRunning(s)) add(a, 'rest', 'Descansar até o próximo dia');
    if (closeTo(actor, LIFE_PLACES.desk, 2.3)) add(a, 'save', 'Salvar vida da ilha');
    return a;
  }
  if (closeTo(actor, LIFE_PLACES.door)) add(a, 'enter-home', 'Entrar em casa');
  if (closeTo(actor, LIFE_PLACES.kiosk, REACH.kiosk)) {
    if (!s.job && !isHeatRunning(s)) {
      if (!s.claimedJobs.includes(`cleanup:${s.day}`)) add(a, 'job-cleanup', 'Trabalhar: limpeza da orla · R$ 80');
      if (!s.claimedJobs.includes(`delivery:${s.day}`)) add(a, 'job-delivery', 'Trabalhar: entrega ao farol · R$ 140');
    }
    if (s.job?.kind === 'cleanup' && s.job.collected.length === CLEANUP_SPOTS.length) add(a, 'deposit-cleanup', 'Depositar sacola no coletor');
    if (s.job?.kind === 'delivery' && s.job.stage === 'pickup') add(a, 'pickup-delivery', 'Pegar encomenda do farol');
    if (!s.job && !isHeatRunning(s)) {
      if(s.championship?.phase==='registered'){
        if(cupOpen(actor))add(a,'start-cup','Ir para a bateria da Copa');
        add(a,'cancel-cup','Cancelar inscrição na Copa');
      }else if (s.heat?.phase === 'ready') add(a, 'start-heat', 'Iniciar bateria · 3 minutos');
      else{
        if(cupOpen(actor))add(a,'signup-cup','Inscrever-se na Copa do Farol · grátis');
        add(a, 'signup', 'Inscrever-se no Desafio do Farol · grátis');
      }
    }
  }
  if (s.job?.kind === 'cleanup') for (const p of CLEANUP_SPOTS) if (!s.job.collected.includes(p.id) && closeTo(actor, p, REACH.collect)) add(a, `collect:${p.id}`, `Recolher resíduo · ${p.label}`);
  if (s.job?.kind === 'delivery' && s.job.stage === 'carrying' && closeTo(actor, LIFE_PLACES.depot, REACH.depot)) add(a, 'finish-delivery', 'Entregar material no depósito');
  return a.concat(getDistrictActions(s,actor,isHeatRunning(s)),getWorkshopActions(s,actor,isHeatRunning(s)));
}
/** Revalida proximidade/estado. Não confia no botão previamente renderizado. */
export function interactIslandLife(s, id, actor) {
  const workshop=interactWorkshop(s,id,actor,isHeatRunning(s));if(workshop)return workshop;
  const local=typeof id==='string'?interactDistrict(s,id,actor,isHeatRunning(s)):null;if(local)return local;
  if (!getLifeActions(s, actor).some(a => a.id === id)) return makeResult(false, 'Aproxime-se do local correto, a pé, para essa ação.');
  if (id === 'cancel-action') { s.activity = null; announce(s, 'Ação cancelada.'); }
  else if (id === 'enter-home') { s.atHome = true; announce(s, 'Em casa. A cama descansa; a mesa salva a vida da ilha.'); return makeResult(true, s.notice, { type: 'teleport', ...LIFE_PLACES.entrance, yaw: 0 }); }
  else if (id === 'leave-home') { s.atHome = false; announce(s, 'De volta à ilha.'); return makeResult(true, s.notice, { type: 'teleport', x: LIFE_PLACES.door.x, z: LIFE_PLACES.door.z - 1.2, yaw: Math.PI }); }
  else if (id === 'rest') {
    if (s.job) return makeResult(false, 'Conclua o serviço que está carregando antes de descansar.');
    beginActivity(s, id, LIFE_PLACES.bed, 8); announce(s, 'Descansando. Fique junto da cama por 8 segundos.');
  } else if (id === 'save') return makeResult(true, 'Salvando progresso local da vida da ilha.', { type: 'save' });
  else if (id === 'job-cleanup' || id === 'job-delivery') {
    const kind = id === 'job-cleanup' ? 'cleanup' : 'delivery';
    s.job = { id: `${kind}:${s.day}`, kind, day: s.day, stage: kind === 'delivery' ? 'pickup' : 'collect', collected: [], distance: 0, previous: { x: actor.x, z: actor.z } };
    announce(s, kind === 'cleanup' ? 'Recolha os 3 resíduos marcados na orla e devolva a sacola ao quiosque.' : 'Retire a encomenda no balcão e leve-a ao depósito ao lado do farol.');
  } else if (id.startsWith('collect:')) beginActivity(s, id, CLEANUP_SPOTS.find(p => p.id === id.slice(8)), 1.5);
  else if (id === 'pickup-delivery') beginActivity(s, id, LIFE_PLACES.kiosk, 1.2);
  else if (id === 'deposit-cleanup') {
    if (s.job.distance < 25) return makeResult(false, 'O serviço exige percorrer a orla. Atalhos de posição não contam.');
    beginActivity(s, id, LIFE_PLACES.kiosk, 2);
  } else if (id === 'finish-delivery') {
    if (s.job.distance < 60) return makeResult(false, 'Leve a encomenda pela ilha. Atalhos de posição não contam como entrega.');
    beginActivity(s, id, LIFE_PLACES.depot, 2);
  } else if(id==='signup-cup'){
    s.cupSequence++;
    s.championship=createCup(`copa:${s.cupSequence}`,s.day);
    announce(s,'Inscrição na Copa confirmada. Lia, Igor e Nara disputam a bateria. Avance quando estiver pronto.');
  }else if(id==='start-cup'){
    if(!beginCup(s.championship,actor.time,actor.crowdActors))return makeResult(false,'Não foi possível iniciar a chamada da Copa.');
    announce(s,'Dirija-se às boias e vire a prancha para a praia. O tempo da bateria começa com todos no pico.');
  }else if(id==='cancel-cup'){
    cancelLifeHeat(s,'Inscrição cancelada');
  } else if (id === 'signup') {
    s.heatSequence++; s.heat = { id: `farol:${s.heatSequence}`, phase: 'ready', countdown: LOCAL_CONTEST.countdown, elapsed: 0, waves: [], total: 0, prize: 0, baselineRunId: integer(actor.runSerial), startedAt: number(actor.time), startWave: integer(actor.totalWaves) };
    announce(s, 'Inscrição feita. Prepare-se e inicie a bateria no balcão. Duas melhores ondas; até três tentativas.');
  } else if (id === 'start-heat') { s.heat.phase = 'countdown'; s.heat.countdown = LOCAL_CONTEST.countdown; announce(s, 'Largada em 5 segundos. Bateria individual, sem adversários fictícios.'); }
  return makeResult(true, s.notice);
}
export function getLifeObjective(s) {
  if (s.activity) return { title: s.activity.id === 'rest' ? 'Descanso em casa' : 'Usando objeto', detail: `${Math.ceil(Math.max(0, s.activity.duration - s.activity.elapsed))} s · mantenha-se próximo`, target: s.activity.target };
  const district=getDistrictObjective(s);if(district)return district;
  if (s.job?.kind === 'cleanup') {
    const p = CLEANUP_SPOTS.find(p => !s.job.collected.includes(p.id));
    return p ? { title: 'Limpeza da orla', detail: `${s.job.collected.length}/3 recolhidos · ${p.label}`, target: p } : { title: 'Devolver a sacola', detail: 'Coletor do quiosque · R$ 80 ao concluir', target: LIFE_PLACES.kiosk };
  }
  if (s.job?.kind === 'delivery') return s.job.stage === 'pickup' ? { title: 'Retirar encomenda', detail: 'Balcão do quiosque', target: LIFE_PLACES.kiosk } : { title: 'Entrega ao farol', detail: 'Depósito ao lado do farol · R$ 140 ao concluir', target: LIFE_PLACES.depot };
  const cup=s.championship;
  if(cup?.phase==='registered')return{title:CUP.name,detail:'Inscrito · volte ao balcão para iniciar a chamada',target:LIFE_PLACES.kiosk};
  if(isCupRunning(cup)){
    if(cup.phase==='staging')return{title:'Chamada da Copa',detail:`${cup.inPeak}/4 no pico · ${Math.ceil(cup.prep)} s para chegar e mirar a praia`,target:LANE};
    if(cup.phase==='countdown')return{title:CUP.name,detail:`Sirene em ${Math.ceil(cup.countdown)} s · aguarde no pico`,target:LANE};
    return{title:CUP.name,detail:`${Math.ceil(cup.remaining)} s · até 3 ondas, somam as 2 melhores`,target:LANE};
  }
  if (isHeatRunning(s)) return { title: s.heat.phase === 'countdown' ? `Largada em ${Math.ceil(s.heat.countdown)}` : 'Desafio do Farol', detail: `${Math.max(0, Math.ceil(LOCAL_CONTEST.duration - s.heat.elapsed))} s · ${s.heat.waves.length}/3 ondas · ${s.heat.total} pontos`, target: { x: 0, z: -66 } };
  return { title: s.atHome ? 'Sua casa' : 'Vida na ilha', detail: s.atHome ? 'Cama para descansar · mesa para salvar · porta para sair' : 'Casa, trabalho, Copa com rivais e Desafio solo. Inscrições da Copa das 8h às 21h.', target: s.atHome ? LIFE_PLACES.entrance : LIFE_PLACES.kiosk };
}
/** Only local progression is persisted. In-flight heat/action is not replayed on reload. */
export function serializeIslandLife(s) {
  return JSON.stringify({ version: LIFE_SAVE_VERSION, day: s.day, wallet: s.wallet, clock: s.clock,
    job: s.job ? { ...s.job, previous: null } : null, claimedJobs: s.claimedJobs,
    completedJobs: s.completedJobs, heatSequence: s.heatSequence, records: s.records,
    cupSequence:s.cupSequence,cupRecords:s.cupRecords,workshop:s.workshop,
    interruptedHeat: isHeatRunning(s), revision: s.revision });
}
export function loadIslandLife(raw) {
  const s = baseState(); let p;
  try { p = typeof raw === 'string' ? JSON.parse(raw) : raw; } catch { s.loadStatus = 'corrupt'; s.notice = 'Save inválido: a vida da ilha iniciou sem substituir o arquivo antigo.'; return s; }
  if (!p || typeof p !== 'object' || Array.isArray(p) || p.version !== LIFE_SAVE_VERSION) { s.loadStatus = 'unsupported'; s.notice = 'Save de versão desconhecida: uma nova sessão foi iniciada.'; return s; }
  s.day = Math.max(1, integer(p.day, 1, 1000000)); s.wallet = integer(p.wallet); s.clock = number(p.clock); s.completedJobs = integer(p.completedJobs); s.heatSequence = integer(p.heatSequence);
  s.workshop=restoreWorkshop(p.workshop,s.day,s.clock);
  s.claimedJobs = Array.isArray(p.claimedJobs) ? [...new Set(p.claimedJobs.filter(v => typeof v === 'string' && /^(cleanup|delivery|district-survey):\d{1,7}$/.test(v)))].slice(-128) : [];
  const j = p.job;
  if (j && ['cleanup', 'delivery'].includes(j.kind) && Number.isSafeInteger(j.day) && j.day >= 1 && j.day <= s.day && j.id === `${j.kind}:${j.day}` && !s.claimedJobs.includes(j.id)) s.job = { id: j.id, kind: j.kind, day: j.day, stage: j.kind === 'delivery' && j.stage === 'carrying' ? 'carrying' : j.kind === 'delivery' ? 'pickup' : 'collect', collected: Array.isArray(j.collected) ? CLEANUP_SPOTS.map(p => p.id).filter(id => j.collected.includes(id)) : [], distance: number(j.distance, 0, 100000), previous: null };
  if(!s.job)s.job=restoreDistrictJob(j,s.day,s.claimedJobs);
  const r = p.records;
  if (r && typeof r === 'object') s.records = { bestTotal: integer(r.bestTotal, 0, 200000), completed: integer(r.completed), medal: ['bronze', 'prata', 'ouro'].includes(r.medal) ? r.medal : null, firstPrizePaid: r.firstPrizePaid === true,
    recent: Array.isArray(r.recent) ? r.recent.slice(0, 12).filter(v => v && typeof v.id === 'string' && /^farol:\d+$/.test(v.id)).map(v => ({ id: v.id, day: Math.max(1, integer(v.day, 1)), total: integer(v.total, 0, 200000), medal: ['bronze', 'prata', 'ouro'].includes(v.medal) ? v.medal : null, waves: integer(v.waves, 0, 3) })) : [] };
  const c=p.cupRecords;
  if(c&&typeof c==='object'){
    const available=new Set(['player',...RIVALS.map(x=>x.id)]);
    const optionalPlace=x=>Number.isSafeInteger(x)&&x>=1&&x<=4?x:null;
    s.cupRecords={completed:integer(c.completed),wins:integer(c.wins),bestPlace:optionalPlace(c.bestPlace),
      settledThrough:integer(c.settledThrough),paidThroughDay:integer(c.paidThroughDay,0,s.day),
      recent:Array.isArray(c.recent)?c.recent.slice(0,12).filter(v=>typeof v?.id==='string'&&/^copa:\d+$/.test(v.id)).map(v=>({
        id:v.id,day:integer(v.day,1,s.day),place:optionalPlace(v.place),total:integer(v.total,0,2000),award:integer(v.award,0,320),
        rankings:Array.isArray(v.rankings)?v.rankings.slice(0,4).filter(x=>available.has(x?.id)).map(x=>({id:x.id,place:optionalPlace(x.place),total:integer(x.total,0,2000),best:integer(x.best,0,1000),waves:integer(x.waves,0,CUP.maxRides)})):[]
      })):[]};
  }
  s.cupSequence=Math.max(s.cupRecords.settledThrough,integer(p.cupSequence));
  s.revision = integer(p.revision); s.loadStatus = 'loaded';
  s.notice = p.interruptedHeat ? 'Progresso recuperado. A bateria em andamento foi cancelada no recarregamento, sem prêmio.' : 'Vida da ilha recuperada. Você retorna à praia com saldo e serviços preservados.';
  return s;
}
export function saveIslandLife(s, storage) {
  if (!storage?.setItem) return makeResult(false, 'Salvamento indisponível neste navegador.');
  try { storage.setItem(LIFE_SAVE_KEY, serializeIslandLife(s)); s.loadStatus = 'loaded'; return makeResult(true, 'Vida da ilha salva neste navegador.'); }
  catch { return makeResult(false, 'Não foi possível salvar. Verifique o armazenamento do navegador.'); }
}

/** Paid workshop operations commit only after the complete save is written. No partial wallet mutation. */
export function transactWorkshop(s,id,actor,storage){
 if(typeof id!=='string'||!id.startsWith('workshop:'))return makeResult(false,'Transação de oficina inválida.');
 const candidate=structuredClone(s),result=interactIslandLife(candidate,id,actor);
 if(!result.ok)return result;
 if(result.effect?.type==='workshop-save'){
  const saved=saveIslandLife(candidate,storage);
  if(!saved.ok)return makeResult(false,`${saved.message} Nada foi cobrado ou retirado; tente novamente.`);
 }
 Object.assign(s,candidate);return result;
}
