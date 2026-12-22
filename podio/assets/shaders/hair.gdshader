shader_type spatial;
// Cabelo, sobrancelha e cílios em cartões (MakeHuman, CC0), com a mesma luz estilizada.
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.45;
float ramp(float x) { return mix(smoothstep(-0.18, 0.75, x), smoothstep(0.02, 0.22, x), 0.42); }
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
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	AO = mix(0.6, 1.0, t.a);
	BACKLIGHT = vec3(0.0);
}
