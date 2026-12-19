import {SHOP_HOURS,openRoom,inWorkshopRoom,atSampleTable} from './workshop-room.js';
import { DISTRICT_PLACES, SHAPING_BAY } from './beach-district.js';

// A local service, never a modifier of surfing physics, judging or rewards.
export const WORKSHOP = Object.freeze({ price:30, ...SHOP_HOURS, preparation:12, radius:2.6 });
export const FINISHES=Object.freeze({
 enseada:Object.freeze({name:'Enseada',deck:'#326e77',stripe:'#e9e0bf'}),
 goiaba:Object.freeze({name:'Goiaba',deck:'#bc604e',stripe:'#412d41'}),
 duna:Object.freeze({name:'Duna',deck:'#d8b77e',stripe:'#335461'})
});
const counter=DISTRICT_PLACES.workshop.point;
const validInt=n=>Number.isSafeInteger(n)&&n>=0&&n<=1e9;
const validTime=n=>Number.isFinite(n)&&n>=0&&n<=1e9;
export const createWorkshop=()=>({sequence:0,lastServiceDay:0,order:null,kits:0,history:[]});
export function workshopOpen(actor){const m=actor?.dayClock?.minuteOfDay;return openRoom(m);}
function atStation(s,actor,heatRunning,point,radius){
 return actor?.mode==='walk'&&!actor.vehicle&&!actor.paused&&!s.atHome&&!s.activity&&!s.job&&!heatRunning&&Number.isFinite(actor.x)&&Number.isFinite(actor.z)&&Math.hypot(actor.x-point.x,actor.z-point.z)<=radius;
}
export const atWorkshop=(s,a,h=false)=>!inWorkshopRoom(a?.x,a?.z)&&atStation(s,a,h,counter,WORKSHOP.radius);
export const atShapingBay=(s,a,h=false)=>atStation(s,a,h,SHAPING_BAY.point,SHAPING_BAY.radius);
export function workshopReady(s){return !!s.workshop.order&&s.clock>=s.workshop.order.readyAt;}
export function getWorkshopActions(s,actor,heatRunning=false){
 if(atSampleTable(s,actor,heatRunning)){
  if(!workshopOpen(actor))return [{id:'workshop:room-info',label:'Consultar saída do salão'}];
  return Object.entries(FINISHES).map(([key,f])=>({id:`workshop:sample:${key}`,label:f.name,swatch:f.deck}));
 }
 if(atShapingBay(s,actor,heatRunning)){
  const {kits,sequence,finish}=s.workshop;
  if(!workshopOpen(actor)||!kits)return [{id:'workshop:bench-info',label:'Ler placa da bancada de acabamento'}];
  return Object.entries(FINISHES).filter(([key])=>key!==finish?.key).map(([key,f])=>({id:`workshop:paint:${sequence}:${kits}:${key}`,label:f.name,swatch:f.deck}));
 }
 if(!atWorkshop(s,actor,heatRunning))return[];
 const w=s.workshop,o=w.order;
 if(o)return workshopReady(s)?[{id:`workshop:collect:${o.id}`,label:'Retirar kit e ficha de revisão · balcão externo 24h'}]:[{id:'workshop:status',label:'Consultar revisão em preparo'}];
 if(w.lastServiceDay>=s.day)return[{id:'workshop:status',label:'Ver revisão e recibo de hoje'}];
 if(!workshopOpen(actor))return[{id:'workshop:status',label:'Oficina fechada · atendimento 08h–19h'}];
 const q=s.workshopQuote;
 if(q&&q.day===s.day&&q.sequence===w.sequence+1&&s.clock<=q.expiresAt)return[
  {id:`workshop:confirm:${q.day}:${q.sequence}`,label:`Confirmar revisão + kit · pagar R$ ${WORKSHOP.price}`},
  {id:'workshop:cancel',label:'Voltar sem contratar'}
 ];
 return[{id:'workshop:quote',label:'Orçamento: revisão da prancha + kit'}];
}
export function getWorkshopStatus(s,actor){
 const w=s.workshop,o=w.order;
 if(inWorkshopRoom(actor?.x,actor?.z)){
  if(!workshopOpen(actor))return 'Salão fechado. Saída livre pela porta da fachada; a retirada de kit continua no balcão externo.';
  if(atSampleTable(s,actor))return s.workshopPreview&&Object.hasOwn(FINISHES,s.workshopPreview)?`Amostra: ${FINISHES[s.workshopPreview].name}. Cor testada só na prancha da mesa. Nenhum kit usado.`:'Compare três acabamentos na prancha da mesa, sem gastar kit nem mudar sua prancha.';
  return 'Salão de shape · bancada de amostras junto às janelas. Entrada e saída pela fachada.';
 }
 if(atShapingBay(s,actor))return `Bancada de acabamento · ${workshopOpen(actor)?'aberta':'fechada'} · 08h–19h. ${w.finish?'Prancha: '+FINISHES[w.finish.key].name+'. ':''}Kits: ${w.kits}. ${!workshopOpen(actor)?'Volte às 08h para aplicar a cor. Retirada de kit no balcão externo: 24h.':w.kits?'Escolha a cor: 1 kit por aplicação.':'Retire um kit no balcão da oficina.'}`;
 if(o)return workshopReady(s)?`Revisão ${o.id.split(':')[1]} pronta. Kit e ficha no balcão externo, inclusive depois das 19h. Nenhum bônus de competição.`:`Revisão em preparo: ${Math.ceil(Math.max(0,o.readyAt-s.clock))} s. Pode sair e surfar; a prancha não fica retida.`;
 if(w.history.length){const r=w.history[0];return`Revisão nº ${r.sequence} · dia ${r.day} · R$ ${r.price} pagos. Kit de conservação no inventário: ${w.kits}. Use o kit na bancada à esquerda da oficina, das 08h às 19h.`;}
 return `${workshopOpen(actor)?'Atendimento aberto':'Atendimento fechado'} · 08h–19h. Revisão visual e kit de conservação: R$ ${WORKSHOP.price}. Retirada externa 24h. Sem vantagens na Copa.`;
}
export function interactWorkshop(s,id,actor,heatRunning=false){
 if(typeof id!=='string'||!id.startsWith('workshop:'))return null;
 const fail=message=>({ok:false,message});
 if(!getWorkshopActions(s,actor,heatRunning).some(a=>a.id===id))return fail('Ação indisponível. Volte a pé ao balcão e confira o horário ou sua encomenda.');
 const w=s.workshop;
 if(id==='workshop:room-info')return {ok:true,message:getWorkshopStatus(s,actor)};
 if(id.startsWith('workshop:sample:')){const key=id.split(':')[2];s.workshopPreview=key;return {ok:true,message:`Amostra ${FINISHES[key].name} na mesa. Não muda sua prancha nem consome kit.`};}
 if(id==='workshop:bench-info')return {ok:true,message:getWorkshopStatus(s,actor)};
 if(id.startsWith('workshop:paint:')){
  if(['corrupt','unsupported'].includes(s.loadStatus))return fail('Não foi possível validar seu save. Seu kit não foi usado.');
  const key=id.split(':')[4];w.kits--;w.finish={key,sequence:w.sequence,day:s.day};s.revision++;
  s.notice=`Acabamento ${FINISHES[key].name} aplicado à sua prancha. 1 kit usado. A prancha mantém a física original.`;
  return {ok:true,message:s.notice,effect:{type:'workshop-save'}};
 }
 if(id==='workshop:status')return{ok:true,message:getWorkshopStatus(s,actor)};
 if(id==='workshop:quote'){
  s.workshopQuote={day:s.day,sequence:w.sequence+1,expiresAt:s.clock+30};
  return{ok:true,message:`Revisão visual e kit: R$ ${WORKSHOP.price}. Preparação de 12 s. Confirme para pagar; sem bônus de surf ou Copa.`};
 }
 if(id==='workshop:cancel'){s.workshopQuote=null;return{ok:true,message:'Orçamento cancelado. Nada foi cobrado.'};}
 if(id.startsWith('workshop:confirm:')){
  if(['corrupt','unsupported'].includes(s.loadStatus))return fail('Seu save precisa ser recuperado antes de contratar serviços. Nada foi cobrado.');
  if(!Number.isSafeInteger(s.wallet)||s.wallet<WORKSHOP.price)return fail(`Saldo insuficiente. A revisão custa R$ ${WORKSHOP.price}. Nada foi cobrado.`);
  const sequence=w.sequence+1;
  w.sequence=sequence;w.lastServiceDay=s.day;
  w.order={id:`oficina:${sequence}`,sequence,day:s.day,price:WORKSHOP.price,createdAt:s.clock,readyAt:s.clock+WORKSHOP.preparation};
  s.wallet-=WORKSHOP.price;s.workshopQuote=null;s.revision++;
  s.notice=`Revisão nº ${sequence} paga: R$ ${WORKSHOP.price}. Seu kit ficará no balcão externo. A prancha continua disponível para surfar.`;
  return{ok:true,message:s.notice,effect:{type:'workshop-save'}};
 }
 if(id.startsWith('workshop:collect:')){
  const o=w.order;w.kits++;w.history=[{...o,collectedAt:s.clock},...w.history].slice(0,12);w.order=null;s.workshopQuote=null;s.revision++;
  s.notice=`Kit de conservação e ficha de revisão nº ${o.sequence} retirados. Quilhas, leash e superfície conferidos. Não muda a física nem a pontuação.`;
  return{ok:true,message:s.notice,effect:{type:'workshop-save'}};
 }
 return fail('Serviço desconhecido.');
}
export function restoreWorkshop(p,day,clock){
 const w=createWorkshop();if(!p||typeof p!=='object'||Array.isArray(p))return w;
 w.sequence=validInt(p.sequence)?p.sequence:0;w.lastServiceDay=validInt(p.lastServiceDay)&&p.lastServiceDay<=day?p.lastServiceDay:0;
 w.kits=validInt(p.kits)?Math.min(p.kits,w.sequence):0;
 function row(o,collected=false){
  if(!o||!validInt(o.sequence)||o.sequence<1||o.sequence>w.sequence||o.id!==`oficina:${o.sequence}`||!validInt(o.day)||o.day<1||o.day>day||o.price!==WORKSHOP.price||!validTime(o.createdAt)||o.createdAt>clock||!validTime(o.readyAt)||Math.abs(o.readyAt-o.createdAt-WORKSHOP.preparation)>1e-6)return null;
  const r={id:o.id,sequence:o.sequence,day:o.day,price:o.price,createdAt:o.createdAt,readyAt:o.readyAt};
  if(collected){if(!validTime(o.collectedAt)||o.collectedAt<o.readyAt||o.collectedAt>clock)return null;r.collectedAt=o.collectedAt;}
  return r;
 }
 const seen=new Set();
 w.history=(Array.isArray(p.history)?p.history:[]).map(o=>row(o,true)).filter(o=>{if(!o||seen.has(o.id))return false;seen.add(o.id);return true;}).sort((a,b)=>b.sequence-a.sequence).slice(0,12);
 const pending=row(p.order);if(pending&&pending.sequence===w.sequence&&!seen.has(pending.id))w.order=pending;
 const f=p.finish;
 if(f&&typeof f.key==='string'&&Object.hasOwn(FINISHES,f.key)&&validInt(f.sequence)&&f.sequence>0&&f.sequence<=w.sequence&&validInt(f.day)&&f.day>=1&&f.day<=day)w.finish={key:f.key,sequence:f.sequence,day:f.day};
 w.lastServiceDay=Math.max(w.lastServiceDay,w.order?.day||0,...w.history.map(r=>r.day));
 return w;
}
