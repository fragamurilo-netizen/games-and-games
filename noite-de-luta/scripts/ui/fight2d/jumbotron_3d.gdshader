shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"
// Telão de LED com o próprio sinal da transmissão. De longe a imagem é lisa; de perto aparecem os diodos.
uniform sampler2D feed : filter_linear, repeat_disable;
uniform vec2 cells = vec2(208., 117.);
uniform float gain = .80;
uniform vec4 tint : source_color, color_conversion_disabled = vec4(.05, .06, .10, 1.);

void fragment() {
	vec3 c = texture(feed, UV).rgb;
	// O painel nunca apaga de todo: o preto do LED reflete a casa.
	c = c * 1.55 + mix(vec3(.010, .011, .014), tint.rgb * .06, .35);
	vec2 q = UV * cells;
	vec2 g = abs(fract(q) - .5);
	float away = smoothstep(.25, .9, length(fwidth(q)));
	c *= mix((1. - smoothstep(.30, .50, max(g.x, g.y))) * 1.35, .92, away);
	// Emenda dos módulos e queda de brilho quando visto de lado.
	vec2 m = abs(fract(UV * vec2(8., 5.)) - .5);
	c *= 1. - .10 * smoothstep(.485, .5, max(m.x, m.y)) * (1. - away);
	c *= .62 + .38 * smoothstep(.1, .7, abs(dot(normalize(NORMAL), normalize(VIEW))));
	ALBEDO = c * gain;
	COR_SAIDA
}
