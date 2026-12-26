shader_type spatial;
// Copo, garrafa e pote de vidro. Cor do vértice em sRGB; COLOR.a = quanto o vidro tapa o que está atrás
// (0,08 = copo limpo, 0,8 = garrafa escura). A beirada fica mais densa e brilha.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * mix(0.75, 1.0, f);
	ALPHA = clamp(COLOR.a + (1.0 - COLOR.a) * f * 0.75, 0.0, 1.0);
	ROUGHNESS = 0.05;
	SPECULAR = 0.75;
	LUZ_DA_CASA
}
