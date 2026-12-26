shader_type spatial;
// Vidro canelado e jateado do box: opaco à leitura, com reflexo e respingos.
render_mode cull_disabled;
varying vec3 p;
varying vec3 nn;
uniform vec3 tom : source_color = vec3(0.66, 0.84, 0.84);
void vertex() {
	p = VERTEX;
	nn = NORMAL;
}
#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	float u = abs(nn.x) > 0.5 ? p.z : p.x;
	float fade = 1.0 - smoothstep(0.004, 0.02, fwidth(u));
	float c = cos(u * 150.0) * fade;
	vec3 t = abs(nn.x) > 0.5 ? vec3(0, 0, 1) : vec3(1, 0, 0);
	if (abs(nn.y) < 0.5) {
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(t * c * 0.35, 0.0)).xyz);
	}
	ALBEDO = tom * (0.86 + 0.07 * c) * mix(0.82, 1.05, smoothstep(0.0, 2.0, p.y));
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	EMISSION = tom * 0.03;
	LUZ_DA_CASA
}
