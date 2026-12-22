shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "toon.gdshaderinc"
// Linhas pintadas no chão: empurradas um tico para a câmera para não brigar com o piso.
uniform vec3 col : source_color = vec3(1.0);
uniform float wear = 0.12;
varying vec3 wp;
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v.xyz *= 0.9985;
	POSITION = PROJECTION_MATRIX * v;
}
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	ALBEDO = col * (1.0 - wear * h(floor(wp.xz * 60.0)));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
