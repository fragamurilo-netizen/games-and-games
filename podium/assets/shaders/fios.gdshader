shader_type spatial;
// Penteado em fitas (scripts/athlete/hair_cards.gd). CUSTOM0 = (sorteio da fita, da raiz à ponta 0..1, distância da pele 0..1, altura).
// Cada fio reflete em dois brilhos: um claro na superfície e outro da cor do cabelo, mais perto da raiz (Kajiya e Marschner).
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.40;
uniform float wet = 0.0;
uniform float suor = 0.0;
uniform float crespo = 0.0;
varying vec4 fio;
varying vec3 dir;
varying vec3 tinta;

float h1(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

// Física (HairMotion). fio.w: 0 preso à cabeça; 0..1 solto, desloca com a corrente; 2..3 rabo ou trança, dobra com ela.
const int NOS = 7;
uniform float solta = 0.0;
uniform float agito = 0.0;               // vento sentido pelo cabelo, 0..1
uniform vec3 no_p[NOS];                  // onde cada nó está
uniform vec3 no_r[NOS];                  // onde estaria sem física
uniform vec4 no_q[NOS];                  // quanto girou

vec3 gira(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

void vertex() {
	fio = CUSTOM0;
	if (solta > 0.5 && fio.w > 0.0) {
		bool rabo = fio.w > 1.5;
		float s = clamp(rabo ? fio.w - 2.0 : fio.w, 0.0, 1.0) * float(NOS - 1);
		int i = min(int(s), NOS - 2);
		float f = s - float(i);
		if (rabo) {
			vec3 a = no_p[i] + gira(no_q[i], VERTEX - no_r[i]);
			vec3 b = no_p[i + 1] + gira(no_q[i + 1], VERTEX - no_r[i + 1]);
			vec4 q = normalize(mix(no_q[i], no_q[i + 1], f));
			VERTEX = mix(a, b, f);
			NORMAL = gira(q, NORMAL);
			TANGENT = gira(q, TANGENT);
		} else {
			VERTEX += mix(no_p[i] - no_r[i], no_p[i + 1] - no_r[i + 1], f);
		}
		// cada mecha treme por conta própria com o ar
		float p = s / float(NOS - 1);
		VERTEX += vec3(sin(TIME * 13.0 + fio.x * 41.0 + p * 5.0), 0.5 * sin(TIME * 17.0 + fio.x * 67.0 + p * 6.0), cos(TIME * 11.0 + fio.x * 53.0 + p * 4.0)) * (0.011 * agito * p * p);
	}
}

void fragment() {
	vec4 t = texture(tex, UV);
	float molha = max(wet, suor * 0.7);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// cor de cabelo de verdade: menos saturada, nunca preta de todo nem creme estourado
	c = mix(vec3(l), c, 0.62) * min(1.0, 0.30 / max(l, 0.001));
	c = max(c, vec3(0.016, 0.012, 0.010));
	float perto = clamp(1.4 - fwidth(UV.x) * 700.0, 0.0, 1.0);
	float risco = h1(floor(UV.x * 700.0) + floor(fio.x * 60.0));
	// de fita para fita o tom muda um pouco, e as pontas são mais claras que a raiz
	c *= mix(0.88, 1.14, fio.x) * mix(1.0, 0.72 + 0.56 * risco, perto) * mix(1.0, t.r / 0.351, 0.55);
	c = mix(c, c * vec3(1.35, 1.18, 1.0), smoothstep(0.45, 1.0, fio.y) * 0.45);
	c *= mix(1.0, 0.50, molha);
	tinta = c;
	// entre as camadas o cabelo faz sombra nele mesmo
	float fundo = mix(0.45, 1.0, smoothstep(0.0, 0.45, fio.z)) * mix(0.62, 1.0, smoothstep(0.0, 0.25, fio.y));
	ALBEDO = c * mix(0.55, 1.0, fundo);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = normalize(NORMAL - 1.1 * dot(NORMAL, VIEW) * VIEW);
	}
	dir = normalize(TANGENT + NORMAL * ((risco - 0.5) * 0.22 * perto + (fio.x - 0.5) * 0.10));
	ROUGHNESS = mix(0.62, 0.40, molha);
	SPECULAR = 0.12;
	AO = fundo;
	AO_LIGHT_AFFECT = 0.55;
}

void light() {
	vec3 T = normalize(dir);
	float nl = dot(NORMAL, LIGHT);
	float tl = dot(T, LIGHT);
	// a luz contorna o fio: a sombra é mais macia que numa parede
	float dif = clamp((nl + 0.35) / 1.35, 0.0, 1.0) * mix(1.0, sqrt(max(1.0 - tl * tl, 0.0)), 0.6);
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float vis = smoothstep(-0.25, 0.35, nl) * ATTENUATION;
	float a = dot(normalize(T + NORMAL * 0.10), h);
	float b = dot(normalize(T - NORMAL * 0.16), h);
	float k = mix(90.0, 180.0, max(wet, suor));
	float s1 = pow(sqrt(max(1.0 - a * a, 0.0)), k) * (0.035 + 0.10 * wet) * (1.0 - 0.6 * crespo);
	float s2 = pow(sqrt(max(1.0 - b * b, 0.0)), 24.0);
	SPECULAR_LIGHT += (vec3(s1) + (tinta * 0.9 + 0.004) * s2 * 0.75) * vis * LIGHT_COLOR / PI;
	// contraluz: as pontas acendem com o sol por trás
	SPECULAR_LIGHT += tinta * pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 5.0) * 0.8 * ATTENUATION * LIGHT_COLOR / PI;
}
