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
uniform sampler2D marca : filter_linear, repeat_disable;     // afundado, em metros (Areia)
uniform vec4 marca_area = vec4(0.0, 0.0, 0.0, 0.0);          // centro x,z, 1/tamanho
uniform sampler2D costa_tex : filter_linear, repeat_disable;
uniform float x0 = -256.0; uniform float dx = 1.0;
uniform vec3 tinta = vec3(1.0);
uniform float coral = 0.0;
uniform float t_mar = 0.0;
uniform float mar_aberto = 0.0;
uniform float fino = 0.0;                                    // 1 = malha fina em volta da câmera
uniform vec4 janela = vec4(0.0);                             // centro x,z da malha fina, meia-largura, ligada
uniform float chuva = 0.0;
uniform vec3 sol_dir = vec3(0.3, 0.6, -0.5);
uniform float dia = 1.0;                  // 0 com o sol abaixo do horizonte (sol_dir vira a lua)
#include "res://assets/shaders/praia.gdshaderinc"
#include "res://assets/shaders/gramado.gdshaderinc"
varying vec3 w;
vec4 da_costa(float x) { return textureLod(costa_tex, vec2((x - x0) / (512.0 * dx), 0.5), 0.0); }
float altura(vec2 p, vec4 c) {
	float s = p.y - c.x;
	if (s >= 0.0) return areia_lisa(p.x, s);
	float q = -s / max(c.x - c.y, 8.0);
	return -areia_num.z * mix(pow(q, 0.8), min(q * 5.0, 1.0) * 0.55 + 0.45 * smoothstep(0.55, 1.0, q), areia_num.w);
}
bool na_marca(vec2 u) { return marca_area.w > 0.5 && u.x > 0.004 && u.x < 0.996 && u.y > 0.004 && u.y < 0.996; }
void vertex() {
	if (fino > 0.5) {
		vec2 p = VERTEX.xz + janela.xy;
		vec4 c = da_costa(p.x);
		float s = p.y - c.x, h = altura(p, c);
		NORMAL = normalize(vec3(h - altura(p + vec2(0.3, 0.0), da_costa(p.x + 0.3)), 0.3, h - altura(p + vec2(0.0, 0.3), c)));
		float longe = max(abs(VERTEX.x), abs(VERTEX.z));
		if (s >= 0.0) h += areia_miuda(p, s, clamp(log2(max(longe - 3.0, 0.1) * 0.9), 0.0, 6.0)) ;
		vec2 u = (p - marca_area.xy) * marca_area.z + 0.5;
		if (na_marca(u)) h += textureLod(marca, u, 0.0).r;
		VERTEX = vec3(p.x, h, p.y);
	}
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float caus(vec2 p) {
	float a = texture(espuma, p * 0.21 + t_mar * vec2(0.021, 0.013)).r, b = texture(espuma, p * 0.27 - t_mar * vec2(0.017, 0.02) + 0.4).r;
	return pow(min(a, b), 3.0) * 3.2;
}
vec3 h33(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
void fragment() {
	float zs = da_costa(w.x).x;
	float s = w.z - zs;
	float dist = length(VERTEX);
	bool praia = mar_aberto < 0.5;
	// as duas malhas nunca aparecem no mesmo lugar
	vec2 jd = abs(w.xz - janela.xy);
	bool dentro = janela.w > 0.5 && max(jd.x, jd.y) < janela.z - 0.6 && s < 44.0 && s > -8.0 && abs(w.x) < 190.0;
	if (fino > 0.5 ? !dentro : dentro) discard;
	vec2 uv = w.xz / 2.3; float r = texture(ruido, w.xz / 43.0).r, r2 = texture(ruido, w.xz / 9.0).b;
	vec3 seca = mix(texture(areia_cor, uv).rgb, texture(areia_cor, uv.yx * 0.37 + 0.3).rgb, 0.4);
	vec3 mol = mix(texture(molhada_cor, uv).rgb, texture(molhada_cor, uv.yx * 0.41).rgb, 0.4);
	vec4 vq = vec4(0.0, 1.0, 0.0, 0.0), vp = vec4(0.0);
	if (praia) {
		vec2 uvv = uv_varrido(w.x, s);
		// contorno da umidade recortado pelo grão, não pela malha da simulação
		vec2 jog = (texture(ruido, w.xz / 3.1).rg - 0.5) * 0.9;
		vq = texture(varrido_q, uvv + jog * varrido_faixa.zw); vp = texture(varrido_p, uvv);
		vq *= smoothstep(26.0, 25.0, s) ; vq.g = max(vq.g, smoothstep(-9.0, -12.0, s));
	}
	float um = max(smoothstep(0.12, 0.85, vq.g + (r2 - 0.5) * 0.25), chuva * (0.82 + 0.18 * r2));
	float fofa = praia ? areia_fofa(s) : 0.0;
	vec3 ns = texture(areia_nor, uv).rgb * 2.0 - 1.0, nm = texture(molhada_nor, uv).rgb * 2.0 - 1.0;
	vec3 nd = texture(areia_nor, uv * 4.7 + 0.21).rgb * 2.0 - 1.0;
	float perto = smoothstep(9.0, 1.5, dist);
	vec2 dn = mix(ns.xy * 0.55 + nd.xy * 0.5 * perto, nm.xy * 0.30 + nd.xy * 0.16 * perto, um);
	vec3 cor = mix(seca * vec3(1.10, 1.08, 1.05), mol * 0.60 * vec3(1.02, 1.0, 0.97), um) * tinta;
	cor *= 0.90 + 0.20 * r;
	float rug = mix(0.96, 0.60, um);
	// relevo: monte, pegada velha, marola de vento e recorte da ressaca
	float cava = 0.0;
	if (praia && s > 0.0) {
		vec2 ur = w.xz / 25.6; float e = 0.025 / 25.6;
		vec4 rx = texture(relevo_t, ur + vec2(e, 0.0)) - texture(relevo_t, ur - vec2(e, 0.0)), rz = texture(relevo_t, ur + vec2(0.0, e)) - texture(relevo_t, ur - vec2(0.0, e));
		float batida = 0.35 * (1.0 - fofa) * smoothstep(0.0, 2.0, s);
		vec2 g = (vec2(rx.r, rz.r) * fofa + vec2(rx.g, rz.g) * batida) / 0.05;
		dn -= g * 1.05;
		float hr = texture(relevo_t, ur).r, hm = textureLod(relevo_t, ur, 5.0).r;
		cava = clamp((hr - hm) * 14.0, -1.0, 0.6) * fofa;
		cor *= 1.0 + 0.24 * cava;
	}
	// grão: cor de cada grão e o brilho do quartzo
	if (dist < 7.0) {
		float kg = smoothstep(7.0, 1.0, dist) * mix(0.45, 1.0, dia);
		vec3 a = h33(vec3(floor(w.xz * 620.0), 1.0)), b = h33(vec3(floor(w.xz * 260.0) + 7.0, 3.0));
		cor *= 1.0 + kg * ((a.x - 0.5) * 0.34 + (b.x - 0.5) * 0.22) * mix(1.0, 0.6, um);
		cor = mix(cor, cor * vec3(0.42, 0.38, 0.36), step(0.965, b.y) * kg * 0.75);
		cor = mix(cor, vec3(0.95, 0.92, 0.86) * dot(cor, vec3(0.5)), step(0.978, b.z) * kg * 0.7);
	}
	// conchinha, alga e graveto na linha da maré alta
	if (praia) {
		float faixa = exp(-qd((s - linha_alta - 0.5 - (texture(ruido, w.xz / 23.0).r - 0.5) * 2.2) / 0.38));
		// três tamanhos de caco espalhados, juntos na linha da ressaca e raros no resto
		if (dist < 16.0) for (int k = 0; k < 3; k++) {
			float tc = k == 0 ? 0.16 : k == 1 ? 0.07 : 0.032;
			vec2 g = floor(w.xz / tc);
			vec3 a = h33(vec3(g, float(k) * 3.0 + 1.0)), b = h33(vec3(g + 77.0, float(k) + 5.0));
			if (a.x > 0.006 + faixa * (k == 0 ? 0.13 : 0.26)) continue;
			vec2 d = w.xz - (g + 0.3 + a.yz * 0.4) * tc;
			float an = b.x * 6.2832; d = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * d;
			bool concha = b.y > 0.70;
			vec2 raio = tc * (concha ? vec2(0.24, 0.18) : vec2(0.30, 0.035 + 0.05 * b.z));
			d.y += concha ? 0.0 : 0.25 * tc * sin(d.x / tc * 7.0) * 0.5;
			float r3 = length(d / raio);
			float m3 = smoothstep(1.0, 0.8, r3) * smoothstep(16.0, 6.0, dist);
			vec3 cc = concha ? mix(vec3(0.72, 0.62, 0.52), vec3(0.62, 0.38, 0.28), b.z) * (0.75 + 0.25 * sin(d.x / raio.x * 14.0)) : mix(vec3(0.10, 0.075, 0.04), vec3(0.20, 0.13, 0.06), b.z);
			cor *= 1.0 - 0.35 * smoothstep(1.7, 0.9, length((d - raio.y * 0.4) / (raio * 1.1))) * smoothstep(16.0, 6.0, dist);
			cor = mix(cor, cc, m3);
			dn = mix(dn, d / raio * (concha ? 0.8 : 0.5), m3);
			rug = mix(rug, concha ? 0.45 : 0.8, m3);
		}
	}
	// pegadas
	float poca = 0.0;
	vec2 u = (w.xz - marca_area.xy) * marca_area.z + 0.5;
	if (na_marca(u)) {
		float e = 1.0 / float(textureSize(marca, 0).x), cel = e / marca_area.z;
		float a = texture(marca, u + vec2(e, 0.0)).r - texture(marca, u - vec2(e, 0.0)).r, b = texture(marca, u + vec2(0.0, e)).r - texture(marca, u - vec2(0.0, e)).r;
		dn -= vec2(a, b) / (2.0 * cel) * 1.1;
		float fun = texture(marca, u).r;
		cor *= 1.0 + clamp(fun * 12.0, -0.42, 0.14);
		// o pé espreme a água: em volta clareia, dentro fica encharcado
		poca = smoothstep(-0.007, -0.013, fun) * smoothstep(0.0, 0.35, vq.b);
		cor *= 1.0 + 0.16 * um * smoothstep(0.001, 0.005, fun) * (1.0 - vq.b);
	}
	// lâmina que ainda escorre: espelha o céu e some em manchas
	float filme = um * max(smoothstep(0.10, 0.75, vq.b + (r2 - 0.5) * 0.5 + (r - 0.5) * 0.2), chuva * smoothstep(0.52, 0.68, r2 + r * 0.25) * 0.9);
	filme = max(filme, poca);
	rug = mix(rug, 0.07, filme * 0.92); dn *= 1.0 - filme * 0.88;
	cor *= 1.0 - 0.10 * filme;
	// risco de espuma que a água deixou ao parar
	if (praia) {
		float ri = smoothstep(1.0 - vq.a * 0.62, 1.10 - vq.a * 0.30, texture(espuma, w.xz / 1.9).r * 0.75 + texture(espuma, w.xz / 0.47).r * 0.35);
		ri *= smoothstep(0.05, 0.25, vq.a) * step(vp.x, 0.02);
		cor = mix(cor, vec3(0.74, 0.76, 0.76), ri * 0.72); rug = mix(rug, 0.85, ri);
	}
	// a areia vira terra com palha onde a grama começa
	if (praia && s > linha_alta + 4.0) {
		vec4 vd = verde_em(w.xz);
		float gr = gramado(w.xz, vd) * smoothstep(linha_alta + 4.0, linha_alta + 9.0, s);
		cor = mix(cor, chao_verde(w.xz, seca * vec3(1.0, 0.86, 0.66), dist) * mix(1.0, 0.66, chuva), gr);
		dn *= 1.0 - 0.5 * gr;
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
	// de noite a única luz direta é a da lâmpada, rasante: o relevo miúdo vira pontinho aceso
	SPECULAR *= mix(0.35, 1.0, max(dia, filme));
	dn *= mix(0.55, 1.0, max(dia, um));
	NORMAL = normalize(n + (T * dn.x + B * dn.y));
	AO = 1.0 + 0.55 * min(cava, 0.0); AO_LIGHT_AFFECT = 0.35;
	// quartzo: poucos grãos espelham o sol, e mudam quando a cabeça anda
	if (dist < 9.0 && um < 0.6) {
		vec3 h = h33(vec3(floor(w.xz * 330.0), 9.0)) - 0.5;
		vec3 ng = normalize(vec3(h.x, 0.55, h.z));
		vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		EMISSION += vec3(1.0, 0.95, 0.85) * smoothstep(0.9965, 0.9995, dot(ng, normalize(V + sol_dir))) * 1.6 * max(sol_dir.y, 0.0) * smoothstep(9.0, 2.0, dist) * (1.0 - um);
	}
}
