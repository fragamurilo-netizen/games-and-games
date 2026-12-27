shader_type spatial;
#include "surface_filter.gdshaderinc"
// Piso inteiro da quadra de tênis num plano só: acrílico com areia fina, linhas desenhadas pela medida oficial (nunca serrilham nem
// brigam com o piso), desgaste onde se joga, marcas de sola e as marcas que a bola vai deixando na partida.
uniform vec3 quadra : source_color = vec3(0.12, 0.27, 0.52);
uniform vec3 fora : source_color = vec3(0.10, 0.33, 0.27);
uniform vec3 tinta : source_color = vec3(0.90, 0.91, 0.90);
uniform sampler2D relevo : filter_linear_mipmap_anisotropic, repeat_enable;   // R, G normal; B aspereza; A altura
uniform vec4 marcas[24];              // x, z, ângulo, força
uniform int n_marcas = 0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return n(p) * 0.55 + n(p * 2.17 + 7.1) * 0.28 + n(p * 4.6 + 3.3) * 0.17; }

// quanto do ponto a faixa [a, b] cobre, com a borda na largura do pixel
float faixa(float x, float a, float b, float w) {
	return stroke_coverage(x - 0.5 * (a + b), b - a, w);
}

void fragment() {
	vec2 p = wp.xz;
	vec2 w = max(fwidth(p), vec2(0.0004));
	float px = length(w);
	float mid = clamp(1.4 - px * 26.0, 0.0, 1.0);
	vec2 a = abs(p);

	// ---- cores de base: dentro das duplas e fora
	float dentro = faixa(a.x, -1.0, 5.485, w.x) * faixa(a.y, -1.0, 11.885, w.y);
	vec3 c = mix(fora, quadra, dentro);
	float r = 0.72;
	c *= 0.955 + 0.09 * fb(p * vec2(0.55, 0.11) + 4.0);           // passadas do rodo ao longo da quadra
	c *= 0.97 + 0.06 * fb(p * 0.9);
	c *= 1.0 + (h(floor(p * 420.0)) - 0.5) * 0.12 * resolved_detail(px, 420.0);

	// ---- onde mais se pisa: linha de fundo, centro e linha de saque, mais claro e mais liso
	float fundo = exp(-pow((a.y - 12.35) / 0.85, 2.0)) * exp(-pow(p.x / 3.1, 2.0));
	float meio = exp(-pow((a.y - 6.9) / 1.3, 2.0)) * exp(-pow(p.x / 3.4, 2.0)) * 0.35;
	float uso = clamp(fundo + meio, 0.0, 1.0) * (0.55 + 0.75 * fb(p * vec2(1.7, 2.9) + 11.0));
	c = mix(c, c * 1.10 + vec3(0.012), uso * 0.55);
	r -= 0.13 * uso;

	// ---- marcas de sola: arcos e riscos curtos, mais no fundo
	for (int k = 0; k < 2; k++) {
		float s = k == 0 ? 0.62 : 0.41;
		vec2 cl = floor(p / s + float(k) * 13.7);
		float ang = h(cl + 1.7) * 6.2832;
		vec2 lp = fract(p / s + float(k) * 13.7) - 0.5 - (vec2(h(cl + 3.7), h(cl + 8.1)) - 0.5) * 0.42;
		lp = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * lp * s;
		float risco = (1.0 - smoothstep(0.004, 0.017 + px * 0.6, abs(lp.y + lp.x * lp.x * 1.7))) * (1.0 - smoothstep(0.03, 0.13, abs(lp.x)));
		risco *= step(1.0 - 0.72 * clamp(uso + 0.10, 0.0, 1.0), h(cl + 21.0)) * mid;
		c *= 1.0 - 0.26 * risco;
		r -= 0.08 * risco;
	}
	// ---- marcas de bola antigas
	{
		vec2 cl = floor(p / 0.95);
		vec2 lp = (fract(p / 0.95) - 0.5 - (vec2(h(cl + 5.7), h(cl + 9.1)) - 0.5) * 0.6) * 0.95;
		float velha = (1.0 - smoothstep(0.018, 0.045, length(lp * vec2(1.0, 0.55)))) * step(0.66, h(cl + 31.0)) * dentro;
		c = mix(c, c * 1.16 + vec3(0.02), 0.32 * velha * mid);
	}
	// ---- marcas desta partida: feltro claro esfregado na direção da bola
	for (int k = 0; k < n_marcas; k++) {
		vec4 m = marcas[k];
		vec2 d = p - m.xy;
		if (dot(d, d) < 0.09) {
			float cs = cos(m.z); float sn = sin(m.z);
			vec2 q = vec2(d.x * cs - d.y * sn, d.x * sn + d.y * cs);
			float e = length(q * vec2(1.0, 0.42) / 0.033);
			float felt = 0.775 + 0.45 * (n(p * 260.0) - 0.5) * resolved_detail(px, 260.0);
			float cobre = (1.0 - smoothstep(0.62, 1.08 + px * 20.0, e)) * felt;
			c = mix(c, vec3(0.70, 0.76, 0.52), cobre * m.w);
			r += 0.12 * cobre * m.w;
		}
	}

	// ---- linhas: simples, duplas, saque, centro (5 cm) e fundo (10 cm), pela borda de fora
	float L = 0.0;
	float ate_fundo = faixa(a.y, -1.0, 11.885, w.y);
	L = max(L, faixa(a.x, 5.435, 5.485, w.x) * ate_fundo);
	L = max(L, faixa(a.x, 4.065, 4.115, w.x) * ate_fundo);
	L = max(L, faixa(a.y, 11.785, 11.885, w.y) * faixa(a.x, -1.0, 5.485, w.x));
	L = max(L, faixa(a.y, 6.35, 6.40, w.y) * faixa(a.x, -1.0, 4.115, w.x));
	float center = faixa(p.x, -0.025, 0.025, w.x);
	L = max(L, center * faixa(a.y, -1.0, 6.40, w.y));
	L = max(L, center * faixa(a.y, 11.685, 11.885, w.y));
	float rub = 0.5 + (n(p * 46.0) - 0.5) * resolved_detail(px, 46.0);
	float falha = 0.16 * smoothstep(0.5, 0.85, fb(p * 3.1 + 2.0)) + 0.22 * uso * rub * mid;
	float paint = 0.975 + 0.05 * (n(p * 90.0) - 0.5) * resolved_detail(px, 90.0);
	c = mix(c, tinta * paint, L * (1.0 - falha));
	r = mix(r, 0.62, L);

	// ---- areia do acrílico no relevo
	vec4 t1 = texture(relevo, p / 0.24);
	vec4 t2 = texture(relevo, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 0.41 + 0.37);
	t2.xy = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * (t2.xy - 0.5) + 0.5;
	vec4 t = mix(t1, t2, 0.5);
	c *= mix(1.0, 0.80 + 0.40 * t.a, 0.55 * mid);
	vec2 g = (t.xy * 2.0 - 1.0) * 0.42 * (1.0 - 0.35 * L) * clamp(1.5 - px * 40.0, 0.0, 1.0);
	// o piso nunca é um espelho plano: ondula milímetros ao longo de metros
	g += vec2(n(p * 0.7) - 0.5, n(p * 0.7 + 40.0) - 0.5) * 0.012;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = clamp(r + (t.b - 0.5) * 0.18, 0.05, 1.0);
	SPECULAR = 0.34;
}
