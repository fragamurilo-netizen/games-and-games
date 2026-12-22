shader_type spatial;
// Superfície procedural do Cidades Vivas: um único shader desenha reboco, tijolo, piso, madeira,
// asfalto, calçada, areia, grama, telha, tecido, metal e pedra portuguesa, em coordenadas de mundo
// (sem UV), com relevo (bump) e filtro contra serrilhado de longe. Também recorta as paredes do andar ativo.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;

#include "res://assets/shaders/indoor_cut.gdshaderinc"

instance uniform float building_id = -1.0;
instance uniform float base_y = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float lit = 0.0; // só para manter os índices iguais aos do vidro

uniform int pattern = 0;
uniform vec4 color_a : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 color_b : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float scale = 1.0;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float variation = 1.0;
uniform int cut_mode = 0; // 0 nada, 1 parede do andar ativo, 2 fachada opaca
uniform bool two_sided = false;
uniform bool outer_wall = false;
uniform float emission_strength = 0.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);

varying vec3 wpos;
#include "res://assets/shaders/ground.gdshaderinc"
#include "res://assets/shaders/rain.gdshaderinc"
#include "res://assets/shaders/masonry.gdshaderinc"
#include "res://assets/shaders/regional.gdshaderinc"
#include "res://assets/shaders/paving.gdshaderinc"

varying vec3 main_fwd;
varying float shadow_pass;
varying vec3 wnrm;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return v;
}

// Linha suave de largura w (em unidades de uv) com antisserrilhado pelo fw.
float seam(float d, float w, float fw) {
	return 1.0 - smoothstep(w, w + fw * 1.5, d);
}

// Voronoi simples: x = distância à borda aproximada, y = id da célula.
vec2 voronoi(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g) * 0.8 + 0.1;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = n + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(sqrt(d2) - sqrt(d1), hash12(id));
}

// Devolve albedo (rgb) e altura (a). rough_out e ao_out por inout.
vec4 surf(vec2 uv, float fw, vec2 px, float vert, inout float rough_out, inout float ao_out) {
	vec3 ca = color_a.rgb;
	vec3 cb = color_b.rgb;
	float h = 0.5;
	vec3 col = ca;
	rough_out = rough;
	float var = variation;
	if (pattern == 0) {
		float n = fbm(uv * 3.0);
		col = ca * (0.95 + 0.1 * n * var);
		h = n * 0.2;
	} else if (pattern == 1) { // reboco pintado
		float big = vnoise(uv * 0.4);
		col = ca * (1.0 + (big - 0.5) * 0.12 * var);
	} else if (pattern == 2) { // tijolo à vista
		vec2 bs = vec2(0.24, 0.075) * scale;
		vec2 q = uv / bs;
		float row = floor(q.y);
		q.x += mod(row, 2.0) * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * bs;
		float mortar = cv_joint(dd, bs, 0.009 * scale, px);
		float detail = 1.0 - smoothstep(0.032, 0.085, fw / scale);
		float r = hash12(cell);
		float grain = 0.5;
		if (detail > 0.0) grain = mix(0.5, vnoise(uv * 25.0), detail);
		vec3 brick = ca * (0.98 + (r - 0.5) * 0.33 * var * detail) * (0.9 + 0.20 * grain);
		col = mix(brick, cb * 0.78, mortar);
		h = (1.0 - mortar) * 0.6 + grain * 0.17;
		ao_out = 1.0 - mortar * 0.32;
		rough_out = mix(rough, 0.97, mortar);
	} else if (pattern == 3) { // cerâmica / azulejo
		vec2 q = uv / scale;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * scale;
		float g = cv_joint(dd, vec2(scale), 0.004, px);
		float r = hash12(cell);
		vec3 tile = ca * (0.95 + 0.08 * r * var) + vec3(0.02) * fbm(uv * 8.0);
		col = mix(tile, cb, g);
		h = 1.0 - g;
		rough_out = mix(rough, 0.9, g);
	} else if (pattern == 4) { // madeira em réguas
		float pw = 0.14 * scale;
		float row = floor(uv.y / pw);
		float len = 1.6 * scale;
		float off = hash12(vec2(row, 3.1)) * len;
		float u = uv.x + off;
		float plank = floor(u / len);
		float fy = fract(uv.y / pw) * pw;
		float fx = fract(u / len) * len;
		float edge = cv_joint(vec2(min(fx, len - fx), min(fy, pw - fy)), vec2(len, pw), 0.003, px);
		float r = hash12(vec2(plank, row));
		float grain = fbm(vec2(u * 3.0, uv.y * 60.0) + r * 10.0);
		float rings = sin((uv.y * 90.0 + grain * 6.0 + r * 20.0)) * 0.5 + 0.5;
		vec3 wood = mix(ca, cb, 0.35 * rings * var + 0.4 * r * var) * (0.92 + 0.16 * grain);
		col = mix(wood, cb * 0.45, edge * 0.9);
		h = (1.0 - edge) * 0.7 + grain * 0.3;
	} else if (pattern == 5) { // asfalto
		float fine = hash12(floor(uv * 160.0));
		float n = fbm(uv * 0.8);
		float n2 = fbm(uv * 7.0);
		col = ca * (0.82 + 0.3 * n * var) * (0.9 + 0.2 * fine);
		col = mix(col, cb, smoothstep(0.62, 0.7, fbm(uv * 0.25 + 4.0)) * 0.35 * var);
		h = fine * 0.5 + n2 * 0.5;
	} else if (pattern == 6) { // placas de concreto (calçada)
		vec2 q = uv / scale;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * scale;
		float j = cv_joint(dd, vec2(scale), 0.012, px);
		float r = hash12(cell);
		float sp = hash12(floor(uv * 120.0));
		float detail = clamp(1.0 - fw * 25.0, 0.0, 1.0);
		col = ca * (0.9 + 0.14 * r * var) * (0.94 + 0.08 * sp * detail) * (0.9 + 0.14 * fbm(uv * 1.5));
		// placa velha escurece e mancha (água de ar-condicionado, ferrugem, terra)
		col *= 1.0 - 0.12 * smoothstep(0.6, 0.85, fbm(uv * 0.5 + r * 7.0)) * var;
		// trinca fina em algumas placas
		if (r > 1.0 - 0.28 * var) {
			vec2 vo = voronoi(uv * 2.2 / scale + r * 13.0);
			float crack = (1.0 - smoothstep(0.0, 0.025 + fw * 2.0, vo.x)) * smoothstep(0.35, 0.6, fbm(uv * 1.7 + r));
			col *= 1.0 - crack * 0.45 * detail;
			h -= crack * 0.5;
		}
		// chiclete pisado (pontinhos escuros espalhados)
		vec2 gc = floor(uv * 5.0);
		vec2 go = hash22(gc);
		float gum = step(0.93, hash12(gc + 3.3)) * (1.0 - smoothstep(0.012, 0.012 + fw, length(fract(uv * 5.0) - go) / 5.0));
		col = mix(col, ca * 0.45, gum * detail * min(var, 1.0));
		// quina lascada
		float chip = step(0.8, hash12(cell + 5.1)) * smoothstep(0.08, 0.02, length(min(f, 1.0 - f))) ;
		col = mix(col, ca * 0.7, chip * 0.6);
		col = mix(col, cb, j);
		h += (1.0 - j) * 0.8 + sp * 0.2 * detail - chip * 0.4;
	} else if (pattern == 7) { // areia
		vec2 w = uv + vec2(fbm(uv * 0.4) * 3.0, 0.0);
		float rip = sin(w.y * 7.0 + fbm(uv * 1.3) * 5.0) * 0.5 + 0.5;
		float hs = g_sand_h(uv / scale, fw);
		float grain = g_hash12(floor(uv * 200.0)) * g_detail(fw, 0.01);
		col = ca * (0.9 + 0.1 * rip * var + 0.12 * hs + 0.06 * grain) * (0.95 + 0.1 * fbm(uv * 0.3));
		col = mix(col, cb, smoothstep(0.55, 0.75, fbm(uv * 0.12)) * 0.4);
		h = hs * 0.7 + rip * 0.3;
	} else if (pattern == 9) { // telha
		float tw = 0.22 * scale;
		float tl = 0.32 * scale;
		float row = floor(uv.y / tl);
		float u = uv.x + mod(row, 2.0) * tw * 0.5;
		float fu = fract(u / tw);
		float fv = fract(uv.y / tl);
		float curve = sin(fu * PI);
		float r = hash12(vec2(floor(u / tw), row));
		col = ca * (0.85 + 0.3 * r * var) * (0.75 + 0.25 * curve) * (0.75 + 0.25 * fv);
		col = mix(col, cb, smoothstep(0.75, 0.8, fbm(uv * 0.7)) * 0.3);
		h = curve * 0.7 + fv * 0.3;
	} else if (pattern == 10) { // tecido
		float wx = sin(uv.x * 900.0 / scale) * 0.5 + 0.5;
		float wy = sin(uv.y * 900.0 / scale) * 0.5 + 0.5;
		float weave = mix(0.5, wx * wy, clamp(1.0 - fw * 200.0, 0.0, 1.0));
		col = ca * (0.9 + 0.12 * weave) * (0.95 + 0.1 * fbm(uv * 4.0));
		h = weave;
		rough_out = 1.0;
	} else if (pattern == 11) { // metal escovado
		float br = fbm(vec2(uv.x * 2.0, uv.y * 120.0));
		col = ca * (0.9 + 0.15 * br);
		h = br * 0.3;
	} else if (pattern == 12) { // pedra portuguesa em ondas
		vec2 v = voronoi(uv / 0.07);
		float stone = smoothstep(0.02, 0.08 + fw * 8.0, v.x);
		float wave = cv_wave(uv / scale);
		float band = paving_stripe(wave, 0.56, 1.86, max(fw, 0.008));
		vec3 sc = mix(ca * 0.53, cb * 1.7, band) * (0.86 + 0.24 * v.y);
		vec3 sand = vec3(0.24, 0.21, 0.18);
		col = mix(mix(sc * 0.6, sand, 0.35), sc, stone);
		// pedra solta ou afundada aqui e ali
		col *= 1.0 - 0.18 * smoothstep(0.7, 0.9, fbm(uv * 0.8)) * var;
		h = stone;
	} else if (pattern == 13) { // carpete
		float n = hash12(floor(uv * 260.0));
		col = ca * (0.88 + 0.16 * n) * (0.95 + 0.1 * fbm(uv * 3.0));
		h = n;
		rough_out = 1.0;
	} else if (pattern == 14) { // couro / plástico liso
		float n = fbm(uv * 30.0);
		col = ca * (0.95 + 0.08 * n);
		h = n * 0.5;
	} else if (pattern == 15) { // lajota de cimento queimado / piso industrial
		float stains = vnoise(uv * 0.62);
		col = ca * (1.0 + (stains - 0.5) * 0.16 * var);
		// Nas coberturas as faixas da manta acompanham o prédio inclusive
		// em lajes com recortes e volumes de escada.
		if (cut_mode == 2 && vert < 0.5) {
			vec2 pitch = vec2(1.0, 7.5);
			vec2 gap = abs(fract(uv / pitch + 0.5) - 0.5) * pitch;
			float joint = cv_joint(gap, pitch, 0.034, px);
			float sheet = hash12(floor(uv / pitch));
			col *= 1.0 - 0.24 * joint + 0.11 * (sheet - 0.5);
			h += 0.22 * joint;
		}
	} else if (pattern == 16) { // ladrilho hidráulico: quatro ladrilhos formam a flor
		vec2 q = uv / scale;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * scale;
		float grout = cv_joint(dd, vec2(scale), 0.004, px);
		float detail = clamp(1.0 - fw / scale * 2.5, 0.0, 1.0);
		vec2 cf = f - round(f);
		float rc = length(cf);
		float petal = smoothstep(0.43, 0.41, rc) - smoothstep(0.31, 0.29, rc);
		float core = smoothstep(0.16, 0.14, rc);
		float diamond = smoothstep(0.2, 0.18, abs(f.x - 0.5) + abs(f.y - 0.5));
		float motif = clamp(petal + core + diamond, 0.0, 1.0) * detail;
		float r = hash12(cell);
		// desgaste: o desenho some onde mais se pisa e a peça trincada é trocada por outra lisa
		float worn = smoothstep(0.55, 0.85, fbm(uv * 0.9)) * 0.6 * var;
		vec3 base = ca * (0.9 + 0.14 * r);
		col = mix(base, cb * (0.9 + 0.1 * r), motif * (1.0 - worn));
		col = mix(col, ca * 0.8, step(0.97, r) * 0.7);
		col = mix(col, vec3(0.35, 0.33, 0.3), grout * detail);
		rough_out = mix(0.55, 0.9, worn);
		h = (1.0 - grout) * 0.8 + motif * 0.05;
	} else if (pattern == 17) { // piso intertravado (tijolinho de concreto, trama de cesto)
		vec2 q = uv / 0.2;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		bool hor = mod(cell.x + cell.y, 2.0) < 1.0;
		vec2 g = hor ? vec2(f.x, f.y * 2.0) : vec2(f.x * 2.0, f.y);
		vec2 bid = cell * 2.0 + (hor ? vec2(0.0, floor(f.y * 2.0)) : vec2(floor(f.x * 2.0), 0.0));
		vec2 gf = fract(g);
		vec2 bsz = hor ? vec2(0.2, 0.1) : vec2(0.1, 0.2);
		vec2 dd = min(gf, 1.0 - gf) * bsz;
		float j = cv_joint(dd, bsz, 0.008, px);
		float r = hash12(bid);
		float detail = clamp(1.0 - fw * 14.0, 0.0, 1.0);
		vec3 paver = mix(ca, cb, r * var) * (0.88 + 0.16 * fbm(uv * 6.0 + r * 9.0));
		// bordas chanfradas escurecem e o rejunte de areia tem mato em algumas juntas
		float bevel = 1.0 - smoothstep(0.0, 0.012, min(dd.x, dd.y));
		paver *= 1.0 - bevel * 0.25 * detail;
		vec3 joint = mix(vec3(0.33, 0.29, 0.22), vec3(0.18, 0.26, 0.1), step(0.75, fbm(uv * 3.0)));
		col = mix(paver, joint, j * detail);
		h = (1.0 - j) * 0.7 + (1.0 - bevel) * 0.3;
	} else if (pattern == 18) { // piso tátil: 1 alerta (bolinhas), 2 e 3 direcional (barras em x / z)
		vec2 q = uv / 0.25;
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * 0.25;
		float j = max(seam(dd.x, 0.003, fw), seam(dd.y, 0.003, fw));
		float detail = clamp(1.0 - fw * 20.0, 0.0, 1.0);
		float relief = 0.0;
		if (scale < 1.5) {
			vec2 dq = fract(uv / 0.0416) - 0.5;
			relief = smoothstep(0.32, 0.22, length(dq));
		} else {
			float a = scale < 2.5 ? uv.y : uv.x;
			relief = smoothstep(0.32, 0.18, abs(fract(a / 0.0833) - 0.5)) * step(0.06, min(f.x, f.y) * 0.25 + 0.03);
		}
		relief *= detail;
		float r = hash12(floor(q));
		col = ca * (0.88 + 0.12 * r) * (0.92 + 0.12 * relief);
		col *= 1.0 - 0.2 * smoothstep(0.55, 0.85, fbm(uv * 0.7)) * var;
		col = mix(col, ca * 0.5, j * detail);
		h = relief * 0.9 + (1.0 - j) * 0.1;
	} else if (pattern == 19 || pattern == 20) { // meio-fio de granito (20 = pintado de amarelo ou branco)
		float fleck = hash12(floor(uv * 140.0));
		float detail = clamp(1.0 - fw * 30.0, 0.0, 1.0);
		vec3 gran = vec3(0.36, 0.355, 0.34) * (0.82 + 0.3 * fleck * detail) * (0.9 + 0.15 * fbm(uv * 3.0));
		if (pattern == 19) {
			gran = ca * (0.82 + 0.3 * fleck * detail) * (0.9 + 0.15 * fbm(uv * 3.0));
		}
		col = gran;
		if (pattern == 20) {
			float peel = smoothstep(0.5, 0.62, fbm(uv * 4.0) + 0.25 * var - 0.1);
			col = mix(ca * (0.85 + 0.15 * fbm(uv * 9.0)), gran, peel);
			rough_out = mix(0.55, 0.85, peel);
		}
		if (vert > 0.5) {
			// juntas a cada metro e encardido na base, onde a água da sarjeta bate
			float jj = abs(fract(uv.x) - 0.5) * 2.0;
			float joint = seam(1.0 - jj, 0.004, fw);
			col = mix(col, vec3(0.1, 0.1, 0.095), joint * 0.8);
			float grime = smoothstep(0.07, 0.0, uv.y) * (0.6 + 0.4 * fbm(vec2(uv.x * 3.0, 1.0)));
			col = mix(col, vec3(0.12, 0.11, 0.08), grime * 0.75);
			h = (1.0 - joint) * 0.6 + fleck * 0.2;
		} else {
			h = fleck * 0.3;
		}
	} else if (pattern == 21) { // folhas secas espalhadas (recorte: o fragment descarta o vazio)
		vec2 c = floor(uv / 0.15);
		vec2 o = hash22(c) * 0.6 + 0.2;
		float r = hash12(c + 2.0);
		vec3 leaf = mix(ca, cb, r) * (0.8 + 0.3 * hash12(c + 5.0));
		vec2 lp = (fract(uv / 0.15) - o) * 0.15;
		float vein = 1.0 - smoothstep(0.0, 0.002 + fw, abs(lp.x * 0.7 + lp.y * 0.7));
		col = leaf * (1.0 - vein * 0.25);
		h = 0.5;
		rough_out = 0.95;
	}
	return vec4(col, h);
}

float leaf_cover(vec2 uv, float fw, vec2 luv) {
	// folha elíptica girada em cada célula; o monte rareia do centro do recorte (UV) para a borda,
	// então o quadrado que carrega as folhas nunca aparece como quadrado
	float rad = length(luv * 2.0 - 1.0);
	float edge = smoothstep(1.0, 0.4, rad);
	vec2 c = floor(uv / 0.15);
	if (hash12(c + 7.0) > (0.3 + 0.55 * edge) * variation) {
		return 0.0;
	}
	vec2 o = hash22(c) * 0.6 + 0.2;
	vec2 lp = (fract(uv / 0.15) - o) * 0.15;
	float a = hash12(c + 1.0) * 6.2831;
	vec2 rp = vec2(cos(a) * lp.x - sin(a) * lp.y, sin(a) * lp.x + cos(a) * lp.y);
	float e = length(rp / vec2(0.058, 0.027));
	float clump = fbm(uv * 0.9 + 3.0);
	return step(e, 1.0) * step(0.3 + (1.0 - edge) * 0.55, clump);
}

// Altura do piso ou da parede (1 = face da peça, 0 = fundo da junta), só com a geometria de cada
// padrão: é o que o raio do parallax percorre. As medidas são as mesmas de surf().
float relief_h(vec2 uv, float soft) {
	if (pattern == 2) {
		vec2 bs = vec2(0.24, 0.075) * scale;
		vec2 q = uv / bs;
		q.x += mod(floor(q.y), 2.0) * 0.5;
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * bs;
		return smoothstep(0.003 * scale, 0.008 * scale + soft, min(dd.x, dd.y)) * (0.90 + 0.10 * hash12(floor(q)));
	}
	if (pattern == 6 || pattern == 3 || pattern == 16) {
		vec2 f = fract(uv / scale);
		vec2 dd = min(f, 1.0 - f) * scale;
		float half_joint = pattern == 6 ? 0.006 : 0.002;
		return smoothstep(half_joint * 0.6, half_joint * 1.8 + soft, min(dd.x, dd.y)) * (0.92 + 0.08 * hash12(floor(uv / scale)));
	}
	if (pattern == 9) {
		float tw = 0.22 * scale;
		float tl = 0.32 * scale;
		float u = uv.x + mod(floor(uv.y / tl), 2.0) * tw * 0.5;
		return sin(fract(u / tw) * PI) * 0.72 + fract(uv.y / tl) * 0.28;
	}
	if (pattern == 12) {
		vec2 v = voronoi(uv / 0.07);
		return smoothstep(0.02, 0.17 + soft * 14.0, v.x) * (0.82 + 0.18 * v.y);
	}
	if (pattern == 17) {
		vec2 q = uv / 0.2;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		bool hor = mod(cell.x + cell.y, 2.0) < 1.0;
		vec2 g = fract(hor ? vec2(f.x, f.y * 2.0) : vec2(f.x * 2.0, f.y));
		vec2 dd = min(g, 1.0 - g) * (hor ? vec2(0.2, 0.1) : vec2(0.1, 0.2));
		return smoothstep(0.002, 0.010 + soft, min(dd.x, dd.y));
	}
	if (pattern == 18) {
		if (scale < 1.5) {
			return smoothstep(0.36, 0.22, length(fract(uv / 0.0416) - 0.5));
		}
		return smoothstep(0.34, 0.18, abs(fract((scale < 2.5 ? uv.y : uv.x) / 0.0833) - 0.5));
	}
	return 1.0;
}

// fundura do relevo em metros
float relief_depth() {
	if (pattern == 2) return 0.011 * scale;
	if (pattern == 3) return 0.004;
	if (pattern == 6) return 0.012;
	if (pattern == 9) return 0.055 * scale;
	if (pattern == 12) return 0.016;
	if (pattern == 16) return 0.004;
	if (pattern == 17) return 0.013;
	if (pattern == 18) return 0.007;
	return 0.0;
}

// O raio da câmera (view em tangente, bitangente e normal) desce até bater na peça ou na junta.
// Devolve o ponto e quanto daquele fundo fica na sombra das bordas.
vec3 relief_hit(vec2 uv, vec3 view, float fw, float amount) {
	float soft = fw * 0.7;
	vec2 dir = -view.xy / max(view.z, 0.22) * relief_depth() * amount;
	float cur = 0.0;
	vec2 q = uv;
	float hd = 1.0 - relief_h(q, soft);
	float before = hd;
	for (int i = 0; i < 7; i++) {
		if (cur >= hd) {
			break;
		}
		before = hd;
		q += dir / 7.0;
		cur += 1.0 / 7.0;
		hd = 1.0 - relief_h(q, soft);
	}
	if (cur > 0.0) {
		float after = hd - cur;
		float past = before - (cur - 1.0 / 7.0);
		q -= dir / 7.0 * clamp(after / (after - past - 1e-5), 0.0, 1.0);
	}
	return vec3(q, clamp(1.0 - relief_h(q, soft), 0.0, 1.0) * amount);
}

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (cut_mode == 1 && shadow_pass < 0.5 && cv_active_floor(building_id, MODEL_MATRIX[3].y + base_y)
			&& cv_cut_wall(wpos, main_fwd)) {
		discard;
	}

	vec3 n = normalize(wnrm);
	if (two_sided && !FRONT_FACING) {
		n = -n;
	}
	vec3 an = abs(n);
	vec2 uv;
	vec3 T;
	vec3 B;
	if (an.y > 0.6) {
		uv = wpos.xz;
		T = vec3(1.0, 0.0, 0.0);
		B = vec3(0.0, 0.0, 1.0);
	} else if (an.x > an.z) {
		uv = vec2(wpos.z, wpos.y);
		T = vec3(0.0, 0.0, 1.0);
		B = vec3(0.0, 1.0, 0.0);
	} else {
		uv = vec2(wpos.x, wpos.y);
		T = vec3(1.0, 0.0, 0.0);
		B = vec3(0.0, 1.0, 0.0);
	}
	// Em fachadas giradas, projetar no eixo da própria alvenaria. Antes
	// o comprimento do tijolo crescia até 41% nas casas em diagonal.
	if (building_id >= 0.0 && (pattern == 1 || pattern == 2 || pattern == 3 || pattern == 4 || pattern == 9 || pattern == 15)) {
		vec3 point = wpos - MODEL_MATRIX[3].xyz;
		if (an.y < 0.02) {
			T = normalize(vec3(n.z, 0.0, -n.x));
			B = vec3(0.0, 1.0, 0.0);
			uv = vec2(dot(point, T), point.y);
		} else if (an.y > 0.999) {
			T = normalize(MODEL_MATRIX[0].xyz);
			B = normalize(MODEL_MATRIX[2].xyz);
			uv = vec2(dot(point, T), dot(point, B));
		} else if (an.y > 0.6 && pattern == 9) {
			T = normalize(vec3(n.z, 0.0, -n.x));
			B = cross(n, T);
			uv = vec2(dot(point, T), dot(point, B));
		}
	}
	vec2 px = max(fwidth(uv), vec2(1e-5));
	float fw = length(px);
	float vert = an.y > 0.6 ? 0.0 : 1.0;
	if (pattern == 21 && leaf_cover(uv, fw, UV) < 0.5) {
		discard;
	}
	vec2 uv_top = uv;
	// parallax nos pisos de chão: o raio da câmera entra na grama, na terra e na areia
	int gk = pattern == 8 ? G_GRASS : (pattern == 22 ? G_DIRT : (pattern == 7 ? G_SAND : 0));
	if (gk != 0 && an.y > 0.6 && shadow_pass < 0.5) {
		vec3 Vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float glen = gk == G_GRASS ? scale : 1.0;
		vec2 u0 = gk == G_GRASS ? uv : uv / scale;
		vec2 u1 = g_pom(gk, u0, Vw, fw, wpos.y, glen, g_pom_amount(fw));
		uv = gk == G_GRASS ? u1 : u1 * scale;
	}
	float sunk = 0.0;
	if (gk == 0 && shadow_pass < 0.5 && bump > 0.0) {
		float fit = clamp((pattern == 9 ? 0.05 : 0.016) - fw, 0.0, 0.01) * 100.0;
		if (fit > 0.0 && relief_depth() > 0.0) {
			vec3 Vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
			vec3 hit = relief_hit(uv, vec3(dot(Vw, T), dot(Vw, B), dot(Vw, n)), fw, fit);
			uv = hit.xy;
			sunk = hit.z;
		}
	}
	float r0 = rough;
	float ao = 1.0;
	vec4 s0;
	vec2 blades = vec2(0.0);
	bool natural = pattern == 8 || pattern == 22;
	if (natural) {
		// grama e terra: ladrilhos desenhados, com a inclinação já pronta
		vec4 gd = vec4(dFdx(uv_top), dFdy(uv_top));
		if (pattern == 8) {
			s0 = g_grass(uv, gd, fw, color_a.rgb, color_b.rgb, 0.0, scale, r0, blades);
		} else {
			s0 = g_dirt(uv / scale, gd / scale, fw / scale, color_a.rgb, color_b.rgb, r0, blades);
		}
		ao = g_ao(pattern == 8 ? G_GRASS : G_DIRT, s0.a);
	} else {
		s0 = surf(uv, fw, px, vert, r0, ao);
	}
	vec3 albedo = s0.rgb * (1.0 - 0.45 * sunk);
	ao *= 1.0 - 0.35 * sunk;
	// A distância e nos perfis econômicos usamos o gradiente da própria
	// amostra. Poupa duas avaliações completas do material por fragmento.
	if (natural) {
		n = normalize(n + (T * blades.x + B * blades.y) * bump * (1.0 - smoothstep(0.02, 0.30, fw) * 0.8));
	} else if (pattern == 1 || pattern == 15) {
		bool slab = pattern == 15;
		float amount = slab && cut_mode != 2 ? 0.43 : 1.0;
		// A fotografia já traz os poros e a aspereza. Basta uma leitura
		// por canal, mesmo nos níveis mais altos de qualidade.
		vec2 gr = cv_masonry(slab, uv, max(px.x, px.y), amount, albedo, r0, ao);
		n = normalize(n + (T * gr.x + B * gr.y) * bump);
	} else if (bump > 0.0 && (cv_weather.z < 1.5 || fw > 0.08)) {
		vec3 dx = dFdx(wpos);
		vec3 dy = dFdy(wpos);
		vec3 r1 = cross(dy, n);
		vec3 r2 = cross(n, dx);
		float det = dot(dx, r1);
		vec3 grad = dFdx(s0.a) * r1 + dFdy(s0.a) * r2;
		float k = bump * 0.012 * clamp(1.0 - fw * 30.0, 0.15, 1.0);
		n = normalize(n - grad * (k * sign(det) / max(abs(det), 1e-10)));
	} else if (bump > 0.0) {
		float e = max(fw * 0.6, 0.004);
		float rx = r0;
		float ry = r0;
		float a1 = 1.0;
		float hx = surf(uv + vec2(e, 0.0), fw, px, vert, rx, a1).a;
		float hy = surf(uv + vec2(0.0, e), fw, px, vert, ry, a1).a;
		float k = bump * 0.012 / e;
		k *= clamp(1.0 - fw * 30.0, 0.15, 1.0);
		vec3 nb = normalize(n - (T * (hx - s0.a) + B * (hy - s0.a)) * k);
		n = nb;
	}
	// Oclusão curta e contínua no pé da parede, inclusive quando a
	// oclusão em espaço de tela perde a borda no zoom mais aberto.
	if (cut_mode == 1 && an.y < 0.02) {
		float above = wpos.y - (MODEL_MATRIX[3].y + base_y);
		ao *= mix(0.66, 1.0, smoothstep(0.0, 0.28, above));
	}
	albedo *= COLOR.rgb * tint.rgb;
	// Pisos e acabamentos identificados por prédio são protegidos pela
	// cobertura. Calçadas, asfalto, piso tátil e terra acumulam chuva.
	bool exposed = building_id < 0.0 || cut_mode == 2;
	if (outer_wall && an.y < 0.5) {
		// A umidade sobe do solo, sem recomeçar em cada pavimento.
		float above = wpos.y - MODEL_MATRIX[3].y;
		float stain = vnoise(vec2(uv.x, above) * 0.6);
		float grain = mix(0.5, vnoise(uv * 7.0), 1.0 - smoothstep(0.04, 0.12, fw));
		cv_wall_weather(wpos.xz, above, stain, grain, cv_wet, albedo, r0, ao);
	} else if (exposed && an.y > 0.6 && (pattern == 5 || pattern == 6 || pattern == 9 ||
			pattern == 12 || pattern == 15 || pattern == 16 || pattern == 17 || pattern == 20 || pattern == 22)) {
		cv_weathering(cv_region(wpos.xz, 0.0), 0.42 + 0.39 * s0.a, cv_wet, albedo, r0);
	}
	if (exposed && an.y > 0.6 && (pattern == 6 || pattern == 12)) {
		vec2 slope;
		float paving_roughness;
		vec3 cement = cv_paving(wpos.xz, fw * 0.7, slope, paving_roughness);
		albedo *= clamp(cement * (pattern == 6 ? 3.51 : 5.54), vec3(0.49), vec3(1.45));
		r0 = mix(r0, paving_roughness, 0.47);
		n = normalize(n + vec3(slope.x, 0.0, -slope.y) * bump);
	}
	float wet = exposed ? cv_wet * clamp(n.y, 0.0, 1.0) : 0.0;
	albedo *= 1.0 - 0.35 * wet;
	r0 = mix(r0, 0.30, wet);
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	if (exposed && cv_weather.y > 0.001 && (pattern == 5 || pattern == 6 || pattern == 12 ||
			pattern == 15 || pattern == 16 || pattern == 17 || pattern == 18 || pattern == 22)) {
		cv_puddle(wpos.xz, fw, -0.055, wnrm.y, mat3(VIEW_MATRIX), NORMAL, albedo, r0);
	}
	ALBEDO = albedo;
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	if (pattern == 8) {
		BACKLIGHT = albedo * 0.3 * s0.a;
	}
	ROUGHNESS = r0;
	METALLIC = metal;
	if (emission_strength > 0.0) {
		EMISSION = emission_color.rgb * emission_strength;
	}
}
