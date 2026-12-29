shader_type spatial;
render_mode cull_disabled;
// Objetos de cenário montados com Build: cor no vértice e classe de material.
// COLOR.rgb cor, COLOR.a aspereza pedida (1 fosco, 0 polido). UV.x > 0: emissão. UV.y: classe de material
// (parte inteira, ver Build.MATS) e direção do veio (fração: 0,25 x, 0,5 y, 0,75 z). UV2.x: quina (desgaste),
// UV2.y: oclusão pintada. Os mapas (mats) são triplanares no espaço da peça: não escorregam quando ela anda.
#include "salao.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0);
uniform float gloss = 0.0;
global uniform float stadium_rain;
uniform float fora = 0.0;          // 1 ao ar livre (Stage.sky): parede tem escorrido de chuva, reboco desigual e, no dia de chuva, molha
uniform int q = 2;                 // qualidade: 0 sem mapas, 1 mapas, 2 mapas e desgaste
uniform sampler2DArray mats : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 mp;
varying vec3 mn;
varying vec3 nm0;
varying vec3 nm1;
varying vec3 nm2;

// por classe: camada do mapa, metros por repetição, força do relevo, metálico
const vec4 MA[22] = vec4[22](
	vec4(0.0, 0.30, 0.16, 0.0),   // 0 sem marca (malha de fora do Build): tinta
	vec4(0.0, 0.30, 0.22, 0.0),   // 1 pintura fosca
	vec4(0.0, 0.20, 0.30, 0.0),   // 2 metal pintado
	vec4(1.0, 0.16, 0.40, 1.0),   // 3 metal escovado
	vec4(8.0, 0.50, 0.10, 1.0),   // 4 cromado
	vec4(2.0, 0.10, 0.34, 0.0),   // 5 plástico
	vec4(3.0, 0.20, 0.75, 0.0),   // 6 borracha
	vec4(4.0, 0.45, 0.45, 0.0),   // 7 madeira
	vec4(5.0, 0.26, 0.55, 0.0),   // 8 vinil (colchão, estofado)
	vec4(5.0, 0.13, 0.85, 0.0),   // 9 couro
	vec4(6.0, 0.13, 0.80, 0.0),   // 10 tecido
	vec4(6.0, 0.20, 0.45, 0.0),   // 11 lona
	vec4(7.0, 1.20, 0.70, 0.0),   // 12 concreto
	vec4(8.0, 0.60, 0.05, 0.0),   // 13 vidro (quando cai na superfície opaca)
	vec4(8.0, 0.60, 0.05, 0.0),   // 14 acrílico (idem)
	vec4(2.0, 0.10, 0.00, 0.0),   // 15 tela de LED
	vec4(8.0, 0.60, 0.06, 0.0),   // 16 polido (esmalte, fibra com gel)
	vec4(9.0, 0.30, 0.90, 0.0),   // 17 carpete, feltro
	vec4(10.0, 0.18, 0.60, 0.0),  // 18 espuma, EVA
	vec4(11.0, 0.45, 0.30, 1.0),  // 19 galvanizado
	vec4(0.0, 0.12, 0.70, 0.85),  // 20 ferro fundido
	vec4(8.0, 0.60, 0.04, 0.0)    // 21 tela desligada (vidro preto)
);
// por classe: variação de aspereza, variação de cor, especular, aspereza fixa (< 0: a pedida)
const vec4 MB[22] = vec4[22](
	vec4(0.10, 0.08, 0.45, -1.0),
	vec4(0.12, 0.10, 0.40, -1.0),
	vec4(0.10, 0.06, 0.55, -1.0),
	vec4(0.22, 0.10, 0.60, -1.0),
	vec4(0.10, 0.03, 0.80, 0.07),
	vec4(0.12, 0.07, 0.50, -1.0),
	vec4(0.16, 0.30, 0.30, 0.90),
	vec4(0.20, 0.34, 0.45, -1.0),
	vec4(0.20, 0.16, 0.50, -1.0),
	vec4(0.22, 0.24, 0.45, -1.0),
	vec4(0.10, 0.34, 0.20, 0.95),
	vec4(0.14, 0.20, 0.35, -1.0),
	vec4(0.16, 0.40, 0.30, 0.90),
	vec4(0.06, 0.02, 0.80, 0.06),
	vec4(0.06, 0.02, 0.75, 0.08),
	vec4(0.00, 0.00, 0.50, 0.35),
	vec4(0.08, 0.03, 0.65, -1.0),
	vec4(0.05, 0.40, 0.12, 1.00),
	vec4(0.12, 0.30, 0.25, 0.92),
	vec4(0.25, 0.16, 0.60, 0.42),
	vec4(0.20, 0.22, 0.50, 0.62),
	vec4(0.04, 0.00, 0.80, 0.08)
);

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	mp = VERTEX * sc;
	mn = NORMAL;
	mat3 m = mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX;
	nm0 = m[0];
	nm1 = m[1];
	nm2 = m[2];
}
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	int id = clamp(int(floor(UV.y + 0.01)), 0, 21);
	int ax = int(fract(UV.y + 0.01) * 4.0);
	vec4 A = MA[id];
	vec4 B = MB[id];
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * tint.rgb;
	float r = clamp((B.w >= 0.0 ? B.w : COLOR.a) - gloss, 0.04, 1.0);
	float metal = A.w;
	float spec = B.z;
	float edge = UV2.x;
	vec3 emis = vec3(0.0);
	if (q <= 0) {
		// sem mapas: só um ruído barato de desgaste, como antes
		float mt = smoothstep(0.74, 0.9, COLOR.a);
		c *= 1.0 - 0.22 * mt * n3(wp * 1.7) * n3(wp * 0.4 + 9.0) * 2.0;
		r = clamp(r + (n3(wp * 6.0) - 0.5) * 0.12, 0.05, 1.0);
	} else {
		vec3 n = normalize(mn);
		vec3 w = pow(abs(n), vec3(6.0));
		w /= (w.x + w.y + w.z);
		vec3 p = mp / A.y;
		vec3 dx = dFdx(p);
		vec3 dy = dFdy(p);
		vec4 t = vec4(0.0);
		vec3 pert = vec3(0.0);
		// três projeções; o eixo x do mapa acompanha o veio da peça
		if (w.x > 0.03) {
			bool sw = ax == 2;
			vec4 s = textureGrad(mats, vec3(sw ? p.yz : p.zy, A.x), sw ? dx.yz : dx.zy, sw ? dy.yz : dy.zy);
			vec2 d = s.xy * 2.0 - 1.0;
			t += s * w.x;
			pert += (sw ? vec3(0.0, d.x, d.y) : vec3(0.0, d.y, d.x)) * w.x;
		}
		if (w.y > 0.03) {
			bool sw = ax == 3;
			vec4 s = textureGrad(mats, vec3(sw ? p.zx : p.xz, A.x), sw ? dx.zx : dx.xz, sw ? dy.zx : dy.xz);
			vec2 d = s.xy * 2.0 - 1.0;
			t += s * w.y;
			pert += (sw ? vec3(d.y, 0.0, d.x) : vec3(d.x, 0.0, d.y)) * w.y;
		}
		if (w.z > 0.03) {
			bool sw = ax == 2;
			vec4 s = textureGrad(mats, vec3(sw ? p.yx : p.xy, A.x), sw ? dx.yx : dx.xy, sw ? dy.yx : dy.xy);
			vec2 d = s.xy * 2.0 - 1.0;
			t += s * w.z;
			pert += (sw ? vec3(d.y, d.x, 0.0) : vec3(d.x, d.y, 0.0)) * w.z;
		}
		float av = (t.a - 0.5) * 2.0;
		float rv = (t.b - 0.5) * 2.0;
		if (id == 4 || id == 13 || id == 14 || id == 16 || id == 21) {
			// superfícies lisas: o mapa de desgaste só risca de leve
			av = 0.0;
			rv = t.a * 2.0;
		}
		// variação larga (palmos): o que se vê de longe, quando o grão fino já sumiu
		float lf = n3(mp * 2.3) * 0.6 + n3(mp * 7.1 + 3.0) * 0.4 - 0.5;
		float lk = (id == 4 || id == 13 || id == 14 || id == 15 || id == 16 || id == 21) ? 0.15 : 1.0;
		c *= 1.0 + av * B.y + lf * (0.06 + 0.25 * B.y) * lk;
		r = clamp(r + rv * B.x + lf * (0.05 + 0.5 * B.x) * lk, 0.04, 1.0);
		pert *= A.z;
		if (q >= 2) {
			// desgaste: riscos (A) e sujeira em manchas (B), pela face dominante
			vec3 pw = mp / 0.55;
			vec3 gx = dFdx(pw);
			vec3 gy = dFdy(pw);
			vec4 ds;
			if (w.y >= w.x && w.y >= w.z) { ds = textureGrad(mats, vec3(pw.xz, 8.0), gx.xz, gy.xz); }
			else if (w.x >= w.z) { ds = textureGrad(mats, vec3(pw.zy, 8.0), gx.zy, gy.zy); }
			else { ds = textureGrad(mats, vec3(pw.xy, 8.0), gx.xy, gy.xy); }
			float risco = ds.a;
			float suj = ds.b;
			float liso = 1.0 - smoothstep(0.3, 0.7, r);
			// riscos aparecem no que é liso; manchas foscas no resto
			float rk = (metal > 0.5 ? 0.22 : 1.0) * liso;
			r = clamp(r + risco * 0.26 * rk + (suj - 0.5) * 0.10, 0.04, 1.0);
			c = mix(c, c * 1.10 + 0.012, risco * 0.24 * rk);
			c *= 1.0 - 0.10 * smoothstep(0.5, 0.9, suj) * (1.0 - liso);
			// quinas: tinta gasta, metal aparecendo, madeira e plástico mais claros
			float gasto = edge * smoothstep(0.30, 0.75, suj * 0.7 + risco + 0.25 * n3(mp * 37.0));
			if (id == 2) {
				c = mix(c, vec3(0.42, 0.43, 0.45), gasto * 0.8);
				metal = mix(metal, 0.9, gasto * 0.8);
				r = mix(r, 0.38, gasto * 0.8);
			} else if (id == 3 || id == 4 || id == 19 || id == 20) {
				r = clamp(r - 0.10 * edge, 0.04, 1.0);
				c *= 1.0 + 0.10 * edge;
			} else if (id != 13 && id != 14 && id != 15) {
				c = mix(c, c * 1.22 + 0.02, gasto * 0.55);
				r = clamp(r + gasto * 0.08, 0.04, 1.0);
			}
			// sujeira de chão: uma barra de poeira nos primeiros centímetros
			float chao = (1.0 - smoothstep(0.0, 0.14, wp.y)) * step(-0.04, wp.y);
			float po = chao * (0.25 + 0.75 * suj);
			c = mix(c, c * vec3(0.66, 0.62, 0.56) + vec3(0.012, 0.011, 0.009), po * 0.55);
			r = clamp(r + po * 0.25, 0.04, 1.0);
		}
		// brilho leve da quina (toda aresta real é um pouco arredondada e pega luz)
		c *= 1.0 + 0.06 * edge;
		NORMAL = normalize(NORMAL + (nm0 * pert.x + nm1 * pert.y + nm2 * pert.z));
	}
	if (fora > 0.5 && id != 15) {
		vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float pe = 1.0 - smoothstep(0.25, 0.6, abs(nw.y));
		if (q >= 1 && (id <= 1 || id == 12) && r > 0.55) {
			// reboco e concreto de rua: manchas de palmos a metros, escorridos que descem das beiradas e pé de parede escuro
			float alto = smoothstep(1.6, 3.4, wp.y);
			vec2 u = vec2(abs(nw.x) > abs(nw.z) ? wp.z : wp.x, wp.y);
			float larga = n3(vec3(u * 0.23, 4.0)) * 0.55 + n3(vec3(u * 0.9, 9.0)) * 0.30 + n3(vec3(u * 3.7, 2.0)) * 0.15;
			float fio = n3(vec3(u.x * 5.1, u.y * 0.16, 7.0)) * 0.6 + n3(vec3(u.x * 13.0, u.y * 0.34, 3.0)) * 0.4;
			fio = smoothstep(0.52, 0.80, fio) * smoothstep(0.30, 0.62, larga);
			float k = pe * alto;
			c *= mix(1.0, 0.80 + 0.40 * larga, 0.75 * k);
			c = mix(c, c * vec3(0.60, 0.58, 0.54), fio * 0.55 * k);
			// tinta descascada mostra o reboco por baixo
			float casca = smoothstep(0.70, 0.76, n3(vec3(u * 1.3, 21.0)) * 0.7 + n3(vec3(u * 6.1, 5.0)) * 0.3);
			c = mix(c, vec3(0.33, 0.31, 0.28), casca * 0.40 * k);
			c *= 1.0 - 0.30 * pe * (1.0 - smoothstep(0.0, 0.9, wp.y)) * step(0.0, wp.y);
		}
		if (stadium_rain > 0.0) {
			// de cima molha tudo; de lado, a parede escurece em faixas
			float molha = stadium_rain * mix(0.95 * step(0.0, nw.y), 0.55, pe);
			float poroso = smoothstep(0.35, 0.8, r) * (1.0 - metal);
			c *= 1.0 - 0.34 * molha * poroso;
			r = mix(r, min(r, 0.22 + 0.25 * poroso), molha);
			spec = mix(spec, max(spec, 0.5), molha);
		}
	}
	if (id == 15) {
		// tela de LED: pontos acesos numa placa preta; de longe vira a média
		vec3 n = abs(normalize(mn));
		vec2 g = (n.y >= n.x && n.y >= n.z) ? mp.xz : (n.x >= n.z ? mp.zy : mp.xy);
		g /= 0.008;
		float fw = max(fwidth(g.x), fwidth(g.y));
		vec2 f = fract(g) - 0.5;
		float pt = 1.0 - smoothstep(0.30, 0.42, length(f));
		float far = smoothstep(0.35, 0.9, fw);
		float lit = mix(pt * 2.1, 1.0, far);
		emis = c * max(UV.x, 0.0) * lit;
		c = mix(vec3(0.012) + c * 0.5 * pt, c * 0.6, far);
		r = 0.4;
	} else {
		emis = c * UV.x;
	}
	if (id == 16) {
		CLEARCOAT = 0.55;
		CLEARCOAT_ROUGHNESS = 0.08;
	}
	// oclusão pintada nos cantos
	c *= 1.0 - 0.55 * UV2.y;
	ALBEDO = c * salao(wp);
	ROUGHNESS = r;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = emis;
}
