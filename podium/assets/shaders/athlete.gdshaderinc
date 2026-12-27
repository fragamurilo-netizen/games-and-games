// Atletas: corpo e uniforme pintados por pixel a partir da posição de repouso, com relevo de músculo e tecido.
// CUSTOM0 = (x em larguras de ombro, z em metros, "é braço" 0..1, máscara da cabeça)
// CUSTOM1 = (ao longo do braço 0 ombro..1 punho, ao longo da perna 0 quadril..1 tornozelo,
//            altura no tronco 0 virilha..1 base do pescoço, mão/pé: >0.5 mão, <-0.5 pé)
// COLOR   = (lábios, unhas, couro cabeludo, barba)

uniform vec3 skin_col : source_color = vec3(0.7, 0.45, 0.32);
uniform vec3 hair_col : source_color = vec3(0.05, 0.03, 0.02);
uniform float scalp = 0.0;       // 0 careca, 1 raiz fechada
uniform float beard = 0.0;
uniform vec3 lip_col : source_color = vec3(0.55, 0.28, 0.25);
uniform float wet = 0.0;         // suor e água
uniform float limbs_m = 0.8;     // comprimento da perna em metros
uniform float torso_m = 0.55;    // virilha ao pescoço
uniform float arm_m = 0.55;

// peça de cima
uniform float top_on = 1.0;
uniform float top_sleeve = 0.3;  // <0 sem manga; 1 até o punho
uniform float top_hem = -0.2;    // altura da barra no tronco
uniform float top_cut = 0.0;     // peça única cavada (maiô, collant)
uniform vec4 top_neck = vec4(0.03, 0.0, 0.42, 0.62); // fundo na frente, V (0/1), meia largura da gola, alça da cava
uniform vec3 top_col : source_color = vec3(0.1, 0.4, 0.8);
uniform vec3 top_col2 : source_color = vec3(1.0);
uniform vec3 top_col3 : source_color = vec3(1.0);
uniform int top_pattern = 0;
// peça de baixo
uniform float bot_on = 1.0;
uniform float bot_waist = 0.42;
uniform float bot_leg = 0.3;     // 0 sunga .. 1 calça
uniform float bot_cut = 0.0;     // cava da perna (sunga e maiô)
uniform vec3 bot_col : source_color = vec3(0.1, 0.2, 0.5);
uniform vec3 bot_col2 : source_color = vec3(1.0);
uniform int bot_pattern = 0;
uniform float skirt_hem = -0.25;  // barra da saia, na altura do tronco
uniform vec3 trim_col : source_color = vec3(1.0);
uniform float trim_w = 0.012;
uniform float belt = 0.0;        // faixa de luta
uniform float joelheira = 0.0;   // joelheira acolchoada (vôlei, handebol): espessura, 1 = de quadra
uniform vec3 belt_col : source_color = vec3(0.05);
// meia, luva, touca
uniform float sock = 0.0;        // altura da meia (0..1 do tornozelo para cima)
uniform vec3 sock_col : source_color = vec3(1.0);
uniform float glove = 0.0;
uniform vec3 glove_col : source_color = vec3(1.0);
uniform float cap = 0.0;
uniform vec3 cap_col : source_color = vec3(1.0);
uniform float cloth_gloss = 0.3;
// texto: país (3 letras) e número; atlas 8 x 5 (A-Z, 0-9)
uniform sampler2D glyphs : filter_linear_mipmap, repeat_disable;
uniform ivec4 code = ivec4(-1);  // três letras e onde (1 peito, 2 costas, 3 os dois)
uniform ivec4 number = ivec4(-1);// dois dígitos, -, onde
uniform vec3 text_col : source_color = vec3(1.0);
uniform float bib = 0.0;         // papel de número (atletismo, triatlo)

varying vec4 c0;
varying vec4 c1;
varying vec2 suv;
varying float cav;               // curvatura da pele: + sulco, - saliência

float glyph(int g, vec2 p) {
	// p em 0..1 dentro da letra
	if (g < 0 || p.x < 0.0 || p.y < 0.0 || p.x > 1.0 || p.y > 1.0) {
		return 0.0;
	}
	vec2 cell = vec2(float(g % 8), float(g / 8));
	return textureLod(glyphs, (cell + vec2(p.x, 1.0 - p.y)) / vec2(8.0, 5.0), 0.0).r;
}

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// distância com sinal (m) até a borda da peça de cima; positivo = coberto
float cover_top() {
	if (top_on < 0.5 || c0.w > 0.5) {
		return -1.0;
	}
	float ax = abs(c0.x);
	float t = c1.z;
	float front = smoothstep(-0.03, 0.03, c0.y);
	// gola: elipse na frente e atrás
	float w = top_neck.z;
	float k = clamp(ax / w, 0.0, 1.0);
	float shape = mix(1.0 - k * k, 1.0 - k, top_neck.y);
	float depth = mix(0.25 * min(top_neck.x, 0.08), top_neck.x, front);
	// A gola sobe da frente até encostar no lado do pescoço. No quimono a lapela tem o traçado próprio (kit_combat).
	bool lapela = top_neck.y > 0.999;
	float topo = lapela ? 0.985 : 1.040;
	float edge = topo - (depth + topo - 0.985) * shape;
	float d = (edge - t) * torso_m;
	// Da gola para o ombro a borda é uma curva só, medida em metros: o debrum mantém a largura até a lateral do pescoço.
	float ombro = (ax - w) * 0.19;
	float junta = max(0.022 - abs(d - ombro), 0.0) / 0.022;
	d = max(d, ombro) + junta * junta * 0.0055;
	// do lado do pescoço a gola termina na altura do ombro, sem subir em ponta
	d = min(d, ((lapela ? 0.988 : 1.030) + 0.16 * smoothstep(w, w * 1.75, ax) - t) * torso_m);
	float hem = (t - top_hem) * torso_m;
	float arm = c0.z;
	if (top_sleeve < 0.0) {
		// Uma cava contínua até a axila. O debrum não atravessa o
		// deltoide quando o braço sobe acima da linha dos ombros.
		float limit = mix(1.18, top_neck.w, smoothstep(0.622, 0.842, t));
		float armhole = (limit - ax - arm * 0.16) * 0.19;
		float side = (0.50 - arm) * 0.105;
		float join = max(0.0, 1.0 - abs(armhole - side) / 0.028);
		d = min(d, min(armhole, side) - 0.007 * join * join);
	} else if (arm > 0.35) {
		d = min(d + 1.0 * smoothstep(0.35, 0.5, arm), (top_sleeve - c1.x) * arm_m);
	}
	if (arm < 0.5) {
		d = min(d, hem);
		if (top_cut > 0.0) {
			d = min(d, (t - (top_cut * smoothstep(0.12, 0.95, ax) - 0.03)) * torso_m);
		}
	}
	return d;
}

float cover_bot() {
	if (bot_on < 0.5 || c0.w > 0.5 || c0.z > 0.5) {
		return -1.0;
	}
	float d = (bot_waist - c1.z) * torso_m;
	float leg = (bot_leg - c1.y) * limbs_m;
	if (bot_cut > 0.0) {
		// cavada: a borda sobe para fora do quadril
		float line = c1.z - (bot_cut * smoothstep(0.12, 0.95, abs(c0.x)) - 0.03);
		leg = line * torso_m;
	}
	return min(d, leg);
}

// Ajuste do desenho no ateliê: x escala, y altura no tronco, z contraste com a cor de base.
uniform vec4 estampa_aj = vec4(1.0, 0.0, 1.0, 0.0);

vec3 estampa_fixa(int id, vec3 a, vec3 b, vec3 c, float cx, float t, float aa) {
	float ax = abs(cx);
	float at = max(fwidth(t), 0.002) * 1.2;
	bool arm = c0.z > 0.5;
	if (id == 1) { // laterais: faixa reta na costura do lado, da cava até a barra, com a mesma largura em qualquer corpo
		float dz = abs(c0.y - 0.012);
		float az = max(fwidth(c0.y), 0.0005) * 1.2;
		float s = arm ? 0.0 : (1.0 - smoothstep(0.042 - az, 0.042 + az, dz)) * smoothstep(0.45, 0.55, ax) * (1.0 - smoothstep(0.80, 0.84, t));
		return mix(a, b, s);
	}
	if (id == 2) { // faixa no peito
		if (arm) { return a; }
		float s = smoothstep(0.60 - at, 0.60 + at, t) * (1.0 - smoothstep(0.74 - at, 0.74 + at, t));
		float s2 = smoothstep(0.575 - at, 0.575 + at, t) * (1.0 - smoothstep(0.59 - at, 0.59 + at, t));
		return mix(mix(a, b, s), c, s2);
	}
	if (id == 3) { // faixa diagonal
		if (arm) { return a; }
		float q = t - 0.55 - cx * 0.33 * sign(c0.y + 0.0001);
		float s = smoothstep(-0.09 - at, -0.09 + at, q) * (1.0 - smoothstep(0.09 - at, 0.09 + at, q));
		return mix(a, b, s);
	}
	if (id == 4) { // degradê
		return mix(a, b, arm ? smoothstep(0.0, 0.5, c1.x) * 0.0 : 1.0 - smoothstep(0.0, 0.75, t));
	}
	if (id == 5) { // listras verticais
		if (arm) { return a; }
		float f = abs(fract(cx * 2.5 + 0.25) - 0.5);
		return mix(a, b, smoothstep(0.25 - aa * 2.5, 0.25 + aa * 2.5, f));
	}
	if (id == 6) { // listras horizontais
		float v = arm ? c1.x * arm_m / torso_m + 0.03 : t;
		float f = abs(fract(v * 5.0) - 0.5);
		return mix(a, b, smoothstep(0.25 - at * 5.0, 0.25 + at * 5.0, f));
	}
	if (id == 7) { // ombros
		float s = arm ? 1.0 : smoothstep(0.80 - at, 0.80 + at, t + 0.05 * ax);
		float l = arm ? 0.0 : smoothstep(0.775 - at, 0.775 + at, t + 0.05 * ax) - s;
		return mix(mix(a, b, s), c, l);
	}
	if (id == 8) { // cortes diagonais
		float q = t * 1.3 + ax * 0.55;
		float s = smoothstep(0.62 - at, 0.62 + at, q) * (1.0 - smoothstep(0.74 - at, 0.74 + at, q));
		float s2 = 1.0 - smoothstep(0.52 - at, 0.52 + at, q);
		if (arm) { return a; }
		return mix(mix(a, c, s2), b, s);
	}
	if (id == 9) { // metade e metade
		return mix(a, b, smoothstep(-aa, aa, cx));
	}
	return a;
}

// Desenhos que se repetem ou se deslocam. x em larguras de ombro, t na altura do tronco; as larguras saem em metros.
vec3 estampa_livre(int id, vec3 a, vec3 b, vec3 c, float x, float t, bool arm, float aa, float at) {
	float ax = abs(x);
	float mx = x * 0.19;
	float my = t * torso_m;
	float frente = c0.y >= 0.0 ? 1.0 : -1.0;
	if (id == 10) { // chevron
		if (arm) { return a; }
		float q = t - 0.565 - ax * 0.20;
		float s = smoothstep(-0.055 - at, -0.055 + at, q) * (1.0 - smoothstep(0.055 - at, 0.055 + at, q));
		float l = smoothstep(-0.088 - at, -0.088 + at, q) * (1.0 - smoothstep(-0.072 - at, -0.072 + at, q));
		return mix(mix(a, b, s), c, l);
	}
	if (id == 11) { // faixa central
		if (arm) { return a; }
		float s = 1.0 - smoothstep(0.30 - aa, 0.30 + aa, ax);
		float l = smoothstep(0.325 - aa, 0.325 + aa, ax) * (1.0 - smoothstep(0.375 - aa, 0.375 + aa, ax));
		return mix(mix(a, b, s), c, l);
	}
	if (id == 12) { // listras finas
		float u = arm ? (c0.y * 5.3) : x;
		float f = abs(fract(u * 5.0 + 0.5) - 0.5) / 5.0;
		float w = max(fwidth(u), 0.002);
		return mix(a, b, (1.0 - smoothstep(0.014 - w, 0.014 + w, f)) * min(1.0, 0.028 / w));
	}
	if (id == 13) { // listras que somem na barra
		if (arm) { return a; }
		float f = abs(fract(x * 3.0 + 0.25) - 0.5);
		float s = smoothstep(0.25 - aa * 3.0, 0.25 + aa * 3.0, f);
		return mix(a, b, s * smoothstep(0.10, 0.86, t));
	}
	if (id == 14) { // ondas
		float v = arm ? c1.x * arm_m : my;
		float q = v * 13.0 + 0.55 * sin(mx * 26.0 + v * 9.0);
		float w = max(fwidth(q), 0.002);
		float f = abs(fract(q) - 0.5);
		return mix(mix(a, b, smoothstep(0.27 - w, 0.27 + w, f)), c, (1.0 - smoothstep(0.03, 0.03 + w, abs(f - 0.22))) * min(1.0, 0.06 / w));
	}
	if (id == 15) { // raios que saem da barra
		if (arm) { return a; }
		float ang = atan(mx, my + 0.16);
		float r = length(vec2(mx, my + 0.16));
		float f = abs(fract(ang * 5.6 + 0.25) - 0.5);
		float w = max(fwidth(ang * 5.6), 0.002);
		return mix(a, b, smoothstep(0.25 - w, 0.25 + w, f) * smoothstep(0.12, 0.40, r));
	}
	if (id == 16) { // triângulos
		vec2 p = vec2(arm ? c0.y * 1.4 : mx, arm ? c1.x * arm_m : my) * 15.0;
		p.x += 0.5 * p.y;
		vec2 i = floor(p);
		vec2 f = fract(p);
		float h = hash2(i * 2.0 + step(f.x, f.y) * vec2(1.0, 7.0) + 0.5);
		float corpo = arm ? 0.45 : 1.0 - smoothstep(0.05, 0.95, t);
		vec3 q = mix(a, b, smoothstep(0.10, 0.90, h * 0.62 + corpo * 0.52));
		return mix(q, c, step(0.90, h) * 0.85);
	}
	if (id == 17) { // manchas
		vec2 p = vec2(mx + c0.y * 0.8, arm ? c1.x * arm_m + 0.7 : my) * 11.0;
		float n = noise2(p) * 0.62 + noise2(p * 2.3 + 11.0) * 0.38;
		float w = max(fwidth(n), 0.004);
		vec3 q = mix(a, b, smoothstep(0.52 - w, 0.52 + w, n));
		float n2 = noise2(p * 1.3 + 37.0) * 0.6 + noise2(p * 3.1 + 5.0) * 0.4;
		return mix(q, c, smoothstep(0.64 - w, 0.64 + w, n2));
	}
	if (id == 18) { // pinceladas
		vec2 p = vec2(mx * 0.82 + my * 0.57, my * 0.82 - mx * 0.57) + vec2(0.0, arm ? c1.x * 0.4 : 0.0);
		float cerda = noise2(vec2(p.x * 7.0, p.y * 210.0)) * 0.55 + noise2(vec2(p.x * 21.0, p.y * 90.0)) * 0.45;
		float larga = noise2(vec2(p.x * 2.2 + 4.0, p.y * 9.0));
		float s = smoothstep(0.50, 0.60, larga * 0.72 + cerda * 0.34);
		return mix(mix(a, b, s), c, smoothstep(0.72, 0.78, larga * 0.70 + cerda * 0.36) * 0.9);
	}
	if (id == 19) { // pontos que crescem até a barra
		vec2 p = vec2(arm ? c0.y * 1.2 : mx, arm ? c1.x * arm_m : my) * 62.0;
		p.x += 0.5 * mod(floor(p.y), 2.0);
		float d = length(fract(p) - 0.5);
		float raio = 0.60 * (1.0 - smoothstep(0.02, 0.86, arm ? 0.42 + 0.5 * c1.x : t));
		float w = max(fwidth(p.x) + fwidth(p.y), 0.01) * 0.7;
		return mix(a, b, mix(1.0 - smoothstep(raio - w, raio + w, d), raio * raio * 2.7, smoothstep(0.35, 1.0, w)));
	}
	if (id == 21) { // xadrez
		vec2 p = vec2(arm ? c0.y : mx, arm ? c1.x * arm_m : my) * 19.0;
		vec2 w = max(fwidth(p), vec2(0.002)) * 1.2;
		vec2 f = abs(fract(p * 0.5) - 0.5) * 2.0;
		vec2 q = smoothstep(vec2(0.5) - w, vec2(0.5) + w, f);
		return mix(a, b, abs(q.x - q.y));
	}
	if (id == 22) { // corte diagonal, uma cor para cada lado
		if (arm) { return x > 0.0 ? a : b; }
		float q = (t - 0.52) - x * 0.42 * frente;
		return mix(mix(b, a, smoothstep(-at, at, q)), c, smoothstep(-0.020 - at, -0.020 + at, q) * (1.0 - smoothstep(0.004 - at, 0.004 + at, q)));
	}
	if (id == 23) { // raglã: ombro e manga da segunda cor, com filete
		float q = (ax - 0.42 - (1.0 - t) * 1.55) * 0.19;
		float w = max(fwidth(q), 0.0004);
		float s = arm ? 1.0 : smoothstep(-w, w, q) * smoothstep(0.52, 0.60, t);
		float l = arm ? 0.0 : (1.0 - smoothstep(0.0032 - w, 0.0032 + w, abs(q + 0.003))) * smoothstep(0.54, 0.62, t);
		return mix(mix(a, b, s), c, l);
	}
	if (id == 24) { // mangas
		return arm ? b : a;
	}
	if (id == 25) { // faixa dupla no peito
		if (arm) { return a; }
		float s = smoothstep(0.64 - at, 0.64 + at, t) * (1.0 - smoothstep(0.71 - at, 0.71 + at, t));
		float l = smoothstep(0.575 - at, 0.575 + at, t) * (1.0 - smoothstep(0.615 - at, 0.615 + at, t));
		return mix(mix(a, b, s), c, l);
	}
	if (id == 26) { // escamas
		vec2 p = vec2(arm ? c0.y : mx, arm ? c1.x * arm_m : my) * vec2(24.0, 40.0);
		float w = max(fwidth(p.x) + fwidth(p.y), 0.01) * 0.6;
		float s = 0.0;
		for (int i = 0; i < 2; i++) {
			vec2 q = p + vec2(0.5, 1.0) * float(i);
			vec2 f = vec2(fract(q.x) - 0.5, mod(q.y, 2.0));
			float r = length(vec2(f.x, f.y * 0.5));
			if (r < 0.5) {
				s = max(s, (1.0 - smoothstep(0.045, 0.045 + w, abs(r - 0.44))) + 0.7 * (1.0 - smoothstep(0.035, 0.035 + w, abs(r - 0.28))));
			}
		}
		return mix(a, b, min(1.0, s) * clamp(1.4 - w, 0.25, 1.0));
	}
	if (id == 27) { // ziguezague
		float v = arm ? c1.x * arm_m : my;
		float q = v * 16.0 + 0.55 * abs(fract((arm ? c0.y : mx) * 15.0) - 0.5) * 2.0;
		float w = max(fwidth(v * 16.0), 0.002) * 1.6;
		float f = fract(q);
		float faixa = floor(q);
		float s = smoothstep(0.5 - w, 0.5 + w, abs(f - 0.5) * 2.0);
		return mix(a, mod(faixa, 3.0) < 0.5 ? c : b, s * (arm ? 0.85 : 1.0));
	}
	return a;
}

vec3 kit_pattern(int id, vec3 a, vec3 b, vec3 c) {
	if (id == 0) {
		return a;
	}
	float t = (c1.z - 0.56 - estampa_aj.y) / estampa_aj.x + 0.56;
	float cx = c0.x / (id == 9 || id == 1 || id == 7 || id == 22 || id == 23 ? 1.0 : estampa_aj.x);
	float ax = abs(cx);
	float aa = max(fwidth(cx), 0.002) * 1.2;
	if (id >= 10) {
		vec3 livre = estampa_livre(id, a, b, c, cx, id == 23 ? c1.z : t, c0.z > 0.5, aa, max(fwidth(t), 0.002) * 1.2);
		return mix(a, livre, estampa_aj.z);
	}
	vec3 fixa = estampa_fixa(id, a, b, c, cx, t, aa);
	return mix(a, fixa, estampa_aj.z);
}
float text_mask(bool back, vec2 box_c, vec2 box_h, ivec3 g, int n) {
	// caixa em (x em metros virado para quem lê, altura t no tronco)
	float x = c0.x * 0.19 * (back ? -1.0 : 1.0);
	vec2 p = vec2(-x, (c1.z - box_c.y) * torso_m);
	p = vec2(x, p.y);
	p.x = -p.x;
	p.x = -p.x;
	vec2 q = (p - vec2(box_c.x, 0.0)) / box_h; // -1..1
	if (abs(q.x) > 1.0 || abs(q.y) > 1.0) {
		return 0.0;
	}
	float fx = (q.x * 0.5 + 0.5) * float(n);
	int i = int(floor(fx));
	return glyph(g[clamp(i, 0, 2)], vec2(fract(fx), q.y * 0.5 + 0.5));
}

vec3 kit_text(vec3 c, float gate) {
	if (c0.z > 0.5 || gate < 0.0) {
		return c;
	}
	bool back = c0.y < 0.0;
	// letra que cai em cima de uma faixa da mesma cor troca para a cor que contrasta
	float lb = dot(c, vec3(0.3, 0.59, 0.11));
	float lt = dot(text_col, vec3(0.3, 0.59, 0.11));
	vec3 tc = abs(lb - lt) > 0.16 ? text_col : (lt > 0.4 ? vec3(0.01, 0.015, 0.04) : vec3(1.0));
	int side = back ? 2 : 1;
	if (bib > 0.5) {
		// papel branco com número, preso na barriga e nas costas
		float x = abs(c0.x * 0.19);
		float y = (c1.z - 0.52) * torso_m;
		if (x < 0.105 && abs(y) < 0.075) {
			vec3 paper = mix(vec3(0.93), trim_col, step(0.052, y));
			float m = text_mask(back, vec2(0.0, 0.50), vec2(0.075, 0.042), ivec3(number.x, number.y, number.z), 3);
			paper = mix(paper, vec3(0.03, 0.04, 0.08), m);
			return paper;
		}
		if (!back && code.w > 0) {
			float m2 = text_mask(false, vec2(0.0, 0.76), vec2(0.075, 0.026), code.xyz, 3);
			return mix(c, text_col, m2);
		}
		return c;
	}
	if ((code.w & side) != 0) {
		float cy = (back && (number.w & 2) != 0) ? 0.88 : 0.74;
		float m = text_mask(back, vec2(0.0, cy), vec2(0.08, 0.026), code.xyz, 3);
		c = mix(c, tc, m);
	}
	if ((number.w & side) != 0) {
		int n = number.y < 0 ? 1 : 2;
		vec2 h = back ? vec2(0.06 * float(n), 0.10) : vec2(0.026 * float(n), 0.042);
		vec2 cc = back ? vec2(0.0, 0.62) : vec2(0.0, 0.58);
		float m = text_mask(back, cc, h, ivec3(number.x, number.y, -1), n);
		c = mix(c, tc, m);
	}
	return c;
}

// Músculo que incha com a junta dobrada (AthleteBody.flex põe os valores a cada quadro). O mesmo desvio vale na pele e
// no uniforme: um nunca fura o outro.
instance uniform vec4 dobra : instance_index(8) = vec4(0.0);    // cotovelo esquerdo e direito, joelho esquerdo e direito: 0 reto, 1 fechado
instance uniform vec4 forca : instance_index(9) = vec4(0.0);    // pé esticado esquerdo e direito, coxa à frente esquerda e direita
instance uniform vec4 impulso : instance_index(10) = vec4(0.0); // + fecha, − estende (mesma ordem de dobra)
instance uniform vec4 carga : instance_index(11) = vec4(0.0); // elevação dos braços, esforço geral, ar no peito (−1 a 1)
instance uniform vec4 inercia_corpo : instance_index(12) = vec4(0.0); // tronco xy, bacia xy, em metros
instance uniform vec4 pegada : instance_index(13) = vec4(0.0); // mãos fechadas, impulso dos pés
instance uniform vec4 balanco : instance_index(14) = vec4(0.0); // coxas e panturrilhas, em metros
instance uniform vec4 torso_load : instance_index(15) = vec4(0.0); // flexão, inclinação, torção e esforço do tronco
uniform vec2 apoio_muscular = vec2(0.0);
uniform vec4 volume = vec4(1.0);             // braço, quadríceps, posteriores e panturrilha
uniform vec3 eixo_braco = vec3(0.0);        // z do osso no ombro, cotovelo e punho, a partir do pescoço
uniform vec3 eixo_perna = vec3(0.0);        // no quadril, joelho e tornozelo
uniform float massa = 0.0;                  // metros no ponto mais alto; 0 desliga
varying float tensa;
uniform vec3 arm_axis_x = vec3(0.18);       // x do osso, em metros: ombro, cotovelo e punho
uniform vec3 leg_axis_x = vec3(0.09);       // quadril, joelho e tornozelo
uniform float ombro_m = 0.18;               // CUSTOM0.x vem em larguras de ombro

float gomo(float x, float c, float r) {
	float d = (x - c) / r;
	return exp(-d * d);
}

// Quanto o ponto está de frente para um músculo. lado: direção do osso até a pele, (frente, fora); beira: cosseno da meia largura.
float face_de(vec2 lado, vec2 rumo, float beira) {
	return smoothstep(beira, 1.0, dot(lado, rumo));
}

// Contração, músculo por músculo. Cada ventre tem lugar no osso e lado próprios; ao contrair ele encurta, engrossa e anda
// para a origem. Dobrar a junta já engrossa um pouco o músculo (ele encurta mesmo sem força); o resto vem da ativação,
// que AthleteBody.flex liga depressa e solta devagar. x é o relevo; y, o deslizamento ao longo do osso.
vec2 musculo(vec4 a, vec4 b) {
	if (massa <= 0.0 || a.w > 0.4 || abs(b.w) > 0.3) {
		return vec2(0.0);
	}
	float glide = 0.0;
	bool esq = a.x > 0.0;
	float h = 0.0;
	float shoulder = min(esq ? carga.x : carga.y, 1.0);
	if (a.z > 0.5) {
		float u = b.x;
		vec2 osso = u < 0.5 ? mix(vec2(eixo_braco.x, arm_axis_x.x), vec2(eixo_braco.y, arm_axis_x.y), u * 2.0) : mix(vec2(eixo_braco.y, arm_axis_x.y), vec2(eixo_braco.z, arm_axis_x.z), u * 2.0 - 1.0);
		vec2 lado = normalize(vec2(a.y - osso.x, abs(a.x) * ombro_m - osso.y) + vec2(1e-5, 0.0));
		float d = esq ? dobra.x : dobra.y;
		float rate = esq ? impulso.x : impulso.y;
		float grip = esq ? pegada.x : pegada.y;
		float bic = clamp(0.50 * d + 0.60 * max(rate, 0.0) + 0.40 * d * carga.z, 0.0, 1.15);
		float tri = clamp(0.95 * max(-rate, 0.0) + 0.40 * (1.0 - d) * carga.z + 0.12 * shoulder, 0.0, 1.0);
		h = bic * gomo(u, 0.315 - 0.050 * bic, 0.120 - 0.038 * bic) * face_de(lado, vec2(1.0, -0.05), 0.22);
		h += 0.30 * bic * gomo(u, 0.410, 0.050) * face_de(lado, vec2(0.53, 0.85), 0.45);
		h += tri * gomo(u, 0.225 - 0.020 * tri, 0.100) * face_de(lado, vec2(-0.68, 0.73), 0.35);
		h += 0.85 * tri * gomo(u, 0.265 - 0.020 * tri, 0.120) * face_de(lado, vec2(-0.87, -0.49), 0.30);
		h += (0.62 * shoulder + 0.12 * carga.z) * gomo(u, 0.090 - 0.018 * shoulder, 0.105) * face_de(lado, vec2(0.0, 1.0), -0.35);
		// antebraço: o braquiorradial ajuda o bíceps; flexores e extensores trabalham com a mão
		h += (0.42 * bic + 0.20 * grip) * gomo(u, 0.560, 0.062) * face_de(lado, vec2(0.55, 0.84), 0.40);
		h += 0.46 * grip * gomo(u, 0.625, 0.085) * face_de(lado, vec2(0.25, -0.97), 0.15);
		h += (0.34 * grip + 0.10 * carga.z) * gomo(u, 0.620, 0.080) * face_de(lado, vec2(-0.77, 0.64), 0.30);
		float arm_weight = volume.x * smoothstep(0.43, 0.86, a.z);
		h *= arm_weight;
		float f = smoothstep(-0.3, 0.3, lado.x);
		float arm_pull = mix(-0.15, 0.24, f) * gomo(u, 0.266, 0.108);
		float forearm = (0.05 + 0.055 * grip) * gomo(u, 0.665, 0.095);
		glide = rate * arm_weight * apoio_muscular.x * (arm_pull + forearm);
	} else if (b.y > 0.0) {
		float v = b.y;
		vec2 osso = v < 0.5 ? mix(vec2(eixo_perna.x, leg_axis_x.x), vec2(eixo_perna.y, leg_axis_x.y), v * 2.0) : mix(vec2(eixo_perna.y, leg_axis_x.y), vec2(eixo_perna.z, leg_axis_x.z), v * 2.0 - 1.0);
		vec2 lado = normalize(vec2(a.y - osso.x, abs(a.x) * ombro_m - osso.y) + vec2(1e-5, 0.0));
		float d = esq ? dobra.z : dobra.w;
		float pe = esq ? forca.x : forca.y;
		float cx = esq ? forca.z : forca.w;
		float rate = esq ? impulso.z : impulso.w;
		float support = esq ? pegada.z : pegada.w;
		float quad = clamp(max(0.80 * cx, 0.26 * d + 0.80 * max(-rate, 0.0)) + 0.22 * support + 0.16 * carga.z, 0.0, 1.15);
		float isq = clamp(0.42 * d + 0.55 * max(rate, 0.0) + 0.34 * support, 0.0, 1.1);
		float calf = clamp(max(0.30 * d, pe) + 0.45 * support, 0.0, 1.15);
		float q = 0.80 * quad * gomo(v, 0.225 - 0.015 * quad, 0.105) * face_de(lado, vec2(1.0, 0.07), 0.55);
		q += quad * gomo(v, 0.275 - 0.012 * quad, 0.110) * face_de(lado, vec2(0.66, 0.75), 0.35);
		// a gota do vasto medial salta no fim da extensão e murcha com o joelho dobrado
		q += 0.95 * quad * (1.0 - 0.65 * d) * gomo(v, 0.402, 0.050) * face_de(lado, vec2(0.72, -0.69), 0.45);
		h = q * volume.y;
		float p = isq * gomo(v, 0.275 - 0.035 * d, 0.115 - 0.020 * d) * (face_de(lado, vec2(-0.81, 0.59), 0.40) + 0.9 * face_de(lado, vec2(-0.94, -0.34), 0.45));
		p += (0.36 * support + 0.22 * quad) * gomo(v, 0.095 + 0.030 * d, 0.095) * face_de(lado, vec2(-1.0, 0.1), 0.0);
		h += p * volume.z;
		float g = calf * gomo(v, 0.640 - 0.030 * pe, 0.074 - 0.010 * pe) * face_de(lado, vec2(-0.79, -0.61), 0.28);
		g += 0.82 * calf * gomo(v, 0.630 - 0.030 * pe, 0.066 - 0.008 * pe) * face_de(lado, vec2(-0.83, 0.56), 0.30);
		g += (0.24 * support + 0.18 * pe) * gomo(v, 0.745, 0.060) * smoothstep(0.35, 0.95, abs(lado.y));
		h += g * volume.w;
		h += 0.26 * (1.0 - pe) * max(d, 0.7 * max(rate, 0.0)) * gomo(v, 0.630, 0.075) * face_de(lado, vec2(0.83, 0.56), 0.50);
		h *= smoothstep(0.0, 0.098, v);
		float f = smoothstep(-0.4, 0.5, lado.x);
		float thigh_pull = mix(0.21 * volume.z, -0.245 * volume.y, f) * gomo(v, 0.248, 0.11);
		float calf_pull = (0.17 * support + 0.08 * rate) * volume.w * (1.0 - f) * gomo(v, 0.655, 0.09);
		glide = apoio_muscular.y * (rate * thigh_pull + calf_pull);
	} else {
		// A caixa torácica gira sobre a bacia. O oblíquo encurta
		// na diagonal que fecha e o dorsal acompanha o braço oposto.
		float side = smoothstep(-0.19, 0.19, a.x) * 2.0 - 1.0;
		float front = smoothstep(-0.045, 0.056, a.y);
		float ax = abs(a.x);
		float bend = max(0.0, torso_load.y * side);
		float turn = max(0.0, torso_load.z * side * (2.0 * front - 1.0));
		float crunch = max(0.0, torso_load.x * (2.0 * front - 1.0));
		float core = torso_load.w;
		float lat = 0.18 * shoulder + 0.13 * carga.z + 0.24 * turn;
		float oblique = 0.14 * core + 0.31 * turn + 0.28 * bend;
		float rectus = 0.18 * core + 0.28 * crunch;
		h = lat * gomo(ax, 0.74, 0.19) * gomo(b.z, 0.68 - 0.03 * turn, 0.15);
		h += oblique * gomo(ax, 0.58, 0.21) * gomo(b.z, 0.38 + 0.14 * ax, 0.16);
		h += rectus * gomo(ax, 0.21, 0.19) * gomo(b.z, 0.45 - 0.03 * crunch, 0.18) * (0.65 + 0.35 * front);
		float reach = esq ? pegada.x : pegada.y;
		h += (0.19 * shoulder + 0.16 * reach * core) * gomo(ax, 0.47, 0.29) * gomo(b.z, 0.75 + 0.04 * shoulder, 0.10) * front;
		h *= 1.0 - smoothstep(0.17, 0.50, a.z);
	}
	return vec2(clamp(h, 0.0, 1.20), clamp(glide, -0.22, 0.22));
}

// Coxa e panturrilha balançam quando o pé bate no chão: o músculo desce, engrossa embaixo e volta. O balanço é uma mola
// calculada em Athlete._surface_motion; aqui só se espalha pela massa do músculo.
vec3 balanca(vec4 a, vec4 b, vec3 n) {
	if (a.z > 0.5 || a.w > 0.4 || b.y <= 0.0 || abs(b.w) > 0.3) {
		return vec3(0.0);
	}
	vec2 s = a.x > 0.0 ? balanco.xz : balanco.yw;
	// Na impulsão a contração reduz o movimento residual das fibras.
	float support = a.x > 0.0 ? pegada.z : pegada.w;
	float drive = abs(a.x > 0.0 ? impulso.z : impulso.w);
	s *= vec2(1.0 - 0.31 * drive, 1.0 - 0.43 * support) * apoio_muscular.y;
	float tras = 1.0 - smoothstep(-0.03, 0.045, a.y - mix(eixo_perna.y, eixo_perna.z, 0.5));
	float coxa = gomo(b.y, 0.25, 0.130);
	float pant = gomo(b.y, 0.640, 0.090) * (0.25 + 0.75 * tras);
	float incha = s.x * coxa * (b.y - 0.25) / 0.130 + s.y * pant * (b.y - 0.640) / 0.090;
	return vec3(0.0, s.x * coxa + s.y * pant, 0.0) - n * incha * 0.45;
}

#ifdef CLOTH
uniform sampler2D cloth_tex : filter_nearest, repeat_disable;
uniform int cloth_rows = 0;
uniform float cloth_on = 0.0;
varying vec2 cloth_response; // compressão longitudinal média e afastamento da superfície
#endif

void vertex() {
#ifdef ROSTO
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
#endif
#ifdef CLOTH
	cloth_response = vec2(0.0);
	if (cloth_on > 0.5) {
		ivec2 vc = ivec2(VERTEX_ID % 128, VERTEX_ID / 128);
		vec4 point = texelFetch(cloth_tex, vc, 0);
		vec4 orientation = texelFetch(cloth_tex, vc + ivec2(0, cloth_rows), 0);
		VERTEX = point.xyz;
		NORMAL = orientation.xyz;
		cloth_response = vec2(point.w - 1.0, orientation.w);
	}
#endif
	vec2 flex = musculo(CUSTOM0, CUSTOM1);
	tensa = flex.x;
	VERTEX += NORMAL * (tensa * massa) + balanca(CUSTOM0, CUSTOM1, NORMAL);
	// Braço acima da cabeça: o deltoide se junta em cima do ombro e o dorsal estica da costela até o braço. Sem isso a
	// pele dobra só no osso e o braço parece um cilindro encostado no tronco. Pele e uniforme se movem juntos.
	float alto = max((CUSTOM0.x > 0.0 ? carga.x : carga.y) - 1.0, 0.0);
	if (alto > 0.0 && CUSTOM0.w < 0.2 && abs(CUSTOM1.w) < 0.3) {
		float ax = abs(CUSTOM0.x);
		float flanco = gomo(ax, 0.86, 0.22) * gomo(CUSTOM1.z, 0.665, 0.125) * (1.0 - smoothstep(0.45, 0.95, CUSTOM0.z)) * (1.0 - 0.9 * smoothstep(0.025, 0.075, CUSTOM0.y));
		float topo = gomo(CUSTOM1.x, 0.06, 0.12) * smoothstep(0.25, 0.7, CUSTOM0.z) + 0.55 * gomo(ax, 0.80, 0.18) * gomo(CUSTOM1.z, 0.93, 0.09) * (1.0 - smoothstep(0.3, 0.7, CUSTOM0.z));
		VERTEX += NORMAL * alto * (0.021 * flanco + 0.010 * topo);
	}
	// Respiração: a costela abre para a frente e para os lados, a barriga vem junto um pouco menos.
	if (carga.w != 0.0 && massa > 0.0 && CUSTOM0.w < 0.2 && CUSTOM0.z < 0.6) {
		float frente = smoothstep(-0.05, 0.05, CUSTOM0.y);
		float costela = gomo(CUSTOM1.z, 0.66, 0.20) * mix(0.30, 1.0, frente) * 0.0068;
		float barriga = gomo(CUSTOM1.z, 0.24, 0.17) * frente * (1.0 - smoothstep(0.5, 0.9, abs(CUSTOM0.x))) * 0.0050;
		VERTEX += NORMAL * carga.w * (costela + barriga) * (1.0 - smoothstep(0.2, 0.6, CUSTOM0.z));
	}
	// Mesma translação nos dois materiais, limitada a dois milímetros.
	VERTEX.y += flex.y * min(massa, 0.009);
	// Deslocamento comum, de poucos milímetros, ancorado à anatomia em
	// repouso. Tecido e pele seguem o mesmo vetor, sem inflar a superfície.
	if (massa > 0.0 && CUSTOM0.w < 0.2 && CUSTOM0.z < 0.6 && abs(CUSTOM1.w) < 0.10) {
		float fade = (1.0 - smoothstep(0.10, 0.60, CUSTOM0.z)) * (1.0 - smoothstep(0.0, 0.20, CUSTOM0.w));
		float upper = gomo(CUSTOM1.z, 0.67, 0.214) * apoio_muscular.x;
		float lower = gomo(CUSTOM1.z, 0.085, 0.197) * apoio_muscular.y;
		// A contração estabiliza o lado ativo. O centro do tronco
		// responde menos que a lateral durante uma mudança de direção.
		float side_mix = smoothstep(-0.26, 0.26, CUSTOM0.x);
		float brace_arm = min(mix(carga.y, carga.x, side_mix), 1.0);
		float brace_leg = mix(pegada.w, pegada.z, side_mix);
		float side_weight = 0.77 + 0.23 * smoothstep(0.06, 0.62, abs(CUSTOM0.x));
		upper *= side_weight * (1.0 - 0.22 * brace_arm);
		lower *= side_weight * (1.0 - 0.18 * brace_leg);
		VERTEX.xy += fade * (inercia_corpo.xy * upper + inercia_corpo.zw * lower);
	}
#ifndef CLOTH
	// joelheira: malha justa em volta da perna e almofada saliente na frente, que cede quando o joelho dobra
	if (joelheira > 0.0 && CUSTOM0.z < 0.5 && CUSTOM0.w < 0.5 && CUSTOM1.w > -0.5) {
		float faixa_j = smoothstep(0.392, 0.408, CUSTOM1.y) * (1.0 - smoothstep(0.572, 0.588, CUSTOM1.y));
		float frente_j = smoothstep(-0.012, 0.030, CUSTOM0.y - eixo_perna.y);
		float almofada = gomo(CUSTOM1.y, 0.487, 0.088);
		VERTEX += NORMAL * joelheira * faixa_j * (0.0042 + 0.0135 * frente_j * almofada);
	}
#endif
#ifdef CLOTH
	// A curva dos cotovelos e joelhos ocupa espaço na face externa.
	// O reforço faz parte da roupa mesmo com a simulação distante.
	bool left = CUSTOM0.x > 0.0;
	float spare = 0.0;
	if (UV2.x < 0.5) {
		float lift = min(left ? carga.x : carga.y, 1.0);
		float bend = left ? dobra.x : dobra.y;
		float sleeve = smoothstep(0.29, 0.72, CUSTOM0.z);
		float outer = 1.0 - smoothstep(-0.019, 0.024, CUSTOM0.y - eixo_braco.y);
		spare = 0.0052 * bend * sleeve * outer * gomo(CUSTOM1.x, 0.505, 0.104);
		spare += 0.0047 * lift * gomo(abs(CUSTOM0.x), 0.765, 0.247) * gomo(CUSTOM1.z, 0.827, 0.14);
	} else if (UV2.x < 1.5) {
		float bend = left ? dobra.z : dobra.w;
		float outer = smoothstep(-0.02, 0.046, CUSTOM0.y - eixo_perna.y);
		spare = 0.0075 * bend * outer * gomo(CUSTOM1.y, 0.493, 0.106);
		spare += 0.0034 * (left ? forca.z : forca.w) * outer * gomo(CUSTOM1.y, 0.25, 0.13);
	}
	VERTEX += NORMAL * spare;
	// a barra da camisa e a saia ficam por fora do calção: um tiquinho mais perto da câmera
	float over = UV2.y * (UV2.x > 1.5 ? 1.0 : (UV2.x < 0.5 ? smoothstep(0.30, 0.10, CUSTOM1.z) * step(CUSTOM0.z, 0.5) : 0.0));
	// A malha simulada só guarda posição e normal. Construa
	// uma base ortogonal para orientar o reflexo da trama.
	vec3 ref_axis = abs(NORMAL.y) > 0.91 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	TANGENT = normalize(cross(ref_axis, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
	// Pontas e nó da faixa do quimono acompanham o relevo da aba.
	if (UV2.x < -0.5) { over = 1.12; }
	if (over > 0.0) {
		vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vp.xyz *= 1.0 - mix(0.035, 0.030, cloth_on) * over / max(length(vp.xyz), 0.5);
		POSITION = PROJECTION_MATRIX * vp;
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
#endif
	c0 = CUSTOM0;
	c1 = CUSTOM1;
#ifdef ROSTO
	if (CUSTOM0.w < 0.2 && abs(CUSTOM1.w) < 0.3) {
		// Debaixo do pano a pele recua alguns milímetros: a roupa pode encostar no ombro e no peito sem ser furada.
		float coberta = smoothstep(0.001, 0.014, max(cover_top(), cover_bot()));
		// a meia tem espessura própria
		float ds = sock > 0.0 && CUSTOM0.z < 0.5 ? smoothstep(-0.002, 0.004, (CUSTOM1.y - (1.0 - sock)) * limbs_m) : 0.0;
		VERTEX += NORMAL * (0.0020 * ds - 0.0034 * coberta);
	}
#endif
	suv = UV;
	cav = UV2.x;
}
