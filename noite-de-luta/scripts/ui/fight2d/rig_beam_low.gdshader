shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"
// Facho das cabeças móveis no nível Equilibrado: some na borda do cone e antes do fim, sem ler a profundidade.
varying flat vec4 ink;

void vertex() {
	ink = INSTANCE_CUSTOM;
	if (ink.a < .002) VERTEX = vec3(0.);
}

void fragment() {
	float angle = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = smoothstep(.02,.86,angle) * (.38 + .62 * angle);
	float fall = (1. - smoothstep(.10,.92,UV.y)) / (1. + 5. * UV.y);
	ALBEDO = ink.rgb * ink.a * .42 * edge * fall;
	COR_SAIDA
}
