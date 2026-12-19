import { districtPathAt } from './beach-district.js';
import { EXPANSION, EXPANSION_LANDMARKS, expandedCoastDistance, expandedTerrainHeight, expansionPathAt } from './island-expansion.js';

// SI units. The same batymetry and wave sample drive scene, board and terrain transitions.
export const TAU = Math.PI * 2;
export const clamp = (value, low, high) => Math.max(low, Math.min(high, value));
export function smooth(low, high, value) {
  const u = clamp((value - low) / (high - low), 0, 1);
  return u * u * (3 - 2 * u);
}
export const WORLD = Object.freeze({
  islandCenterZ: 100, radius: 108, oceanSize: 2600, playableRadius: EXPANSION.playableRadius,
  shore: { x: 0, z: 7 }, lineup: { x: 0, z: -66 }, spawnYaw: Math.PI
});
export const SWELL = Object.freeze({ speed: 4.65, wavelength: 34, amplitude: 1.57, crestWidth: 5.8 });
export const LANDMARKS = Object.freeze([
  { id: 'praia-farol', label: 'Praia do Farol', x: 0, z: 8, kind: 'beach' },
  { id: 'pico', label: 'Pico da Enseada', ...WORLD.lineup, kind: 'surf' },
  { id: 'farol', label: 'Farol da Ilha', x: -71, z: 70, kind: 'lighthouse' },
  { id: 'reserva', label: 'Mata da Encosta', x: 20, z: 135, kind: 'nature' },
  ...EXPANSION_LANDMARKS
]);
export const DISTRICT_SLOTS = Object.freeze([{ id: 'vila-praia', x: 25, z: 50, radius: 22 }, { id: 'porto', x: 77, z: 110, radius: 20 }]);
function originalCoastDistance(x, z) {
  const dz = z - WORLD.islandCenterZ;
  const a = Math.atan2(dz, x);
  return WORLD.radius + 6 * Math.sin(a * 3 + 0.8) + 3 * Math.cos(a * 7) - Math.hypot(x, dz);
}
export function coastDistance(x,z){return expandedCoastDistance(originalCoastDistance,x,z);}
function originalTerrainHeight(x, z) {
  const inland = originalCoastDistance(x, z);
  if (inland < 0) return Math.max(-13, inland * 0.14);
  const hill = Math.exp(-((x + 14) ** 2 / 1350 + (z - 110) ** 2 / 1300)) * 38;
  const secondary = Math.exp(-((x - 38) ** 2 / 700 + (z - 157) ** 2 / 1200)) * 19;
  const coast = inland * 0.075 + (hill + secondary) * clamp((inland - 14) / 25, 0, 1);
  const duneEnvelope = smooth(18, 24, inland) * (1 - smooth(31, 43, inland)) * smooth(31, 40, z);
  const dunes = duneEnvelope * (.82 + .68 * Math.sin(x * .14 + z * .23) + .24 * Math.sin(x * .39 - z * .31));
  const houseApron = (1 - smooth(5, 7.5, Math.abs(x + 27))) * (1 - smooth(6.5, 9.5, Math.abs(z - 30.5)));
  return (coast + dunes) * (1 - houseApron) + 3.3 * houseApron;
}
export function terrainHeight(x,z){return expandedTerrainHeight(originalTerrainHeight,x,z);}
export function bathymetryAt(x, z) {
  const e = 0.15;
  return { ground: terrainHeight(x, z), gx: (terrainHeight(x + e, z) - terrainHeight(x - e, z)) / (2 * e), gz: (terrainHeight(x, z + e) - terrainHeight(x, z - e)) / (2 * e) };
}
export function terrainGrip(depth, ground) {
  if (depth > 0.52) return { surface: 'water', grip: 0.18, resistance: 0.68 };
  if (depth > 0.05) return { surface: 'wash', grip: 0.52, resistance: 0.45 };
  if (ground < 0.34) return { surface: 'wet-sand', grip: 0.83, resistance: 0.22 };
  return { surface: 'sand', grip: 0.62, resistance: 0.31 };
}
// O swell da baía perde energia no limite de encontro com o mar aberto.
// O contorno é o mesmo na física e na malha. O vento fora da baía afeta brilho, não deslocamento.
export const BAY = Object.freeze({ halfWidth:200, halfLength:155, centerZ:-41, transition:29 });
function swellWindow(x,z) {
  const zLocal=z-BAY.centerZ, a=BAY.halfWidth-Math.abs(x), b=BAY.halfLength-Math.abs(zLocal), dist=Math.min(a,b);
  const u=clamp(dist/BAY.transition,0,1);
  const derivative=6*u*(1-u)/BAY.transition;
  return {scale:u*u*(3-2*u), dx:a<=b?-Math.sign(x)*derivative:0,dz:b<a?-Math.sign(zLocal)*derivative:0};
}
const k = TAU / SWELL.wavelength;
// Approximation for gameplay, not a fluid solver. Every returned height/derivative uses one profile.
export function sampleWave(out, x, z, time, bed = bathymetryAt(x, z)) {
  const { ground, gx, gz } = bed;
  const depth = Math.max(0, -ground), depthX = ground < 0 ? -gx : 0, depthZ = ground < 0 ? -gz : 0;
  const shallow = Math.max(0, 4.6 - depth);
  const frontSlope = 0.46 * shallow;
  const phaseX = k * (0.034 + Math.cos(x * 0.037) * 0.047 - frontSlope * depthX);
  const phaseZ = k * (1 - frontSlope * depthZ);
  const phase = k * (z + x * 0.034 + Math.sin(x * 0.037) * 1.27 + 0.23 * shallow * shallow - time * SWELL.speed);
  const crest = Math.cos(phase), sin = Math.sin(phase);
  const shoal = 1 + shallow * 0.085;
  const parallelAmplitude = 0.84 + 0.16 * Math.cos(x * 0.026 - time * 0.055);
  const prebreak = SWELL.amplitude * shoal * parallelAmplitude;
  const limit = 0.18 + depth * 0.52;              // depth-limited breaker envelope
  const limiter = smooth(0.02, 0.55, prebreak - limit);
  const blend = Math.min(prebreak, limit);
  const amp = blend * (0.7 + 0.30 * smooth(0.05, 1.7, depth));
  const damp = 0.7 + 0.30 * smooth(0.05, 1.7, depth);
  const v = clamp((depth - 0.05) / 1.65, 0, 1), dampD = (0.30 * 6 * v * (1 - v)) / 1.65;
  const shoalD = shallow > 0 ? -0.085 : 0;
  const ampD = (limit < prebreak ? 0.52 : SWELL.amplitude * shoalD * parallelAmplitude) * damp + blend * dampD;
  const ampX = ampD * depthX + (limit < prebreak ? 0 : SWELL.amplitude * shoal * damp * -.00416 * Math.sin(x * .026 - time * .055));
  const profile = 0.83 * crest + 0.17 * (2 * crest * crest - 1);
  const profileD = -sin * (0.83 + 0.68 * crest);
  const ripple = x * 0.27 + z * 0.38 + time * 1.35;
  const rip = 0.055 * smooth(0, 2.8, depth), rippleSlope = Math.cos(ripple) * rip;
  const ripDepth = clamp(depth / 2.8, 0, 1), ripD = .055 * 6 * ripDepth * (1 - ripDepth) / 2.8;
  const h = amp * profile + Math.sin(ripple) * rip + .07 * Math.sin(time * .055);
  const slopeX = amp * profileD * phaseX + ampX * profile + rippleSlope * .27 + Math.sin(ripple) * ripD * depthX;
  const slopeZ = amp * profileD * phaseZ + ampD * depthZ * profile + rippleSlope * .38 + Math.sin(ripple) * ripD * depthZ;
  const envelope=swellWindow(x,z), y=h*envelope.scale;
  const dx=slopeX*envelope.scale+h*envelope.dx, dz=slopeZ*envelope.scale+h*envelope.dz;
  const norm = 1 / Math.hypot(dx, 1, dz);
  const waterDepth = Math.max(0, y - ground);
  const breaking = limiter * smooth(0.25, 1.3, depth);
  const chop = 0.72 + .28 * Math.sin(x * 0.68 + z * .19 + time * .44) ** 2;
  const foam = smooth(.55, .97, crest) * breaking * chop;
  const wash = waterDepth > 0.004 ? (1 - smooth(.06, .48, waterDepth)) * smooth(.23, .83, crest) : 0;
  const phaseSpeed = k * SWELL.speed / Math.max(k * .5, phaseZ);
  const orbital = amp * k * phaseSpeed * crest;
  out.height = y; out.ground = ground; out.depth = waterDepth;
  out.slopeX = dx; out.slopeZ = dz;
  out.nx = -dx * norm; out.ny = norm; out.nz = -dz * norm;
  out.verticalSpeed = envelope.scale * (-k * SWELL.speed * amp * profileD + 1.35 * rippleSlope + .00385 * Math.cos(time * .055) + (limit >= prebreak ? (SWELL.amplitude * shoal * damp * .0088 * Math.sin(x * .026 - time * .055)) * profile : 0));
  out.crestDistance = Math.atan2(sin, crest) / Math.max(.05, phaseZ);
  out.crestKey = Math.round(-phase / TAU);
  out.energy = amp*envelope.scale; out.breaking = breaking*envelope.scale; out.foam = clamp(foam + wash * .72, 0, 1)*envelope.scale;
  out.phaseSpeed = phaseSpeed;
  out.currentX = orbital * phaseX / Math.max(k * .5, phaseZ)*envelope.scale;
  out.currentZ = (orbital + .28 * breaking * Math.max(0, crest) + .045)*envelope.scale;
  return out;
}
export function waveAt(x, z, time, bed) { return sampleWave({}, x, z, time, bed); }
export function seededRandom(seed = 14) {
  return () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; };
}

// One clock shared by light, schedules and tests. Surf uses the same elapsed seconds.
export const DAY_LENGTH = 960;
export function dayAt(time, offsetMinutes = 555) {
  const absoluteMinutes = time * 1440 / DAY_LENGTH + offsetMinutes;
  const minuteOfDay = ((absoluteMinutes % 1440) + 1440) % 1440;
  const solarAngle = (minuteOfDay - 360) * Math.PI / 720;
  return { minuteOfDay, hour: minuteOfDay / 60, day: Math.floor(absoluteMinutes / 1440), sun: Math.max(0, Math.sin(solarAngle)), solarAngle };
}

export const PAVING_POINTS = Object.freeze([
  {x:-27,z:26},{x:-15,z:14},{x:-10,z:12},{x:4,z:12},{x:15,z:13},{x:21,z:13}
]);
export const PAVING_HALF_WIDTH = 1.7;
export function pavedPathAt(x,z) {
  if(expansionPathAt(x,z)||districtPathAt(x,z))return true;
  for(let i=1;i<PAVING_POINTS.length;i++){
    const a=PAVING_POINTS[i-1],b=PAVING_POINTS[i],dx=b.x-a.x,dz=b.z-a.z;
    const f=clamp(((x-a.x)*dx+(z-a.z)*dz)/(dx*dx+dz*dz),0,1);
    if((x-a.x-dx*f)**2 + (z-a.z-dz*f)**2 <= PAVING_HALF_WIDTH**2)return true;
  }
  return false;
}
