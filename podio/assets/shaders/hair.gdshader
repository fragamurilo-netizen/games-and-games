shader_type spatial;
// Cabelo, sobrancelha e cílios em cartões (MakeHuman, CC0).
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.45;
#include "athlete_light.gdshaderinc"
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = tint * mix(1.0, t.r / 0.351, 0.6);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float strand = fract(sin(floor(UV.x * 700.0) * 12.9898) * 43758.5);
	ALBEDO *= 0.72 + 0.5 * strand;
	ROUGHNESS = 0.62;
	SPECULAR = 0.28;
	AO = mix(0.55, 1.0, t.a);
	AO_LIGHT_AFFECT = 0.4;
}
