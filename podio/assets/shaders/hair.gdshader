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
	// fios: cada um pega a luz num ângulo um pouco diferente
	float id = floor(UV.x * 620.0);
	float strand = fract(sin(id * 12.9898) * 43758.5);
	float lock_ = fract(sin(floor(UV.x * 90.0) * 78.233) * 43758.5);
	float far = clamp(1.0 - fwidth(UV.x) * 400.0, 0.0, 1.0);
	ALBEDO = max(ALBEDO, vec3(0.010, 0.008, 0.007)) * mix(1.0, 0.70 + 0.55 * strand, far) * (0.88 + 0.24 * lock_);
	vec3 side = normalize(dFdx(VERTEX) * dFdy(UV.y) - dFdy(VERTEX) * dFdx(UV.y) + vec3(1e-6));
	NORMAL = normalize(NORMAL + side * ((strand - 0.5) * 0.30 * far + (lock_ - 0.5) * 0.25));
	ROUGHNESS = 0.46;
	SPECULAR = 0.42;
	BACKLIGHT = ALBEDO * 0.35;
	AO = mix(0.55, 1.0, t.a);
	AO_LIGHT_AFFECT = 0.4;
}
