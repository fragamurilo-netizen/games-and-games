shader_type canvas_item;
// Fundo pintado do cartaz de cada noite (4.21.0). Um desenho por conceito, com as cores e a
// semente do evento. O ruído vem de uma textura pequena: nada de laço longo por pixel no celular.
uniform int concept = 0;
uniform vec4 left_ink : source_color = vec4(0.75, 0.08, 0.08, 1.0);
uniform vec4 right_ink : source_color = vec4(0.08, 0.25, 0.75, 1.0);
uniform vec4 accent : source_color = vec4(0.95, 0.78, 0.4, 1.0);
uniform vec4 base : source_color = vec4(0.03, 0.035, 0.05, 1.0);
uniform sampler2D grain : repeat_enable, filter_linear;
uniform float seed = 0.0;
uniform float aspect = 1.0;
uniform float slant = 0.2;
uniform vec2 heart = vec2(0.5, 0.38);

float ns(vec2 p) { return texture(grain, p + vec2(seed * 0.37, seed * 0.71)).r; }

float fbm(vec2 p) { return ns(p) * 0.55 + ns(p * 2.13 + 0.31) * 0.30 + ns(p * 4.7 + 0.77) * 0.15; }

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))) + seed * 17.0;
	return fract(sin(p) * 43758.5453);
}

// x = distância à borda do caco, y = tom do caco.
vec2 shards(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float near = 9.0;
	float next = 9.0;
	float tone = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = hash2(cell + o);
			float d = distance(f, o + h);
			if (d < near) { next = near; near = d; tone = h.x; }
			else if (d < next) { next = d; }
		}
	}
	return vec2(next - near, tone);
}

float octagon(vec2 p) {
	p = abs(p);
	return max(max(p.x, p.y), (p.x + p.y) * 0.7071);
}

float dots(vec2 p, float size) {
	mat2 r = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866));
	return length(fract(r * p) - 0.5) - size;
}

void fragment() {
	vec2 p = vec2((UV.x - heart.x) * aspect, UV.y - heart.y);
	float edge = UV.x - 0.5 + (UV.y - 0.5) * slant;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float mist = fbm(vec2(UV.x * aspect, UV.y) * 0.55);
	float side = smoothstep(-0.10, 0.10, edge + (mist - 0.5) * 0.18);
	vec3 ink = mix(left_ink.rgb, right_ink.rgb, side);
	vec3 col = base.rgb;
	if (concept == 0) { // estilhaços de aço
		vec2 q = vec2(p.x * 0.93 - p.y * 0.37, p.x * 0.37 + p.y * 0.93) * vec2(3.1, 5.2);
		vec2 s = shards(q + mist * 0.6);
		float lit = pow(s.y, 1.7) * (1.05 - 0.75 * r);
		col += ink * lit * 0.95;
		col += mix(ink, accent.rgb, 0.65) * (1.0 - smoothstep(0.0, 0.055, s.x)) * (0.65 - 0.4 * r);
	} else if (concept == 1) { // pinceladas
		// Três passadas largas em diagonal, cada uma com o rastro das cerdas e a ponta falhada.
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			float turn = -0.62 + k * 0.30 + slant * 0.4;
			vec2 q = vec2(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn));
			q.y += 0.30 - k * 0.27;
			float bristle = ns(vec2(q.x * 0.045 + k * 0.3, q.y * 2.6));
			float width = 0.135 + 0.05 * ns(vec2(q.x * 0.5, k * 0.37)) + (bristle - 0.5) * 0.05;
			float tip = 0.62 + (bristle - 0.5) * 0.85;
			float wet = smoothstep(width, width - 0.02, abs(q.y)) * smoothstep(tip, tip - 0.07, abs(q.x));
			wet *= smoothstep(0.20, 0.36, bristle + 0.24 * (1.0 - abs(q.x)));
			vec3 tone = (i == 1) ? mix(ink, accent.rgb, 0.22) : ink;
			col = mix(col, tone * (0.45 + 0.85 * bristle), wet);
		}
		float spat = smoothstep(0.735, 0.76, ns(vec2(UV.x * aspect, UV.y) * 1.9 + 0.13)) * smoothstep(0.62, 0.5, ns(UV * 0.3));
		col = mix(col, accent.rgb, spat * 0.75);
	} else if (concept == 2) { // eclipse
		float disc = 0.30;
		float ring = r - disc;
		float rays = pow(ns(vec2(ang * 0.42, 0.11 + r * 0.05)), 2.0) * 2.1;
		float corona = exp(-max(ring, 0.0) * (6.5 - rays * 2.6));
		col += ink * corona * (0.65 + rays * 0.5) * step(0.0, ring);
		col += mix(accent.rgb, vec3(1.0), 0.35) * exp(-abs(ring) * 75.0) * 1.1;
		col += ink * (mist - 0.35) * 0.32 * step(0.0, ring);
	} else if (concept == 3) { // fumaça e brasa
		float a = fbm(vec2(UV.x * aspect * 0.45, UV.y * 0.62) + mist * 0.28);
		float b = fbm(vec2(UV.x * aspect * 0.9, UV.y * 0.9) + a * 0.4);
		col += ink * smoothstep(0.34, 0.78, a * 0.6 + b * 0.55) * 1.15;
		vec2 e = vec2(UV.x * aspect, UV.y + ns(UV * 0.3) * 0.2) * 17.0;
		vec2 h = hash2(floor(e));
		float ember = smoothstep(0.11 * h.x, 0.0, length(fract(e) - 0.2 - h * 0.6)) * step(0.80, h.y);
		col += accent.rgb * ember * 1.6;
	} else if (concept == 4) { // raios impressos
		float n = 13.0;
		float w = fract(ang / 6.28318 * n + seed);
		float ray = smoothstep(0.03, 0.06, w) * smoothstep(0.53, 0.50, w);
		col = ink * mix(0.20, 0.80, ray) * (1.0 - 0.45 * r);
		float dot_size = 0.44 * smoothstep(0.18, 1.0, r);
		col = mix(col, base.rgb, smoothstep(0.05, 0.0, dots(vec2(UV.x * aspect, UV.y) * 44.0, dot_size)) * 0.72);
		col += accent.rgb * smoothstep(0.20, 0.0, r) * 0.45;
	} else if (concept == 5) { // corte diagonal
		float band = fract((edge * 2.6 + seed) * 1.7);
		float plate = floor((edge * 2.6 + seed) * 1.7);
		float tone = fract(sin(plate * 91.7 + seed * 9.0) * 437.5);
		col = ink * (0.24 + 0.62 * tone) * (1.02 - 0.42 * UV.y);
		col *= 0.82 + 0.3 * ns(vec2(edge * 0.4, UV.y * 0.03) * 6.0);
		col += accent.rgb * smoothstep(0.018, 0.0, band) * 0.55;
		float cut = abs(edge + (ns(vec2(UV.y * 0.8, 0.2)) - 0.5) * 0.045);
		col = mix(col, mix(accent.rgb, vec3(1.0), 0.5), smoothstep(0.012, 0.005, cut));
		col += accent.rgb * exp(-cut * 26.0) * 0.45;
	} else if (concept == 6) { // mármore e ouro
		float a = fbm(vec2(UV.x * aspect, UV.y) * 0.42 + mist * 0.55);
		float vein = abs(a - 0.5);
		float fine = abs(fbm(vec2(UV.y, UV.x * aspect) * 0.8 + a * 0.5) - 0.5);
		col = mix(base.rgb, ink * 0.55, smoothstep(0.30, 0.70, a));
		col += accent.rgb * exp(-vein * 95.0) * 0.95;
		col += accent.rgb * exp(-fine * 170.0) * 0.45;
		col += accent.rgb * exp(-r * 4.2) * 0.32;
	} else if (concept == 7) { // vidro rachado
		float spokes = 11.0;
		float bend = (ns(vec2(r * 0.7, 0.3)) - 0.5) * 0.28;
		float k = (ang + bend) / 6.28318 * spokes + ns(vec2(floor((ang + 3.1416) / 6.28318 * spokes) * 0.13, 0.5)) * 0.5;
		float crack = abs(fract(k) - 0.5) * r;
		float web = abs(fract(log(r + 0.05) * 1.75 + ns(vec2(floor(k + 0.5) * 0.17, 0.8)) * 0.8) - 0.5) * r;
		float plate = fract(sin(floor(k + 0.5) * 12.9 + floor(log(r + 0.05) * 1.75) * 78.2) * 43.7);
		col += ink * (0.22 + 0.58 * plate) * (1.05 - 0.55 * r);
		vec3 light = mix(accent.rgb, vec3(1.0), 0.55);
		col += light * smoothstep(0.006, 0.001, crack) * 0.75;
		col += light * smoothstep(0.007, 0.002, web) * 0.5;
		col += light * exp(-r * 9.0) * 0.6;
	} else if (concept == 8) { // túnel do octógono
		float o = octagon(p);
		float ringed = log(o + 0.02) * 3.1 + seed;
		float line = abs(fract(ringed) - 0.5);
		float bright = 0.35 + 0.65 * fract(sin(floor(ringed) * 37.7) * 91.3);
		col += ink * (0.13 + 0.25 * mist);
		col += mix(ink, vec3(1.0), 0.28) * smoothstep(0.055, 0.02, line) * bright;
		col += ink * exp(-line * 9.0) * 0.55 * bright;
		col += accent.rgb * exp(-o * 6.0) * 0.45;
	} else { // fogo
		float x = UV.x * aspect;
		float flow = fbm(vec2(x * 0.75, UV.y * 0.34) + vec2(mist * 0.24, 0.0));
		float heat = smoothstep(0.18, 0.95, flow * 0.85 + UV.y * 0.55 - 0.12);
		col += ink * heat * 1.25;
		col += accent.rgb * smoothstep(0.58, 0.98, heat) * 0.62;
		col += ink * 0.14;
	}
	// Grão de impressão e vinheta: seguram a leitura dos nomes em qualquer conceito.
	col *= 0.90 + 0.20 * ns(vec2(UV.x * aspect, UV.y) * 5.3);
	col *= 1.0 - 0.42 * smoothstep(0.35, 1.05, length((UV - vec2(0.5, 0.42)) * vec2(1.15, 1.0)));
	COLOR = vec4(col, 1.0);
}
