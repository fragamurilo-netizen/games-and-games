// Judogi de algodão piquet e dobok leve. Distâncias em metros na peça.
uniform bool dobok = false;
uniform vec2 gi_pull = vec2(0.0);  // pressão na lapela esquerda e na manga direita

// Estrias curtas que se juntam sob os dedos e pregas de tração mais
// compridas na sarja. As dobras grandes são resolvidas em cloth.glsl.
vec3 gi_tension(vec3 c, float pixel, inout float height) {
	bool sleeve = c0.z > 0.50;
	float pressure = sleeve ? gi_pull.y : gi_pull.x;
	if (pressure <= 0.001 || cloth_on < 0.5 || (sleeve ? c0.x > 0.0 : c0.y < 0.0)) {
		return c;
	}
	vec2 q = sleeve ? vec2((c1.x - 0.65) * arm_m, c0.y - mix(eixo_braco.y,eixo_braco.z,0.30) - 0.044)
					: vec2(c0.x * 0.19 - 0.054, (c1.z - 0.791) * torso_m);
	float d = length(q);
	float area = pressure * (1.0 - smoothstep(0.0, sleeve ? 0.158 : 0.224, d));
	float theta = atan(q.y,q.x + 0.00001);
	float rake = theta + 0.75 * sin(theta + d * 5.0);
	float creases = cos(9.0 * rake - d * 17.0) * 0.67 + 0.33 * cos(15.0 * theta + 0.81);
	float ridges = creases * area * smoothstep(0.010,0.033,d) * (1.0 - smoothstep(0.003,0.007,pixel));
	float pinch = area * stitch(d - 0.018,0.006,pixel);
	height += 0.0029 * ridges - 0.0014 * pinch;
	return c * (1.0 + 0.125 * ridges - 0.14 * pinch - 0.047 * area);
}

vec3 gi_front(vec3 c, float x, float t, float px, inout float height) {
	float depth = dobok ? 0.205 : 0.308;
	float v = (t - 0.985 + depth) * (0.19 * top_neck.z / depth);
	// A lapela da esquerda do atleta cai por cima da direita e continua
	// na aba até a bainha. O dobok tem apenas o colar fechado em V.
	float near = x - v;
	float far = -x - v;
	float seam = dobok ? abs(x) - v : (near >= 0.0 ? near : far);
	float gate = smoothstep(0.232, 0.316, t) * (1.0 - smoothstep(0.969, 1.001, t));
	if (dobok) {
		gate *= smoothstep(0.695, 0.724, t);
	}
	if (undershirt) {
		float tee = smoothstep(-px, px, v - abs(x));
		c = mix(c, vec3(0.88, 0.89, 0.91), tee);
	}
	float width = dobok ? 0.026 : 0.040;
	float band = stitch(seam - width * 0.5, width * 0.5, px) * gate;
	float edge = gate * stitch(seam - width - 0.001, 0.0023, px);
	float lip = gate * stitch(near, 0.0027, px);
	float grain = 1.0 - smoothstep(0.0009, 0.0028, px);
	float rib = 0.5 + 0.5 * cos(1420.0 * seam);
	float pitch = 0.5 + 0.5 * sin(1210.0 * t * torso_m);
	float thread = rib * (0.48 + 0.52 * pitch) * grain;
	vec3 cloth = dobok ? vec3(0.012, 0.014, 0.023) : top_col * 0.81;
	// Canais paralelos costurados na entretela de quatro camadas.
	float run = (fract((seam + 0.001) / 0.0062) - 0.5) * 0.0062;
	float channel = band * stitch(run, 0.00083, px);
	// Sarja diagonal da gola sobre as linhas de pesponto.
	float twill = cos(2600.0 * (seam + 0.58 * t * torso_m)) * band * grain;
	c *= 1.0 - 0.51 * edge - 0.39 * lip;
	c = mix(c, cloth * (1.1 - 0.28 * thread), band);
	c *= 1.0 - 0.21 * channel - 0.17 * lip + 0.061 * twill;
	height += band * (0.0035 + 0.00035 * rib * grain) - 0.00082 * edge - 0.00043 * channel + 0.00013 * twill;
	if (!dobok) {
		float apron = (1.0 - smoothstep(0.227, 0.295, t)) * smoothstep(-0.22, -0.204, t);
		float gap = x + 0.099 - 0.064 * t;
		c *= 1.0 - apron * (0.46 * stitch(gap, 0.0029, px) + 0.17 * stitch(gap + 0.024, 0.0012, px));
		height += apron * 0.0024 * stitch(gap + 0.012, 0.011, px);
	}
	return c;
}

vec3 gi_weave(vec3 c, bool lower, vec2 p, float px, inout float height) {
	if (!dobok && !lower && c0.z > 0.48) {
		float cuff = (top_sleeve - c1.x) * arm_m;
		float row = max(stitch(cuff - 0.009, 0.0011, px), stitch(cuff - 0.023, 0.0011, px));
		float gather = sin(81.0 * cuff + 29.0 * c0.y) + 0.34 * cos(143.0 * cuff - 19.0 * c0.y);
		gather *= smoothstep(0.030, 0.091, cuff) * (1.0 - smoothstep(0.27, 0.43, cuff));
		height += 0.0016 * gather - 0.00071 * row;
		c *= 1.0 - 0.28 * row + 0.053 * gather;
	}
	if (!dobok && lower) {
		// Tecido duplo na frente da calça. As três fileiras de
		// pesponto distribuem a carga de ajoelhar no tatame.
		float knee = (c1.y - 0.515) * limbs_m;
		float outer = c0.y - eixo_perna.y;
		float flap = smoothstep(-0.028, 0.008, outer);
		float hem = abs(knee) - 0.176;
		float facing = flap * (1.0 - smoothstep(-px, px, hem));
		float edge = stitch(hem, 0.0014, px) + stitch(hem + 0.006, 0.00083, px);
		float seam = edge * flap + facing * stitch(outer - 0.004, 0.0016, px);
		height += 0.00115 * facing - 0.00072 * seam;
		c *= 1.0 - 0.037 * facing - 0.21 * seam;
	} else if (!dobok && c0.z < 0.50) {
		// Reforço de ombro e costura de união entre a trama de
		// grão de arroz e o tecido em losangos das abas inferiores.
		float shoulder = abs(c0.x) * 0.19 - 0.178 + 0.019 * sin(c1.z * 12.0);
		float high = smoothstep(0.65, 0.85, c1.z);
		float yoke_edge = high * (stitch(shoulder, 0.0014, px) + stitch(shoulder + 0.007, 0.001, px));
		float hem = (c1.z - 0.135) * torso_m;
		float join_row = max(stitch(hem,0.0012,px),stitch(hem+0.008,0.0012,px));
		c *= 1.0 - 0.23 * yoke_edge - 0.14 * join_row;
		height += 0.00092 * high * stitch(shoulder + 0.004, 0.004, px) - 0.00062 * join_row;
	}
	float fade = 1.0 - smoothstep(0.0012, 0.0036, px);
	if (fade <= 0.0) {
		return c;
	}
	// Grão de arroz na parte superior, losangos leves nas abas.
	vec2 grid = p * (dobok ? vec2(168.0, 139.0) : vec2(157.5, 298.0));
	grid.x += 0.5 * mod(floor(grid.y), 2.0);
	vec2 cell = (fract(grid) - 0.5) * 2.0;
	float seed_stitch = 1.0 - smoothstep(0.19, 1.16, dot(cell, cell));
	float twill = cos(807.0 * (p.x + p.y)) * cos(807.0 * (p.x - p.y));
	float yoke = lower ? 0.0 : smoothstep(0.124, 0.14, c1.z);
	float cord = cos(1730.0 * p.y + 0.67 * cell.x) * (1.0 - smoothstep(0.0008, 0.0020, px));
	// Grão de arroz horizontal com quatro pontos por polegada.
	// A calça usa sarja simples. O losango fica só na aba do casaco.
	float diagonal = cos(2200.0 * (p.y + p.x * 0.62)) * 0.34;
	float pattern = mix((lower && !dobok) ? diagonal : 0.61 * twill, (seed_stitch - 0.31) * (1.0 + cord * 0.19), yoke) * fade;
	height += 0.00052 * pattern;
	return c * (1.0 + (dobok ? 0.067 : 0.20) * pattern);
}

vec3 gi_wrap(vec3 c, float x, float t, float px, inout float height) {
	float d = (t - 0.24) * torso_m + 0.004 * sin(12.0 * x);
	float w = 0.022;
	float band = stitch(d, w, px);
	float border = stitch(abs(d) - w, 0.0022, px);
	float thread = cos(d * 1870.0) * (1.0 - smoothstep(0.001, 0.0026, px));
	c *= 1.0 - 0.48 * stitch(d + w * 0.56, 0.021, px);
	c = mix(c, belt_col * (1.06 + 0.27 * thread + 0.27 * border), band);
	height += (0.0032 + thread * 0.00028) * band - 0.00025 * border;
	return c;
}

vec3 gi_tie(vec2 uv, bool knot, bool left, inout float height) {
	float fade = 1.0 - smoothstep(0.028, 0.077, fwidth(uv.x));
	float line = cos(uv.x * 74.0) * fade;
	float seam = stitch(abs(uv.x - 0.5) - 0.442, 0.021, fwidth(uv.x));
	vec3 c = belt_col * (1.22 + 0.26 * line - 0.38 * seam);
	height = 0.0002 * line - 0.00045 * seam;
	if (!knot) {
		float trim = stitch(uv.y - 0.925, 0.018, fwidth(uv.y));
		c = mix(c, left ? vec3(0.72, 0.40, 0.073) : vec3(0.62, 0.058, 0.024), trim);
		if (left && uv.y > 0.57 && uv.y < 0.83) {
			float spot = (uv.y - 0.57) * 3.0 / 0.26;
			vec2 q = vec2(fract(spot), uv.x);
			float ink = glyph(code[clamp(int(spot), 0, 2)], q * vec2(1.0, 2.0) - vec2(0.0, 0.50));
			c = mix(c, vec3(0.76, 0.51, 0.18), ink);
		}
	}
	return c;
}
