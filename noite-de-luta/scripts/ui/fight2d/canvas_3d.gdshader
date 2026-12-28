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
	float facing = clamp(dot(NORMAL,VIEW),0.,1.);
	float mid = cn(p * 1.7) * .6 + cn(p * 4.1 + 3.) * .4;
	// O miolo é mais pisado e fica mais fosco e encardido.
	float worn = wear * smoothstep(11., 2., length(p));
	col = min(col * 1.75, vec3(.62)) * (.916 + .168 * wide);
	// A luz do teto se espalha nas fibras quando a câmera olha rente à lona.
	float sheen = (1. - facing) * (1. - facing);
	col += vec3(.017,.023,.033) * sheen * (.41 + .59 * wide);
	col = mix(col, col * vec3(.86, .84, .81), worn * smoothstep(.42, .75, mid));
	// Riscos curtos de pé e de joelho.
	vec2 warp = p + .5 * vec2(cn(p * .9), cn(p * .9 + 5.));
	float scuff = max(cn(vec2(warp.x * 1.1 + warp.y * .5, warp.y * 9. - warp.x * 3.)), cn(vec2(warp.x * 8. + warp.y * 5., warp.y * 1.2 - warp.x * .8)));
	col *= 1. - .19 * worn * smoothstep(.74, .95, scuff) * smoothstep(.35, .6, cn(p * .9 + 4.));
	// Apenas o efeito localizado da luta pode tingir o tecido de vermelho.
	float grip = smoothstep(.79, .90, cn(p * 1.05 + 31.)) * smoothstep(.35, .8, cn(p * 6.));
	col *= 1. - grip * wear * .12;
	float h = 0.;
	if (detail > .5) {
		// Urdidura e trama com filtragem por eixo para não formar moiré em plano baixo.
		vec2 yarn = (p + .032 * warp + .025 * mid) * vec2(92.,107.);
		vec2 keep = vec2(1.) - smoothstep(vec2(1.14),vec2(3.1),fwidth(yarn));
		vec2 fiber = sin(yarn) * keep;
		float grain = ch(floor(p * 36.)) - .5;
		float weave = fiber.x * fiber.y * .38 + dot(fiber,vec2(.24,.16));
		weave += grain * (1. - smoothstep(.014,.052,px));
		col *= 1. + .08 * weave;
		h += weave * .0022;
		// O pano sob tensão forma pregas finas perto das amarras.
		float r = length(p);
		float edge = smoothstep(9., 18., r) * (1. - smoothstep(20.,24.,r));
		vec2 direction = p / max(1.,r);
		float crease = cn(direction * 41. + .13 * mid);
		float pull = smoothstep(.62,.90,crease) * edge * smoothstep(.29,.79,wide);
		col *= 1. - .047 * pull;
		h += .021 * pull;
	}
	// Vincos largos do pano esticado.
	float fold = cn(vec2(p.x * .35 + p.y * .12, p.y * 1.6)) + .6 * cn(vec2(p.y * .3 - 7., p.x * 1.3));
	h += fold * .039;
	col *= 1. + (.8 - fold) * (.023 + .038 * sheen);
	vec3 n = NORMAL;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(max(abs(det), 1e-9) * n - g);
	// O conjunto principal de refletores cobre o centro do combate.
	// A lona perde luz e esfria ao se aproximar da grade.
	float pool = smoothstep(3.5,19.,length(p));
	ALBEDO = col * mix(vec3(.98,.99,1.01), vec3(.55,.64,.75),pool);
	ROUGHNESS = .814 - .11 * wide + .063 * worn - .065 * grip;
	SPECULAR = .31 + .09 * (1. - worn);
}
