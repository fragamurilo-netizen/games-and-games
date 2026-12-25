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
varying float tenso;             // quanto o músculo daqui está contraído
instance uniform vec4 musc_a : instance_index(5) = vec4(0.0);   // dobra: cotovelo esq. e dir., joelho esq. e dir.
instance uniform vec4 musc_b : instance_index(6) = vec4(0.0);   // ombro esq. e dir., tornozelo esq. e dir.
instance uniform float musc_k : instance_index(7) = 0.0;        // massa muscular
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
	float edge = 0.985 - depth * shape;
	float d = (edge - t) * torso_m;
	d += smoothstep(w * 0.92, w * 1.12, ax) * 0.2;
	// do lado do pescoço a gola termina na altura do ombro, sem subir em ponta
	d = min(d, (0.988 + 0.16 * smoothstep(w, w * 1.75, ax) - t) * torso_m);
	float hem = (t - top_hem) * torso_m;
	float arm = c0.z;
	if (top_sleeve < 0.0) {
		// cava: alça no ombro, some por baixo do braço
		float limit = mix(1.35, top_neck.w, smoothstep(0.70, 0.86, t));
		d = min(d, (limit - ax) * 0.19);
		if (arm > 0.5 && t < 0.99) {
			d = min(d, -0.01);
		}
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

vec3 kit_pattern(int id, vec3 a, vec3 b, vec3 c) {
	float ax = abs(c0.x);
	float t = c1.z;
	float aa = max(fwidth(c0.x), 0.002) * 1.2;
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
		float q = t - 0.55 - c0.x * 0.33 * sign(c0.y + 0.0001);
		float s = smoothstep(-0.09 - at, -0.09 + at, q) * (1.0 - smoothstep(0.09 - at, 0.09 + at, q));
		return mix(a, b, s);
	}
	if (id == 4) { // degradê
		return mix(a, b, arm ? smoothstep(0.0, 0.5, c1.x) * 0.0 : 1.0 - smoothstep(0.0, 0.75, t));
	}
	if (id == 5) { // listras verticais
		if (arm) { return a; }
		float f = abs(fract(c0.x * 2.5 + 0.25) - 0.5);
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
		return mix(a, b, smoothstep(-aa, aa, c0.x));
	}
	return a;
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

#include "musculo.gdshaderinc"

#ifdef CLOTH
uniform sampler2D cloth_tex : filter_nearest, repeat_disable;
uniform int cloth_rows = 0;
uniform float cloth_on = 0.0;
#endif

void vertex() {
	float incha = musculo(CUSTOM0, CUSTOM1, musc_a, musc_b, musc_k);
	tenso = clamp(incha / 0.007, 0.0, 1.0);
	VERTEX += NORMAL * incha;
#ifdef ROSTO
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
#endif
#ifdef CLOTH
	if (cloth_on > 0.5) {
		ivec2 vc = ivec2(VERTEX_ID % 128, VERTEX_ID / 128);
		VERTEX = texelFetch(cloth_tex, vc, 0).xyz;
		NORMAL = texelFetch(cloth_tex, vc + ivec2(0, cloth_rows), 0).xyz;
	}
#endif
#ifdef CLOTH
	// a barra da camisa e a saia ficam por fora do calção: um tiquinho mais perto da câmera
	float over = UV2.y * (UV2.x > 1.5 ? 1.0 : (UV2.x < 0.5 ? smoothstep(0.30, 0.10, CUSTOM1.z) * step(CUSTOM0.z, 0.5) : 0.0));
	if (over > 0.0) {
		vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vp.xyz *= 1.0 - 0.035 * over / max(length(vp.xyz), 0.5);
		POSITION = PROJECTION_MATRIX * vp;
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
#endif
	c0 = CUSTOM0;
	c1 = CUSTOM1;
	suv = UV;
	cav = UV2.x;
}
