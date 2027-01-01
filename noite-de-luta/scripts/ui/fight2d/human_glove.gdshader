shader_type spatial;
render_mode cull_disabled;
#include "cor_saida.gdshaderinc"
#include "contact_light.gdshaderinc"
// Luva de MMA: forro colado na mão, tira de velcro na cor do córner e almofadas de couro.
// COLOR.a: 0 no forro, 1 na almofada. No forro, R marca o dorso, G o punho e B a palma. Na almofada,
// R cai dentro das costuras e UV corre do indicador ao mínimo e do punho à ponta dos dedos.
// No forro, UV.x é a distância até a borda por onde saem os dedos, em decímetros: negativa por dentro.
// CUSTOM0.xy mede a travessia e o alcance na mão. Z distingue dorso e palma.
uniform vec4 leather : source_color, color_conversion_disabled = vec4(.02, .02, .025, 1.);
uniform vec4 strap_c : source_color, color_conversion_disabled = vec4(.6, .05, .08, 1.);
uniform vec4 mark_c : source_color, color_conversion_disabled = vec4(.85, .85, .82, 1.);
// XY recebem a pressão nos punhos esquerdo e direito. ZW medem o
// fechamento dos dedos. O estúdio abre com as duas mãos em descanso.
uniform vec4 padding = vec4(0.);
uniform float transfer = 0.;
uniform float sweat = 0.;
uniform float dm = .44;
varying vec3 tp;
varying float strap;
varying vec2 grip;
varying float pad_delta;

void vertex() {
	tp = CUSTOM0.xyz;
	strap = CUSTOM0.w + .49;
	// Bordas mais baixas que o centro da tira, mesmo no punho dobrado.
	grip = vec2(0.);
	pad_delta = 0.;
	if (COLOR.a < .5) {
		float cuff = smoothstep(-.07, .15, strap) * (1. - smoothstep(.31,.54,strap));
		VERTEX += NORMAL * dm * (.020 * cuff - .018 * (1. - smoothstep(.0,.09,strap)));
	} else {
		// O campo W contém a deformação máxima da espuma em cada
		// ponto. A pressão de uma mão nunca afeta a outra.
		grip = mix(padding.xz, padding.yw, COLOR.g);
		pad_delta = CUSTOM0.w * grip.x;
		VERTEX += NORMAL * dm * pad_delta;
	}
	visibility = contact_visibility((MODEL_MATRIX * vec4(VERTEX,1.)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

float gh(vec3 p) { p = fract(p * .1031); p += dot(p, p.yzx + 33.3); return fract((p.x + p.y) * p.z); }
float gn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3. - 2. * f);
	return mix(mix(mix(gh(i), gh(i + vec3(1,0,0)), f.x), mix(gh(i + vec3(0,1,0)), gh(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(gh(i + vec3(0,0,1)), gh(i + vec3(1,0,1)), f.x), mix(gh(i + vec3(0,1,1)), gh(i + vec3(1)), f.x), f.y), f.z);
}

// Pesponto: traços de linha a `at` da borda.
float sewn(float d, float at, float run, float aa) {
	float line = (1. - smoothstep(.002, .009 + aa, abs(d - at))) * min(1., .008 / max(.0001,aa));
	// Ao se afastar, a linha vira um fio de mesma energia em vez de cintilar.
	return line * (.65 + .35 * sin(run) * (1. - smoothstep(1.1, 3.1, fwidth(run))));
}

void fragment() {
	if (strap < 0.) discard;
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.012, .05, px);
	// O couro tem pequenas ilhas achatadas e sulcos entre elas. Filtrar
	// cada escala separadamente para preservar o grão no plano médio.
	float hide = 0.;
	float micro = 0.;
	if (px < .05) hide = gn(tp * 17.) - .5;
	if (px < .018) micro = (gn(tp * 58.) - .5) * (1. - smoothstep(.006,.018,px));
	float grain = .5 + near * (.55 * hide + .45 * micro);
	float pores = (1. - smoothstep(.0,.11,abs(hide + .31 * micro))) * near * COLOR.a;
	float relief = (grain - .5) * .0038 - .0009 * pores;
	vec3 col = leather.rgb * (.91 + .18 * grain - .08 * pores);
	float rough = .43 + .14 * (grain - .5) + .048 * pores;
	float spec = .42;
	float shut = 1.; // luz que chega ao fundo da costura
	float wrist = 0.;
	float burnish = 0.;
	if (COLOR.a > .5) {
		// Almofada. A largura da linha não passa do pixel, para não piscar de longe.
		vec2 aa = fwidth(UV);
		shut = mix(.30, 1., smoothstep(.25, .97, COLOR.r));
		float side = min(UV.x, 1. - UV.x);
		float line = min(side - .045, UV.y - .022);
		float thread = sewn(line, .012, UV.y * 260. + UV.x * 210., .7 * max(aa.x, aa.y));
		// Costura que separa o painel do dorso dos gomos.
		float hinge = min(abs(UV.y - .367),abs(UV.y - .767));
		float join = sewn(hinge, .035, UV.x * 264., .62 * aa.y);
		thread = max(thread, join * smoothstep(.05,.08,side));
		float roll = 1. - smoothstep(.003,.024 + aa.y,abs(hinge - .024));
		col += (leather.rgb * .35 + .062) * thread;
		relief += (.0018 * thread + .0031 * roll - .004 * (1. - smoothstep(.0, .012, hinge))) * near;
		// A dobra acompanha o dedo ao fechar a mão. A costura impede
		// o couro de esticar transversalmente, formando rugas curvas
		// nas laterais de cada gomo. Todas as marcas ficam no molde.
		float lane = fract(UV.x * 4.2 - .1) - .5;
		float fold = hinge + .071 * lane*lane + .009 * hide;
		float crease_aa = 1. - smoothstep(.008,.032, aa.y + aa.x*.26);
		float pull = (.29 + .45 * grip.y + .42 * grip.x) * crease_aa;
		float puckers = (1. - smoothstep(.034,.132,fold)) * pull * COLOR.r;
		float wave = cos(fold*123. + .82*micro) * puckers;
		float facing = smoothstep(.40,.59, UV.y) * (1. - smoothstep(.79,.95,UV.y));
		burnish = facing * (.5 + .5*smoothstep(.16,.38,side)) * COLOR.r;
		float welt = 1.-smoothstep(.023,.095+aa.x, .5-abs(lane));
		welt *= smoothstep(.36,.54,UV.y) * smoothstep(.067,.15,side);
		float grain_cut = (1. - smoothstep(.015,.09,abs(hide + micro*.24))) * near;
		float pebbles = clamp((hide + .54 * micro)*2.3, -.63,.75);
		col *= 1. + .105*wave - .17*welt - .061*grain_cut + .093*burnish;
		relief += .0028 * wave + .0011 * pebbles * near - .0023 * welt * crease_aa;
		// O ressalto em volta da área comprimida desvia o reflexo
		// da luminária. A mesma inclinação funciona em malhas reduzidas.
		relief += .78 * pad_delta;
		rough += .074 * welt + .084 * grain_cut - .052 * burnish - .056 * grip.x * facing;
		spec += .035 * burnish;
		// Marca da casa no dorso: dois ângulos claros impressos no couro.
		vec2 q = vec2((UV.x - .5) * 2.05, (UV.y - .195) * 2.1);
		float slash = abs(q.x);
		float ink = max(slash - .20, abs(abs(q.y + slash * .52 - .045) - .052) - .024);
		float mask = 1. - smoothstep(-.002, max(.006, fwidth(ink)), ink);
		col = mix(col, mark_c.rgb * (.74 + .14 * grain), .94 * mask);
		relief += .0017 * mask * near;
		rough += .16 * mask;
		// A pele do couro enruga na dobra entre o dorso e a almofada.
		// A aresta da costura conserva o contorno também em plano aberto.
		float crease = 1. - smoothstep(.004,.032 + aa.y,hinge);
		float polished = smoothstep(.45, .8, UV.y) * COLOR.r;
		float leather_edge = smoothstep(.42,.89,COLOR.r) * (1.-smoothstep(.89,1.,COLOR.r));
		col *= (1. - .31*crease) * (1. + .19*leather_edge + .12*roll);
		rough += .05 * crease - .052 * polished - .066 * roll;
		spec += .047 * polished;
	} else {
		if (UV.x > 0.) discard;
		// Bainha dobrada em volta de cada dedo, com um pesponto logo atrás dela.
		float hem = 1. - smoothstep(.0, .034, abs(UV.x + .022));
		relief += .0052 * hem;
		col *= 1. + .22 * hem;
		col += (leather.rgb * .5 + .04) * sewn(-UV.x, .062, tp.x * 210. + tp.z * 260., .7 * fwidth(UV.x)) * near;
		wrist = smoothstep(.45, .55, COLOR.g);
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
			// A gaze aparece sob a borda de couro. Duas voltas de fita do
			// córner se cruzam sobre a aba do fecho, presas ao antebraço.
			float az = atan(tp.x, tp.z * 2.8);
			float aa = clamp(.56 * fwidth(strap), .002, .041);
			float rolled = strap + .018 * sin(az + 1.3);
			float edge = min(rolled - .090, .422 - rolled);
			float band = smoothstep(-aa,aa,edge);
			float gauze = 1. - smoothstep(.029 - aa,.029 + aa,strap);
			float wrap = strap - .225 + .060 * sin(az - .7);
			float lip = 1. - smoothstep(.002,.013 + aa,abs(wrap));
			float seam = 1. - smoothstep(.001,.012 + aa,abs(wrap + .012));
			float rim = sewn(edge, -.023, az * 71., aa);
			// A fita de canto tem nervuras finas. Os fios cruzados da
			// bandagem passam alternadamente por cima e por baixo.
			float fiber = 1. - smoothstep(.003, .012, aa);
			float weave = cos(rolled * 286.) * fiber;
			float bias = az * 89. + strap * 49.;
			float warp = cos(bias) * (1. - smoothstep(.85,2.95,fwidth(bias)));
			float basket = .52*warp + .48*weave - .35*warp*weave;
			float ridges = .5*weave + .26*warp;
			float tuck = 1. - smoothstep(.003,.024+aa,abs(rolled - .11));
			float end = abs(az - .32 + .54 * strap) - 1.07;
			float cut = 1. - smoothstep(.005, .033 + .19 * px, abs(end));
			float join = smoothstep(-.046,.036,end);
			vec3 tape = strap_c.rgb * (.84 + .064 * join + .11 * lip - .196 * seam
				- .25 * cut + .091 * ridges - .087 * tuck + .19 * (grain - .5));
			vec3 cuff = mix(leather.rgb * .78 + .14 * rim, tape, band);
			cuff = mix(cuff, vec3(.69,.664,.602) * (.83 + .32 * grain + .16 * basket), gauze);
			col = mix(col, cuff, wrist);
			relief += wrist * (.005 * band + .002 * rim - .007 * gauze
				+ .0019 * basket * gauze
				+ band * (.003 * lip - .002 * cut + .001 * ridges - .0015 * tuck));
			rough = mix(rough, .49 + .17 * band + .32 * gauze - .09 * lip, wrist);
			spec = mix(spec, .35 + .054 * band, wrist);
		}
	}
	// A tira de tecido escurece. O couro recebe uma película refletiva,
	// primeiro nos nós e depois por todo o dorso. Só o sangue muda a cor.
	float film_sweat = sweat * (.32 + .68*COLOR.a) * (1. - wrist) * shut;
	film_sweat *= clamp(.65 + .5*burnish + .32*hide, .38, 1.);
	rough = mix(rough,.31 - .058*burnish,film_sweat);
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
	ALBEDO = col * shut * visibility;
	AO = shut;
	AO_LIGHT_AFFECT = .6;
	// Evita pontos intermitentes no reflexo de um soco filmado de longe.
	vec3 change = fwidth(n);
	float r = mix(clamp(rough,.24,.92), .20, wet * .9);
	ROUGHNESS = sqrt(min(1., r*r + min(.13, .29 * dot(change, change))));
	SPECULAR = mix(spec, .56, wet) * shut * visibility;
	// Reflexo largo dos painéis da arena no couro curvo. O tecido do
	// punho não brilha e a luva entre dois corpos perde o recorte.
	if (contact_light && COLOR.a > .5 && FRONT_FACING) {
		vec3 rv = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
		float rail = 1. - smoothstep(.022,.18,abs(rv.y-.79));
		float edge = 1. - clamp(dot(NORMAL,VIEW),0.,1.);
		float gloss = (.019 + .046 * film_sweat + .035 * wet) * (.46 + edge*edge);
		gloss *= .91 + .37 * burnish + .29 * grip.x;
		EMISSION = vec3(.79,.87,1.) * gloss * rail * shut * visibility * visibility;
	}
	COR_SAIDA
}
