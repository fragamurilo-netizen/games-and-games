// This reducer is called by the shared 60-Hz step (player AND Cup rivals).
// Wave-relative metre coordinates: +distance is shoreward of the crest, 0 is the lip.
import {clamp, smooth, waveAt} from './world.js';
const damping=(rate,dt)=>-Math.expm1(-rate*dt);
const angle=a=>Math.atan2(Math.sin(a),Math.cos(a));
export function createRailTurn(){
 return {move:null,stage:'trim',age:0,hold:0,recovery:0,section:null,epoch:null,side:0,entryYaw:0,entryFace:0,entryX:0,entryZ:0,
   entrySpeed:0,arc:0,crestRate:0,previousFace:null,rear:.50,pressure:0,crouch:0,torso:0,
   spray:0,drive:0,blocked:false,slopeDelta:0,turnGain:1,dragK:0,last:null,count:0,points:0,completed:{bottom:0,top:0}};
}
const active=r=>r.stage==='load'||r.stage==='drive'||r.stage==='return';
const label=k=>k==='bottom'?'Bottom Turn':k==='cutback'?'Cutback':'Top Turn';
function begin(r,s,w,move,side){
 Object.assign(r,{move,side,epoch:w.crestKey,stage:'load',age:0,hold:0,arc:0,entryYaw:s.yaw,entryFace:w.crestDistance,extremeFace:w.crestDistance,entryRate:r.crestRate,entrySpeed:s.speed,entryX:s.x,entryZ:s.z});
}
function beginCutback(r,s,w,side){
 begin(r,s,w,'cutback',side);
 // Tangent to this wave's crest, not simply world X. One extra pair of samples, only at entry.
 const dx=waveAt(s.x+.50,s.z,s.time).crestDistance-w.crestDistance;
 const dz=waveAt(s.x,s.z+.50,s.time).crestDistance-w.crestDistance;
 const norm=Math.max(.01,Math.hypot(dx,dz));
 r.cutback={tx:dz/norm,tz:-dx/norm,lane:0,returnDistance:0,reliefAge:0,energyHeld:0,
   recoveredSpeed:null,minSpeed:s.speed,apexFace:w.crestDistance,rebound:0};
}
function release(r,success){
 r.stage='recover';r.recovery=0;r.hold=0;
 if(!success)return null;
 const displacement=Math.abs(r.section-r.entryFace);
 const points=Math.round((r.move==='bottom'?28:r.move==='cutback'?48:40)+Math.min(.95,r.arc)*19+Math.min(2.4,displacement)*3);
 const record={move:r.move,side:r.side,arc:r.arc,faceIn:r.entryFace,faceOut:r.section,speedIn:r.entrySpeed,points};
 if(r.move==='cutback'){
  record.returnDistance=r.cutback.returnDistance;record.pocketHeld=r.cutback.energyHeld;
  record.speedAtExit=r.cutback.recoveredSpeed;record.rebound=r.cutback.rebound;record.exitYaw=r.cutback.exitYaw;r.cutbackScoredEpoch=r.epoch;
 }
 r.completed[r.move]=(r.completed[r.move]??0)+1;r.count++;r.points+=points;r.last=record;r.lastEpoch=r.epoch;return record;
}
export function stepRail(r,s,w,steer,brake,dt){
 const d=w.crestDistance,side=Math.sign(steer),effort=Math.abs(steer);
 const changed=r.previousFace===null||Math.abs(d-r.previousFace)>5;
 const rate=changed?0:clamp((d-r.previousFace)/dt,-12,12);
 r.crestRate+=((changed?0:rate)-r.crestRate)*damping(10,dt);r.previousFace=r.section=d;
 let gain=1,dragK=0,targetRear=.50,targetPressure=0,targetCrouch=0,targetTorso=0;
 let record=null;
 if(r.stage==='recover'){
  r.recovery+=dt;
  if(r.recovery>=.28){r.stage='trim';r.move=null;}
 }
 // Don't steal input from the hand plant/foot sweep. Direction by itself never awards a move.
 if(r.stage==='trim'&&s.rideTime>=.82&&!r.blocked&&!brake&&effort>=.52&&s.speed>2.6&&w.energy>.75&&w.depth>.62){
  const along=Math.sin(s.yaw);
  if((r.last?.move!=='bottom'||r.lastEpoch!==w.crestKey)&&d>=6.35&&d<=12.3&&Math.cos(s.yaw)>.28&&side*along>-.18&&Math.abs(along)<.85)
   begin(r,s,w,'bottom',side);
  else if(r.cutbackScoredEpoch!==w.crestKey&&d>=6.45&&d<=10.3&&
    s.rideTime>=1.72&&s.speed>=3.75&&Math.abs(along)>.69&&Math.cos(s.yaw)>.14&&side*along<-.48)
   beginCutback(r,s,w,side);
  else if((r.last?.move!=='top'||r.lastEpoch!==w.crestKey)&&d>=.15&&d<=4.65&&r.crestRate<-.35&&Math.abs(along)>.48&&side*along<-.38)
   begin(r,s,w,'top',side);
 }
 if(active(r)){
  r.age+=dt;r.extremeFace=r.move==='bottom'?Math.max(d,r.extremeFace):Math.min(d,r.extremeFace);r.arc=Math.max(0,angle(s.yaw-r.entryYaw)*r.side);
  r.hold=(effort<.24||side!==r.side)?r.hold+dt:0;
  const top=r.move==='top', cut=r.move==='cutback';
  if(r.stage==='load'&&r.age>.13&&r.pressure>.10)r.stage='drive';
  const elapsed=clamp(r.age/(top?.35:.55),0,1);
  targetRear=top?.56+.23*elapsed:.53+.085*elapsed;
  targetPressure=(.56+.44*effort)*smooth(1.8,5.5,s.speed)*Math.max(.55,1-s.balance*.45);
  targetCrouch=top?.70-.24*elapsed:cut?.73+.11*elapsed:.68+.22*elapsed;
  if(cut)targetRear=.55+.19*elapsed;
  targetTorso=r.side*(top?.72:cut?.86:.28);
  if(r.epoch!==w.crestKey||r.blocked||s.speed<1.95||brake||s.balance>=.95||w.depth<.45||r.age>(cut?5.25:2.15)||(r.stage!=='return'&&r.hold>(cut?.29:.24))){
   release(r,false);targetRear=.5;targetPressure=targetCrouch=targetTorso=0;
  }else{
   const lane=Math.hypot(s.x-r.entryX,s.z-r.entryZ);
   // Bottom exit: board really crosses toward the wall relative to the moving wave.
   // Lip exit: opposite rail unwinds an incoming traverse and nose aims shoreward, in the top section.
   const done=top?(r.arc>.36&&Math.cos(s.yaw)>.67&&d>=-.45&&d<4.8&&r.crestRate>r.entryRate+.32)
     :(r.arc>.48&&Math.abs(Math.sin(s.yaw))>.53&&r.crestRate<-.35&&r.extremeFace-d>.12);
   if(cut){
    // A cutback earns nothing at the instant of changing sign. Track travel
    // out to the shoulder, its lateral reversal, and a controlled way out.
    const b=r.cutback,dir=-r.side;
    const along=(Math.sin(s.yaw)*b.tx+Math.cos(s.yaw)*b.tz)*dir;
    const here=((s.x-r.entryX)*b.tx+(s.z-r.entryZ)*b.tz)*dir;
    b.lane=Math.max(b.lane,here);b.returnDistance=Math.max(0,b.lane-here);
    b.apexFace=Math.max(b.apexFace,d);
    b.minSpeed=Math.min(b.minSpeed,s.speed);
    if(r.stage==='drive'&&r.arc>1.45&&along<-.43&&b.returnDistance>.62&&b.lane>.6){
     r.stage='return';b.reliefAge=0;
    }
    if(r.stage==='return'){
     targetRear=.52;targetPressure=.12+.23*effort;targetCrouch=.26;targetTorso=r.side*.24;
     const down=-(w.slopeX*Math.sin(s.yaw)+w.slopeZ*Math.cos(s.yaw));
     // This heightfield has no foam ball in deep water. The 'pocket' here is the
     // same crest's steep, powered face (bounded by distance and downhill slope).
     const pocket=d>=.45&&d<=6.10&&b.apexFace-d>1.15&&down>.067&&w.energy>.86;
     if(effort<.30)b.reliefAge+=dt;else b.reliefAge=0;
     b.energyHeld=pocket?b.energyHeld+dt:Math.max(0,b.energyHeld-dt*2);
     if(pocket)b.rebound=Math.max(b.rebound,s.speed-b.minSpeed);
     const facingExit=along<-.24&&along>-.82&&Math.cos(s.yaw)>.56&&Math.abs(s.yawVelocity)<.85;
     if(b.returnDistance>=1.45&&b.energyHeld>=.18&&b.reliefAge>.19&&facingExit&&s.speed>=2.55&&b.rebound>=.22){
      b.recoveredSpeed=s.speed;b.exitYaw=s.yaw;record=release(r,true);
     }
    }
   }else if(r.stage==='drive'&&done&&lane>1.15&&r.age>.24)record=release(r,true);
  }

 }
 r.rear+=(targetRear-r.rear)*damping(7,dt);
 r.pressure+=(targetPressure-r.pressure)*damping(8,dt);
 r.crouch+=(targetCrouch-r.crouch)*damping(8,dt);
 r.torso+=(targetTorso-r.torso)*damping(8,dt);
 r.slopeDelta=0;r.drive=0;
 if(r.pressure>.025){
  const sn=Math.sin(s.yaw),cs=Math.cos(s.yaw),rail=.205*r.side;
  // Local pressure point, near the loaded rear rail, not a second ocean model.
  const aft=.33+1.2*(r.rear-.5),contact=waveAt(s.x-sn*aft+cs*rail,s.z-cs*aft-sn*rail,s.time);
  const slopeGap=(contact.slopeX-w.slopeX)*sn+(contact.slopeZ-w.slopeZ)*cs;
  r.slopeDelta=clamp(slopeGap,-.18,.18)*r.pressure*(.5+r.rear*.5);
  const finAuthority=clamp((contact.depth-.26)/.65,0,1);
  r.drive=r.pressure*finAuthority;
  gain+=r.drive*(.31+(r.rear-.5)*3.4+(r.move==='cutback'?.25:0));
  dragK=.014*r.pressure+.05*Math.max(0,r.rear-.5);
 }
 r.turnGain=gain;r.dragK=dragK;
 r.spray=r.drive*clamp(s.speed/7,0,1)*Math.abs(s.yawVelocity);
 return record;
}
export function turnNotice(result){return label(result.move)+' · +'+result.points+' pts';}
