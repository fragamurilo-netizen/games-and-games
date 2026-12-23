shader_type spatial;
render_mode cull_disabled;
// Morros ao longe: mata, capim e pedra escolhidos pela inclinação e por ruído, com copa de árvore fingida e névoa por distância.
uniform vec3 mata : source_color = vec3(0.2, 0.33, 0.16);
uniform vec3 capim : source_color = vec3(0.45, 0.5, 0.25);
uniform vec3 pedra : source_color = vec3(0.45, 0.42, 0.38);
uniform vec3 longe : source_color = vec3(0.62, 0.74, 0.88);
uniform float dist = 1600.0;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
float h(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) * 1.7); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.3); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return 0.5 * n(p) + 0.27 * n(p * 2.1 + 3.0) + 0.14 * n(p * 4.3 + 9.0) + 0.09 * n(p * 8.9 + 1.0); }
void fragment() {
	vec2 p = wp.xz + vec2(wp.y * 0.7, wp.y * 0.4);
	float cover = smoothstep(0.34, 0.50, fb(p * 0.011));
	float copa = n(p * 0.16) * 0.6 + n(p * 0.37) * 0.4;
	vec3 m = mata * (0.55 + 0.85 * copa) * mix(vec3(0.86, 0.95, 0.9), vec3(1.15, 1.05, 0.85), fb(p * 0.02 + 4.0));
	vec3 g = capim * (0.8 + 0.4 * fb(p * 0.07));
	vec3 c = mix(g, m, cover);
	float rk = smoothstep(0.74, 0.52, wn.y + (fb(p * 0.03) - 0.5) * 0.35);
	c = mix(c, pedra * (0.6 + 0.7 * fb(vec2(p.x * 0.08, wp.y * 0.22))), rk);
	float bump = (copa - 0.5) * cover * (1.0 - rk);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(dFdx(bump), 0.0, dFdy(bump), 0.0)).xyz * 1.2);
	float d = length(wp - CAMERA_POSITION_WORLD);
	float a = 1.0 - exp(-d / dist);
	ALBEDO = mix(c, vec3(0.0), a);
	EMISSION = longe * a * 0.92;
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
