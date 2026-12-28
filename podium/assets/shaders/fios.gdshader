shader_type spatial;
// Penteado em fitas (scripts/athlete/hair_cards.gd). CUSTOM0 = (sorteio da fita, da raiz à ponta 0..1, distância da pele 0..1,
// lugar na corrente que balança: parte inteira = da raiz (1) à ponta (4001), fração = entre as correntes; 0 = preso à cabeça).
// Cada fio reflete em dois brilhos: um claro na superfície e outro da cor do cabelo, mais perto da raiz (Kajiya e Marschner).
render_mode blend_mix, depth_draw_opaque, cull_disabled, alpha_to_coverage;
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
uniform float curl = 0.0;
uniform vec2 fiber_tone = vec2(0.0);
uniform float nasce = 0.095;       // parte do fio em que ele sai da pele: pouco no cabelo comprido e preso, senão a testa fica careca
// cabelo que balança (HairSim): para cada nó, três linhas do movimento a partir do repouso
uniform int mechas = 0;
uniform int nos = 6;
uniform vec4 mecha[54];
varying vec4 fio;
varying float beira;               // de um lado ao outro da fita, -1 a 1 (os vértices vêm em pares)
varying vec3 dir;
varying vec3 tinta;
varying float fiber_variance;
varying float gloss;                // cada fio devolve uma quantidade diferente de luz

float h1(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

void vertex() {
	fio = CUSTOM0;
	beira = float(VERTEX_ID & 1) * 2.0 - 1.0;
	water = max(wet, stadium_rain * 0.24);
	if (mechas > 0 && CUSTOM0.w >= 1.0) {
		// cada fita responde um pouco diferente: as pontas se abrem em vez de andar como uma peça só
		float s = floor(CUSTOM0.w) - 1.0;
		s = clamp(s / 4000.0, 0.0, 1.0);
		// As pontas molhadas se agrupam. A fração muda mais nos fios
		// soltos que nas tranças. Raiz e elástico permanecem imóveis.
		float livre = (1.0 - max(water, suor * 0.6)) * smoothstep(0.0, 0.78, s);
		float flex = nos == 2 ? 0.24 : (nos == 6 ? 0.025 : 0.095);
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
	// Dentro de um cacho, a fibra também dá uma volta curta em
	// torno do eixo. O recuo impede amostrar o cartão vizinho no atlas.
	vec2 uv = UV;
	float lock_turn = 26.0 * fio.y + 11.0 * fio.x;
	uv.x += 0.0046 * curl * sin(lock_turn) * (1.0 - abs(fract(UV.x * 8.0) - 0.5) * 2.0);
	vec4 t = texture(tex, uv);
	// Cada mecha seca no seu ritmo. O suor fica sobretudo nas raízes.
	float molha = max(water * (0.92 + 0.08 * fio.x), suor * mix(0.76, 0.22, fio.y));
	vec3 c = mix(root_col, hair_col, smoothstep(0.08, 0.57, fio.y));
	// Fibras de larguras diferentes se agrupam em mechas. A curva
	// muda ao longo do fio e há menos separação na raiz molhada.
	float sweep = 0.18 * sin(fio.y * 7.2 + 31.6 * fio.x) + 0.039 * sin(fio.y * 24.0 + fio.x);
	float strand = 193.0 * uv.x + sweep + 0.06 * sin(71.0 * uv.x + fio.x * 29.0);
	float sharp = 1.0 - smoothstep(0.19,0.68, fwidth(strand));
	float bundle_f = (strand + 3.7 * fio.x) * 0.27;
	float tx = smoothstep(0.1,0.83,fract(bundle_f));
	float tuft = mix(h1(floor(bundle_f)), h1(floor(bundle_f) + 1.0), tx);
	tuft = mix(0.5, tuft, 1.0 - smoothstep(0.28,0.95,fwidth(bundle_f)));
	float shade = sharp * (0.5 - abs(fract(strand) - 0.5) * 2.0);
	c *= mix(0.74,1.21,tuft) * (1.0 + shade * 0.50);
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
	// A faixa escura junto à raiz varia por feixe. Os reflexos
	// estreitos acompanham o penteado quando a cabeça se move.
	float bundle = sin(31.0 * fio.x + 3.25 * fio.y + 1.3 * tuft);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// cor de cabelo de verdade: menos saturada, nunca preta de todo nem creme estourado
	c = mix(vec3(l), c, 0.74) * min(1.0, 0.174 / max(l, 0.001));
	c = max(c * 0.76, vec3(0.007, 0.0052, 0.0042)) * (1.0 + 0.19 * bundle);
	float along = uv.x * 700.0 + 0.45 * sin(fio.x * 91.0 + fio.y * 10.0);
	float perto = 1.0 - smoothstep(0.26, 0.92, fwidth(along));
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
	float arc = beira;
	float curvature = arc * (1.0 - smoothstep(0.15, 0.68, fwidth(arc)));
	c *= 1.0 - 0.20 * curvature * curvature;
	// A eumelanina escurece a base. As fibras de cobre variam em
	// pigmentação no mesmo feixe, com reflexos finos junto às pontas.
	float copper = smoothstep(0.11,0.35,hair_col.r - hair_col.g) * (1.0 - smoothstep(0.20,0.46,hair_col.b));
	float root = 1.0 - smoothstep(0.20,0.83,fio.y);
	c *= mix(vec3(1.0), vec3(0.72,0.59,0.48) * (1.0 - 0.23 * root + 0.19 * (fio.x - 0.5)), copper);
	// O feixe clareia em direção à superfície. Na parte interna a
	// absorção natural é maior, sobretudo nos cabelos claros.
	float shell = smoothstep(0.055, 0.71, fio.z);
	float depth = max(0.0, 1.0 - 0.56 * shell - 0.44 * smoothstep(0.06, 0.70, fio.y));
	float flaxen = smoothstep(0.052, 0.26, l);
	c *= mix(1.0, 0.66 - 0.32 * flaxen, depth);
	// Cada grupo possui um perfil curvo. Retira os sulcos menores
	// que um pixel sem eliminar o volume do cartão inteiro.
	float fan = arc * 2.22 + sweep + fio.x;
	float channel = sin(TAU * fan) * (1.0 - smoothstep(0.29, 0.81, fwidth(fan)));
	c *= 1.0 + (0.20 - 0.07 * flaxen) * channel;
	c *= mix(0.85, 1.18, ribbon) * mix(1.0, 0.43 + 0.09 * ribbon, molha);
	// cabelo crespo prende a luz entre os cachos: escuro por dentro, sem o tom de poeira nas pontas
	c *= mix(1.0, mix(0.52, 0.85, smoothstep(0.03, 0.14, l)), crespo);
	// Luz e pigmento presos ao fio. À distância, o tom médio substitui
	// as mechas muito finas para que não cintilem durante o movimento.
	float gray = mix(fiber_tone.y, 1.0 - step(fiber_tone.y, risco), perto);
	c *= vec3(1.0) + vec3(0.14, 0.02, -0.10) * (ribbon - 0.5) * fiber_tone.x;
	c = mix(c, max(c, vec3(0.29, 0.27, 0.25)), gray * (0.28 + 0.36 * fio.y));
	tinta = c;
	// entre as camadas o cabelo faz sombra nele mesmo
	float fundo = mix(0.45, 1.0, smoothstep(0.0, 0.45, fio.z)) * mix(0.62, 1.0, smoothstep(0.0, 0.25, fio.y));
	ALBEDO = c * mix(0.55, 1.0, fundo);
	// Pontas e raízes não terminam em linha reta. A fita muda de
	// espessura acompanhando os fios e se dissolve na linha do cabelo.
	float inner = smoothstep(0.0, nasce + 0.27 * curl, fio.y) * (1.0 - smoothstep(0.78, 1.0, fio.y));
	// As bordas não são paralelas. Cada grupo se afasta da linha
	// central e volta a afinar no último terço do comprimento.
	float lock_edge = curvature + (0.065 * channel + 0.10 * (tuft - 0.5)) * shell;
	float edge = smoothstep(0.37, 0.99, abs(lock_edge));
	float ends = smoothstep(0.42, 0.94, fio.y) * shell;
	float gap = smoothstep(0.18, 0.95, -channel) * (1.0 - 0.58 * curl);
	float wisps = 0.46 + 0.31 * fio.x + 0.22 * mix(0.5, risco, perto) + 0.14 * grain;
	ALPHA = t.a * mix(wisps, 1.0, inner) * (1.0 - edge * (0.78 - 0.12 * grain));
	ALPHA *= 1.0 - (0.63 - 0.21 * curl) * max(0.0, -channel) * (0.45 + 0.55 * edge);
	ALPHA *= 1.0 - 0.62 * gap * ends;
	// Cada fio tem o seu comprimento, e os da beira são mais curtos: a mecha termina desfiada, não como uma folha.
	float um = uv.x * 340.0 + 0.5 * sweep;
	float dele = h1(floor(um) + floor(fio.x * 83.0));
	float ate = mix(0.60, 1.03, dele) - 0.26 * arc * arc * (1.0 - 0.6 * curl);
	float longe = smoothstep(0.28, 0.95, fwidth(um));
	// A raiz também: fio a fio, em pontos diferentes da pele, sem a borda reta da fita.
	float sai = nasce * mix(0.1, 2.6, h1(dele * 91.7 + 3.1)) * (0.45 + 0.85 * arc * arc);
	// O pixel pode conter dezenas de raízes. A posição média é estável
	// no tempo e elimina o cintilar do sorteio de comprimentos.
	sai = mix(sai, nasce * (0.61 + 1.15 * arc * arc), longe);
	float aa = min(0.18, 0.5 * fwidth(fio.y));
	ALPHA *= mix(smoothstep(sai - 0.12 * nasce - aa, sai + 0.25 * nasce + aa, fio.y), 1.0, max(curl, 0.6 * longe));
	ate = mix(ate, 0.83 - 0.22 * arc * arc, longe);
	ate += shell * (0.11 * (tuft - 0.5) - 0.069 * gap);
	ALPHA *= 1.0 - (1.0 - 0.75 * curl) * smoothstep(ate - 0.05 - 0.13 * longe - aa, ate + 0.03 + 0.10 * longe + aa, fio.y);
	// A tensão superficial agrega as fibras antes da ponta. A raiz e
	// a cobertura nos planos abertos preservam a silhueta.
	float bunch = (0.41 + 0.42 * grain + 0.17 * ribbon) * smoothstep(0.42, 1.0, fio.y);
	ALPHA *= 1.0 - molha * 0.38 * bunch * edge;
	float split = 0.15 + 0.43 * edge + 0.52 * smoothstep(0.61, 1.0, fio.y);
	ALPHA *= 1.0 - split * (0.87 * max(0.0, -shade) + 0.26 * (1.0 - tuft));
	// Sob a camada de anéis, os fios fecham as frestas da raiz.
	ALPHA *= 1.0 + curl * (0.10 + 0.17 * (1.0 - smoothstep(0.19, 0.53, fio.z)));
	// COLOR.a acompanha a implantação calculada para a pessoa.
	float start = COLOR.a + 0.056 * grain + 0.125 * (fio.x - 0.5);
	ALPHA *= smoothstep(0.10, 0.88, start) * (1.0 - (1.0 - COLOR.a) * (1.0 - tuft) * 0.74);
	// A borda do fio cobre parte do pixel (MSAA), em vez de terminar em quadradinhos. O meio da transição fica em alpha_cut.
	ALPHA_SCISSOR_THRESHOLD = max(alpha_cut - 0.25, 0.02);
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = uv * vec2(textureSize(tex, 0));
	// O Forward+ já vira a normal do verso. A normal do cabelo é
	// radial, independente da ordem dos triângulos da fita.
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	NORMAL = normalize(NORMAL + BINORMAL * (curvature * 0.22 + channel * 0.13 + grain * 0.078 + 0.19 * shade + 0.10 * (tuft - 0.5) + 0.053 * bundle));
	dir = normalize(TANGENT + 0.27 * curl * BINORMAL * sin(lock_turn) + NORMAL * ((risco - 0.5) * 0.22 * perto + (fio.x - 0.5) * 0.10 + 0.045 * grain + 0.16 * shade + 0.12 * (tuft - 0.5)));
	// A direção varia dentro de um pixel, sobretudo em cachos e pontas finas.
	// Integre o brilho da fibra antes que a mecha vire uma série de pontos.
	vec3 du = dFdx(dir);
	vec3 dv = dFdy(dir);
	fiber_variance = min(0.032, (dot(du, du) + dot(dv, dv)) / 12.0);
	// O reflexo se parte fio a fio. Sem isso cada fita acendia inteira, como uma placa de plástico.
	float fine = uv.x * 1500.0 + 0.9 * sin(fio.x * 57.0 + fio.y * 13.0);
	float seen = 1.0 - smoothstep(0.30, 0.92, fwidth(fine));
	gloss = mix(1.0, mix(0.10, 1.95, h1(floor(along) * 1.7 + floor(fio.x * 90.0))), perto) * mix(1.0, mix(0.45, 1.55, h1(floor(fine) + 5.0)), seen);
	gloss *= mix(0.55, 1.0, shell) * (1.0 - 0.45 * max(0.0, -channel));
	gloss *= (0.90 + 0.15 * tuft) * (1.0 - 0.32 * edge * shell);
	ROUGHNESS = mix(0.62, 0.39 + 0.11 * ribbon, molha) + 0.9 * fiber_variance;
	SPECULAR = 0.05;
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
	float sheen = max(water, suor * 0.34);
	// fio escuro reflete a mesma faixa de luz, só que estreita: um brilho largo o deixava grisalho
	float claro = smoothstep(0.015, 0.16, dot(tinta, vec3(0.3, 0.59, 0.11)));
	float k = mix(mix(210.0, 96.0, claro) - 18.0 * crespo, 230.0, sheen);
	// A faixa especular alarga e perde pico na mesma proporção.
	float energy = inversesqrt(1.0 + k * fiber_variance);
	float s1 = pow(max(1.0 - a * a, 0.0), 0.5 * k * energy * energy) * energy * (mix(0.036, 0.043, claro) + 0.018 * sheen) * (1.0 - 0.49 * crespo);
	float s2 = pow(max(1.0 - b * b, 0.0), 12.0);
	s1 *= gloss;
	SPECULAR_LIGHT += (vec3(s1) + (tinta * 0.62 + 0.0015) * s2 * 0.48) * vis * LIGHT_COLOR / PI;
	// contraluz: as pontas acendem com o sol por trás
	// O pigmento absorve mais azul do que vermelho. Na contraluz
	// o contorno das pontas transmite mais luz que a raiz compacta.
	float halo = smoothstep(0.08, 0.89, fio.y) * smoothstep(0.09, 0.57, fio.z);
	float back = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 5.0);
	vec3 transmitted = sqrt(max(tinta, vec3(0.0))) * vec3(0.40, 0.28, 0.22);
	SPECULAR_LIGHT += mix(tinta * 0.50, transmitted, halo) * back * (1.0 - 0.43 * sheen) * ATTENUATION * LIGHT_COLOR / PI;
}
