shader_type spatial;
// Penteado em fitas (scripts/athlete/hair_cards.gd). CUSTOM0 = (sorteio da fita, da raiz à ponta 0..1, distância da pele 0..1,
// lugar na corrente que balança: parte inteira = da raiz (1) à ponta (4001), fração = entre as correntes; 0 = preso à cabeça).
// Cada fio reflete em dois brilhos: um claro na superfície e outro da cor do cabelo, mais perto da raiz (Kajiya e Marschner).
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 hair_col : source_color = vec3(0.05, 0.03, 0.02);
uniform vec3 root_col : source_color = vec3(0.05, 0.03, 0.02);
uniform vec4 accent : source_color = vec4(0.0); // mechas e pontas, alfa zero preserva a cor natural
uniform float alpha_cut = 0.40;
uniform float wet = 0.0;
global uniform float stadium_rain;
varying float water;
uniform float suor = 0.0;
uniform float crespo = 0.0;
// cabelo que balança (HairSim): para cada nó, três linhas do movimento a partir do repouso
uniform int mechas = 0;
uniform int nos = 6;
uniform vec4 mecha[54];
varying vec4 fio;
varying vec3 dir;
varying vec3 tinta;

float h1(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

void vertex() {
	fio = CUSTOM0;
	water = max(wet, stadium_rain * 0.24);
	if (mechas > 0 && CUSTOM0.w >= 1.0) {
		// cada fita responde um pouco diferente: as pontas se abrem em vez de andar como uma peça só
		float s = floor(CUSTOM0.w) - 1.0;
		s = clamp(s / 4000.0, 0.0, 1.0);
		// As pontas molhadas se agrupam. A fração muda mais nos fios
		// soltos que nas tranças. Raiz e elástico permanecem imóveis.
		float livre = (1.0 - max(water, suor * 0.6)) * smoothstep(0.0, 0.78, s);
		float flex = nos == 2 ? 0.24 : 0.095;
		s = clamp(s * (1.0 + livre * flex * (fio.x * 2.0 - 1.0)), 0.0, 1.0) * float(nos - 1);
		float c = min(fract(CUSTOM0.w) / 0.49, float(mechas - 1));
		int i = min(int(s), nos - 2);
		int k = min(int(c), max(mechas - 2, 0));
		float fs = s - float(i);
		float fc = mechas > 1 ? c - float(k) : 0.0;
		vec4 m[3] = {vec4(0.0), vec4(0.0), vec4(0.0)};
		for (int r = 0; r < 3; r++) {
			m[r] = mix(mecha[(k * nos + i) * 3 + r], mecha[(k * nos + i + 1) * 3 + r], fs);
			if (fc > 0.0) {
				m[r] = mix(m[r], mix(mecha[((k + 1) * nos + i) * 3 + r], mecha[((k + 1) * nos + i + 1) * 3 + r], fs), fc);
			}
		}
		vec4 q = vec4(VERTEX, 1.0);
		VERTEX = vec3(dot(m[0], q), dot(m[1], q), dot(m[2], q));
		NORMAL = normalize(vec3(dot(m[0].xyz, NORMAL), dot(m[1].xyz, NORMAL), dot(m[2].xyz, NORMAL)));
		TANGENT = normalize(vec3(dot(m[0].xyz, TANGENT), dot(m[1].xyz, TANGENT), dot(m[2].xyz, TANGENT)));
		BINORMAL = normalize(vec3(dot(m[0].xyz, BINORMAL), dot(m[1].xyz, BINORMAL), dot(m[2].xyz, BINORMAL)));
	}
}

void fragment() {
	vec4 t = texture(tex, UV);
	// Cada mecha seca no seu ritmo. O suor fica sobretudo nas raízes.
	float molha = max(water * (0.92 + 0.08 * fio.x), suor * mix(0.76, 0.22, fio.y));
	vec3 c = mix(root_col, hair_col, smoothstep(0.0, 0.32, fio.y));
	if (accent.a > 0.0) {
		// O mesmo grupo mantém a cor desde a raiz até a ponta. A tintura
		// varia em altura e densidade, sem cintilar durante a animação.
		float lock = h1(floor(fio.x * 317.0) + 0.5);
		float bundle = smoothstep(0.46, 0.96, lock);
		float bleach = smoothstep(0.78 - 0.64 * bundle, 1.0 - 0.47 * bundle, fio.y);
		float dye = bleach * (0.32 + 0.37 * bundle) * accent.a;
		// A fibra absorve parte da luz que chega ao pigmento interno.
		// Misturar na densidade óptica evita blocos claros em bases escuras.
		dye *= mix(0.64, 1.03, smoothstep(0.08, 0.64, t.r));
		vec3 base = max(c, vec3(0.005, 0.004, 0.003));
		c = exp2(mix(log2(base), log2(max(accent.rgb, vec3(0.006))), dye));
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// cor de cabelo de verdade: menos saturada, nunca preta de todo nem creme estourado
	c = mix(vec3(l), c, 0.89) * min(1.0, 0.215 / max(l, 0.001));
	c = max(c * 0.76, vec3(0.008, 0.006, 0.005));
	float along = UV.x * 700.0 + 0.45 * sin(fio.x * 91.0 + fio.y * 10.0);
	float perto = clamp(1.4 - fwidth(along), 0.0, 1.0);
	float risco = h1(floor(along) + floor(fio.x * 60.0));
	// Grupos de fios mais escuros atravessam cada mecha. Desaparecem
	// com a distância antes que a textura comece a cintilar.
	float fiber = along * 0.082 + fio.x * 10.5;
	float grain = sin(TAU * fiber) * (1.0 - smoothstep(0.2, 0.69, fwidth(fiber)));
	c *= 1.0 + 0.21 * grain;
	// de fita para fita o tom muda um pouco, e as pontas são mais claras que a raiz
	c *= mix(0.88, 1.14, fio.x) * mix(1.0, 0.72 + 0.56 * risco, perto) * mix(1.0, t.r / 0.351, 0.42);
	c = mix(c, c * vec3(1.35, 1.18, 1.0), smoothstep(0.45, 1.0, fio.y) * 0.45);
	// Reflexos de mechas vizinhas mantêm volume à distância.
	float ribbon = 0.5 + 0.5 * sin(82.0 * fio.x + 7.0 * fio.y);
	// A sombra acompanha a curvatura do feixe e não o retângulo da fita.
	float arc = 2.0 * fract(UV.x * 8.0) - 1.0;
	float curvature = arc * (1.0 - smoothstep(0.15, 0.68, fwidth(arc)));
	c *= 1.0 - 0.20 * curvature * curvature;
	c *= mix(0.85, 1.18, ribbon) * mix(1.0, 0.43 + 0.09 * ribbon, molha);
	tinta = c;
	// entre as camadas o cabelo faz sombra nele mesmo
	float fundo = mix(0.45, 1.0, smoothstep(0.0, 0.45, fio.z)) * mix(0.62, 1.0, smoothstep(0.0, 0.25, fio.y));
	ALBEDO = c * mix(0.55, 1.0, fundo);
	// Pontas e raízes não terminam em linha reta. A fita muda de
	// espessura acompanhando os fios e se dissolve na linha do cabelo.
	float inner = smoothstep(0.0, 0.095, fio.y) * (1.0 - smoothstep(0.78, 1.0, fio.y));
	float edge = smoothstep(0.54, 0.98, abs(curvature));
	float wisps = 0.46 + 0.31 * fio.x + 0.22 * mix(0.5, risco, perto) + 0.14 * grain;
	ALPHA = t.a * mix(wisps, 1.0, inner) * (1.0 - edge * (0.60 - 0.16 * grain));
	// A tensão superficial agrega as fibras antes da ponta. A raiz e
	// a cobertura nos planos abertos preservam a silhueta.
	float bunch = (0.41 + 0.42 * grain + 0.17 * ribbon) * smoothstep(0.42, 1.0, fio.y);
	ALPHA *= 1.0 - molha * 0.38 * bunch * edge;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = normalize(NORMAL - 1.1 * dot(NORMAL, VIEW) * VIEW);
	}
	NORMAL = normalize(NORMAL + BINORMAL * (curvature * 0.21 + grain * 0.067));
	dir = normalize(TANGENT + NORMAL * ((risco - 0.5) * 0.22 * perto + (fio.x - 0.5) * 0.10 + 0.045 * grain));
	ROUGHNESS = mix(0.62, 0.39 + 0.11 * ribbon, molha);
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
	float sheen = max(water, suor * 0.58);
	float k = mix(86.0 - 18.0 * crespo, 183.0, sheen);
	float s1 = pow(sqrt(max(1.0 - a * a, 0.0)), k) * (0.038 + 0.076 * sheen) * (1.0 - 0.49 * crespo);
	float s2 = pow(sqrt(max(1.0 - b * b, 0.0)), 24.0);
	SPECULAR_LIGHT += (vec3(s1) + (tinta * 0.82 + 0.006) * s2 * 0.64) * vis * LIGHT_COLOR / PI;
	// contraluz: as pontas acendem com o sol por trás
	SPECULAR_LIGHT += tinta * pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 5.0) * 0.8 * ATTENUATION * LIGHT_COLOR / PI;
}
