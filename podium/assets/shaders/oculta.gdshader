shader_type spatial;
render_mode unshaded, shadows_disabled, ambient_light_disabled;

// Superfície que some do corpo sem refazer a malha, como o tênis e o cabelo
// do triatleta durante a natação. Os vértices recolhem para um ponto só.
void vertex() {
	VERTEX = vec3(0.0);
}

void fragment() {
	discard;
}
