shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float amp = 0.14;           // quanto o pano tremula
#include "toon.gdshaderinc"
void vertex() {
	float k = UV.x;
	VERTEX.z += sin(TIME * 5.0 + k * 7.0 + MODEL_MATRIX[3].x) * amp * k;
	VERTEX.y += sin(TIME * 3.0 + k * 5.0) * 0.05 * k;
	NORMAL = normalize(vec3(-cos(TIME * 5.0 + k * 7.0 + MODEL_MATRIX[3].x) * 0.5, 0.0, 1.0));
}
void fragment() { ALBEDO = texture(tex, UV).rgb; ROUGHNESS = 0.9; if (!FRONT_FACING) { NORMAL = -NORMAL; } }
