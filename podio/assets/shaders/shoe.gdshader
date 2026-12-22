shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col : source_color = vec3(1.0);
uniform vec3 col2 : source_color = vec3(1.0);
float ramp(float x) { return mix(smoothstep(-0.18, 0.75, x), smoothstep(0.02, 0.22, x), 0.42); }
#include "athlete_light.gdshaderinc"
varying float hy;
void vertex() { hy = CUSTOM0.x; }
void fragment() {
	vec4 t = texture(tex, UV);
	float ao = mix(0.45, 1.0, t.g);
	float light = smoothstep(0.5, 0.75, t.b);
	vec3 c = mix(col, col2, light * 0.7) * ao;
	c = mix(col2 * 0.95, c, smoothstep(0.016, 0.019, hy));
	ALBEDO = c;
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.5; }
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	BACKLIGHT = vec3(0.0);
}
