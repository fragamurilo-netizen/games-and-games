import {createRailTurn,stepRail,turnNotice} from './rail-turn.js';
import { WORLD, SWELL, clamp, smooth, terrainHeight, terrainGrip, pavedPathAt, waveAt } from './world.js';

export const STEP = 1 / 60;
export const blankInput = () => ({ throttle: 0, steer: 0, pop: false, brake: false });
const ONTO_BOARD = 0.51, ONTO_FEET = 0.23;
const angle = (a) => Math.atan2(Math.sin(a), Math.cos(a));
export function createState(best = 0) {
  const s = { time: 0, best: Math.max(0, best), totalWaves: 0, wipeouts: 0, lastScore: 0, lastRideDistance: 0,
    success: false, lastRun: null, runSerial: 0, motionRevision: 0 };
  resetToShore(s);
  s.event = 'Bem-vindo à Praia do Farol';
  return s;
}
function pose(s, x, z, yaw, mode) {
  const w = waveAt(x, z, s.time);
  Object.assign(s, { x, z, yaw, speed: 0, yawVelocity: 0, lean: 0, pitch: 0, roll: 0, mode, modeTime: 0,
    railTurn:createRailTurn(), balance: 0, catchReady: false, takeoffEnergy:0, crestKey:null, controlTime:0, score: 0, rideTime: 0, distance: 0, peakSpeed: 0, turnAmount: 0, outsideTime: 0,
    boardSeat:mode==='walk'?0:.10, y: mode === 'walk' ? w.ground : w.height, waterDepth: w.depth, surface: terrainGrip(w.depth,w.ground).surface, motionRevision: s.motionRevision + 1 });
}
export function placeOnFoot(s, x, z, yaw = s.yaw) {
  pose(s,x,z,yaw,'walk');
}
export function resetToShore(s) {
  pose(s, WORLD.shore.x, WORLD.shore.z, WORLD.spawnYaw, 'walk');
  s.event = 'De volta à areia. O mar continua.';
}
export function retryAtLineup(s) {
  pose(s, WORLD.lineup.x, WORLD.lineup.z, 0, 'paddle');
  s.event = 'Prancha voltada à praia. Reme e segure Espaço para levantar na onda.';
}
export function finishRide(s, wipeout = false, reason = wipeout ? 'balance' : 'shore') {
  s.lastScore = Math.round(s.score);
  s.best = Math.max(s.best, s.lastScore); s.lastRideDistance = s.distance;
  s.success = !wipeout; s.mode = wipeout ? 'wipeout' : 'landed'; s.modeTime = 0; s.catchReady = false;
  s.lastRun = { id: ++s.runSerial, score: s.lastScore, distance: s.distance, duration: s.rideTime, peakSpeed: s.peakSpeed,
    maneuvers:{...(s.railTurn?.completed||{bottom:0,top:0})}, maneuverPoints:s.contestActive?0:(s.railTurn?.points||0), clean: !wipeout, success: !wipeout, reason, turnAmount: s.turnAmount, takeoffEnergy:s.takeoffEnergy, crestKey:s.crestKey, controlTime:s.controlTime, startedAt: s.time - s.rideTime, finishedAt: s.time, endsAt: s.time };
  if (wipeout) {
    s.wipeouts++;
    s.event = reason === 'wave-lost' ? 'A onda passou. Tente descer mais cedo e evite frear tanto.' : 'Caldo! Faça curvas mais suaves para manter a borda da prancha.';
  } else s.event = 'Onda completa. Você chegou ao raso!';
}
function updatePose(s,w,dt) {
  const onFoot = s.mode === 'walk' || s.mode === 'landed';
  const y = onFoot ? w.ground : Math.max(w.ground, w.height - (s.mode === 'wipeout' ? .26 : 0));
  s.y += (y - s.y) * (1 - Math.exp(-dt * (onFoot ? 14 : 21)));
  // s.y is damped for body/camera motion. The visible hull also needs contact
  // with the instantaneous surface: the previous constant +10 cm made it hover.
  if(s.mode==='ride'){
    const load=smooth(.12,.82,s.modeTime);
    const waterline=clamp(w.height-s.y+.008,-.12,.14);
    s.boardSeat=(1-load)*.10+load*waterline;
  }else if(s.mode==='wipeout'){
    const prior=Number.isFinite(s.boardSeat)?s.boardSeat:.10;
    s.boardSeat=prior+(.10-prior)*(1-Math.exp(-dt*6));
  }
  else s.boardSeat=onFoot?0:.10;
  s.waterDepth = w.depth;
  s.surface = terrainGrip(w.depth,w.ground).surface;
  const sx = Math.sin(s.yaw), sz = Math.cos(s.yaw);
  const rail=s.mode==='ride'?s.railTurn:null;
  const trim=rail ? (rail.rear-.50)*rail.drive : 0;
  const bank=rail ? rail.side*rail.drive*(.065+Math.max(0,rail.rear-.5)*.19) : 0;
  const targetPitch = onFoot ? 0 : -Math.atan(w.slopeX * sx + w.slopeZ * sz)-trim*.14;
  const targetRoll = onFoot ? 0 : Math.atan(w.slopeX * sz - w.slopeZ * sx) - s.lean * 0.40 - bank;
  const k = 1 - Math.exp(-dt * 7);
  s.pitch += (targetPitch - s.pitch) * k; s.roll += (targetRoll - s.roll) * k;
}
export function step(s, input = blankInput(), dt = STEP, canMove = () => true, takeoffGate = null) {
  if (!Number.isFinite(dt) || dt <= 0) return s;
  dt = Math.min(dt, STEP); s.time += dt; s.modeTime += dt;
  const throttle = clamp(input.throttle || 0, -1, 1), steer = clamp(input.steer || 0, -1, 1);
  const w = waveAt(s.x, s.z, s.time);
  if (s.mode === 'wipeout' || s.mode === 'landed') {
    s.speed *= Math.exp(-3.5 * dt);
    if (s.mode === 'wipeout' && w.depth > .28) {
      s.x += w.currentX * dt * .65; s.z += w.currentZ * dt * .65;
    }
    updatePose(s,w,dt);
    if (s.modeTime > 3.5) {
      const msg = s.event;
      if(s.contestActive)pose(s,s.x,s.z,w.depth>.46?0:s.yaw,w.depth>.46?'paddle':'walk');
      else resetToShore(s);
      s.event = msg;
    }
    return s;
  }
  const grip = terrainGrip(w.depth, w.ground);
  let currentFactor = 0;
  if (s.mode === 'walk') {
    s.yaw += steer * 2 * dt;
    const onPath=pavedPathAt(s.x,s.z)&&w.depth<.05;
    const wanted = throttle * (w.depth > .05 ? 2.6 : onPath ? 4.35 : 4.15) * (input.brake ? .5 : 1);
    s.speed += (wanted - s.speed) * (1 - Math.exp(-dt * 13 * (onPath ? .91 : grip.grip)));
  } else if (s.mode === 'paddle') {
    s.yaw += steer * 1.68 * dt;
    const drive = throttle * (throttle > 0 ? 3.65 : 1.9);
    const drag = .47 * s.speed * Math.abs(s.speed) + .46 * s.speed;
    s.speed = clamp(s.speed + (drive - drag) * dt, -1.7, 2.85);
    currentFactor = .45;
  } else if (s.mode === 'ride') {
    s.lean += ((steer * .92) - s.lean) * (1 - Math.exp(-dt * 5.2));
    const r=s.railTurn??=createRailTurn();
    const turn=stepRail(r,s,w,steer,input.brake||throttle<0,dt);
    if(turn&&!s.contestActive){s.score+=turn.points;s.event=turnNotice(turn);}
    const targetRate = s.lean * r.turnGain * (0.54 + smooth(1.8, 6.6, s.speed) * .51);
    s.yawVelocity += (targetRate - s.yawVelocity) * (1 - Math.exp(-dt * 4.2));
    s.yaw += s.yawVelocity * dt;
    const sx = Math.sin(s.yaw), sz = Math.cos(s.yaw);
    const slope = w.slopeX * sx + w.slopeZ * sz + r.slopeDelta;
    const flow = w.currentX * sx + w.currentZ * sz;
    const relative = Math.max(0, s.speed - flow);
    const hullDrag = (input.brake || throttle < 0 ? .56 : .050 + .045 * Math.abs(s.lean) + r.dragK) * relative * relative;
    const gravity = -9.81 * slope * 1.48;
    const takeoff = Math.max(0, 1 - s.rideTime / 1.1) * Math.max(0, w.verticalSpeed) * 2.1;
    const booster = Math.max(0, w.breaking * w.currentZ) * .55;
    s.speed = clamp(s.speed + (gravity + takeoff + booster - hullDrag - .14 * relative) * dt, .06, 13.5);
    const across = Math.abs(sx);
    // A deliberate unload after a committed bottom turn planes down the line.
    // Award stability only while trimming/countersteering, not for holding the turn.
    const trimLine=r.last?.move==='bottom'&&r.lastEpoch===w.crestKey&&
      (Math.abs(steer)<.25||steer*Math.sin(s.yaw)<0)&&s.speed>2.5&&w.depth>.65;
    const risk = smooth(.70, .99, across) * (trimLine?.32:.95) + smooth(.67, .93, Math.abs(s.lean)) * Math.max(.12, (s.speed - 3) * .15) + Math.max(0, -sz) * 2;
    s.balance = clamp(s.balance + (risk - .29 + w.foam * .10) * dt, 0, 1.1);
    s.rideTime += dt;
    s.controlTime += dt * (1 - Math.min(1,s.balance));
    s.peakSpeed = Math.max(s.peakSpeed, s.speed);
    s.turnAmount += Math.abs(s.yawVelocity) * dt;
    s.score += dt * (s.speed * 8.5 + across * 30) * (1 + smooth(0, 10, s.rideTime) * .55) * (1 - .35 * s.balance) * (input.brake || throttle < 0 ? .75 : 1);
    const loadedRail=r.drive>.32&&s.speed>2.8&&!input.brake&&w.depth>.65;
    if (s.balance >= 1 || sz < (loadedRail?-.49:-.25)) { finishRide(s, true); return s; }
    currentFactor = .20;
  }
  const nx = s.x + (Math.sin(s.yaw) * s.speed + w.currentX * currentFactor) * dt;
  const nz = s.z + (Math.cos(s.yaw) * s.speed + w.currentZ * currentFactor) * dt;
  const dx = Math.hypot(nx - s.x, nz - s.z);
  if (canMove(nx,nz,s) && Math.hypot(nx, nz - 30) < WORLD.playableRadius && !(s.mode === 'walk' && terrainHeight(nx,nz) - w.ground > dx * .8)) {
    s.x = nx; s.z = nz; if (s.mode === 'ride') {s.distance += dx;s.railTurn.blocked=false;}
  } else {s.speed *= .60;if(s.mode==='ride')s.railTurn.blocked=true;}
  const after = waveAt(s.x, s.z, s.time);
  if (s.mode === 'walk' && after.depth > ONTO_BOARD && after.ground < -.18) {
    s.mode = 'paddle'; s.modeTime = 0; s.speed = Math.min(s.speed, 1.9);
    s.event = 'Na água. Reme até as boias e vire a prancha para a praia.';
  }
  if (s.mode === 'paddle' && after.depth < ONTO_FEET && after.ground > -.22) {
    s.mode = 'walk'; s.modeTime = 0; s.event = 'Pés na areia molhada.';
  }
  const dz = after.crestDistance;
  s.catchReady = s.mode === 'paddle' && after.depth > .9 && after.energy > .95 && s.z < -16 && s.z > -99 &&
    Math.abs(s.x) < 73 && dz > 2.70 && dz < SWELL.crestWidth && Math.cos(s.yaw) > .58 && s.speed > 1.3;
  if (s.catchReady && input.pop) {
    const verdict=takeoffGate?.(s,after)??{ok:true};
    if(verdict.ok){
      s.mode='ride';s.modeTime=0;s.rideTime=0;s.score=0;s.distance=0;
      s.balance=0;s.totalWaves++;s.outsideTime=0;s.peakSpeed=0;s.turnAmount=0;s.controlTime=0;
      s.railTurn=createRailTurn();s.takeoffEnergy=after.energy;s.crestKey=after.crestKey;
      s.event='Em pé! Desça a face e faça curvas suaves.';
    }else{
      s.catchReady=false;
      if(verdict.reason)s.event=verdict.reason;
    }
  }
  if (s.mode === 'ride') {
    const safeShallow = after.ground > -.42 && after.depth < .62 && s.z > -19;
    s.outsideTime = dz < -2.5 || dz > 12.4 ? s.outsideTime + dt : Math.max(0, s.outsideTime - dt * 1.8);
    if (safeShallow) finishRide(s);
    else if (s.outsideTime > 1.05 || (s.rideTime > 2.5 && s.speed < .65)) finishRide(s, true, 'wave-lost');
  }
  updatePose(s,after,dt);
  return s;
}
export function hintFor(s) {
  if (s.mode === 'walk') return 'W / ↑ caminhar · A D / ← → virar · entre no mar com a prancha';
  if (s.mode === 'paddle') {
    if (s.z > -16) return 'Reme para o mar até as boias. F leva direto ao pico.';
    if (Math.cos(s.yaw) <= .58) return 'Vire para a ilha com A / D. Mire a praia para pegar a onda.';
    if (s.catchReady) return 'AGORA · Espaço para levantar na face da onda!';
    return 'Segure W para remar e Espaço para subir na frente da crista.';
  }
  if (s.mode === 'ride') {
    const r=s.railTurn;
    if(r?.move==='cutback'&&r.stage==='return')return 'Voltou à parede: alivie a borda e cuide da saída na direção da praia.';
    if(r?.move==='cutback'&&r.stage==='drive')return 'Cutback: continue a curva até cruzar a face no sentido oposto.';
    return 'A / D: curve na base, inverta no ombro para voltar à onda ou vire no alto · S desacelera';
  }
  return 'F para tentar outra onda · R para voltar à praia';
}
