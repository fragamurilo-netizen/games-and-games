shader_type spatial;
// Vias do mapa: asfalto com desgaste, remendos e trincas; faixas por tipo de via (rodovia com
// eixo amarelo e bordas brancas, avenida com faixas tracejadas, rua com eixo tracejado e faixa de vaga), estrada de terra
// com trilhas de pneu, ferrovia (brita e dormentes), pista de pouso, calçada (cimento, ladrilho
// hidráulico ou pedra portuguesa em ondas) e meio-fio.
// UV = (metros para o lado do eixo, metros ao longo); UV2 = (classe, cruzamento).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;
#include "res://assets/shaders/asphalt.gdshaderinc"
uniform sampler2D paving_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_rough : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
// Cobertura do pixel em metros. A tinta subpixel vai perdendo contraste sem engrossar.
float line(float x, float c, float w) {
	float fw = max(fwidth(x), 0.008);
	return clamp((0.5 * (w + fw) - abs(x - c)) / fw, 0.0, min(w / fw, 1.0));
}

// Integral de um tracejado periódico. Filtra também quando várias listras caem num pixel.
float dash(float s, float on, float period) {
	float fw = max(fwidth(s), 0.008);
	vec2 ends = (mod(s, period) + vec2(-0.5, 0.5) * fw) / period;
	vec2 coverage = floor(ends) * on + min(fract(ends) * period, vec2(on));
	return clamp((coverage.y - coverage.x) / fw, 0.0, 1.0);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	int cls = int(UV2.x + 0.5);
	float x = UV.x;
	float s = UV.y;
	float junction = clamp(UV2.y, 0.0, 1.0);
	vec2 p = wpos.xz;
	// tamanho do pixel no chão: detalhe menor que o pixel some aos poucos (sem chiado de longe)
	float px = length(fwidth(p));
	float near6 = 1.0 - smoothstep(0.05, 0.16, px);
	float near22 = 1.0 - smoothstep(0.015, 0.05, px);
	float fine = 0.5;
	if (near6 > 0.0) {
		fine = mix(0.5, vnoise(p * 6.0), near6);
	}
	float mid = vnoise(p * 0.25) * 0.72 + vnoise(p * 0.65 + 7.2) * 0.28;
	vec3 col;
	float rough = 0.85;
	vec2 relief = vec2(0.0);
	float h = fine * 0.3;
	float paint_mask = 1.0 - smoothstep(0.1, 0.6, junction);

	if (cls == 20) { // uma paginação contínua por trecho de 48 m, com juntas entre as placas
		float pick = hash12(vec2(floor(s / 48.0), sign(x) * 7.3 + 1.0));
		float tile = pick < 0.6 ? 1.2 : (pick < 0.8 ? 0.12 : 0.4);
		float joint = max(dash(s, tile * 0.022, tile), dash(x, tile * 0.022, tile));
		float slab = hash12(floor(vec2(x, s) / tile));
		slab = mix(slab, 0.5, smoothstep(tile * 0.25, tile, px));
		if (pick < 0.6) {
			// Placas orientadas pelo passeio, nunca pelo limite da célula.
			vec2 st = vec2(x, s) / 1.8;
			col = texture(paving_base, st).rgb * vec3(1.23, 1.35, 1.46);
			rough = texture(paving_rough, st).r;
			vec2 n = texture(paving_normal, st).rg * 2.0 - 1.0;
			vec2 dx = dFdx(p);
			vec2 dy = dFdy(p);
			float orientation = sign(dFdx(x) * dFdy(s) - dFdy(x) * dFdx(s));
			vec2 u = (dx * dFdy(s) - dy * dFdx(s)) * orientation;
			u *= inversesqrt(max(dot(u,u), 1e-18));
			vec2 v = (dy * dFdx(x) - dx * dFdy(x)) * orientation;
			v *= inversesqrt(max(dot(v,v), 1e-18));
			relief = (u * n.x - v * n.y) * vec2(0.36, -0.36);
			joint = 0.0;
		} else if (pick < 0.8) { // mosaico de pedra portuguesa, ondas paralelas ao meio-fio
			float wave = x + 0.36 * sin(s * 1.28);
			col = mix(vec3(0.55, 0.52, 0.46), vec3(0.062, 0.066, 0.07), dash(wave, 0.45, 1.4));
		} else {
			float diamond = dot(abs(fract(vec2(x, s) / tile) - 0.5), vec2(1.0));
			float motif = (1.0 - smoothstep(0.26, 0.38, diamond)) * near6;
			col = mix(vec3(0.34, 0.19, 0.13), vec3(0.6, 0.45, 0.29), motif);
		}
		col *= (0.76 + 0.16 * slab + 0.16 * fine + 0.16 * mid) * (1.0 - 0.43 * joint);
		col *= 1.0 - 0.19 * cv_wet;
		h = fine * 0.28 - joint * 0.35;
		rough = mix(rough, 0.46, cv_wet);
	} else if (cls == 21) { // no espelho do meio-fio, x é a distância ao longo da rua
		float stone = hash12(vec2(floor(x / 48.0), 5.1));
		float joint = dash(x, 0.025, 1.2);
		col = mix(vec3(0.3, 0.295, 0.28), vec3(0.62, 0.6, 0.54), smoothstep(0.43, 0.7, stone));
		col *= (0.74 + 0.18 * fine + 0.18 * smoothstep(0.0, 0.18, s)) * (1.0 - 0.48 * joint);
		h = fine * 0.4 - joint * 0.35;
	} else if (cls == 5 || cls == 8) { // terra
		vec2 st = p * 0.5;
		vec3 gravel = texture(gravel_base, st).rgb;
		relief = (texture(gravel_normal, st).rg * 2.0 - 1.0) * 0.52;
		rough = texture(gravel_rough, st).r;
		col = gravel * (cls == 5 ? vec3(1.35, 1.24, 1.22) : vec3(1.29, 1.39, 1.5)) * (0.81 + 0.38 * mid);
		float rut = line(x, -1.15, 0.7) + line(x, 1.15, 0.7);
		col = mix(col, col * 0.82, rut * 0.6);
		if (cls == 8) col = mix(col, vec3(0.14, 0.17, 0.055), line(x, 0.0, 0.9) * 0.7); // capim no meio
		float puddle = smoothstep(0.62, 0.7, mid) * cv_wet;
		col = mix(col, col * 0.5, puddle);
		rough = mix(rough, 0.15, puddle);
		relief *= 1.0 - puddle;
		h = fine * 0.6 + rut * 0.3;
	} else if (cls == 6) { // ferrovia: brita e dormentes
		float gravel = mix(0.5, vnoise(p * 18.0), near22);
		col = vec3(0.48, 0.46, 0.43) * (0.75 + 0.4 * gravel);
		float sleeper = dash(s, 0.22, 0.62) * line(x, 0.0, 2.7);
		col = mix(col, vec3(0.30, 0.24, 0.18) * (0.8 + 0.3 * fine), sleeper);
		h = gravel * 0.6 + sleeper * 0.4;
	} else if (cls == 2 || cls == 9) { // viela cimentada e passarela de madeira
		if (cls == 9) {
			float plank = dash(s, 0.018, 0.25);
			col = vec3(0.46, 0.35, 0.24) * (0.8 + 0.3 * fine) * (1.0 - 0.4 * plank);
		} else {
			vec2 st = p / 1.8;
			col = texture(paving_base, st).rgb * vec3(0.77, 0.86, 0.96) * (0.84 + 0.32 * mid);
			rough = mix(texture(paving_rough, st).r, 0.39, cv_wet);
			relief = (texture(paving_normal, st).rg * 2.0 - 1.0) * 0.22;
		}
		h = fine;
	} else { // asfalto
		// O asfalto e a base da faixa usam as mesmas coordenadas mundiais nas emendas.
		float age = smoothstep(0.18, 0.83, vnoise(p / 170.0 + 3.7));
		col = asphalt_at(p, age, relief, rough);
		float agg = clamp(dot(col, vec3(1.75, 3.7, 0.85)), 0.0, 1.0);
		// Remendos pouco contrastados de borda irregular. Trincas vêm do material escaneado.
		float patch = smoothstep(0.70, 0.82, vnoise(p * 0.19 + 13.0) + (mid - 0.5) * 0.24);
		col *= 0.91 + 0.18 * mid - 0.15 * patch;
		relief *= 0.6 - 0.35 * cv_wet;
		float ax = abs(x);
		float track = 0.0;
		if (cls != 22) {
			float lane = cls == 0 ? 3.0 : (cls == 1 ? 4.0 : 3.8);
			float wheel = abs(mod(ax, lane) - 0.5 * lane);
			float edge = cls == 0 || cls == 3 ? lane : 2.0 * lane;
			track = (1.0 - smoothstep(0.0, 0.52, abs(wheel - 0.8))) * paint_mask * step(ax, edge);
			col *= 1.0 - 0.16 * track;
			if (cls == 0 || cls == 1) {
				float curb = cls == 0 ? 5.2 : 8.5;
				float gutter = line(ax, curb - 0.16, 0.32) * paint_mask;
				vec3 cement = vec3(0.18, 0.17, 0.15) * (0.78 + 0.32 * fine - 0.36 * dash(s, 0.02, 1.2));
				col = mix(col, cement, gutter);
			}
		}
		float worn = 0.72 + 0.2 * mid + (agg - 0.5) * 0.42;
		vec3 white = vec3(0.82, 0.81, 0.74) * worn;
		vec3 yellow = vec3(0.96, 0.57, 0.052) * worn;
		if (cls == 22) { // as listras acompanham o tráfego e se repetem na largura da rua
			float stripe = dash(x + 0.2, 0.4, 0.8);
			col = mix(col, white, stripe);
		} else if (cls == 0) {
			col = mix(col, yellow, line(x, 0.0, 0.12) * dash(s, 3.0, 8.0) * paint_mask);
			col = mix(col, white, line(ax, 3.0, 0.1) * paint_mask * 0.85);
			float tick = dash(s, 0.1, 6.5) * line(ax, 3.95, 1.9);
			col = mix(col, white, tick * paint_mask * 0.7);
		} else if (cls == 1) { // avenida: eixo amarelo duplo, faixas brancas tracejadas
			float yl = line(x, -0.12, 0.12) + line(x, 0.12, 0.12);
			col = mix(col, yellow, yl * paint_mask);
			float wl = (line(x, 4.0, 0.12) + line(x, -4.0, 0.12)) * dash(s, 3.0, 9.0);
			col = mix(col, white, wl * paint_mask);
		} else if (cls == 3) { // rodovia simples
			float yl = (line(x, -0.12, 0.12) + line(x, 0.12, 0.12)) * mix(1.0, dash(s, 4.0, 12.0), step(0.5, hash12(floor(vec2(s / 300.0, 1.0)))));
			col = mix(col, yellow, yl * paint_mask);
			col = mix(col, white, (line(x, 3.7, 0.15) + line(x, -3.7, 0.15)) * paint_mask);
			col = mix(col, col * 1.25, step(3.85, abs(x)) * 0.5); // acostamento mais claro
		} else if (cls == 4) { // pista dupla
			col = mix(col, yellow, (line(x, -0.25, 0.15) + line(x, 0.25, 0.15)) * paint_mask);
			col = mix(col, white, (line(x, 3.9, 0.15) + line(x, -3.9, 0.15)) * dash(s, 4.0, 12.0) * paint_mask);
			col = mix(col, white, (line(x, 7.6, 0.18) + line(x, -7.6, 0.18)) * paint_mask);
			col = mix(col, col * 1.25, step(7.8, abs(x)) * 0.5);
		} else if (cls == 7) { // pista de pouso
			col = mix(vec3(0.42, 0.42, 0.41), vec3(0.36, 0.36, 0.35), agg) * (0.9 + 0.15 * mid);
			col = mix(col, white, line(x, 0.0, 0.9) * dash(s, 30.0, 50.0));
			col = mix(col, white, line(abs(x), 27.0, 0.9));
			col = mix(col, vec3(0.12), smoothstep(0.6, 0.9, vnoise(vec2(x * 0.5, s * 0.05))) * step(abs(x), 6.0) * 0.4); // borracha
		}
		rough = mix(rough - track * 0.11 - patch * 0.065, 0.36 - 0.21 * smoothstep(0.5, 0.78, mid), cv_wet);
		col *= 1.0 - cv_wet * 0.2;
		h = (agg * 0.08 - patch * 0.035) * near6;
	}
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	vec3 nb = abs(det) * NORMAL - grad * 0.008;
	float l2 = dot(nb, nb);
	if (l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.2) {
			NORMAL = bn;
		}
	}
	NORMAL = road_normal(NORMAL, relief, mat3(VIEW_MATRIX));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
