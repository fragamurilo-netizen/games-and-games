shader_type spatial;
render_mode cull_back;
#include "res://scripts/ui/fight2d/cor_saida.gdshaderinc"
// Tudo que é parado nos lugares por onde o atleta anda. A luz das lâmpadas e das janelas já vem assada: por vértice
// no piso, na parede e no teto (COLOR), por peça nos objetos (INSTANCE_CUSTOM.rgb). As luzes do motor entram por cima
// e dão o recorte e a sombra de quem passa. O desenho de cada material sai da posição no mundo, sem textura.
uniform bool sheet = false;
uniform int kind = 0;
uniform vec4 tint : source_color, color_conversion_disabled = vec4(1.);
uniform vec4 second : source_color, color_conversion_disabled = vec4(.5);
uniform float unit = 3.85; // unidades do palco por metro
uniform float fine = 1.;   // 0 no celular mais simples
uniform float lift = 1.;   // quanto da luz assada aparece
uniform float sun = .30;   // quanto das luzes do motor cai no cenário (em quem anda elas caem inteiras)
uniform mat4 undo = mat4(1.); // desfaz o giro do lugar inteiro (sparring: o salão gira com a lona), para o desenho não correr
varying vec3 wp;
varying vec3 lp;
varying vec3 span;
varying vec3 ln;
varying vec3 baked;
varying vec3 paint;
varying float mat_id;
varying mat3 frame;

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
	wp = (undo * MODEL_MATRIX * vec4(VERTEX, 1.)).xyz / unit;
	if (sheet) {
		baked = COLOR.rgb * 2.;
		paint = tint.rgb;
		mat_id = float(kind);
		span = vec3(0.);
		lp = vec3(0.);
		ln = NORMAL;
	} else {
		span = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		lp = VERTEX;
		ln = NORMAL;
		baked = INSTANCE_CUSTOM.rgb * 2.;
		paint = COLOR.rgb;
		mat_id = floor(INSTANCE_CUSTOM.a + .5);
		frame = mat3(MODEL_MATRIX[0].xyz / max(span.x, .0001), MODEL_MATRIX[1].xyz / max(span.y, .0001), MODEL_MATRIX[2].xyz / max(span.z, .0001));
	}
}

void fragment() {
	int m = int(mat_id + .5);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.)).xyz);
	nw = mat3(undo) * nw;
	vec3 a = abs(nw);
	// Plano de desenho: o eixo mais de frente para a normal.
	vec2 p = a.y > a.x && a.y > a.z ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	float px = length(fwidth(p));
	vec3 col = paint;
	float rough = .62;
	float metal = 0.;
	float spec = .35;
	float h = 1.;
	float broad = cn(p * .9) * .6 + cn(p * 2.3 + 7.) * .4;
	if (m == 1) { // borracha com grãos coloridos
		float grain = ch(floor(p * 190.));
		float seen = 1. - smoothstep(.002, .010, px);
		col = mix(col, second.rgb, step(.955, grain) * seen * .8);
		col *= .93 + .12 * broad;
		vec2 tile = abs(fract(p) - .5);
		h = smoothstep(0., .008 + px, .5 - max(tile.x, tile.y));
		col *= mix(.72, 1., h);
		rough = .74 - .10 * broad;
	} else if (m == 2) { // tatame de encaixe
		vec2 cell = floor(p);
		vec2 tile = abs(fract(p) - .5);
		float seam = .5 - max(tile.x, tile.y);
		h = smoothstep(0., .012 + px, seam);
		vec2 fiber = p * 62.;
		float weave = sin(fiber.x * 2.6 + step(.5, fract(cell.x * .5 + cell.y * .5) * 1.) * 1.57) * sin(fiber.y * 2.6);
		col *= .95 + .05 * weave * (1. - smoothstep(.003, .014, px));
		col = mix(col, second.rgb, step(.25, fract((cell.x + cell.y) * .5)) * .0);
		col *= mix(.58, 1., h) * (.94 + .10 * broad);
		rough = .56;
		spec = .42;
	} else if (m == 3) { // tábua corrida
		vec2 q = vec2(p.x * 6.2, p.y);
		float row = floor(q.x);
		float shift = ch(vec2(row, 3.)) * 3.;
		float board = floor(q.y / 1.9 + shift);
		float tone = ch(vec2(row, board));
		float grain = cn(vec2(q.x * 5. + tone * 31., q.y * 1.3)) * .6 + cn(vec2(q.x * 17., q.y * 2.1 + tone * 9.)) * .4;
		float gap = min(fract(q.x), 1. - fract(q.x)) / 6.2;
		float cut = abs(fract(q.y / 1.9 + shift) - .5) * 1.9;
		h = smoothstep(0., .004 + px, gap) * smoothstep(0., .004 + px, .95 - cut);
		col *= (.74 + .34 * tone) * (.86 + .24 * grain) * mix(.5, 1., h);
		rough = .36 + .18 * grain;
		spec = .5;
	} else if (m == 4) { // tijolo à vista
		vec2 q = p / vec2(.245, .083);
		float row = floor(q.y);
		q.x += mod(row, 2.) * .5;
		vec2 id = vec2(floor(q.x), row);
		vec2 f = abs(fract(q) - .5);
		float joint = min((.5 - f.x) * .245, (.5 - f.y) * .083);
		h = smoothstep(.003, .009 + px, joint);
		float tone = ch(id);
		vec3 clay = col * (.70 + .52 * tone) * (.84 + .28 * cn(p * 23.));
		clay = mix(clay, clay.gbr * .9 + .03, .22 * step(.86, ch(id + 5.)));
		col = mix(second.rgb * (.8 + .3 * cn(p * 40.)), clay, h);
		col *= .88 + .2 * broad;
		rough = .86;
		spec = .2;
	} else if (m == 5) { // concreto
		float blot = cn(p * .55) * .5 + cn(p * 1.7 + 3.) * .3 + cn(p * 6.1) * .2;
		float pit = smoothstep(.90, .97, cn(p * 31.)) * (1. - smoothstep(.004, .015, px));
		col *= .80 + .34 * blot - .16 * pit;
		rough = .80 - .22 * blot;
		spec = .3;
	} else if (m == 6) { // metal pintado ou cromado
		metal = .0;
		rough = .30 + .10 * broad;
		spec = .75;
	} else if (m == 7) { // couro e vinil
		float crease = cn(p * 9.) * .6 + cn(p * 27.) * .4;
		col *= .88 + .2 * crease;
		rough = .42 + .16 * crease;
		spec = .5;
	} else if (m == 9) { // tecido
		float weave = .5 + .5 * sin(p.x * 420.) * sin(p.y * 420.);
		col *= .90 + .10 * weave * (1. - smoothstep(.001, .005, px)) + .06 * broad;
		rough = .92;
		spec = .12;
	} else if (m == 10) { // parede pintada, com a marca do rolo e a faixa suja de quem encosta
		col *= .965 + .05 * broad + .03 * (cn(p * vec2(38., 6.)) - .5);
		float grime = smoothstep(1.5, .1, wp.y) * (.35 + .65 * cn(p * vec2(1.3, 3.1)));
		col *= 1. - .10 * grime;
		rough = .78;
		spec = .25;
	} else if (m == 11) { // arma à vista do teto: chapa ondulada
		float wave = sin(p.x * 30.);
		col *= .82 + .18 * wave;
		rough = .55;
		spec = .5;
	} else if (m == 12) { // placa de vinil (piso do escritório e do corredor)
		vec2 tile = abs(fract(p / .6) - .5) * .6;
		h = smoothstep(0., .004 + px, .3 - max(tile.x, tile.y));
		col *= mix(.78, 1., h) * (.94 + .10 * cn(p * 5.) + .05 * ch(floor(p / .6)));
		rough = .28 + .12 * broad;
		spec = .55;
	} else if (m == 13) { // azulejo: placa de um palmo, brilhante, rejunte claro
		vec2 q = p / .20;
		vec2 tile = abs(fract(q) - .5) * .20;
		h = smoothstep(.001, .004 + px, .10 - max(tile.x, tile.y));
		col = mix(second.rgb, col * (.95 + .08 * ch(floor(q))), h);
		rough = .16 + .05 * broad;
		spec = .75;
	} else if (m == 14) { // quadra: ripa fina de madeira envernizada
		vec2 q = vec2(p.y / .062, p.x);
		float row = floor(q.x);
		float shift = ch(vec2(row, 7.)) * 5.;
		float board = floor(q.y / 1.15 + shift);
		float tone = ch(vec2(row, board));
		float seen = 1. - smoothstep(.010, .045, px);
		float grain = cn(vec2(q.x * 3. + tone * 31., q.y * 2.3)) * seen;
		float gap = min(fract(q.x), 1. - fract(q.x)) * .062;
		h = mix(1., smoothstep(0., .0014 + px * .7, gap), .55 * seen);
		col *= mix(1., .82 + .30 * tone, mix(.45, 1., seen)) * (.93 + .12 * grain) * (.94 + .10 * broad);
		rough = .20 + .10 * broad;
		spec = .62;
	} else {
		col *= .96 + .07 * broad;
	}
	if (m == 8) {
		// Lâmpada, tela e letreiro: a cor é a luz.
		ALBEDO = vec3(0.);
		EMISSION = col * 1.35;
		ROUGHNESS = 1.;
		SPECULAR = 0.;
		COR_SAIDA_LUZ
	} else {
		if (!sheet && fine > .5) {
			// Quina chanfrada: a normal dobra perto da borda e pega um fio de luz, sem geometria a mais.
			vec3 gap = (vec3(.5) - abs(lp)) * span / unit;
			vec3 n = ln;
			float bevel = min(.022, .28 * min(span.x, min(span.y, span.z)) / unit);
			vec3 side = sign(lp) * smoothstep(vec3(bevel), vec3(0.), gap) * (1. - abs(ln));
			n = normalize(n + side * .8);
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(frame * n), 0.)).xyz);
		}
		// Sombra de encontro: o rejunte e a emenda também escurecem a luz assada.
		float cave = mix(.62, 1., h);
		ALBEDO = col;
		EMISSION = col * baked * lift * cave;
		ROUGHNESS = rough;
		METALLIC = metal;
		SPECULAR = spec;
		COR_SAIDA_LUZ
	}
}


// As direcionais existem para modelar as pessoas. No cenário elas entram fracas, só para a sombra de quem passa
// escurecer o piso e para o couro e o metal pegarem brilho.
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0., 1.);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR * sun / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float gloss = 1. - ROUGHNESS;
	float shine = pow(max(dot(NORMAL, half_way), 0.), mix(6., 90., gloss * gloss)) * gloss * gloss;
	SPECULAR_LIGHT += shine * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT * .55 / PI * step(.0001, d);
}
