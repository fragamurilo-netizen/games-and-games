shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "cor_saida.gdshaderinc"
// Fumaça de palco: jato de CO2 que sobe (jet = 1) ou névoa baixa no corredor (jet = 0).
uniform vec4 tint : source_color, color_conversion_disabled = vec4(1.);
uniform float clock;
uniform float force = 1.;
uniform float jet = 1.;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 4758.54); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1., 0.)), f.x), mix(hash(i + vec2(0., 1.)), hash(i + 1.), f.x), f.y);
}

void fragment() {
	float a;
	if (jet > .5) {
		float h = 1. - UV.y;
		float wide = mix(.12, .48, sqrt(h));
		vec2 q = vec2((UV.x - .5) * 5., h * 5. - clock * 9.);
		float n = noise(q) * .6 + noise(q * 2.7 + 7.) * .4;
		a = smoothstep(wide, wide * .35, abs(UV.x - .5) + (n - .5) * .22 * h) * smoothstep(force, force * .45, h + (n - .5) * .3) * .95;
	} else {
		vec2 q = UV * vec2(9., 3.) + vec2(clock * .22, clock * .05);
		float n = noise(q) * .6 + noise(q * 2.3 - clock * .1) * .4;
		vec2 e = min(UV, 1. - UV);
		a = smoothstep(.34, .85, n) * smoothstep(0., .22, e.x) * smoothstep(0., .3, e.y) * .30 * force;
	}
	ALBEDO = tint.rgb;
	ALPHA = a;
	COR_SAIDA
}
