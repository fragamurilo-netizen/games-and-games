shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Facho dos refletores do ginásio: some para baixo e nas bordas.
uniform float power = 0.05;
void fragment() {
	float edge = pow(max(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0001), 2.2);
	ALBEDO = vec3(1.0, 0.97, 0.90) * power * edge * pow(max(1.0 - UV.x, 0.0), 1.6);
}
