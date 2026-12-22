shader_type spatial;
// Vias do mapa: asfalto com desgaste, remendos e trincas; faixas por tipo de via (rodovia com
// eixo amarelo e bordas brancas, avenida com faixas tracejadas, rua com eixo tracejado e faixa de vaga), estrada de terra
// com trilhas de pneu, ferrovia (brita e dormentes), pista de pouso, calçada (cimento, ladrilho
// hidráulico ou pedra portuguesa em ondas) e meio-fio.
// UV = (metros para o lado do eixo, metros ao longo); UV2 = (classe, cruzamento).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;
global uniform float cv_night;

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
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}
float line(float x, float c, float w) {
	return 1.0 - smoothstep(w * 0.5 - 0.02, w * 0.5 + 0.02, abs(x - c));
}
float dash(float s, float on, float period) {
	return step(fract(s / period), on / period);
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
	float fine = vnoise(p * 6.0);
	float mid = fbm(p * 0.25);
	vec3 col;
	float rough = 0.85;
	float h = fine * 0.3;
	float paint_mask = 1.0 - smoothstep(0.1, 0.6, junction);
	float worn = 0.75 + 0.25 * smoothstep(0.3, 0.7, vnoise(vec2(s * 0.2, x)));

	if (cls == 20) { // calçada: o bairro puxa um material, cada lote (uns 8 m) escolhe o seu
		float ax = abs(x);
		// distância até o meio-fio (rua: leito de 5,2 m; avenida: 8,5 m; esquina: x já começa nele)
		float dc = ax < 8.35 ? ax - 5.2 : ax - 8.5;
		if (dc < -0.5) dc = ax;
		float region = hash12(floor(p / 160.0));
		float lot = hash12(floor(vec2(s, x) / 8.0));
		float pick = fract(region * 0.62 + lot * 0.38);
		float aa = fwidth(s) + fwidth(x);
		if (pick < 0.32) { // placas de cimento
			vec2 g = fract(vec2(x, s) / vec2(1.2, 1.2));
			float joint = 1.0 - smoothstep(0.0, 0.03 + aa, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
			float tone = hash12(floor(vec2(x, s) / 1.2) + lot);
			col = vec3(0.6, 0.59, 0.56) * (0.86 + 0.14 * tone + 0.1 * fine) - joint * 0.12;
			float crack = smoothstep(0.025, 0.0, abs(vnoise(p * 1.6 + tone * 7.0) - 0.5)) * step(0.75, tone);
			col *= 1.0 - crack * 0.3;
			h = 1.0 - joint;
		} else if (pick < 0.5) { // bloquete intertravado
			vec2 q = vec2(s, x) / vec2(0.2, 0.1);
			q.x += 0.5 * mod(floor(q.y), 2.0);
			vec2 g = fract(q);
			float joint = 1.0 - smoothstep(0.0, 0.06 + aa * 6.0, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
			vec3 pc = mix(vec3(0.52, 0.5, 0.48), vec3(0.58, 0.36, 0.28), step(0.55, region));
			col = pc * (0.86 + 0.2 * hash12(floor(q))) - joint * 0.1;
			h = 1.0 - joint;
		} else if (pick < 0.74) { // pedra portuguesa em ondas
			float wave = sin(s * 0.55 + sin(x * 0.9) * 1.5);
			float stones = vnoise(p * 9.0);
			col = mix(vec3(0.12, 0.12, 0.12), vec3(0.84, 0.83, 0.79), step(0.0, wave + x * 0.15));
			col *= 0.85 + 0.25 * stones;
			h = stones;
		} else { // ladrilho hidráulico
			vec2 g = fract(vec2(x, s) / 0.4);
			float flower = smoothstep(0.25, 0.2, length(g - 0.5));
			vec3 c1 = mix(vec3(0.58, 0.3, 0.22), vec3(0.32, 0.34, 0.36), step(0.6, lot));
			col = mix(c1, vec3(0.8, 0.68, 0.42), flower) * (0.85 + 0.2 * fine);
			h = flower;
		}
		// faixa de serviço junto ao meio-fio: grama em parte das ruas, cimento nas outras
		float serv = step(dc, 0.7) * step(0.0, dc);
		if (region > 0.6 && serv > 0.5) {
			col = mix(vec3(0.28, 0.4, 0.15), vec3(0.42, 0.48, 0.2), vnoise(p * 4.0)) * (0.8 + 0.3 * fine);
			h = fine;
		}
		// piso tátil direcional em parte das calçadas
		float tat = step(0.4, fract(region * 7.3)) * step(abs(dc - 1.25), 0.2) * step(region, 0.6);
		if (tat > 0.5) {
			float ridge = step(0.5, fract(s / 0.06 * 0.25));
			col = vec3(0.78, 0.62, 0.18) * (0.85 + 0.15 * ridge);
			h = ridge;
		}
		// sujeira: mais perto do meio-fio e manchas pelo meio
		col = mix(col, col * 0.7, smoothstep(0.55, 0.8, mid) * 0.5);
		col *= 1.0 - (1.0 - smoothstep(0.0, 0.35, dc)) * 0.18;
		float gum = step(0.992, hash12(floor(p * 3.0)));
		col = mix(col, vec3(0.22), gum * 0.5);
		// raiz levantando uma placa de vez em quando
		float root = smoothstep(0.74, 0.8, vnoise(vec2(s * 0.17, 2.2)));
		col = mix(col, col * 0.82, root);
		h += root * 0.85;
	} else if (cls == 22) { // faixa de pedestre: listras ao longo da via, gastas no meio
		float stripe = step(0.46, fract(s / 0.58));
		float wear = 0.82 + 0.18 * vnoise(p * 3.0);
		col = mix(vec3(0.16, 0.16, 0.17), vec3(0.9, 0.9, 0.86) * wear, stripe);
		rough = 0.8;
		h = stripe * 0.3 + fine * 0.2;
	} else if (cls == 21) { // meio-fio: concreto, granito ou caiado, conforme o quarteirão
		float stone = hash12(floor(p / 70.0));
		col = vec3(0.72, 0.71, 0.68);
		if (stone > 0.72) col = vec3(0.52, 0.53, 0.55);
		else if (stone > 0.48) col = vec3(0.84, 0.81, 0.7);
		col *= 0.85 + 0.2 * fine;
		h = fine;
	} else if (cls == 5 || cls == 8) { // terra
		vec3 dirt = cls == 5 ? vec3(0.60, 0.42, 0.28) : vec3(0.56, 0.45, 0.32);
		col = dirt * (0.85 + 0.25 * mid);
		float rut = line(x, -1.15, 0.7) + line(x, 1.15, 0.7);
		col = mix(col, col * 0.82, rut * 0.6);
		if (cls == 8) col = mix(col, vec3(0.42, 0.52, 0.24), line(x, 0.0, 0.9) * 0.7); // capim no meio
		float pebble = step(0.86, vnoise(p * 14.0));
		col = mix(col, vec3(0.7, 0.66, 0.6), pebble * 0.4);
		float puddle = smoothstep(0.62, 0.7, fbm(p * 0.4)) * cv_wet;
		col = mix(col, col * 0.5, puddle);
		rough = mix(0.95, 0.15, puddle);
		h = fine * 0.6 + rut * 0.3;
	} else if (cls == 6) { // ferrovia: brita e dormentes
		float gravel = vnoise(p * 18.0);
		col = vec3(0.48, 0.46, 0.43) * (0.75 + 0.4 * gravel);
		float sleeper = step(fract(s / 0.62), 0.36) * step(abs(x), 1.35);
		col = mix(col, vec3(0.30, 0.24, 0.18) * (0.8 + 0.3 * fine), sleeper);
		h = gravel * 0.6 + sleeper * 0.4;
	} else if (cls == 23) { // pista de corrida: asfalto novo e fechado, linha branca na borda, borracha na trajetória
		float agg = vnoise(p * 26.0);
		col = vec3(0.13, 0.13, 0.14) * (0.88 + 0.24 * agg);
		float rubber = smoothstep(0.35, 0.75, fbm(vec2(x * 0.18 + 3.0, s * 0.004))) * (1.0 - smoothstep(3.0, 6.5, abs(x - sin(s * 0.011) * 2.5)));
		col = mix(col, vec3(0.07, 0.07, 0.075), rubber * 0.6);
		col = mix(col, vec3(0.93, 0.93, 0.9), line(abs(x), 6.6, 0.2));
		rough = mix(mix(0.78, 0.55, rubber), 0.22, cv_wet);
		col *= 1.0 - cv_wet * 0.2;
		h = agg * 0.3;
	} else if (cls == 24) { // zebra: blocos vermelhos e brancos de 1,5 m com relevo
		float blk = step(0.5, fract(s / 3.0));
		col = mix(vec3(0.82, 0.13, 0.11), vec3(0.94, 0.93, 0.9), blk) * (0.9 + 0.15 * fine);
		float ridge = abs(fract(x / 0.35) - 0.5);
		h = ridge + fine * 0.2;
		rough = mix(0.6, 0.3, cv_wet);
	} else if (cls == 25) { // caixa de brita
		float g1 = vnoise(p * 30.0);
		float g2 = vnoise(p * 9.0 + 7.0);
		col = mix(vec3(0.62, 0.58, 0.52), vec3(0.78, 0.75, 0.70), g1) * (0.85 + 0.25 * g2);
		col = mix(col, vec3(0.45, 0.42, 0.38), step(0.82, vnoise(p * 55.0)) * 0.5);
		h = g1 * 0.8 + g2 * 0.4;
		rough = 0.97;
	} else if (cls == 26) { // quadriculado da linha de chegada (e marcas do grid)
		vec2 q = floor(vec2(x, s) / 0.45);
		float chk = mod(q.x + q.y, 2.0);
		col = mix(vec3(0.08), vec3(0.94, 0.94, 0.91), chk) * (0.92 + 0.1 * fine);
		h = fine * 0.2;
		rough = 0.7;
	} else if (cls == 27 || cls == 28) { // pista de táxi e pátio do aeroporto: placas de concreto
		vec2 g = fract(vec2(x, s) / vec2(7.5, 7.5));
		float joint = 1.0 - smoothstep(0.0, 0.012, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
		float slab = hash12(floor(vec2(x, s) / 7.5) + 3.1);
		col = vec3(0.64, 0.63, 0.6) * (0.9 + 0.12 * slab) * (0.9 + 0.15 * fine);
		col = mix(col, col * 0.78, smoothstep(0.55, 0.85, mid) * 0.5); // manchas de óleo e borracha
		col -= joint * 0.12;
		if (cls == 27) {
			col = mix(col, vec3(0.95, 0.72, 0.12) * worn, line(x, 0.0, 0.3));
			col = mix(col, vec3(0.95, 0.72, 0.12) * worn, line(abs(x), 10.8, 0.25) * 0.8);
		}
		h = (1.0 - joint) * 0.6 + fine * 0.2;
		rough = mix(0.9, 0.3, cv_wet);
	} else if (cls == 2 || cls == 9) { // viela cimentada e passarela de madeira
		if (cls == 9) {
			float plank = abs(fract(s / 0.25) - 0.5);
			col = vec3(0.46, 0.35, 0.24) * (0.8 + 0.3 * fine) * (0.85 + 0.3 * smoothstep(0.0, 0.08, plank));
		} else {
			col = vec3(0.58, 0.57, 0.53) * (0.8 + 0.3 * mid);
			float crack = smoothstep(0.02, 0.0, abs(fbm(p * 0.8) - 0.5));
			col *= 1.0 - crack * 0.4;
		}
		h = fine;
	} else { // asfalto
		float agg = vnoise(p * 22.0);
		vec3 asph = vec3(0.17, 0.17, 0.18) * (0.85 + 0.3 * agg);
		float age = hash12(floor(p / 200.0));
		asph = mix(asph, vec3(0.28, 0.28, 0.27) * (0.85 + 0.3 * agg), age * 0.7);
		float patch_m = smoothstep(0.66, 0.7, fbm(p * 0.12 + 13.0));
		asph = mix(asph, vec3(0.12, 0.12, 0.13) * (0.9 + 0.2 * agg), patch_m * 0.8);
		float crack = smoothstep(0.015, 0.0, abs(fbm(p * 0.7) - 0.5)) * smoothstep(0.4, 0.7, age);
		asph *= 1.0 - crack * 0.5;
		float hole = smoothstep(0.8, 0.86, fbm(p * 0.33 + 4.0)) * step(0.5, age);
		asph = mix(asph, asph * 0.42, hole);
		// trinca selada com piche (cobrinha preta brilhante)
		float seal = smoothstep(0.012, 0.0, abs(fbm(p * 0.35 + 21.0) - 0.5)) * smoothstep(0.25, 0.5, age);
		asph = mix(asph, vec3(0.05, 0.05, 0.055), seal * 0.85);
		// vala de obra tapada: faixa de asfalto novo atravessando a via
		float trench_cell = floor(s / 31.0);
		float trench = step(hash12(vec2(trench_cell, 4.0)), 0.1) * step(abs(fract(s / 31.0) * 31.0 - 15.0), 0.7);
		asph = mix(asph, vec3(0.1, 0.1, 0.11) * (0.9 + 0.2 * agg), trench * 0.9);
		// óleo pingado no meio das faixas
		float drip = smoothstep(0.55, 0.0, abs(abs(x) - 1.6)) * smoothstep(0.45, 0.75, vnoise(vec2(x * 2.0, s * 0.35)));
		asph *= 1.0 - drip * 0.18 * step(float(cls), 1.5);
		// tampa de bueiro e de poço de visita
		float mh_cell = floor(s / 37.0);
		float mh_on = step(hash12(vec2(mh_cell, 7.0)), 0.55) * step(float(cls), 1.5);
		vec2 mh = vec2(x - (hash12(vec2(mh_cell, 8.0)) < 0.5 ? -1.6 : 1.6), fract(s / 37.0) * 37.0 - 18.0);
		float mr = length(mh);
		float lid = (1.0 - smoothstep(0.33, 0.35, mr)) * mh_on;
		float ring = smoothstep(0.31, 0.33, mr) * lid;
		float grip = step(0.5, fract((mh.x + mh.y) / 0.08)) * 0.15;
		asph = mix(asph, vec3(0.2, 0.19, 0.18) * (0.85 + grip) * (1.0 - ring * 0.5), lid);
		// marcas de pneu (faixas mais escuras onde passam as rodas)
		float lane_w = 3.5;
		float track = 0.5 + 0.5 * cos((abs(x) - lane_w * 0.5) / lane_w * 6.2831 * 2.0);
		asph *= 1.0 - track * 0.05;
		col = asph;
		vec3 white = vec3(0.92, 0.92, 0.88) * worn;
		vec3 yellow = vec3(0.95, 0.72, 0.12) * worn;
		float hw = 0.0;
		if (cls == 0 || cls == 1) { // sarjeta de concreto junto ao meio-fio, com boca de lobo
			float edge = cls == 0 ? 5.2 : 8.5;
			float g = smoothstep(edge - 0.45, edge - 0.4, abs(x));
			vec3 gut = vec3(0.5, 0.49, 0.46) * (0.8 + 0.2 * fine) * (0.85 + 0.15 * vnoise(vec2(s * 0.5, 3.0)));
			gut = mix(gut, vec3(0.32, 0.27, 0.2), smoothstep(0.5, 0.8, vnoise(vec2(s * 0.3, x))) * 0.5); // folha e terra
			col = mix(col, gut, g);
			float bl = step(abs(fract(s / 29.0) * 29.0 - 14.5), 0.5) * g * step(0.45, hash12(vec2(floor(s / 29.0), x > 0.0 ? 1.0 : 2.0)));
			float slot = step(0.5, fract(s / 0.12));
			col = mix(col, vec3(0.08, 0.08, 0.08) * (0.6 + 0.8 * slot), bl * 0.9);
			hole = max(hole, bl * 0.3);
		}
		if (cls == 0) { // rua: eixo amarelo tracejado, faixa de 3 m por mão e vaga junto ao meio-fio
			float ax = abs(x);
			col = mix(col, yellow, line(x, 0.0, 0.12) * dash(s, 3.0, 8.0) * paint_mask);
			col = mix(col, white, line(ax, 3.0, 0.1) * paint_mask * 0.85);
			float fs = fract(s / 6.5) * 6.5;
			float tick = line(min(fs, 6.5 - fs), 0.0, 0.1) * step(3.0, ax) * step(ax, 4.9);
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
			// tachas refletivas no eixo e capim nas rachaduras da beira
			float stud = (1.0 - smoothstep(0.06, 0.08, length(vec2(x, fract(s / 16.0) * 16.0 - 8.0))));
			col = mix(col, vec3(0.98, 0.85, 0.3), stud * paint_mask);
			float weed = smoothstep(5.0, 5.8, abs(x)) * smoothstep(0.55, 0.75, vnoise(p * 1.4));
			col = mix(col, vec3(0.32, 0.4, 0.16), weed * 0.7);
		} else if (cls == 4) { // pista dupla
			col = mix(col, yellow, (line(x, -0.25, 0.15) + line(x, 0.25, 0.15)) * paint_mask);
			col = mix(col, white, (line(x, 3.9, 0.15) + line(x, -3.9, 0.15)) * dash(s, 4.0, 12.0) * paint_mask);
			col = mix(col, white, (line(x, 7.6, 0.18) + line(x, -7.6, 0.18)) * paint_mask);
			col = mix(col, col * 1.25, step(7.8, abs(x)) * 0.5);
			// tachas nas faixas tracejadas e zebrado de vibração no acostamento
			float stud = (1.0 - smoothstep(0.06, 0.08, length(vec2(abs(x) - 3.9, fract(s / 12.0) * 12.0 - 10.0))));
			col = mix(col, vec3(0.95, 0.95, 0.9), stud * paint_mask);
			float rumble = step(7.95, abs(x)) * step(abs(x), 8.5) * step(0.5, fract(s / 0.35));
			col *= 1.0 - rumble * 0.12;
		} else if (cls == 7) { // pista de pouso
			col = mix(vec3(0.42, 0.42, 0.41), vec3(0.36, 0.36, 0.35), agg) * (0.9 + 0.15 * mid);
			col = mix(col, white, line(x, 0.0, 0.9) * dash(s, 30.0, 50.0));
			col = mix(col, white, line(abs(x), 27.0, 0.9));
			col = mix(col, vec3(0.12), smoothstep(0.6, 0.9, fbm(vec2(x * 0.5, s * 0.05))) * step(abs(x), 6.0) * 0.4); // borracha
		}
		rough = mix(0.9, 0.25, cv_wet);
		col *= 1.0 - cv_wet * 0.2;
		h = agg * 0.4 + hole * 0.6;
	}
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	vec3 nb = abs(det) * NORMAL - grad * 0.05;
	float l2 = dot(nb, nb);
	if (l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.2) {
			NORMAL = bn;
		}
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
