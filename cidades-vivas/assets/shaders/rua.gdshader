shader_type spatial;
// Asfalto das ruas da cidade (fatia jogável) e a tinta da sinalização horizontal.
//
// Pista (mode 0): UV = (metros para o lado do eixo, metros ao longo da rua);
// UV2 = (meia largura da rua, largura da faixa de estacionamento junto ao meio-fio);
// COLOR.r = largura da faixa de rolamento / 5, COLOR.b = 1 no miolo do cruzamento,
// COLOR.a = idade do trecho (0 novo, 1 velho).
// Desenha: agregado do asfalto, faixa de cada roda mais lisa e escura, linha de óleo no meio da
// faixa, sarjeta de concreto junto ao meio-fio (com juntas, areia e folhas), manchas de óleo nas
// vagas, remendos retangulares mais novos com a junta selada, vala de obra atravessando a pista,
// trincas longitudinais e de retração, couro de jacaré na trilha das rodas em rua velha, trinca
// selada com piche brilhante, bueiro molhado e poças quando chove.
//
// Tinta (mode 1): faixas, zebrada e setas gastas (furos onde a tinta saiu, sujeira de pneu).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;

uniform int mode = 0;
uniform vec4 paint_color : source_color = vec4(0.92, 0.92, 0.88, 1.0);
uniform float paint_wear = 0.35;

varying vec3 wpos;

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

// Distância à borda de uma célula de Voronoi (trincas em malha, couro de jacaré).
float voro_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g) * 0.8 + 0.1;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

// Linha fina com antisserrilhado (largura w em metros, fw = tamanho do pixel em metros).
float thin(float d, float w, float fw) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + fw * 1.2, abs(d));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float fw = max(length(fwidth(p)), 1e-4);
	// detalhe que some de longe (evita chiado quando a câmera se afasta)
	float near = clamp(1.0 - (fw - 0.015) / 0.06, 0.0, 1.0);
	float h = 0.0;
	vec3 col;
	float rough = 0.9;
	float wet_boost = 0.0;

	if (mode == 1) {
		// ---------------------------------------------------------------- tinta gasta
		float wear_n = fbm(p * 2.2) * 0.6 + vnoise(p * 11.0) * 0.4;
		float big = fbm(p * 0.09 + 3.0);
		float worn = paint_wear * (0.6 + 0.8 * big);
		if (wear_n < worn * near + 0.02 * (1.0 - near)) {
			discard;
		}
		float grime = fbm(p * 0.7);
		col = paint_color.rgb * (0.78 + 0.22 * vnoise(p * 30.0) * near) * (1.0 - 0.25 * smoothstep(0.45, 0.8, grime));
		// tinta termoplástica tem microesferas: brilha um pouco mais
		rough = 0.55;
		h = 0.6 + 0.4 * vnoise(p * 40.0);
	} else {
		// ---------------------------------------------------------------- asfalto
		float lat = UV.x;
		float s = UV.y;
		float half_w = UV2.x;
		float park = UV2.y;
		float lw = max(COLOR.r * 5.0, 2.5);
		bool junction = COLOR.b > 0.5;
		float age = COLOR.a;
		float from_curb = half_w - abs(lat);

		// agregado: pedrinhas claras e escuras sobre o ligante
		float agg = vnoise(p * 26.0);
		float spark = step(0.86, hash12(floor(p * 70.0))) * near;
		// cores em espaço linear (sRGB ~0,19 no asfalto novo e ~0,33 no velho e desbotado)
		vec3 fresh = vec3(0.030, 0.031, 0.034);
		vec3 old = vec3(0.088, 0.086, 0.081);
		float region = fbm(p * 0.045 + 7.0);
		float ag = clamp(age * 0.75 + (region - 0.5) * 0.5, 0.0, 1.0);
		col = mix(fresh, old, ag) * (0.9 + 0.18 * agg * mix(0.4, 1.0, near)) + spark * 0.018;
		col *= 0.92 + 0.14 * fbm(p * 0.35);
		h = agg * 0.35 + spark * 0.2;

		if (!junction) {
			// trilha das rodas: polida e mais escura; óleo pinga no meio da faixa
			float lane_x = from_curb - park;
			if (lane_x > 0.0) {
				float lx = mod(lane_x, lw);
				float t1 = smoothstep(0.55, 0.0, abs(lx - 0.85));
				float t2 = smoothstep(0.55, 0.0, abs(lx - (lw - 0.85)));
				float track = max(t1, t2);
				col *= 1.0 - track * (0.10 + 0.08 * ag);
				rough -= track * 0.12;
				float oil = smoothstep(0.38, 0.0, abs(lx - lw * 0.5)) * (0.55 + 0.45 * fbm(vec2(s * 0.4, lx)));
				col *= 1.0 - oil * 0.22;
				// couro de jacaré na trilha da roda (rua velha)
				float gator = smoothstep(0.55, 0.85, ag) * track * smoothstep(0.45, 0.7, fbm(vec2(s * 0.08, lx * 0.3) + 11.0));
				if (gator > 0.01) {
					float e = voro_edge(vec2(lat, s) * 3.2);
					float cr = (1.0 - smoothstep(0.0, 0.06 + fw * 3.0, e)) * gator * near;
					col *= 1.0 - cr * 0.55;
					h -= cr * 0.6;
				}
			} else if (park > 0.0) {
				// vaga junto ao meio-fio: manchas de óleo onde ficam os motores
				vec2 cell = vec2(floor(s / 5.5), sign(lat));
				float slot = fract(s / 5.5);
				float stain_r = 0.45 + 0.4 * hash12(cell + 3.1);
				vec2 c = vec2(fract(hash12(cell) * 0.6 + 0.2), 0.5);
				float dist = length(vec2((slot - c.x) * 5.5, (from_curb - park * 0.55) * 1.4));
				float stain = smoothstep(stain_r, stain_r * 0.3, dist + (fbm(p * 2.5) - 0.5) * 0.5) * step(0.35, hash12(cell + 9.0));
				col = mix(col, col * 0.5, stain * 0.75);
				rough -= stain * 0.35;
			}

			// sarjeta de concreto junto ao meio-fio
			float gut_w = 0.38;
			if (from_curb < gut_w) {
				float joint = thin(fract(s / 1.0) - 0.5, 0.012, fw) ;
				joint = thin(mod(s, 1.0) - 0.0, 0.015, fw) + thin(mod(s, 1.0) - 1.0, 0.015, fw);
				vec3 conc = vec3(0.23, 0.22, 0.20) * (0.85 + 0.2 * vnoise(p * 9.0)) * (0.8 + 0.25 * fbm(p * 0.6));
				// encontro com o asfalto: junta escura
				float seam = thin(from_curb - gut_w, 0.03, fw);
				conc *= 1.0 - joint * 0.35;
				// areia, folhas e lodo acumulam junto à pedra do meio-fio
				float dirt = smoothstep(0.22, 0.0, from_curb) * smoothstep(0.35, 0.7, fbm(vec2(s * 0.5, lat) + 5.0));
				conc = mix(conc, vec3(0.15, 0.11, 0.065), dirt * 0.75);
				float leaf = step(0.78, vnoise(p * 7.0)) * smoothstep(0.3, 0.0, from_curb) * near;
				conc = mix(conc, vec3(0.15, 0.075, 0.022), leaf * 0.65);
				float algae = smoothstep(0.6, 0.85, fbm(vec2(s * 0.15, 1.7))) * smoothstep(0.15, 0.0, from_curb);
				conc = mix(conc, vec3(0.035, 0.05, 0.025), algae * 0.5);
				col = mix(conc, vec3(0.012), seam * 0.6);
				rough = 0.85;
				wet_boost = smoothstep(0.25, 0.0, from_curb) * 0.8;
				h = 0.3 + 0.3 * vnoise(p * 9.0) - joint * 0.4;
			} else {
				// remendos: retângulos de asfalto mais novo, cortados na serra, com a junta selada
				float cell_l = 7.0;
				vec2 cid = vec2(floor(s / cell_l), floor((lat + 40.0) / lw));
				float has = step(0.935 - ag * 0.05, hash12(cid + 21.0));
				if (has > 0.5) {
					vec2 rr = hash22(cid + 4.0);
					float a0 = cid.x * cell_l + rr.x * 2.0;
					float a1 = a0 + 1.1 + rr.y * 2.6;
					float l0 = cid.y * lw - 40.0 + 0.3 + rr.y * 0.9;
					float l1 = l0 + 0.7 + rr.x * 1.2;
					float inside = step(a0, s) * step(s, a1) * step(l0, lat) * step(lat, l1);
					float edge = min(min(abs(s - a0), abs(s - a1)), min(abs(lat - l0), abs(lat - l1)));
					float rim = thin(edge, 0.05, fw) * step(a0 - 0.05, s) * step(s, a1 + 0.05) * step(l0 - 0.05, lat) * step(lat, l1 + 0.05);
					col = mix(col, mix(fresh, col, 0.35) * (0.9 + 0.2 * vnoise(p * 30.0)), inside * 0.9);
					rough = mix(rough, 0.7, inside);
					col = mix(col, vec3(0.008), rim * 0.8);
					rough = mix(rough, 0.25, rim);
					h += inside * 0.15;
				}
				// vala de obra (água, esgoto, gás): faixa estreita atravessando a rua
				float tcell = floor(s / 45.0);
				if (hash12(vec2(tcell, 77.0)) > 0.86) {
					float ts = tcell * 45.0 + 8.0 + hash12(vec2(tcell, 5.0)) * 28.0;
					float wdt = 0.55 + 0.25 * hash12(vec2(tcell, 6.0));
					float tr = 1.0 - smoothstep(wdt * 0.5, wdt * 0.5 + fw, abs(s - ts));
					float trim = thin(abs(s - ts) - wdt * 0.5, 0.04, fw);
					col = mix(col, mix(fresh, col, 0.25) * (0.9 + 0.2 * agg), tr * 0.95);
					col = mix(col, vec3(0.008), trim * 0.8);
					h += tr * 0.1;
				}
			}

			// trincas: longitudinal na emenda das faixas e de retração atravessando a pista
			if (from_curb > 0.4) {
				float lane_edge = mod(from_curb - park + 0.12 * sin(s * 0.7), lw);
				float lcrack = thin(min(lane_edge, lw - lane_edge) + (fbm(vec2(s * 1.3, 1.0)) - 0.5) * 0.12, 0.012 + 0.01 * ag, fw)
					* smoothstep(0.45, 0.65, fbm(vec2(s * 0.06, floor((from_curb - park) / lw))));
				float tc_cell = floor(s / 11.0);
				float tpos = tc_cell * 11.0 + hash12(vec2(tc_cell, 2.0)) * 6.0;
				float tcrack = thin(s - tpos + (fbm(vec2(lat * 1.4, tc_cell)) - 0.5) * 0.5, 0.012 + 0.01 * ag, fw)
					* step(0.35, hash12(vec2(tc_cell, 8.0))) * smoothstep(0.3, 0.6, fbm(vec2(lat * 0.25, tc_cell * 3.0)));
				float crack = max(lcrack, tcrack) * smoothstep(0.15, 0.5, ag + 0.2);
				// trinca selada: piche largo e brilhante por cima
				float sealed = step(0.5, hash12(vec2(floor(s / 60.0), 13.0))) * step(0.3, ag);
				float tar = max(thin(min(lane_edge, lw - lane_edge) + (fbm(vec2(s * 1.3, 1.0)) - 0.5) * 0.12, 0.06, fw)
					* smoothstep(0.45, 0.65, fbm(vec2(s * 0.06, floor((from_curb - park) / lw)))),
					thin(s - tpos + (fbm(vec2(lat * 1.4, tc_cell)) - 0.5) * 0.5, 0.07, fw) * step(0.35, hash12(vec2(tc_cell, 8.0))) * smoothstep(0.3, 0.6, fbm(vec2(lat * 0.25, tc_cell * 3.0)))) * sealed;
				col = mix(col, vec3(0.006), crack * 0.8 * near);
				col = mix(col, vec3(0.005, 0.005, 0.006), tar * 0.9);
				rough = mix(rough, 0.18, tar);
				h -= crack * 0.5 * near;
				h += tar * 0.2;
			}
		} else {
			// cruzamento: o centro escurece com óleo e borracha das freadas e arrancadas
			float stain = smoothstep(0.35, 0.75, fbm(p * 0.18 + 2.0));
			col *= 1.0 - stain * 0.18;
			float skid = smoothstep(0.62, 0.8, fbm(vec2(p.x * 0.08, p.y * 1.5))) * smoothstep(0.62, 0.8, fbm(vec2(p.x * 1.5, p.y * 0.08) + 4.0));
			col *= 1.0 - skid * 0.15;
			float e = voro_edge(p * 0.9);
			float cr = (1.0 - smoothstep(0.0, 0.025 + fw * 2.0, e)) * smoothstep(0.55, 0.75, fbm(p * 0.2 + 9.0)) * near;
			col *= 1.0 - cr * 0.5;
		}
		// poças nas partes baixas quando chove
		float low = smoothstep(0.6, 0.72, fbm(p * 0.22 + 31.0)) + wet_boost;
		float puddle = clamp(low, 0.0, 1.0) * smoothstep(0.15, 0.6, cv_wet);
		col = mix(col, col * 0.45, puddle * 0.8);
		rough = mix(rough, 0.04, puddle);
		h = mix(h, 0.5, puddle);
	}
	rough = mix(rough, rough * 0.35, cv_wet);
	col *= 1.0 - cv_wet * 0.25;

	// relevo pelo gradiente da altura (barato: sem reamostrar)
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	vec3 nb = abs(det) * NORMAL - grad * 0.03;
	float l2 = dot(nb, nb);
	if (l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.3) {
			NORMAL = bn;
		}
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = 0.4;
}
