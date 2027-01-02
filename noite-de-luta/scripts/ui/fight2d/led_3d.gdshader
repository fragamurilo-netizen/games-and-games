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
	if (balcony > 2.5) {
		// Módulos fixos de LED, alternando a cor da liga com a luz fria
		// das saídas. A energia da torcida amplia a faixa, inclusive na
		// reprise. Só o brilho difuso se desloca entre os setores.
		float section = UV.x * 24.;
		float u = fract(section);
		float crossbar = abs(UV.y - .5);
		float side = smoothstep(.19,.31,u) * (1. - smoothstep(.58,.72,u));
		float member = fract(u*9. - .32*UV.y);
		float groove = 1. - smoothstep(.04,.16,member);
		float pass = .5 + .5*cos(6.283185 * (section*.25 - clock*.22));
		vec3 exit_light = mix(vec3(.29,.66,1.),accent,.23);
		vec3 team = mix(tint.rgb,vec3(1.,.36,.17),.25);
		vec3 bar = mix(exit_light,team,side);
		float seam = smoothstep(.012,.038,min(u,1. - u));
		float led = (.74 - .28 * groove) * (1. - smoothstep(.32,.49,crossbar));
		float rail = 1. - smoothstep(.012,.09,abs(crossbar - .357));
		c = (.7 + .3*seam) * (.69 + .4*pass + .41*pulse.y) *
			(bar * (led + .25*rail) + vec3(.06,.10,.17)*rail);
	} else if (balcony > 1.5) {
		// Faixa da galeria de cima: a cor do evento acesa por inteiro, com a letra escura por cima.
		float rim = smoothstep(.0,.07,min(UV.y,1.-UV.y));
		float pass = .5 + .5*cos(6.283185*(UV.x*3. - .03*clock));
		c = tint.rgb * (.80 + .10*pass + .10*pulse.y) * (.72 + .28*rim);
	} else if (balcony > .5) {
		// Faixa de baixo: painel preto de letra branca entre dois fios acesos.
		float rule = 1. - smoothstep(.02,.055,abs(min(UV.y,1.-UV.y) - .065));
		c = vec3(.026,.026,.031) + vec3(.62,.64,.70) * rule * (.55 + .25*pulse.y);
	} else if (balcony > 9.) {
		float t = fract(UV.x * 8. + .032 * UV.y - .035 * clock + .446 * balcony);
		float rim = smoothstep(.01,.17,min(UV.y,1. - UV.y));
		float wash = smoothstep(.04,.34,t) * (1. - smoothstep(.59,.88,t));
		float sweep = 1. - smoothstep(.004,.024,abs(t - .115));
		float ribbon = .80 + .2 * cos(UV.x * 119.38);
		vec3 paper = mix(accent,vec3(.77,.84,1.),.36);
		vec3 ink = mix(tint.rgb,paper,.09);
		c = mix(paper*.092, ink, .20 + wash*.80) * (.14 + .15 * wash);
		c += paper * (.18 * sweep + .046 * band + .071);
		c *= 1.35;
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
