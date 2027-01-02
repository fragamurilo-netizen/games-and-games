shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, diffuse_burley;
#include "cor_saida.gdshaderinc"
// Tinta impressa na lona. Recebe a luz como o pano, sem o brilho de um adesivo, e o arrasto de pé leva um pouco dela
// embora. A cor chega pronta: nos vértices (`CanvasArt`, tudo num desenho só) ou na arte da liga com a tinta `tint`.
uniform vec4 tint : source_color, color_conversion_disabled = vec4(1.);
uniform sampler2D art : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_art = false;
uniform sampler2D marks : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 marks_at = vec2(1., 0.);
uniform float ap = 18.;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	vec4 ink = COLOR * tint;
	if (has_art) {
		ink = texture(art, UV);
		// A mesma conta de `CanvasArt.paint`, para a arte sair na tela com a cor do arquivo.
		ink.rgb = (.62 * pow(ink.rgb, vec3(1.7)) + .35 * pow(ink.rgb, vec3(16.))) * tint.rgb;
		ink.a *= tint.a;
	}
	// O arrasto que escurece o pano leva um pouco da tinta embora.
	float gone = clamp(1. - texture(marks, (mat2(vec2(marks_at.x, marks_at.y), vec2(-marks_at.y, marks_at.x)) * ground) / 33. + .5).g * 1.06, 0., 1.);
	ALBEDO = ink.rgb * (1. - .25 * gone) * mix(1.02, .86, smoothstep(.34, .95, length(ground) / ap));
	float worn = clamp(ink.a * (.985 - .95 * gone), 0., 1.);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// O PC mistura em luz linear: a mesma transparência do celular deixava o azul-marinho virar azul-claro.
	worn = 1. - pow(1. - worn, 2.2);
#endif
	ALPHA = worn;
	// O mesmo brilho rasante do pano: sem ele a tinta escura virava um buraco preto na lona.
	ROUGHNESS = .80;
	SPECULAR = .36;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	SPECULAR *= .42;
	// Os refletores do PC somados passavam do branco: o símbolo do centro acendia como uma placa de luz.
	ALBEDO *= mix(.80, .62, smoothstep(.50, .90, min(ALBEDO.r, min(ALBEDO.g, ALBEDO.b))));
#endif
	COR_SAIDA
}
