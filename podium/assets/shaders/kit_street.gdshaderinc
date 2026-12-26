// 1 street, 2 park, 3 BMX freestyle, 4 BMX racing.
uniform int street_style = 0;
uniform vec3 street_accent : source_color;
uniform vec3 street_ink : source_color;

// Recorte do bolso aplicado, aba de sarja, pespontos duplos e botão.
// Orienta pelo eixo de profundidade da coxa, inclusive sobre a dobra.
vec3 street_pants(vec3 c, float x, float px, inout float height) {
	float leg = c1.y;
	float z = c0.y;
	float outer = smoothstep(0.086, 0.122, abs(x));
	float front = smoothstep(0.022, 0.066, z);
	float crease = abs(z - 0.004);
	float tape = stitch(crease - 0.005, 0.0014, px) * outer;
	float y = leg * limbs_m;
	float top = (0.04 - c1.z) * torso_m;
	float dashed = 0.67 + 0.33 * sin(y * 1450.0) * (1.0 - smoothstep(0.001, 0.003, px));
	if (street_style == 4) {
		// Aberturas articuladas sobre a joelheira da calça de pista.
		float knee = (leg - 0.50) * limbs_m + 0.027 * abs(c0.x);
		float pad = stitch(knee, 0.105, px) * front;
		float joint = stitch(abs(knee) - 0.084, 0.020, px) * front;
		float rib = joint * (0.5 + 0.5 * cos(knee * 791.0));
		float stripe = outer * stitch(crease - 0.014, 0.015, px) * (1.0 - smoothstep(0.29, 0.40, leg));
		c = mix(c, street_accent, 0.92 * stripe);
		c = mix(c, c * vec3(1.8, 1.8, 1.6), pad);
		height += 0.0026 * pad + 0.0013 * rib;
		c *= 1.0 - 0.32 * rib;
	} else {
		float stitch_side = stitch(crease, 0.0025, px) * outer;
		c *= 1.0 - 0.26 * stitch_side;
		float seam = abs(x) - 0.103 - 0.46 * top;
		float mouth = stitch(seam, 0.0031, px) * front * stitch(top - 0.042, 0.060, px);
		c *= 1.0 - 0.51 * mouth;
		height -= 0.0017 * mouth;
		if (street_style == 3) {
			// Denim com emenda transversal e joelho lavado.
			float knee = y - 0.48 * limbs_m;
			float faded = front * gomo(knee, 0.0, 0.114);
			float edge = stitch(abs(knee) - 0.124, 0.0037, px) * front;
			c *= 1.0 + 0.72 * faded - 0.41 * edge;
			height += 0.0015 * edge;
		} else {
			vec2 p = vec2(z - 0.023, y - 0.286 * limbs_m);
			p.y += 0.092 * p.x;
			vec2 d = abs(p) - vec2(0.074, 0.079);
			float edge = max(d.x, d.y);
			float pocket = (1.0 - smoothstep(-px, px, edge)) * outer;
			float flap = stitch(p.y + 0.057, 0.023, px) * pocket;
			float stud = stitch(length(vec2(abs(p.x) - 0.047, p.y + 0.046)), 0.0058, px) * pocket;
			float thread = stitch(edge + 0.006, 0.0017, px) * dashed * outer;
			float rim = stitch(edge, 0.0026, px) * outer;
			c *= 1.0 + 0.30 * pocket - 0.45 * rim - 0.38 * flap + 0.36 * thread;
			c = mix(c, vec3(0.32, 0.30, 0.24), stud);
			height += 0.0032 * pocket + 0.0025 * flap + 0.0016 * stud - 0.0011 * thread;
		}
	}
	height += 0.0014 * tape;
	return c * (1.0 + 0.41 * tape * dashed);
}

vec3 street_jersey(vec3 c, float x, float t, float px, inout float height) {
	vec3 cream = vec3(0.86, 0.805, 0.68);
	float ax = abs(x);
	bool back = c0.y < 0.0;
	bool sleeve = c0.z > 0.5;
	float arm = c1.x;
	float y = (t - 0.647) * torso_m;
	float aa = px / torso_m;
	vec3 team = street_accent;
	float raglan = ax - 0.062 - max(0.0, 0.976 - t) * 0.455;
	float side = smoothstep(-px, px, raglan);
	float seam = stitch(raglan, 0.0020, px);
	if (street_style == 1) {
		if (sleeve) {
			float label = stitch(arm - top_sleeve + 0.048, 0.015, aa) * stitch(c0.y, 0.020, px);
			c = mix(c, team, label);
			height += label * 0.0012;
		} else {
			// Serigrafia de sol poente, horizonte interrompido. As
			// faixas têm a mesma espessura quando a camiseta dobra.
			vec2 p = vec2(x, y + 0.047) * (back ? 0.84 : 1.0);
			float r = length(p);
			float disk = 1.0 - smoothstep(0.083 - px, 0.083 + px, r);
			float slash = 0.5 + 0.5 * cos((p.y + 0.003 * sin(p.x * 32.0)) * 493.0);
			float cuts = smoothstep(0.26, 0.53, slash);
			float lower = 1.0 - smoothstep(-0.022, 0.022, p.y);
			float mask = disk * mix(1.0, cuts, lower) * (1.0 - smoothstep(0.008, 0.022, px));
			c = mix(c, mix(team, cream, 0.33 * lower), mask);
			float wave = abs(p.y + 0.009 * sin(p.x * 38.0) + 0.11 * p.x);
			c = mix(c, street_ink, stitch(wave, 0.006, px) * disk);
			c = mix(c, cream, stitch(wave - 0.0085, 0.0019, px) * disk);
			height += 0.00034 * mask;
			c = transfer(c, back, vec2(0.0, 0.76), vec2(0.099, 0.029), code.xyz, 3, px);
		}
	} else if (street_style == 2 || street_style == 3) {
		bool freestyle = street_style == 3;
		vec3 sleeve_col = freestyle ? street_ink : mix(street_ink, team, 0.64);
		if (sleeve) {
			float hem = (top_sleeve - arm) * arm_m;
			c = mix(sleeve_col, team, stitch(hem - 0.049, 0.013, px));
			c = mix(c, cream, stitch(hem - 0.075, 0.004, px));
			if (freestyle) {
				float pad = stitch(arm - 0.51, 0.114, aa) * (1.0 - smoothstep(-0.012, 0.021, c0.y));
				c *= 1.0 + 0.62 * pad;
				height += 0.0035 * pad;
			}
		} else {
			c = mix(c, sleeve_col, side);
			c *= 1.0 - 0.20 * seam;
			height += 0.0011 * seam;
			if (freestyle) {
				float chevron = y + 0.112 - ax * 0.48;
				c = mix(c, street_ink, 1.0 - smoothstep(-px, px, chevron));
				c = mix(c, team, stitch(chevron - 0.026, 0.015, px));
				c = mix(c, street_ink, stitch(chevron - 0.049, 0.0024, px));
			} else {
				float thin = stitch(abs(x) - 0.011, 0.0021, px);
				float fly = (1.0 - smoothstep(0.68, 0.72, t)) + smoothstep(0.827, 0.843, t);
				if (!back) {
					float hole = stitch(length(vec2(x, mod(y, 0.069) - 0.023)), 0.0055, px) * fly;
					c = mix(c, street_ink, thin * fly);
					c = mix(c, vec3(0.14, 0.13, 0.11), hole);
					height += 0.0016 * thin + 0.0024 * hole;
				}
			}
			// Nas costas do park, reservar a área abaixo da sigla ao número.
			bool above = back && !freestyle;
			c = transfer(c, back, vec2(0.0, above ? 0.866 : 0.699), above ? vec2(0.076, 0.023) : vec2(0.112, 0.039), code.xyz, 3, px);
		}
	} else if (street_style == 4) {
		float panel = ax - 0.142 + y * 0.48 * sign(x);
		if (sleeve) {
			float arc = arm + 0.55 * abs(c0.y);
			c = mix(top_col, street_ink, smoothstep(0.31, 0.365, arc));
			c = mix(c, top_col2, stitch(arc - 0.39, 0.063, aa));
			c = mix(c, top_col, stitch(arc - 0.85, 0.065, aa));
			height += 0.0009 * stitch(arc - 0.468, 0.005, aa);
		} else {
			float slash = y - 0.54 * x + 0.155;
			c = mix(c, street_ink, smoothstep(-px, px, max(panel, -slash)));
			c = mix(c, top_col2, stitch(slash - 0.034, 0.016, px));
			c = mix(c, cream, stitch(slash - 0.006, 0.0037, px));
			c = transfer(c, back, vec2(0.0, back ? 0.866 : 0.726), vec2(0.089, back ? 0.023 : 0.030), code.xyz, 3, px);
		}
	}
	if (!back && !sleeve && street_style != 4) {
		vec2 label = vec2(x - 0.091, (t - top_hem) * torso_m - 0.037);
		float patch = stitch(label.x, 0.022, px) * stitch(label.y, 0.011, px);
		float bar = stitch(label.y - 0.004, 0.002, px) * stitch(label.x, 0.016, px);
		c = mix(c, cream, patch);
		c = mix(c, street_ink, bar);
		height += 0.00087 * patch;
	}
	return c;
}
