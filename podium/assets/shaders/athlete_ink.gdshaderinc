// Desenhos próprios em coordenadas cilíndricas da pose de repouso.
// Uma volta vai de -PI a PI. Zero é a face externa, PI/2 é a frente.
uniform vec3 arm_axis_x = vec3(0.18);
uniform vec3 leg_axis_x = vec3(0.09);

float ink_axis(vec3 axis, float t) {
	return t < 0.5 ? mix(axis.x, axis.y, t * 2.0) : mix(axis.y, axis.z, t * 2.0 - 1.0);
}

float ink_angle(vec3 ax, vec3 az, float t) {
	vec2 delta = vec2(abs(c0.x) * face_dims.x - ink_axis(ax, t), c0.y - ink_axis(az, t));
	return atan(delta.y, delta.x);
}

// Traço de borda difusa, suavizado conforme a cobertura do pixel.
float ink_line(float d, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(d));
}

// Desenhos localizados. O eixo x aponta para a mão ou o pé.
// A unidade é a largura de um medalhão de 5 a 7 cm.
float ink_motif(int k, vec2 p, float aa) {
	float r = length(p);
	if (k == 4) {
		// Ramo de oliveira, com pares de folhas desencontrados.
		float stem = p.y - 0.09 * sin(3.5 * p.x);
		float t = fract(p.x * 3.4 + step(0.0, stem) * 0.42) - 0.5;
		float y = abs(stem);
		float leaf = length(vec2(t - y * 1.46 + 0.22, y * 2.5 - 0.40));
		float leaves = ink_line(leaf, 0.294, aa) * (0.50 + 0.5 * smoothstep(0.0, 0.18, abs(t)));
		float branch = max(ink_line(stem, 0.023, aa), leaves);
		return branch * (1.0 - smoothstep(0.76, 0.93, abs(p.x)));
	}
	if (k == 6) {
		// Rosa dos ventos, com pontas longas e curtas alternadas.
		vec2 q = vec2(max(abs(p.x), abs(p.y)), min(abs(p.x), abs(p.y)));
		float ray = q.x + q.y * 4.8;
		float star = max(ink_line(ray, 0.66, aa), ink_line(q.x + 3.4 * (q.x - q.y), 0.24, aa));
		return max(star, max(ink_line(r - 0.43, 0.023, aa), ink_line(r - 0.36, 0.010, aa)));
	}
	if (k == 7 || k == 8) {
		// Cordilheira ao amanhecer ou ondulação do mar dentro de um círculo.
		float sun = length(p + vec2(0.21, k == 7 ? 0.15 : -0.13));
		float ridge = min(abs(p.y + 0.10) * 1.07 - 0.12, abs(p.y - 0.23) * 1.17 - 0.08);
		float wave = 0.07 * sin(p.y * 11.0 + 0.85 * sin(p.y * 16.0 + 0.3)) - 0.04;
		float d = p.x - (k == 7 ? ridge : wave);
		float art = max(ink_line(d, 0.034, aa), ink_line(d - 0.108, 0.023, aa));
		art = max(art, smoothstep(0.16 - aa, 0.16 + aa, d) * (k == 7 ? 0.80 : 0.64));
		art = max(art, ink_line(sun, 0.105, aa));
		return max(ink_line(r - 0.5, 0.032, aa), art * ink_line(r, 0.46, aa));
	}
	if (k == 9) {
		// Órbitas inclinadas e três corpos.
		vec2 a = vec2(p.x + p.y * 0.55, p.y - p.x * 0.55);
		float orbit = ink_line(length(a * vec2(1.0, 2.75)) - 0.77, 0.034, aa);
		float b = min(length(a - vec2(0.6, -0.18)), length(a + vec2(0.69, 0.12)));
		return max(orbit, max(ink_line(r, 0.208, aa), ink_line(b, 0.08, aa)));
	}
	// Flecha com duas penas e ponta vazada.
	float center = ink_line(p.y, 0.024, aa) * ink_line(p.x, 0.74, aa);
	float d = abs(p.y) * 1.65 - p.x;
	float point = ink_line(d - 0.77, 0.045, aa) * ink_line(p.x + 0.61, 0.19, aa);
	float tail = max(ink_line(d + 0.37, 0.041, aa), ink_line(d + 0.55, 0.041, aa));
	return max(center, max(point, tail * ink_line(p.y, 0.17, aa)));
}

float ink(int k, float u, float theta, float size_m, float aa) {
	float seed = tattoo_seed;
	float turn = theta + seed * 6.28;
	if (k == 1) {
		// Bracelete com duas larguras e friso em ziguezague.
		float d = (u - (0.30 + seed * 0.12)) * size_m;
		float zig = 0.004 * abs(fract(turn * 3.183099) - 0.5);
		return max(ink_line(d, 0.012, aa), max(ink_line(d - 0.028, 0.004, aa), ink_line(d + 0.024 + zig, 0.002, aa)));
	}
	if (k == 2 || k == 3) {
		// Ondas de tinta preta e espaços negativos atravessam toda a manga.
		float q = u * size_m * 44.0 + seed * 29.0;
		float x = q + 1.35 * sin(3.0 * turn + 0.64 * q);
		float y = 4.0 * turn - 0.9 * q + 1.1 * sin(x * 0.5);
		float outline = ink_line(sin(x), 0.28, aa * 56.0);
		float ribbon = ink_line(sin(y), 0.45, aa * 43.0) * (0.65 + 0.34 * cos(2.0 * x));
		float shade = smoothstep(0.12, 0.63, sin(q + 2.0 * turn) * sin(y)) * 0.8;
		float limit = k == 3 ? 0.48 : 0.92;
		float mask = smoothstep(0.065, 0.13, u) * (1.0 - smoothstep(limit - 0.04, limit, u));
		return max(outline, max(shade, ribbon)) * mask;
	}
	if (k == 5) {
		// Losangos em fileiras, parte deles preenchidos.
		vec2 grid = vec2(u * size_m * 25.0, turn * 1.591549);
		grid.y += 0.5 * floor(grid.x);
		vec2 f = abs(fract(grid) - 0.5);
		float diamond = f.x + f.y;
		float dark = step(0.69, hash2(floor(grid) + seed));
		return ink_line(diamond - 0.25, 0.085 + 0.145 * dark, aa * 24.0) * smoothstep(0.15, 0.19, u) * (1.0 - smoothstep(0.49, 0.55, u));
	}
	float center = k == 4 || k == 9 || k == 10 ? 0.71 : 0.28;
	float width = k == 4 || k == 10 ? 0.085 : 0.065;
	vec2 p = vec2((u - center) * size_m, (theta - 0.18 - 0.6 * seed) * 0.047) / width;
	return ink_motif(k, p, aa / width);
}

vec3 ink_tint(vec3 skin, float coverage, float grain) {
	// O pigmento fica sob a pele, sem clarear as áreas de pele escura.
	vec3 pigment = min(ink_col, skin * 0.47) + skin * 0.19;
	float density = mix(0.83, 0.92, tattoo_seed) * (0.96 + grain * 0.08);
	return mix(skin, pigment, coverage * density);
}
