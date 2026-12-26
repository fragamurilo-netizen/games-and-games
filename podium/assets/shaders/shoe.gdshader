shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col : source_color = vec3(1.0);
uniform vec3 col2 : source_color = vec3(1.0);
#include "athlete_light.gdshaderinc"
varying float hy;
void vertex() { hy = CUSTOM0.x; }
void fragment() {
	vec4 t = texture(tex, UV);
	float ao = mix(0.45, 1.0, t.g);
	float light = smoothstep(0.5, 0.75, t.b);
	vec3 c = mix(col, col2, light * 0.7) * ao;
	// Sola de borracha, entressola de espuma e cabedal de malha.
	float aa = max(fwidth(hy), 0.0006);
	float top = smoothstep(0.017 - aa, 0.018 + aa, hy);
	float sole = 1.0 - smoothstep(0.005 - aa, 0.005 + aa, hy);
	float welt = (1.0 - smoothstep(0.0004, aa + 0.0010, abs(hy - 0.014))) * min(1.0, 0.002 / aa);
	c = mix(col2 * 0.91 + vec3(0.024), c, top);
	c = mix(c, col2 * 0.25 + vec3(0.018), sole * 0.84);
	c *= 1.0 - 0.38 * welt;
	vec2 uv = UV * 120.0;
	float weave = cos(uv.x * 6.28) * cos(uv.y * 6.28) * (1.0 - smoothstep(0.12, 0.48, length(fwidth(uv))));
	c *= 1.0 - 0.16 * weave * top;
	ALBEDO = c;
	if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.5; }
	ROUGHNESS = mix(0.74, 0.51 + 0.10 * weave, top);
	SPECULAR = 0.4;
}
