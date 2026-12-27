shader_type spatial;
// Superfície procedural do Cidades Vivas: um único shader desenha reboco, tijolo, piso, madeira,
// asfalto, calçada, areia, grama, telha, tecido, metal e pedra portuguesa, em metros locais
// (sem UV), com relevo (bump) e filtro contra serrilhado de longe. Também faz:
// - recorte de paredes (cutaway) do prédio onde o jogador está, como nos simuladores de vida;
// - recuo do pilar que está na frente da pessoa acompanhada, com a sombra preservada.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 cv_focus;
global uniform float cv_xray;
global uniform float cv_cut_building;
global uniform float cv_cut_height;
global uniform float cv_wet;
global uniform float cv_wet_z;   // só molha daqui para fora (z do mundo); o padrão molha tudo

instance uniform float building_id = -1.0;
instance uniform float base_y = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float lit = 0.0; // só para manter os índices iguais aos do vidro

uniform int pattern = 0;
uniform vec4 color_a : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 color_b : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float scale = 1.0;
uniform sampler2D map_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D map_nor_gl : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D map_arm : filter_linear_mipmap_anisotropic, repeat_enable;
// Largura em metros, média linear do albedo, participação da cor e força da normal.
instance uniform float reality_finish = 0.0;
uniform bool studio_surface = false;
uniform vec4 map_params = vec4(0.0);
uniform sampler2D floor_contact : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec2 floor_span = vec2(0.0);
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float variation = 1.0;
uniform int cut_mode = 0; // 0 sem recorte, 1 parede, 2 abertura local no pilar
uniform bool two_sided = false;
uniform float emission_strength = 0.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);

varying vec3 wpos;
// recortes (raio-x, parede cortada) valem só para a câmera: na passada de sombra o telhado e a
// parede continuam fazendo sombra, senão a sombra ganha um buraco sem sentido
#include "res://assets/shaders/ground.gdshaderinc"

varying vec3 main_fwd;
varying float shadow_pass;
// O lote estático já vem em metros do mundo. A malha de uma dobradiça,
// cadeira ou gaveta guarda os mesmos metros em relação ao próprio pivô.
varying vec3 grain_pos;
varying vec3 grain_normal;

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
	// de longe a junta é mais fina que um pixel: clareia na proporção em vez de virar um risco grosso
	return (1.0 - smoothstep(w, w + fw * 0.8, d)) * clamp(2.0 * w / fw, 0.0, 1.0);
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
vec4 surf(vec2 uv, float fw, float vert, inout float rough_out, inout float ao_out) {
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
		float n = fbm(uv * 6.0 / scale);
		float big = fbm(uv * 0.35);
		col = ca * (0.93 + 0.1 * n * var) * (0.96 + 0.08 * big * var);
		h = n;
	} else if (pattern == 2) { // tijolo à vista
		vec2 bs = vec2(0.24, 0.075) * scale;
		vec2 q = uv / bs;
		float row = floor(q.y);
		q.x += mod(row, 2.0) * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * bs;
		float m = 0.008 * scale;
		float mortar = max(seam(dd.x, m, fw), seam(dd.y, m, fw));
		float r = hash12(cell);
		vec3 brick = ca * (0.8 + 0.35 * r * var) * (0.9 + 0.15 * fbm(uv * 25.0));
		col = mix(brick, cb, mortar);
		h = (1.0 - mortar) * 0.8 + fbm(uv * 40.0) * 0.2;
	} else if (pattern == 3) { // cerâmica / azulejo
		vec2 q = uv / scale;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * scale;
		float g = max(seam(dd.x, 0.0019, fw), seam(dd.y, 0.0019, fw));
		float r = hash12(cell);
		vec3 tile = ca * (0.95 + 0.08 * r * var) + vec3(0.02) * fbm(uv * 8.0);
		col = mix(tile, cb, g);
		h = 1.0 - g;
		rough_out = mix(rough, 0.9, g);
	} else if (pattern == 4 || pattern == 24) { // réguas de piso / folheado contínuo de móvel
		float pw = 0.14 * scale;
		float row = floor(uv.y / pw);
		float len = 1.6 * scale;
		float off = hash12(vec2(row, 3.1)) * len;
		float u = uv.x + off;
		float plank = floor(u / len);
		float fy = fract(uv.y / pw) * pw;
		float fx = fract(u / len) * len;
		float edge = pattern == 24 ? 0.0 : max(seam(min(fy, pw - fy), 0.0015, fw), seam(min(fx, len - fx), 0.0015, fw));
		float r = pattern == 24 ? 0.4 : hash12(vec2(plank, row));
		float wood_u = pattern == 24 ? uv.x : u;
		float grain_detail = 1.0 - smoothstep(0.006, 0.025, fw);
		float grain = mix(0.5, fbm(vec2(wood_u * 3.0, uv.y * 60.0) + r * 10.0), grain_detail);
		float rings = mix(0.5, sin(uv.y * 90.0 + grain * 6.0 + r * 20.0) * 0.5 + 0.5, grain_detail);
		vec3 wood = mix(ca, cb, 0.35 * rings * var + 0.4 * r * var) * (0.92 + 0.16 * grain);
		col = mix(wood, cb * 0.45, edge * 0.9);
		h = (1.0 - edge) * 0.7 + grain * 0.3;
		rough_out = clamp(rough + (grain - 0.5) * 0.12 + edge * 0.2, 0.08, 1.0);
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
		float j = max(seam(dd.x, 0.006, fw), seam(dd.y, 0.006, fw));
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
	} else if (pattern == 8) { // grama
		float r8;
		vec4 g = g_grass(uv, fw, ca, cb, 0.0, scale, r8);
		col = g.rgb;
		h = g.a;
		rough_out = r8;
		ao_out = g_ao(G_GRASS, h);
	} else if (pattern == 22) { // terra com pedrinhas e rachadura
		float r22;
		vec4 g = g_dirt(uv / scale, fw, ca, cb, r22);
		col = g.rgb;
		h = g.a;
		rough_out = r22;
		ao_out = g_ao(G_DIRT, h);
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
		float weave_detail = 1.0 - smoothstep(0.0015 * scale, 0.006 * scale, fw);
		float weave = mix(0.25, wx * wy, weave_detail);
		col = ca * (0.9 + 0.12 * weave) * (0.95 + 0.1 * fbm(uv * 4.0));
		h = weave;
		rough_out = 1.0;
	} else if (pattern == 11) { // metal escovado
		float br = mix(0.5, fbm(vec2(uv.x * 2.0, uv.y * 120.0)), 1.0 - smoothstep(0.003, 0.015, fw));
		col = ca * (0.94 + 0.1 * br);
		h = br * 0.3;
		rough_out = clamp(rough + (br - 0.5) * 0.14, 0.08, 1.0);
	} else if (pattern == 12) { // pedra portuguesa em ondas
		vec2 v = voronoi(uv / 0.07);
		float stone = smoothstep(0.02, 0.08 + fw * 8.0, v.x);
		vec2 q = uv * (4.3 / scale);
		float wave = sin(q.x * 0.9 + sin(q.y * 0.55) * 2.2);
		float band = smoothstep(0.28 - fw * 20.0, 0.42 + fw * 20.0, sin(q.y * 0.42 + wave * 1.4));
		band *= 0.85;
		vec3 sc = mix(ca, cb, band) * (0.86 + 0.24 * v.y);
		vec3 sand = vec3(0.42, 0.38, 0.31);
		col = mix(mix(sc * 0.6, sand, 0.35), sc, stone);
		// pedra solta ou afundada aqui e ali
		col *= 1.0 - 0.18 * smoothstep(0.7, 0.9, fbm(uv * 0.8)) * var;
		h = stone;
	} else if (pattern == 13 || pattern == 23) { // tapete / carpete comercial em placas
		// Fibras abaixo de um pixel convergem para a média, em vez de cintilar na câmera.
		float fine = 1.0 - smoothstep(0.0015, 0.006, fw);
		float n = mix(0.5, hash12(floor(uv * 260.0)), fine);
		col = ca * (0.9 + 0.16 * n) * (0.96 + 0.08 * fbm(uv * 3.0));
		h = n;
		if (pattern == 23) {
			vec2 cell = floor(uv / scale);
			vec2 edge = min(fract(uv / scale), 1.0 - fract(uv / scale)) * scale;
			float joint = max(seam(edge.x, 0.0008, fw), seam(edge.y, 0.0008, fw));
			float tile_detail = 1.0 - smoothstep(scale * 0.025, scale * 0.12, fw);
			float pile = mod(cell.x + cell.y, 2.0);
			col *= 1.0 - (0.035 * pile + 0.025 * hash12(cell)) * variation;
			col = mix(col, cb, joint * 0.3 * tile_detail);
			h -= joint * 0.15 * tile_detail;
		}
		rough_out = 0.98;
	} else if (pattern == 14) { // couro / plástico liso
		float n = fbm(uv * 30.0);
		col = ca * (0.95 + 0.08 * n);
		float detail = 1.0 - smoothstep(0.001, 0.009, fw);
		float pores = (vnoise(uv * 310.0) - 0.5) * detail;
		h = n * 0.36 + pores * 0.12;
		rough_out = clamp(rough + (n - 0.5) * 0.19 - pores * 0.13, 0.14, 0.96);
		ao_out = 1.0 - max(-pores, 0.0) * 0.18;
	} else if (pattern == 15) { // lajota de cimento queimado / piso industrial
		float n = fbm(uv * 1.2);
		float n2 = fbm(uv * 12.0);
		col = ca * (0.9 + 0.15 * n * var) * (0.97 + 0.06 * n2);
		h = n2 * 0.4;
	} else if (pattern == 16) { // ladrilho hidráulico: quatro ladrilhos formam a flor
		vec2 q = uv / scale;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 dd = min(f, 1.0 - f) * scale;
		float grout = max(seam(dd.x, 0.002, fw), seam(dd.y, 0.002, fw));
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
		float j = max(seam(dd.x, 0.004, fw), seam(dd.y, 0.004, fw));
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
		float j = max(seam(dd.x, 0.0019, fw), seam(dd.y, 0.0019, fw));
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

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	grain_pos = VERTEX;
	grain_normal = NORMAL;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	// Recorte de paredes do prédio onde está o foco (jogador ou binóculo).
	if (cut_mode == 1 && shadow_pass < 0.5 && abs(building_id - cv_cut_building) < 0.5) {
		vec3 fwd = normalize(main_fwd);
		vec2 f2 = normalize(fwd.xz);
		float side = dot(wpos.xz - cv_focus.xz, f2);
		if (side < 0.6 && wpos.y > base_y + cv_cut_height) {
			discard;
		}
	}
	// A distância horizontal identifica o pilar entre o olho e a pessoa
	// acompanhada. O recorte é plano, com uma tampa abaixo dele.
	if (cut_mode == 2 && cv_xray > 0.0 && cv_cut_height < 1.4 && shadow_pass < 0.5 && wpos.y > 0.662) {
		vec2 center = cv_focus.xz - normalize(main_fwd.xz) * cv_xray;
		if (distance(center, wpos.xz) < 0.97) {
			discard;
		}
	}

	vec3 n = normalize(grain_normal);
	if (two_sided && !FRONT_FACING) {
		n = -n;
	}
	vec3 an = abs(n);
	vec2 uv;
	vec3 T;
	vec3 B;
	if (an.y > 0.6) {
		uv = grain_pos.xz;
		T = vec3(1.0, 0.0, 0.0);
		B = vec3(0.0, 0.0, 1.0);
	} else if (an.x > an.z) {
		uv = grain_pos.zy;
		T = vec3(0.0, 0.0, 1.0);
		B = vec3(0.0, 1.0, 0.0);
	} else {
		uv = grain_pos.xy;
		T = vec3(1.0, 0.0, 0.0);
		B = vec3(0.0, 1.0, 0.0);
	}
	float fw = max(length(fwidth(uv)), 1e-5);
	float vert = an.y > 0.6 ? 0.0 : 1.0;
	if (pattern == 21 && leaf_cover(uv, fw, UV) < 0.5) {
		discard;
	}
	// parallax nos pisos de chão: o raio da câmera entra na grama, na terra e na areia
	int gk = pattern == 8 ? G_GRASS : (pattern == 22 ? G_DIRT : (pattern == 7 ? G_SAND : 0));
	if (gk != 0 && an.y > 0.6 && shadow_pass < 0.5) {
		vec3 Vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float glen = gk == G_GRASS ? scale : 1.0;
		vec2 u0 = gk == G_GRASS ? uv : uv / scale;
		vec2 u1 = g_pom(gk, u0, Vw, fw, wpos.y, glen, g_pom_amount(fw));
		uv = gk == G_GRASS ? u1 : u1 * scale;
	}
	float r0 = rough;
	float ao = 1.0;
	// Os mapas medidos já contêm o ruído fino destes acabamentos. Evita
	// calcular várias oitavas de ruído por cima da fibra, da chapa e do reboco.
	// Pisos e azulejos preservam as juntas e a variação entre placas.
	bool mapped_base = map_params.x > 0.0 && (
		pattern == 1 || pattern == 10 || pattern == 11 || pattern == 13 ||
		pattern == 14 || pattern == 15 || pattern == 24);
	vec4 s0 = vec4(color_a.rgb, 0.5);
	if (mapped_base) {
		if (pattern == 24) {
			s0.rgb = mix(color_a.rgb, color_b.rgb, 0.33 * variation);
		} else if (pattern == 10 || pattern == 13) {
			r0 = 0.98;
		}
	} else {
		s0 = surf(uv, fw, vert, r0, ao);
	}
	vec3 albedo = s0.rgb;
	// Para acabamentos sem normal map, transporta as derivadas da altura
	// para os dois eixos do material. Reaproveita a única avaliação de surf().
	if (map_params.x <= 0.0 && bump > 0.0) {
		vec2 dx = dFdx(uv);
		vec2 dy = dFdy(uv);
		float hx = dFdx(s0.a);
		float hy = dFdy(s0.a);
		float det = dx.x * dy.y - dx.y * dy.x;
		float fade = 1.0 - smoothstep(0.018, 0.055, fw);
		if (abs(det) > 1e-10 && fade > 0.0) {
			vec2 slope = vec2(hx * dy.y - hy * dx.y, hy * dx.x - hx * dy.x) / det;
			slope = clamp(slope * (bump * 0.012 * fade), vec2(-0.7), vec2(0.7));
			n = normalize(n - T * slope.x - B * slope.y);
		}
	}
	float metal_finish = metal;
	if (map_params.x > 0.0) {
		vec2 tex_uv = uv / map_params.x;
		// Placas comerciais assentadas em quartos de volta. Cada placa tem
		// orientação de trama própria, mantendo a densidade em metros.
		bool rotate_pile = false;
		if (pattern == 23) {
			vec2 cell = floor(uv / scale);
			rotate_pile = mod(cell.x + cell.y, 2.0) > 0.5;
			tex_uv = (rotate_pile ? vec2(-uv.y, uv.x) : uv) / (map_params.x * 2.15);
			tex_uv += hash22(cell);
			albedo *= mix(0.87, 1.12, hash12(cell + 4.2));
		}
		vec3 dye = texture(map_diff, tex_uv).rgb;
		vec3 arm = texture(map_arm, tex_uv).rgb;
		vec3 detail = texture(map_nor_gl, tex_uv).rgb * 2.0 - 1.0;
		// Mantém a paleta da empresa e as variações reais da fibra e do veio.
		float value = dot(dye, vec3(0.25, 0.60, 0.15));
		vec3 grain = mix(vec3(value), dye, 0.28) / map_params.y;
		albedo *= mix(vec3(1.0), clamp(grain, vec3(0.18), vec3(2.2)), map_params.z);
		if (studio_surface) {
			// Cor medida do revestimento com parte da direção de arte do cômodo.
			albedo = mix(albedo, dye, 0.73);
			metal_finish = arm.b;
			r0 = arm.g;
		}
		ao *= arm.r;
		if (pattern == 11 && metal > 0.35) {
			metal_finish = mix(metal, arm.b, 0.25);
		}
		if (cv_luz_liga > 0.5) {
			// na casa cada acabamento guarda o próprio brilho; o mapa só diz onde ele muda
			r0 = clamp(r0 + (arm.g - textureLod(map_arm, tex_uv, 12.0).g) * 1.15, 0.09, 1.0);
		} else {
			r0 = clamp(mix(r0, arm.g, 0.48), 0.11, 0.99);
		}
		if (rotate_pile) {
			detail.xy = vec2(-detail.y, detail.x);
		}
		vec3 slope = T * detail.x - B * detail.y;
		n = normalize(n + (slope - n * dot(n, slope)) * map_params.w);
	}
	if (pattern == 10 && fw < 0.03) {
		// estofado e colcha nunca ficam lisos: ondas largas de uso, medidas em três pontos
		// (a derivada da tela vem em blocos de 2x2 e deixava o pano com cara de plástico)
		vec2 q = uv * 3.1 + 0.9 * vec2(sin(uv.y * 5.3 + uv.x * 1.7), sin(uv.x * 4.1 - uv.y * 2.3));
		float fold = fbm(q);
		vec2 slope = vec2(fbm(q + vec2(0.09, 0.0)) - fold, fbm(q + vec2(0.0, 0.09)) - fold) / 0.09;
		slope *= 0.085 * clamp(bump * 3.0, 0.0, 1.0) * (1.0 - smoothstep(0.012, 0.03, fw));
		n = normalize(n - T * slope.x - B * slope.y);
		albedo *= 0.90 + 0.20 * smoothstep(0.3, 0.7, fold);      // pelo do pano deitado para cada lado
	} else if (pattern == 13) {
		// tapete pisado: o pelo deitado muda de tom em manchas largas, e de perto aparecem os tufos
		float brush = smoothstep(0.40, 0.60, fbm(uv * vec2(1.5, 2.3) + fbm(uv * 0.9) * 1.4));
		albedo *= mix(0.90, 1.04, brush);
		float near = 1.0 - smoothstep(0.0022, 0.0065, fw);
		if (near > 0.0) {
			vec2 q = uv * 95.0;
			float tuft = vnoise(q);
			vec2 slope = vec2(vnoise(q + vec2(0.3, 0.0)) - tuft, vnoise(q + vec2(0.0, 0.3)) - tuft) / 0.3;
			n = normalize(n - (T * slope.x + B * slope.y) * 0.16 * near);
			albedo *= 1.0 - 0.14 * near * smoothstep(0.55, 0.15, tuft);
		}
	}
	float brilho = 0.5;
	if (cv_luz_liga > 0.5) {
		if (pattern == 3 || pattern == 16 || pattern == 6) {
			// nenhuma peça assenta no mesmo plano: cada uma devolve a janela num lugar um pouco diferente
			vec2 peca = floor(uv / scale);
			vec2 torto = (hash22(peca + 0.7) - 0.5) * (pattern == 6 ? 0.007 : 0.014);
			n = normalize(n + T * torto.x + B * torto.y);
			r0 = clamp(r0 + (hash12(peca + 1.9) - 0.5) * 0.07, 0.06, 1.0);
			brilho = 0.56;
		} else if (pattern == 1 || pattern == 13) {
			brilho = 0.30;                         // tinta fosca e lã quase não espelham
		} else if (pattern == 10) {
			brilho = 0.36;
		}
		if (r0 < 0.7 && fw < 0.03 && pattern != 10 && pattern != 13) {
			// mão, pano e poeira: o polido nunca é igual na peça inteira
			float uso = fbm(uv * 2.7 + 11.0) - 0.47;
			r0 = clamp(r0 + uso * 0.20 * (1.0 - r0), 0.06, 1.0);
		}
	}
	// A rotação da peça transporta também o relevo e a escovação.
	n = normalize(MODEL_NORMAL_MATRIX * n);
	albedo *= COLOR.rgb * tint.rgb;
	float wet = cv_wet * clamp(n.y, 0.0, 1.0) * smoothstep(cv_wet_z - 0.02, cv_wet_z + 0.12, wpos.z);
	if (wet > 0.3 && cv_wet_z > -9999.0) {
		// poças nos pontos baixos: contorno mole, espelho escuro
		vec2 pq = wpos.xz * 0.55;
		float pd = sin(pq.x * 1.7 + sin(pq.y * 1.3) * 1.6) * sin(pq.y * 1.9 + sin(pq.x * 1.1) * 1.4) + 0.35 * sin(pq.x * 4.3 + pq.y * 3.1);
		float puddle = smoothstep(0.42, 0.62, pd) * smoothstep(0.45, 0.9, cv_wet) * step(wpos.y, 0.2);
		wet = min(1.0, wet + 0.35 * puddle);
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), puddle * 0.9));
		r0 = mix(r0, 0.03, puddle);
		albedo *= 1.0 - 0.45 * puddle;
	}
	albedo *= 1.0 - 0.35 * wet;
	ALBEDO = albedo;
	if (floor_span.x > 0.0) {
		float contact = texture(floor_contact, grain_pos.xz / floor_span).r;
		ao *= contact;
		if (OUTPUT_IS_SRGB && reality_finish > 0.5) {
			// A oclusão do modo de compatibilidade não afeta toda a luz direta.
			ALBEDO *= mix(1.0,contact,0.62);
		}
	}
	AO = ao;
	AO_LIGHT_AFFECT = floor_span.x > 0.0 ? 0.80 : 0.5;
	if (pattern == 8) {
		BACKLIGHT = albedo * 0.3 * s0.a;
	}
	ROUGHNESS = mix(r0, 0.12, wet);
	METALLIC = metal_finish;
	SPECULAR = mix(brilho, 0.5, wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Verniz conserva a fibra sob o reflexo. Aço segue a direção da escovação.
	if (pattern == 24 || pattern == 4) {
		CLEARCOAT = (1.0 - smoothstep(0.3, 0.65, rough)) * (pattern == 24 ? 0.42 : 0.22);
		CLEARCOAT_ROUGHNESS = clamp(r0 * 0.62, 0.15, 0.43);
	} else if (pattern == 11 && metal > 0.35) {
		vec3 axis = mat3(MODEL_MATRIX) * T;
		vec3 tangent = axis - n * dot(axis, n);
		if (dot(tangent, tangent) > 1e-5) {
			TANGENT = normalize((VIEW_MATRIX * vec4(tangent, 0.0)).xyz);
			BINORMAL = cross(NORMAL, TANGENT);
			ANISOTROPY = 0.58 * metal;
		}
	}
	if (pattern == 10 || pattern == 13) {      // a penugem do tecido pega luz de raspão
		RIM = 0.3;
		RIM_TINT = 0.75;
	} else if (pattern == 4) {                 // piso pisado: brilho desigual, de pano e de sola
		ROUGHNESS = clamp(ROUGHNESS + (fbm(uv * 0.8) - 0.45) * 0.34, 0.12, 1.0);
	}
	if (emission_strength > 0.0) {
		EMISSION = emission_color.rgb * emission_strength;
	}
	LUZ_DA_CASA
}
