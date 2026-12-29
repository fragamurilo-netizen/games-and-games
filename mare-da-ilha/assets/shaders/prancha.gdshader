shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Prancha: resina brilhante no fundo, parafina fosca no deck, longarina, arte e deck antiderrapante.
uniform vec4 cor1 : source_color = vec4(0.95, 0.94, 0.91, 1.0);
uniform vec4 cor2 : source_color = vec4(0.88, 0.34, 0.17, 1.0);
uniform vec4 cor3 : source_color = vec4(0.08, 0.2, 0.31, 1.0);
uniform vec4 pad_cor : source_color = vec4(0.1, 0.1, 0.11, 1.0);
uniform int desenho = 1;   // 0 lisa, 1 faixas, 2 bico pintado, 3 raios de sol, 4 respingos, 5 degradê, 6 xadrez, 7 onda, 8 flor
uniform bool pad_frente = false;
uniform float comp = 1.83;
uniform float molhada = 0.0;
uniform int numero = 0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 pl;
void vertex() { pl = VERTEX; }
float h12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	bool deck = UV2.x > 0.5;
	float u = UV.y; float x = pl.x; float z = pl.z;
	float aa = max(fwidth(x), fwidth(z)) * 0.8 + 0.0004;
	vec3 c = cor1.rgb;
	float n1 = texture(ruido, pl.xz * 1.3).r;
	if (desenho == 1) {
		float d = z - 0.10 + x * 1.1;
		c = mix(c, cor2.rgb, smoothstep(aa, -aa, abs(d) - 0.055));
		c = mix(c, cor3.rgb, smoothstep(aa, -aa, abs(d - 0.105) - 0.022));
	} else if (desenho == 2) {
		float b = z - comp * 0.20 - abs(x) * 0.9;
		c = mix(c, cor2.rgb, smoothstep(-aa, aa, b));
		c = mix(c, cor3.rgb, smoothstep(aa, -aa, abs(b + 0.02) - 0.010));
		c = mix(c, cor2.rgb, smoothstep(aa, -aa, z + comp * 0.36 + abs(x) * 0.6));
	} else if (desenho == 3) {
		vec2 q = vec2(x, z + comp * 0.22); float a = atan(q.x, q.y); float r = length(q);
		float ra = smoothstep(-0.03, 0.03, sin(a * 11.0));
		c = mix(c, cor2.rgb, ra * smoothstep(0.10, 0.10 + aa, r) * step(0.0, q.y + 0.2));
		c = mix(c, cor3.rgb, smoothstep(0.09 + aa, 0.09, r));
	} else if (desenho == 4) {
		float s = texture(ruido, pl.xz * vec2(0.9, 0.5) + 0.3).b; float s2 = texture(ruido, pl.xz * 2.6).g;
		c = mix(c, cor2.rgb, smoothstep(0.56, 0.58, s * 0.7 + s2 * 0.3));
		c = mix(c, cor3.rgb, smoothstep(0.60, 0.62, s2 * 0.6 + (1.0 - s) * 0.4));
	} else if (desenho == 5) {
		c = mix(cor3.rgb, cor2.rgb, smoothstep(0.05, 0.55, u + (n1 - 0.5) * 0.12)); c = mix(c, cor1.rgb, smoothstep(0.5, 0.95, u + (n1 - 0.5) * 0.12));
	} else if (desenho == 6) {
		vec2 q = floor(vec2(x, z) / 0.045); float k = mod(q.x + q.y, 2.0);
		c = mix(c, mix(cor2.rgb, cor3.rgb, k), step(0.30, u) * step(u, 0.52));
	} else if (desenho == 7) {
		for (int i = 0; i < 4; i++) { float w = z + 0.05 - float(i) * 0.075 + 0.045 * sin(x * 22.0 + float(i) * 0.9); c = mix(c, i % 2 == 0 ? cor2.rgb : cor3.rgb, smoothstep(aa, -aa, abs(w) - 0.018)); }
	} else if (desenho == 8) {
		for (int i = 0; i < 5; i++) {
			vec2 ct = vec2(h12(vec2(float(i), 1.0)) - 0.5, h12(vec2(float(i), 2.0)) - 0.5) * vec2(0.34, comp * 0.75); vec2 q = vec2(x, z) - ct;
			float a = atan(q.y, q.x) + float(i); float r = length(q); float pet = 0.055 + 0.035 * abs(cos(a * 2.5));
			c = mix(c, i % 2 == 0 ? cor2.rgb : cor3.rgb, smoothstep(aa, -aa, r - pet)); c = mix(c, cor1.rgb, smoothstep(aa, -aa, r - 0.014));
		}
	}
	// longarina de madeira
	c = mix(c, vec3(0.42, 0.27, 0.13), smoothstep(aa, -aa, abs(x) - 0.0022) * 0.75);
	// borda com friso
	float fr = smoothstep(0.012, 0.0, abs(UV2.y - 0.40) - 0.02);
	c = mix(c, cor3.rgb, fr * 0.0);
	float ro = 0.10; float sp = 0.5; vec3 nm = vec3(0.5, 0.5, 1.0);
	if (deck) {
		// parafina: camada fosca com bolinhas, mais grossa onde os pés pisam
		float cera = smoothstep(0.88, 0.70, u) * (0.55 + 0.45 * n1) * smoothstep(0.25, 0.20, abs(x));
		vec2 bq = pl.xz * 170.0; float bo = smoothstep(0.42, 0.12, length(fract(bq) - 0.5)) * h12(floor(bq));
		ro = mix(ro, 0.62, cera); sp = mix(sp, 0.35, cera); c = mix(c, vec3(0.86, 0.85, 0.80), cera * (0.16 + 0.16 * bo));
		// deck de borracha atrás
		float zr = z + comp * 0.5;
		float pad = step(0.045, zr) * step(zr, 0.335) * step(abs(x), 0.135 + 0.02 * sin(zr * 9.0));
		if (pad_frente) pad = max(pad, step(comp * 0.42, zr) * step(zr, comp * 0.66) * step(abs(x), 0.15));
		float vinco = smoothstep(0.0016, 0.0006, abs(abs(x) - 0.045)) + smoothstep(0.0016, 0.0006, abs(mod(zr, 0.0967) - 0.045));
		vec2 lq = fract(pl.xz * 220.0) - 0.5; float los = smoothstep(0.5, 0.2, abs(lq.x) + abs(lq.y));
		c = mix(c, pad_cor.rgb * (0.55 + 0.45 * los) * (1.0 - 0.6 * clamp(vinco, 0.0, 1.0)), pad); ro = mix(ro, 0.88, pad); sp = mix(sp, 0.2, pad);
	}
	// marquinhas de uso
	c *= 0.965 + 0.07 * texture(ruido, pl.xz * 5.0).g;
	ro = mix(ro, min(ro, 0.09), molhada * 0.75); c *= 1.0 - 0.10 * molhada * (deck ? 1.0 : 0.3);
	if (molhada > 0.01) {
		vec2 gq = pl.xz * 85.0; vec2 gc = floor(gq); vec2 gf = fract(gq) - 0.5; float gr = h12(gc);
		float g = smoothstep(0.10 + 0.25 * gr, 0.0, length(gf)) * step(0.55, gr) * molhada;
		nm.xy += gf * g * 1.2; ro = mix(ro, 0.04, g);
	}
	ALBEDO = c; ROUGHNESS = ro; SPECULAR = sp; CLEARCOAT = deck ? 0.2 : 0.8; CLEARCOAT_ROUGHNESS = 0.06; NORMAL_MAP = nm; NORMAL_MAP_DEPTH = 0.8;
}
