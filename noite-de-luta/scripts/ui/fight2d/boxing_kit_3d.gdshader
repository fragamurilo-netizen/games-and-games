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
