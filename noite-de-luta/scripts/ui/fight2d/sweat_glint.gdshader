shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;
#include "cor_saida.gdshaderinc"

// Oclusão pela luva e pelo corpo com o teste de profundidade normal.
// Um lote por arena, independente do número de contatos no quadro.
void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.,0.,0.,1.)).xyz;
	VERTEX = center + vec3(VERTEX.xy * length(MODEL_MATRIX[0].xyz),0.);
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float r = dot(p,p);
	float core = 1. - smoothstep(.01,.30,r);
	float halo = 1. - smoothstep(0.,1.,r);
	ALBEDO = vec3(.78,.91,1.);
	ALPHA = COLOR.a * (.79 * core + .21 * halo);
	COR_SAIDA
}
