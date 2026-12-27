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
	// No caminho móvel/compatível as sondas podem estar desativadas.
	// Reflexo difuso de estúdio em coordenadas do mundo, com bisel
	// e incidência rasante. O espelho planar continua sem essa parcela.
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float incidence = 1.0 - abs(dot(VIEW, NORMAL));
	float strip = abs(dot(ray, vec3(0.43, 0.89, 0.16)) - 0.48);
	vec3 ambient = mix(vec3(0.078,0.061,0.054),vec3(0.081,0.149,0.166),
		smoothstep(-0.4,0.44,ray.y));
	ambient += vec3(0.096,0.089,0.077) * (1.0 - smoothstep(0.006,0.093,strip));
	ambient += 0.16 * incidence * incidence;
	EMISSION = mix(ambient,img*tom,ativo) * mix(1.25,0.93,bis);
}
