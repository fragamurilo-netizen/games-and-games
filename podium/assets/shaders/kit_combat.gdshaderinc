// Judogi de algodão piquet e dobok leve. Distâncias em metros na peça.
uniform bool dobok = false;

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
	float width = dobok ? 0.026 : 0.045;
	float band = stitch(seam - width * 0.5, width * 0.5, px) * gate;
	float edge = gate * stitch(seam - width - 0.001, 0.0023, px);
	float lip = gate * stitch(near, 0.0027, px);
	float grain = 1.0 - smoothstep(0.0009, 0.0028, px);
	float rib = 0.5 + 0.5 * cos(1420.0 * seam);
	float pitch = 0.5 + 0.5 * sin(1210.0 * t * torso_m);
	float thread = rib * (0.48 + 0.52 * pitch) * grain;
	vec3 cloth = dobok ? vec3(0.012, 0.014, 0.023) : top_col * 0.81;
	c *= 1.0 - 0.38 * edge - 0.27 * lip;
	c = mix(c, cloth * (1.1 - 0.28 * thread), band);
	height += band * (0.0035 + 0.00035 * rib * grain) - 0.00082 * edge;
	if (!dobok) {
		float apron = (1.0 - smoothstep(0.227, 0.295, t)) * smoothstep(-0.22, -0.204, t);
		float gap = x + 0.099 - 0.064 * t;
		c *= 1.0 - apron * (0.46 * stitch(gap, 0.0029, px) + 0.17 * stitch(gap + 0.024, 0.0012, px));
		height += apron * 0.0024 * stitch(gap + 0.012, 0.011, px);
	}
	return c;
}

vec3 gi_weave(vec3 c, bool lower, vec2 p, float px, inout float height) {
	float fade = 1.0 - smoothstep(0.0012, 0.0036, px);
	if (fade <= 0.0) {
		return c;
	}
	// Grão de arroz na parte superior, losangos leves nas abas.
	vec2 grid = p * (dobok ? vec2(168.0, 139.0) : vec2(153.0, 225.0));
	grid.x += 0.5 * mod(floor(grid.y), 2.0);
	vec2 cell = (fract(grid) - 0.5) * 2.0;
	float seed_stitch = 1.0 - smoothstep(0.19, 1.16, dot(cell, cell));
	float twill = cos(807.0 * (p.x + p.y)) * cos(807.0 * (p.x - p.y));
	float yoke = lower ? 0.0 : smoothstep(0.21, 0.29, c1.z);
	float pattern = mix(0.61 * twill, seed_stitch - 0.31, yoke) * fade;
	height += 0.00032 * pattern;
	return c * (1.0 + (dobok ? 0.067 : 0.15) * pattern);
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
