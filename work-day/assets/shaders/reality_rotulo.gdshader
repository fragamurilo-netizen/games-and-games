shader_type spatial;
// Rótulo de papel couchê dos produtos (folha gerada por tools/reality/rotulos.py), com a luz da casa.
render_mode diffuse_burley;
uniform sampler2D folha : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 p;
varying vec3 nn;

void vertex() {
	p = VERTEX;
	nn = NORMAL;
}
#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	ALBEDO = texture(folha, UV).rgb * COLOR.rgb * 0.86;
	ROUGHNESS = 0.42;
	SPECULAR = 0.4;
	LUZ_DA_CASA
}
