shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Estrutura da arena em volta da lona. Na entrada abre o vão do corredor por baixo da arquibancada.
uniform vec4 tint = vec4(1.);
uniform float gap = 0.;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	if (gap > 0. && at.x < -17. && abs(at.z) < gap) discard;
	ALBEDO = COLOR.rgb * tint.rgb;
}
