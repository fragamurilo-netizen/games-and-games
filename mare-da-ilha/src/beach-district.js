import {ROOM,inWorkshopRoom} from './workshop-room.js';
// Beco da Restinga: a small, original coastal neighborhood, in metres (+Z inland).
const point=(x,z)=>Object.freeze({x,z});
const lot=(x,z,w,d)=>Object.freeze({minX:x-w/2,maxX:x+w/2,minZ:z-d/2,maxZ:z+d/2});
export const DISTRICT_ID='beco-restinga';
export const DISTRICT_NAME='Beco da Restinga';
export const DISTRICT_SURVEY=Object.freeze({kind:'district-survey',payout:110,minTravel:42});
export const DISTRICT_PLACES=Object.freeze({
  workshop:Object.freeze({id:'oficina',label:'Oficina das Quilhas',point:point(-46,39),plot:lot(-46,34.7,7.2,5.6),radius:2.6}),
  nursery:Object.freeze({id:'viveiro',label:'Viveiro de Restinga',point:point(-58,51),plot:lot(-62,48.6,6.3,5),radius:2.5}),
  lookout:Object.freeze({id:'vigia',label:'Mirante da Vigia',point:point(-74,62.5),plot:lot(-77.5,61,5.4,4.6),radius:2.5})
});
// A public-sided shaping bay, reached via the west side of the workshop, not the cash counter.
export const SHAPING_BAY=Object.freeze({point:point(-51.5,36.2),table:point(-51.5,35),radius:1.15});
export const DISTRICT_ROADS=Object.freeze([
  Object.freeze({id:'beco',width:2.15,points:Object.freeze([[-27,24.6],[-32,21],[-36,21],[-39,28],[-39.7,37.5],[-46,39],[-51,43],[-56,47],[-58,51],[-63,54],[-68,57],[-73,59],[-74,62.5],[-76,67],[-77,73],[-72,78],[-65,82]].map(p=>point(...p)))}),
  Object.freeze({id:'desvio-mirante',width:1.15,points:Object.freeze([[-74,62.5],[-77,62.6],[-79.1,62.1]].map(p=>point(...p)))}),
  Object.freeze({id:'acesso-deposito',width:1.35,points:Object.freeze([[-76,67],[-71,65],[-68,64.8],[-65,65]].map(p=>point(...p)))}),
  Object.freeze({id:'acesso-bancada',width:.87,points:Object.freeze([[-47,39],[-50,38.7],[-51.5,37.7],[-51.5,36.2]].map(p=>point(...p)))})
]);
const distance=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
function segmentDistance(x,z,a,b){const dx=b.x-a.x,dz=b.z-a.z,k=Math.max(0,Math.min(1,((x-a.x)*dx+(z-a.z)*dz)/(dx*dx+dz*dz)));return Math.hypot(x-a.x-k*dx,z-a.z-k*dz);}
export function districtRoadDistance(x,z,road){let best=Infinity;for(let i=1;i<road.points.length;i++)best=Math.min(best,segmentDistance(x,z,road.points[i-1],road.points[i]));return best;}
const nearDistrict=(x,z)=>x>=-86&&x<=-24&&z>=17&&z<=86;
export function districtPathAt(x,z){return nearDistrict(x,z)&&DISTRICT_ROADS.some(r=>districtRoadDistance(x,z,r)<=r.width);}
export function districtReserveAt(x,z){return nearDistrict(x,z)&&(DISTRICT_ROADS.some(r=>districtRoadDistance(x,z,r)<r.width+2)||Object.values(DISTRICT_PLACES).some(p=>x>p.plot.minX-2&&x<p.plot.maxX+2&&z>p.plot.minZ-2&&z<p.plot.maxZ+2));}
// Only solid walls/furniture. All doors, the nursery entry and lookout walkway stay open.
export const DISTRICT_COLLIDERS=Object.freeze([
  lot(SHAPING_BAY.table.x,SHAPING_BAY.table.z,2.5,.75),lot(ROOM.left,34.1,.15,4.85),lot(ROOM.right,34.1,.15,4.85),lot(-46,ROOM.back,7.36,.16),
  lot(-48.255,ROOM.front,2.73,.16),lot(-43.745,ROOM.front,2.73,.16),
  lot(-48.98,33.5,.66,2.65),lot(-43.31,32.44,1.39,.66),lot(-46.1,32.15,1.80,.53),lot(-48.65,37.1,.45,.45),lot(-43.35,37.1,.45,.45),
  lot(-63.38,47.8,.45,2.35),lot(-62.22,47.8,.45,2.35),lot(-61.05,47.8,.45,2.35),
  lot(-64.95,48.8,.26,4.6),lot(-62,46.2,5.9,.26),lot(-59.05,47.2,.26,2.1),
  lot(-79.85,61.05,.26,3),lot(-78.1,59.55,3.5,.26),lot(-78.15,61.1,.85,.45)
]);
export function districtSolidAt(x,z,r=.16){return nearDistrict(x,z)&&DISTRICT_COLLIDERS.some(b=>x>=b.minX-r&&x<=b.maxX+r&&z>=b.minZ-r&&z<=b.maxZ+r);}
function close(actor,p){return Number.isFinite(actor?.x)&&Number.isFinite(actor?.z)&&distance(actor,p.point)<=p.radius;}
const available=actor=>actor?.mode==='walk'&&!actor.vehicle&&!actor.paused;
const onSurvey=s=>s.job?.kind===DISTRICT_SURVEY.kind;
const token=day=>`${DISTRICT_SURVEY.kind}:${day}`;
const stopIds=Object.freeze(['viveiro','vigia']);
const answer=(ok,message)=>({ok,message});
function announce(s,message){s.notice=message;s.revision++;}
const actions=Object.freeze({start:'district:start',nursery:'district:check-nursery',lookout:'district:check-marker',finish:'district:sign-ledger'});
const activityData=Object.freeze({
  [actions.nursery]:{p:DISTRICT_PLACES.nursery,duration:2.4},[actions.lookout]:{p:DISTRICT_PLACES.lookout,duration:2.4},[actions.finish]:{p:DISTRICT_PLACES.workshop,duration:2}
});
export function districtActivityReach(id){return activityData[id]?.p.radius??null;}
export function getDistrictActions(s,actor,heatRunning=false){
  if(!available(actor)||s.atHome||s.activity||heatRunning||inWorkshopRoom(actor.x,actor.z))return[];
  const p=DISTRICT_PLACES;
  if(!s.job&&!s.claimedJobs.includes(token(s.day))&&close(actor,p.workshop))return[{id:actions.start,label:'Vistoriar a restinga · R$ 110'}];
  if(!onSurvey(s))return[];
  const stage=s.job.collected.length;
  if(stage===0&&close(actor,p.nursery))return[{id:actions.nursery,label:'Conferir as mudas da restinga'}];
  if(stage===1&&close(actor,p.lookout))return[{id:actions.lookout,label:'Conferir a sinalização do mirante'}];
  if(stage===2&&close(actor,p.workshop))return[{id:actions.finish,label:'Entregar a ficha na oficina'}];
  return [];
}
export function interactDistrict(s,id,actor,heatRunning=false){
  if(!id.startsWith('district:'))return null;
  if(!getDistrictActions(s,actor,heatRunning).some(a=>a.id===id))return answer(false,'Vá a pé até o ponto da vistoria indicado no mapa.');
  if(id===actions.start){s.job={id:token(s.day),kind:DISTRICT_SURVEY.kind,day:s.day,stage:'survey',collected:[],distance:0,previous:{x:actor.x,z:actor.z}};announce(s,'Pegou a ficha. Confira as mudas do viveiro e a sinalização do mirante antes de voltar à oficina.');return answer(true,s.notice);}
  if(id===actions.finish&&s.job.distance<DISTRICT_SURVEY.minTravel)return answer(false,'Faça a vistoria pelo beco. Atalhos de posição não contam como percurso.');
  const a=activityData[id];s.activity={id,target:{...a.p.point},elapsed:0,duration:a.duration};s.revision++;return answer(true,'Mantenha-se ao lado do objeto até concluir.');
}
// Called by the shared life clock after proximity/timer validation. A pending action cannot pay twice.
export function finishDistrictActivity(s,a){
  if(!a?.id?.startsWith('district:'))return false;
  if(!onSurvey(s))return true;
  const n=s.job.collected.length;
  if(a.id===actions.nursery&&n===0){s.job.collected.push(stopIds[0]);announce(s,'Mudas firmes. Siga pelo beco até a placa na Vigia.');}
  else if(a.id===actions.lookout&&n===1){s.job.collected.push(stopIds[1]);announce(s,'Sinal da trilha conferido. Devolva a ficha à Oficina das Quilhas.');}
  else if(a.id===actions.finish&&n===2&&s.job.distance>=DISTRICT_SURVEY.minTravel&&!s.claimedJobs.includes(s.job.id)){
    s.wallet+=DISTRICT_SURVEY.payout;s.claimedJobs=[...s.claimedJobs,s.job.id].slice(-128);s.completedJobs++;s.job=null;announce(s,'Vistoria concluída. A oficina pagou R$ 110 pela manutenção da trilha.');
  }
  return true;
}
export function getDistrictObjective(s){
  if(!onSurvey(s))return null;
  const stage=s.job.collected.length,p=stage===0?DISTRICT_PLACES.nursery:stage===1?DISTRICT_PLACES.lookout:DISTRICT_PLACES.workshop;
  return{title:'Vistoria da restinga',detail:stage===2?'2/2 conferidos · devolva a ficha para receber R$ 110':`${stage}/2 conferidos · ${p.label}`,target:p.point};
}
export function restoreDistrictJob(job,day,claimedJobs){
  if(job?.kind!==DISTRICT_SURVEY.kind||!Number.isSafeInteger(job.day)||job.day<1||job.day>day||job.id!==token(job.day)||claimedJobs.includes(job.id))return null;
  const collected=[];for(const id of stopIds){if(!Array.isArray(job.collected)||!job.collected.includes(id))break;collected.push(id);}
  return{id:job.id,kind:job.kind,day:job.day,stage:'survey',collected,distance:Number.isFinite(job.distance)?Math.max(0,Math.min(1e4,job.distance)):0,previous:null};
}
