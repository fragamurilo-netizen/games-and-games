shader_type spatial;
render_mode cull_disabled;
// Mecha, trança ou coque: fios ao longo do comprimento. COLOR = comprimento, trança, cacho, fase.
uniform vec4 tint : source_color = vec4(.1, .07, .05, 1.);
uniform vec4 tips : source_color = vec4(.1, .07, .05, 0.);
uniform float damp_k = 0.;
varying vec3 strand;

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(h1(i), h1(i + vec2(1., 0.)), f.x), mix(h1(i + vec2(0., 1.)), h1(i + vec2(1.)), f.x), f.y);
}

void fragment() {
	vec2 u = vec2(UV.x * 8. + COLOR.a * 31., UV.y);
	// Na trança os gomos cruzam em V; solto, o fio só ondula.
	float seg = UV.y * 9.;
	float v = abs(fract(UV.x * 2.) - .5) * 2.;
	u.x += COLOR.g * (v * 3. + seg) + COLOR.b * sin(UV.y * 14.) * .8;
	float fine = n2(vec2(u.x * 7., u.y * 3.));
	float lock = n2(vec2(u.x * 1.6, u.y * 1.5 + 7.));
	float gap = COLOR.g * smoothstep(.72, 1., abs(fract(seg + v * .8) - .5) * 2.);
	if (COLOR.r > .72 && fine < (COLOR.r - .72) * 2.6 * (1. - COLOR.g)) discard;
	ALBEDO = mix(tint.rgb * (.55 + .45 * fine + .25 * lock), tips.rgb, tips.a * smoothstep(.4, .9, COLOR.r)) * (1. - .6 * gap) * (1. - .35 * damp_k);
	ROUGHNESS = mix(.55, .34, damp_k);
	SPECULAR = .2;
}
