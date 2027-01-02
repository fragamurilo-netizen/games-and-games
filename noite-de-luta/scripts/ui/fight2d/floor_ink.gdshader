shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix;
#include "cor_saida.gdshaderinc"
// Tinta impressa na lona (PC). Recebe a luz como o pano, sem o brilho de um adesivo: com o material comum as caixas de luz
// do ginásio lavavam os patrocinadores até sumirem. O arrasto de pé leva a tinta embora aos poucos.
uniform vec4 tint : source_color, color_conversion_disabled = vec4(.1, .12, .16, .9);
uniform sampler2D art : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_art = false;
uniform sampler2D marks : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 marks_at = vec2(1., 0.);
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	vec4 ink = tint;
	if (has_art) ink *= texture(art, UV);
	vec3 used = texture(marks, (mat2(vec2(marks_at.x, marks_at.y), vec2(-marks_at.y, marks_at.x)) * ground) / 40. + .5).rgb;
	ALBEDO = ink.rgb * (.74 + .12 * used.b);
	// O PC mistura em luz linear: a mesma transparência do celular deixava o azul-marinho virar azul-claro.
	ALPHA = 1. - pow(1. - clamp(ink.a * (1. - .30 * used.r - .10 * used.g), 0., 1.), 2.2);
	ROUGHNESS = .88;
	SPECULAR = .02;
	COR_SAIDA
}
