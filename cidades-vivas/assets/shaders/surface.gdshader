shader_type spatial;
// Superfície procedural do Cidades Vivas: um único shader desenha reboco, tijolo, piso, madeira,
// asfalto, calçada, areia, grama, telha, tecido, metal e pedra portuguesa, em coordenadas de mundo
// (sem UV), com relevo (bump) e filtro contra serrilhado de longe. Também faz:
// - recorte de paredes (cutaway) do prédio onde o jogador está, como nos simuladores de vida;
// - "raio-x": abre um círculo pontilhado em tudo o que fica entre a câmera e o jogador.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec3 cv_focus;
global uniform float cv_xray;
global uniform float cv_cut_building;
global uniform float cv_cut_height;
global uniform float cv_wet;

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
uniform int cut_mode = 0; // 0 nada, 1 parede (cutaway + raio-x), 2 só raio-x
uniform bool two_sided = false;
uniform float emission_strength = 0.0;
uniform vec4 emission_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);

varying vec3 wpos;
// recortes (raio-x, parede cortada) valem só para a câmera: na passada de sombra o telhado e a
// parede continuam fazendo sombra, senão a sombra ganha um buraco sem sentido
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
vec4 surf(vec2 uv, float fw, inout float rough_out, inout float ao_out) {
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
		float g = max(seam(dd.x, 0.003, fw), seam(dd.y, 0.003, fw));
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
		float edge = max(seam(min(fy, pw - fy), 0.0015, fw), seam(min(fx, len - fx), 0.0015, fw));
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
		float j = max(seam(dd.x, 0.006, fw), seam(dd.y, 0.006, fw));
		float r = hash12(cell);
		float sp = hash12(floor(uv * 120.0));
		col = ca * (0.92 + 0.1 * r * var) * (0.94 + 0.08 * sp) * (0.92 + 0.12 * fbm(uv * 1.5));
		col = mix(col, cb, j);
		h = (1.0 - j) * 0.8 + sp * 0.2;
	} else if (pattern == 7) { // areia
		vec2 w = uv + vec2(fbm(uv * 0.4) * 3.0, 0.0);
		float rip = sin(w.y * 7.0 + fbm(uv * 1.3) * 5.0) * 0.5 + 0.5;
		float grain = hash12(floor(uv * 200.0));
		col = ca * (0.93 + 0.08 * rip * var + 0.06 * grain) * (0.95 + 0.1 * fbm(uv * 0.3));
		col = mix(col, cb, smoothstep(0.55, 0.75, fbm(uv * 0.12)) * 0.4);
		h = rip * 0.6 + grain * 0.4;
	} else if (pattern == 8) { // grama
		float n = fbm(uv * 0.6);
		float blades = hash12(floor(uv * 90.0));
		float clumps = fbm(uv * 5.0);
		col = mix(ca, cb, n * var) * (0.8 + 0.3 * blades) * (0.9 + 0.2 * clumps);
		h = blades * 0.6 + clumps * 0.4;
		rough_out = 0.95;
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
		vec2 q = uv * (4.3 / scale);
		float wave = sin(q.x * 0.9 + sin(q.y * 0.55) * 2.2);
		float band = smoothstep(0.28 - fw * 20.0, 0.42 + fw * 20.0, sin(q.y * 0.42 + wave * 1.4));
		band *= 0.85;
		vec3 sc = mix(ca, cb, band) * (0.9 + 0.16 * v.y);
		col = mix(sc * 0.72, sc, stone);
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
		float n = fbm(uv * 1.2);
		float n2 = fbm(uv * 12.0);
		col = ca * (0.9 + 0.15 * n * var) * (0.97 + 0.06 * n2);
		h = n2 * 0.4;
	}
	return vec4(col, h);
}

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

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
	// Raio-x pontilhado entre a câmera e o foco.
	if (cut_mode >= 1 && cv_xray > 0.0 && shadow_pass < 0.5 && wpos.y > cv_focus.y + 0.25) {
		vec3 fwd = normalize(main_fwd);
		vec3 v = wpos - cv_focus;
		float t = dot(v, fwd);
		if (t < -0.4) {
			float r = length(v - fwd * t);
			if (r < cv_xray) {
				float a = smoothstep(cv_xray, cv_xray * 0.55, r);
				vec2 px = floor(FRAGCOORD.xy);
				float bayer = fract(dot(px, vec2(0.5, 0.25)) + 0.125 * mod(px.y, 2.0) + 0.0625 * mod(px.x + px.y, 4.0));
				if (a > bayer) {
					discard;
				}
			}
		}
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
	float fw = max(length(fwidth(uv)), 1e-5);
	float r0 = rough;
	float ao = 1.0;
	vec4 s0 = surf(uv, fw, r0, ao);
	vec3 albedo = s0.rgb;
	if (bump > 0.0) {
		float e = max(fw * 0.6, 0.004);
		float rx = r0;
		float ry = r0;
		float a1 = 1.0;
		float hx = surf(uv + vec2(e, 0.0), fw, rx, a1).a;
		float hy = surf(uv + vec2(0.0, e), fw, ry, a1).a;
		float k = bump * 0.012 / e;
		k *= clamp(1.0 - fw * 30.0, 0.15, 1.0);
		vec3 nb = normalize(n - (T * (hx - s0.a) + B * (hy - s0.a)) * k);
		n = nb;
	}
	albedo *= COLOR.rgb * tint.rgb;
	float wet = cv_wet * clamp(n.y, 0.0, 1.0);
	albedo *= 1.0 - 0.35 * wet;
	ALBEDO = albedo;
	ROUGHNESS = mix(r0, 0.12, wet);
	METALLIC = metal;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	if (emission_strength > 0.0) {
		EMISSION = emission_color.rgb * emission_strength;
	}
}
