shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Lona de luta: trama do tecido, vincos da montagem, marcas de pé e manchas antigas já lavadas.
uniform float detail = 1.;
uniform float wear = .5;
varying vec3 wp;

float ch(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float cn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(ch(i), ch(i + vec2(1., 0.)), f.x), mix(ch(i + vec2(0., 1.)), ch(i + vec2(1.)), f.x), f.y);
}

void vertex() {
	wp = VERTEX;
}

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	float wide = cn(p * .21) * .6 + cn(p * .55 + 9.) * .4;
	float mid = cn(p * 1.7) * .6 + cn(p * 4.1 + 3.) * .4;
	// O miolo é mais pisado e fica mais fosco e encardido.
	float worn = wear * smoothstep(11., 2., length(p));
	col = min(col * 1.75, vec3(.62)) * (.92 + .16 * wide);
	col = mix(col, col * vec3(.86, .84, .81), worn * smoothstep(.42, .75, mid));
	// Riscos curtos de pé e de joelho.
	vec2 warp = p + .5 * vec2(cn(p * .9), cn(p * .9 + 5.));
	float scuff = max(cn(vec2(warp.x * 1.1 + warp.y * .5, warp.y * 9. - warp.x * 3.)), cn(vec2(warp.x * 8. + warp.y * 5., warp.y * 1.2 - warp.x * .8)));
	col *= 1. - .16 * worn * smoothstep(.74, .95, scuff) * smoothstep(.35, .6, cn(p * .9 + 4.));
	// Sangue antigo, já esfregado: só um rosado sem brilho.
	float old = smoothstep(.79, .90, cn(p * 1.05 + 31.)) * smoothstep(.35, .8, cn(p * 6.));
	col = mix(col, col * vec3(.86, .55, .50), old * wear * .45);
	float h = 0.;
	if (detail > .5) {
		float close_k = 1. - smoothstep(.02, .09, px);
		float weave = sin(p.x * 78.) * sin(p.y * 78.) * .5 + ch(floor(p * 40.)) - .5;
		col *= 1. + .07 * weave * close_k;
		h += weave * .004 * close_k;
	}
	// Vincos largos do pano esticado.
	float fold = cn(vec2(p.x * .35 + p.y * .12, p.y * 1.6)) + .6 * cn(vec2(p.y * .3 - 7., p.x * 1.3));
	h += fold * .035;
	vec3 n = NORMAL;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(max(abs(det), 1e-9) * n - g);
	ALBEDO = col;
	ROUGHNESS = .82 - .10 * wide;
	SPECULAR = .28;
}
