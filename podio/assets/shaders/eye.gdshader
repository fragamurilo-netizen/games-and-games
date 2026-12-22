shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 iris_col : source_color = vec3(0.25, 0.14, 0.08);
#include "athlete_light.gdshaderinc"
void fragment() {
	float r = length(UV2);
	vec3 c = mix(vec3(0.60, 0.57, 0.54), vec3(0.45, 0.30, 0.27), smoothstep(0.7, 1.4, r));
	c = mix(c, iris_col * mix(1.5, 0.7, smoothstep(0.2, 0.5, r)), 1.0 - smoothstep(0.48, 0.54, r));
	c = mix(c, vec3(0.02), 1.0 - smoothstep(0.17, 0.22, r));
	if (UV2.x > 9.0) { c = COLOR.rgb; } // dentes e língua
	c *= 1.0 - 0.55 * smoothstep(0.0, 0.6, UV2.y) * step(UV2.x, 9.0);
	ALBEDO = c;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
}
