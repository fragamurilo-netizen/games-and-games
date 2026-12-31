shader_type spatial;
render_mode cull_back;
#include "cor_saida.gdshaderinc"
// UV = ângulo e comprimento da peça em unidades do modelo, UV2.x = peça.
uniform vec4 leather : source_color, color_conversion_disabled;
uniform vec4 corner : source_color, color_conversion_disabled;
uniform vec4 boot : source_color, color_conversion_disabled;
uniform vec4 trim : source_color, color_conversion_disabled;
uniform vec4 laces : source_color, color_conversion_disabled;
uniform float transfer = 0.;

float line(float d, float r, float aa) {
	return 1. - smoothstep(max(0., r - .4 * aa), r + .5 * aa, abs(d));
}

void fragment() {
	int part = int(UV2.x + .5);
	float y = UV.y;
	float x = abs(UV.x);
	float aa = max(.001, fwidth(y));
	float ax = clamp(fwidth(x), .001, .3);
	float rough = .44;
	vec3 chalk = vec3(.86,.82,.72);
	vec3 c = boot.rgb;
	float grain = fract(sin(dot(floor(UV * vec2(69., 254.)), vec2(72.12, 93.27))) * 34343.15);
	if (part == 0) {
		// Reforço de biqueira e costura dupla no recorte do calcanhar.
		float cap = min(y + .48 - .39 * x, .64 - y + .035 * cos(x * 2.));
		c *= .67 + .33 * smoothstep(.0,.02,cap);
		c = mix(c, laces.rgb, .49 * line(cap, .009, aa));
		float flash = abs(y + .152 * x - .45);
		c = mix(c, trim.rgb, line(flash, .045, aa) * smoothstep(.59, .91, x));
	} else if (part == 1) {
		c = mix(vec3(.016,.014,.016), chalk * .79, smoothstep(-.58, -.22, UV2.y));
		c *= 1. - .53 * line(UV2.y - .42, .12, fwidth(UV2.y));
		rough = .79;
	} else if (part == 2) {
		// Língua, ilhoses, cadarços cruzados e viés do cano.
		float top = smoothstep(.80, .81, y);
		c *= .58 + .42 * smoothstep(.49,.55,x);
		c = mix(c, trim.rgb, line(x - 1.67 + (y - .6) * .92, .22, ax) * (1. - top));
		c = mix(c, laces.rgb, line(y - .84, .018, aa));
		if (x < .75 && y < .81 && y > .283) {
			float k = (y - .36) * 11.6;
			float eye = length(vec2(x - .49, (fract(k + .5) - .5) * .43));
			float cord = abs(fract(k + .5 + x) - .5);
			cord = min(cord, abs(fract(k + .5 - x) - .5));
			c = mix(c, chalk * .52, line(eye - .054, .025, ax));
			c = mix(c, laces.rgb, line(cord, .099, aa * 9.) * (1. - smoothstep(.5,.56,x)));
		}
	} else {
		c = leather.rgb;
		rough = .365;
		if (part == 3) {
			// A almofada dos nós se estende sobre o punho. O couro
			// encurta e enruga no encontro com o fecho da luva.
			float flex = y - .096 - .033 * cos(3. * x);
			float fan = sin(79. * flex + 2.8 * sin(2.91 * x));
			float fold = fan * (1. - smoothstep(.0,.221,abs(flex))) * (1. - smoothstep(.02,.056,aa));
			float pad = exp2(-8. * (y - .38) * (y - .38) - .51 * x * x);
			c *= .844 + .186 * pad + .118 * fold;
			rough = .461 - .123 * pad - .045 * fold;
			float seam = x - 1.79 + .39 * smoothstep(.24, .60, y);
			c *= .74 + .26 * smoothstep(.02,.13,abs(seam));
			c = mix(c, chalk * .84, line(seam, .042, ax));
			c *= 1. - .22 * line(y - .053 - .025 * cos(x * 3.), .014, aa);
			float ink = abs(y - .289 + .105 * x);
			float mark = line(ink - .045, .021, aa) * (1. - smoothstep(.35,.40,x));
			c = mix(c, chalk, mark);
			float palm = smoothstep(1.9,2.1,x);
			c = mix(c, c * .43, palm);
			c = mix(c, chalk * .52, palm * line(y - .295, .036, aa));
			if (transfer > 0.) {
				float smear = smoothstep(.46,.58,y) * smoothstep(.7 - .41 * transfer,.96,grain);
				c = mix(c, vec3(.16,.008,.01), smear * smoothstep(0.,.25,transfer));
			}
		} else if (part == 4) {
			c *= .65 + .35 * smoothstep(.01,.22,abs(x - 1.58));
		} else {
			c *= .49;
			if (abs(y + .188) < .102) {
				c = mix(corner.rgb, chalk, .92 * line(abs(y+.188)-.086,.008,aa));
				c *= 1. - .30 * line(abs(y+.188)-.083, .007, aa);
				rough = .76;
			}
		}
	}
	ALBEDO = c * (1. + .085 * (grain - .5) * (1. - smoothstep(.008,.026,aa)));
	ROUGHNESS = rough;
	SPECULAR = .42;
	COR_SAIDA
}
