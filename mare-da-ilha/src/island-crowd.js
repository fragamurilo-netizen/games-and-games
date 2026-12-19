import { SWELL, dayAt, sampleWave, clamp } from './world.js';

// Small persistent population. The clock and ocean belong to world.js, never to this module.
// No DOM, renderer, Math.random(), timers or mutation of the supplied player state.
export const CROWD_VERSION = 1;
export const ISLAND_PEOPLE = Object.freeze([
  { id: 'lia', name: 'Lia Pacheco', role: 'surfista', gender: 'woman', age: 27, skin: '#9c6446', hair: '#30251e', top: '#eb986a', bottom: '#285466', board: '#e9bd69', skill: .88, height: 1.69 },
  { id: 'igor', name: 'Igor Diniz', role: 'surfista', gender: 'man', age: 32, skin: '#b57e55', hair: '#47352b', top: '#378b91', bottom: '#222f46', board: '#b9d6cb', skill: .72, height: 1.82 },
  { id: 'nara', name: 'Nara Reis', role: 'surfista', gender: 'woman', age: 24, skin: '#674331', hair: '#201e20', top: '#c66b71', bottom: '#303c57', board: '#f2dfb4', skill: .52, height: 1.64 },
  { id: 'bia', name: 'Bia Torres', role: 'corredora', gender: 'woman', age: 36, skin: '#bf8b67', hair: '#563d2c', top: '#bdc89c', bottom: '#465265', height: 1.73 },
  { id: 'joao', name: 'João Vidal', role: 'quiosque', gender: 'man', age: 45, skin: '#865338', hair: '#262a27', top: '#f4e2b8', bottom: '#78654d', height: 1.76 },
  { id: 'davi', name: 'Davi Lopes', role: 'pescador', gender: 'man', age: 58, skin: '#ae7851', hair: '#9c9a8e', top: '#6c8a8c', bottom: '#3f5265', height: 1.70 }
].map(Object.freeze));

// Points follow the actual beach / paved path, with stops away from building entrances.
const ROUTES = Object.freeze({
  bia: [{ x: -22, z: 21 }, { x: -15, z: 14 }, { x: -10, z: 12 }, { x: 4, z: 12 }, { x: 15, z: 13 }, { x: 16, z: 12 }],
  joao: [{ x: 18, z: 11 }, { x: 14, z: 11 }, { x: 8, z: 11 }],
  davi: [{ x: -33, z: 4 }, { x: -38, z: 4 }, { x: -36, z: 7 }, { x: -29, z: 9 }]
});
const FIXED_STEP = 1 / 60;
const angle = a => Math.atan2(Math.sin(a), Math.cos(a));
const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const isWater = a => ['paddle_out', 'lineup', 'takeoff', 'ride', 'wipeout', 'paddle_home'].includes(a.mode);
const isSurfer = a => a.index < 3;
const entryFor = a => ({ x: [-12, 1, 12][a.index], z: 7 });
const lineupFor = a => ({ x: [-12, 1, 12][a.index], z: -58 - a.index * 1.5 });
const restFor = a => ({ x: [-16, -7, 7][a.index], z: 10 + a.index * 1.1 });
const closingFor = a => a.id === 'bia' ? { x: -22, z: 21 } : a.id === 'joao' ? { x: 18, z: 11 } : { x: -29, z: 9 };
const surfingHours = h => h >= 6.25 && h < 17.65;
const workingHours = h => h >= 7 && h < 18.5;
function transition(a, mode) { if (a.mode !== mode) { a.mode = mode; a.modeTime = 0; } }
function event(s, type, a, extra = {}) {
  s.events.push({ type, actorId: a.id, time: s.time, ...extra });
  if (s.events.length > 32) s.events.shift();
}
export function createIslandCrowd({ time = 0, seed = 31, dayOffset = 555 } = {}) {
  time = Number.isFinite(time) ? time : 0;
  const s = { version: CROWD_VERSION, time, seed: seed >>> 0, accumulator: 0, claimedWave: null, events: [], actors: [] };
  const h = dayAt(time, dayOffset).hour;
  ISLAND_PEOPLE.forEach((p, i) => {
    const surfer = i < 3;
    const point = surfer ? (surfingHours(h) ? lineupFor({ index: i }) : restFor({ index: i })) : ROUTES[p.id][0];
    const w = sampleWave({}, point.x, point.z, time);
    s.actors.push({ id: p.id, index: i, x: point.x, z: point.z, y: surfer && surfingHours(h) ? w.height : w.ground,
      vx: 0, vz: 0, yaw: 0, pitch: 0, roll: 0, mode: surfer ? (surfingHours(h) ? 'lineup' : 'rest') : (workingHours(h) ? 'walk' : 'off_shift'),
      modeTime: 0, gait: i * 1.1 + ((s.seed ^ (i * 7919)) % 97) * .01, queueAt: time + i * .01, rides: 0, wipeouts: 0, rideTime: 0,
      lastCrest: w.crestDistance, outsideTime: 0, balance: 0, routeIndex: 1, routeDirection: 1, stopFor: 0,
      targetX: point.x, targetZ: point.z, speed: 0, lean: 0, travelled: 0, activity: surfer ? 'esperando onda' : 'caminhando' });
  });
  return s;
}
function vectorTo(a, point, speed) {
  const dx = point.x - a.x, dz = point.z - a.z, d = Math.hypot(dx, dz);
  a.targetX = point.x; a.targetZ = point.z;
  const k = d > .06 ? Math.min(speed, d * 2.3) / d : 0;
  return { x: dx * k, z: dz * k };
}
function surfIntent(s, a, w, hour, dt) {
  const p = ISLAND_PEOPLE[a.index];
  if (!surfingHours(hour) && !['paddle_home', 'walk_home', 'rest', 'ride', 'wipeout'].includes(a.mode)) {
    transition(a, 'paddle_home'); event(s, 'surf_shift_ending', a);
  }
  if (a.mode === 'rest') {
    a.activity = surfingHours(hour) ? 'preparando prancha' : 'descansando depois do surf';
    if (surfingHours(hour) && a.modeTime > 9 + a.index * 2) transition(a, 'walk_water');
    return { x: 0, z: 0 };
  }
  if (a.mode === 'walk_water') {
    a.activity = 'levando prancha para a água';
    if (!surfingHours(hour)) transition(a, 'walk_home');
    else if (w.depth > .54 && w.ground < -.18) transition(a, 'paddle_out');
    return vectorTo(a, lineupFor(a), 1.25);
  }
  if (a.mode === 'paddle_home') {
    a.activity = 'remando de volta à praia';
    if (w.depth < .25 && w.ground > -.22) transition(a, 'walk_home');
    return vectorTo(a, entryFor(a), 1.9);
  }
  if (a.mode === 'walk_home') {
    a.activity = 'saindo da água com a prancha';
    if (dist(a, restFor(a)) < .30) transition(a, 'rest');
    return vectorTo(a, restFor(a), 1.20);
  }
  if (a.mode === 'wipeout') {
    a.activity = 'recuperando a prancha';
    if (a.modeTime >= 3.2 + (1 - p.skill)) {
      transition(a, surfingHours(hour) ? 'paddle_out' : 'paddle_home');
      a.queueAt = s.time; event(s, 'recovered', a);
    }
    return { x: w.currentX * .25, z: w.currentZ * .25 };
  }
  if (a.mode === 'ride') {
    a.activity = 'surfando'; a.rideTime += dt;
    const curve = Math.sin(a.rideTime * .64 + a.index * 1.4) * (.18 + p.skill * .12);
    a.lean = curve;
    const forward = Math.cos(curve), side = Math.sin(curve);
    const slope = w.slopeX * side + w.slopeZ * forward;
    a.speed = clamp(a.speed + (-9.81 * slope * 1.35 + Math.max(0, 1 - a.rideTime) * Math.max(0, w.verticalSpeed) * 2 - .045 * a.speed * a.speed - .12 * a.speed) * dt, .15, 10.2);
    a.balance = clamp(a.balance + (w.breaking * (1 - p.skill) * .78 + Math.abs(curve) * (1 - p.skill) * .17 - .035) * dt, 0, 1);
    a.outsideTime = w.crestDistance < -3 || w.crestDistance > 13 ? a.outsideTime + dt : Math.max(0, a.outsideTime - dt * 1.8);
    if (w.ground > -.42 && w.depth < .64 && a.z > -19) {
      transition(a, surfingHours(hour) ? 'paddle_out' : 'paddle_home'); a.queueAt = s.time; event(s, 'ride_finished', a);
    } else if (a.balance > .7 || a.outsideTime > 1.1 || (a.rideTime > 3 && a.speed < .65)) {
      transition(a, 'wipeout'); a.wipeouts++; event(s, 'wipeout', a);
    }
    return { x: side * a.speed + w.currentX * .15, z: forward * a.speed + w.currentZ * .15 };
  }
  if (a.mode === 'takeoff') {
    a.activity = 'remando para pegar a onda';
    const waveKey = Math.round((s.time * SWELL.speed - a.z) / SWELL.wavelength);
    const clearPlayer = !s.player || dist(a, s.player) > 7;
    if (w.crestDistance > 2.7 && w.crestDistance < SWELL.crestWidth && w.energy > .95 && w.depth > .9 && clearPlayer && Math.hypot(a.vx, a.vz) > 1.3) {
      transition(a, 'ride'); a.rides++; a.rideTime = 0; a.outsideTime = 0; a.balance = 0; a.speed = Math.max(2.1, Math.hypot(a.vx, a.vz));
      s.claimedWave = waveKey; event(s, 'wave_taken', a, { waveKey });
    } else if (a.modeTime > 4.8 || !clearPlayer) {
      transition(a, 'paddle_out'); a.queueAt = s.time; event(s, 'wave_yielded', a);
    }
    return { x: w.currentX * .1, z: 2.45 + w.currentZ * .18 };
  }
  if (a.mode === 'paddle_out') {
    a.activity = 'remando para o pico';
    if (dist(a, lineupFor(a)) < .75) { transition(a, 'lineup'); a.queueAt = s.time; event(s, 'joined_lineup', a); }
    return vectorTo(a, lineupFor(a), 1.9 + p.skill * .2);
  }
  // The queue is ordered by arrival, then stable identity. Only one board gets each wave.
  a.activity = 'esperando sua vez no pico';
  const waiting = s.actors.filter(n => n.mode === 'lineup').sort((x, y) => x.queueAt - y.queueAt || x.index - y.index);
  const waveKey = Math.round((s.time * SWELL.speed - a.z) / SWELL.wavelength);
  const activeTakeoff = s.actors.some(n => n.mode === 'takeoff');
  const playerPriority = s.player && (s.player.mode === 'ride' || s.player.mode === 'paddle') && dist(a, s.player) < 8;
  if (waiting[0] === a && !activeTakeoff && !playerPriority && s.claimedWave !== waveKey && w.crestDistance > 7.0 && w.crestDistance < 11.0 && w.energy > .95 && a.modeTime > 1) {
    transition(a, 'takeoff'); event(s, 'wave_requested', a, { waveKey });
  }
  return vectorTo(a, lineupFor(a), .65);
}
function walkingIntent(s, a, hour) {
  if (!workingHours(hour)) {
    if (a.mode !== 'off_shift') { transition(a, 'off_shift'); event(s, 'shift_ending', a); }
    a.activity = a.id === 'joao' ? 'encerrando o quiosque' : 'voltando do passeio';
    return vectorTo(a, closingFor(a), 1.0);
  }
  if (a.mode === 'off_shift') { transition(a, 'walk'); event(s, 'shift_started', a); }
  if (a.mode === 'activity') {
    a.activity = a.id === 'joao' ? 'conferindo as pranchas' : a.id === 'davi' ? 'observando o mar' : 'alongando';
    if (a.modeTime > a.stopFor) transition(a, 'walk');
    return { x: 0, z: 0 };
  }
  const route = ROUTES[a.id], target = route[a.routeIndex];
  a.activity = a.id === 'bia' && hour < 11 ? 'correndo no calçadão' : 'caminhando';
  if (dist(a, target) < .28) {
    if (a.routeIndex === route.length - 1 || a.routeIndex === 0) {
      a.routeDirection *= -1; transition(a, 'activity'); a.stopFor = 5 + a.index * 1.3;
    }
    a.routeIndex += a.routeDirection;
  }
  return vectorTo(a, target, a.id === 'bia' && hour < 11 ? 2.05 : 1.1);
}
function advance(s, time, dt, dayOffset, player, canOccupy, cupBodies) {
  s.time = time; s.player = player && Number.isFinite(player.x) && Number.isFinite(player.z) ? player : null;
  const hour = dayAt(time, dayOffset).hour;
  const intentions = s.actors.map(a => {
    const racer=cupBodies?.[a.id];
    if(racer){
      const dx=racer.x-a.x,dz=racer.z-a.z,d=Math.hypot(dx,dz);
      const nextMode=({paddle:'paddle_out',ride:'ride',wipeout:'wipeout',landed:'paddle_home',walk:'walk_water'})[racer.mode]??'walk_water';
      Object.assign(a,{x:racer.x,y:racer.y,z:racer.z,yaw:racer.yaw,pitch:racer.pitch,roll:racer.roll,lean:racer.lean,
        vx:dx/dt,vz:dz/dt,gait:a.gait+d*3,travelled:a.travelled+d,mode:nextMode,modeTime:racer.modeTime,
        speed:racer.speed,rideTime:racer.rideTime,balance:racer.balance,outsideTime:racer.outsideTime,
        rides:racer.priorRides+racer.totalWaves,wipeouts:racer.priorWipeouts+racer.wipeouts,activity:'disputando a Copa'});
      return {a,controlled:true,radius:isWater(a)?1.1:.34};
    }
    a.modeTime += dt; const w = sampleWave({}, a.x, a.z, time);
    const v = isSurfer(a) ? surfIntent(s, a, w, hour, dt) : walkingIntent(s, a, hour);
    return { a, w, v, water: isWater(a), radius: isWater(a) ? 1.1 : .34 };
  });
  for (const item of intentions) {
    if(item.controlled)continue;
    const { a, v, radius } = item;
    const obstacles = intentions.filter(n => n.a !== a).map(n => ({ x: n.a.x, z: n.a.z, radius: n.radius, vx: n.a.vx, vz: n.a.vz }));
    if (s.player) obstacles.push({ x: s.player.x, z: s.player.z, radius: ['paddle', 'ride', 'wipeout'].includes(s.player.mode) ? 1.15 : .40, vx: Math.sin(s.player.yaw || 0) * (s.player.speed || 0), vz: Math.cos(s.player.yaw || 0) * (s.player.speed || 0) });
    // Predictive separation. The player always keeps the right of way.
    for (const b of obstacles) {
      const dx = a.x - b.x, dz = a.z - b.z, d = Math.hypot(dx, dz), safe = radius + b.radius;
      if (d > safe + 4) continue;
      const px = dx + (v.x - b.vx) * .65, pz = dz + (v.z - b.vz) * .65;
      if (Math.hypot(px, pz) < safe + .8 || d < safe + .8) {
        const unitX = d > .001 ? dx / d : (a.index % 2 ? 1 : -1), unitZ = d > .001 ? dz / d : 0;
        const force = clamp((safe + 1.6 - d) * 1.8, .3, 4.0);
        v.x += unitX * force; v.z += unitZ * force;
      }
    }
    if (canOccupy && (!item.water || item.w.ground > -.2)) {
      const clear = (x, z) => canOccupy(x, z) && canOccupy(x + .28, z) && canOccupy(x - .28, z) && canOccupy(x, z + .28) && canOccupy(x, z - .28);
      const horizon = .65;
      if (a.detour && (dist(a, a.detour) < .25 || time > a.detour.until)) delete a.detour;
      if (!a.detour && !clear(a.x + v.x * horizon, a.z + v.z * horizon)) {
        const speed = Math.hypot(v.x, v.z), nx = speed > .01 ? -v.z / speed : 1, nz = speed > .01 ? v.x / speed : 0;
        const preferredSide = a.index % 2 ? 1 : -1;
        for (const side of [preferredSide, -preferredSide]) {
          const goal = { x: a.x + nx * side * 2.3, z: a.z + nz * side * 2.3, until: time + 5 };
          const pathClear = [0.25, .5, .75, 1].every(t => clear(a.x + (goal.x - a.x) * t, a.z + (goal.z - a.z) * t));
          if (pathClear) { a.detour = goal; break; }
        }
      }
      if (a.detour) {
        const alternate = vectorTo(a, a.detour, Math.min(1.6, Math.max(1, Math.hypot(v.x, v.z))));
        v.x = alternate.x; v.z = alternate.z;
      }
      item.clear = clear;
    }
    const max = a.mode === 'ride' ? 10.2 : a.mode === 'takeoff' ? 3.6 : item.water ? 2.9 : 2.2;
    const magnitude = Math.hypot(v.x, v.z); if (magnitude > max) { v.x *= max / magnitude; v.z *= max / magnitude; }
    const smooth = 1 - Math.exp(-dt * (item.water ? 3.6 : 6));
    let vx = a.vx + (v.x - a.vx) * smooth, vz = a.vz + (v.z - a.vz) * smooth;
    // Swept safety stop, not a positional shove: never teleport to resolve contacts.
    for (const b of obstacles) {
      const safe = radius + b.radius, old = Math.hypot(a.x - b.x, a.z - b.z);
      const next = Math.hypot(a.x + vx * dt - b.x - b.vx * dt, a.z + vz * dt - b.z - b.vz * dt);
      if (next < safe + .10 && next < old) { vx = 0; vz = 0; break; }
    }
    if (item.clear && !item.clear(a.x + vx * dt, a.z + vz * dt)) { vx = 0; vz = 0; }
    item.nextX = a.x + vx * dt; item.nextZ = a.z + vz * dt; item.vx = vx; item.vz = vz;
  }
  for (const item of intentions) {
    if(item.controlled)continue;
    const { a, nextX, nextZ, vx, vz, water } = item;
    const moved = Math.hypot(nextX - a.x, nextZ - a.z); a.travelled += moved;
    a.x = nextX; a.z = nextZ; a.vx = vx; a.vz = vz;
    const speed = Math.hypot(vx, vz); a.gait += moved * (water ? 2.8 : 4.8);
    if (speed > .05) a.yaw += angle(Math.atan2(vx, vz) - a.yaw) * (1 - Math.exp(-dt * 5.5));
    const w = sampleWave({}, a.x, a.z, time);
    const targetY = water ? Math.max(w.ground, w.height - (a.mode === 'wipeout' ? .22 : 0)) : w.ground;
    a.y += (targetY - a.y) * (1 - Math.exp(-dt * 16));
    const sx = Math.sin(a.yaw), sz = Math.cos(a.yaw);
    a.pitch += ((water ? -Math.atan(w.slopeX * sx + w.slopeZ * sz) : 0) - a.pitch) * (1 - Math.exp(-dt * 6));
    a.roll += ((water ? Math.atan(w.slopeX * sz - w.slopeZ * sx) - a.lean : 0) - a.roll) * (1 - Math.exp(-dt * 6));
    a.lastCrest = w.crestDistance;
  }
  delete s.player;
}

// Call from the EXISTING fixed-step loop after player simulation. A frozen game clock means pause.
// A restored clock re-bases timers but keeps NPC position; full restores can use restoreIslandCrowd.
export function stepIslandCrowd(s, { time, dt = FIXED_STEP, dayOffset = 555, player = null, canOccupy = null, cupBodies = null } = {}) {
  if (!Number.isFinite(time) || !Number.isFinite(dt) || dt <= 0 || time === s.time) return s;
  if (time < s.time) {
    const shift = time - s.time; s.actors.forEach(a => { a.queueAt += shift; }); s.time = time; s.accumulator = 0; return s;
  }
  const elapsed = Math.min(time - s.time, dt, .25);
  s.accumulator += elapsed;
  let tick = time - s.accumulator;
  while (s.accumulator + 1e-8 >= FIXED_STEP) {
    tick += FIXED_STEP; advance(s, tick, FIXED_STEP, dayOffset, player, typeof canOccupy === 'function' ? canOccupy : null,cupBodies); s.accumulator = Math.max(0, s.accumulator - FIXED_STEP);
  }
  s.time = time; return s;
}
export function getCrowdPoses(s) {
  return s.actors.map(a => ({ id: a.id, profile: ISLAND_PEOPLE[a.index], x: a.x, y: a.y, z: a.z, yaw: a.yaw, pitch: a.pitch, roll: a.roll,
    mode: a.mode, activity: a.activity, phase: a.gait, lean: a.lean, speed: Math.hypot(a.vx, a.vz), time: s.time,
    board: isSurfer(a), onWater: isWater(a), rides: a.rides, wipeouts: a.wipeouts }));
}
export function serializeIslandCrowd(s) { return JSON.stringify(s); }
export function restoreIslandCrowd(text) {
  try {
    const s = typeof text === 'string' ? JSON.parse(text) : structuredClone(text);
    if (s?.version !== CROWD_VERSION || !Number.isFinite(s.time) || !Array.isArray(s.actors) || s.actors.length !== ISLAND_PEOPLE.length || !Number.isFinite(s.accumulator) || s.accumulator < 0 || s.accumulator >= FIXED_STEP + 1e-8) return null;
    const allowed = new Set(['lineup','paddle_out','takeoff','ride','wipeout','paddle_home','walk_water','walk_home','rest','walk','activity','off_shift']);
    if (s.actors.some((a, i) => a.id !== ISLAND_PEOPLE[i].id || a.index !== i || !allowed.has(a.mode) || ['x','y','z','vx','vz','yaw','pitch','roll','modeTime','gait','queueAt','rideTime','outsideTime','balance','routeIndex','routeDirection','stopFor','speed','lean','travelled','rides','wipeouts','lastCrest','targetX','targetZ'].some(k => !Number.isFinite(a[k])) || Math.abs(a.x) > 190 || Math.abs(a.z) > 240 || (a.detour && ['x','z','until'].some(k => !Number.isFinite(a.detour[k]))) || ![1,-1].includes(a.routeDirection) || (!isSurfer(a) && !ROUTES[a.id][a.routeIndex]))) return null;
    delete s.player; s.events = Array.isArray(s.events) ? s.events.slice(-32) : []; return s;
  } catch { return null; }
}
