/** Land mobility, metres / seconds. Pure state: no renderer, listeners, timers or globals.
 * Integration: if updateMobility returns true, skip the surf/foot step for that tick.
 * sampleTerrain(x,z,time) => {ground,depth,surface,blocked,gx?,gz?}; keep one world sampler.
 * 'S' is a brake, never reverse pedal. Dismount to turn/return on foot.
 */
const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
const finite = (v, fallback = 0) => Number.isFinite(v) ? v : fallback;
const damp = (a, b, rate, dt) => a + (b - a) * (1 - Math.exp(-rate * dt));
export const MOBILITY_DOCKS = Object.freeze([
  Object.freeze({ id: 'bike', label: 'Bicicleta da orla', x: -10, z: 12, yaw: Math.PI / 2 }),
  Object.freeze({ id: 'skate', label: 'Skate do calçadão', x: -14, z: 12, yaw: Math.PI / 2 })
]);
export const MOBILITY_SPECS = Object.freeze({
  bike: Object.freeze({ label: 'Bicicleta', maxSpeed: 7.8, acceleration: 2.7, brake: 5.4, coastDrag: .17, airDrag: .028, wheelbase: 1.18, wheelRadius: .35, radius: .46, slopeLimit: .43 }),
  skate: Object.freeze({ label: 'Skate', maxSpeed: 6.2, acceleration: 1.85, brake: 3.7, coastDrag: .14, airDrag: .024, wheelbase: .65, wheelRadius: .055, radius: .34, slopeLimit: .34 })
});
const SURFACES = Object.freeze({
  pavement: { grip: .9, resistance: 1, bikeCap: 1, skateCap: 1, sink: 0 },
  'wet-sand': { grip: .65, resistance: 2.9, bikeCap: .59, skateCap: .35, sink: .008 },
  'dry-sand': { grip: .43, resistance: 6.8, bikeCap: .30, skateCap: .11, sink: .025 }
});
function surfaceOf(t) {
  if (t.surface === 'pavement') return 'pavement';
  if (t.surface === 'wet-sand' || t.surface === 'wash' || t.depth > .015) return 'wet-sand';
  return 'dry-sand';
}
function sample(fn, x, z, time) {
  const t = fn(x, z, time);
  if (!t || !Number.isFinite(t.ground)) return { ground: 0, depth: 1, blocked: true, surface: 'water' };
  return t;
}
function unsafe(t) { return t.blocked || t.surface === 'water' || finite(t.depth) > .12; }
// Disk plus forward wheel sample. It prevents wheel clipping and tunnelling through narrow borders.
function occupied(fn, x, z, yaw, spec, time, previousGround) {
  const sx = Math.sin(yaw), sz = Math.cos(yaw), r = spec.radius;
  const d = r * Math.SQRT1_2;
  const offsets = [[0, 0], [r, 0], [-r, 0], [0, r], [0, -r], [d,d], [-d,d], [d,-d], [-d,-d],
    [sx * spec.wheelbase * .5, sz * spec.wheelbase * .5], [-sx * spec.wheelbase * .5, -sz * spec.wheelbase * .5]];
  for (const [dx, dz] of offsets) {
    const t = sample(fn, x + dx, z + dz, time);
    if (unsafe(t)) return { blocked: true, reason: t.blocked ? 'obstacle' : 'water' };
    if (Math.abs(t.ground - previousGround) > .32 + Math.hypot(dx, dz) * spec.slopeLimit) return { blocked: true, reason: 'slope' };
  }
  return { blocked: false };
}
export function createMobilityState() {
  return { version: 1, active: null, pendingDismount: false, actorRevision: 0, steerAngle: 0,
    turnRate: 0, wheelRotation: 0, pedalAngle: 0, distance: 0, lean: 0, sink: 0,
    surface: 'pavement', blockedReason: '', status: '',
    vehicles: Object.fromEntries(MOBILITY_DOCKS.map(v => [v.id, { ...v }])) };
}
export function nearestMobility(m, actor, maxDistance = 3.2) {
  let result = null, nearest = maxDistance;
  for (const id of Object.keys(MOBILITY_SPECS)) {
    const v = m.vehicles[id], distance = Math.hypot(v.x - actor.x, v.z - actor.z);
    if (distance <= nearest) { nearest = distance; result = { id, label: MOBILITY_SPECS[id].label, distance }; }
  }
  return result;
}
export function mountMobility(m, actor, kind, sampleTerrain) {
  if (!MOBILITY_SPECS[kind]) return { ok: false, reason: 'unknown-vehicle' };
  if (m.active || actor.mode !== 'walk') return { ok: false, reason: 'not-on-foot' };
  if (Math.abs(finite(actor.speed)) > 1.4) return { ok: false, reason: 'slow-down' };
  const v = m.vehicles[kind];
  if (Math.hypot(v.x - actor.x, v.z - actor.z) > 3.2) return { ok: false, reason: 'too-far' };
  const ground = sample(sampleTerrain, actor.x, actor.z, actor.time).ground;
  const check = occupied(sampleTerrain, actor.x, actor.z, actor.yaw, MOBILITY_SPECS[kind], actor.time, ground);
  if (check.blocked) return { ok: false, reason: check.reason };
  Object.assign(m, { active: kind, actorRevision: finite(actor.motionRevision), pendingDismount: false,
    steerAngle: 0, turnRate: 0, lean: 0, blockedReason: '', status: `A bordo: ${MOBILITY_SPECS[kind].label}` });
  Object.assign(actor, { mode: kind, modeTime: 0, speed: 0, yawVelocity: 0, lean: 0, pitch: 0, roll: 0,
    catchReady: false, event: `${MOBILITY_SPECS[kind].label}: W avança, S freia, A/D vira. V desce.` });
  // Never move the actor to a dock. The parked vehicle comes to the mounting position.
  Object.assign(v, { x: actor.x, z: actor.z, yaw: actor.yaw, y: finite(actor.y, ground) });
  return { ok: true, reason: 'mounted' };
}
function release(m, actor) {
  const kind = m.active;
  if (!kind) return;
  Object.assign(m.vehicles[kind], { x: actor.x, z: actor.z, yaw: actor.yaw, y: actor.y });
  Object.assign(actor, { mode: 'walk', modeTime: 0, speed: 0, yawVelocity: 0, lean: 0, pitch: 0, roll: 0,
    event: 'Pés no chão. O veículo fica aqui; você pode caminhar até o mar.' });
  Object.assign(m, { active: null, pendingDismount: false, turnRate: 0, lean: 0, status: 'A pé' });
}
export function requestDismount(m, actor, sampleTerrain) {
  if (!m.active || actor.mode !== m.active) return { ok: false, reason: 'not-mounted' };
  if (unsafe(sample(sampleTerrain, actor.x, actor.z, actor.time))) return { ok: false, reason: 'unsafe-ground' };
  if (Math.abs(actor.speed) > .18) {
    m.pendingDismount = true; actor.event = 'Freando para descer com segurança…';
    return { ok: true, pending: true, reason: 'braking' };
  }
  release(m, actor); return { ok: true, pending: false, reason: 'dismounted' };
}
export function updateMobility(m, actor, input = {}, dt = 1 / 60, sampleTerrain) {
  if (!m.active) return false;
  // A retry/reset or another controller won ownership. Do not reapply stale pose or consume its clock.
  if (actor.mode !== m.active || finite(actor.motionRevision) !== m.actorRevision) {
    m.active = null; m.pendingDismount = false; return false;
  }
  if (!Number.isFinite(dt) || dt <= 0) return true;
  dt = Math.min(dt, .1);
  const count = Math.max(1, Math.ceil(dt / (1 / 120) - 1e-9)), h = dt / count;
  const kind = m.active, spec = MOBILITY_SPECS[kind];
  const throttle = clamp(finite(input.throttle), -1, 1), steer = clamp(finite(input.steer), -1, 1);
  const brake = !!input.brake || throttle < -.05 || m.pendingDismount;
  for (let i = 0; i < count; i++) {
    actor.time = finite(actor.time) + h; actor.modeTime = finite(actor.modeTime) + h;
    const t = sample(sampleTerrain, actor.x, actor.z, actor.time), surface = surfaceOf(t), response = SURFACES[surface];
    const speed = clamp(finite(actor.speed), 0, spec.maxSpeed), drive = brake ? 0 : Math.max(0, throttle);
    const targetSteer = steer * (kind === 'bike' ? .58 : .40) / (1 + speed * .09);
    m.steerAngle = damp(m.steerAngle, targetSteer, kind === 'bike' ? 6.5 : 4.6, h);
    const curveRate = speed / spec.wheelbase * Math.tan(m.steerAngle);
    // Traction limits lateral acceleration; no instant pivot at a standstill.
    const tractionRate = response.grip * 9.81 / Math.max(.5, speed);
    m.turnRate = clamp(curveRate, -tractionRate, tractionRate);
    const yaw = actor.yaw + m.turnRate * h;
    const slope = finite(t.gx) * Math.sin(yaw) + finite(t.gz) * Math.cos(yaw);
    const rolling = spec.coastDrag * response.resistance + spec.airDrag * speed * speed;
    const accel = drive * spec.acceleration - rolling - Math.max(-2.5, Math.min(2.5, 9.81 * slope)) - (brake ? spec.brake : 0);
    let nextSpeed = Math.max(0, speed + accel * h);
    const maxSpeed = spec.maxSpeed * response[`${kind}Cap`];
    // Soft surface entry dissipates energy, rather than snapping the speed instantly to a cap.
    if (nextSpeed > maxSpeed) nextSpeed = Math.max(maxSpeed, nextSpeed - (nextSpeed - maxSpeed) * h * 4.8);
    nextSpeed = Math.min(spec.maxSpeed, nextSpeed);
    const nx = actor.x + Math.sin(yaw) * nextSpeed * h, nz = actor.z + Math.cos(yaw) * nextSpeed * h;
    const check = occupied(sampleTerrain, nx, nz, yaw, spec, actor.time, t.ground);
    if (check.blocked || unsafe(t)) {
      actor.speed = 0; m.turnRate = 0; m.blockedReason = check.reason || 'water';
      actor.event = m.blockedReason === 'water' ? 'Água à frente. Desça e siga com a prancha.' : 'Passagem bloqueada. Desça e contorne a pé.';
    } else {
      actor.x = nx; actor.z = nz; actor.yaw = yaw; actor.speed = nextSpeed; m.blockedReason = '';
      m.distance += nextSpeed * h; m.wheelRotation += nextSpeed * h / spec.wheelRadius;
      m.pedalAngle += drive * nextSpeed * h * 1.65;
    }
    const end = sample(sampleTerrain, actor.x, actor.z, actor.time);
    m.surface = surface; m.sink = damp(m.sink, response.sink * (kind === 'bike' ? 1.25 : .75), 8, h);
    m.lean = damp(m.lean, -Math.atan(m.turnRate * actor.speed / 9.81), 6, h);
    actor.y = damp(finite(actor.y, end.ground), end.ground, 14, h);
    actor.yawVelocity = m.turnRate; actor.lean = m.lean; actor.pitch = damp(finite(actor.pitch), -Math.atan(slope), 6, h);
    actor.roll = m.lean; actor.waterDepth = finite(end.depth); actor.surface = surface; actor.catchReady = false;
    Object.assign(m.vehicles[kind], { x: actor.x, z: actor.z, yaw: actor.yaw, y: actor.y });
  }
  if (m.pendingDismount && actor.speed <= .18 && !unsafe(sample(sampleTerrain, actor.x, actor.z, actor.time))) release(m, actor);
  // true even when released in this tick: never run two controllers or advance time twice.
  return true;
}
export function mobilityHint(m) {
  return m.pendingDismount ? 'Freando para descer…' : m.active ? 'W / ↑ impulsionar · S / ↓ frear · A/D virar · V descer' : '';
}
