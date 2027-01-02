shader_type spatial;
render_mode cull_back;
#include "cor_saida.gdshaderinc"
// UV = ângulo e comprimento da peça em unidades do modelo, UV2.x = peça.
uniform vec4 leather : source_color, color_conversion_disabled;
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paint : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D boot_relief : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D boot_paint : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 panel : source_color, color_conversion_disabled;
uniform vec4 welt : source_color, color_conversion_disabled;
uniform vec4 thread : source_color, color_conversion_disabled;
uniform vec4 tape : source_color, color_conversion_disabled;
uniform vec4 boot : source_color, color_conversion_disabled;
uniform vec4 trim : source_color, color_conversion_disabled;
uniform vec4 laces : source_color, color_conversion_disabled;
uniform float transfer = 0.;

void fragment() {
	int part = int(UV2.x + .5);
	float y = UV.y;
	float x = abs(UV.x);
	float aa = max(.001, fwidth(y));
	float ax = clamp(fwidth(x), .001, .3);
	float rough = .44;
	float spec = .42;
	vec3 chalk = vec3(.86,.82,.72);
	vec3 c = boot.rgb;
	float grain = fract(sin(dot(floor(UV * vec2(69., 254.)), vec2(72.12, 93.27))) * 34343.15);
	if (part < 3) {
		vec4 rel = texture(boot_relief, UV);
		vec4 mk = texture(boot_paint, UV);
		vec2 bend = rel.rg * 2. - 1.;
		NORMAL = normalize(TANGENT * bend.x + BINORMAL * bend.y + NORMAL * sqrt(max(.04, 1. - dot(bend, bend))));
		if (part == 1) {
			// Borracha: a parede acompanha a faixa da sapatilha e a planta é escura.
			c = mix(vec3(.05,.045,.042), vec3(.80,.78,.72), smoothstep(-.58, -.22, UV2.y));
		} else {
			c = mix(c, c * .80 + .012, mk.b);
			c = mix(c, trim.rgb, mk.r);
			c = mix(c, laces.rgb, mk.g);
		}
		c *= .40 + .60 * rel.b;
		rough = rel.a;
		spec = .34;
		AO = .45 + .55 * rel.b;
	} else if (part == 7) {
		// Bandagem: voltas de 4,5 cm que se cobrem pela metade, cruzadas no dorso, com a trama aberta do algodão.
		float along = UV2.y;
		if (along < -.86 || COLOR.r > .76) discard;
		float turn = atan(UV.y, UV.x + .0001) / TAU;
		float hand = smoothstep(.06, .34, along);
		float pitch = mix(.235, .30, hand);
		float q = along / pitch + turn * mix(1., (UV.y > 0. ? 2. : -2.), step(.5, hand));
		q += .05 * sin(turn * 25. + along * 7.);
		float f = fract(q);
		float fade = 1. - smoothstep(.05, .30, fwidth(q));
		float lap = smoothstep(.0, .09, f) * (1. - smoothstep(.45, 1., f));
		vec2 g = vec2(turn * 190., along * 92.);
		float fine = 1. - smoothstep(.25, .7, max(fwidth(along) * 92., .0001));
		float gauze = (.5 + .5 * sin(g.x * 2. + 3. * floor(q))) * (.5 + .5 * sin(g.y * 2.));
		float crumple = sin(turn * 44. + 9. * along + 4. * floor(q)) * sin(along * 31. + 2. * floor(q));
		float h = (.030 * lap + .004 * crumple) * fade + .0035 * gauze * fine;
		c = leather.rgb * (.90 + .10 * gauze * fine);
		c *= 1. - .34 * (1. - smoothstep(.0, .10, f)) * fade - .05 * (1. - lap);
		// Costura das duas bordas da tira e o velcro no dorso do punho.
		float stitch = (1. - smoothstep(.0, .025, abs(f - .17))) * step(.5, fract(turn * 60.)) * fade * fine;
		c = mix(c, c * .72, .5 * stitch);
		vec2 tab = vec2(UV.x / .30, (along + .44) / .15);
		float box = UV.y > 0. ? max(abs(tab.x), abs(tab.y)) : 9.;
		float on = 1. - smoothstep(.97, 1.01, box);
		c = mix(c, panel.rgb * (.86 + .14 * grain), on);
		c = mix(c, thread.rgb, on * .7 * (1. - smoothstep(.01, .03, abs(box - .86))) * step(.4, fract((tab.x + tab.y) * 9.)));
		h = mix(h, .046, on);
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 slope = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * .40;
		NORMAL = normalize(abs(det) * NORMAL - clamp(slope, -abs(det) * 1.4, abs(det) * 1.4));
		rough = .95;
		spec = .18;
		AO = .72 + .28 * lap;
	} else {
		// Luva modelada: a folha traz a normal, o vão e a aspereza; a pintura separa couro, vivo, linha e fita.
		vec4 rel = texture(relief, UV);
		vec4 mk = texture(paint, UV);
		vec2 bend = rel.rg * 2. - 1.;
		NORMAL = normalize(TANGENT * bend.x + BINORMAL * bend.y + NORMAL * sqrt(max(.04, 1. - dot(bend, bend))));
		c = mix(leather.rgb, panel.rgb, mk.a);
		c = mix(c, welt.rgb, mk.r);
		c = mix(c, tape.rgb * .92, mk.b);
		c = mix(c, thread.rgb, mk.g);
		c *= .42 + .58 * rel.b;
		rough = rel.a;
		spec = mix(.5, .2, mk.b);
		AO = .5 + .5 * rel.b;
		if (transfer > 0.) {
			float smear = smoothstep(.34,.52,UV2.y) * smoothstep(.7 - .41 * transfer,.96,grain);
			c = mix(c, vec3(.16,.008,.01), smear * smoothstep(0.,.25,transfer));
		}
	}
	ALBEDO = c * (1. + .085 * (grain - .5) * (1. - smoothstep(.008,.026,aa)));
	ROUGHNESS = rough;
	SPECULAR = spec;
	COR_SAIDA
}
