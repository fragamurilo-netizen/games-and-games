// Gramado: cor, faixas de corte e desgaste, usados pelo piso (floor.gdshader) e pelas cascas da grama 3D
// (grama3d.gdshader), para as duas camadas baterem na cor e emendarem ao longe.
#include "surface_filter.gdshaderinc"
uniform int kind = 0;
uniform vec3 col : source_color = vec3(0.5);
uniform vec3 col2 : source_color = vec3(0.4);
uniform float scale = 1.0;
uniform vec2 dir = vec2(1.0, 0.0);
uniform int corte = 0;                // 0 faixas, 1 xadrez, 2 sem faixa
uniform float alt = 0.0;              // altura da grama 3D em metros (0 = só textura)
uniform float cel = 0.012;            // tamanho da touceira em metros
uniform vec4 gasto[6];                // áreas gastas: x, z, raio em x, raio em z
uniform int gasto_n = 0;
uniform vec2 match_area = vec2(0.0);
uniform sampler2D field_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 furo = vec4(0.0);        // buraco retangular no piso (caixa de areia): x0, z0, x1, z1
float h(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) * 1.7); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.3); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return 0.55 * n(p) + 0.3 * n(p * 2.1 + 3.0) + 0.15 * n(p * 4.3 + 9.0); }
// A grade vive no terreno. A cobertura do pixel escolhe o filtro,
// inclusive nas cascas em que os vizinhos já podem ter sido descartados.
float patch_noise(vec2 p, float spread) {
	vec2 f = fract(p);
	vec2 uv = floor(p) + f * f * (3.0 - 2.0 * f) + 0.5;
	return textureLod(field_noise, uv / 256.0, log2(max(1.0, spread))).r;
}
float field_mix(vec2 p, float spread) {
	return 0.55 * patch_noise(p, spread) + 0.30 * patch_noise(p * 2.1 + 3.0, spread * 2.1)
		+ 0.15 * patch_noise(p * 4.3 + 9.0, spread * 4.3);
}
// Faixa do cortador: 0 ou 1, alternando a cada 5,25 m (como no gramado de estádio).
float turf_stripe(vec2 p) {
	if (corte == 2) { return 0.5; }
	float s = dot(p, dir) / (5.25 * scale);
	float w = max(0.00001, 0.5 * fwidth(s));
	float a = smoothstep(0.25 - w, 0.25 + w, abs(fract(s * 0.5) - 0.5));
	if (corte == 1) {
		float s2 = dot(p, vec2(-dir.y, dir.x)) / (5.25 * scale);
		float w2 = max(0.00001, 0.5 * fwidth(s2));
		float b = smoothstep(0.25 - w2, 0.25 + w2, abs(fract(s2 * 0.5) - 0.5));
		a = a + b - 2.0 * a * b;
	}
	// A câmera de campo vê simultaneamente a cor e o brilho direcional
	// da folha. Atenuar o desvio em torno da média também reduz o salto
	// na normal da faixa, sem mudar sua largura nem os detalhes do tufo.
	return match_area.x > 0.0 ? mix(0.5, a, 0.62) : a;
}
// Quanto a grama está gasta no ponto (0 inteira, 1 terra aparecendo).
float turf_wear(vec2 p) {
	float w = 0.0;
	for (int i = 0; i < gasto_n; i++) {
		vec2 d = (p - gasto[i].xy) / gasto[i].zw;
		w = max(w, 1.0 - smoothstep(0.3, 1.0, length(d)));
	}
	if (w > 0.0) { w = smoothstep(0.22, 0.8, w * (0.3 + 1.1 * fb(p * 0.9 + 7.0))); }
	return w;
}
// A faixa de segurança recebe o corte de contorno, contínuo, separado do
// corte de jogo. Desgaste leve e irregular nos corredores e junto aos gols.
vec3 match_grass(vec3 c, vec2 p, float st) {
	if (match_area.x <= 0.0) { return c; }
	vec2 inside = match_area - abs(p);
	float side = min(inside.x, inside.y);
	float margin = 1.0 - smoothstep(-0.62, -0.22, side);
	vec3 outside = mix(col, col2, 0.35 - 0.17 * smoothstep(1.5, 2.0, -side));
	float slope = clamp(c.g / max(mix(col, col2, mix(0.5, st, 0.63)).g, 0.01), 0.70, 1.23);
	c = mix(c, outside * slope, margin * 0.94);
	float run = 1.0 - smoothstep(1.0, 8.5, abs(inside.x - 4.2));
	float goal = (1.0 - smoothstep(3.0, 7.0, abs(p.x))) * (1.0 - smoothstep(0.4, 4.4, inside.y));
	float traffic = max(goal, 0.52 * run) * (1.0 - margin);
	float variation = patch_noise(p * vec2(1.6, 0.35) + 42.0, 1.0);
	return c * mix(vec3(1.0), vec3(1.34, 0.91, 0.72), traffic * (0.34 + 0.66 * variation));
}
vec3 turf_col(vec2 p, float st, float wear, float near, float mid, float span) {
	vec3 c;
	if (kind == 9) {
		// capim solto: manchas de dezenas de metros, mais secas nas partes altas, trevo escuro nas úmidas e tufos por cima.
		// Sem elas o campo vira um tapete de uma cor só visto do alto.
		float larga = fb(p * 0.021 + 5.0);
		float media = fb(p * 0.087 + 1.7);
		float miuda = fb(p * 0.43 + 9.1);
		c = mix(col, col2, fb(p * 0.12));
		float seco = smoothstep(0.50, 0.68, larga * 0.52 + media * 0.34 + miuda * 0.22);
		float luz = dot(c, vec3(0.30, 0.59, 0.11));
		c = mix(c, luz * vec3(1.62, 1.30, 0.58), seco * 0.58);
		float trevo = smoothstep(0.54, 0.70, fb(p * 0.047 + 31.0) * 0.62 + miuda * 0.40) * (1.0 - seco);
		c = mix(c, c * vec3(0.62, 0.84, 0.66), trevo * 0.72);
		c *= 0.80 + 0.40 * fb(p * 1.7);
		c *= 1.0 + (n(p * vec2(5.2, 5.6) + 3.0) - 0.5) * 0.30 * mid;
		c *= 1.0 + (n(p * vec2(70.0, 70.0)) - 0.5) * 0.6 * near;
	} else {
		// Faixas na direção de corte, com sobreposição dos rolos,
		// falhas de irrigação e variação de vigor que persistem no plano geral.
		float row = dot(p, dir);
		float line = dot(p, vec2(-dir.y, dir.x));
		float roller = patch_noise(vec2(row * 1.4, line * 0.048) + 17.0, span * 1.4);
		float vigor = patch_noise(p * 0.27 + 11.5, span * 0.27) * 0.58 + patch_noise(p * 1.6 + 2.7, span * 1.6) * 0.42;
		float pitch = (corte == 2 ? 0.0 : 0.10) * (roller - 0.5);
		c = mix(col, col2, mix(0.5, st, 0.63) + pitch);
		c *= mix(vec3(1.10, 0.87, 0.78), vec3(0.85, 1.12, 1.18), vigor);
		c *= 0.94 + 0.12 * roller;
		c *= 0.93 + 0.14 * field_mix(p * 0.6, span * 0.6);
		// manchas largas de tom (adubo, sombra de nuvem passada, rega desigual) para não virar verde liso ao longe
		float irrigation = field_mix(p * 0.045 + 13.0, span * 0.045);
		c *= 0.91 + 0.18 * irrigation;
		float dry = smoothstep(0.42, 0.68, 0.58 * (1.0 - irrigation) + 0.42 * (1.0 - vigor));
		c *= mix(vec3(0.97, 1.01, 1.06), vec3(1.15, 1.0, 0.86), dry);
		if (near > 0.0) {
			float bl = patch_noise(p * vec2(140.0, 60.0), span * 140.0) * 0.6 + patch_noise(p * vec2(60.0, 150.0), span * 150.0) * 0.4;
			c *= 1.0 + (bl - 0.5) * 0.95 * near;
		}
		// A variação dos tufos se dissolve antes de virar ruído na câmera alta.
		c *= 1.0 + (patch_noise(p * 4.6 + 21.0, span * 4.6) - 0.5) * (0.20 * resolved_detail(span, 4.6));
		c = match_grass(c, p, st);
		if (mid > 0.0) {
			c *= 1.0 + (patch_noise(p * 14.0, span * 14.0) - 0.5) * 0.36 * mid;
			c = mix(c, c * vec3(1.18, 1.08, 0.7), 0.35 * smoothstep(0.55, 0.8, field_mix(p * 0.9 + 4.0, span * 0.9)) * mid);
		}
	}
	if (wear > 0.0) {
		// grama rala e amarelada; só no miolo aparece a terra, em manchas
		vec3 dirt = mix(vec3(0.17, 0.14, 0.06), vec3(0.25, 0.21, 0.09), n(p * 9.0));
		float bare = smoothstep(0.5, 1.0, wear) * smoothstep(0.3, 0.6, fb(p * 3.1 + 11.0));
		c = mix(c, mix(c * vec3(1.24, 1.05, 0.6), dirt, bare * 0.75), wear * 0.8);
	}
	return c;
}
// Brilho das faixas de corte pelo ângulo: o cortador deita as lâminas de uma faixa para um lado e as da vizinha
// para o outro. Olhando a favor da lâmina deitada, ela reflete o céu (faixa clara); contra, mostra a sombra entre as
// lâminas (faixa escura). Por isso as faixas trocam de tom quando a câmera passa para o outro lado do campo.
float turf_lean(vec2 p, float st, vec2 cam) {
	if (corte == 2 || kind == 9) { return 1.0; }
	vec2 v = p - cam;
	float l = length(v);
	vec2 vd = v / max(l, 0.001);
	float s = st * 2.0 - 1.0;
	float a = dot(vd, dir);
	if (corte == 1) { a = a * 0.6 + dot(vd, vec2(-dir.y, dir.x)) * 0.4; }
	// de cima (perto da câmera, olhando para baixo) quase não muda; rasante, muda muito
	float k = 0.14 * smoothstep(1.0, 14.0, l);
	return 1.0 - k * s * a;
}
// Cada casca se recolhe antes de um pixel cobrir uma touceira inteira.
float turf_vis(float px, float c) { return 1.0 - smoothstep(0.32 * c, 1.10 * c, px); }
