shader_type spatial;
// Espelho. Com `ativo` usa a imagem do SubViewport planar; sem ela, reflete sonda e céu.
render_mode cull_back;
#include "reality_corte.gdshaderinc"
uniform sampler2D imagem : filter_linear, repeat_disable;
uniform float ativo = 0.0;
uniform vec3 tom : source_color = vec3(0.94, 0.97, 0.96);

void vertex() {
	CORTE_VERTEX
}

void fragment() {
	if (cortado()) {
		discard;
	}
	vec3 img = texture(imagem, UV).rgb;
	vec2 b = min(UV, 1.0 - UV);
	float bis = smoothstep(0.0, 0.012, min(b.x, b.y));
	ALBEDO = mix(tom * 0.80, vec3(0.0), ativo);
	METALLIC = 1.0 - ativo;
	ROUGHNESS = 0.03;
	SPECULAR = 0.2;
	EMISSION = img * tom * ativo * mix(1.25, 0.93, bis);
}
