shader_type spatial;
render_mode cull_disabled;
#include "toon.gdshaderinc"
// Objetos com cor no vértice. COLOR.a: brilho (1 fosco, 0 polido). UV.x > 0: emissão.
uniform vec4 tint : source_color = vec4(1.0);
uniform float gloss = 0.0;
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * tint.rgb;
	ROUGHNESS = clamp(COLOR.a - gloss, 0.12, 1.0);
	SPECULAR = 0.45;
	EMISSION = ALBEDO * UV.x;
}
