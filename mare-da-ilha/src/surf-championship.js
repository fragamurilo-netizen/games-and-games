/** Copa do Farol: an offline heat with four actors, one physical controller and one judge. */
import { createState, step, STEP } from './simulation.js';
import { clamp, dayAt, waveAt } from './world.js';

export const CUP = Object.freeze({
  name:'Copa do Farol', open:8*60, close:21*60, prep:95, countdown:3, duration:120,
  maxRides:3, counted:2, awards:Object.freeze({1:320,2:180,3:95}), minimum:400
});
export const RIVALS = Object.freeze([
  {id:'lia',name:'Lia Pacheco',style:'Procura paredes fortes e encadeia curvas',lane:-16,z:-62,energy:1.23,angle:.49,rhythm:1.12,bias:.06},
  {id:'igor',name:'Igor Diniz',style:'Lê cedo as séries e prefere linhas limpas',lane:9,z:-59,energy:1.06,angle:.22,rhythm:.78,bias:-.035},
  {id:'nara',name:'Nara Reis',style:'Arrisca ondas menores e mudanças bruscas de borda',lane:22,z:-61,energy:.95,angle:.67,rhythm:1.35,bias:-.07}
].map(Object.freeze));
export const LANE = Object.freeze({x:0,z:-60});
const entrants = ['player',...RIVALS.map(r=>r.id)];
const name = id=>id==='player'?'Você':RIVALS.find(r=>r.id===id)?.name??'Surfista';
const finite=(n,lo,hi)=>Number.isFinite(n)?clamp(n,lo,hi):lo;
const angle=a=>Math.atan2(Math.sin(a),Math.cos(a));
const inPeak=a=>!!a&&a.mode==='paddle'&&a.z>=-80&&a.z<=-44&&Math.abs(a.x)<=39;
const inCatchArea=a=>!!a&&a.mode==='paddle'&&a.z>=-92&&a.z<=-31&&Math.abs(a.x)<=51;
const partyModes=new Set(['staging','countdown','active']);
export const isCupRunning=h=>partyModes.has(h?.phase);
export function cupOpen(actor,forcedOffset) {
  const minute=actor?.dayClock?.minuteOfDay??dayAt(finite(actor?.time,0,1e9),forcedOffset??actor?.dayOffset).minuteOfDay;
  return minute>=CUP.open&&minute<CUP.close;
}
export function createCup(id, day) {
  const k=Math.max(0,(day-1)%entrants.length);
  return {id,day,phase:'registered',prep:CUP.prep,remaining:CUP.duration,countdown:CUP.countdown,
    priority:[...entrants.slice(k),...entrants.slice(0,k)],people:entrants.map(id=>({id,name:name(id),waves:[],lastId:0})),
    bodies:{},waves:{},serial:0,startedAt:null,deadline:null,result:null,lastDecision:'',inPeak:0};
}
function copyRacer(r,from,time) {
  const body=createState(),fallback={x:r.lane,z:8,y:0,yaw:Math.PI,vx:0,vz:0};
  const a=from?.find(x=>x.id===r.id)||fallback, w=waveAt(a.x,a.z,time);
  const water=w.depth>.45&&w.ground<-.19;
  Object.assign(body,{x:a.x,z:a.z,y:Number.isFinite(a.y)?a.y:water?w.height:w.ground,yaw:Number.isFinite(a.yaw)?a.yaw:0,time,
    mode:water?'paddle':'walk',speed:Math.min(water?2.34:4.15,Math.hypot(a.vx||0,a.vz||0)),waterDepth:w.depth,contestActive:true,
    priorRides:a.rides||0,priorWipeouts:a.wipeouts||0});
  return body;
}
export function beginCup(h,time,crowdActors=[]) {
  if(h?.phase!=='registered'||!Number.isFinite(time))return false;
  h.phase='staging';h.stagedAt=time;h.lastStepAt=time;
  for(const r of RIVALS)h.bodies[r.id]=copyRacer(r,crowdActors,time);
  return true;
}
export function cancelCup(h,why='Bateria interrompida') {
  if(!h||!(h.phase==='registered'||isCupRunning(h)))return false;
  h.phase='cancelled';h.lastDecision=why;h.serial++;return true;
}

// Numeric scores are hundredths of a point. One rubric for everyone; no NPC bonus or preset results.
export function judgeRide(run) {
  const clean=run.success===true;
  const wall=finite(run.takeoffEnergy??1,0,2.6);
  const distance=finite(run.distance,0,90),duration=finite(run.duration,0,20),speed=finite(run.peakSpeed,0,13);
  const turns=finite(run.turnAmount,0,8),rhythm=finite(run.controlTime??0,0,20);
  const sections={
    onda:Math.round(clamp((wall-.65)/1.05,0,1)*235),
    linha:Math.round((clamp(distance/52,0,1)*.73+clamp(speed/8,0,1)*.27)*245),
    manobras:Math.round(clamp(turns/2.6,0,1)*280),
    controle:Math.round((clamp(duration/10,0,1)*.42+clamp(rhythm/8,0,1)*.28+(clean?.30:0))*240)
  };
  let score=Object.values(sections).reduce((s,v)=>s+v,0);
  if(!clean)score=Math.min(420,Math.round(score*.67));
  return {score:Math.min(1000,score),sections,clean,reason:clean?'saída limpa':run.reason==='wave-lost'?'perdeu a onda':'queda'};
}
export function cupStandings(h) {
  if(!h)return [];
  const ranked=h.people.map(p=>{
    const scores=p.waves.map(w=>w.score).sort((a,b)=>b-a);
    return {id:p.id,name:p.name,total:scores.slice(0,CUP.counted).reduce((a,b)=>a+b,0),best:scores[0]||0,waves:p.waves.length,clean:p.waves.some(w=>w.clean)};
  }).sort((a,b)=>b.total-a.total||b.best-a.best||entrants.indexOf(a.id)-entrants.indexOf(b.id));
  return ranked.map((r,i)=>({...r,place:i>0&&ranked[i-1].total===r.total&&ranked[i-1].best===r.best?
    ranked.findIndex(q=>q.total===r.total&&q.best===r.best)+1:i+1}));
}
export const cupScore = n=>(Number(n||0)/100).toLocaleString('pt-BR',{minimumFractionDigits:2,maximumFractionDigits:2});
const person=(h,id)=>h.people.find(a=>a.id===id);
const riders=(h,player)=>({player,...h.bodies});
function candidate(a,key,t) {
  if(!inCatchArea(a)||Math.cos(a.yaw)<.45)return false;
  const w=waveAt(a.x,a.z,t);
  return w.crestKey===key&&w.crestDistance>.78&&w.crestDistance<10.5&&w.energy>.94&&w.depth>.85;
}
function waveState(h,key) {
  const archive=h.waves;
  if(!Object.hasOwn(archive,key)){
    archive[key]={claimed:null,owner:null,until:0,passed:[]};
    const keys=Object.keys(archive);if(keys.length>28)delete archive[keys[0]];
  }
  return archive[key];
}
export function requestCupWave(h,id,body,w,player) {
  if(!isCupRunning(h))return {ok:true};
  if(h.phase!=='active')return {ok:false,reason:'Aguarde a largada perto das boias.'};
  if(body.time>h.deadline)return {ok:false,reason:'A sirene encerrou a bateria.'};
  if(!inCatchArea(body))return {ok:false,reason:'Na Copa, pegue a onda dentro da área das boias.'};
  const member=person(h,id);
  if(!member||member.waves.length>=CUP.maxRides)return {ok:false,reason:'Você já usou suas três ondas.'};
  if(!Number.isInteger(w.crestKey))return {ok:false,reason:'Aguarde a próxima crista.'};
  const item=waveState(h,w.crestKey), t=body.time;
  if(item.claimed)return {ok:false,reason:`Onda de ${name(item.claimed)}. Aguarde a próxima.`};
  if(item.owner&&t>item.until){
    item.passed.push(item.owner);item.owner=null;
  }
  if(!item.owner){
    const all=riders(h,player);all[id]=body;
    item.owner=h.priority.find(k=>!item.passed.includes(k)&&person(h,k).waves.length<CUP.maxRides&&candidate(all[k],w.crestKey,t))??null;
    item.until=t+1.18;
  }
  if(item.owner!==id)return {ok:false,reason:item.owner?`Prioridade de ${name(item.owner)}. Guarde sua remada.`:'Esta crista já passou da janela.'};
  item.claimed=id;h.priority=h.priority.filter(k=>k!==id).concat(id);
  h.lastDecision=`${name(id)} pegou a onda. A prioridade passou para ${name(h.priority[0])}.`;
  h.serial++;
  return {ok:true};
}
function navigate(body,target){
  const dx=target.x-body.x,dz=target.z-body.z,d=Math.hypot(dx,dz);
  const e=angle(Math.atan2(dx,dz)-body.yaw);
  return {steer:clamp(e*2.45,-1,1),throttle:Math.abs(e)<.67&&d>1.15?1:0,pop:false};
}
function rivalInput(h,r,a) {
  if(a.mode==='ride'){
    const target=r.bias+r.angle*Math.sin(a.rideTime*r.rhythm+.31);
    return {steer:clamp(angle(target-a.yaw)*2.55,-1,1),throttle:0,pop:false};
  }
  const p=person(h,r.id);
  if(p.waves.length>=CUP.maxRides)return navigate(a,{x:r.lane+Math.sign(r.lane)*4,z:-52});
  if(['landed','wipeout'].includes(a.mode)){a.laneReady=false;return {};}
  const d=Math.hypot(a.x-r.lane,a.z-r.z);
  if(a.mode==='paddle'&&d<2.4)a.laneReady=true;
  if(a.mode!=='paddle'||Math.abs(a.x-r.lane)>7||a.z>-37.5||a.z<-76)a.laneReady=false;
  if(!a.laneReady)return navigate(a,{x:r.lane,z:r.z});
  const e=angle(-a.yaw),w=waveAt(a.x,a.z,a.time);
  const ready=h.phase==='active'&&w.energy>=r.energy&&w.crestDistance>=2.0&&w.crestDistance<10.4&&Math.abs(e)<.44;
  return {steer:clamp(e*2.30,-1,1),throttle:ready?1:0,pop:ready};
}
function submitRide(h,id,run) {
  const row=person(h,id);
  if(!row||!run||!Number.isSafeInteger(run.id)||run.id<=row.lastId)return;
  row.lastId=run.id;
  if(row.waves.length>=CUP.maxRides||!(run.startedAt>=h.startedAt-STEP*.5)||!(run.finishedAt<=h.deadline+STEP*.5)||run.duration<=0||run.distance<=0)return;
  if(h.waves[run.crestKey]?.claimed!==id)return;
  const verdict=judgeRide(run);row.waves.push({id:run.id,key:run.crestKey,...verdict});
  h.lastDecision=`${row.name}: ${cupScore(verdict.score)} · ${verdict.reason}`;
  h.serial++;
}
function finish(h) {
  h.phase='finished';h.finishedAt=h.deadline-h.remaining;
  const rankings=cupStandings(h),user=rankings.find(r=>r.id==='player');
  h.result={id:h.id,day:h.day,rankings,place:user.place,total:user.total,award:user.total>=CUP.minimum&&user.clean?CUP.awards[user.place]??0:0};
  h.lastDecision=`Fim de bateria: ${user.place}º lugar · ${cupScore(user.total)}`;h.serial++;
}
export function stepCup(h,player,dt,{canMove=()=>true}={}) {
  if(!isCupRunning(h)||!player||!Number.isFinite(dt)||dt<=0)return null;
  const time=player.time;
  if(!Number.isFinite(time)||time<=h.lastStepAt)return null;
  h.lastStepAt=time;
  for(const r of RIVALS){
    const body=h.bodies[r.id];if(!body)continue;
    body.time=time-dt;
    const admissible=(x,z,b)=>{
      if(!canMove(x,z,b))return false;
      const radius=b.mode==='walk'?.63:1.38;
      return Object.entries(riders(h,player)).every(([k,a])=>k===r.id||!a||Math.hypot(x-a.x,z-a.z)>=radius||Math.hypot(b.x-a.x,b.z-a.z)<=Math.hypot(x-a.x,z-a.z));
    };
    step(body,rivalInput(h,r,body),dt,admissible,(a,w)=>requestCupWave(h,r.id,a,w,player));
  }
  if(h.phase==='staging'||h.phase==='countdown'){
    h.prep=Math.max(0,CUP.prep-(time-h.stagedAt));
    h.inPeak=Object.values(riders(h,player)).filter(a=>inPeak(a)&&Math.cos(a.yaw)>.47).length;
    if(h.prep<=1e-6){cancelCup(h,'A chamada terminou antes de todos chegarem ao pico.');return null;}
    if(h.inPeak===4){
      if(h.phase==='staging'){h.phase='countdown';h.countAt=time;}
      h.countdown=Math.max(0,CUP.countdown-(time-h.countAt));
      if(h.countdown<=1e-6){
        h.phase='active';h.startedAt=time;h.deadline=time+CUP.duration;
        for(const [id,a] of Object.entries(riders(h,player)))person(h,id).lastId=a.runSerial;
        h.lastDecision='Valendo. Só uma prancha por crista; espere sua prioridade.';h.serial++;
      }
    }else{h.phase='staging';h.countdown=CUP.countdown;}
  }else{
    for(const [id,a] of Object.entries(riders(h,player)))submitRide(h,id,a?.lastRun);
    h.remaining=Math.max(0,h.deadline-time);
    if(h.remaining<=1e-6||h.people.every(p=>p.waves.length>=CUP.maxRides)){finish(h);return h.result;}
  }
  return null;
}
