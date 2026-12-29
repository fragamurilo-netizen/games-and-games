shader_type spatial;
render_mode cull_disabled;
// Público de verdade: a pose de cada vértice vem da textura (posição e normal por pose).
// Poses: 0 sentado, 1 inclinado, 2 palma fechada, 3 palma aberta, 4 braços para cima, 5 punhos, 6 de pé, 7 de pé aplaudindo.
// INSTANCE_CUSTOM = (fase, energia, tom de pele, cabelo e roupa). COLOR = (parte / 10, luz, altura, lado)
// Energia negativa: de pé na beira da estrada. Módulo 1: equipe de apoio (não torce). 2: segurança de colete. 3: voluntário.
// Parte da torcida veste as cores dos países da prova (time_cor: duas cores por país), em blocos de arquibancada;
// alguns assistem de pé, e na comemoração a ola atravessa as fileiras.
global uniform float stadium_rain;
global uniform float crowd_hype;
varying flat float exposure_rain;
global uniform vec4 crowd_event;
global uniform float crowd_light;
#include "salao.gdshaderinc"
varying flat float penumbra;
uniform sampler2D poses : filter_nearest, repeat_disable;
uniform vec3 pal[12] : source_color;
uniform vec3 time_cor[8] : source_color;
uniform int times = 0;
// Sinal positivo para a torcida da casa, negativo para a visitante.
// Módulo 1 no gol e 0,55 na defesa. Zero mantém o lance neutro.
uniform float support = 0.0;
uniform bool calm = false;
uniform float torcida = 0.55;
uniform float verao = 0.0;            // 1 na praia: bermuda, pé no chão, regata e gente sem camisa
varying flat vec3 sa;
varying flat vec3 sb;
varying flat float section_team;
varying flat float role;
varying flat vec4 cu;
varying vec3 cc;
varying float ao;
varying vec2 pat;
varying flat float part;
varying vec3 rp;                      // posição em repouso, origem entre os olhos: x lado, y altura, z frente
float rnd(float x) { return fract(sin(x * 127.1) * 43758.5453); }
// Roupa de rua: muito preto, cinza, branco e jeans; o resto são cores da paleta, cada peça com o seu tom e o seu desbotado.
vec3 roupa(float a, float b) {
	float k = rnd(a * 3.7 + b * 1.9);
	float v = rnd(a * 11.3 + b * 5.7);
	if (k < 0.24) { return vec3(0.012, 0.013, 0.016) * (1.0 + 3.0 * v); }
	if (k < 0.38) { return vec3(0.62, 0.61, 0.58) * (0.62 + 0.38 * v); }
	if (k < 0.48) { return vec3(0.17, 0.175, 0.18) * (0.5 + v); }
	if (k < 0.62) { return mix(vec3(0.020, 0.036, 0.085), vec3(0.10, 0.17, 0.30), v); }
	vec3 c = pal[int(rnd(a * 7.13 + b * 3.7) * 11.99)];
	c *= vec3(0.82, 0.82, 0.82) + 0.36 * vec3(rnd(a * 17.1), rnd(b * 23.3 + a), rnd(b * 31.7));
	return mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.62 + 0.38 * rnd(b * 3.1)) * (0.45 + 0.75 * v);
}
vec3 grab(int v, int p, int n) { return texelFetch(poses, ivec2(v, p * 2 + n), 0).xyz; }
void vertex() {
	int v = int(UV.x + 0.5);
	rp = texelFetch(poses, ivec2(v, 16), 0).xyz;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float en0 = abs(INSTANCE_CUSTOM.y);
	float en = min(en0, 1.0);
	role = en0 > 2.5 ? 3.0 : (en0 > 1.5 ? 2.0 : 0.0);
	vec3 orig = MODEL_MATRIX[3].xyz;
	bool fanatic = en < 0.98;
	// A camisa e a reação usam o mesmo setor e a mesma variação por pessoa.
	int team = -1;
	if (times > 0 && fanatic && rnd(INSTANCE_CUSTOM.x * 5.5 + INSTANCE_CUSTOM.w * 2.1) < torcida) {
		float block = rnd(dot(floor(orig.xz / 9.0), vec2(1.37, 5.11)));
		team = int(fract(block + rnd(INSTANCE_CUSTOM.w * 3.3) * 0.3) * float(times + 1));
		if (team >= times) { team = 0; }
	}
	penumbra = salao(orig);
	bool foot = INSTANCE_CUSTOM.y < 0.0; // de pé na beira da estrada
	float tm = TIME;
	float cyc = 0.5 + 0.5 * sin(tm * 0.13 + ph * 3.0);
	// Uma arquibancada vê o lance antes da outra. O setor próximo puxa as palmas.
	float lag = 0.09 + min(0.9, length(orig.xz - crowd_event.xz) / 150.0) + 0.24 * fract(ph * 1.71);
	float t = crowd_event.y - lag;
	float surge = smoothstep(0.0, 0.21, t) * (1.0 - smoothstep(0.54, 1.55, t)) * crowd_event.w;
	float base = crowd_hype * (1.0 - crowd_event.w * (1.0 - smoothstep(0.0, 0.75, t)));
	float gaze_weight = surge;
	float dejected = 0.0;
	if (support != 0.0 && team >= 0) {
		float alignment = team == 0 ? support : -support;
		// A arquibancada rival se inclina e cala. A que fez o gol
		// levanta em blocos, mesmo sendo a menor torcida do estádio.
		float response = smoothstep(0.0, 0.20, t) * (1.0 - smoothstep(0.85, 1.82, t));
		dejected = max(0.0, -alignment) * response;
		base *= 1.0 - dejected;
		surge = alignment < 0.0 ? surge * 0.16 : max(surge, response * alignment);
	}
	float clap = smoothstep(0.0, 0.18, max(base, surge) * 1.15 - 0.12 - en * 0.74);
	float up = smoothstep(0.0, 0.16, max(base * 0.91, surge * 1.21) - 0.42 - en * 0.79);
	// ola: quando a festa é grande, uma onda de gente levantando corre pela arquibancada
	float ola = 0.0;
	if (!calm && base > 0.5) {
		ola = smoothstep(0.55, 0.95, sin(dot(orig.xz, vec2(0.11, 0.07)) - tm * 2.3)) * smoothstep(0.5, 0.72, base);
	}
	if (fanatic) { up = max(up, ola); } else { up = 0.0; clap = 0.0; }
	float w1 = max(smoothstep(0.62, 0.72, cyc), dejected) * (1.0 - clap);
	// um em cada dez assiste de pé
	if (!foot && fanatic && rnd(INSTANCE_CUSTOM.x * 31.7 + INSTANCE_CUSTOM.w * 7.9) > 0.90) { foot = true; }
	// As decisões são iguais para todos os vértices de uma pessoa.
	// Lê só poses de peso não nulo, inclusive durante a transição.
	int rest = foot ? 6 : (w1 >= 1.0 ? 1 : 0);
	vec3 p = grab(v, rest, 0);
	vec3 nn = grab(v, rest, 1);
	if (!foot && w1 > 0.0 && w1 < 1.0) {
		p = mix(p, grab(v, 1, 0), w1);
		nn = mix(nn, grab(v, 1, 1), w1);
	}
	if (clap > 0.0 && up < 1.0) {
		float beat = 0.5 + 0.5 * sin(tm * (13.0 + 4.0 * en) + ph);
		float section = dot(floor(orig.xz / 7.0), vec2(1.5, 0.65));
		beat = mix(beat, 0.5 + 0.5 * sin(tm * 14.0 + section + ph * 0.12), surge * 0.9);
		if (foot) {
			p = mix(p, grab(v, 7, 0), clap * (0.72 + 0.28 * beat));
			nn = mix(nn, grab(v, 7, 1), clap);
		} else {
			p = mix(p, mix(grab(v, 2, 0), grab(v, 3, 0), beat), clap);
			nn = mix(nn, mix(grab(v, 2, 1), grab(v, 3, 1), beat), clap);
		}
	}
	if (up > 0.0) {
		float fist = 0.5 + 0.5 * sin(tm * (6.0 + 3.0 * en) + ph * 2.0);
		p = mix(p, mix(grab(v, 4, 0), grab(v, 5, 0), fist), up);
		nn = mix(nn, mix(grab(v, 4, 1), grab(v, 5, 1), fist), up);
	}
	float h = clamp(p.y, 0.0, 1.6);
	// A cabeça segue o lance em relação à orientação do assento.
	// A região em volta dos olhos acompanha o giro inteiro. O pescoço
	// amortece o movimento e os braços continuam livres para aplaudir.
	float neck = smoothstep(-0.245, -0.094, rp.y) * (1.0 - smoothstep(0.128, 0.19, abs(rp.x)));
	neck *= (1.0 - smoothstep(0.151, 0.22, abs(rp.z))) * (1.0 - smoothstep(0.22, 0.31, rp.y));
	if (neck > 0.0) {
		vec2 target = crowd_event.xz - orig.xz;
		float gaze = dot(MODEL_MATRIX[0].xz, target) / max(1.0, length(target));
		float yaw = neck * (clamp(gaze, -0.84, 0.84) * gaze_weight * 0.74 + sin(tm * 0.86 + ph * 4.3) * 0.085);
		mat2 turn = mat2(vec2(cos(yaw), -sin(yaw)), vec2(sin(yaw), cos(yaw)));
		p.xz += turn * rp.xz - rp.xz;
		nn.xz = turn * nn.xz;
	}
	if (fanatic && (surge > 0.0 || dejected > 0.0)) {
		float torso = smoothstep(0.18, 0.90, h);
		// No gol a primeira fileira se inclina e se ergue. A torcida
		// rival baixa a cabeça e alguns se voltam para a pessoa ao lado.
		float neighbor = smoothstep(0.52, 0.93, t) * sin(ph * 4.0);
		p.x += neighbor * (0.065 * dejected + 0.052 * surge) * torso;
		p.z += torso * (surge * (1.0 - up) * (0.023 + 0.073 * en) + dejected * 0.064);
		p.y -= dejected * (torso * (0.018 + 0.039 * en) + neck * 0.039);
	}
	if (up > 0.0 && !calm) {
		float jump = max(0.0, sin(tm * (6.0 + 2.0 * en) + ph));
		p.y += up * jump * (0.095 + 0.084 * en) * step(0.4, fract(en * 7.3));
	}
	p.x += (sin(tm * (0.7 + en) + ph) * 0.022 + up * sin(tm * 2.6 + ph) * 0.04) * h;
	p.z += sin(tm * (0.5 + en) + ph * 1.7) * 0.012 * h;
	// Nas primeiras filas a cobertura protege menos. Cada pessoa se
	// inclina de forma independente e se endireita para comemorar.
	exposure_rain = stadium_rain * (1.0 - smoothstep(2.2, 10.0, orig.y)) * (0.62 + 0.38 * fract(ph * 6.3));
	if (stadium_rain > 0.0) {
		float guard = exposure_rain * (1.0 - up) * (1.0 - clap * 0.76) * smoothstep(0.42,1.22,h);
		p.z += guard * (0.093 + 0.030*sin(tm*1.6 + ph));
		p.y -= guard * (0.032 + 0.015*sin(tm*1.6 + ph));
	}
	VERTEX = p;
	NORMAL = normalize(nn);
	cu = INSTANCE_CUSTOM;
	part = floor(COLOR.r * 10.0 + 0.5);
	// A malha gravada por gen_crowd marcou vértices da testa como
	// cabelo e escureceu os olhos. Em triângulos simplificados esse
	// material se estendia pelo nariz. Recupere a pele antes de interpolar.
	float tone = COLOR.g;
	if (rp.z > 0.04 && abs(abs(rp.x) - 0.031) < 0.0211) {
		if (part == 3.0 && abs(rp.y - 0.019) < 0.0061 && abs(tone - 0.5) < 0.005) {
			part = 0.0;
			tone = 0.76;
		}
		if (part == 0.0 && abs(rp.y) < 0.0081 && abs(abs(rp.x) - 0.031) < 0.0131) {
			tone = clamp(tone / 0.45, 0.58, 0.90);
		}
	}
	pat = COLOR.ba;
	float r1 = rnd(cu.x * 13.7 + cu.w * 5.1);
	vec3 skin = mix(vec3(0.80, 0.54, 0.41), vec3(0.17, 0.085, 0.05), cu.z);
	vec3 hair = mix(vec3(0.012, 0.009, 0.007), vec3(0.20, 0.10, 0.04), cu.w * cu.w * step(cu.z, 0.55));
	hair = mix(hair, vec3(0.42, 0.40, 0.38), step(0.93, rnd(cu.w * 91.0)));
	vec3 pants = mix(vec3(0.03, 0.045, 0.09), vec3(0.24, 0.20, 0.15), step(0.72, r1)) * (0.7 + 0.8 * rnd(r1 * 7.0));
	if (part < 0.5) { cc = skin; }
	else if (part < 1.5) { cc = vec3(1.0); }
	else if (part < 2.5) { cc = pants; }
	else if (part < 3.5) { cc = hair; }
	else if (part < 4.5) { cc = mix(vec3(0.75), vec3(0.05), step(0.55, rnd(r1 * 3.0))); }
	else if (part < 5.5) { cc = skin * vec3(0.85, 0.45, 0.42); }
	else { cc = pal[int(rnd(cu.w * 17.0) * 11.99)] * 0.8; }
	// camisa: cores do país (em blocos de uns 9 m, com mistura nas bordas) ou roupa comum
	section_team = float(team);
	if (team >= 0) {
		sa = time_cor[team * 2];
		sb = time_cor[team * 2 + 1];
		// tecido tingido de verdade, cada camisa com o seu tanto de lavagens
		float lav = 0.70 + 0.25 * rnd(cu.w * 41.0);
		sa = mix(vec3(dot(sa, vec3(0.3, 0.6, 0.1))), sa, lav) * (0.72 + 0.2 * lav);
		sb = mix(vec3(dot(sb, vec3(0.3, 0.6, 0.1))), sb, lav) * (0.72 + 0.2 * lav);
		if (part > 5.5) { cc = sb * COLOR.g; }
	} else {
		// As cores civis só aparecem nos fragmentos de camisa. Evitar
		// dois sorteios de paleta para cada vértice da arquibancada.
		sa = vec3(0.0);
		sb = vec3(0.0);
	}
	if (role > 1.5) {
		sa = role > 2.5 ? vec3(0.03, 0.52, 0.47) : vec3(0.80, 0.86, 0.04);
		if (part > 1.5 && part < 2.5) { cc = (role > 2.5 ? vec3(0.50, 0.44, 0.33) : vec3(0.02, 0.025, 0.04)) * COLOR.g; }
		if (part > 5.5) { cc = sa * COLOR.g; }
	}
	cc *= tone;
	// sentadas lado a lado, as pessoas tapam o céu umas das outras: só cabeça e ombros recebem a luz cheia
	ao = mix(0.14, 1.0, smoothstep(-0.10, 0.95, p.y));
}
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// Relevo a partir de uma altura (metros), pelas derivadas na tela.
vec3 relevo(vec3 nr, vec3 pv, float alt) {
	vec3 dx = dFdx(pv);
	vec3 dy = dFdy(pv);
	vec3 r1 = cross(dy, nr);
	vec3 r2 = cross(nr, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(alt) * r1 + dFdy(alt) * r2);
	// triângulo de lado para a câmera: sem isto a divisão por zero virava um ponto preto na torcida
	vec3 v = abs(det) * nr - g;
	float m = dot(v, v);
	return m > 1e-20 && abs(det) > 1e-12 ? v * inversesqrt(m) : nr;
}
void fragment() {
	vec3 c = cc;
	float px = length(fwidth(rp));
	float perto = 1.0 - smoothstep(0.004, 0.014, px);      // detalhe que só existe a menos de uns 15 m
	float r = 0.88;
	float alt = 0.0;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (part > 0.5 && part < 1.5) {
		// camisa: lisa, listrada, com faixa no peito, de duas cores, com estampa, polo ou casaco aberto no meio
		vec3 a = sa;
		vec3 b = sb;
		if (section_team < 0.0 && role < 1.0) {
			a = roupa(cu.x, cu.w);
			b = roupa(cu.w + 0.31, cu.y);
		}
		float k = rnd(cu.x * 23.0 + cu.y * 4.0);
		c = a;
		float w = max(fwidth(pat.x) * 6.0, 0.0005);      // largura zero deixaria a listra indefinida e o brilho espalharia o erro
		if (k > 0.90) { c = mix(a, b, smoothstep(0.25 - w, 0.25 + w, abs(fract(pat.x * 6.0) - 0.5))); }
		else if (k > 0.82) { c = mix(a, b, step(abs(pat.x - 0.66), 0.09)); }
		else if (k > 0.76) { c = mix(b, a, step(pat.x, 0.72)); }
		else if (k > 0.66) {
			// estampa: três riscos largos no peito ou um escudo pequeno do lado do coração
			vec2 q = vec2(rp.x, pat.x - 0.70);
			float est = k > 0.71 ? step(abs(q.x), 0.085 - 0.02 * floor(abs(q.y) / 0.018)) * step(abs(q.y), 0.05) * step(0.35, fract(q.y / 0.034 + 0.2)) : step(length((q - vec2(0.062, 0.05)) * vec2(1.0, 0.55)), 0.020);
			c = mix(a, mix(b, vec3(0.75), 0.6), est * step(0.0, rp.z) * step(pat.y, 0.9));
		}
		bool tronco = pat.y < 0.95;
		bool frente = rp.z > 0.0;
		if (role < 1.0 && tronco && frente && k < 0.42) {
			float ax = abs(rp.x);
			if (k < 0.16) {
				// casaco aberto: camiseta clara por baixo, zíper dos dois lados
				float vao = 0.030 + 0.035 * smoothstep(0.35, 1.0, pat.x);
				vec3 baixo = mix(vec3(0.62), b, step(0.6, rnd(k * 97.0)));
				c = mix(baixo, a, smoothstep(vao - 0.002, vao + 0.002, ax));
				alt += 0.004 * smoothstep(vao - 0.003, vao + 0.003, ax);
				c = mix(c, vec3(0.35), perto * (1.0 - smoothstep(0.0015, 0.004, abs(ax - vao - 0.004))));
			} else if (k < 0.30) {
				// polo ou camisa: carcela com botões
				c *= 1.0 - 0.35 * perto * (1.0 - smoothstep(0.001, 0.004, abs(ax - 0.016))) * step(0.62, pat.x);
				vec2 bt = vec2(rp.x, mod(rp.y, 0.075) - 0.037);
				c = mix(c, vec3(0.75), perto * step(length(bt), 0.0055) * step(0.62, pat.x));
			}
		}
		// gola e barra em faixa dobrada
		float gola = smoothstep(0.925, 0.935, pat.x) * float(tronco);
		c = mix(c, k > 0.5 ? b : c * 0.72, gola * 0.8);
		alt += 0.0025 * gola;
		// Cachecol bicolor com pontas de comprimentos diferentes sobre
		// o peito. A largura das franjas se dissolve nos planos gerais.
		if (section_team >= 0.0 && tronco && frente && verao < 0.5 && cu.w > 0.55) {
			float side = sign(rp.x);
			float length_y = 0.46 + 0.065 * side * sin(cu.w * 17.0);
			float width_x = abs(abs(rp.x) - (0.082 + 0.023 * (1.0 - pat.x)));
			float aa = max(0.002, px * 0.4);
			float cloth = (1.0 - smoothstep(0.036 - aa, 0.036 + aa, width_x)) * smoothstep(length_y - aa, length_y + aa, pat.x);
			float stripe = smoothstep(-0.24, 0.24, sin(44.0 * (pat.x - length_y)));
			stripe = mix(0.5, stripe, 1.0 - smoothstep(0.01, 0.065, px));
			c = mix(c, mix(a, b, stripe) * 1.21, cloth);
			alt += 0.004 * cloth;
		}
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.88) * 0.85;
		if (role > 2.5) { c = a; }
		else if (role > 1.5) {
			// colete refletivo sobre roupa escura: mangas escuras e duas faixas prateadas
			c = pat.y > 0.95 ? vec3(0.02, 0.025, 0.04) : a;
			c = mix(c, vec3(0.78), step(pat.y, 0.95) * max(step(abs(pat.x - 0.30), 0.035), step(abs(pat.x - 0.47), 0.035)));
		}
	}
	float pp = part;
	if (verao > 0.5 && role < 1.0) {
		vec3 pele = mix(vec3(0.80, 0.54, 0.41), vec3(0.17, 0.085, 0.05), cu.z);
		float v1 = rnd(cu.x * 41.0 + cu.w * 9.0);
		float v2 = rnd(cu.w * 53.0 + cu.y * 3.0);
		if (part > 1.5 && part < 2.5) {
			if (rp.y < mix(-0.79, -1.06, v1)) {
				c = pele * 0.92;
				pp = 0.0;
			} else {
				c = roupa(cu.w + 0.7, cu.x) * 0.95 + 0.02;
			}
		} else if (part > 3.5 && part < 4.5 && v2 < 0.8) {
			c = pele * 0.86;
			pp = 0.0;
		} else if (part > 0.5 && part < 1.5) {
			// manga cortada para todos; parte do pessoal só de bermuda ou de biquíni
			bool faixa = v2 < 0.21 && abs(rp.y + 0.415) < 0.052;
			if ((v2 < 0.42 && !faixa) || pat.y > 0.95) {
				c = pele * (0.90 + 0.10 * smoothstep(0.2, 0.8, pat.x));
				pp = 0.0;
				alt = 0.0;
			}
		}
	}
	if (perto > 0.0 && pp > 0.5 && pp < 2.5) {
		// dobras do pano: compridas onde ele pende, miúdas e cruzadas na cintura e no joelho
		vec3 s = rp + vec3(cu.x, cu.w, cu.y) * 7.0;
		vec3 cz = vec3(rp.x + rp.y * 0.55 * sign(rp.x), rp.y, rp.z) + cu.w * 5.0;
		float pend = n3(s * vec3(26.0, 5.0, 26.0));
		float cruz = n3(cz * vec3(11.0, 34.0, 11.0));
		float dob = pp < 1.5 ? mix(cruz, pend, smoothstep(0.15, 0.75, pat.x)) : mix(cruz, pend, 0.45);
		dob = 1.0 - abs(dob * 2.0 - 1.0);              // crista fina e vale largo
		dob = dob * dob * 0.7 + 0.3 * n3(s * 9.0);
		alt += dob * (pp < 1.5 ? 0.016 : 0.011) * perto;
		c *= mix(1.0, 0.70 + 0.48 * dob, perto);
		c *= 1.0 + (n3(rp * vec3(420.0, 420.0, 420.0)) - 0.5) * 0.16 * (1.0 - smoothstep(0.0012, 0.003, px));
		if (pp > 1.5) {
			// brim: mais claro na coxa, costura do lado
			c *= 1.0 + 0.45 * perto * smoothstep(0.45, 0.8, n3(rp * vec3(8.0, 3.0, 8.0) + cu.x * 9.0));
		}
	} else if (pp < 0.5 || (pp > 4.5 && pp < 5.5)) {
		r = 0.52;
		if (perto > 0.0) {
			// rosto pintado pela posição: olhos, sobrancelha, boca, bochecha e barba por fazer
			float cara = step(0.0, rp.z) * step(abs(rp.y + 0.02), 0.13);
			float f = cara * smoothstep(0.039, 0.056, rp.z);
			float shape = rnd(cu.x * 77.0);
			vec2 e = vec2(abs(rp.x) - 0.0315, rp.y);
			e.y -= e.x * (0.14 * shape - 0.046);
			float phase = fract(TIME * (0.186 + 0.12 * cu.w) + cu.x * 4.77);
			float aber = (0.0036 + 0.0012 * shape) * mix(0.12, 1.0, smoothstep(0.005, 0.023, abs(phase - 0.5)));
			float aa = clamp(px * 0.39, 0.00018, 0.0035);
			// A órbita continua visível quando os olhos já são subpixel.
			vec2 orb = vec2(e.x / 0.022, (e.y - 0.004) / 0.012);
			c *= 1.0 - (0.23 + 0.09 * shape) * f * perto * exp(-dot(orb, orb));
			float nitido = 1.0 - smoothstep(0.0026, 0.0078, px);
			if (nitido * f > 0.0) {
				float arco = max(0.0, 1.0 - e.x * e.x * 5570.0);
				float lid = abs(e.y) - aber * arco;
				float ol = nitido * f * (1.0 - smoothstep(0.0115, 0.0145, abs(e.x)));
				float eye = (1.0 - smoothstep(-aa, aa, lid)) * ol;
				float ei = length(e - vec2(-0.0011, 0.0005));
				vec3 iris = mix(vec3(0.05, 0.025, 0.012), vec3(0.16, 0.20, 0.20), step(0.8, rnd(cu.w * 13.0)) * step(cu.z, 0.4));
				vec3 olho = mix(iris, cc * 0.15 + vec3(0.23, 0.215, 0.205), smoothstep(0.0054 - aa, 0.0054 + aa, ei));
				olho = mix(vec3(0.004), olho, smoothstep(0.0024 - aa, 0.0024 + aa, ei));
				olho *= 1.0 - 0.45 * smoothstep(-aber, aber, e.y);
				c *= 1.0 - 0.38 * ol * (1.0 - smoothstep(-aa, aa + 0.0013, lid));
				c = mix(c, olho, eye);
				r = mix(r, 0.26, eye);
			}
			// O arco afina na cauda e deixa o espaço entre as sobrancelhas livre.
			float tail = smoothstep(-0.018, 0.022, e.x);
			float height = 0.015 + 0.004 * shape + (0.004 + 0.002 * cu.w) * sin(3.32 * tail);
			float width = (0.0021 + 0.0014 * cu.w) * (1.0 - 0.72 * tail * tail);
			float sob = 1.0 - smoothstep(width - aa, width + aa, abs(e.y - height));
			sob *= smoothstep(-0.022, -0.015, e.x) * (1.0 - smoothstep(0.014, 0.024, e.x));
			c *= 1.0 - f * perto * sob * (0.58 - 0.18 * cu.w);
			c = mix(c, c * vec3(1.10, 0.86, 0.82), cara * perto * 0.5 * (1.0 - smoothstep(0.012, 0.030, length(vec2(abs(rp.x) - 0.040, rp.y + 0.040)))));
			float barba = cara * (1.0 - smoothstep(-0.055, -0.035, rp.y)) * step(0.45, rnd(cu.w * 29.0)) * step(0.002, COLOR.g);
			c *= 1.0 - 0.16 * barba * perto;
			c *= 0.93 + 0.14 * mix(0.5, n3(rp * 60.0 + cu.x), perto);
		}
	} else if (pp > 2.5 && pp < 3.5) {
		// cabelo em mechas
		if (perto > 0.0) {
			float m = n3(vec3(rp.x * 190.0, rp.y * 26.0, rp.z * 190.0) + cu.x * 9.0);
			c *= mix(1.0, 0.55 + 0.9 * m, perto);
			alt += m * 0.003 * perto;
		}
		r = 0.68;
	}
	if (alt > 0.0 && perto > 0.0) { NORMAL = relevo(NORMAL, VERTEX, alt); }
	float textile = step(0.5,pp) * (1.0-step(2.5,pp));
	c *= 1.0 - exposure_rain * (0.09 + 0.16 * textile);
	r = mix(r,min(r,0.33 + textile*0.16),exposure_rain);
	// roupa de rua de verdade é menos viva que a da paleta, e o vão entre as pessoas é escuro
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.84) * mix(0.60, 1.0, ao);
	// A atenuação da arquibancada é dada em luz linear. Em OpenGL
	// aplicar 0,27 direto no sRGB deixava a plateia quase apagada.
	float light_ratio = crowd_light * penumbra;
	if (OUTPUT_IS_SRGB) {
		light_ratio = 1.055 * pow(light_ratio, 1.0 / 2.4) - 0.055;
	}
	ALBEDO = c * max(0.0,light_ratio);
	ROUGHNESS = r;
	SPECULAR = 0.35 * crowd_light;
	AO = ao;
	AO_LIGHT_AFFECT = 0.72;
	if (pp < 0.5) { BACKLIGHT = vec3(0.10, 0.025, 0.012) * crowd_light; }
}
