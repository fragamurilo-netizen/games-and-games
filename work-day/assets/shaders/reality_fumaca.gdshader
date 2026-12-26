shader_type spatial;
// Névoa baixa da festa: cartões virados para a câmera com ruído que anda devagar.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec3 cor : source_color = vec3(0.8);
instance uniform float forca = 0.0;
instance uniform float semente = 0.0;
uniform sampler2D fundo : hint_depth_texture, filter_nearest;
float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 3.0 + semente * 17.0 + vec2(TIME * 0.05, TIME * 0.02);
	float n = n2(p) * 0.55 + n2(p * 2.1 + 4.0) * 0.3 + n2(p * 4.3) * 0.15;
	float r = smoothstep(0.5, 0.08, length(UV - 0.5));
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(fundo, SCREEN_UV, 0.0).r, 1.0);
	float macio = clamp((-v.z / v.w + VERTEX.z) / 0.9, 0.0, 1.0);
	ALBEDO = cor;
	ALPHA = clamp(r * smoothstep(0.32, 0.8, n) * forca * macio * smoothstep(0.8, 3.0, -VERTEX.z), 0.0, 0.8);
}
