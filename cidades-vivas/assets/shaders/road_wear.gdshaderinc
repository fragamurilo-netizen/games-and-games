// Desgaste das ruas do mapa visto de perto: couro de jacaré na trilha das rodas, trinca com piche,
// remendo cortado na serra, vala de obra, óleo, tampa de ferro, sarjeta com areia e folhas.
// Usa hash12 e vnoise de quem inclui. Tudo some aos poucos quando o pixel passa do tamanho do detalhe.

float rw_fbm(vec2 p) {
	return vnoise(p) * 0.57 + vnoise(p * 2.03 + vec2(17.1, 9.3)) * 0.28 + vnoise(p * 4.11 + vec2(3.7, 31.0)) * 0.15;
}

float rw_thin(float d, float w, float fw) {
	return clamp((0.5 * (w + fw) - abs(d)) / fw, 0.0, min(w / fw, 1.0));
}

// Distância até a borda da célula mais próxima: trincas em malha.
float rw_cells(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(hash12(n + g), hash12(n + g + 47.3)) * 0.8 + 0.1;
			float d = dot(g + o - f, g + o - f);
			d2 = d < d1 ? d1 : min(d2, d);
			d1 = min(d1, d);
		}
	}
	return sqrt(d2) - sqrt(d1);
}

// x, s = metros para o lado e ao longo; half_w = até a sarjeta; track = trilha das rodas (0 a 1).
void road_wear(vec2 p, float x, float s, float lane, float half_w, float track, float age, float px,
		inout vec3 col, inout float rough, inout float h) {
	float near = 1.0 - smoothstep(0.02, 0.09, px);
	if (near <= 0.0 || abs(x) > half_w) {
		return;
	}
	vec3 fresh = vec3(0.026, 0.027, 0.030);
	float grain = vnoise(p * 30.0);
	// óleo pingado no meio da faixa
	float lx = mod(abs(x), lane);
	float oil = (1.0 - smoothstep(0.0, 0.42, abs(lx - lane * 0.5))) * rw_fbm(vec2(s * 0.4, floor(abs(x) / lane) + x * 0.6));
	col *= 1.0 - 0.26 * oil * near;
	rough -= 0.1 * oil * near;
	// couro de jacaré onde a roda bate em asfalto velho
	float gator = track * smoothstep(0.56, 0.72, rw_fbm(vec2(s * 0.09, x * 0.2 + 11.0)) + (age - 0.5) * 0.25);
	if (gator > 0.02) {
		float e = rw_cells(vec2(x, s) * 4.6 + vnoise(p * 3.0) * 0.6);
		float cr = (1.0 - smoothstep(0.02, 0.09 + px * 5.0, e)) * gator * near;
		col *= 1.0 - 0.62 * cr;
		h -= 0.55 * cr;
	}
	// remendo retangular mais novo, com a junta selada
	vec2 cid = vec2(floor(s / 7.0), floor((x + 40.0) / lane));
	if (hash12(cid + 21.0) > 0.925 - age * 0.05) {
		vec2 rr = vec2(hash12(cid + 4.0), hash12(cid + 9.0));
		vec2 a = vec2(cid.y * lane - 40.0 + 0.3 + rr.y * 0.8, cid.x * 7.0 + rr.x * 2.0);
		vec2 b = a + vec2(0.7 + rr.x * 1.2, 1.1 + rr.y * 2.6);
		vec2 q = vec2(x, s);
		vec2 d2 = min(q - a, b - q);
		float d = min(d2.x, d2.y);
		float inside = smoothstep(-px, px, d) * near;
		float rim = rw_thin(d, 0.05, px) * near;
		col = mix(col, mix(fresh, col, 0.35) * (0.85 + 0.3 * grain), inside * 0.88);
		rough = mix(rough, 0.72, inside);
		col = mix(col, vec3(0.008), rim * 0.85);
		rough = mix(rough, 0.28, rim);
		h += 0.16 * inside;
	}
	// vala de água ou esgoto atravessando a pista
	float tc = floor(s / 45.0);
	if (hash12(vec2(tc, 77.0)) > 0.8) {
		float w = 0.55 + 0.25 * hash12(vec2(tc, 6.0));
		float d = 0.5 * w - abs(s - tc * 45.0 - 8.0 - hash12(vec2(tc, 5.0)) * 28.0);
		float inside = smoothstep(-px, px, d) * near;
		float rim = rw_thin(d, 0.045, px) * near;
		col = mix(col, mix(fresh, col, 0.28) * (0.85 + 0.3 * grain), inside * 0.93);
		col = mix(col, vec3(0.008), rim * 0.8);
		h += 0.12 * inside;
	}
	// trinca ao longo da emenda das faixas e trinca de retração de um lado ao outro
	float wob = (rw_fbm(vec2(s * 1.3, 1.0)) - 0.5) * 0.24;
	float lon = min(lx, lane - lx) + wob * 0.6 - 0.05;
	float lon_on = smoothstep(0.42, 0.62, rw_fbm(vec2(s * 0.06, floor(x / lane))));
	float cc = floor(s / 9.0);
	float tra = s - cc * 9.0 - 1.0 - hash12(vec2(cc, 2.0)) * 6.0 + (rw_fbm(vec2(x * 1.4, cc)) - 0.5) * 0.8;
	float tra_on = step(0.32, hash12(vec2(cc, 8.0))) * smoothstep(0.3, 0.55, rw_fbm(vec2(x * 0.25, cc * 3.0)));
	float wear = smoothstep(0.1, 0.5, age + 0.2) * near;
	float cw = 0.010 + 0.012 * age;
	float crack = max(rw_thin(lon, cw, px) * lon_on, rw_thin(tra, cw, px) * tra_on) * wear;
	float sealed = step(0.45, hash12(vec2(floor(s / 60.0), 13.0)));
	float tar = max(rw_thin(lon, 0.055 + 0.03 * grain, px) * lon_on, rw_thin(tra, 0.06 + 0.03 * grain, px) * tra_on) * sealed * wear;
	col = mix(col, vec3(0.006), crack * 0.82);
	h -= 0.5 * crack * (1.0 - sealed);
	col = mix(col, vec3(0.007, 0.007, 0.008), tar * 0.9);
	rough = mix(rough, 0.24, tar);
	h += 0.2 * tar;
}

// Tampa redonda de ferro fundido, uma a cada tantos metros, na linha do meio da faixa.
void road_lid(vec2 p, float x, float s, float lane, float px, inout vec3 col, inout float rough, inout float h, out float metal) {
	metal = 0.0;
	float cell = floor(s / 38.0);
	float pick = hash12(vec2(cell, 31.0));
	if (pick < 0.35 || px > 0.12) {
		return;
	}
	float near = 1.0 - smoothstep(0.05, 0.12, px);
	float side = pick > 0.68 ? 1.0 : -1.0;
	vec2 q = vec2(x - side * lane * 0.5, s - cell * 38.0 - 6.0 - 24.0 * hash12(vec2(cell, 3.0)));
	float r = length(q);
	if (r > 0.62) {
		return;
	}
	// anel de concreto em volta, com a borda irregular
	float ring = 1.0 - smoothstep(0.47, 0.47 + px + 0.01, r + 0.02 * vnoise(q * 14.0));
	col = mix(col, vec3(0.155, 0.150, 0.138) * (0.8 + 0.35 * vnoise(p * 22.0)), ring * 0.85 * near);
	float lid = (1.0 - smoothstep(0.325 - px, 0.325 + px, r)) * near;
	float gap = rw_thin(r - 0.332, 0.016, px) * near;
	// desenho em grade diagonal e um anel liso com a borda gasta
	vec2 g = abs(fract(vec2(q.x + q.y, q.x - q.y) * 11.0) - 0.5);
	float knob = smoothstep(0.17, 0.25, min(g.x, g.y)) * step(r, 0.25);
	float band = step(0.265, r);
	float relief = max(knob, band) * (1.0 - smoothstep(0.006, 0.025, px));
	vec3 iron = mix(vec3(0.030, 0.028, 0.026), vec3(0.105, 0.098, 0.092), relief);
	iron = mix(iron, vec3(0.085, 0.042, 0.022), smoothstep(0.5, 0.8, vnoise(p * 9.0)) * 0.5 * (1.0 - relief * 0.6));
	col = mix(col, iron, lid);
	rough = mix(rough, mix(0.85, 0.42, relief), lid);
	metal = lid * 0.55 * relief;
	h = mix(h, relief * 0.7, lid) - gap * 0.6;
	col = mix(col, vec3(0.006), gap * 0.9);
}

// Sarjeta: from_curb = metros até a pedra do meio-fio.
vec3 road_gutter(vec2 p, float x, float s, float from_curb, float px, vec3 cement, inout float rough, inout float h) {
	float near = 1.0 - smoothstep(0.02, 0.08, px);
	float edge = 1.0 - smoothstep(0.0, 0.24, from_curb);
	float sand = edge * smoothstep(0.38, 0.64, rw_fbm(vec2(s * 0.45, x + 5.0)));
	cement = mix(cement, vec3(0.17, 0.125, 0.078) * (0.8 + 0.4 * vnoise(p * 34.0)), sand * 0.8);
	// folha caída: manchas alongadas, cada uma com o seu tom
	vec2 lc = p * 8.0;
	vec2 id = floor(lc);
	float tone = hash12(id);
	vec2 lf = fract(lc) - 0.5 - (vec2(hash12(id + 3.0), hash12(id + 7.0)) - 0.5) * 0.5;
	float ang = tone * 40.0;
	lf = vec2(lf.x * cos(ang) - lf.y * sin(ang), lf.x * sin(ang) + lf.y * cos(ang));
	float leaf = (1.0 - smoothstep(0.75, 1.0, length(lf * vec2(3.0, 6.5)))) * step(tone, 0.16 + 0.34 * edge) * near;
	leaf *= smoothstep(0.42, 0.6, rw_fbm(vec2(s * 0.12, 9.0)));
	vec3 dry = mix(vec3(0.17, 0.085, 0.028), vec3(0.24, 0.17, 0.05), hash12(id + 13.0));
	cement = mix(cement, dry, leaf * 0.9);
	float algae = smoothstep(0.58, 0.8, rw_fbm(vec2(s * 0.15, 1.7))) * (1.0 - smoothstep(0.0, 0.14, from_curb));
	cement = mix(cement, vec3(0.035, 0.048, 0.024), algae * 0.55);
	rough = mix(rough, 0.94, max(sand, leaf));
	h += 0.25 * leaf + 0.12 * sand;
	return cement;
}

// Calçada de perto: laje trincada, mato na junta, chiclete e mancha.
void walk_wear(vec2 p, float px, float joint, inout vec3 col, inout float rough, inout float h) {
	float near = 1.0 - smoothstep(0.012, 0.05, px);
	if (near <= 0.0) {
		return;
	}
	vec2 slab = floor(p / 1.2);
	float pick = hash12(slab + 61.0);
	if (pick > 0.8) {
		vec2 q = fract(p / 1.2) - 0.5;
		float turn = pick * 90.0;
		float d = q.x * cos(turn) + q.y * sin(turn) + (rw_fbm(p * 3.1) - 0.5) * 0.42;
		float d2 = q.y * cos(turn) - q.x * sin(turn) + (rw_fbm(p * 2.7 + 5.0) - 0.5) * 0.4;
		float crack = max(rw_thin(d * 1.2, 0.007, px), rw_thin(d2 * 1.2, 0.006, px) * step(0.0, d) * step(0.9, pick)) * near;
		col *= 1.0 - 0.6 * crack;
		h -= 0.4 * crack;
	}
	// mato e musgo crescem na junta onde pisam pouco
	float weed = joint * smoothstep(0.5, 0.68, rw_fbm(p * 0.55 + 3.0)) * near;
	col = mix(col, mix(vec3(0.055, 0.075, 0.022), vec3(0.11, 0.14, 0.04), vnoise(p * 40.0)), weed * 0.85);
	rough = mix(rough, 0.95, weed);
	h += 0.3 * weed;
	vec2 gc = p * 2.6;
	vec2 gid = floor(gc);
	vec2 gf = fract(gc) - vec2(0.2) - 0.6 * vec2(hash12(gid + 1.0), hash12(gid + 2.0));
	float gum = (1.0 - smoothstep(0.045, 0.06 + px * 2.6, length(gf))) * step(0.72, hash12(gid + 5.0)) * near;
	col *= 1.0 - 0.38 * gum;
	float spill = smoothstep(0.66, 0.78, rw_fbm(p * 0.9 + 41.0));
	col *= 1.0 - 0.17 * spill * near;
}

// Boca de lobo na sarjeta: grelha de ferro de 90 cm com barras atravessadas, uma a cada 29 m e
// sorteada para cada lado da rua.
void road_drain(vec2 p, float x, float s, float from_curb, float px, inout vec3 col, inout float rough, inout float h, inout float metal) {
	float cell = floor(s / 29.0);
	if (px > 0.12 || hash12(vec2(cell, x > 0.0 ? 1.0 : 2.0)) < 0.45) {
		return;
	}
	float near = 1.0 - smoothstep(0.05, 0.12, px);
	float along = 0.45 - abs(s - cell * 29.0 - 14.5);
	float across = min(from_curb - 0.01, 0.31 - from_curb);
	float inside = smoothstep(-px, px, min(along, across)) * near;
	if (inside <= 0.0) {
		return;
	}
	float frame = 1.0 - smoothstep(0.028 - px, 0.028 + px, min(along, across));
	float bar = max(paving_stripe(s, 0.026, 0.06, px), frame);
	vec3 iron = mix(vec3(0.060, 0.054, 0.049), vec3(0.085, 0.044, 0.024), smoothstep(0.45, 0.75, vnoise(p * 13.0)) * 0.7);
	col = mix(col, mix(vec3(0.004), iron, bar), inside);
	rough = mix(rough, mix(0.95, 0.5, bar), inside);
	metal = max(metal, inside * bar * 0.5);
	h = mix(h, bar * 0.8 - 0.6, inside);
}

// Tachas refletivas da rodovia: base de resina de 10 cm com o refletor virado para quem vem.
// d = metros até o eixo da fila.
void road_studs(float d, float s, float period, vec3 lens, float px, inout vec3 col, inout float rough, inout float h) {
	float near = 1.0 - smoothstep(0.03, 0.12, px);
	vec2 q = vec2(d, mod(s, period) - period * 0.5);
	float body = (1.0 - smoothstep(0.05 - px, 0.05 + px, max(abs(q.x), abs(q.y)))) * near;
	float face = smoothstep(0.022 - px, 0.022 + px, abs(q.y)) * step(abs(q.x), 0.042);
	col = mix(col, mix(vec3(0.62, 0.60, 0.54), lens, face), body);
	rough = mix(rough, mix(0.6, 0.18, face), body);
	h += body * 0.9;
}

// Piso tátil direcional: placa de 25 cm com quatro barras ao longo da calçada.
void walk_tactile(float d, float s, float px, inout vec3 col, inout float rough, inout float h) {
	float on = 1.0 - smoothstep(0.125 - 0.5 * px, 0.125 + 0.5 * px, abs(d));
	if (on <= 0.0) {
		return;
	}
	float bars = paving_stripe(d + 0.125, 0.034, 0.0625, px);
	float joint = paving_stripe(s, 0.006, 0.25, px);
	float worn = vnoise(vec2(d * 9.0, s * 1.3)) * 0.6 + vnoise(vec2(d * 40.0, s * 17.0)) * 0.4;
	vec3 tile = mix(vec3(0.40, 0.235, 0.040), vec3(0.23, 0.17, 0.085), smoothstep(0.35, 0.75, worn));
	tile *= (0.78 + 0.3 * bars) * (1.0 - 0.5 * joint);
	col = mix(col, tile, on);
	rough = mix(rough, 0.72, on);
	h = mix(h, 0.45 * bars - 0.3 * joint, on);
}
