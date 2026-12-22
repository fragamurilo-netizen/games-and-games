shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Painel de LED: conteúdo desenhado uma vez (nome, retrato e país) ou listras que correm na batida.
uniform sampler2D show : source_color, filter_linear_mipmap, repeat_disable;
uniform float has_show = 0.;
uniform vec4 tint : source_color = vec4(1.);
uniform vec2 cells = vec2(160., 90.);
uniform vec2 pulse; // relógio, batida
uniform float gain = 1.;
uniform float base = .10; // brilho do fundo sem conteúdo

void fragment() {
	float slope = UV.x * cells.x / cells.y - UV.y * .8;
	float band = smoothstep(.30, .34, fract(slope * .8 - pulse.x * .35)) * smoothstep(.74, .70, fract(slope * .8 - pulse.x * .35));
	vec3 c = tint.rgb * (base + .10 * (1. - UV.y) + .20 * band) * (1. + .9 * pulse.y);
	if (has_show > .5) {
		vec4 s = texture(show, UV);
		c = mix(c, s.rgb, s.a);
	}
	vec2 g = abs(fract(UV * cells) - .5);
	float away = clamp(length(fwidth(UV * cells)) * 1.4, 0., 1.);
	c *= mix(smoothstep(.5, .30, max(g.x, g.y)) * 1.25, .8, away);
	ALBEDO = c * gain;
}
