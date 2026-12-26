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

// No braço, p.x aponta para o cotovelo e p.y envolve o deltoide.
// A tinta continua pelos lados sem cortar o desenho na costura do atlas.
float boxing_ink(int k, float u, float theta, float size_m, float aa) {
	vec2 p = vec2((u - 0.23) * size_m, (theta - 0.32) * 0.051) / 0.109;
	float w = aa / 0.109;
	// O decalque assentado na pele guarda variações da agulha,
	// pequenas o bastante para se fundirem em um plano aberto.
	p += 0.009 * vec2(noise2(p * 27.0), noise2(p.yx * 30.0)) - 0.0045;
	float r = length(p);
	float phi = atan(p.y, p.x);
	float value;
	if (k == 14) {
		// Âncora. O anel, a haste, a cruzeta e as duas unhas
		// compartilham um eixo vertical na lateral do braço.
		vec2 a = vec2(abs(p.y),p.x);
		float ring = ink_line(length(a - vec2(0.0,-0.413)) - 0.105,0.036,w);
		float stock = ink_line(a.y + 0.208,0.036,w) * ink_line(a.x,0.238,w);
		float shank = ink_line(a.x,0.039,w) * ink_line(a.y - 0.046,0.403,w);
		float arms = ink_line(length(a - vec2(0.0,-0.023)) - 0.430,0.047,w);
		arms *= smoothstep(0.10,0.15,a.y);
		float fluke = max(abs(a.x - 0.40) + 0.52 * (0.192 - a.y), abs(a.y - 0.095) * 0.72);
		float palm = ink_line(fluke,0.103,w);
		value = max(max(ring,stock),max(shank,max(arms,palm)));
		if (w < 0.036) {
			float etching = ink_line(a.x - 0.016,0.011,w) * ink_line(a.y - 0.065,0.206,w);
			float rope = ink_line(a.x - 0.162 * sin(11.0 * a.y + 1.2),0.016,w);
			rope *= ink_line(a.y - 0.022,0.259,w) * smoothstep(0.050,0.067,a.x);
			value = max(value * (1.0 - 0.56 * etching), rope);
		}
	} else if (k == 15) {
		// Borboleta com duas asas de cada lado, nervuras e ocelos
		// em negativo. Os detalhes estreitos desaparecem à distância.
		vec2 a = vec2(abs(p.y),p.x);
		float d = length(vec2(a.x - 0.28, a.y + 0.68 * a.x - 0.013) / vec2(0.293,0.211));
		float b = length(vec2(a.x - 0.209, a.y - 0.37 * a.x - 0.154) / vec2(0.208,0.217));
		float wings = min(d,b);
		float edge = ink_line(wings,1.0,w * 3.91);
		float fill = smoothstep(0.63,0.87,wings);
		float legs = ink_line(a.x,0.036,w) * ink_line(a.y,0.296,w);
		float feeler = ink_line(a.x - 3.2 * (a.y + 0.251) * (a.y + 0.251),0.012,w);
		feeler *= ink_line(a.y + 0.338,0.11,w);
		if (w < 0.034) {
			float veins = ink_line(sin(atan(a.y,a.x) * 8.0 + 0.53 * a.x),0.26,9.0 * w);
			float spot = length(a - vec2(0.44,-0.285));
			float small = length(a - vec2(0.27,0.265));
			fill = max(fill, max(0.77 * veins, ink_line(min(spot,small) - 0.059,0.018,w)));
			fill *= 1.0 - ink_line(min(spot,small),0.035,w);
		}
		value = max(max(legs,feeler),edge * (0.27 + 0.73 * fill));
	} else if (k == 11) {
		// Sol vazado com raios desiguais entre dois ramos de louro.
		float ray = fract(phi * 2.864789) - 0.5;
		float rays = ink_line(ray, clamp((0.47 - r) * 1.01, 0.0, 0.31), w * 7.0);
		float length_ray = 0.393 + 0.047 * sin(9.0 * phi);
		rays *= smoothstep(0.245,0.271,r) * (1.0 - smoothstep(length_ray,length_ray+0.039,r));
		// Pontilhado em torno do sol, sem tremular a distância.
		float dot_r = length(vec2(r - 0.484, ray * 0.16));
		rays = max(rays, ink_line(dot_r, 0.014,w) * (1.0 - smoothstep(0.024,0.046,w)));
		float sun = max(ink_line(r - 0.199, 0.029, w), ink_line(r, 0.116, w) * 0.62);
		float side = abs(p.y) - 0.55 + 0.89 * p.x * p.x;
		float f = fract(p.x * 6.7) - 0.50;
		float leaf = length(vec2(f - 1.8 * side, 6.0 * side - 0.27));
		float laurel = max(ink_line(side, 0.015, w), ink_line(leaf, 0.315, w * 5.2));
		laurel = max(laurel,ink_line(leaf - 0.43,0.04,w * 4.1) * 0.51);
		laurel *= 1.0 - 0.48 * ink_line(f - side * 2.0,0.046,w * 5.9) * smoothstep(0.0,0.041,side);
		laurel *= 1.0 - smoothstep(0.59,0.74,abs(p.x));
		value = max(max(sun, rays), laurel);
	} else if (k == 12) {
		// Ave em subida. As penas acompanham o volume do bíceps.
		float y = abs(p.y + 0.036 * sin(5.0 * p.x));
		float swoop = p.x - 0.28 * sin(4.1 * y) + 0.14;
		float wing = abs(fract(6.4 * swoop) - 0.5);
		float cut = 0.112 + (1.0 - y) * 0.27;
		float fan = ink_line(wing, cut - 0.047, 5.1 * w);
		fan *= ink_line(swoop - 0.017, cut, w) * smoothstep(0.044,0.15,y) * (1.0 - smoothstep(0.64,0.88,y));
		float body = ink_line(y, max(0.013, 0.116 - 0.14 * abs(p.x)), w) * ink_line(p.x - 0.025, 0.421, w);
		float plume = ink_line(y + 0.12 * sin(5.8 * p.x), 0.034, w) * ink_line(p.x - 0.51, 0.265, w);
		float beak = ink_line(length((p - vec2(-0.39,0.061)) * vec2(1.8,0.89)), 0.116, w);
		float crest = ink_line(y + 0.22 * sin(5.2 * p.x + 0.57), 0.022,w) * ink_line(p.x + 0.51,0.184,w);
		float feather = ink_line(swoop + 0.069 - 0.34 * y,0.022,w) * ink_line(y - 0.65,0.35,w);
		float tail = ink_line(y - 0.114 - 0.152 * sin(6.7 * p.x - 1.35),0.018,w) * ink_line(p.x - 0.504,0.278,w);
		float center = ink_line(y,0.052,w) * ink_line(p.x - 0.53,0.231,w);
		// Os espaços sem tinta definem o peito e o olho.
		float eye = ink_line(length(p - vec2(-0.41,0.07)),0.016,w);
		float rib = ink_line(abs(p.x - 0.42*y) - 0.031,0.018,w) * ink_line(y,0.13,w);
		value = max(max(body, beak), max(fan, plume));
		value = max(value, max(max(tail, crest), max(feather,center)));
		value *= 1.0 - max(eye,rib);
	} else {
		// Três arcos de sombra com uma estrela entre faixas do antebraço.
		float ridge = abs(p.x - 0.14 * cos(p.y * 4.274)) - 0.19;
		float rim = max(ink_line(ridge, 0.053,w), ink_line(ridge - 0.116, 0.018,w));
		float star = ink_line(r - 0.113 * cos(5.0 * phi), 0.22, w);
		float gap = smoothstep(0.30,0.35,r);
		float wave = ink_line(ridge + 0.09,0.015,w);
		float dotted = length(vec2(ridge + 0.151,(fract(p.y * 8.0) - 0.5) * 0.126));
		float border = max(wave, ink_line(dotted,0.022,w));
		value = max(max(max(rim,border) * gap, star),ink_line(r - 0.364,0.021,w));
		value *= 1.0 - 0.64 * ink_line(r - 0.095,0.012,w);
		value *= 1.0 - smoothstep(1.08,1.26,abs(p.y));
		float edge = abs((u - 0.65) * size_m) - 0.016;
		value = max(value, max(ink_line(edge,0.005,aa),ink_line(edge - 0.012,0.002,aa)));
	}
	return value * smoothstep(0.035,0.085,u);
}

float ink(int k, float u, float theta, float size_m, float aa) {
	if (k >= 11) {
		return boxing_ink(k, u, theta, size_m, aa);
	}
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
	// As regiões antigas perdem contraste. O azul frio da tinta
	// migra para a sombra quente da pele junto ao contorno.
	float healed = noise2(suv * 92.0 + tattoo_seed * 8.4);
	float mottled = noise2(suv * 37.0 + 10.6 * tattoo_seed);
	float age = 0.37 * tattoo_seed + 0.28 * mottled + 0.35 * healed;
	float boundary = 4.0 * coverage * (1.0 - coverage);
	vec3 pigment = min(ink_col, skin * 0.29) + skin * (0.064 + 0.14 * age);
	pigment *= mix(vec3(0.94, 1.05, 1.18),vec3(1.06,0.98,0.96),boundary);
	float density = (0.98 - 0.12 * age) * (0.918 + grain * 0.12 + 0.056 * healed);
	return mix(skin, pigment, clamp(coverage * density,0.0,1.0));
}
