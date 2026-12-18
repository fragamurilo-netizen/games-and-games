import test from 'node:test';
import assert from 'node:assert/strict';
import { createIslandCrowd, stepIslandCrowd, getCrowdPoses, serializeIslandCrowd, restoreIslandCrowd, ISLAND_PEOPLE } from '../src/island-crowd.js';
import { createIslandCrowdView } from '../src/island-crowd-view.js';
import { dayAt, sampleWave } from '../src/world.js';

const DT = 1 / 60;
function run(s, seconds, opts = {}, each = () => {}) {
  const start = s.time;
  for (let i = 1; i <= Math.round(seconds / DT); i++) {
    const before = s.actors.map(a => ({ x: a.x, y: a.y, z: a.z, mode: a.mode }));
    stepIslandCrowd(s, { ...opts, time: start + i * DT, dt: DT }); each(s, before);
  }
  return s;
}
function noJumps(s, before) {
  s.actors.forEach((a, i) => {
    assert.ok(Math.hypot(a.x - before[i].x, a.z - before[i].z) < 10.21 * DT + .00001, `${a.id} position jump`);
    for (const k of ['x', 'y', 'z', 'vx', 'vz', 'yaw', 'pitch', 'roll']) assert.ok(Number.isFinite(a[k]), `${a.id} finite ${k}`);
  });
}

test('six authored people, distinct identity and female surfers, deterministic start', () => {
  assert.equal(ISLAND_PEOPLE.length, 6); assert.equal(new Set(ISLAND_PEOPLE.map(p => p.name)).size, 6);
  assert.equal(ISLAND_PEOPLE.filter(p => p.role === 'surfista' && p.gender === 'woman').length, 2);
  assert.deepEqual(createIslandCrowd({ seed: 31 }), createIslandCrowd({ seed: 31 }));
  assert.notDeepEqual(createIslandCrowd({ seed: 31 }).actors[0].gait, createIslandCrowd({ seed: 32 }).actors[0].gait);
});

test('actual shared ocean: ordered wave priority, physical surf and continuous return over 180 seconds', () => {
  const s = createIslandCrowd(), unique = new Map();
  run(s, 180, {}, (state, before) => {
    noJumps(state, before);
    for (const e of state.events) unique.set(JSON.stringify(e), e);
    for (const a of state.actors.slice(0, 3)) {
      const w = sampleWave({}, a.x, a.z, s.time);
      assert.ok(Math.abs(a.y - w.height) < 1.2, `${a.id} follows world surface`);
    }
  });
  const events = [...unique.values()], waves = events.filter(e => e.type === 'wave_taken');
  assert.deepEqual(waves.slice(0, 3).map(e => e.actorId), ['lia', 'igor', 'nara']);
  assert.equal(new Set(waves.map(e => e.waveKey)).size, waves.length, 'never two NPCs claim same wave');
  assert.ok(s.actors.slice(0, 3).every(a => a.rides >= 3 && a.travelled > 200));
  assert.ok(events.some(e => e.type === 'wipeout'), 'actual bathymetry/breaking produced balance loss');
  assert.ok(events.some(e => e.type === 'recovered'), 'recovery without reset/respawn');
  assert.ok(events.some(e => e.type === 'joined_lineup'));
  assert.ok(s.actors.slice(3).every(a => a.travelled > 40), 'walking jobs advance too');
});

test('sunset transitions: surf closes, everyone travels to a stop without teleport/despawn', () => {
  const time = (17.60 * 60 - 555) / 1.5, s = createIslandCrowd({ time });
  assert.ok(dayAt(s.time).hour < 17.65);
  const seen = new Set();
  run(s, 125, {}, (state, before) => { noJumps(state, before); state.actors.forEach(a => seen.add(a.mode)); });
  assert.ok(dayAt(s.time).hour > 20);
  assert.ok(seen.has('paddle_home') && seen.has('walk_home') && seen.has('rest'));
  assert.ok(s.actors.slice(0, 3).every(a => a.mode === 'rest'));
  assert.ok(s.actors.slice(3).every(a => a.mode === 'off_shift'));
  assert.equal(s.actors.length, 6);
});

test('clock and pause are supplied externally: frozen time/invalid delta does nothing', () => {
  const s = createIslandCrowd(), initial = serializeIslandCrowd(s);
  stepIslandCrowd(s, { time: 0, dt: 1 });
  stepIslandCrowd(s, { time: NaN, dt: DT });
  stepIslandCrowd(s, { time: 5, dt: -1 });
  assert.equal(serializeIslandCrowd(s), initial);
  run(s, 2); const before = s.actors.map(a => ({ x: a.x, z: a.z }));
  stepIslandCrowd(s, { time: 0, dt: DT });
  assert.deepEqual(s.actors.map(a => ({ x: a.x, z: a.z })), before, 'player time restore never relocates crowd');
});

test('supplied day offset changes schedules, not ocean time or player data', () => {
  const s = createIslandCrowd(), player = Object.freeze({ x: 0, z: 7, yaw: 0, speed: 1, mode: 'walk', time: 0, best: 123 });
  run(s, 2, { dayOffset: 1140, player });
  assert.ok(s.actors.slice(0, 3).every(a => a.mode === 'paddle_home'));
  assert.equal(player.best, 123); assert.equal(player.time, 0);
  assert.equal(Object.hasOwn(s, 'player'), false);
});

test('player receives priority at the peak: nearby NPC waits instead of dropping in', () => {
  const s = createIslandCrowd(), player = Object.freeze({ x: -12, z: -55, yaw: 0, speed: 0, mode: 'paddle' });
  run(s, 20, { player });
  assert.equal(s.actors[0].rides, 0);
  assert.ok(Math.hypot(s.actors[0].x - player.x, s.actors[0].z - player.z) >= 2.25);
});

test('crossing fixture: two walkers yield without pushing positions apart', () => {
  const s = createIslandCrowd();
  Object.assign(s.actors[3], { x: -8, z: 12, routeIndex: 2, vx: 0, vz: 0 });
  Object.assign(s.actors[4], { x: -12, z: 12, routeIndex: 1, vx: 0, vz: 0 });
  run(s, 5, {}, (state, before) => {
    noJumps(state, before); const [a, b] = [state.actors[3], state.actors[4]];
    assert.ok(Math.hypot(a.x - b.x, a.z - b.z) >= .68);
  });
});

test('all actor identities and deterministic progression survive save roundtrip', () => {
  const a = run(createIslandCrowd(), 12), b = restoreIslandCrowd(serializeIslandCrowd(a));
  assert.deepEqual(a, b); run(a, 10); run(b, 10); assert.deepEqual(a, b);
  const data = JSON.parse(serializeIslandCrowd(a)); data.actors[0].x = null;
  assert.equal(restoreIslandCrowd(data), null); assert.equal(restoreIslandCrowd('{'), null);
  data.actors[0].x = 0; data.version = 44; assert.equal(restoreIslandCrowd(data), null);
});

test('render adapter: four shared batches, finite matrices, stable six poses, no WebGL required', () => {
  const s = createIslandCrowd(), v = createIslandCrowdView(s);
  assert.equal(v.root.children.length, 4); assert.ok(v.root.children.every(m => m.isInstancedMesh));
  run(s, 4); v.update(s);
  for (const mesh of v.root.children) assert.ok([...mesh.instanceMatrix.array].every(Number.isFinite));
  const poses = getCrowdPoses(s); assert.equal(poses.length, 6); assert.equal(poses.filter(p => p.board).length, 3);
  assert.ok(poses.every(p => p.activity && p.profile.name));
  v.dispose();
});

test('fixed integrator has matching progress at 30/60/120Hz caller cadence', () => {
  const results = [30, 60, 120].map(hz => {
    const s = createIslandCrowd(); for (let i = 1; i <= hz * 30; i++) stepIslandCrowd(s, { time: i / hz, dt: 1 / hz }); return s;
  });
  for (const s of results.slice(1)) s.actors.forEach((a, i) => {
    assert.equal(a.mode, results[0].actors[i].mode);
    assert.ok(Math.hypot(a.x - results[0].actors[i].x, a.z - results[0].actors[i].z) < 1e-6);
  });
});

test('static-collision fixture: pedestrians use supplied world occupancy without teleport', () => {
  const s = createIslandCrowd();
  const canOccupy = (x, z) => !(x > -7 && x < -5 && z > 11.2 && z < 12.8);
  Object.assign(s.actors[3], { x: -10, z: 12, routeIndex: 3 });
  run(s, 12, { canOccupy }, (state, before) => {
    noJumps(state, before);
    assert.ok(canOccupy(state.actors[3].x, state.actors[3].z), 'does not cross fixture obstacle');
  });
  assert.ok(s.actors[3].x > -4, 'local detour continued down the path');
});

test('route clearance: running stop does not overlap the real kiosk collector location', () => {
  const s = createIslandCrowd();
  run(s, 120, {}, state => {
    for (const a of state.actors.slice(3)) assert.ok(Math.hypot(a.x - 18.5, a.z - 13) > .84);
  });
});
