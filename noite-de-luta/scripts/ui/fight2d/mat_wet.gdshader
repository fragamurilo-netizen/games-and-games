shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "cor_saida.gdshaderinc"
// Respingo de suor na lona. Um desenho por pancada: as gotas caem num leque que abre para longe do golpe, redondas
// perto e riscadas longe, e a lona escurece onde molhou até secar. COLOR: força, semente, abertura.
varying vec3 mark;

void vertex() {
	mark = COLOR.rgb;
}

float pick(vec2 q) {
	return fract(sin(dot(q, vec2(41.3, 289.1)) + mark.y * 61.7) * 43758.5453);
}

void fragment() {
	// x: distância do pé do atleta, 0 a 1; y: abertura do leque.
	vec2 at = vec2(UV.x, (UV.y - .5) * 2.);
	float open = mix(.16, .92, sqrt(at.x)) * mix(.6, 1., mark.z);
	vec2 fan = vec2(at.x, at.y / open);
	float wet = 0.;
	for (int k = 0; k < 2; k++) {
		vec2 grid = k == 0 ? vec2(13., 9.) : vec2(25., 19.);
		vec2 q = fan * grid * .5 + vec2(float(k) * 7.3, float(k) * 3.1);
		vec2 cell = floor(q);
		vec2 luck = vec2(pick(cell), pick(cell + 17.7));
		vec2 off = fract(q) - .5 - (luck - .5) * .62;
		// Quanto mais longe, mais raso a gota chega e mais comprida fica a marca.
		float size = (k == 0 ? .17 : .20) * (.35 + .9 * luck.y * luck.y);
		off *= vec2(mix(1., .48, at.x), 1.);
		float there = step(pick(cell + 5.1), (1. - at.x) * .62 * (1. - .75 * abs(fan.y)) + .05) * step(abs(fan.y), 1.);
		wet = max(wet, there * (1. - smoothstep(size * .62, size, length(off))) * (k == 0 ? 1. : .8));
	}
	ALBEDO = vec3(.060, .066, .075);
	ALPHA = wet * mark.x * .26 * smoothstep(0., .03, at.x) * (1. - smoothstep(.90, 1., at.x));
	COR_SAIDA
}
