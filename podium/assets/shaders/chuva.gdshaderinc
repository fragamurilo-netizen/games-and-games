// Gota caindo em água parada: anéis que abrem e somem. Serve à água aberta, à piscina e às poças dos pisos.
vec3 chuva_a3(vec2 p) { return fract(sin(vec3(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)))) * 43758.5453); }

/// Inclinação da superfície (x, z) por anéis de gota. `quanto` 0 a 1; `esc` gotas por metro em cada camada.
vec2 chuva_aneis(vec2 p, float t, float quanto, float esc) {
	vec2 r = vec2(0.0);
	for (int k = 0; k < 3; k++) {
		vec2 g = p * esc * (1.0 + float(k) * 0.31) + float(k) * 5.7, c = floor(g), f = fract(g) - 0.5;
		float tt = t * (1.5 + 0.25 * float(k)) + chuva_a3(c + float(k) * 17.0).x * 9.0, a = fract(tt);
		vec3 q = chuva_a3(c + floor(tt) * 3.7 + 40.0 + float(k) * 9.0);
		if (q.z > quanto) continue;
		vec2 d = f - (q.xy - 0.5) * 0.5; float l = length(d), raio = a * 0.42;
		r += d / max(l, 1e-3) * sin((l - raio) * 62.0) * smoothstep(0.11, 0.0, abs(l - raio)) * (1.0 - a) * (1.0 - a);
	}
	return r;
}
