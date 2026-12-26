// Coeficiente de contato com areia por atleta. A deposição acompanha o
// molde e as manchas permanecem no lugar durante as dobras do tecido.
uniform float sand_amount = 0.0;

float sand_hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float deposit(vec2 p) {
	vec2 k = floor(p);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(sand_hash(k), sand_hash(k + vec2(1.0,0.0)), w.x),
		mix(sand_hash(k + vec2(0.0,1.0)), sand_hash(k + 1.0), w.x), w.y);
}

float grit(inout vec3 c, inout float ridge, vec2 m, float zone, float wetness, float pixel) {
	float fill = min(1.0, sand_amount * zone * (1.0 + 0.19 * wetness));
	float patchy = 0.58 * deposit(m * vec2(29.0, 38.0)) + 0.42 * deposit(m * 132.0);
	// Nas dobras úmidas, os aglomerados persistem. O tecido liso
	// perde primeiro os grãos isolados, sem deslizar a máscara na roupa.
	float caught = smoothstep(0.48, 0.81, patchy) * (0.08 + wetness * 0.24);
	float cluster = smoothstep(0.66, 1.20, patchy + fill * 0.50 + caught * 0.35) * min(1.0,fill * (1.0 + caught));
	float fine = 1.0 - smoothstep(0.00055, 0.0023, pixel);
	float grain = 0.0;
	float tint = 0.0;
	if (fine > 0.0) {
		vec2 q = m * 815.0;
		vec2 k = floor(q);
		float pick = sand_hash(k + 13.32);
		vec2 center = 0.28 + 0.44 * vec2(sand_hash(k), sand_hash(k + 3.4));
		vec2 d = fract(q) - center;
		grain = (1.0 - smoothstep(0.015, 0.147, dot(d,d))) * smoothstep(0.0, 0.16, fill * 0.74 + cluster * 0.60 - pick);
		tint = fine * (sand_hash(k + 7.81) - 0.5);
	}
	float coat = min(0.96, 0.74 * cluster + mix(fill * 0.18, 0.92 * grain, fine));
	vec3 sand = mix(vec3(0.604,0.448,0.248),vec3(0.275,0.171,0.078),wetness);
	c = mix(c, sand * (0.79 + 0.39 * patchy + 0.56 * tint), coat);
	ridge += 0.00040 * grain * fine + 0.00030 * cluster;
	return coat;
}
