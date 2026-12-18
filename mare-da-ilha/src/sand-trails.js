/** Bounded, deterministic contact-imprint model. Not a granular/geotechnical solver.
 * Marks retain shallow compaction/depression data; visuals may draw contact shading/rims.
 * Use actor.time, not wall time. Pausing and retrying therefore cannot create trails.
 */
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const valid = n => Number.isFinite(n);
export const SAND_LIMITS = Object.freeze({ marks: 256, particles: 96 });
export function createSandTrailState({ marks = 256, particles = 96 } = {}) {
  const markLimit = clamp(Math.floor(marks) || 256, 1, 256), particleLimit = clamp(Math.floor(particles) || 96, 1, 96);
  return { version: 1, marks: Array.from({ length: markLimit }, () => ({ active: false })),
    particles: Array.from({ length: particleLimit }, () => ({ active: false })), markCursor: 0, particleCursor: 0,
    serial: 0, previous: null, travelled: 0, foot: -1, lastTime: null };
}
function sandType(t) {
  if (!t || t.blocked || !['dry-sand', 'sand', 'wet-sand', 'wash'].includes(t.surface) || t.depth > .12) return null;
  return t.surface === 'wet-sand' || t.surface === 'wash' || t.depth > .015 ? 'wet-sand' : 'dry-sand';
}
function emit(s, actor, terrain, x, z, kind, side) {
  const t = terrain(x, z, actor.time), type = sandType(t);
  if (!type || !valid(t.ground)) return;
  const wet = type === 'wet-sand', wheel = kind !== 'walk';
  const mark = s.marks[s.markCursor]; s.markCursor = (s.markCursor + 1) % s.marks.length;
  const id = ++s.serial, pressure = wheel ? (kind === 'bike' ? 1 : .65) : .72;
  Object.assign(mark, { active: true, id, kind, side, x, z, y: t.ground, yaw: actor.yaw,
    gx: valid(t.gx) ? t.gx : 0, gz: valid(t.gz) ? t.gz : 0, surface: type,
    width: wheel ? (kind === 'bike' ? .085 : .065) : .115, length: wheel ? .34 : .28,
    depression: (wet ? .007 : .027) * pressure, compaction: wet ? .72 : .40,
    born: actor.time, lifetime: wet ? 32 : 85, opacity: 1 });
  const count = wet ? 1 : (wheel ? 3 : 2), angle = actor.yaw + Math.PI;
  for (let i = 0; i < count; i++) {
    const p = s.particles[s.particleCursor]; s.particleCursor = (s.particleCursor + 1) % s.particles.length;
    // Hash/phase variation is deterministic, without global Math.random.
    const phase = Math.sin(id * 12.9898 + i * 78.233) * 43758.5453, r = phase - Math.floor(phase);
    const spread = angle + (r - .5) * 1.65, speed = .18 + Math.abs(actor.speed) * (wet ? .03 : .09);
    Object.assign(p, { active: true, x, z, y: t.ground + .025, ground: t.ground,
      vx: Math.sin(spread) * speed, vz: Math.cos(spread) * speed, vy: wet ? .18 : .35 + r * .25,
      born: actor.time, lifetime: wet ? .18 : .34 + r * .18, size: wet ? .012 : .015 + r * .012 });
  }
}
export function updateSandTrails(s, actor, terrain, dt = 1 / 60) {
  if (!valid(actor.time) || !valid(actor.x) || !valid(actor.z)) return s;
  const elapsed = s.lastTime == null ? 0 : clamp(actor.time - s.lastTime, 0, .1);
  // Render frames may repeat the same simulation time. Do not emit/evolve twice.
  if (s.lastTime === actor.time) return s;
  s.lastTime = actor.time;
  for (const m of s.marks) if (m.active) {
    const age = Math.max(0, actor.time - m.born), water = terrain(m.x, m.z, actor.time);
    if (water && water.depth > .03) m.lifetime = Math.min(m.lifetime, age + .65);
    m.opacity = clamp(1 - age / m.lifetime, 0, 1);
    if (m.opacity <= .015) m.active = false;
  }
  for (const p of s.particles) if (p.active) {
    p.vy -= 9.81 * elapsed; p.x += p.vx * elapsed; p.z += p.vz * elapsed; p.y += p.vy * elapsed;
    if (actor.time - p.born > p.lifetime || p.y < p.ground) p.active = false;
  }
  const mode = actor.mode, contact = mode === 'walk' || mode === 'bike' || mode === 'skate';
  const old = s.previous, distance = old ? Math.hypot(actor.x - old.x, actor.z - old.z) : 0;
  const jump = !old || old.revision !== actor.motionRevision || old.mode !== mode || distance > 2;
  s.previous = { x: actor.x, z: actor.z, revision: actor.motionRevision, mode };
  if (!contact || jump) { s.travelled = 0; return s; }
  if (distance < .001 || !sandType(terrain(actor.x, actor.z, actor.time))) return s;
  const interval = mode === 'walk' ? .48 : .25;
  s.travelled += distance;
  if (s.travelled < interval) return s;
  s.travelled %= interval;
  const lateralX = Math.cos(actor.yaw), lateralZ = -Math.sin(actor.yaw);
  if (mode === 'walk') {
    s.foot *= -1;
    emit(s, actor, terrain, actor.x + lateralX * .105 * s.foot, actor.z + lateralZ * .105 * s.foot, mode, s.foot);
  } else if (mode === 'skate') {
    for (const side of [-1, 1]) emit(s, actor, terrain, actor.x + lateralX * .095 * side, actor.z + lateralZ * .095 * side, mode, side);
  } else emit(s, actor, terrain, actor.x, actor.z, mode, 0);
  return s;
}
/** Optional local sampling for a deformable terrain patch. Costs O(max256), not for whole ocean grid. */
export function sampleSandCompaction(s, x, z) {
  let depression = 0, compaction = 0;
  for (const m of s.marks) if (m.active) {
    const dx = x - m.x, dz = z - m.z, c = Math.cos(m.yaw), n = Math.sin(m.yaw);
    const across = dx * c - dz * n, along = dx * n + dz * c;
    const r = (across / (m.width * .65)) ** 2 + (along / (m.length * .65)) ** 2;
    if (r < 1) { const k = (1 - r) * m.opacity; depression = Math.max(depression, m.depression * k); compaction = Math.max(compaction, m.compaction * k); }
  }
  return { depression, compaction };
}
