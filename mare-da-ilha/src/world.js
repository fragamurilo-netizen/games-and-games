// Metros, segundos, eixo Y para cima. Tudo determinístico, sem estado de renderização.
export const TAU = Math.PI * 2;
export const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
export const WORLD = Object.freeze({ islandCenterZ: 100, radius: 108, oceanSize: 900, playableRadius: 185, shore: { x: 0, z: 7 }, lineup: { x: 0, z: -66 }, spawnYaw: Math.PI });
export const SWELL = Object.freeze({ speed: 4.8, wavelength: 34, amplitude: 1.85, crestWidth: 3.6 });
export function coastDistance(x, z) {
  const dz = z - WORLD.islandCenterZ;
  const a = Math.atan2(dz, x);
  const radius = WORLD.radius + 6 * Math.sin(a * 3 + 0.8) + 3 * Math.cos(a * 7);
  return radius - Math.hypot(x, dz);
}
export function terrainHeight(x, z) {
  const inland = coastDistance(x, z);
  if (inland < 0) return Math.max(-10, inland * 0.19);
  const hill = Math.exp(-((x + 14) ** 2 / 1350 + (z - 110) ** 2 / 1300)) * 38;
  const secondary = Math.exp(-((x - 38) ** 2 / 700 + (z - 157) ** 2 / 1200)) * 19;
  return inland * 0.075 + (hill + secondary) * clamp((inland - 14) / 25, 0, 1);
}
export function waveAt(x, z, time, ground = terrainHeight(x, z)) {
  const k = TAU / SWELL.wavelength;
  const phase = (z - time * SWELL.speed + x * 0.025) * k;
  const breakFactor = clamp((-ground - 0.1) / 4, 0, 1);
  const shoulder = 0.72 + 0.28 * Math.cos(x * 0.018);
  const amp = SWELL.amplitude * breakFactor * shoulder;
  const main = Math.cos(phase);
  const ripple = 0.085 * Math.sin(x * 0.8 + z * 0.3 + time * 1.6);
  const crestDistance = Math.atan2(Math.sin(phase), Math.cos(phase)) / k;
  return { height: amp * (main * 0.78 + Math.cos(phase * 2) * 0.22) + ripple * breakFactor, slopeZ: -amp * k * (Math.sin(phase) * 0.78 + Math.sin(phase * 2) * 0.44), crestDistance, energy: amp, foam: clamp((main - 0.8) * 5, 0, 1) * clamp((z + 85) / 65, 0, 1) * breakFactor };
}
export const LANDMARKS = Object.freeze([
  { id: 'praia-farol', label: 'Praia do Farol', x: 0, z: 8, kind: 'beach' },
  { id: 'pico', label: 'Pico da Enseada', x: 0, z: -66, kind: 'surf' },
  { id: 'farol', label: 'Farol da Ilha', x: -71, z: 70, kind: 'lighthouse' },
  { id: 'reserva', label: 'Mata da Encosta', x: 20, z: 135, kind: 'nature' }
]);
// Reservado para bairros posteriores. Sem prédios/cidadãos prometidos nesta base.
export const DISTRICT_SLOTS = Object.freeze([{ id: 'vila-praia', x: 25, z: 50, radius: 22 }, { id: 'porto', x: 77, z: 110, radius: 20 }]);
export function seededRandom(seed = 14) { return () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; }; }
