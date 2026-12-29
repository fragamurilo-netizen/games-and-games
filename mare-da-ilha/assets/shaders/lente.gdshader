shader_type canvas_item;
// Vidro da câmera: gotas paradas e escorrendo, lâmina d'água quando sai do mergulho, e debaixo
// d'água a cor, o borrão e os feixes de luz.
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float gotas = 0.0;
uniform float lamina = 0.0;
uniform float fundo = 0.0;
uniform vec2 sol_uv = vec2(0.5, -0.2);
uniform vec3 cor_agua = vec3(0.1, 0.4, 0.45);
uniform float quando = 0.0;
uniform float escuro = 0.0;     // apagão (fôlego no fim)
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
vec3 h3(vec2 p) { return fract(sin(vec3(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)))) * 43758.5453); }
vec3 parada(vec2 uv, float n, float dens) {
	vec2 g = uv * n; vec2 c = floor(g); vec3 h = h3(c); vec2 f = fract(g) - 0.5 - (h.xy - 0.5) * 0.6;
	float vive = fract(quando * 0.05 * (0.5 + h.z) + h.x); float r = 0.24 * h.z * smoothstep(0.0, 0.1, vive) * smoothstep(1.0, 0.7, vive);
	f.y *= 0.86; float d = length(f); float k = step(1.0 - dens, h3(c + 7.0).x);
	float m = smoothstep(r, r * 0.72, d) * k * step(0.03, r);
	return vec3(f / max(r, 1e-3) * m, m);
}
vec3 corre(vec2 uv, float dens) {
	vec2 g = vec2(uv.x * 14.0, uv.y * 1.6); float c = floor(g.x); vec3 h = h3(vec2(c, 3.0));
	float t = quando * (0.12 + 0.16 * h.x) + h.y; float n = floor(t); t = fract(t);
	float k = step(1.0 - dens, h3(vec2(c, n)).z);
	float y = pow(t, 1.8) * 2.0 - 0.2 + sin(t * 40.0) * 0.008; float x = (h3(vec2(c, n + 5.0)).x - 0.5) * 0.5 + sin(uv.y * 23.0 + h.z * 9.0) * 0.06;
	vec2 f = vec2(fract(g.x) - 0.5 - x, (uv.y - y) * 9.0);
	float d = length(vec2(f.x, f.y * 0.8)); float m = smoothstep(0.13, 0.08, d) * k;
	float rastro = smoothstep(0.05, 0.0, abs(f.x)) * step(uv.y, y) * smoothstep(y - 0.35, y, uv.y) * k * 0.5;
	return vec3(vec2(f.x, f.y) * 7.0 * m + vec2(f.x * 12.0, 0.0) * rastro, max(m, rastro * 0.6));
}
void fragment() {
	vec2 a = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 uv = SCREEN_UV; vec2 p = uv * a;
	vec2 des = vec2(0.0); float m = 0.0;
	if (gotas > 0.01) {
		vec3 q = parada(p, 9.0, gotas * 0.35) + parada(p + 3.3, 21.0, gotas * 0.35) + corre(p, gotas * 0.45);
		des -= q.xy * 0.045; m = clamp(q.z, 0.0, 1.0);
	}
	float bor = 0.0;
	if (lamina > 0.01) {
		float w = texture(ruido, vec2(p.x * 0.6, p.y * 0.35 + quando * 0.45)).r - 0.5, w2 = texture(ruido, vec2(p.x * 1.7 + 0.4, p.y * 0.8 + quando * 0.8)).g - 0.5;
		float corte = smoothstep(1.0 - lamina * 1.3 + w * 0.6, 1.25 - lamina * 1.3 + w * 0.6, uv.y);
		des += vec2(w * 0.05 + w2 * 0.03, w2 * 0.05) * lamina * (0.35 + corte); bor += lamina * 1.6 * (0.4 + corte);
	}
	if (fundo > 0.01) {
		des += vec2(sin(p.y * 9.0 + quando * 1.7), cos(p.x * 8.0 + quando * 1.3)) * 0.0022 * fundo;
		bor += fundo * 0.55 * smoothstep(0.15, 0.75, length((uv - 0.5) * a));
	}
	vec2 u = clamp(uv + des, 0.001, 0.999);
	vec3 c = textureLod(tela, u, bor + m * 0.4).rgb;
	if (m > 0.0) c = mix(c, c * 1.12 + 0.02, m * 0.7);
	if (fundo > 0.01) {
		vec2 s = (uv - sol_uv) * a; float an = atan(s.x, s.y);
		float f = texture(ruido, vec2(an * 0.9 + quando * 0.012, quando * 0.02)).r * texture(ruido, vec2(an * 2.3 - quando * 0.017, 0.4)).g;
		c += cor_agua * smoothstep(0.20, 0.52, f) * exp(-length(s) * 1.7) * 0.9 * fundo;
		c = mix(c, cor_agua * dot(c, vec3(0.4, 0.5, 0.1)) * 1.8, 0.18 * fundo);
		c *= 1.0 - 0.35 * fundo * smoothstep(0.35, 0.95, length((uv - 0.5) * a));
	}
	c *= 1.0 - escuro * smoothstep(0.75 - escuro * 0.75, 1.05 - escuro * 0.6, length((uv - 0.5) * a) + escuro * 0.3);
	COLOR = vec4(c, 1.0);
}
