// Pisos das praças (praca_render.gd), incluído em road.gdshader. A classe vem em UV2.x:
// 24 pedra portuguesa, 26 saibro, 27 borracha, 28 quadra, 29 canteiro, 30 placas de concreto,
// 31 bloco intertravado, 32 gramado, 33 tinta no chão, 34 pedra da beira do lago.
// UV = (metros do eixo do caminho ou do centro do círculo, metros ao longo); UV2.y = meia largura
// (ou raio); COLOR = tinta, menos na pedra portuguesa (g = motivo / 8, b = 1 no círculo) e na
// quadra (r, g = meias medidas / 20, b = cor / 4).

vec3 pc_linear(vec3 c) {
	return c * (c * (c * 0.305306 + 0.682171) + 0.012523);
}

// Pedrinhas de 9 cm em fiadas tortas: tom de cada uma e a junta entre elas.
vec2 pc_cobble(vec2 p, float px) {
	vec2 q = p + 0.018 * vec2(sin(p.y * 9.0), sin(p.x * 8.0));
	vec2 cell = q / 0.095;
	cell.x += mod(floor(cell.y), 2.0) * 0.5;
	vec2 f = abs(fract(cell) - 0.5);
	float near = 1.0 - smoothstep(0.02, 0.055, px);
	float gap = smoothstep(0.38, 0.49, max(f.x, f.y)) * near;
	return vec2(mix(0.5, hash12(floor(cell)), near), gap);
}

// Desenho preto (1) sobre o branco (0) da pedra portuguesa.
float pc_motif(int motif, bool disc, vec2 uv, float rad, float px) {
	float x = uv.x;
	float s = uv.y;
	float aa = max(px * 0.8, 0.012);
	float edge = rad - abs(x);
	float ink = paving_stripe(edge - 0.16, 0.10, 400.0, aa) + paving_stripe(edge - 0.36, 0.24, 400.0, aa);
	float field = smoothstep(0.78 - aa, 0.78 + aa, edge);
	float m = 0.0;
	if (disc) {
		// rosácea: estrela de dezesseis pontas, anéis e pétalas
		float r = x / max(rad, 0.1);
		float a = s;
		float star = abs(fract(a / TAU * 8.0) - 0.5) * 2.0;
		float reach = mix(0.16, 0.56, star);
		m = 1.0 - smoothstep(reach - aa / rad, reach + aa / rad, r);
		float inner = abs(fract(a / TAU * 8.0 + 0.5) - 0.5) * 2.0;
		m *= smoothstep(mix(0.05, 0.30, inner) - aa / rad, mix(0.05, 0.30, inner) + aa / rad, r);
		m += paving_stripe(x - rad * 0.60, 0.16, 400.0, aa);
		float petal = abs(sin(a * (motif == 3 ? 12.0 : 8.0)));
		float lace = abs((x - rad * 0.74) - 0.42 * petal);
		m += 1.0 - smoothstep(0.10 - aa, 0.10 + aa, lace);
	} else if (motif == 0) { // onda larga atravessando o passeio
		float w = s + 0.55 * sin(x * 2.6);
		m = paving_stripe(w, 0.62, 1.7, aa * 1.2);
	} else if (motif == 1 || motif == 2) { // losangos em corrente ou faixas com losango no meio
		vec2 q = vec2(x, (fract(s / 2.4) - 0.5) * 2.4);
		float d = abs(q.x) * 1.0 + abs(q.y) * 1.0;
		m = smoothstep(0.62 - aa, 0.62 + aa, d) * (1.0 - smoothstep(0.86 - aa, 0.86 + aa, d));
		m += 1.0 - smoothstep(0.30 - aa, 0.30 + aa, d);
		if (motif == 2) {
			float side = abs(x) - (rad - 1.35);
			m += paving_stripe(side, 0.14, 400.0, aa);
			m *= step(1.5, rad);
		}
	} else if (motif == 3) { // escama
		vec2 q = vec2(x, s) / 0.9;
		q.x += mod(floor(q.y), 2.0) * 0.5;
		float d = length(fract(q) - vec2(0.5, 0.0));
		m = 1.0 - smoothstep(0.07, 0.07 + aa * 1.5, abs(d - 0.62));
	}
	return clamp(ink + m * field, 0.0, 1.0);
}

float pc_line(float d, float px) {
	return clamp((0.04 + 0.5 * px - abs(d)) / px, 0.0, min(1.0, 0.08 / px));
}

void praca_floor(int cls, vec2 p, vec2 uv, float rad, vec4 tint, float px, float mid, float fine,
		out vec3 col, out float rough, out vec2 relief, out float h) {
	vec4 gd = vec4(dFdx(p), dFdy(p));
	vec3 ink = pc_linear(tint.rgb);
	relief = vec2(0.0);
	rough = 0.85;
	h = fine * 0.2;
	if (cls == 24) {
		vec2 stone = pc_cobble(p, px);
		vec3 grain = cv_paving(p, px * 0.7, relief, rough);
		float m = pc_motif(int(tint.g * 8.0 + 0.5), tint.b > 0.5, uv, rad, px);
		// a cor troca de pedra em pedra, não no meio dela
		vec3 white = vec3(0.50, 0.475, 0.41) * (0.80 + 0.40 * stone.x);
		vec3 black = vec3(0.045, 0.050, 0.056) * (0.75 + 0.6 * stone.x);
		col = mix(white, black, m);
		col *= clamp(dot(grain, vec3(1.2, 2.45, 0.74)), 0.72, 1.2) * (0.86 + 0.24 * mid);
		col = mix(col, vec3(0.13, 0.115, 0.09), stone.y * 0.62);
		relief *= 0.45;
		rough = 0.72;
		h = 0.4 * (1.0 - stone.y) + 0.12 * stone.x;
	} else if (cls == 26 || cls == 29) {
		// saibro socado (claro, com a beira mais solta) e terra de canteiro coberta de casca
		vec2 slope;
		vec3 a = cls == 26 ? ink * 0.80 : vec3(0.075, 0.046, 0.028);
		vec4 soil = g_dirt(p, gd, px, a, a * vec3(0.80, 0.76, 0.70), rough, slope);
		float speck = mix(0.5, hash12(floor(p * 46.0)), 1.0 - smoothstep(0.008, 0.03, px));
		col = soil.rgb * (cls == 26 ? 0.86 + 0.28 * speck : 0.7 + 0.6 * speck) * (0.86 + 0.26 * mid);
		if (cls == 26) {
			col = mix(col, ink * (0.74 + 0.2 * mid), 0.55);
			float side = smoothstep(0.0, 0.5, rad - abs(uv.x) + 0.2 * (fine - 0.5));
			col *= 0.78 + 0.22 * side;
			slope *= 0.35;
		}
		relief = vec2(slope.x, -slope.y);
		h = soil.a * 0.5;
		rough = 0.95;
	} else if (cls == 27) { // piso de borracha granulada
		float grit = mix(0.5, hash12(floor(p * 90.0)), 1.0 - smoothstep(0.005, 0.02, px));
		col = ink * (0.80 + 0.28 * grit) * (0.90 + 0.18 * mid);
		rough = 0.92;
		h = grit * 0.12;
	} else if (cls == 28) { // quadra poliesportiva com as linhas de futsal e basquete
		vec2 hs = tint.rg * 20.0;
		int k = int(tint.b * 4.0 + 0.5);
		vec3 inside_c = k == 0 ? vec3(0.035, 0.145, 0.26) : (k == 1 ? vec3(0.05, 0.19, 0.095) : vec3(0.30, 0.075, 0.045));
		vec3 out_c = k == 2 ? vec3(0.05, 0.17, 0.09) : vec3(0.42, 0.17, 0.05);
		vec2 q = abs(uv);
		vec2 lim = hs - vec2(1.1, 0.9);
		float inner = step(q.x, lim.x) * step(q.y, lim.y);
		col = mix(out_c, inside_c, inner);
		float area = length(vec2(max(lim.x - q.x, 0.0), max(q.y - 1.3, 0.0)));
		col = mix(col, out_c * 0.9, inner * step(area, lim.y * 0.62));
		float w = max(px, 0.02);
		float ln = pc_line(q.x - lim.x, w) * step(q.y, lim.y + 0.04) + pc_line(q.y - lim.y, w) * step(q.x, lim.x + 0.04);
		ln += pc_line(uv.x, w) * step(q.y, lim.y) + pc_line(length(uv) - lim.y * 0.38, w);
		ln += pc_line(area - lim.y * 0.62, w) * inner;
		float chip = smoothstep(0.30, 0.42, vnoise(p * 3.1) * 0.6 + vnoise(p * 17.0) * 0.4);
		col = mix(col, vec3(0.74, 0.73, 0.68), clamp(ln, 0.0, 1.0) * mix(0.6, 1.0, chip));
		col = mix(vec3(0.21, 0.205, 0.19), col, mix(0.72, 1.0, chip));
		col *= 0.82 + 0.16 * fine + 0.16 * mid;
		rough = 0.78;
	} else if (cls == 30 || cls == 34) { // placas de concreto, com junta aberta
		vec2 size = cls == 30 ? vec2(1.25, 1.25) : vec2(0.62, 0.5);
		vec2 q = cls == 30 ? uv : vec2(uv.y, uv.x + 0.25);
		q.x += mod(floor(q.y / size.y), 2.0) * size.x * 0.5;
		float seam = paving_joint(q, size, 0.022, max(px * 0.76, 0.008));
		float tone = hash12(floor(q / size)) - 0.5;
		vec3 grain = cv_paving(p, px * 0.7, relief, rough);
		col = ink * clamp(dot(grain, vec3(1.2, 2.45, 0.74)), 0.66, 1.25) * (1.0 + tone * 0.16) * (0.84 + 0.24 * mid);
		col *= 1.0 - 0.55 * seam;
		relief *= 0.5;
		h = 0.35 - 0.35 * seam;
	} else if (cls == 31) { // bloco intertravado em espinha de peixe
		vec2 q = p / 0.105;
		vec2 c = floor(q);
		float k = mod(c.x - c.y, 4.0);
		vec2 f = fract(q);
		vec2 id = c;
		vec4 gap = vec4(f.x, 1.0 - f.x, f.y, 1.0 - f.y);
		if (k < 0.5) { gap.y = 1.0; }
		else if (k < 1.5) { gap.x = 1.0; id.x -= 1.0; }
		else if (k < 2.5) { gap.z = 1.0; id.y -= 1.0; }
		else { gap.w = 1.0; }
		float near = 1.0 - smoothstep(0.018, 0.05, px);
		float seam = (1.0 - smoothstep(0.03, 0.10, min(min(gap.x, gap.y), min(gap.z, gap.w)))) * near;
		float tone = mix(0.5, hash12(id), near) - 0.5;
		vec3 grain = cv_paving(p, px * 0.7, relief, rough);
		col = ink * 0.92 * clamp(dot(grain, vec3(1.2, 2.45, 0.74)), 0.72, 1.2) * (1.0 + tone * 0.36) * (0.82 + 0.28 * mid);
		// fiada de arremate mais escura na beira
		float rim = 1.0 - smoothstep(0.20 - px, 0.20 + px, rad - abs(uv.x));
		col *= 1.0 - 0.38 * rim * step(0.05, rad);
		col *= 1.0 - 0.5 * seam;
		relief *= 0.5;
		h = 0.3 - 0.3 * seam;
	} else if (cls == 32) { // gramado cuidado
		vec2 gs;
		vec4 grass = g_grass(p, gd, px, vec3(0.070, 0.150, 0.034), vec3(0.165, 0.260, 0.062), 0.04, 0.35, rough, gs);
		col = grass.rgb * (0.88 + 0.22 * mid);
		relief = vec2(gs.x, -gs.y);
		h = grass.a * 0.6;
	} else { // 33: tinta gasta sobre o piso
		float chip = smoothstep(0.30, 0.44, vnoise(p * 2.7) * 0.55 + vnoise(p * 15.0) * 0.45);
		col = mix(vec3(0.27, 0.26, 0.24), ink * (0.80 + 0.2 * mid), 0.35 + 0.6 * chip);
		rough = 0.8;
	}
}
