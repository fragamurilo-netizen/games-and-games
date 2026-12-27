#[compute]
#version 450
// Física do tecido na placa de vídeo. Cada vértice solto da roupa é uma partícula presa aos vizinhos.
// O corpo animado dá o alvo; a partícula só pode se afastar dele até maxd e não pode entrar na pele.
// passo 0: pele e integração; 1 e 2: ajuste dos fios (A para B, B para A); 3: normais e saída.
layout(local_size_x = 64) in;

layout(set = 0, binding = 0, std430) readonly buffer Rest { vec4 rest[]; };   // 2 por vértice: pos+maxd, normal+(empurrão da coxa, folga até a pele)
layout(set = 0, binding = 1, std430) readonly buffer Skin { uvec2 skin[]; };  // ossos e pesos em bytes
layout(set = 0, binding = 2, std430) readonly buffer Adj { uint adj[]; };     // 8 triângulos por vértice: pares (b, c)
layout(set = 0, binding = 3, std430) buffer PosA { vec4 pa[]; };
layout(set = 0, binding = 4, std430) buffer PosB { vec4 pb[]; };
layout(set = 0, binding = 5, std430) buffer Prev { vec4 prev[]; };
layout(set = 0, binding = 6, std430) buffer Target { vec4 tg[]; };            // 2 por vértice: alvo, normal
layout(set = 0, binding = 7, rgba32f) uniform writeonly image2D img;
layout(set = 1, binding = 0, std430) readonly buffer Bones { vec4 bones[]; };

layout(push_constant, std430) uniform Pc {
	uint n;
	uint boff;
	uint step;
	uint fresh;
	vec3 wind;
	float dt;
	float ratio;
	float time;
	float rows;
	uint coat;    // bits 31 e 30 para calção e camisa solta, os outros para o tamanho da jaqueta
	vec4 fabric;  // rigidez, arrasto, absorção, água externa
	vec4 fit;     // suor, altura da virilha, comprimento do tronco, escala
	vec4 lapel;   // deslocamento da pega e índice do fio + 1 + força/2
	vec4 sleeve;
} pc;

const uint NONE = 0xffffffffu;
const uint CAPS = 60u;

vec3 xf(uint b, vec3 p, float w) {
	uint o = pc.boff + b * 3u;
	vec4 q = vec4(p, w);
	return vec3(dot(bones[o], q), dot(bones[o + 1u], q), dot(bones[o + 2u], q));
}

vec3 get(uint i, bool a) { return a ? pa[i].xyz : pb[i].xyz; }

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void capsule(inout vec3 x, vec4 a, vec4 b, float k, vec3 m) {
	vec3 d = b.xyz - a.xyz;
	float u = clamp(dot(x - a.xyz, d) / max(dot(d, d), 1e-6), 0.0, 1.0);
	vec3 v = x - (a.xyz + d * u);
	float r = mix(a.w, b.w, u) * k;
	float l = length(v);
	if (l < r) {
		// Num contato rasante a correção começa em zero. Refletir a
		// normal inteira no primeiro toque fazia a barra saltar vários cm.
		float penetration = r - l;
		v += m * min(penetration * 1.1, max(-1.6 * dot(v, m), 0.0));
		x = a.xyz + d * u + v * (r / max(length(v), 1e-4));
	}
}

// A pega comprime o pano entre os dedos. A vizinhança vem da
// posição no molde, para não prender outra dobra que passe por ali.
float grip(inout vec3 s, vec3 m, vec3 origin, vec4 pin, bool sleeve) {
	uint at = uint(pin.w) - 1u;
	if (at >= pc.n) { return 0.0; }
	vec3 d = (origin - rest[2u * at].xyz) / pc.fit.w;
	float radius = sleeve ? 0.129 : 0.183;
	float r = length(d);
	if (r >= radius) { return 0.0; }
	float weight = min(1.0, fract(pin.w) * 2.0);
	// Mesmo sem tração forte os dedos continuam fechados sobre
	// o tecido. A força governa o alcance da tensão e a abertura
	// dos dedos na soltura, sem deixar a manga escapar no repouso.
	float pinch = smoothstep(0.0, 0.25, weight);
	float lock = pinch * (1.0 - smoothstep(0.009, 0.042, r));
	float take = mix(pinch, weight, smoothstep(0.008, 0.082, r))
		* (1.0 - smoothstep(0.006, radius, r));
	float pull = dot(pin.xyz, m);
	vec3 drag = pin.xyz - m * pull;
	vec2 q = sleeve ? vec2(d.x - 0.7*d.y, d.z + 0.3*d.x) : d.xy;
	float angle = atan(q.y, q.x + 1e-7);
	float wave = 0.56 * sin(7.0 * angle + r * 11.0) + 0.44 * sin(11.0 * angle - r * 19.0);
	float lift = mix(0.005, max(0.008, pull / pc.fit.w), 1.0 - smoothstep(0.006, radius, r));
	float fold = (0.004 + wave * 0.008) * smoothstep(0.014, 0.055, r);
	s += take * (drag * (1.0 - 0.32 * r / radius) + m * pc.fit.w * max(lift + fold, 0.0));
	return lock;
}

void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= pc.n) {
		return;
	}
	vec4 r0 = rest[i * 2u];
	vec4 r1 = rest[i * 2u + 1u];
	// O pano úmido ganha massa, adere mais ao corpo e cede menos ao vento.
	float damp = 0.0;
	if (pc.step == 0u) {
		// O suor prende primeiro as axilas, as costas e a gola. O
		// tecido que pende livre não recebe o suor diretamente da pele.
		float y = (r0.y - pc.fit.y) / max(pc.fit.z, 0.1);
		float x = abs(r0.x) / max(pc.fit.w, 0.5);
		float trunk = 1.0 - smoothstep(0.10, 0.23, x);
		float armpit = smoothstep(0.08, 0.16, x) * (1.0 - smoothstep(0.18, 0.32, x))
			* (1.0 - smoothstep(0.04, 0.20, abs(y - 0.72)));
		float chest = smoothstep(0.20, 0.80, y) * trunk;
		float zone = fract(r1.w) > 0.985 ? 0.0 : max(armpit, max(chest, 0.20 * trunk));
		float sweat = pc.fit.x * smoothstep(0.05, 0.92, zone + pc.fit.x * 0.20);
		float exposed = 0.72 + 0.28 * smoothstep(0.34, 0.93, y);
		float rain = pc.fabric.w * mix(exposed, 1.0, pc.fabric.w);
		damp = pc.fabric.z * (sweat + rain * (1.0 - sweat));
	} else {
		damp = tg[i * 2u + 1u].w;
	}
	bool canvas = i < (pc.coat & 0x3fffffffu);
	bool shorts = (pc.coat & 0x80000000u) != 0u;
	float cuff = shorts ? smoothstep(0.006, 0.032, r0.w) : 0.0;
	float stiffness = pc.fabric.x;
	float water = pc.fabric.w;
	float maxd = r0.w * (1.0 - 0.37 * damp - 0.11 * water);
	if (pc.step == 0u) {
		vec4 w = unpackUnorm4x8(skin[i].y);
		uvec4 b = uvec4(skin[i].x & 255u, (skin[i].x >> 8) & 255u, (skin[i].x >> 16) & 255u, skin[i].x >> 24);
		vec3 s = vec3(0.0), m = vec3(0.0);
		for (int k = 0; k < 4; k++) {
			if (w[k] > 0.0) {
				s += xf(b[k], r0.xyz, 1.0) * w[k];
				m += xf(b[k], r1.xyz, 0.0) * w[k];
			}
		}
		s /= max(dot(w, vec4(1.0)), 1e-4);
		m = normalize(m);
		float held = 0.0;
		if (pc.lapel.w > 0.0) {
			held = grip(s, m, r0.xyz, pc.lapel, false);
		}
		if (pc.sleeve.w > 0.0) {
			held = max(held, grip(s, m, r0.xyz, pc.sleeve, true));
		}
		vec3 old = pc.fresh == 1u ? s : tg[i * 2u].xyz;
		// Corrida e mudança de direção: o contato transmite parte do
		// deslocamento à roupa antes de calcular a força do vento.
		float speed = length(s - old) / max(pc.dt, 1e-4);
		float contact = smoothstep(1.8, 9.4, speed) * (1.0 - smoothstep(0.045, 0.095, maxd));
		contact *= 1.0 - 0.45 * cuff;
		float constraint = held > 0.0 ? -held : contact;
		// A barra sem pele por baixo usa o canal de contato para a
		// elevação da coxa. Sobe pelo quadril antes de bater no joelho.
		if ((pc.coat & 0x40000000u) != 0u && fract(r1.w) > 0.985) {
			uint c = pc.boff + CAPS;
			vec3 front = normalize(xf(0u, vec3(0, 0, 1), 0.0));
			vec3 leg_l = normalize(bones[c + 1u].xyz - bones[c].xyz);
			vec3 leg_r = normalize(bones[c + 3u].xyz - bones[c + 2u].xyz);
			vec2 lift = smoothstep(vec2(0.17), vec2(0.85), vec2(dot(leg_l, front), dot(leg_r, front)));
			float side = smoothstep(-0.08, 0.08, r0.x / pc.fit.w);
			float facing = smoothstep(0.0, 0.79, dot(m, front));
			float rise = mix(lift.y, lift.x, side) + 0.43 * min(side, 1.0 - side) * abs(lift.y - lift.x);
			constraint = 1.0 + rise * facing * (floor(r1.w) / 64.0);
		}
		tg[i * 2u] = vec4(s, constraint);
		tg[i * 2u + 1u] = vec4(m, damp);
		if (pc.fresh == 1u) {
			pa[i] = vec4(s, 1.0);
			prev[i] = vec4(s, 1.0);
			return;
		}
		if (maxd < 0.0005) {
			prev[i] = pa[i];
			pa[i] = vec4(s, 1.0);
			return;
		}
		vec3 x = pa[i].xyz;
		vec3 v = (x - prev[i].xyz) * pc.ratio;
		vec3 vs = s - old;                          // andar do corpo neste passo
		// Atrito por segundo e mola com passo implícito. A 60 Hz mantêm
		// a resposta do molde, sem prender a barra em telas de 120 Hz.
		float friction = 3.71 * stiffness + 8.8 * damp + 3.9 * water + 7.0 * contact;
		// A manga ou barra acompanha o giro do membro. Só a velocidade
		// residual em relação ao corpo alimenta o balanço livre. Limite
		// suave em m/s evita cruzar a folga inteira no quadro de uma freada.
		vec3 slip = (v - vs) * exp(-friction * pc.dt);
		float travel = pc.dt * (0.35 + 25.0 * maxd) * (1.0 + 0.18 * cuff);
		float carried = inversesqrt(1.0 + dot(slip, slip) / max(travel * travel, 1e-9));
		v = vs + slip * carried;
		vec3 vel = v / max(pc.dt, 1e-4);
		// ar: vento, corrida e pequenas rajadas
		float g = noise(x * 7.0 + vec3(0.0, pc.time * 3.0, pc.time * 5.0)) - 0.5;
		vec3 rel = pc.wind - vel;
		float rl = length(rel);
		float vn = dot(rel, m);
		float drag = pc.fabric.y * (1.0 - damp * 0.45 - water * 0.22);
		vec3 pressure = m * (0.42 * vn * abs(vn) + g * rl * rl * 0.43) + rel * 0.35;
		vec3 acc = vec3(0.0, -9.8, 0.0) + pressure * drag;
		if (cuff > 0.0) {
			// A bainha aberta deixa o ar sair em vez de inflar como
			// um balão. O lado de trás oscila na esteira da passada.
			float leeward = smoothstep(0.12, 2.8, vn);
			float flutter = g * min(45.0, rl * rl) * leeward;
			acc += m * cuff * drag * (flutter * 0.55 - 0.22 * vn * abs(vn));
			acc += cuff * drag * (rel - m * vn) * 0.52;
		}
		// Nas camisas soltas o ar escapa pelas laterais. A esteira
		// perde força com a saturação. A gola e o cós permanecem presos.
		if ((pc.coat & 0x40000000u) != 0u && maxd > 0.006) {
			float free_edge = smoothstep(0.006,0.048,maxd);
			float flow = smoothstep(0.45,5.5,rl) * (1.0-0.71*damp);
			float wave = noise(r0.xyz*8.5 + vec3(0.0,pc.time*6.1,pc.time*2.4))-0.5;
			vec3 tangent = rel - m*vn;
			float trailing = smoothstep(-0.7,2.5,vn);
			float pulse = trailing * (wave * 0.53 + g * 0.18) * min(52.0,rl*rl);
			acc += free_edge * drag * flow * (m*(pulse-0.18*vn*abs(vn)) + 0.52*tangent);
		}
		// Atrito da sarja pesada. A margem para o corpo sustenta a
		// parte de cima da manga e o peso puxa o avesso para baixo.
		if (canvas) {
			float support = smoothstep(0.08, 0.81, m.y);
			v = mix(v, vs, 1.0 - exp(-pc.dt * (7.1 + 12.0 * support)));
			acc -= m * support * max(dot(pressure, m) * drag, 0.0);
		}
		// A água que chega de fora aproxima a malha da pele em toda a
		// área de contato. As abas sem corpo por baixo continuam livres.
		if (fract(r1.w) < 0.985) {
			acc -= m * (water * 5.3 + damp * 7.9);
		}
		float al = length(acc);
		acc *= min(1.0, 140.0 / max(al, 1e-3));
		x += v + acc * pc.dt * pc.dt;
		// As pontas encharcadas pesam mais sobre a costura. No
		// tronco, o atrito do tecido úmido amortece as oscilações.
		float spring = (11.43 * stiffness + (fract(r1.w) < 0.985 ? 1.7 : -2.8) * damp) * pc.dt;
		x = s + (x - s) * (1.0 - held) / (1.0 + spring * spring);
		prev[i] = pa[i];
		pa[i] = vec4(x, 1.0);
		return;
	}
	if (pc.step == 3u) {
		vec3 x = pa[i].xyz;
		// Filetes de avesso da barra. A distância até a borda é
		// medida no molde animado, a translação vem do pano simulado.
		if (r0.w < 0.0) {
			uint src = uint(-r0.w - 1.0);
			x += pa[src].xyz - tg[src * 2u].xyz;
		}
		vec3 n = vec3(0.0);
		for (uint t = 0u; t < 8u; t++) {
			uint a = adj[i * 16u + t * 2u];
			if (a == NONE) { break; }
			n += cross(pa[adj[i * 16u + t * 2u + 1u]].xyz - x, pa[a].xyz - x);
		}
		n = normalize(n + tg[i * 2u + 1u].xyz * 1e-6);
		// Distribui a curvatura sobre o corpo. Um triângulo comprimido
		// na axila não deve inverter a iluminação dos seus vizinhos.
		vec3 reference = tg[i * 2u + 1u].xyz;
		if (maxd < 0.0005) {
			n = reference;
		} else if (fract(r1.w) < 0.985) {
			float flipped = 1.0 - smoothstep(-0.12, 0.55, dot(n, reference));
			n = normalize(mix(n, reference, 0.68 * flipped + 0.12 * damp));
		}
		ivec2 c = ivec2(int(i % 128u), int(i / 128u));
		// Os dois canais livres levam a compressão da trama e quanto
		// o pano se levantou, medidos no próprio referencial da peça.
		float lift = dot(x - tg[i * 2u].xyz, reference);
		float height = maxd > 0.0005 ? clamp(lift / max(0.010, maxd), -1.0, 1.0) : 0.0;
		imageStore(img, c, vec4(xf(19u, x, 1.0), pa[i].w));
		imageStore(img, c + ivec2(0, int(pc.rows)), vec4(normalize(xf(19u, n, 0.0)), height));
		return;
	}
	bool a2b = pc.step == 1u;
	vec3 x = get(i, a2b);
	vec3 s = tg[i * 2u].xyz;
	vec2 lengths = vec2(0.0);
	if (maxd >= 0.0005) {
		vec3 corr = vec3(0.0), avg = vec3(0.0), avt = vec3(0.0);
		float w = 0.0;
		for (uint t = 0u; t < 16u; t++) {
			uint j = adj[i * 16u + t];
			if (j == NONE) { break; }
			vec3 d = get(j, a2b) - x;
			float l = length(d);
			// A urdidura vertical cede menos que a trama transversal.
			vec3 fiber = rest[j * 2u].xyz - r0.xyz;
			float rest_len = length(fiber);
			float warp = abs(fiber.y) / max(rest_len, 1e-5);
			float L = rest_len * (1.0 + mix(0.017, 0.004, warp) / stiffness);
			lengths += vec2(rest_len, l);
			float e = l - L;
			corr += d / max(l, 1e-5) * e * (e > 0.0 ? 1.0 : 0.33 * stiffness);
			avg += d;
			avt += tg[j * 2u].xyz - s;
			w += 1.0;
		}
		w = max(w, 1.0);
		x += corr / w * 0.85 + (avg - avt) / w * (0.10 * stiffness);
		float gather = tg[i * 2u].w - 1.0;
		if (gather > 0.0) {
			vec3 up = normalize(xf(0u, vec3(0, 1, 0), 0.0));
			float desired = 0.78 * gather * maxd;
			x += up * max(0.0, desired - dot(x - s, up)) * (0.36 * gather);
		}
		vec3 o = x - s;
		// Dentro da mão o ponto permanece preso mesmo após resolver
		// as distâncias dos fios. Ao soltar, a inércia volta gradualmente.
		float held = max(0.0, -tg[i * 2u].w);
		maxd *= 1.0 - held;
		float ol = length(o);
		if (ol > maxd) {
			x = s + o * (maxd / ol);
		}
		vec3 m = tg[i * 2u + 1u].xyz;
		float gap = fract(r1.w);
		if (gap < 0.985) {
			// Limita o deslizamento separadamente da folga normal.
			// Evita que um punho, debrum ou bainha migre para o lado
			// oposto da articulação numa passada curta e veloz.
			float contact = max(0.0, tg[i * 2u].w);
			float room = gap * 0.25;
			// Capilaridade junto ao corpo: só aproxima dentro da folga
			// já medida no molde, sem atravessar a pele ou o cós.
			float cling = damp * min(0.007, room * 0.60);
			float lift = dot(x - s, m);
			vec3 slide = x - s - m * lift;
			float travel = (0.008 + 0.73 * room + (0.22 + 0.23 * cuff) * maxd) * (1.0 - 0.33 * contact - 0.12 * damp);
			slide *= min(1.0, travel / max(length(slide), 1e-5));
			lift = mix(lift, min(-cling, lift), 0.24 * damp * (1.0 - held));
			if (canvas) {
				// Contato unilateral com o molde animado. O lado de cima
				// assenta no ombro ou antebraço. A parte inferior pode
				// pender e oscilar. A mão puxa o próprio alvo s, sem soltar
				// a região inteira quando fecha os dedos sobre a lapela.
				float support = smoothstep(0.01, 0.74, m.y);
				float hang = smoothstep(0.18, 0.92, -m.y);
				float slack = 0.004 + 0.011 * hang + 0.003 * (1.0 - support);
				lift = min(lift, slack * pc.fit.w);
				lift = mix(lift, min(lift, -room * 0.86), 0.23 * support * (1.0 - held));
				float rise = max(0.0, slide.y - 0.004 * pc.fit.w);
				slide *= 1.0 - 0.78 * rise / max(0.001, slide.y);
			}
			x = s + slide + m * max(lift, -room * (1.0 - 0.19 * contact));
		}
		float k = floor(r1.w) / 64.0;   // entra aos poucos abaixo do quadril
		if (k > 0.0) {
			// a coxa com o calção por cima: a barra da camisa fica por fora
			uint c = pc.boff + CAPS;
			// quanto o joelho está erguido vem no raio (Cloth._pack). A barriga da camisa só é empurrada com ele no alto
			float u = pc.fit.w;
			vec2 up = clamp((vec2(bones[c].w, bones[c + 2u].w) / u - 0.097) * 60.0, 0.0, 1.0);
			vec2 kk = k * (gap < 0.985 ? mix(vec2(0.50), vec2(1.0), up) : vec2(1.0));
			// Sob a aba de algodão existe uma segunda camada, mesmo
			// com os dois pés no chão. O volume é o da calça do atleta.
			if (canvas && gap >= 0.985) {
				kk = max(kk, vec2(0.975));
			}
			capsule(x, bones[c], bones[c + 1u], kk.x, m);
			capsule(x, bones[c + 2u], bones[c + 3u], kk.y, m);
			capsule(x, bones[c], bones[c + 2u], min(kk.x, kk.y) * 0.9, m);
		}
	}
	if (a2b) {
		pb[i] = vec4(x, 1.0);
	} else {
		// Positivo quando as fibras encurtam. A média ponderada pelo
		// comprimento evita amplificar a divisão em triângulos estreitos.
		float strain = (lengths.x - lengths.y) / max(lengths.x, 1e-4);
		pa[i] = vec4(x, 1.0 + clamp(strain, -0.25, 0.25));
	}
}
