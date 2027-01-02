shader_type spatial;
render_mode cull_back, depth_draw_never;
#include "cor_saida.gdshaderinc"
// Gota de sangue no ar. A malha é uma esfera esticada pelo rastro de um quadro. Longe, a gota menor que
// um pixel mantém um pixel de largura e perde opacidade: não pisca nem precisa ser maior do que é.
varying float cover;

void vertex() {
	vec3 view = (MODELVIEW_MATRIX * vec4(0., 0., 0., 1.)).xyz;
	float width = max(length(MODEL_MATRIX[0].xyz), .0001);
	float pixel = 2. * abs(view.z) / (LENTE * VIEWPORT_SIZE.y);
	float grow = max(1., 1.35 * pixel / width);
	VERTEX.xz *= grow;
	cover = COLOR.a / grow;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0., 1.);
	// No meio a gota é espessa e escura; na borda a luz atravessa.
	float thick = facing * facing;
	// No celular a luz com sombra é somada em sRGB e a gota escura sumia em preto sobre a pele.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ink = COLOR.rgb * 1.32;
	EMISSION = ink * vec3(.34, .10, .10) * (1. - .5 * thick);
#else
	vec3 ink = COLOR.rgb * .78;
	EMISSION = ink * vec3(.10, .03, .03) * (1. - thick);
#endif
	ALBEDO = ink * mix(1.05, .66, thick);
	ROUGHNESS = .14;
	SPECULAR = .5;
	ALPHA = clamp(cover * mix(.55, 1., smoothstep(.05, .45, facing)), 0., 1.);
	COR_SAIDA_LUZ
}
