shader_type spatial;
// Sobrancelha e cílios (cartões do MakeHuman, CC0): fios finos demais para o recorte duro, então aqui a borda é transparente.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cheia = 1.55;           // quanto a sobrancelha é fechada
#include "rosto.gdshaderinc"

void vertex() {
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// sobrancelha é mais escura e menos viva que o cabelo
	c = mix(vec3(l), c, 0.65) * min(1.0, 0.13 / max(l, 0.001));
	ALBEDO = max(c, vec3(0.011, 0.009, 0.008)) * mix(0.8, 1.2, t.r);
	// O tom segue os pelos da textura. A borda rareia sem virar
	// uma faixa sólida sobre a pálpebra ou a sobrancelha.
	float fibre = mix(0.86, 1.07, smoothstep(0.12, 0.78, t.a));
	ALPHA = 0.97 * (1.0 - exp(-t.a * cheia * fibre * 2.4));
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
