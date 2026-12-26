shader_type spatial;
// Fumaça de panela queimada: sobe, cresce, embola no teto e some. Pega a luz da sala.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D fundo : hint_depth_texture, filter_nearest;
varying float vida;
varying float semente;
float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
#include "res://assets/shaders/reality_luz.gdshaderinc"

void vertex() {
	vida = INSTANCE_CUSTOM.y;
	semente = INSTANCE_CUSTOM.x;
	float giro = semente * 0.6 + TIME * 0.05;
	mat4 b = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float t = length(MODEL_MATRIX[0].xyz);
	vec2 v = mat2(vec2(cos(giro), sin(giro)), vec2(-sin(giro), cos(giro))) * VERTEX.xy * t;
	VERTEX = vec3(v, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * b;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.2 + semente * 9.0 + vec2(TIME * 0.03, -TIME * 0.08);
	float n = ruido(p) * 0.5 + ruido(p * 2.2 + 3.0) * 0.3 + ruido(p * 4.7) * 0.2;
	float r = smoothstep(0.5, 0.05, length(UV - 0.5));
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(fundo, SCREEN_UV, 0.0).r, 1.0);
	float macio = clamp((-v.z / v.w + VERTEX.z) / 0.5, 0.0, 1.0);
	ALBEDO = vec3(0.62, 0.61, 0.60) * (0.75 + 0.4 * n);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.6 + vec3((UV - 0.5) * vec2(1.6, -1.6), 0.6));
	ALPHA = r * smoothstep(0.25, 0.75, n + r * 0.25) * smoothstep(0.0, 0.08, vida) * (1.0 - smoothstep(0.55, 1.0, vida)) * macio * 0.42 * smoothstep(0.25, 1.2, -VERTEX.z);
	LUZ_DA_CASA
}
