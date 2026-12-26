shader_type spatial;
// Feixe de luz (cone ou laser): soma luz, some nas beiradas e perto da câmera.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform vec3 cor : source_color = vec3(1.0);
instance uniform float forca = 1.0;
uniform float laser = 0.0;
void fragment() {
	float borda = laser > 0.5 ? 1.0 : pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float ao_longo = laser > 0.5 ? 1.0 - UV.y * 0.6 : pow(1.0 - UV.y, 1.5);
	float fumaca = 0.8 + 0.2 * sin(UV.y * 19.0 - TIME * 1.3 + UV.x * 6.0);
	ALBEDO = cor * forca * borda * ao_longo * fumaca * smoothstep(0.3, 1.8, -VERTEX.z);
}
