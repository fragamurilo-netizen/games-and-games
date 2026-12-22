shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "human_head.gdshaderinc"
// Fios em camadas sobre o couro cabeludo e a barba. CUSTOM0.w é a altura da camada (0 raiz, 1 ponta).
uniform bool beard = false;
uniform vec4 tint : source_color = vec4(.1, .07, .05, 1.);
uniform vec4 tips : source_color = vec4(.1, .07, .05, 0.);
uniform float dm = .44;
uniform vec3 up = vec3(0., 1., 0.);
uniform vec3 fwd = vec3(1., 0., 0.);
uniform vec3 sway = vec3(0.);
uniform float damp_k = 0.;
uniform float comb = 0.; // 0 solto, 1 para trás, -1 para a frente
varying vec3 tp;
varying float layer;
varying float len;
varying vec3 strand;
varying float gloss;

void vertex() {
	tp = CUSTOM0.xyz;
	layer = CUSTOM0.w;
	len = beard ? beard_length(tp) : hair_length(tp);
	vec3 side = cross(fwd, up);
	vec3 dir = NORMAL;
	float long_k = smoothstep(.12, .5, len);
	if (beard) {
		dir = normalize(NORMAL * .8 - up * mix(.5, 1.5, long_k) + fwd * .12);
	} else {
		float top = smoothstep(7.7, 8.2, tp.y);
		vec3 lay = mix(-up * .9, -fwd * comb + side * .25 * sign(tp.z), top);
		lay += up * 1.1 * top;
		lay += up * .8 * hair_a.w * smoothstep(.5, 1.3, tp.x) * top;
		dir = normalize(NORMAL + lay * mix(.35, .8, long_k) * (1. - hair_b.z) * (1. - .7 * step(.5, hair_c.x)));
	}
	vec3 bend = dir * layer + sway * layer * layer * long_k;
	VERTEX += bend * len * dm;
	strand = normalize(dir + sway * layer * .5);
	NORMAL = normalize(mix(NORMAL, dir, .25));
}

void fragment() {
	float cover = beard ? beard_cover(tp, COLOR.b) : hair_cover(tp, COLOR.b);
	if (cover < .06 || len < .0015) discard;
	float wave = hair_c.x * (beard ? .25 : 1.);
	vec3 p = tp;
	float phase = hn(tp * 5.) * 6.28;
	p += .055 * wave * vec3(sin(layer * 9. + phase), 0., cos(layer * 9. + phase));
	// Mecha larga e fio fino. De longe só a mecha sobrevive, sem cintilar.
	float px = length(fwidth(tp));
	float close_k = 1. - smoothstep(.012, .045, px);
	// No alto o fio corre da testa para trás; dos lados e na barba, para baixo.
	float crown = beard ? 0. : smoothstep(7.75, 8.05, tp.y);
	float lock = mix(hn(p * mix(vec3(24., 7., 24.), vec3(11.), wave)), hn(p * mix(vec3(6., 9., 22.), vec3(11.), wave)), crown);
	float fine = mix(hn(p * mix(vec3(120., 26., 120.), vec3(64.), wave)), hn(p * mix(vec3(22., 40., 110.), vec3(64.), wave)), crown);
	float height = mix(lock * .3 + .68, lock * .24 + fine * .58 + .24, close_k);
	float k = height * (.35 + .75 * cover);
	float keep = smoothstep(-.08, .08, k - layer * .92);
	float edge = mix(.5, .35, layer);
	if (keep < edge) discard;
	vec3 c = tint.rgb * (.30 + .50 * fine + .55 * lock) * mix(mix(.95, .42, smoothstep(.03, .12, len)), 1.1, smoothstep(0., .8, layer + .15 * close_k));
	c = mix(c, tips.rgb, tips.a * smoothstep(.3, .8, layer));
	ALBEDO = c * (1. - .35 * damp_k);
	gloss = fine * close_k + .5 * (1. - close_k);
	ROUGHNESS = mix(.62, .34, damp_k);
	SPECULAR = .3;
	AO = mix(mix(1., .45, smoothstep(.03, .12, len)), 1., layer);
	AO_LIGHT_AFFECT = .5;
}

void light() {
	vec3 t = normalize((VIEW_MATRIX * vec4(strand, 0.)).xyz);
	float tl = dot(t, LIGHT);
	float tv = dot(t, VIEW);
	float sl = sqrt(max(0., 1. - tl * tl));
	float sv = sqrt(max(0., 1. - tv * tv));
	float nl = clamp(dot(NORMAL, LIGHT) * .7 + .3, 0., 1.);
	DIFFUSE_LIGHT += (nl * .75 + .25 * sl * nl) * ATTENUATION * LIGHT_COLOR / PI;
	float s1 = pow(max(0., sl * sv - tl * tv), mix(26., 60., damp_k));
	SPECULAR_LIGHT += (vec3(.030) + ALBEDO * .24) * (.45 + 1.1 * gloss) * s1 * nl * ATTENUATION * LIGHT_COLOR * (1. + 1.6 * damp_k);
}
