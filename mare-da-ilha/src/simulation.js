import { WORLD, SWELL, clamp, terrainHeight, waveAt } from './world.js';
export const STEP = 1 / 60;
export const blankInput = () => ({ throttle: 0, steer: 0, pop: false, brake: false });
export function createState(best = 0) {
  return { time: 0, x: WORLD.shore.x, z: WORLD.shore.z, y: terrainHeight(WORLD.shore.x, WORLD.shore.z), yaw: WORLD.spawnYaw, speed: 0, mode: 'walk', balance: 0, rideTime: 0, score: 0, best: Math.max(0, best), lastScore: 0, totalWaves: 0, wipeouts: 0, modeTime: 0, event: 'Bem-vindo à Praia do Farol', catchReady: false, distance: 0, lastRideDistance: 0, success: false };
}
export function resetToShore(s) {
  Object.assign(s, { x: WORLD.shore.x, z: WORLD.shore.z, yaw: WORLD.spawnYaw, speed: 0, mode: 'walk', modeTime: 0, balance: 0, catchReady: false, score: 0, rideTime: 0, distance: 0, y: terrainHeight(WORLD.shore.x, WORLD.shore.z), event: 'De volta à areia. O mar continua.' });
}
export function retryAtLineup(s) {
  Object.assign(s, { x: WORLD.lineup.x, z: WORLD.lineup.z, yaw: 0, speed: 0, mode: 'paddle', modeTime: 0, balance: 0, catchReady: false, score: 0, rideTime: 0, distance: 0, y: waveAt(0, WORLD.lineup.z, s.time).height, event: 'Prancha voltada à praia. Reme e segure Espaço quando a onda chegar.' });
}
export function finishRide(s, wipeout = false) {
  s.lastScore = Math.round(s.score); s.best = Math.max(s.best, s.lastScore); s.lastRideDistance = s.distance;
  s.success = !wipeout; s.mode = wipeout ? 'wipeout' : 'landed'; s.modeTime = 0; s.catchReady = false;
  if (wipeout) { s.wipeouts++; s.event = 'Caldo! Relaxe a curva na próxima onda.'; }
  else { s.event = 'Onda completa. Boa linha!'; }
}
export function step(s, input = blankInput(), dt = STEP) {
  if (!Number.isFinite(dt) || dt <= 0) return s;
  dt = Math.min(dt, STEP); s.time += dt; s.modeTime += dt;
  const throttle = clamp(input.throttle || 0, -1, 1), steer = clamp(input.steer || 0, -1, 1);
  if (s.mode === 'wipeout' || s.mode === 'landed') {
    s.speed *= Math.exp(-4 * dt); s.y = waveAt(s.x, s.z, s.time).height - (s.mode === 'wipeout' ? 0.3 : 0);
    if (s.modeTime > 3.5) { const msg = s.event; resetToShore(s); s.event = msg; }
    return s;
  }
  if (s.mode === 'walk') {
    s.yaw += steer * 2.0 * dt;
    const wanted = throttle * (input.brake ? 2 : 4.2);
    s.speed += (wanted - s.speed) * Math.min(1, dt * 10);
  } else if (s.mode === 'paddle') {
    s.yaw += steer * 1.75 * dt;
    const wanted = throttle > 0 ? 2.2 : throttle < 0 ? -1.6 : 0;
    s.speed += (wanted - s.speed) * Math.min(1, dt * 2.8);
  } else if (s.mode === 'ride') {
    s.yaw += steer * 0.76 * dt;
    // Returning to the fall line is stable; abrupt sustained cross-wave turns lose balance.
    const coastFacing = Math.cos(s.yaw);
    const danger = Math.max(0, Math.abs(Math.sin(s.yaw)) - 0.65) + Math.max(0, -coastFacing);
    s.balance = clamp(s.balance + (danger * 1.65 + (input.brake ? 0.24 : 0) - 0.2) * dt, 0, 1.1);
    s.speed += ((input.brake ? 2.6 : SWELL.speed / Math.max(0.65, coastFacing)) - s.speed) * dt * 2.5;
    s.rideTime += dt; s.distance += s.speed * dt;
    s.score += dt * (55 + Math.abs(Math.sin(s.yaw)) * 95) * (1 + Math.min(s.rideTime / 12, 0.6));
    if (s.balance >= 1 || coastFacing < -0.25) { finishRide(s, true); return s; }
  }
  const nx = s.x + Math.sin(s.yaw) * s.speed * dt;
  const nz = s.z + Math.cos(s.yaw) * s.speed * dt;
  const oldTerrain = terrainHeight(s.x, s.z), nextTerrain = terrainHeight(nx, nz);
  // Bound the first playable slice and prevent walking up near-vertical slopes.
  if (Math.hypot(nx, nz - 30) < WORLD.playableRadius && !(s.mode === 'walk' && nextTerrain - oldTerrain > Math.abs(s.speed * dt) * 0.8)) { s.x = nx; s.z = nz; } else { s.speed *= 0.6; }
  const ground = terrainHeight(s.x, s.z), wave = waveAt(s.x, s.z, s.time);
  if (s.mode === 'walk' && ground < -0.35) { s.mode = 'paddle'; s.modeTime = 0; s.event = 'Na água. Vá até as boias e vire a prancha para a praia.'; }
  if (s.mode === 'paddle' && ground > 0.1) { s.mode = 'walk'; s.modeTime = 0; s.event = 'Pés na areia.'; }
  s.catchReady = s.mode === 'paddle' && s.z < -18 && s.z > -92 && Math.abs(s.x) < 70 && Math.abs(wave.crestDistance) < SWELL.crestWidth && Math.cos(s.yaw) > 0.4 && s.speed > 1.1;
  if (s.catchReady && input.pop) { s.mode = 'ride'; s.modeTime = 0; s.rideTime = 0; s.score = 0; s.distance = 0; s.balance = 0; s.totalWaves++; s.event = 'Em pé! Faça curvas suaves para pontuar.'; }
  if (s.mode === 'ride' && (ground > -0.15 || s.z > -3)) finishRide(s, false);
  else if (s.mode === 'ride' && s.rideTime > 1 && Math.abs(wave.crestDistance) > 8) finishRide(s, true);
  s.y = s.mode === 'walk' ? ground : wave.height;
  return s;
}
export function hintFor(s) {
  if (s.mode === 'walk') return 'W / ↑ caminhar · A D / ← → virar · entre no mar com a prancha';
  if (s.mode === 'paddle') {
    if (s.z > -18) return 'Reme para o mar até as boias. F leva direto ao pico.';
    if (Math.cos(s.yaw) <= 0.4) return 'Vire para a ilha com A / D. Pegue a onda na direção da praia.';
    if (s.catchReady) return 'AGORA · Espaço para ficar em pé!';
    return 'Segure W para remar e Espaço para subir quando a crista chegar.';
  }
  if (s.mode === 'ride') return 'A / D em toques curtos · curvas suaves dão mais pontos · evite ficar de costas para a onda';
  return 'F para tentar outra onda · R para voltar à praia';
}
