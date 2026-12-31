shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"
// Facho de refletor na névoa: some na borda do cone e perto da lona, sem aresta visível.
uniform vec4 tint : source_color, color_conversion_disabled = vec4(1., .95, .85, 1.);
uniform float power = .05;

void fragment() {
	float angle = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = smoothstep(.02,.86,angle) * (.38 + .62 * angle);
	float fall = (1. - smoothstep(.03,.73,UV.y)) / (1. + 6. * UV.y);
	ALBEDO = tint.rgb * power * edge * fall;
	COR_SAIDA
}
