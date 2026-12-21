shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;

// Público fotografado do próprio corpo humano do jogo: 16 pessoas em 4 poses. Cada assento reage
// no seu tempo, com o mesmo relógio do palco e da reprise.
uniform sampler2D people : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 reaction; // tempo, intensidade
uniform float still = 0.;
varying flat vec2 cell;
varying flat vec3 tint;
varying flat float lit;

void vertex() {
	float phase = INSTANCE_CUSTOM.x * 6.283185;
	float limit = .07 + INSTANCE_CUSTOM.y * .64 + INSTANCE_CUSTOM.w * .10;
	float up = step(limit + .12, reaction.y);
	float t = reaction.x;
	float beat = sin(t * (4.3 + 3.8 * INSTANCE_CUSTOM.z) + phase);
	float sway = sin(t * 1.1 + phase);
	float row = up > .5 ? (fract(INSTANCE_CUSTOM.z * 7.3 + floor(t * .35 + INSTANCE_CUSTOM.x) * .37) < .62 ? 2. : 3.)
		: (fract(INSTANCE_CUSTOM.y * 5.1 + floor(t * .12 + INSTANCE_CUSTOM.x) * .41) < .6 ? 0. : 1.);
	cell = vec2(floor(INSTANCE_CUSTOM.x * 15.999), row);
	VERTEX.x += (sway * .05 + beat * .05 * up) * (VERTEX.y + .5) * (1. - still);
	VERTEX.y += up * max(0., beat) * .22 * (1. - still) + .03 * sway * (1. - still);
	if (fract(INSTANCE_CUSTOM.y * 13.7) > .5) VERTEX.x *= -1.;
	tint = COLOR.rgb;
	lit = up;
}

void fragment() {
	vec2 uv = (cell + clamp(UV, vec2(.012), vec2(.988))) / vec2(16., 4.);
	vec4 c = textureGrad(people, uv, dFdx(UV) / vec2(16., 4.), dFdy(UV) / vec2(16., 4.));
	if (c.a < .4) discard;
	ALBEDO = c.rgb * tint * (1. + .12 * lit);
}
