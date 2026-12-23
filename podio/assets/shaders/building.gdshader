shader_type spatial;
// Prédios ao longe: janelas em grade a partir da posição, com vidro que reflete o céu.
varying vec3 wp;
varying vec3 wn;
float h1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec3 c = COLOR.rgb * COLOR.rgb;
	float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
	vec2 g = vec2(u / 2.6, wp.y / 3.4);
	vec2 f = abs(fract(g) - 0.5);
	float aa = clamp(fwidth(g.x) * 1.5, 0.02, 0.5);
	float win = (1.0 - smoothstep(0.36 - aa, 0.36 + aa, f.x)) * (1.0 - smoothstep(0.30 - aa, 0.30 + aa, f.y));
	win *= step(abs(wn.y), 0.5);
	win = mix(win, 0.45 * step(abs(wn.y), 0.5), smoothstep(0.4, 1.2, fwidth(g.x)));
	vec3 glass = mix(vec3(0.07, 0.10, 0.14), vec3(0.20, 0.27, 0.34), h1(floor(g)));
	ALBEDO = mix(c, glass, win);
	ROUGHNESS = mix(0.85, 0.15, win);
	METALLIC = 0.0;
	SPECULAR = mix(0.3, 0.7, win);
}
