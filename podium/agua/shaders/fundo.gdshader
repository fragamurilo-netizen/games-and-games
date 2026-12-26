shader_type spatial;
// Fundo do mar e areia da praia: coral ou areia por baixo d'água, areia seca/molhada em cima,
// pegadas e sulcos por mapa de deformação, cáusticas do sol.
uniform sampler2D areia_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D areia_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D areia_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D molhada_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D molhada_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D espuma : filter_linear_mipmap, repeat_enable;
uniform sampler2D marca : filter_linear, repeat_disable;     // r: afundado (m, 0.5 = nada), g: umidade
uniform vec4 marca_area = vec4(0.0, 0.0, 0.0, 0.0);          // centro x,z, 1/tamanho
uniform sampler2D costa_tex : filter_linear, repeat_disable;
uniform float x0 = -256.0; uniform float dx = 1.0;
uniform vec3 tinta = vec3(1.0);
uniform float coral = 0.0;
uniform float t_mar = 0.0;
uniform sampler2D molha_tex : filter_linear, repeat_disable; // por x: até onde está úmido, até onde ainda escorre (m, /16)
uniform sampler2D pisada : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float chuva = 0.0;
uniform vec3 sol_dir = vec3(0.3, 0.6, -0.5);
varying vec3 w;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 u = (w.xz - marca_area.xy) * marca_area.z + 0.5;
	if (marca_area.z > 0.0 && u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0) VERTEX.y += (textureLod(marca, u, 0.0).r - 0.5) * 0.5;
}
float caus(vec2 p) {
	float a = texture(espuma, p * 0.21 + t_mar * vec2(0.021, 0.013)).r, b = texture(espuma, p * 0.27 - t_mar * vec2(0.017, 0.02) + 0.4).r;
	return pow(min(a, b), 3.0) * 3.2;
}
void fragment() {
	float zs = textureLod(costa_tex, vec2((w.x - x0) / (512.0 * dx), 0.5), 0.0).x;
	float s = w.z - zs;
	vec2 uv = w.xz / 3.1; float r = texture(ruido, w.xz / 43.0).r, r2 = texture(ruido, w.xz / 9.0).b;
	vec3 seca = mix(texture(areia_cor, uv).rgb, texture(areia_cor, uv.yx * 0.37 + 0.3).rgb, 0.4);
	vec3 mol = mix(texture(molhada_cor, uv).rgb, texture(molhada_cor, uv.yx * 0.41).rgb, 0.4);
	vec2 mo = texture(molha_tex, vec2((w.x - x0) / (512.0 * dx), 0.5)).rg * 16.0;
	float um = max(smoothstep(mo.x + 0.9 + (r - 0.5) * 1.6, mo.x - 0.5 + (r - 0.5) * 1.6, s), chuva * (0.82 + 0.18 * r2));
	// areia fofa pisoteada: acima da maré, mais marcada onde passa gente
	vec3 pz = texture(pisada, w.xz / 6.0).rgb, pz2 = texture(pisada, w.zx / 7.7 + 0.31).rgb;
	float gente = smoothstep(mo.x + 0.6, mo.x + 4.0, s) * smoothstep(0.24, 0.52, r + 0.16);
	vec3 ns = texture(areia_nor, uv).rgb * 2.0 - 1.0, nm = texture(molhada_nor, uv).rgb * 2.0 - 1.0;
	vec2 dn = mix(ns.xy * 0.9, nm.xy * 0.35, um);
	dn += ((pz.xy + pz2.xy) - 1.0) * vec2(-1.0, -1.0) * 1.5 * gente * (1.0 - um * 0.6);
	vec3 cor = mix(seca * vec3(1.12, 1.10, 1.06), mol * 0.62 * vec3(1.02, 1.0, 0.97), um) * tinta;
	cor *= 0.88 + 0.24 * r;
	cor *= mix(1.0, 0.66 + 0.68 * (pz.b + pz2.b) * 0.5, gente);
	float rug = mix(0.96, 0.62, um);
	// lâmina que ainda escorre: espelha o céu
	float filme = um * max(smoothstep(mo.y + 0.4, mo.y - 1.6, s + (r2 - 0.5) * 1.4), chuva * smoothstep(0.52, 0.68, r2 + r * 0.25) * 0.9);
	rug = mix(rug, 0.10, filme * 0.85); dn *= 1.0 - filme * 0.8;
	// pegadas
	vec2 u = (w.xz - marca_area.xy) * marca_area.z + 0.5;
	if (marca_area.z > 0.0 && u.x > 0.002 && u.x < 0.998 && u.y > 0.002 && u.y < 0.998) {
		float e = 1.0 / float(textureSize(marca, 0).x); float cel = e / marca_area.z;
		float a = texture(marca, u + vec2(e, 0.0)).r - texture(marca, u - vec2(e, 0.0)).r, b = texture(marca, u + vec2(0.0, e)).r - texture(marca, u - vec2(0.0, e)).r;
		vec2 g = vec2(a, b) * 0.5 / (2.0 * cel);
		dn -= g * 0.9;
		float fun = (texture(marca, u).r - 0.5) * 0.5;
		cor *= 1.0 + clamp(fun * 9.0, -0.38, 0.12);
	}
	if (w.y < 0.15) {
		float pr = smoothstep(0.15, -0.6, w.y);
		float rec = texture(ruido, w.xz / 17.0).g * 0.5 + texture(ruido, w.xz / 4.3).b * 0.5;
		vec3 cc = mix(vec3(0.10, 0.085, 0.055), vec3(0.42, 0.37, 0.25), smoothstep(0.35, 0.65, rec));
		cc = mix(cc, vec3(0.20, 0.12, 0.10), smoothstep(0.58, 0.72, texture(ruido, w.xz / 7.0 + 0.5).r) * 0.7);
		cc *= 0.6 + 0.8 * texture(espuma, w.xz / 2.6).b;
		float k = coral * smoothstep(0.30, 0.62, texture(ruido, w.xz / 61.0).b + coral * 0.35);
		cor = mix(cor, cc, k * pr);
		vec2 q = vec2(texture(ruido, w.xz / 4.3 + vec2(0.01, 0.0)).b, texture(ruido, w.xz / 4.3 + vec2(0.0, 0.01)).b) - texture(ruido, w.xz / 4.3).b;
		dn = mix(dn, q * 9.0, k * pr);
		float cz = caus(w.xz + sol_dir.xz * w.y) * exp(w.y * 0.16) * pr;
		EMISSION = cor * cz * 0.42 * max(sol_dir.y, 0.0);
	}
	ALBEDO = cor;
	ROUGHNESS = rug; SPECULAR = mix(0.3, 0.5, um) * smoothstep(-0.35, 0.02, w.y);
	vec3 n = normalize(NORMAL);
	vec3 T = normalize((VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz), B = normalize((VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	NORMAL = normalize(n + (T * dn.x + B * dn.y));
}
