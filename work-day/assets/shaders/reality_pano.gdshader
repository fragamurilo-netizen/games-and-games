shader_type spatial;
// Panos da casa num material só: estofado, colcha, manta, almofada e tapete. A cor vem do vértice (sRGB, já
// escurecida nas frestas) e COLOR.a diz o tecido: 0 linho, 1 veludo, 2 lã grossa, 3 algodão liso (trama pela
// posição); 8 matelassê, 9 listras tecidas, 10 tricô, 11 favo (trama pelo UV, em metros sobre o pano).
// O tapete usa um material próprio com `tapete` = meia largura e meia profundidade.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "reality_corte.gdshaderinc"
uniform sampler2D linho : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D linho_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D la : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D la_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 tapete = vec2(0.0);
uniform vec3 tap_a : source_color = vec3(0.90, 0.83, 0.70);
uniform vec3 tap_b : source_color = vec3(0.70, 0.28, 0.18);
uniform vec3 tap_c : source_color = vec3(0.16, 0.13, 0.12);
uniform int tap_tipo = 0;       // 0 berbere de losangos, 1 kilim de faixas

varying vec3 lp;
varying vec3 ln;
varying float kind;
varying float fio;

void vertex() {
	CORTE_VERTEX
	lp = VERTEX;
	ln = NORMAL;
	kind = COLOR.a * 16.0;
	fio = step(0.25, fract(kind + 0.02)) * step(fract(kind + 0.02), 0.75);
	kind = floor(kind + 0.02 + 0.25 * (1.0 - fio));
	if (fio > 0.5) {      // vivo e costura mais finos que um pixel viram tracejado: de longe somem dentro do pano
		float d = distance(wpos, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		float px = 0.011 / max(2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y), 1e-5);
		VERTEX -= NORMAL * 0.011 * (1.0 - smoothstep(1.3, 2.6, px));
	}
}

float dobra(vec2 p) {
	return vn(p) * 0.62 + vn(p * 2.3 + 7.0) * 0.28 + vn(p * 5.1 + 3.0) * 0.10;
}

// Altura do ponto em metros, para os tecidos com relevo próprio.
float altura(int k, vec2 u) {
	if (k == 8) {
		vec2 q = vec2(u.x + u.y, u.x - u.y) / 0.17;
		vec2 s = abs(sin(q * PI));
		float gomo = pow(max(s.x * s.y, 0.0), 0.42);
		return 0.0085 * gomo;
	}
	if (k == 9) {
		return 0.0008 * abs(sin(u.y * PI / 0.007)) + 0.0004 * abs(sin(u.x * PI / 0.009));
	}
	if (k == 10) {       // tricô: colunas de pontos em V
		float c = u.x / 0.026;
		float f = abs(fract(c) - 0.5) * 2.0;
		float v = fract(u.y / 0.018 + f * 0.7);
		return 0.0042 * sqrt(max(1.0 - f * f, 0.0)) * (0.55 + 0.45 * sin(v * PI));
	}
	vec2 g = abs(fract(u / 0.022) - 0.5) * 2.0;
	return 0.0028 * max(g.x, g.y) * max(g.x, g.y);
}

float risca(float d, float meia, float px) {
	return clamp((meia - abs(d)) / px + 0.5, 0.0, 1.0);
}

vec3 desenho_tapete(vec2 p, float fw) {
	// o desenho anda em nós de 9 mm: de perto a linha é uma escadinha, como em tapete de tear
	vec2 no = (floor(p / 0.009) + 0.5) * 0.009;
	p = mix(no, p, smoothstep(0.004, 0.009, fw));
	float px = max(fw, 0.0015);
	vec2 lado = tapete - abs(p);
	float borda = min(lado.x, lado.y);
	vec3 c = tap_a;
	if (tap_tipo == 0) {
		float torto = 0.035 * (vn(p * 2.1) - 0.5);
		vec2 q = vec2(p.x + torto, p.y - torto) / vec2(0.92, 1.24);
		vec2 g = abs(fract(q) - 0.5);
		float l = abs(g.x + g.y - 0.5) * 0.74;
		float r = risca(l, 0.013, px) + 0.8 * risca(l - 0.045, 0.006, px);
		vec2 id = floor(q);
		vec2 m = (fract(q) - 0.5) * vec2(0.92, 1.24);
		float cruz = max(risca(abs(m.x) + abs(m.y) * 0.8 - 0.062, 0.007, px), risca(max(abs(m.x), abs(m.y)), 0.016, px));
		r = max(r, cruz * step(0.35, h12(id + 3.0)));
		c = mix(c, tap_c, clamp(r, 0.0, 1.0) * (0.80 + 0.2 * vn(p * 40.0)));
	} else {
		float y = p.y;
		float faixa = fract(y / 0.86);
		float dente = abs(fract(p.x / 0.16) - 0.5) * 0.16;
		float d = abs(faixa - 0.5) * 0.86;
		c = mix(c, tap_b, clamp((0.085 + dente * 0.9 - d) / px + 0.5, 0.0, 1.0));
		c = mix(c, tap_a, clamp((0.030 + dente * 0.8 - d) / px + 0.5, 0.0, 1.0));
		c = mix(c, tap_c, clamp((dente * 0.62 - d - 0.004) / px + 0.5, 0.0, 1.0));
		c = mix(c, tap_c, risca(d - 0.225, 0.008, px));
		c = mix(c, tap_b, risca(d - 0.262, 0.010, px));
	}
	// barra: três fios e uma fileira de triângulos
	float ao_longo = lado.x < lado.y ? p.y : p.x;
	float b = clamp((0.235 - borda) / px + 0.5, 0.0, 1.0);
	c = mix(c, tap_b, b);
	float tri = abs(fract(ao_longo / 0.15) - 0.5) * 0.15;
	c = mix(c, tap_a, clamp((0.098 - tri * 1.55 - abs(borda - 0.075) * 1.0) / px + 0.5, 0.0, 1.0) * step(borda, 0.19) * step(0.045, borda));
	c = mix(c, tap_c, risca(borda - 0.205, 0.008, px));
	c = mix(c, tap_a, risca(borda - 0.222, 0.006, px));
	c = mix(c, tap_c, risca(borda - 0.022, 0.009, px));
	return c;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	if (cortado()) {
		discard;
	}
	int k = int(kind + 0.5);
	vec3 cor = pow(COLOR.rgb, vec3(2.2));
	vec3 n = normalize(ln);
	if (!FRONT_FACING) {
		n = -n;
	}
	vec3 an = abs(n);
	vec2 uv;
	vec3 T;
	vec3 B;
	if (an.y > 0.6) {
		uv = lp.xz; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 0.0, 1.0);
	} else if (an.x > an.z) {
		uv = lp.zy; T = vec3(0.0, 0.0, 1.0); B = vec3(0.0, 1.0, 0.0);
	} else {
		uv = lp.xy; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 1.0, 0.0);
	}
	float fw = max(length(fwidth(uv)), 1e-5);
	float rg = 0.96;
	float felpa = 0.15;       // brilho da fibra na borda do olhar; só reforça a luz que já bate no pano
	float ao = 1.0;
	bool grossa = k == 2 || tapete.x > 0.0;
	float larg = grossa ? 0.55 : (k == 3 ? 0.20 : 0.30);
	vec2 tuv = uv / larg;
	vec3 dye = grossa ? texture(la, tuv).rgb : texture(linho, tuv).rgb;
	vec3 det = (grossa ? texture(la_n, tuv).rgb : texture(linho_n, tuv).rgb) * 2.0 - 1.0;
	float val = dot(dye, vec3(0.25, 0.60, 0.15)) / (grossa ? 0.181 : 0.437);
	float forca = grossa ? 0.75 : (k == 3 || k >= 8 ? 0.35 : (k == 1 ? 0.25 : 0.85));
	cor *= mix(1.0, clamp(val, 0.35, 1.8), forca * 0.8);
	n = normalize(n + (T * det.x - B * det.y) * forca * 0.7);
	// onda larga de uso: o pelo deita para cada lado e nenhum estofado fica liso
	if (tapete.x <= 0.0) {
		vec2 q = uv * 3.4 + 0.7 * vec2(sin(uv.y * 5.3 + uv.x * 1.7), sin(uv.x * 4.1 - uv.y * 2.3));
		float f0 = dobra(q);
		vec2 s = (vec2(dobra(q + vec2(0.1, 0.0)), dobra(q + vec2(0.0, 0.1))) - f0) / 0.1;
		n = normalize(n - (T * s.x + B * s.y) * (k == 1 ? 0.05 : 0.075));
		cor *= 1.0 + (f0 - 0.5) * (k == 1 ? 0.55 : 0.22);
	}
	if (k == 1) {
		felpa = 0.55;
		rg = 0.72;
	} else if (k == 3) {
		felpa = 0.06;
		rg = 0.88;
	}
	if (tapete.x > 0.0) {
		float f = max(length(fwidth(UV)), 1e-5);
		vec3 d = desenho_tapete(UV, f);
		float tufo = mix(0.5, h12(floor(UV / 0.009)), 1.0 - smoothstep(0.004, 0.010, f));
		cor = d * mix(1.0, clamp(val, 0.5, 1.5), 0.45) * (0.86 + 0.28 * tufo) * (0.90 + 0.20 * vn(UV * 2.3));
		ao = mix(0.85, 1.0, tufo);
	} else if (k >= 8) {
		float f = max(length(fwidth(UV)), 1e-5);
		float vivo = 1.0 - smoothstep(k == 8 ? 0.020 : 0.004, k == 8 ? 0.060 : 0.013, f);
		if (k == 9) {      // listras tecidas: dois fios claros, um escuro, repetidos
			float y = fract(UV.y / 0.30) * 0.30;
			float px = max(f, 0.0015);
			vec3 claro = mix(cor, vec3(0.86, 0.80, 0.68) * max(max(cor.r, cor.g), max(cor.b, 0.25)), 0.72);
			cor = mix(cor, claro, max(risca(y - 0.07, 0.020, px), max(risca(y - 0.115, 0.006, px), risca(y - 0.025, 0.006, px))));
			cor = mix(cor, cor * 0.42, max(risca(y - 0.20, 0.012, px), risca(y - 0.235, 0.004, px)));
		}
		if (vivo > 0.0) {
			const float e = 0.0012;
			float h0 = altura(k, UV);
			vec2 s = (vec2(altura(k, UV + vec2(e, 0.0)), altura(k, UV + vec2(0.0, e))) - h0) / e;
			vec3 px = dFdx(lp);
			vec3 py = dFdy(lp);
			vec2 ux = dFdx(UV);
			vec2 uy = dFdy(UV);
			float det2 = ux.x * uy.y - ux.y * uy.x;
			if (abs(det2) > 1e-12) {
				vec3 tu = (px * uy.y - py * ux.y) / det2;
				vec3 tv = (py * ux.x - px * uy.x) / det2;
				n = normalize(n - (tu * s.x + tv * s.y) * clamp(vivo, 0.0, 1.0) * 0.85);
			}
			float alto = k == 8 ? h0 / 0.0085 : (k == 10 ? h0 / 0.0042 : h0 / 0.0028);
			ao = mix(1.0, 0.62 + 0.38 * smoothstep(0.0, 0.45, alto), vivo * (k == 9 ? 0.4 : 1.0));
			cor *= mix(1.0, ao, 0.45);
		}
	}
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	cor *= 1.0 + felpa * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = min(cor, vec3(0.86));
	ROUGHNESS = rg;
	SPECULAR = 0.25;
	AO = ao;
	LUZ_DA_CASA
}
