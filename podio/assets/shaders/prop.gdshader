shader_type spatial;
render_mode cull_disabled;
#include "toon.gdshaderinc"
// Objetos com cor no vértice. COLOR.a: brilho (1 fosco, 0 polido). UV.x > 0: emissão.
uniform vec4 tint : source_color = vec4(1.0);
uniform float gloss = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * tint.rgb;
	ROUGHNESS = clamp(COLOR.a - gloss, 0.12, 1.0);
	SPECULAR = 0.45;
	// desgaste leve em superfícies foscas (concreto, paredes)
	float mt = smoothstep(0.74, 0.9, COLOR.a);
	ALBEDO *= 1.0 - 0.22 * mt * n3(wp * 1.7) * n3(wp * 0.4 + 9.0) * 2.0;
	ROUGHNESS = clamp(ROUGHNESS + (n3(wp * 6.0) - 0.5) * 0.12, 0.1, 1.0);
	EMISSION = ALBEDO * UV.x;
}
