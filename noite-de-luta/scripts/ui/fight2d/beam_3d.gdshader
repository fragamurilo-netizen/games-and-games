shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Facho de refletor na névoa: some na borda do cone e perto da lona, sem aresta visível.
uniform vec4 tint : source_color = vec4(1., .95, .85, 1.);
uniform float power = .05;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float fall = pow(clamp(1. - UV.y * 2., 0., 1.), 1.4);
	ALBEDO = tint.rgb * power * edge * fall;
}
