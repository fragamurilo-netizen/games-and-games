#[compute]
#version 450
// Cabelo e calção soltos, na placa de vídeo. Cada ponto é uma partícula: o corpo animado dá o alvo, o
// ar (vento + a velocidade do próprio surfista) empurra, a água pesa, e o fio não estica.
// passo 0: alvo e integração; 1 e 2: fios e colisão (A para B, B para A); 3: saída por vértice.
// Nasceu do tecido do Pódio (podio/assets/shaders/cloth.glsl); aqui ganhou cabelo, água e rajadas.
layout(local_size_x = 64) in;

layout(set = 0, binding = 0, std430) readonly buffer Rest { vec4 rest[]; };   // 3 por ponto: pos+livre, normal+folga até a pele, fio/rigidez local/rigidez geral/exposição
layout(set = 0, binding = 1, std430) readonly buffer Liga { uvec4 lig[]; };   // pai, raiz, ossos e pesos em bytes
layout(set = 0, binding = 2, std430) readonly buffer Adj { uint adj[]; };     // 16 por ponto: pares (b, c) no pano; vizinhos no cabelo
layout(set = 0, binding = 3, std430) buffer PosA { vec4 pa[]; };
layout(set = 0, binding = 4, std430) buffer PosB { vec4 pb[]; };
layout(set = 0, binding = 5, std430) buffer Prev { vec4 prev[]; };
layout(set = 0, binding = 6, std430) buffer Target { vec4 tg[]; };            // 2 por ponto: alvo, normal
layout(set = 0, binding = 7, std430) readonly buffer Rend { vec4 rend[]; };   // por vértice: normal de repouso, ponto
layout(set = 0, binding = 8, rgba32f) uniform writeonly image2D img;
layout(set = 1, binding = 0, std430) readonly buffer Bones { vec4 bones[]; };

layout(push_constant, std430) uniform Pc {
	uint n;
	uint boff;
	uint passo;
	uint novo;
	vec3 vento;
	float dt;
	float razao;
	float tempo;
	float linhas;
	float cabelo;
	vec4 plano;        // superfície da água: normal e distância
	vec3 corrente;
	float molhado;
	uint nr;
	float k60;
	float rastro;
	float _p;
} pc;

const uint NADA = 0xffffffffu;
const uint CAPS = 60u;
const uint NCAP = 9u;

vec3 xf(uint b, vec3 p, float w) {
	uint o = pc.boff + b * 3u;
	vec4 q = vec4(p, w);
	return vec3(dot(bones[o], q), dot(bones[o + 1u], q), dot(bones[o + 2u], q));
}
vec3 pega(uint i, bool a) { return a ? pa[i].xyz : pb[i].xyz; }

float hash(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float ruido(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

// distância até a cápsula c (negativa = dentro) e a direção de saída
float capsula(uint c, vec3 x, out vec3 fora) {
	vec4 a = bones[pc.boff + CAPS + c * 2u];
	vec4 b = bones[pc.boff + CAPS + c * 2u + 1u];
	vec3 d = b.xyz - a.xyz;
	float u = clamp(dot(x - a.xyz, d) / max(dot(d, d), 1e-6), 0.0, 1.0);
	vec3 v = x - (a.xyz + d * u);
	float l = length(v);
	fora = v / max(l, 1e-4);
	return l - mix(a.w, b.w, u);
}

vec3 pele(uint i, vec3 v, float w) {
	vec4 p = unpackUnorm4x8(lig[i].w);
	uint bz = lig[i].z;
	vec3 s = vec3(0.0);
	for (int k = 0; k < 4; k++) {
		if (p[k] > 0.0) {
			s += xf((bz >> (8 * k)) & 255u, v, w) * p[k];
		}
	}
	return s / max(dot(p, vec4(1.0)), 1e-4);
}

void main() {
	uint i = gl_GlobalInvocationID.x;
	bool cab = pc.cabelo > 0.5;
	if (pc.passo == 3u) {
		if (i >= pc.nr) { return; }
		uint q = floatBitsToUint(rend[i].w);
		vec3 x = pa[q].xyz;
		vec3 n;
		if (cab) {
			// a normal gira junto com o pedaço de fio
			n = normalize(pele(q, rend[i].xyz, 0.0));
			uint p = lig[q].x;
			if (p != NADA) {
				vec3 a = tg[q * 2u].xyz - tg[p * 2u].xyz;
				vec3 b = x - pa[p].xyz;
				float la = length(a), lb = length(b);
				if (la > 1e-4 && lb > 1e-4) {
					a /= la; b /= lb;
					vec3 e = cross(a, b);
					float c = dot(a, b);
					if (c > -0.95) {
						n = n + cross(e, n) + cross(e, cross(e, n)) / (1.0 + c);
					}
				}
			}
		} else {
			n = vec3(0.0);
			for (uint t = 0u; t < 8u; t++) {
				uint a = adj[q * 16u + t * 2u];
				if (a == NADA) { break; }
				n += cross(pa[adj[q * 16u + t * 2u + 1u]].xyz - x, pa[a].xyz - x);
			}
			n = normalize(n + tg[q * 2u + 1u].xyz * 1e-7);
		}
		ivec2 c = ivec2(int(i % 128u), int(i / 128u));
		imageStore(img, c, vec4(xf(19u, x, 1.0), 1.0));
		imageStore(img, c + ivec2(0, int(pc.linhas)), vec4(normalize(xf(19u, n, 0.0)), 0.0));
		return;
	}
	if (i >= pc.n) { return; }
	vec4 r0 = rest[i * 3u];
	vec4 r1 = rest[i * 3u + 1u];
	vec4 r2 = rest[i * 3u + 2u];
	uint pai = lig[i].x;
	float livre = r0.w;
	bool preso = cab ? pai == NADA : livre < 0.0005;
	if (pc.passo == 0u) {
		vec3 m = normalize(pele(i, r1.xyz, 0.0));
		vec3 s = pele(i, r0.xyz, 1.0);
		// molhado: cola na pele e perde o volume
		s -= m * r1.w * pc.molhado * (cab ? 0.62 * smoothstep(0.10, 0.02, r1.w) : 0.55);
		vec3 velho = tg[i * 2u].xyz;
		tg[i * 2u] = vec4(s, 1.0);
		tg[i * 2u + 1u] = vec4(m, 0.0);
		if (pc.novo == 1u) {
			pa[i] = vec4(s, 1.0);
			prev[i] = vec4(s, 1.0);
			return;
		}
		if (preso) {
			prev[i] = pa[i];
			pa[i] = vec4(s, 1.0);
			return;
		}
		vec3 x = pa[i].xyz;
		vec3 v = (x - prev[i].xyz) * pc.razao;
		vec3 vs = s - velho;
		float cola = mix(cab ? 0.02 : 0.06, cab ? 0.10 : 0.22, pc.molhado);
		v = mix(v, vs, 1.0 - pow(1.0 - cola, pc.k60));
		vec3 vel = v / max(pc.dt, 1e-4);
		float sub = smoothstep(-0.01, 0.06, pc.plano.w - dot(pc.plano.xyz, x));
		// ar: rajadas que passam, turbulência atrás do corpo
		vec3 q = x * 0.35 - pc.vento * pc.tempo * 0.30;
		vec3 vento = pc.vento * (0.55 + 0.90 * ruido(q)) + length(pc.vento) * 0.35 * (vec3(ruido(q * 2.3 + 7.0), ruido(q * 2.3 + 17.0), ruido(q * 2.3 + 29.0)) - 0.5);
		vec3 rel = vento - vel;
		float rl = length(rel);
		float g = ruido(x * (cab ? 9.0 : 7.0) + vec3(0.0, pc.tempo * 3.0, pc.tempo * 5.0)) - 0.5;
		vec3 acc = vec3(0.0, -9.81, 0.0);
		if (cab) {
			vec3 lado = vec3(ruido(x * 11.0 + vec3(pc.tempo * 6.0, 0.0, 3.0)), ruido(x * 11.0 + vec3(9.0, pc.tempo * 6.0, 0.0)), g + 0.5) - 0.5;
			acc += (rel * rl * 0.85 + lado * rl * rl * 0.75) * r2.w * mix(1.0, 0.16, pc.molhado);
		} else {
			float vn = dot(rel, m);
			acc += (m * (0.62 * vn * abs(vn)) + m * g * rl * rl * 0.75 + rel * 0.35) * mix(1.0, 0.22, pc.molhado);
		}
		float al = length(acc);
		acc *= min(1.0, 170.0 / max(al, 1e-3));
		if (sub > 0.0) {
			// dentro d'água quase não pesa e segue a corrente
			vec3 redemoinho = (vec3(ruido(x * 5.0 + pc.tempo * 0.9), ruido(x * 5.0 + 31.0 + pc.tempo * 0.8), ruido(x * 5.0 + 57.0 - pc.tempo)) - 0.5) * 0.5;
			acc = mix(acc, vec3(0.0, cab ? 0.7 : 0.2, 0.0), sub);
			v = mix(v, (pc.corrente + redemoinho) * pc.dt, sub * (1.0 - exp(-9.0 * pc.dt)));
		}
		x += v + acc * pc.dt * pc.dt;
		x = mix(x, s, 1.0 - pow(1.0 - r2.z * mix(1.0, 0.35, sub), pc.k60));
		prev[i] = pa[i];
		pa[i] = vec4(x, 1.0);
		return;
	}
	bool ab = pc.passo == 1u;
	vec3 x = pega(i, ab);
	vec3 s = tg[i * 2u].xyz;
	if (!preso) {
		vec3 corr = vec3(0.0), med = vec3(0.0);
		float w = 0.0;
		for (uint t = 0u; t < 16u; t++) {
			uint j = adj[i * 16u + t];
			if (j == NADA) { if (cab) { continue; } else { break; } }
			vec3 d = pega(j, ab) - x;
			vec3 dt0 = tg[j * 2u].xyz - s;
			float l = length(d);
			float L = length(dt0) * 1.01 + 1e-5;
			float e = l - L;
			corr += d / max(l, 1e-5) * e * (e > 0.0 ? 1.0 : 0.35);
			med += d - dt0;
			w += 1.0;
		}
		w = max(w, 1.0);
		if (cab) {
			vec3 xp = pega(pai, ab);
			vec3 d0 = s - tg[pai * 2u].xyz;
			x += corr / w * 0.45 + med / w * 0.10;
			x = mix(x, xp + d0, r2.y);                  // o fio guarda o penteado
			vec3 d = x - xp;
			float l = length(d), L = length(d0);
			x = xp + d * (clamp(l, L * 0.75, L * 1.015) / max(l, 1e-5));
			vec3 raiz = tg[lig[i].y * 2u].xyz;
			d = x - raiz;
			l = length(d);
			if (l > r2.x) { x = raiz + d * (r2.x / l); }
			for (uint c = 0u; c < NCAP; c++) {
				vec3 fora, f2;
				float sd = capsula(c, x, fora);
				if (sd < 0.02) {
					float s0 = min(capsula(c, s, f2), 0.004);   // o repouso já pode entrar um pouco
					if (sd < s0) { x += fora * (s0 - sd); }
				}
			}
		} else {
			x += corr / w * 0.85 + med / w * 0.10;
			vec3 o = x - s;
			float ol = length(o);
			float lim = livre * mix(1.0, 0.55, pc.molhado);
			if (ol > lim) { x = s + o * (lim / ol); }
			vec3 m = tg[i * 2u + 1u].xyz;
			float sd = dot(x - s, m) + r1.w * mix(1.0, 0.45, pc.molhado);
			if (sd < 0.0) { x -= m * sd; }
		}
	}
	if (ab) { pb[i] = vec4(x, 1.0); } else { pa[i] = vec4(x, 1.0); }
}
