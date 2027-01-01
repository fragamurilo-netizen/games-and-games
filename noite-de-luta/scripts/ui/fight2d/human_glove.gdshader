shader_type spatial;
render_mode cull_disabled;
#include "cor_saida.gdshaderinc"
// Luva de MMA: forro colado na mão, tira de velcro na cor do córner e almofadas de couro.
// COLOR.a: 0 no forro, 1 na almofada. No forro, R marca o dorso, G o punho e B a palma. Na almofada,
// R cai dentro das costuras e UV corre do indicador ao mínimo e do punho à ponta dos dedos.
// No forro, UV.x é a distância até a borda por onde saem os dedos, em decímetros: negativa por dentro.
// CUSTOM0.xy mede a travessia e o alcance na mão. Z distingue dorso e palma.
uniform vec4 leather : source_color, color_conversion_disabled = vec4(.02, .02, .025, 1.);
uniform vec4 strap_c : source_color, color_conversion_disabled = vec4(.6, .05, .08, 1.);
uniform vec4 mark_c : source_color, color_conversion_disabled = vec4(.85, .85, .82, 1.);
uniform float transfer = 0.;
uniform float sweat = 0.;
uniform float dm = .44;
varying vec3 tp;
varying float strap;

void vertex() {
	tp = CUSTOM0.xyz;
	strap = CUSTOM0.w + .49;
}

float gh(vec3 p) { p = fract(p * .1031); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float gn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3. - 2. * f);
	return mix(mix(mix(gh(i), gh(i + vec3(1,0,0)), f.x), mix(gh(i + vec3(0,1,0)), gh(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(gh(i + vec3(0,0,1)), gh(i + vec3(1,0,1)), f.x), mix(gh(i + vec3(0,1,1)), gh(i + vec3(1)), f.x), f.y), f.z);
}

// Pesponto: traços de linha a `at` da borda.
float sewn(float d, float at, float run, float aa) {
	return (1. - smoothstep(.006, .012 + aa, abs(d - at))) * smoothstep(.2, .6, sin(run));
}

void fragment() {
	if (strap < 0.) discard;
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.012, .05, px);
	float grain = mix(.5, gn(tp * 34.) * .7 + gn(tp * 82.) * .3, near);
	float relief = (grain - .5) * .0022;
	vec3 col = leather.rgb * (.86 + .28 * grain);
	float rough = .47 + .12 * (grain - .5);
	float spec = .42;
	float shut = 1.; // luz que chega ao fundo da costura
	float wrist = 0.;
	if (COLOR.a > .5) {
		// Almofada. A largura da linha não passa do pixel, para não piscar de longe.
		vec2 aa = fwidth(UV);
		shut = mix(.30, 1., smoothstep(.25, .97, COLOR.r));
		float side = min(UV.x, 1. - UV.x);
		float line = min(side - .045, UV.y - .022);
		float thread = sewn(line, .012, UV.y * 260. + UV.x * 210., .7 * max(aa.x, aa.y));
		// Costura que separa o painel do dorso dos gomos.
		float hinge = abs(UV.y - .368);
		thread = max(thread, sewn(UV.y, .345, UV.x * 300., .7 * aa.y) * step(.05, side));
		col += (leather.rgb * .5 + .045) * thread * (1. - smoothstep(.004, .02, max(aa.x, aa.y)));
		relief += (.0018 * thread - .004 * (1. - smoothstep(.0, .012, hinge))) * near;
		// Marca da casa no dorso: dois ângulos claros impressos no couro.
		vec2 q = vec2((UV.x - .5) * 2.05, (UV.y - .195) * 2.1);
		float slash = abs(q.x);
		float ink = max(slash - .20, abs(abs(q.y + slash * .52 - .045) - .052) - .024);
		float mask = 1. - smoothstep(-.002, max(.006, fwidth(ink)), ink);
		col = mix(col, mark_c.rgb * (.74 + .14 * grain), .94 * mask);
		rough += .16 * mask;
		// A pele do couro enruga na dobra entre o dorso e a almofada.
		// A aresta da costura conserva o contorno também em plano aberto.
		float crease = 1. - smoothstep(.004,.032 + aa.y,hinge);
		float polished = smoothstep(.45, .8, UV.y) * COLOR.r;
		float leather_edge = smoothstep(.42,.89,COLOR.r) * (1.-smoothstep(.89,1.,COLOR.r));
		col *= (1. - .31*crease) * (1. + .19*leather_edge);
		rough += .05 * crease - .09 * polished;
		spec += .047 * polished;
	} else {
		if (UV.x > 0.) discard;
		// Bainha dobrada em volta de cada dedo, com um pesponto logo atrás dela.
		float hem = 1. - smoothstep(.0, .034, abs(UV.x + .022));
		relief += .0052 * hem;
		col *= 1. + .22 * hem;
		col += (leather.rgb * .5 + .04) * sewn(-UV.x, .062, tp.x * 210. + tp.z * 260., .7 * fwidth(UV.x)) * near;
		wrist = smoothstep(.45, .55, COLOR.g);
		float rim = smoothstep(.0, .027, strap) * (1. - smoothstep(.45, .53, strap));
		float seam = 1. - smoothstep(.006, .014 + .42 * px, min(abs(strap - .061), abs(strap - .397)));
		vec3 tape = strap_c.rgb * (.50 + .42 * rim - .22 * seam * (1. - smoothstep(.034, .18, px)));
		// Forro de tecido elástico: menos brilho que o couro.
		rough = .66 + .1 * (grain - .5);
		spec = .22;
		if (tp.z < -.015 && wrist < .5) {
			// A tira da palma contorna a abertura por onde a pele aparece.
			vec2 q = vec2((tp.x + .044 - .109 * tp.y) * 2.72, (tp.y - .495) * 3.55);
			float vent = length(q) - 1. + .086 * q.x * q.y;
			if (vent < 0.) discard;
			float welt = 1. - smoothstep(.018, .127, abs(vent - .125));
			col *= .8 + .5 * welt;
			relief += .006 * welt;
		}
		if (wrist > .01) {
			float weave = sin(strap * 243.) * (1. - smoothstep(.004, .013, fwidth(strap)));
			// A ponta de velcro dá a volta pelo dorso e levanta na emenda.
			float az = atan(tp.x, tp.z * 2.8);
			float end = abs(az - .47 + .21 * strap) - 1.13;
			float flap = smoothstep(-.046, .036, end) * rim;
			float cut = 1. - smoothstep(.013, .057 + .13 * px, abs(end));
			tape *= 1. - .10 * flap - .42 * cut * rim + .04 * weave;
			col = mix(col, tape, wrist);
			relief += wrist * (.006 * flap - .003 * cut * rim + .0005 * weave);
			rough = mix(rough, .74, wrist);
		}
	}
	// A tira de tecido escurece. O couro recebe uma película refletiva,
	// primeiro nos nós e depois por todo o dorso. Só o sangue muda a cor.
	float film_sweat = sweat * (.41 + .59*COLOR.a) * (1. - wrist) * shut;
	rough = mix(rough,.298,film_sweat);
	spec += .071*film_sweat;
	col *= 1. - .17*wrist*sweat;
	float wet = 0.;
	if (transfer > 0.) {
		// O sangue pega primeiro no alto dos gomos, escorre para as costuras e respinga no resto da luva.
		// No couro preto ele quase não muda a cor: o que se vê é o brilho molhado e o vermelho nas bordas.
		float broad = gn(tp * 7. + 3.) * .62 + gn(tp * 19.) * .38;
		float knuckle = COLOR.a * smoothstep(.30, .80, UV.y);
		float cover = smoothstep(.0, .20, transfer * (.62 + .85 * knuckle) + broad * .62 - .74 + .16 * COLOR.a);
		vec3 cell = tp * 46.;
		float dot_r = gh(floor(cell) + 7.);
		vec3 off = fract(cell) - vec3(.35 + .3 * fract(dot_r * 13.), .35 + .3 * fract(dot_r * 37.), .5);
		float drops = step(1. - .42 * transfer, dot_r) * (1. - smoothstep(.10 + .22 * fract(dot_r * 71.), .20 + .26 * fract(dot_r * 71.), length(off))) * near;
		wet = max(cover, drops) * smoothstep(.0, .10, transfer) * (1. - .55 * wrist);
		float thick = clamp(cover * (.45 + .75 * broad) + .6 * drops, 0., 1.);
		vec3 film = col * exp(-thick * vec3(.7, 3.6, 3.4)) + vec3(.150, .006, .009) * (1. - exp(-2.2 * thick));
		col = mix(col, film, wet);
		relief += .0016 * cover * near;
	}
	if (!FRONT_FACING) col *= .3;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 dx = dFdx(VERTEX);
	vec3 a = cross(dFdy(VERTEX), n);
	vec3 b = cross(n, dx);
	float det = dot(a, dx);
	vec3 gradient = dm * sign(det) * (dFdx(relief) * a + dFdy(relief) * b) / max(abs(det), 1e-9);
	NORMAL = normalize(n - gradient * inversesqrt(1. + 16. * dot(gradient, gradient)));
	ALBEDO = col * shut;
	AO = shut;
	AO_LIGHT_AFFECT = .6;
	// Evita pontos intermitentes no reflexo de um soco filmado de longe.
	vec3 change = fwidth(n);
	float r = mix(rough, .20, wet * .9);
	ROUGHNESS = sqrt(min(1., r*r + min(.13, .29 * dot(change, change))));
	SPECULAR = mix(spec, .56, wet) * shut;
	COR_SAIDA
}
