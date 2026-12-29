shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Cardume inteiro na placa de vídeo. Cada peixe é uma instância; a posição sai do lugar dele no cardume
// (INSTANCE_CUSTOM) e do caminho em roda que o cardume faz. Quem chega perto assusta.
// UV.x = do focinho (0) à cauda (1); UV.y = da barriga (0) ao dorso (1); UV2.x = 1 nas nadadeiras.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D espuma : filter_linear_mipmap, repeat_enable;
uniform vec3 centro = vec3(0.0);
uniform vec3 tamanho = vec3(2.0, 0.8, 3.0);   // largura, altura e comprimento do cardume (m)
uniform float raio = 9.0;
uniform float sentido = 1.0;
uniform float veloc = 0.9;
uniform float comp = 0.22;
uniform float t = 0.0;
uniform vec3 susto = vec3(0.0, -999.0, 0.0);
uniform vec3 cor_a = vec3(0.8, 0.75, 0.2);
uniform vec3 cor_b = vec3(0.03, 0.03, 0.04);
uniform vec3 cor_c = vec3(0.75, 0.78, 0.76);
uniform int desenho = 0;      // 0 barras, 1 liso de dorso escuro, 2 mancha e cauda amarela, 3 escamas coloridas
uniform vec3 sol_dir = vec3(0.3, 0.6, -0.5);
varying vec3 v_o; varying vec3 w; varying float v_n; varying float v_sorte;

vec3 lugar(vec4 c, float tt, out vec3 rumo) {
	float lag = c.z * tamanho.z + 0.5 * sin(tt * 0.31 + c.w * 40.0);
	float r = raio + c.x * tamanho.x + 0.35 * sin(tt * 0.43 + c.w * 23.0) + 1.6 * sin(tt * 0.11 + lag * 0.10);
	float a = sentido * (veloc * tt - lag) / raio;
	vec3 p = centro + vec3(cos(a) * r, c.y * tamanho.y + 0.18 * sin(tt * 0.6 + c.w * 31.0) + 0.5 * sin(a * 2.0), sin(a) * r);
	rumo = normalize(vec3(-sin(a), 0.0, cos(a)) * sentido);
	return p;
}

void vertex() {
	v_o = VERTEX; v_n = UV2.x; v_sorte = INSTANCE_CUSTOM.w;
	vec3 f; vec3 p = lugar(INSTANCE_CUSTOM, t, f);
	vec3 d = p - susto; float q = length(d);
	float medo = smoothstep(3.4, 0.6, q);
	p += normalize(d + vec3(0.0, 0.15, 0.001)) * medo * 2.0;
	f = normalize(f + normalize(d + 0.001) * medo * 1.4);
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f)); vec3 u = cross(f, r);
	float s = 0.72 + 0.56 * fract(INSTANCE_CUSTOM.w * 7.31);
	float k = clamp(UV.x, 0.0, 1.1);
	float bate = (3.0 + 4.0 * medo) * veloc / max(comp, 0.1) * 1.3;
	vec3 v = VERTEX; v.x += comp * 0.11 * k * k * sin(k * 4.2 - t * bate + INSTANCE_CUSTOM.w * 50.0);
	w = p + (r * v.x + u * v.y + f * v.z) * s;
	VERTEX = w; NORMAL = normalize(r * NORMAL.x + u * NORMAL.y + f * NORMAL.z);
}

float caus(vec2 p) {
	float a = texture(espuma, p * 0.21 + t * vec2(0.021, 0.013)).r, b = texture(espuma, p * 0.27 - t * vec2(0.017, 0.02) + 0.4).r;
	return pow(min(a, b), 3.0) * 3.2;
}

void fragment() {
	float u = UV.x, v = UV.y;
	float n = texture(ruido, v_o.zy * 6.0 / comp * 0.1 + v_sorte).r;
	vec3 c = cor_a;
	if (desenho == 0) {
		c = mix(cor_c, cor_a, smoothstep(0.35, 0.75, v));
		float b = 0.0;
		for (int i = 0; i < 5; i++) b = max(b, smoothstep(0.036, 0.024, abs(u - 0.20 - float(i) * 0.145)));
		c = mix(c, cor_b, b * step(v_n, 0.5));
	} else if (desenho == 1) {
		c = mix(cor_c, cor_a, smoothstep(0.42, 0.72, v));
		c = mix(c, cor_b, smoothstep(0.86, 0.98, u) * 0.6);
	} else if (desenho == 2) {
		float m = smoothstep(0.04, 0.0, abs(length(vec2((u - 0.48) * 1.0, (v - 0.62) * 0.55)) - 0.17) - 0.045);
		c = mix(cor_a, cor_b, m * step(v_n, 0.5));
		c = mix(c, cor_c, smoothstep(0.80, 0.86, u));
	} else {
		float e = texture(ruido, vec2(u * 6.0, v * 3.0)).g;
		c = mix(cor_a, cor_c, smoothstep(0.55, 0.15, v) * 0.8 + 0.25 * e);
		c = mix(c, cor_b, smoothstep(0.5, 0.7, texture(ruido, vec2(u * 1.3, v + 0.2)).r) * 0.5);
	}
	float ol = length(vec2(u - 0.115, (v - 0.60) * 0.30));
	if (v_n < 0.5) { c = mix(c, vec3(0.9), smoothstep(0.034, 0.030, ol)); c = mix(c, vec3(0.01), smoothstep(0.023, 0.019, ol)); }
	c = pow(c, vec3(1.8)) * (0.85 + 0.3 * n);
	float luz = clamp(NORMAL.y, 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 0.30; SPECULAR = 0.6;
	EMISSION = c * caus(w.xz + sol_dir.xz * w.y) * exp(min(w.y, 0.0) * 0.16) * 0.34 * (0.35 + 0.65 * luz) * max(sol_dir.y, 0.0);
}
