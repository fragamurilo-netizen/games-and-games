shader_type spatial;
render_mode cull_disabled;
// Público de verdade: a pose de cada vértice vem da textura (posição e normal por pose).
// Poses: 0 sentado, 1 inclinado, 2 palma fechada, 3 palma aberta, 4 braços para cima, 5 punhos, 6 de pé, 7 de pé aplaudindo.
// INSTANCE_CUSTOM = (fase, energia, tom de pele, cabelo e roupa). COLOR = (parte / 10, luz, altura, lado)
// Energia negativa: de pé na beira da estrada. Módulo 1: equipe de apoio (não torce). 2: segurança de colete. 3: voluntário.
// Parte da torcida veste as cores dos países da prova (time_cor: duas cores por país), em blocos de arquibancada;
// alguns assistem de pé, e na comemoração a ola atravessa as fileiras.
global uniform float crowd_hype;
global uniform float crowd_light;
uniform sampler2D poses : filter_nearest, repeat_disable;
uniform vec3 pal[12] : source_color;
uniform vec3 time_cor[8] : source_color;
uniform int times = 0;
uniform float torcida = 0.55;
varying flat vec3 sa;
varying flat vec3 sb;
varying flat float role;
varying flat vec4 cu;
varying vec3 cc;
varying float ao;
varying vec2 pat;
varying flat float part;
float rnd(float x) { return fract(sin(x * 127.1) * 43758.5453); }
vec3 grab(int v, int p, int n) { return texelFetch(poses, ivec2(v, p * 2 + n), 0).xyz; }
void vertex() {
	int v = int(UV.x + 0.5);
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float en0 = abs(INSTANCE_CUSTOM.y);
	float en = min(en0, 1.0);
	role = en0 > 2.5 ? 3.0 : (en0 > 1.5 ? 2.0 : 0.0);
	vec3 orig = MODEL_MATRIX[3].xyz;
	bool fanatic = en < 0.98;
	bool foot = INSTANCE_CUSTOM.y < 0.0; // de pé na beira da estrada
	float tm = TIME;
	float cyc = 0.5 + 0.5 * sin(tm * 0.13 + ph * 3.0);
	float clap = smoothstep(0.0, 0.18, crowd_hype * 1.15 - 0.12 - en * 0.55);
	float up = smoothstep(0.0, 0.16, crowd_hype * 1.2 - 0.42 - en * 0.75);
	// ola: quando a festa é grande, uma onda de gente levantando corre pela arquibancada
	float ola = smoothstep(0.55, 0.95, sin(dot(orig.xz, vec2(0.11, 0.07)) - tm * 2.3)) * smoothstep(0.5, 0.72, crowd_hype);
	if (fanatic) { up = max(up, ola); }
	float w1 = smoothstep(0.62, 0.72, cyc) * (1.0 - clap);
	float beat = 0.5 + 0.5 * sin(tm * (13.0 + 4.0 * en) + ph);
	float fist = 0.5 + 0.5 * sin(tm * (6.0 + 3.0 * en) + ph * 2.0);
	vec3 a = mix(grab(v, 0, 0), grab(v, 1, 0), w1);
	vec3 na = mix(grab(v, 0, 1), grab(v, 1, 1), w1);
	vec3 p = mix(a, mix(grab(v, 2, 0), grab(v, 3, 0), beat), clap);
	vec3 nn = mix(na, mix(grab(v, 2, 1), grab(v, 3, 1), beat), clap);
	// um em cada dez assiste de pé
	if (!foot && fanatic && rnd(INSTANCE_CUSTOM.x * 31.7 + INSTANCE_CUSTOM.w * 7.9) > 0.90) { foot = true; }
	if (foot) {
		p = mix(grab(v, 6, 0), grab(v, 7, 0), clap * (0.72 + 0.28 * beat));
		nn = mix(grab(v, 6, 1), grab(v, 7, 1), clap);
	}
	p = mix(p, mix(grab(v, 4, 0), grab(v, 5, 0), fist), up);
	nn = mix(nn, mix(grab(v, 4, 1), grab(v, 5, 1), fist), up);
	float h = clamp(p.y, 0.0, 1.6);
	p.y += up * abs(sin(tm * (5.0 + 2.0 * en) + ph)) * 0.15 * step(0.4, fract(en * 7.3));
	p.x += (sin(tm * (0.7 + en) + ph) * 0.022 + up * sin(tm * 2.6 + ph) * 0.04) * h;
	p.z += sin(tm * (0.5 + en) + ph * 1.7) * 0.012 * h;
	VERTEX = p;
	NORMAL = normalize(nn);
	cu = INSTANCE_CUSTOM;
	part = floor(COLOR.r * 10.0 + 0.5);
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
	sa = pal[int(rnd(cu.x * 7.13 + cu.w * 3.7) * 11.99)];
	sb = pal[int(rnd(cu.x * 3.31 + cu.y * 9.7) * 11.99)];
	if (times > 0 && fanatic && rnd(cu.x * 5.5 + cu.w * 2.1) < torcida) {
		float blk = rnd(dot(floor(orig.xz / 9.0), vec2(1.37, 5.11)));
		int t = int(fract(blk + rnd(cu.w * 3.3) * 0.3) * float(times + 1));
		if (t >= times) { t = 0; }
		sa = time_cor[t * 2];
		sb = time_cor[t * 2 + 1];
		if (part > 5.5) { cc = sb * COLOR.g; }
	}
	if (role > 1.5) {
		sa = role > 2.5 ? vec3(0.03, 0.52, 0.47) : vec3(0.80, 0.86, 0.04);
		if (part > 1.5 && part < 2.5) { cc = (role > 2.5 ? vec3(0.50, 0.44, 0.33) : vec3(0.02, 0.025, 0.04)) * COLOR.g; }
		if (part > 5.5) { cc = sa * COLOR.g; }
	}
	cc *= COLOR.g;
	ao = mix(0.35, 1.0, smoothstep(-0.25, 0.75, p.y));
}
void fragment() {
	vec3 c = cc;
	if (part > 0.5 && part < 1.5) {
		// camisa: lisa, listrada, com faixa no peito ou de duas cores
		vec3 a = sa;
		vec3 b = sb;
		float k = rnd(cu.x * 23.0 + cu.y * 4.0);
		c = a;
		float w = fwidth(pat.x) * 6.0;
		if (k > 0.86) { c = mix(a, b, smoothstep(0.25 - w, 0.25 + w, abs(fract(pat.x * 6.0) - 0.5))); }
		else if (k > 0.74) { c = mix(a, b, step(abs(pat.x - 0.66), 0.09)); }
		else if (k > 0.64) { c = mix(b, a, step(pat.x, 0.72)); }
		else if (k > 0.54) { c = mix(a, vec3(0.8), step(length(vec2((pat.x - 0.68) * 0.5, pat.y * 0.20)), 0.055)); }
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.82) * 0.85;
		if (role > 2.5) { c = a; }
		else if (role > 1.5) {
			// colete refletivo sobre roupa escura: mangas escuras e duas faixas prateadas
			c = pat.y > 0.95 ? vec3(0.02, 0.025, 0.04) : a;
			c = mix(c, vec3(0.78), step(pat.y, 0.95) * max(step(abs(pat.x - 0.30), 0.035), step(abs(pat.x - 0.47), 0.035)));
		}
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = c * crowd_light;
	ROUGHNESS = part < 0.5 ? 0.55 : 0.9;
	SPECULAR = 0.3 * crowd_light;
	AO = ao;
	AO_LIGHT_AFFECT = 0.55;
}
