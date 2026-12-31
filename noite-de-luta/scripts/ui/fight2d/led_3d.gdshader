shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"
// Um painel de entrada pode ter uma imagem. Os anéis da galeria são duas
// fitas de vídeo com animação contínua e bordas menos luminosas.
uniform sampler2D show : filter_linear_mipmap, repeat_disable;
uniform float has_show = 0.;
uniform vec4 tint : source_color, color_conversion_disabled = vec4(1.);
uniform vec2 cells = vec2(160., 90.);
uniform vec2 pulse;
uniform float gain = 1.;
uniform float base = .10;
uniform float balcony = 0.;
uniform vec3 accent : source_color, color_conversion_disabled = vec3(.6, .78, 1.);
uniform float still = 0.;

void fragment() {
	float clock = pulse.x * (1. - still);
	float slope = UV.x * cells.x / cells.y - UV.y * .8;
	float phase = fract(slope * .8 - clock * .35);
	float band = smoothstep(.30, .38, phase) * (1. - smoothstep(.66,.74,phase));
	vec3 c = tint.rgb * (base + .10 * (1. - UV.y) + .20 * band) * (1. + .9 * pulse.y);
	if (balcony > .5) {
		float t = fract(UV.x * 8. + .032 * UV.y - .035 * clock + .446 * balcony);
		float rim = smoothstep(.01,.17,min(UV.y,1. - UV.y));
		float wash = smoothstep(.04,.34,t) * (1. - smoothstep(.59,.88,t));
		float sweep = 1. - smoothstep(.004,.024,abs(t - .115));
		float ribbon = .80 + .2 * cos(UV.x * 119.38);
		vec3 paper = mix(accent,vec3(.77,.84,1.),.36);
		vec3 ink = mix(tint.rgb,paper,.09);
		c = mix(paper*.092, ink, .20 + wash*.80) * (.14 + .15 * wash);
		c += paper * (.078 * sweep + .022 * band + .031);
		c *= ribbon * (.65 + .35 * rim) * (.92 + .23 * pulse.y);
	} else if (has_show > .5) {
		vec4 s = texture(show, UV);
		c = mix(c, s.rgb, s.a);
	}
	vec2 g = abs(fract(UV * cells) - .5);
	float away = smoothstep(.18,.88,length(fwidth(UV * cells)));
	if (balcony > .5) away = max(.82, away);
	c *= mix((1. - smoothstep(.3,.5,max(g.x,g.y))) * 1.25, .86, away);
	ALBEDO = c * gain;
	COR_SAIDA
}
