shader_type spatial;
render_mode cull_disabled;
#include "cor_saida.gdshaderinc"
// Lã de carneiro cacheada (papakha) e pelo de raposa (tymaq). COLOR.r: 1 pelo, 0 tecido.
uniform float unit = 1.;
uniform vec4 wool : source_color, color_conversion_disabled = vec4(1.);
uniform vec4 lining : source_color, color_conversion_disabled = vec4(.1, .1, .1, 1.);
uniform float curl = 1.;
varying vec3 tp;

float hh(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float hn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3. - 2. * f);
	vec4 a = vec4(hh(i), hh(i + vec3(1., 0., 0.)), hh(i + vec3(0., 1., 0.)), hh(i + vec3(1., 1., 0.)));
	vec4 b = vec4(hh(i + vec3(0., 0., 1.)), hh(i + vec3(1., 0., 1.)), hh(i + vec3(0., 1., 1.)), hh(i + vec3(1.)));
	vec4 c = mix(a, b, f.z);
	vec2 d = mix(c.xz, c.yw, f.x);
	return mix(d.x, d.y, f.y);
}

void vertex() {
	tp = VERTEX / unit;
	VERTEX += NORMAL * unit * COLOR.r * (hn(tp * 6.) - .5) * mix(.16, .09, curl);
}

void fragment() {
	// O cacho some em pigmento quando fica menor que o pixel.
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.04, .16, px);
	vec3 warp = vec3(hn(tp * 5.), hn(tp * 5. + 7.), hn(tp * 5. + 13.)) * .5;
	float knot = hn((tp + warp) * mix(3.4, 9., curl));
	float strand = hn(tp * mix(vec3(34., 5., 34.), vec3(24.), curl));
	float h = mix(.55, mix(strand, knot, .35 + .4 * curl), near);
	vec3 fur = wool.rgb * mix(.50, 1.08, h);
	ALBEDO = mix(lining.rgb, fur, COLOR.r);
	vec3 p1 = dFdx(VERTEX);
	vec3 p2 = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(p2, n);
	vec3 r2 = cross(n, p1);
	float det = dot(p1, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * unit * .10;
	NORMAL = normalize(abs(det) * n - grad * near * COLOR.r);
	ROUGHNESS = .96;
	SPECULAR = .12;
	AO = mix(1., mix(.55, 1., h), COLOR.r);
	AO_LIGHT_AFFECT = .5;
	COR_SAIDA
}
