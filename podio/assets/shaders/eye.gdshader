shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 iris_col : source_color = vec3(0.25, 0.14, 0.08);
float ramp(float x) { return mix(smoothstep(-0.18, 0.75, x), smoothstep(0.02, 0.22, x), 0.42); }
#include "athlete_light.gdshaderinc"
void fragment() {
	float r = length(UV2);
	vec3 c = mix(vec3(0.82, 0.8, 0.77), vec3(0.62, 0.45, 0.42), smoothstep(0.7, 1.4, r));
	c = mix(c, iris_col * mix(1.5, 0.7, smoothstep(0.2, 0.5, r)), 1.0 - smoothstep(0.48, 0.54, r));
	c = mix(c, vec3(0.02), 1.0 - smoothstep(0.17, 0.22, r));
	if (UV2.x > 9.0) { c = COLOR.rgb; } // dentes e língua
	c *= 1.0 - 0.35 * smoothstep(0.1, 0.7, UV2.y) * step(UV2.x, 9.0);
	ALBEDO = c;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
	BACKLIGHT = vec3(0.0);
}
