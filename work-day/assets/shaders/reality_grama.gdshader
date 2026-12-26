shader_type spatial;
// Gramado: variação larga, faixas de corte, fios finos perto da câmera e contato com os móveis.
uniform sampler2D contato : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec2 vao = vec2(0.0);
uniform vec3 a : source_color = vec3(0.25, 0.37, 0.15);
uniform vec3 b : source_color = vec3(0.43, 0.50, 0.25);
uniform float faixas = 1.0;
varying vec3 w;
float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	w = VERTEX;
}
#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	vec2 p = w.xz;
	float fw = max(fwidth(p.x), fwidth(p.y));
	float grande = n(p * 0.11) * 0.6 + n(p * 0.37 + 5.0) * 0.4;
	float medio = n(p * 2.3) * 0.5 + n(p * 5.1) * 0.5;
	float fino = mix(n(p * vec2(95.0, 60.0)) * 0.6 + n(p * vec2(48.0, 120.0) + 9.0) * 0.4, 0.5, smoothstep(0.004, 0.02, fw));
	vec3 c = mix(a, b, clamp(grande * 0.55 + medio * 0.35, 0.0, 1.0));
	c *= 0.55 + 0.9 * fino;
	c *= 1.0 + 0.07 * faixas * (smoothstep(0.45, 0.55, abs(fract(p.x / 2.4) - 0.5) * 2.0) - 0.5) * 2.0;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	if (vao.x > 0.0) {
		AO = texture(contato, p / vao).r;
		AO_LIGHT_AFFECT = 0.8;
	}
	LUZ_DA_CASA
}
