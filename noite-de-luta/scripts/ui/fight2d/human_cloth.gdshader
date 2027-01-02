shader_type spatial;
render_mode cull_disabled;
#include "cor_saida.gdshaderinc"
#include "contact_light.gdshaderinc"
// Roupa da luta 3D: a mesma malha justa vira calção, sunga, top, camisa, calça e bota. CUSTOM0 é
// [parte (0 tronco, 1 perna, 2 braço, 3 forro), altura, ângulo em volta do eixo, lado].
// UV do uniforme na luta = X e Z do molde. A cintura usa os dois quadris,
// por isso seu centro é diferente do eixo das estampas de cada coxa.
uniform vec4 main_c : source_color, color_conversion_disabled = vec4(.05, .05, .06, 1.);
uniform vec4 trim_c : source_color, color_conversion_disabled = vec4(.6, .05, .08, 1.);
uniform vec4 band_c : source_color, color_conversion_disabled = vec4(.05, .05, .06, 1.);
uniform vec4 thread : source_color, color_conversion_disabled = vec4(.9, .9, .9, 1.);
uniform vec4 top_c : source_color, color_conversion_disabled = vec4(.05, .05, .06, 1.);
uniform vec4 shoe_c : source_color, color_conversion_disabled = vec4(.012, .012, .014, 1.);
uniform sampler2D print_map : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform bool print_color = false; // print_map é o calção aberto inteiro (KitArt), com a cor já multiplicada pela transparência
uniform bool plain = false; // sem a etiqueta do cós e o escudo da coxa
uniform sampler2D badge : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec4 cut : source_color, color_conversion_disabled = vec4(.72, .30, .0, -.27); // barra na perna, folga, fenda, alto do cós
uniform vec4 upper : source_color, color_conversion_disabled = vec4(0.); // 0 nada, 1 top, 2 camisa; comprimento da manga; folga; abertura
uniform vec4 fabric : source_color, color_conversion_disabled = vec4(.6, .3, 1., 0.); // aspereza, brilho, faixa lateral, estampa
uniform bool shoes = false;
uniform bool fight_kit = false;
uniform bool boxing_kit = false;
uniform sampler2D emblem : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec4 textile : source_color, color_conversion_disabled = vec4(1.,.14,1.,1.); // rigidez, lustro, pregas, ar
uniform int cloth_type = 0;
uniform bool patch = false;
uniform vec4 liner : source_color, color_conversion_disabled;
uniform float liner_end = 0.;
uniform bool binding = false;
uniform int panel = 0;
uniform vec4 piping : source_color, color_conversion_disabled;
uniform bool lettered = false; // camisa da entrada: bandeira e sobrenome nas costas e no peito
uniform float dm = .44;
uniform vec4 cloth_a : source_color, color_conversion_disabled = vec4(0.); // encurtamento, viés da barra, bolsa, ondulação
uniform vec4 cloth_b : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 strip_a : source_color, color_conversion_disabled = vec4(0.); // distância da frente e das costas, inclinação e prega do meio
uniform vec4 strip_b : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 panel_shape : source_color, color_conversion_disabled = vec4(0.); // escala, comprimento, atraso do cós, alça
uniform vec4 axis_a : source_color, color_conversion_disabled = vec4(0.); // eixo da coxa no esqueleto posado, torção da barra
uniform vec4 axis_b : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 top_pull : source_color, color_conversion_disabled = vec4(0.); // eixo do tronco e tração da alça
uniform float band_width = .072;
uniform vec4 soak : source_color, color_conversion_disabled = vec4(0.); // sangue que desceu do cós, respingos, peito e semente do atleta
uniform sampler2D body_blood : hint_default_white, filter_linear_mipmap, repeat_enable; // o mesmo mapa da pele do tronco
uniform float blood_side = 1.;
uniform float sweat = 0.;
// Dobras medidas numa simulação de tecido. RG = inclinação em pé, BA = com o quadril dobrado.
uniform sampler2D folds_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
// R e G = altura do pano nas mesmas duas poses, B e A = quanta luz chega ao fundo da dobra.
uniform sampler2D folds_shade : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float folds_on = 0.;
uniform int art = 0; // 0 nenhuma, 1 camuflado, 2 camuflado digital, 3 tigrado, 4 respingo
uniform vec4 art_a : source_color, color_conversion_disabled;
uniform vec4 art_b : source_color, color_conversion_disabled;
uniform vec4 art_c : source_color, color_conversion_disabled;
uniform float art_seed = 0.;
// Patrocinadores: uma marca por linha da prancha. Cada valor é a largura da marca dividida pela altura.
uniform sampler2D brands : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 brand_size : source_color, color_conversion_disabled = vec3(0.);
uniform vec4 brand_ink : source_color, color_conversion_disabled = vec4(.95, .95, .95, 1.);
uniform vec4 side_ink : source_color, color_conversion_disabled = vec4(.95, .95, .95, 1.);
uniform vec4 band_ink : source_color, color_conversion_disabled = vec4(.95, .95, .95, 1.);
uniform int brand_slots = 0; // 1 lateral dos dois lados, 2 coxa, 4 quadril, 8 traseira, 16 cós
uniform bool under_shirt = false; // a camiseta de pano (shirt_3d.gd) cai por cima: o calção assenta na coxa até a barra dela
uniform sampler2D chest_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float chest_on = 0.; // estampa da frente da camiseta
uniform vec4 chest_ink : source_color, color_conversion_disabled = vec4(1.);
uniform float belted = 0.; // cinto de couro com fivela no lugar do elástico
uniform bool promo = false; // conjunto da ring girl: top esportivo com vivo e marca
uniform float polo = 0.; // camisa de gola do árbitro, por dentro da calça social com cinto
varying vec4 cc;
varying vec3 rest;
varying vec2 around;
varying float arm;
varying float rest_side;
varying float flanco; // de que lado do peito, com sinal, no molde: VERTEX já chega girado pela pose e espelhava a estampa
varying vec3 warp;
varying float weave_dark; // pano claro já devolve quase tudo: o brilho entra menos nele
varying float satin;

float ch(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float cn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(ch(i), ch(i + vec2(1., 0.)), f.x), mix(ch(i + vec2(0., 1.)), ch(i + vec2(1.)), f.x), f.y);
}

// O pesponto acompanha o molde. Se o passo do ponto ficar menor que
// dois pixels, a linha se funde em um fio contínuo de mesma luminosidade.
float lockstitch(float distance_to_edge, float along, float width) {
	float aa = max(.0001, fwidth(distance_to_edge));
	float line = 1. - smoothstep(.15 * width, width + aa * .54, abs(distance_to_edge));
	float resolve = 1. - smoothstep(.17,.50,fwidth(along));
	return line * (.72 + .28 * cos(TAU * along) * resolve) * min(1., 1.32 * width / aa);
}

float folds(float t, float ang, float side) {
	vec4 m = side > 0. ? cloth_a : cloth_b;
	float shift = 8. * m.y + 6. * m.w;
	float a = sin(ang * 3. + t * 9. + side + shift) * .5 + sin(ang * 7. - t * 5. + 2.4 * sin(t * 7. + side) + shift) * .32;
	return a + .3 * sin(ang * 2. - t * 21. + 1.7 * sin(ang * 5.));
}

// Vinco do calção: o pano puxa da virilha para a costura de fora e amassa na dobra do quadril. São
// cristas finas, com sombra no fundo, por cima da ondulação larga de `folds`.
float creases(float t, float ang, float side) {
	vec2 q = vec2(ang * .60 + side * 2.3, t * 5.2);
	float bend = cn(q * .8 + 3.);
	// Crista arredondada (1 - x²): com a ponta em bico a luz quebrava em degraus no pano.
	float a = 2. * cn(vec2(q.x * .9 + q.y * .55 + bend * 1.2, q.y * 1.15 - q.x * .9)) - 1.;
	float b = 2. * cn(vec2(q.x * 1.9 - q.y * .5, q.y * 2.1 + bend) + 7.) - 1.;
	a = 1. - a * a;
	b = 1. - b * b;
	// Perto do cós o elástico franze o pano em pregas curtas na vertical.
	float gather = sin(ang * 14. + side * 5. + 3. * cn(vec2(ang * 3., side))) * (1. - smoothstep(.0, .20, t));
	return a * a * a * 1.2 + b * b * b * .4 + gather * .25 - .62;
}

// Dobra de camisa solta: vincos em diagonal que nascem da axila e pregas que caem até a barra. O
// ruído anda pela distância até o meio do corpo e pela frente e costas, sem emenda na volta.
float drape(float t, vec2 dir) {
	vec2 q = vec2(dir.y * 1.7 + t * .9, dir.x * 1.3 + t * 1.1);
	float bend = cn(q * 1.4 + 5.);
	float fall = smoothstep(-.75, -.05, t);
	// Crista redonda: com o bico do valor absoluto o pano claro mostrava uma linha pontilhada no alto da dobra.
	float a = 2. * cn(vec2(q.x * 2.3 + bend * 1.6, t * mix(2.6, .9, fall) + dir.x * 1.8)) - 1.;
	float b = 2. * cn(vec2(dir.y * 4.6 - t * 1.2 + bend, dir.x * 3.6 + t * .8) + 11.) - 1.;
	a = 1.374 - sqrt(a * a + .14);
	b = 1.374 - sqrt(b * b + .14);
	return (a * a * 1.1 + b * b * .55 * (.4 + .6 * fall) - .62) * smoothstep(-1.0, -.55, t);
}

// Ruído em três dimensões sobre o molde parado: a estampa dá a volta na perna e passa do quadril para a
// coxa sem emenda. Sem seno, que perde precisão nas GPUs de celular.
float ch3(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}
float cn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3. - 2. * f);
	vec2 e = vec2(0., 1.);
	return mix(mix(mix(ch3(i), ch3(i + e.yxx), f.x), mix(ch3(i + e.xyx), ch3(i + e.yyx), f.x), f.y),
		mix(mix(ch3(i + e.xxy), ch3(i + e.yxy), f.x), mix(ch3(i + e.xyy), ch3(i + e.yyy), f.x), f.y), f.z);
}
float blot(vec3 p) { return cn3(p) * .64 + cn3(p * 2.17 + 5.3) * .25 + cn3(p * 4.6 + 1.7) * .11; }

// Posição no molde, em decímetros: a altura anda mais por unidade no tronco do que na coxa.
vec3 pattern_at(float t, vec2 xz) { return vec3(xz.x, t < 0. ? -5.4 * t : -4.18 * t, xz.y); }

vec3 all_over(vec3 col, vec3 p) {
	p += art_seed * vec3(7.3, 3.1, 5.7) + 40.;
	if (art == 2) p = (floor(p * 8.5) + .5) / 8.5;
	float aa = art == 2 ? .004 : clamp(length(fwidth(p)) * .55, .012, .12);
	if (art < 3) {
		vec3 q = p * vec3(1.35, 1.75, 1.35);
		q += .55 * vec3(cn3(p * 2.3), cn3(p * 2.1 + 9.), cn3(p * 2.2 + 17.));
		col = mix(col, art_a.rgb, smoothstep(.53 - aa, .53 + aa, blot(q)));
		col = mix(col, art_b.rgb, smoothstep(.575 - aa, .575 + aa, blot(q * 1.18 + 21.)));
		col = mix(col, art_c.rgb, smoothstep(.60 - aa, .60 + aa, blot(q * 1.42 + 47.)));
	} else if (art == 3) {
		// Listra de tigre: manchas compridas que atravessam a perna e afinam nas pontas.
		vec3 q = vec3(p.x * .75, p.y * 3.1 + .9 * cn3(p * vec3(1.6, .9, 1.6)) + .5 * p.z, p.z * .75);
		float s = cn3(q) * .72 + cn3(q * vec3(2.2, 1.5, 2.2) + 11.) * .28;
		col = mix(col, art_a.rgb, smoothstep(.47 - aa, .47 + aa, cn3(q * vec3(.8, .55, .8) + 31.)));
		col = mix(col, art_c.rgb, smoothstep(.545 - aa, .545 + aa, s));
	} else {
		// Respingo de tinta: gotas de tamanhos diferentes que rareiam para o cós.
		float dense = smoothstep(1.2, -3.2, p.y - 40. - art_seed * 3.1);
		float big = cn3(p * 3.1) * .7 + cn3(p * 7.3) * .3;
		float fine = cn3(p * 11.) * .8 + cn3(p * 19.) * .2;
		col = mix(col, art_a.rgb, smoothstep(aa, -aa, .80 - .20 * dense - big));
		col = mix(col, art_b.rgb, smoothstep(aa, -aa, .88 - .12 * dense - fine));
	}
	return col;
}

// O calção aberto numa folha: no meio a costura da frente, nas pontas o meio das costas. O eixo anda do meio do
// corpo até a coxa, e o desenho passa do quadril para a perna sem degrau. `lean` é o quanto o pano torceu.
vec4 sheet_at(vec2 mold, float t, float lean) {
	float leg = smoothstep(-.20, .34, t) * (1.10 + .4775 * max(t, 0.));
	vec2 q = vec2(mold.x - .17, abs(mold.y) - leg);
	float front = atan(leg, 1.06);
	float span = PI + front + atan(leg, .86);
	float turn = atan(q.y, q.x);
	if (turn < -1.5708) turn += TAU;
	float s = clamp((turn + lean + front) / span, 0., 1.);
	float tall = cut.x * 4.18 - cut.w * 5.4;
	float v = ((t < 0. ? t * 5.4 : t * 4.18) - cut.w * 5.4) / tall;
	// A volta do ângulo nas costas não pode entrar na conta do nível: a derivada sai da posição no molde.
	float near = max(.05, dot(q, q)) * span * 2.;
	vec2 page = vec2(textureSize(print_map, 0));
	vec2 dx = vec2((q.x * dFdx(q.y) - q.y * dFdx(q.x)) / near, dFdx(v)) * page;
	vec2 dy = vec2((q.x * dFdy(q.y) - q.y * dFdy(q.x)) / near, dFdy(v)) * page;
	float lod = clamp(.5 * log2(max(.0001, max(dot(dx, dx), dot(dy, dy)))) - .35, 0., 4.5);
	// Cada perna lê só a metade dela: ao longe, a cor de uma não vaza para a outra pela costura.
	float half_px = .5 * exp2(ceil(lod)) / page.x;
	return textureLod(print_map, vec2(.5 - sign(mold.y) * clamp(.5 * s, half_px, .5 - half_px), clamp(v, 0., 1.)), lod);
}

// Uma marca da prancha. `at` vai de -1 a 1 no comprimento e na altura da letra, com o topo dela em +1.
const float SHEET = 6.4;
float stitched(int row, vec2 at) {
	float k = brand_size[row];
	vec2 wide = vec2(length(vec2(dFdx(at.x), dFdy(at.x))) * k, length(vec2(dFdx(at.y), dFdy(at.y))));
	float lod = log2(max(1., 40. * max(wide.x, wide.y)));
	if (k < .1 || max(abs(at.x), abs(at.y)) > 1.) return 0.;
	return textureLod(brands, vec2((.5 + .5 * at.x) * min(1., k / SHEET), (float(row) + .5 - .47 * at.y) / 3.), lod).r;
}

// Os lugares que os patrocinadores ocupam de verdade: a lateral inteira da perna, a coxa acima da barra,
// a frente do quadril, a traseira e os lados do cós.
vec3 sponsors(vec2 cloth, float t, int part, float side, vec2 mold) {
	float girth = 1.02 + cut.y * .55;
	vec3 k = max(brand_size, vec3(.1));
	float tall = min(cut.y > .1 ? .80 : .56, (cut.x - .19) * 4.18 / k.x);
	vec2 at = vec2((cloth.y - cut.x * .5 - .035) * 4.18 / (.5 * tall * k.x), -side * (cloth.x - 1.46) * girth / (.5 * tall));
	float down = float(part == 1 && (brand_slots & 1) > 0) * stitched(0, at);
	tall = min(.44, 1.56 / k.y);
	at = vec2(-side * (cloth.x - .03) * girth / (.5 * tall * k.y), (cut.x - .156 - cloth.y) * 4.18 / (.5 * tall));
	float ink = float(part == 1 && side > 0. && (brand_slots & 2) > 0) * stitched(1, at);
	tall = min(.36, 1.24 / k.z);
	at = vec2(-side * (cloth.x - .40) * girth / (.5 * tall * k.z), (.165 - cloth.y) * 4.18 / (.5 * tall));
	ink = max(ink, float(part == 1 && side < 0. && (brand_slots & 4) > 0) * stitched(2, at));
	tall = min(.40, 1.76 / k.y);
	at = vec2(mold.y / (.5 * tall * k.y), (cut.w + band_width + .088 - t) * 5.3 / (.5 * tall));
	ink = max(ink, float(mold.x < -.2 && (brand_slots & 8) > 0) * stitched(1, at));
	tall = band_width * 5.4 * .60;
	at = vec2(-(abs(atan(mold.y, mold.x - .35)) - 1.04) * sign(mold.y) * 1.36 / (.5 * tall * k.x), (cut.w + band_width * .5 - t) * 5.4 / (.5 * tall));
	return vec3(ink, down, float(part == 0 && mold.x > -.6 && (brand_slots & 16) > 0) * stitched(0, at));
}

// Onde o pixel cai no mapa de dobras. O mapa foi tirado de um molde só; a cintura e a barra de cada
// corte são levadas para a cintura e a barra dele, e a dobra continua nascendo no cós e morrendo na bainha.
vec2 fold_axis(float t) { return vec2(t < 0. ? .17 - 1.2 * t : .17 + .28 * min(t, .5), .89 + .62 * max(t, 0.)); }
float fold_row(float t) {
	float s = t < 0. ? t * .145 / max(.03, -(cut.w + band_width)) : t;
	if (t > .20) s = .20 + (t - .20) * .745 / max(.08, cut.x - .20);
	return clamp((s + .205) / 1.15, .002, .998);
}

// O molde é normalizado entre cós e barra, independentemente do corte.
float braid(vec2 uv) {
	float d = 1.;
	if (panel == 1) {
		d = abs(uv.y - .28 - (uv.x - .09) * .747);
	} else if (panel == 2) {
		d = abs(abs(uv.x - .23 + .071 * (uv.y - .18)) - .05);
		d = max(d, abs(uv.y - .53) - .335);
	} else if (panel == 3) {
		float v = uv.y + .28 * abs(uv.x - .45) - .445;
		d = min(abs(v), abs(abs(v - .264) - .088));
	}
	d = max(d, abs(uv.x - .47) - .41);
	float aa = min(.05, fwidth(d));
	return 1. - smoothstep(.009, .018 + aa * .55, d);
}

// Pregas verticais do pano solto, presas ao quadril. A torção da
// perna inclina as fibras e deixa o lado comprimido acumular tecido.
float bias_fold(float ang, float t, float side) {
	vec4 m = side > 0. ? cloth_a : cloth_b;
	float bend = t * (2.04 + m.y * 6.) + 1.23 * m.w;
	float count = floor(8. * textile.z + .5);
	float q = count * ang + side * 1.78 + bend + 1.42 * sin(3. * ang - 2.6 * t);
	float wave = sin(q) + .42 * sin(2. * q - .82);
	return wave * (.73 + .27 * cos(3. * ang - t * 6.));
}

// A flexão é relativa ao tronco, inclusive na guarda no chão. A roupa
// do estúdio não recebe eixos de movimento e conserva o molde neutro.
float flexion(vec4 axis) {
	if (dot(axis.xyz,axis.xyz) < .5) return 0.;
	return smoothstep(-.78, .37, dot(axis.xyz, top_pull.xyz));
}

// A bainha acompanha a coxa em vez de transladar a peça inteira por
// dentro da perna. O mesmo contorno guia o volume, o pesponto e o bordado.
float hem_at(float ang, float side) {
	float outside = abs(ang - 1.5708);
	float hem = cut.x - cut.z * .35 * (1. - smoothstep(.0, .55, outside));
	if (!fight_kit) return hem + .012 * sin(ang * 2.);
	vec4 motion = side > 0. ? cloth_a : cloth_b;
	vec4 axis = side > 0. ? axis_a : axis_b;
	float loose = smoothstep(.024, .125, cut.y);
	float front = cos(ang);
	float lift = motion.x + front * motion.y + .26 * sin(ang) * axis.w;
	if (!boxing_kit) {
		vec4 strip = side > 0. ? strip_a : strip_b;
		// O viés da frente aponta para o joelho quando o da traseira
		// sobe. A prega do meio devolve a tensão com atraso.
		lift -= 1.51 * front * strip.z + .41 * sin(ang) * strip.w;
	}
	lift += motion.w * .42 * sin(4. * ang + side);
	lift += flexion(axis) * (.07 + .08 * front);
	float rise = clamp(.43 * lift, -.026, .104) * (.14 + .86 * loose);
	return hem - rise - .013 * front * loose + .004 * sin(2. * ang);
}

float trouser_ease(vec4 c, vec2 radial) {
	vec4 m = c.w > 0. ? cloth_a : cloth_b;
	vec4 axis = c.w > 0. ? axis_a : axis_b;
	float flex = flexion(axis);
	float loose = smoothstep(.024, .125, cut.y);
	float hem = hem_at(c.z, c.w);
	float fall = clamp(c.y / max(.08, hem), 0., 1.);
	float free = smoothstep(.025, .97, fall);
	float outer = smoothstep(-.94, .04, radial.y);
	// Limitar o volume entre as pernas e junto à dobra do quadril.
	float room = (.19 + .81 * outer) * (1. - flex * .53 * (1. - free));
	float flare = cut.y * (.105 + .895 * free);
	float crease = .114 * folds(c.y, c.z, c.w) + .127 * bias_fold(c.z,c.y,c.w);
	float wave = sin(4. * c.z + 7.75 * fall + 12. * m.y);
	float ripple = m.w * wave * .67 + .28 * axis.w * radial.x;
	float pocket = m.z * sin(3.14159 * fall);
	float gain = smoothstep(.025, .46, fall) * loose;
	float relief = cut.y * crease + .54 * pocket * textile.w + free * ripple / textile.x;
	// A aba comprida pende por gravidade. Quando o joelho ergue, a
	// parte voltada para o chão abre, com menos ar no tecido respirável.
	float down = -axis.y;
	float swing = sqrt(max(.0,1. - down*down)) * step(.5, dot(axis.xyz,axis.xyz));
	relief += cut.y * .41 * swing * free * textile.w * (.27 - radial.x);
	float cap = 1.30 * cut.y;
	if (!boxing_kit) {
		vec4 strip = c.w > 0. ? strip_a : strip_b;
		float gap = mix(strip.y, strip.x, .5 + .5 * radial.x);
		// A dobra nasce perto do quadril e afrouxa junto à barra.
		// Não deixar a inércia abrir o contorno inteiro como uma saia.
		float pleat = strip.w * radial.x * (1. - free);
		relief += 1.12 * free * gap + .76 * pleat;
		// O viés interno desce mais reto. Na frente só a área entre
		// a virilha e a lateral levanta quando a coxa flexiona.
		float anchor = radial.y + .50 - 1.9 * fall;
		relief += cut.y * (.14 + .23*flex) * radial.x * anchor * exp2(-4. * anchor*anchor);
		cap = cut.y * (1.22 - .14 * free);
		flare *= 1. - .24 * free;
		// O painel abre nas duas bordas da fenda.
		float flap = smoothstep(.53,.99,fall) * smoothstep(.48,.92,radial.y);
		relief += flap * (.012 + .048*flex + .42*abs(axis.w)) * smoothstep(.04,.19,cut.z);
	}
	float slack = clamp(flare + gain * relief, .018 * cut.y, cap);
	// A costura dupla arredonda a saída. A malha de compressão já
	// vem com espessura do molde, sem a bolsa de ar do tecido solto.
	float lip = 1. - smoothstep(.0, .064, abs(hem - c.y - .023));
	float quad = (1. - loose) * smoothstep(.12,.43,c.y) * smoothstep(-.2,.83,radial.x);
	return .017 + room * slack + .012 * lip + .023 * flex * (1. - free) + .024 * quad;
}

// Coordenadas do tecido relaxado. Aplicadas também ao nome, ao painel e
// à costura. A estampa não desliza na coxa quando a bainha sobe ou torce.
vec2 cloth_uv(float ang, float t, float side, float hem) {
	if (!fight_kit) return vec2(ang,t);
	vec4 edge = side > 0. ? strip_a : strip_b;
	vec4 motion = side > 0. ? cloth_a : cloth_b;
	float loose = smoothstep(.024,.125,cut.y);
	float u = clamp(t / max(.10,hem),0.,1.);
	float mid = 4. * u * (1. - u) * loose;
	float fold = bias_fold(ang,t,side);
	float pull = clamp(.69 * edge.w + .52 * motion.y + .029 * fold,-.134,.134);
	float wrinkle = (.014 * fold + .24 * edge.z * cos(ang)) * mid;
	return vec2(ang - pull * mid, t + (cut.x - hem) * u + wrinkle);
}

void vertex() {
	cc = CUSTOM0;
	arm = cc.x > 1.5 && cc.x < 2.5 ? 1. : 0.;
	if (arm > .5) cc.x = 0.;
	around = vec2(cos(cc.z), sin(cc.z));
	rest = VERTEX;
	rest_side = COLOR.a * 2.;
	flanco = rest_side * sign(cc.w);
	float push = .035;
	if (cc.x > 2.5) {
		push = .014 + .008 * (1. - smoothstep(.0,.041,abs(cc.y - liner_end + .025)));
	} else if (cc.x > .5) {
		vec4 m = cc.w > 0. ? cloth_a : cloth_b;
		float t = clamp(cc.y / max(.05, cut.x), 0., 1.4);
		if (fight_kit) {
			push = cc.y < 1.13 ? trouser_ease(cc,around) : .0;
		} else if (cc.y < 1.9) {
			float free = smoothstep(.05, 1., t);
			push += cut.y * (.18 + .82 * free);
			push += folds(cc.y, cc.z, cc.w) * .055 * min(1., cut.y * 4.) * smoothstep(.0, .5, t);
			push += (m.z * .6 + abs(m.w) * .35) * free * min(1., cut.y * 3.);
		} else {
			push = .05;
		}
	} else if (arm < .5) {
		push += cc.y > cut.w ? cut.y * .20 * smoothstep(cut.w, .1, cc.y) : 0.;
		if (upper.x > .5 && upper.x < 1.5) {
			// Espessura da alça que passa sobre a clavícula.
			push += .026 * smoothstep(.69,.88,-cc.y);
			// Espessura do forro frontal. Mantém o tecido sobre o busto
			// inclusive na rotação do braço em guarda, sem levantar a alça.
			float cup = smoothstep(.457,.571,-cc.y) * (1. - smoothstep(.725,.82,-cc.y))
				* smoothstep(.04,.72,around.x);
			if (fight_kit && !boxing_kit) {
				// A malha comprime o tórax e encontra a pele no ombro.
				// A alça assenta no trapézio. Reduzir o afastamento
				// junto à nuca impede que a costura flutue no perfil.
				float shoulder = smoothstep(.78,.91,-cc.y) * (1.-smoothstep(.03,.60,around.x));
				push = .027 - .006 * smoothstep(.74,.92,-cc.y) - .008 * shoulder;
				// O elástico é dobrado, com um breve rebaixo na emenda.
				float underband = 1. - smoothstep(.503,.532,-cc.y);
				push += .013 * underband;
			}
			push += .051 * cup;
		}
		if (polo > .5) {
			// Cinto por fora do passante, camisa enfiada logo acima dele.
			push += .012 * smoothstep(cut.w - .02, cut.w + .01, cc.y) * (1. - smoothstep(cut.w + .085, cut.w + .12, cc.y));
		}
		if (upper.x > 1.5) push += upper.z * (polo > .5 ? mix(1., .42, smoothstep(cut.w - .30, cut.w, cc.y)) : 1.) * (.45 + .4 * smoothstep(-.7, -.2, cc.y)) + .05 * drape(cc.y, vec2(rest_side * sign(around.y) * .6, around.x)) * min(1., upper.z * 5.);
	} else {
		push += upper.z * (.35 + .5 * smoothstep(0., upper.y, cc.y)) + .035 * drape(cc.y * .8, around) * min(1., upper.z * 5.);
	}
	if (fight_kit && arm < .5 && cc.x < .5) {
		// O elástico assenta junto ao abdome, dobra sobre si e só
		// libera tecido abaixo da faixa. O top conserva seu molde.
		float q = cc.y - cut.w;
		float belt = .013 + .022 * smoothstep(.0, .049, q);
		float seat = .016 + .161 * cut.y;
		// O vivo do cós e as duas abas da tira de fechamento entram
		// na silhueta. A folga só volta depois da segunda costura.
		float closure = smoothstep(.48,.97,around.x) * (1. - smoothstep(.38,.56,rest_side));
		belt += .012 * closure + .013 * (1. - smoothstep(.01,.048,abs(q - band_width)));
		seat += cut.y * .136 * smoothstep(.1,.7,abs(around.y)) * (1. - smoothstep(.04,.26,cc.y));
		if (!boxing_kit) {
			// A lateral acompanha a depressão do quadril. A aba frontal
			// conserva a espessura das duas camadas por cima da etiqueta.
			belt -= (.069 - .039 * closure) * (1. - smoothstep(-.009,.055,q));
		}
		push = mix(push, mix(belt,seat,smoothstep(band_width,band_width+.103,q)),smoothstep(-.15,-.04,q));
	}
	// Por baixo da camiseta o calção assenta no corpo e volta a abrir depois da barra dela. O molde da coxa já nasce a quatro
	// milímetros da pele: mais fundo que isso a coxa apareceria através do pano.
	if (under_shirt) push = min(push, cc.x > .5 ? mix(mix(-.015, .12, smoothstep(.05, .45, cc.y)), push, smoothstep(.45, .80, cc.y)) : -.05);
	VERTEX += NORMAL * push * dm;
	visibility = contact_visibility((MODEL_MATRIX * vec4(VERTEX,1.)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	// O triângulo da axila mistura tronco (0) e braço: o braço vai para o lado negativo.
	int part = arm > .02 ? 2 : int(cc.x + .5);
	if (polo > .5 && part == 1 && cc.y < cut.w) part = 0;
	float t = part == 2 ? max(cc.y, 0.) : cc.y;
	// Entre o quadril e a coxa o triângulo mistura as duas medidas: ali é só pano, sem barra nem furo.
	if (part == 1 && cc.x < .996 && !fight_kit) t = min(t, .08);
	float ang_z = atan(around.y, around.x);
	float out_a = abs(ang_z - 1.5708);
	vec3 col = main_c.rgb;
	float aa = fwidth(t) + .0005;
	float rough = fabric.x;
	float seam = 0.;
	float h = 0.;
	float cr = 0.;
	float pleats = 0.;
	float grain = 0.;
	float band_light = 0.;
	float stitch = 0.;
	float crease_light = 0.;
	float tension_h = 0.;
	float mesh_panel = 0.;
	float facing_tape = 0.;
	float tape_relief = 0.;
	float transfer = 0.;
	vec2 yarn = vec2(ang_z * 1.36, t * 5.4);
	vec2 sewn = vec2(ang_z, t);
	vec4 painted = vec4(0.);
	if (part == 3) {
		// Forro elástico do modelo duplo. A aba exterior levanta e
		// descobre esta camada, presa à coxa e com bainha própria.
		float edge = liner_end - t;
		if (edge < .0) discard;
		float arc = out_a - .39 + .24 * sin(t * 4.2);
		float rail = min(abs(edge - .019),abs(edge - .034));
		float joint = lockstitch(arc, t * 117., .019);
		stitch = max(lockstitch(rail,ang_z*24.,.0035), joint);
		float lip = 1. - smoothstep(.036,.052,edge);
		col = mix(liner.rgb, trim_c.rgb, .11 * lip);
		float under = 1. - smoothstep(-.01,.066,t - hem_at(ang_z,cc.w));
		col *= (.89 + .17*lip - .37*under);
		tension_h = -.17 * joint + .108 * lip;
		rough = .62;
	} else if (part == 1) {
		if (shoes && t > 1.93) {
			col = shoe_c.rgb;
			rough = .38;
		} else {
			float hem = hem_at(ang_z, cc.w);
			if (t > hem && cc.x > .996) discard;
			// A abertura começa na própria costura e se alarga com a
			// flexão. A fita percorre a borda vertical e a curva da barra.
			float slit = 0.;
			if (cut.z > .1 && cc.x > .996) {
				vec4 axis = cc.w > 0. ? axis_a : axis_b;
				float opening = .088 + .104*flexion(axis) + .49*abs(axis.w);
				slit = opening * smoothstep(hem - cut.z * .5, hem, t);
				if (out_a < slit) discard;
			}
			vec2 cloth = cloth_uv(ang_z, t, cc.w, hem);
			// A linha do quadril fica fixa. Soltar o painel aos poucos
			// evita uma quebra na derivada do mapa de dobras.
			if (fight_kit) cloth = mix(vec2(ang_z,t),cloth,smoothstep(.5,.996,cc.x));
			sewn = cloth;
			if (art > 0) col = all_over(col, pattern_at(cloth.y, UV));
			if (print_color) {
				painted = sheet_at(UV, cloth.y, cloth.x - ang_z);
				col = col * (1. - painted.a) + painted.rgb;
			}
			out_a = abs(cloth.x - 1.5708);
			float lateral = boxing_kit ? .29 + .042 * sin(5. * t) : .16;
			if (!fight_kit) {
				float stripe = 1. - smoothstep(lateral, lateral + fwidth(around.x) + fwidth(around.y), out_a);
				col = mix(col, trim_c.rgb, stripe * fabric.z);
				if (cc.x >= .996) seam = 1. - smoothstep(.0, .02, abs(out_a - lateral - .01));
			}
			if (fabric.w > .5) {
				float ang = abs(cloth.x) / 1.9;
				// A sublimação é uma peça única na face externa da perna.
				// Espelhar no centro cortava metade do desenho e duplicava
				// o restante, inclusive em letras e motivos assimétricos.
				float u = fight_kit ? clamp((cloth.x + .58) / 2.15, .0, 1.) : clamp(1. - abs(ang - .5), .0, 1.);
				float v = fight_kit ? (cloth.y - .043) / max(.22,cut.x-.051) : (cloth.y+.16)/(cut.x+.16);
				float k = texture(print_map,vec2(u,clamp(v,.0,1.))).r;
				float border = fight_kit ? smoothstep(.50,.87,cc.x) * smoothstep(-.56,-.23,cloth.x) : 1.;
				if (fight_kit && (cc.w < .0 || (patch && !boxing_kit))) {
					float distance_to_patch = cc.w < .0 ? abs(cloth.x-.065) : abs(cloth.x+.086);
					float pad = cc.w < .0 ? .26 : .51;
					border *= 1. - (1.-smoothstep(pad,pad+.24,distance_to_patch)) * smoothstep(cut.x-.287,cut.x-.19,cloth.y);
				}
				col = mix(col, thread.rgb, border * k * (1. - smoothstep(.95, 1.15, ang)));
			}
			float edge = hem - t;
			if (slit > .0) edge = min(edge, .21 * (abs(ang_z - 1.5708) - slit) + .058 * (1. - smoothstep(.0,.023,slit)));
			float cuff = fight_kit ? mix(.012,.025,smoothstep(.024,.125,cut.y)) : .028;
			col = mix(col, trim_c.rgb, (1. - smoothstep(cuff, cuff + aa, edge)) * (fight_kit ? 1. : step(.02, cut.y)));
			seam = max(seam, 1. - smoothstep(.0, .006, abs(edge - .036)));
			if (fight_kit) {
				float apron = smoothstep(.04, .14, t) * smoothstep(.0, .065, edge);
				float topstitch = 1. - smoothstep(.009, .015 + aa, abs(edge - .052));
				if (panel != 0) {
					vec2 uv = vec2(.5 + (cloth.x - .67) / 2.06, (cloth.y + .04) / ((boxing_kit ? hem : cut.x) + .04));
					float ink = braid(uv) * apron;
					col = mix(col, piping.rgb, ink);
				}
				if (binding || boxing_kit) {
					col = mix(col, piping.rgb, topstitch * .91);
				}
				seam = max(seam, (1. - smoothstep(.002, .009 + aa, abs(edge - .068))) * .6);
			}
			h = folds(t, ang_z, cc.w) * smoothstep(.09, .26, t);
			if (boxing_kit) {
				float pleat = sin(ang_z * 11. + t * 3. + h * 1.3);
				float ribbon = sin(ang_z*19. + 2.*sin(ang_z*4.) + 2.*t + h*.73);
				h += (pleat*.27 + ribbon*.18)*smoothstep(.02,.21,t);
				col *= 1. + .082 * h;
			}
			// Pano justo (sunga, vale-tudo) quase não amassa; o calção largo amassa de verdade.
			cr = creases(t, ang_z, cc.w) * min(1., cut.y * 4.) * smoothstep(.02, .12, t) * (1. - smoothstep(hem - .10, hem, t));
			if (fight_kit) {
				// O quadril comprime a frente da perna. O vinco parte de
				// dentro, se abre na lateral e levanta com a barra do calção.
				vec4 motion = cc.w > 0. ? cloth_a : cloth_b;
				float loose = smoothstep(.024,.27,cut.y);
				float bend = flexion(cc.w > 0. ? axis_a : axis_b);
				float load = clamp(.23 + .46 * bend + 3.50 * motion.x + 2.2 * abs(motion.y),.09,1.);
				float curve = cloth.y - .124 - .123 * around.y - .095 * around.y * around.y + motion.y * .56;
				float spread = .041 + .040 * (1. + around.y);
				float fall = t / max(hem,.08);
				grain = bias_fold(ang_z,t,cc.w) * smoothstep(.018,.32,fall) * loose;
				// A malha elástica tensiona por cima do quadríceps. A lateral
				// recebe uma costura plana que acompanha a curva da perna.
				float join_line = abs(cloth.x - .817 - .382 * sin(fall * 2.8));
				float strip = (1. - smoothstep(.017,.026 + aa,join_line)) * (1. - loose) * smoothstep(.06,.14,t);
				float facing = smoothstep(-.13,.94,around.x);
				col *= 1. - strip * .34 + .063 * (1. - loose) * facing * smoothstep(.51,.99,cc.x);
				seam = max(seam, .56 * strip);
				h *= .10 + .52 * loose;
				cr *= .33 + .32 * loose;
				float v = curve / spread;
				float fold = v * exp2(-1.39 * v * v);
				float v2 = (curve - .085 + .047 * around.y + motion.w) / (spread * .58);
				fold += .61 * v2 * exp2(-1.25 * v2 * v2);
				float weight = smoothstep(.01,.100,t) * (1. - smoothstep(.36,.63,t)) * smoothstep(-.38,.70,around.x);
				pleats = fold * weight * (.57 + .83 * load) * (.39 + .65 * loose);
				float hemline = smoothstep(.047,.123,edge) * (1. - smoothstep(.133,.32,edge));
				pleats += .135 * loose * hemline * sin(13. * ang_z + 19. * t + 6. * h);
				if (!boxing_kit) {
					// Dois pontos de aperto na virilha puxam o tecido ao longo
					// do viés. A dobra abre e perde altura em direção à coxa.
					float u = cloth.x + .88;
					float arc = .133 + u * (.152 - .055*u) + .05*motion.y;
					float d = (cloth.y - arc) / (.021 + .008*clamp(u,0.,1.));
					float d2 = (cloth.y - arc - .058 - .067*u) / .031;
					float relief = d*exp2(-1.7*d*d) + .68*d2*exp2(-1.63*d2*d2);
					float pull = smoothstep(-.07,.30,u) * (1. - smoothstep(.44,1.63,u));
					crease_light = relief * pull * smoothstep(.032,.11,edge) * (.37+.58*loose) * (.74+.5*load);
					yarn = vec2(cloth.x*.95, cloth.y*4.18);
					// Bainha dobrada por dentro. Dois pespontos prendem a
					// volta, com uma borda arredondada entre eles.
					float rail = edge - cuff - .012;
					float hem_line = lockstitch(abs(rail) - .008, cloth.x * 24., .0038);
					float binding_h = 1. - smoothstep(.003,.019 + aa,abs(rail));
					stitch = hem_line * smoothstep(.974,.999,cc.x);
					facing_tape = 1. - smoothstep(cuff,cuff+.02,edge);
					crease_light += .104 * binding_h - .163 * (1. - smoothstep(.0,.011+aa,edge));
					// A costura dobra menos que o vão livre do painel.
					float bound = smoothstep(.014,.090,edge) * smoothstep(.015,.118,abs(out_a-lateral));
					vec4 strips = cc.w > 0. ? strip_a : strip_b;
					float drag = strips.w;
					grain *= .58 + .42 * bound;
					pleats += 1.63 * drag * loose * bound * sin(4. * ang_z + 17. * cloth.y);
					// Feixe de pregas da virilha. Cada vinco abre na coxa e
					// acaba antes do debrum. A distância é no molde do bordado.
					float route = cloth.y - .25 + .086*cloth.x - .061*cloth.x*cloth.x;
					route += motion.y * .37 + .023*grain;
					float width = .025 + .018*clamp(u,.0,1.) + .52*aa;
					float a = route / width;
					float b = (route-.098-.036*u) / (width*.78);
					float c = (route+.101-.054*u) / (width*.59);
					float falloff = smoothstep(-1.11,-.64,cloth.x)*(1. - smoothstep(.12,1.18,cloth.x));
					float stress = (.19 + .81*loose) * (.68+.47*load) * falloff * bound;
					tension_h = stress*(exp2(-1.61*a*a) + .68*exp2(-1.47*b*b) + .63*exp2(-1.59*c*c));
					tension_h += .089 * binding_h - .068 * stitch;
					crease_light -= stress*(.47*exp2(-2.42*(a-.95)*(a-.95)) + .31*exp2(-1.98*(b-.86)*(b-.86)) + .26*exp2(-2.25*(c-.82)*(c-.82)));
					// A dobra do painel dianteiro segue a diagonal até a fenda.
					float dart = cloth.x - 1.27 + .29 * fall;
					float side_panel = loose * bound * smoothstep(.04,.14,t);
					stitch = max(stitch, lockstitch(dart, cloth.y * 111., .018) * side_panel);
					seam = max(seam,(1. - smoothstep(.022,.046+aa,abs(dart+.033))) * .38 * side_panel);
					col *= 1. - .087*loose*bound*smoothstep(.0,.06,dart);
					// A barra dobrada encolhe com a costura. A ondulação curta
					// sobe pelo painel e muda de viés quando a coxa freia.
					float diagonal = cloth.x * 14. + 5.6*strips.z + 1.3*grain;
					float tuck = edge - .052 + (.013 + .11*drag)*sin(diagonal);
					float pin = 1. - smoothstep(.0,.034+aa,abs(tuck));
					float turn = smoothstep(.028,.062,edge) * (1.-smoothstep(.065,.21,edge));
					float snag = turn * loose * sin(diagonal + edge*(12.+32.*motion.y));
					tape_relief = (.112 * pin + .148 * snag - .085 * hem_line) * smoothstep(.90,.998,cc.x);
					col *= 1. + .107*snag - .105*pin;
					// Bainha lateral termo-selada e pontos de parada em cada
					// abertura. O arremate dá espessura à ponta da fenda.
					float tab = smoothstep(.09,.26,cut.z) * (1.-smoothstep(.03,.089,out_a));
					float end_slit = tab * (1. - smoothstep(.003,.015+aa,abs(t-hem+.5*cut.z)));
					stitch = max(stitch,end_slit);
					tape_relief += .193 * end_slit;
				}
				// A luz atravessa menos pano no fundo da bainha dobrada.
				col *= 1. - .123 * (1. - smoothstep(.0,.046,edge));
			}
			// Bandeira e sobrenome na frente da coxa.
			float stamp = fight_kit ? cut.x - .151 : cut.x - .125;
			float wrap = mix(.48,.61,smoothstep(.4,.78,cut.x));
			vec2 bp = vec2((cloth.x + .074) / wrap, (cloth.y - stamp) / .071);
			if (cc.w > 0. && !boxing_kit && abs(bp.x) < 1. && abs(bp.y) < 1.) {
				vec4 b = texture(badge, vec2(.5 - .5 * bp.x, .5 + .5 * bp.y));
				col = mix(col, b.rgb, b.a);
				transfer = b.a;
			}
			if (fight_kit && !plain && cc.w < .0) {
				vec2 mark = vec2((cloth.x-.063)/.209,(cloth.y-stamp)/.071);
				if (max(abs(mark.x),abs(mark.y)) < 1.) {
					vec4 ink = texture(emblem,vec2(.5 + .25*mark.x,.641 + .304*mark.y));
					col = mix(col,ink.rgb,ink.a);
					transfer = ink.a;
					tension_h += .069 * ink.a;
				}
			}
		}
	} else if (part == 0) {
		// Na virilha o triângulo mistura tronco e coxa: ali só existe o pano liso.
		// Na roupa de luta, o recorte é contínuo até a altura do
		// quadril. Só a camisa termina na troca de domínio dos ossos.
		bool join = cc.x > .004 && !fight_kit && t > cut.w;
		bool lower = t > cut.w || join;
		if (!lower) {
			if (upper.x < .5) discard;
			float y = -t;
			if (upper.x < 1.5) {
				// Top de luta: faixa no peito e alças largas até o ombro.
				bool sport = (fight_kit && !boxing_kit) || promo;
				float z = rest_side;
				float rim = 0.;
				float neckline = .74 + .06 * smoothstep(.2, .7, z);
				float drape_out = .224 * smoothstep(.74,.984,y);
				float border = abs(z - .798 - drape_out) - .254;
				float strap = 1. - smoothstep(-.025,.025,border);
				float dart = z - 1.06 + .16*smoothstep(.57,.72,y);
				if (sport) {
					// Decote redondo e cava sob o braço. As distâncias e o
					// pesponto permanecem no molde ao levantar os braços.
					float inner = .719 + .162 * z * z;
					float outer = .846 - .235 * smoothstep(.99,1.63,z);
					float strut = .179 + .039 * smoothstep(.75,.94,y);
					border = abs(z - .897 - .12 * drape_out) - strut;
					neckline = min(inner,outer);
					strap = 1. - smoothstep(-.024,.024,border);
					// Arredondar a junção entre a alça e o bojo.
					float gap = y - neckline;
					rim = min(gap,border*.24) - .011 * (1. - smoothstep(.0,.029,abs(gap-border*.24)));
					// Nas costas as alças se encontram entre as escápulas.
					float back = smoothstep(.10,.61,-around.x);
					float shoulder = .54 + .57 * smoothstep(.77,.926,y);
					float bridge = shoulder + 1.31 * (1. - smoothstep(.56,.806,y));
					// No topo a costura segue a mesma faixa do painel
					// da frente. Abaixo, abre espaço entre as escápulas.
					float cap = smoothstep(.881,.98,y);
					float rear = mix(max(y-.98,(z-bridge)*.22),border*.24,cap);
					rim = mix(rim,rear,back);
					if (y < .475 || rim > 0. || COLOR.b < .824) discard;
					stitch = max(lockstitch(rim + .014, yarn.x * 22. + yarn.y * 19., .0037),
						lockstitch(y - .486, yarn.x * 23., .0033));
					crease_light = -.12 * (1. - smoothstep(.0,.014,abs(rim+.009)));
					// Costura da faixa de sustentação e painel lateral.
					float side_panel = smoothstep(.065,.25,abs(around.y))*smoothstep(.50,.57,y);
					stitch = max(stitch,lockstitch(dart, y*127., .011) * side_panel);
					crease_light -= .14 * smoothstep(.0,.042,dart) * side_panel;
					// A tração sob a cava cria dobras curtas que somem antes
					// do centro do top e se deslocam com o movimento do braço.
					float lift = .134 * (cc.w > 0. ? panel_shape.w : top_pull.w) * smoothstep(.58,1.50,z);
					float path = y - .541 - .044*z - .017*sin(3.*z) - lift;
					float side_pull = smoothstep(.38,1.11,z) * (1.-smoothstep(.07,.16,abs(path)));
					float ridges = sin(126.*path + .91*cos(z*7.)) * (.045 + .019*sin(234.*path));
					tension_h = ridges * side_pull;
					crease_light += 1.64 * tension_h;
					yarn = vec2(z, y*5.4);
				} else if (y < .475 || (y > neckline && strap < .5) || COLOR.b < .758) discard;
				float binding_width = (1. - smoothstep(.011,.040,abs(border))) * smoothstep(.734,.813,y);
				seam = .67 * binding_width;
				col = top_c.rgb;
				if (y < .51) col = trim_c.rgb;
				if (promo) {
					// Dois vivos embaixo do busto, com o painel escuro entre eles, e a marca do lado do peito.
					float wave = y - .050 * exp2(-3.2 * z * z) * step(0., around.x);
					col = mix(top_c.rgb, trim_c.rgb, 1. - smoothstep(.008, .010 + aa, abs(y - .492)));
					col = mix(col, trim_c.rgb, 1. - smoothstep(.006, .008 + aa, abs(wave - .552)));
					col *= 1. - .30 * step(y, .552) * step(.500, y) * step(wave, .546);
					vec2 mark = vec2((.62 + flanco) / .34, (y - .690) / .034);
					if (around.x > 0. && max(abs(mark.x), abs(mark.y)) < 1.) {
						vec4 ink = texture(emblem, vec2(.5 + .5 * mark.x * .92, .160 - .130 * mark.y));
						col = mix(col, trim_c.rgb, ink.a);
					}
					col = mix(trim_c.rgb, col, smoothstep(.011, .014 + aa * .6, abs(rim)));
				}
				if (fight_kit) {
					float bra = min(abs(y - .518), abs(y - neckline + .02) * (1. + 18. * strap));
					if (!boxing_kit) {
						// O painel sob o braço é de malha respirável. A alça
						// e a faixa de compressão têm o próprio sentido de fio.
						yarn.x = atan(abs(UV.y),UV.x-.10) * 1.46;
						float panel_side = smoothstep(.53,.558,y) * (1.-smoothstep(.68,.765,y));
						float joint = 1. - smoothstep(.006,.037+fwidth(dart),abs(dart));
						mesh_panel = smoothstep(.01,.04,dart) * panel_side;
						band_light = 1. - smoothstep(.504,.527,y);
						facing_tape = max(band_light,1. - smoothstep(.013,.022,-rim));
						float hem = 1. - smoothstep(.0,.011+aa,abs(y-.510));
						tension_h += .062*facing_tape - .075*hem - .094*joint*panel_side;
						col = mix(col,trim_c.rgb, .24*mesh_panel);
						col *= 1. - .19 * joint * panel_side - .181 * hem;
						bra = min(abs(y - .518), abs(rim + .008));
					}
					float piping_edge = 1. - smoothstep(.003, .007 + aa * .59, bra);
					col = mix(col, binding ? piping.rgb : trim_c.rgb, .89 * piping_edge);
					seam = max(seam, 1. - smoothstep(.0, .006 + aa, abs(y - .535)));
				}
				h = (fight_kit && !boxing_kit ? .078 : .25) * sin(ang_z * 9. + t * 30.);
			} else {
				float gola = .86;
				if (COLOR.b < gola) discard;
				col = top_c.rgb;
				if (polo > .5) { if (y > .8) col *= .62 + .38 * smoothstep(.0, .06, COLOR.b - gola); }
				else if (COLOR.b < gola + mix(.05, .10, step(0., around.x))) { col = trim_c.rgb; seam = 1. - smoothstep(.0, .015, abs(COLOR.b - gola - mix(.045, .09, step(0., around.x)))); }
				rough = .9;
				if (upper.w > .5 && around.x > 0.) {
					// Paletó aberto no peito: camisa branca, gravata e a dobra da lapela.
					float side = abs(rest_side);
					float open = .49 * smoothstep(.35, .94, y);
					float lapel_margin = side - open;
					float flap = smoothstep(.28,.54,y) * (.22 + .092*smoothstep(.63,.72,y) - .135*smoothstep(.728,.76,y));
					if (side < open) {
						col = vec3(.69,.72,.77) * (.80+.20*smoothstep(.0,.09,-lapel_margin));
						float bow = abs(y-.819) - min(.044,.018+side*.096);
						if (bow < .0 && side < .266) col = trim_c.rgb * .75 + vec3(.012);
						if (side < .027 && abs(fract(y*16.)-.5)<.14) col *= .24;
					} else if (lapel_margin < flap) {
						col = top_c.rgb*.53+vec3(.013,.017,.024);
						rough = .38;
					}
					float square = rest_side*sign(around.y)-.73;
					if (abs(square)<.15 && y>.609 && y<.63+.044*(1.-abs(square)*6.)) col = vec3(.68,.48,.24);
					seam = 1.-smoothstep(.0,.027,min(abs(lapel_margin),abs(lapel_margin-flap)));
				}
				// Camiseta lisa: o recorte raglã parava no meio do peito e deixava um serrilhado na manga.
				if (upper.z > .175 && upper.w < .5) rough = .88;
				if (chest_on > .5 && around.x > 0.) {
					// Serigrafia: acompanha a dobra e deixa um pouco da trama aparecer.
					vec2 at = vec2(flanco / 1.34, (y - .600) / .248);
					if (max(abs(at.x), abs(at.y)) < 1.) {
						float k = texture(chest_map, vec2(.5 - .5 * at.x, .5 - .5 * at.y)).r;
						col = mix(col, chest_ink.rgb, k * .92);
						rough = mix(rough, .62, k);
					}
				}
				if (lettered) {
					float across = flanco;
					bool back = around.x < 0.;
					vec2 bp = back ? vec2(across / 1.85, (y - .690) / .155) : chest_on > .5 ? vec2(2.) : vec2((-.72 - across) / .46, (y - .72) / .035);
					if (abs(bp.x) < 1. && abs(bp.y) < 1.) {
						vec4 b = texture(badge, vec2(.5 + .5 * bp.x, .5 - .5 * bp.y));
						col = mix(col, b.rgb, b.a);
					}
				}
				if (polo > .5) {
					// A gola é uma peça à parte (`staff_collar_3d.gd`). Aqui fica só a sombra dela na camisa.
					float side = rest_side;
					if (y > .70 && side < 1.2) col *= 1. - .42 * smoothstep(1.0, .90, COLOR.b);
					// Carcela com três botões.
					if (around.x > 0. && y > .585) {
						float strip = abs(side - .0) - .092;
						float low = y - .60;
						float frame = max(strip, -low * 2.2);
						seam = max(seam, .8 * (1. - smoothstep(.0, .012 + fwidth(side), abs(frame))));
						for (int i = 0; i < 3; i++) {
							vec2 at = vec2(side, (y - .635 - .062 * float(i)) * 5.2);
							float button = length(at);
							col = mix(col, vec3(.42, .43, .46) * (1. - .5 * smoothstep(.016, .006, abs(button - .012))), 1. - smoothstep(.026, .034, button));
							col *= 1. - .4 * smoothstep(.058, .034, button) * smoothstep(.030, .036, button);
						}
					}
					// Escudo bordado no peito.
					vec2 mark = vec2((.74 + flanco) / .20, (y - .672) / .040);
					if (around.x > 0. && max(abs(mark.x), abs(mark.y)) < 1.) {
						vec4 ink = texture(emblem, vec2(.5 + .25 * mark.x, .641 - .304 * mark.y));
						col = mix(col, ink.rgb, ink.a);
					}
				}
				if (t > cut.w - .03) { seam = 1. - smoothstep(.0, .006, abs(t - cut.w + .026)); col *= .82 + .18 * smoothstep(cut.w, cut.w - .008, t); }
				// `flanco` cruza o meio do peito e das costas sem salto: o lado sem sinal abria um risco pontilhado ali.
				h = mix(.6, 1.5, smoothstep(-.9, .1, around.x)) * drape(t, vec2(flanco * .6, around.x));
			}
		} else {
			if (art > 0) col = all_over(col, pattern_at(t, UV));
			float width = band_width;
			float band = join ? 0. : 1. - smoothstep(cut.w + width, cut.w + width + aa, t);
			col = mix(col, band_c.rgb, band);
			if (print_color) {
				painted = sheet_at(UV, t, 0.);
				col = col * (1. - painted.a) + painted.rgb;
			}
			// A sombra da camisa caindo por cima do calção.
			if (cut.w > -.1 && !join) col *= mix(.45, 1., smoothstep(cut.w, cut.w + .05, t));
			seam = join ? 0. : 1. - smoothstep(.0, .005, abs(t - cut.w - width - .006));
			rough = mix(rough, .75, band);
			if (belted > .5 && !join) {
				// Couro liso com pesponto nas bordas, passantes e fivela de metal.
				float q = (t - cut.w) / width;
				float lane = around.x > 0. ? rest_side : 9.;
				rough = mix(rough, .34, band);
				float sew = max(lockstitch(q - .14, ang_z * 34., .05), lockstitch(q - .86, ang_z * 34., .05));
				col = mix(col, band_c.rgb * (1. + .25 * sin(q * PI)) + vec3(.07) * sew, band);
				float ring = 1.;
				if (around.x > 0.) {
					vec2 box = vec2(abs(lane) / .165, abs(q - .5) / .62);
					ring = max(box.x, box.y);
					float inner = max(abs(lane) / .115, abs(q - .5) / .38);
					float metal = (1. - smoothstep(.97, 1.03, ring)) * smoothstep(.97, 1.03, inner);
					metal = max(metal, (1. - smoothstep(.016, .026, abs(q - .5) * .10)) * step(lane, .13));
					col = mix(col, vec3(.44, .45, .48) * (.72 + .45 * smoothstep(.2, .9, 1. - q)), metal);
					rough = mix(rough, .26, metal);
				}
				float loop = min(abs(abs(ang_z) - .62), abs(abs(ang_z) - 1.75));
				float keep = (1. - smoothstep(.050, .064, loop)) * step(1.05, ring);
				if (t < cut.w + width + .02) col = mix(col, main_c.rgb * 1.15, keep);
			}
			float tension = fight_kit ? 1. - smoothstep(.009, .033, fwidth(ang_z)) : 1.;
			float side = fight_kit ? sign(cc.w) : sign(flanco);
			h = band * sin(ang_z * 90.) * .068 * tension * (1. - belted) + (1. - band) * folds(t, ang_z, side) * .56 * (1. - smoothstep(-.12, -.01, t)) * float(!join);
			// A costura imobiliza a dobra no centro. A fase do outro
			// painel não pode saltar de um lado para o outro ao girar.
			if (fight_kit) h *= smoothstep(.0,.20,rest_side);
			if (!join && t > cut.w + width + .008) {
				float center = rest_side;
				seam = max(seam, .48 * (1. - smoothstep(.004,.017 + aa,center)));
			}
			if (fight_kit && !join) {
				float q = (t - cut.w) / width;
				// O cós permanece apoiado. Só as fibras entre as duas
				// fileiras de pontos e a prega abaixo cedem com a tração.
				float lag = boxing_kit ? .0 : panel_shape.z;
				q += 1.46 * lag * sin(3.14159 * clamp(q,.0,1.)) * around.x;
				float tuck = 1. - smoothstep(.0,.063,abs(t - cut.w - width - .019));
				float gather = sin(ang_z * 23. + h * 4.) * sin(ang_z * 6. + 1.82);
				pleats += (.202 * gather * smoothstep(.0,.20,rest_side) - .144) * tuck;
				col *= 1. - .14 * tuck;
				band_light = band;
				float elastic = sin(q * 25.13) * (1. - smoothstep(.16,.35,aa / width));
				// Pregas da cintura saem debaixo do elástico e perdem
				// profundidade onde encontram a costura do entrepernas.
				float release = smoothstep(.0,.035,t - cut.w - width) * (1. - smoothstep(.09,.22,t - cut.w - width)) * smoothstep(.03,.22,rest_side);
				float drape_band = sin(ang_z * 17. + t * 7. + sin(ang_z * 6.) * 1.71 + 9. * lag);
				grain += (.42 * drape_band + .19 * gather) * release * smoothstep(.03,.29,cut.y);
				float rib = sin(rest_side * 79.) * (1. - smoothstep(.013, .031, fwidth(rest_side)));
				float edge = abs(abs(q - .5) - .39);
				float piping_line = 1. - smoothstep(.027, .045 + aa / width, edge);
				col *= 1. + band * (.032 * elastic + .031 * rib - .09 * piping_line);
				if (boxing_kit || binding) col = mix(col, piping.rgb, piping_line * band * .83);
				if (!boxing_kit) {
					float double_line = abs(q-.50) - .299;
					stitch = lockstitch(double_line, ang_z*32., .049) * band;
					crease_light += band * (.014 * elastic - .115 * piping_line);
					// O elástico é franzido em grupos irregulares de fibras.
					float gather_phase = rest_side*51. + gather*1.2 + q*.27;
					float draw = sin(gather_phase) * (.67+.33*cos(ang_z*33.));
					// Entre as fileiras que prendem o elástico, o canal
					// comprime do lado tracionado e estufa do outro lado.
					float seat = smoothstep(.06,.30,q) * (1.-smoothstep(.70,.94,q));
					float strain = clamp(9.*lag,-.68,.68) * around.x;
					float gather_h = (draw*.058 + .049*gather) * band * smoothstep(.0,.20,rest_side);
					tape_relief = band * (.064 * elastic + .24*strain*seat - .109*piping_line);
					col *= 1. + band*(.093 * seat + .108*gather*seat - .07*strain);
					tension_h += gather_h * (1. - smoothstep(.017,.049,fwidth(rest_side)));
					// O viés da frente sai sob o elástico e se abre em
					// direção à costura da coxa. A malha justa estica mais.
					float d = t - cut.w - width + .047*lag;
					float flare = d - .084 - .021*cos(ang_z*3.) - .017*gather;
					float taper = smoothstep(.006,.05,d) * (1.-smoothstep(.115,.227,d));
					float hoop = atan(abs(UV.y),UV.x-.06);
					float along = hoop * 21. + 1.53*sin(hoop*6.) + 6.7*flare;
					float fan = sin(along) * taper * smoothstep(.02,.35,rest_side);
					float slack = .28 + .72*smoothstep(.014,.201,cut.y);
					float bias = sin(13.*hoop + 9.*t + 1.41*sin(4.*hoop));
					tension_h += .091*fan*slack + .053*release*bias;
					crease_light += .109 * draw * tension * band + .188*fan*slack + .136*release*bias;
					h *= 1. - .82 * band;
				}
				col *= 1. - .25 * (1. - smoothstep(.0, .027, abs(t - cut.w - width - .008)));
				rough = mix(rough, boxing_kit ? .48 : .65, band);
				// A tira passa por cima dos canais de elástico. O nome
				// do boxeador só aparece se a ficha habilitar a etiqueta.
				if (!plain && UV.x > .47 && q > .0 && q < 1.) {
					float width_tag = boxing_kit ? 1.09 : .645;
					vec2 pos = vec2(-UV.y / width_tag, (q-.5)*2.);
					float edge_tag = max(abs(pos.x),abs(pos.y));
					float coverage = 1.-smoothstep(.945,1.0,edge_tag);
					vec4 mark = texture(emblem,vec2(.5+.591*pos.x,.156+.219*pos.y));
					if (boxing_kit && patch) {
						vec2 coord = vec2(.5+.568*pos.x,.786+.409*pos.y);
						float alpha = texture(badge,clamp(coord,vec2(.0),vec2(1.))).a;
						mark = vec4(.96,.95,.87,alpha * step(.58,coord.y) * step(coord.y,.999));
					}
					float welt = lockstitch(edge_tag-.876, pos.x*15. + pos.y*5., .052);
					vec3 tab = mix(vec3(.009,.011,.018),main_c.rgb,.087);
					col = mix(col, mix(tab,mark.rgb,mark.a),coverage);
					tension_h = mix(tension_h,.133-.17*welt+.047*mark.a,coverage);
					tape_relief *= 1. - coverage;
					transfer = coverage * (.44+.56*mark.a);
					stitch = mix(stitch,welt,coverage);
					h *= 1.-coverage;
				}
			}
		}
	} else {
		if (upper.x < 1.5 || cc.y > upper.y) discard;
		col = top_c.rgb;
		if (polo > .5) {
			// Ribana da manga com um vivo claro.
			float lip = upper.y - t;
			col *= 1. - .16 * step(lip, .085);
			col = mix(col, trim_c.rgb, 1. - smoothstep(.007, .010 + min(aa, .012), abs(lip - .070)));
		} else if (t > upper.y - .05) col = trim_c.rgb;
		rough = .9;
		h = 1.3 * drape(t * .8, normalize(around + vec2(.0001))) * smoothstep(-.05, .3, t);
	}
	// Uma só lateral liga o cós à bainha, mesmo na transição da
	// malha do quadril para a da perna. O viés recua com a rotação.
	if (fight_kit && part <= 1 && t >= cut.w + band_width && UV.y*UV.y > .53) {
		float drop = (t-cut.w-band_width)/(cut.x-cut.w-band_width);
		float bend = smoothstep(.0,.82,drop);
		// Atrás, o ângulo passa de +pi a -pi. Trazer as coordenadas
		// para a mesma semicircunferência antes de interpolar.
		float angle = atan(max(.01,abs(UV.y)-.85),UV.x-.03);
		float tangent = mix(angle,abs(ang_z),bend);
		float shift = sin(drop*PI);
		vec4 motion = cc.w > .0 ? cloth_a : cloth_b;
		float taper = boxing_kit ? .35 : (cut.y < .024 ? .236 : .272);
		float path = tangent - 1.571 + (.121 + .41*motion.y)*shift;
		float width = taper * (.94 + .29*sin(drop*5.2-.4)) + .044 * bend;
		float side = abs(path) - width;
		float rail = min(.088,fwidth(side));
		float piece = 1.-smoothstep(-.01,.01+rail,side);
		float seam_side = 1.-smoothstep(.01,.027 + rail,abs(side));
		float contrast = mix(.0,.85,fabric.z);
		col = mix(col, print_color ? trim_c.rgb * (1. - painted.a) + painted.rgb : trim_c.rgb, piece*contrast);
		col *= 1. - .19 * seam_side - .077*(1.-fabric.z)*piece;
		float top = lockstitch(side-.048,t*102.,.015);
		if (binding || boxing_kit) col = mix(col,piping.rgb, .89*seam_side);
		stitch = max(stitch,top);
		tension_h += .138 * piece - .218*seam_side;
		mesh_panel = piece;
	}
	// Pala traseira de compressão. Borda curva seguindo o quadril.
	// O ângulo vem do molde para que os lados se encontrem no centro.
	if (fight_kit && part <= 1 && UV.x < -.13 && t > cut.w+band_width) {
		float yoke = t+.039+.069*abs(UV.y)+.024*sin(abs(UV.y)*2.3);
		float mask = smoothstep(.13,.58,-UV.x);
		float line = lockstitch(yoke+.009,UV.y*22.,.0043);
		float groove = 1. - smoothstep(.0,.012+aa,abs(yoke));
		stitch = max(stitch,mask * line);
		col *= 1. - mask*(.115*(1.-smoothstep(-.008,.0,yoke)) + .124*groove);
		tension_h += mask * (.13*line - .15*groove);
	}
	// Braguilha: a aba que cruza a frente, presa por duas fileiras de ponto e pelo quadrado do velcro.
	if (fight_kit && !boxing_kit && cut.y > .05 && part == 0 && UV.x > .2 && t > cut.w + band_width) {
		float down = t - cut.w - band_width;
		float flap = UV.y - .150;
		float low = smoothstep(.150, .135, down);
		float rows = max(lockstitch(flap, t * 104., .0075), lockstitch(flap - .034, t * 104., .0075)) * low;
		vec2 square = vec2(UV.y - .055, (down - .078) * 3.4);
		float box = max(abs(square.x) / .080, abs(square.y) / .080);
		float walk_by = abs(square.x) / .080 > abs(square.y) / .080 ? t * 104. : UV.y * 34.;
		rows = max(rows, lockstitch(box - 1., walk_by, .075));
		float edge_flap = 1. - smoothstep(.0, .020 + aa, abs(flap + .012));
		stitch = max(stitch, rows);
		col *= 1. - low * (.26 * edge_flap + .07 * smoothstep(.0, .05, flap + .012) * smoothstep(.10, .03, flap));
		tension_h += .10 * low * smoothstep(.012, -.012, flap) - .10 * rows;
	}
	if (polo > .5 && part <= 1 && t > cut.w + band_width) {
		float down = t - cut.w - band_width;
		// Braguilha em curva e bolso faca, só na parte do quadril.
		if (part == 0 && around.x > 0.) {
			float curve = flanco - .12 * smoothstep(.26, .14, down);
			seam = max(seam, .9 * (1. - smoothstep(.0, .012 + fwidth(curve), abs(curve))) * smoothstep(.27, .24, down));
		}
		if (part == 0) {
			float knife = abs(ang_z) - 1.02 - down * 1.9;
			seam = max(seam, (1. - smoothstep(.0, .02 + fwidth(knife), abs(knife))) * smoothstep(.29, .25, down));
			col *= 1. - .3 * smoothstep(-.07, .0, knife) * step(knife, 0.) * smoothstep(.29, .25, down);
		}
		// Vinco passado a ferro na frente e atrás da perna.
		if (part == 1) {
			float iron = abs(sin(ang_z * 1.));
			col *= 1. + .13 * (1. - smoothstep(.0, .05 + fwidth(iron), iron)) * smoothstep(.12, .35, t);
		}
	}
	if (brand_slots > 0 && part <= 1 && t > cut.w) {
		vec3 mark = sponsors(sewn, t, part, cc.w > 0. ? 1. : -1., UV);
		col = mix(col, brand_ink.rgb, mark.x * .96);
		col = mix(col, side_ink.rgb, mark.y * .96);
		col = mix(col, band_ink.rgb, mark.z * .94);
		transfer = max(transfer, max(mark.z,max(mark.x,mark.y)));
		tension_h += .05 * max(mark.x, mark.y);
	}
	// O emblema preso na faixa de sustentação acompanha a respiração.
	if (fight_kit && upper.x == 1. && part == 0 && UV.x > .69 && t < -.525) {
		vec2 pos = vec2(UV.y/.232, (t+.623)/.044);
		if (max(abs(pos.x),abs(pos.y)) < 1.) {
			vec4 mark = texture(emblem,vec2(.5-.249*pos.x,.641+.304*pos.y));
			col = mix(col,mark.rgb,mark.a);
			transfer = mark.a;
			tension_h += .081 * mark.a;
		}
	}
	// Dobra de verdade: a inclinação e a sombra vêm do tecido simulado, na mistura da pose em pé com a do
	// quadril dobrado. As pregas desenhadas por fórmula continuam só na malha justa.
	vec2 drop_slope = vec2(0.);
	vec4 drop_uv = vec4(0.);
	float real_fold = 0.;
	// Forro, top, manga e faixa usam o próprio relevo. Evitar as
	// quatro leituras do mapa de pregas longe do painel solto.
	if (folds_on > 0. && part <= 1 && t > cut.w + band_width - .004) {
		float row = part == 1 ? sewn.y : t;
		vec2 arm_at = vec2(UV.x, abs(UV.y)) - fold_axis(row);
		vec2 ax = dFdx(arm_at);
		vec2 ay = dFdy(arm_at);
		float turn = 1. / (TAU * max(.02, dot(arm_at, arm_at)));
		float v = fold_row(row);
		drop_uv = vec4((arm_at.x * ax.y - arm_at.y * ax.x) * turn, (arm_at.x * ay.y - arm_at.y * ay.x) * turn, dFdx(v), dFdy(v));
		float lane = clamp(fract(atan(arm_at.y, arm_at.x) / TAU + .25), .002, .998) * .5 + (cc.w > 0. ? 0. : .5);
		vec4 axis = cc.w > 0. ? axis_a : axis_b;
		float bent = dot(axis.xyz, axis.xyz) < .5 ? .12 : clamp(acos(clamp(-dot(axis.xyz, top_pull.xyz), -1., 1.)) / .87, 0., 1.);
		vec2 step_x = vec2(drop_uv.x * .5, drop_uv.z);
		vec2 step_y = vec2(drop_uv.y * .5, drop_uv.w);
		vec4 tilt = (textureGrad(folds_map, vec2(lane, v), step_x, step_y) - .50196) * 2.0408;
		vec4 depth = textureGrad(folds_shade, vec2(lane, v), step_x, step_y);
		// Com o quadril dobrado a simulação deixou um amassado miúdo, de papel. O pano de luta tem corpo: só a
		// onda larga atravessa, e o tecido pesado guarda menos vinco que a malha fina.
		float body_k = .88 - .22 * smoothstep(.4, 1.1, textile.w);
		vec4 wide = (textureLod(folds_map, vec2(lane, v), 3.1) - .50196) * 2.0408;
		vec4 wide_depth = textureLod(folds_shade, vec2(lane, v), 2.6);
		tilt.zw = mix(tilt.zw, wide.zw * 1.7, body_k);
		depth.b = mix(depth.b, wide_depth.b, body_k);
		// As pregas que caem do cós continuam lá enquanto a coxa não chega perto da horizontal.
		bent = smoothstep(.22, 1.05, bent);
		real_fold = folds_on * float(part <= 1) * smoothstep(cut.w + band_width - .004, cut.w + band_width + .030, t);
		// A costura do meio segura o pano: ali não há prega que atravesse de uma perna para a outra.
		real_fold *= mix(smoothstep(.05, .34, abs(UV.y)), 1., smoothstep(.20, .32, t));
		// A trama reforçada não cede como o cetim. A borda costurada
		// segura a dobra mesmo quando a perna está levantada.
		float give = (fight_kit && !boxing_kit) ? mix(1.40,1.03,smoothstep(.72,1.38,textile.x)) : 1.45;
		drop_slope = mix(tilt.xy, tilt.zw, bent) * real_fold * (give + .30 * textile.y) * (1. - .67*facing_tape);
		float reach = mix(depth.a, depth.b, bent);
		col *= mix(1., .22 + .80 * reach, real_fold);
		float quiet = 1. - .86 * real_fold;
		h *= quiet;
		cr *= quiet;
		pleats *= quiet;
		grain *= quiet;
		tension_h *= mix(1., .45 + .55*facing_tape, real_fold);
		crease_light *= quiet;
	}
	// Trama e dobras: relevo por derivada, sem textura.
	float weave;
	float gloss = 0.;
	bool technical = fight_kit && !boxing_kit;
	bool inner = part == 3 || (part == 0 && t < cut.w);
	bool compression = inner || cloth_type == 3 || cloth_type == 8;
	float fiber_bias = 0.;
	if (fight_kit) {
		// Um só eixo de fio no quadril e na coxa. Passar diretamente
		// do ângulo da cintura ao da perna comprimia todos os fios em
		// uma faixa lisa. A emenda do ângulo fica no entrepernas.
		if (t > cut.w && part <= 1) {
			vec2 radial = vec2(UV.x,abs(UV.y))-fold_axis(t);
			float course = 1.5707963 + atan(-radial.x,radial.y);
			yarn = vec2(.98*course, min(t,0.)*5.40 + max(t,0.)*4.18);
			yarn += vec2(.84,3.62)*(sewn-vec2(ang_z,t));
		}
		// O passo é medido no molde já inclinado com a perna. Quando
		// o fio cai abaixo da resolução, a cor converge para a média.
		vec2 dx = dFdx(yarn);
		vec2 dy = dFdy(yarn);
		vec2 footprint = sqrt(dx*dx + dy*dy);
		float density = max(footprint.x,footprint.y);
		float coarse = 1. - smoothstep(.022,.070,density);
		float fine = 1. - smoothstep(.007,.019,density);
		weave = .5;
		float exposed = (1. - .88 * transfer) * (1.-max(band_light,facing_tape));
		float open = max(mesh_panel, float(cloth_type == 6 && !compression));
		if (coarse > .0) {
			float fuzz = cn(yarn*vec2(26.,21.))-.5;
			weave += (.38 + .24*float(cloth_type == 4)) * fuzz * coarse;
			if (fine > .0) {
				// Laçadas verticais no top e no forro. No cetim os
				// fios correm por cima de várias passagens da trama.
				float thread_h;
				if (cloth_type == 8 && !inner) {
					thread_h = cos(yarn.x*122.) * cos(yarn.y*122.);
				} else if (compression) {
					thread_h = cos(yarn.x*174. + 1.23*cos(yarn.y*107.));
				} else if (cloth_type == 1) {
					thread_h = cos(yarn.x*198. + .57*cos(yarn.y*65.));
				} else {
					thread_h = cos(dot(yarn,vec2(149.,109.))) * cos(yarn.y*76.);
				}
				weave += (.25 + .22*float(cloth_type == 5)) * thread_h * fine;
			}
			// O elástico canelado cruza os canais da cintura e da
			// faixa do top. Em cada fileira as laçadas se alternam.
			float rib = cos(yarn.x*82.) * (1.-smoothstep(.013,.035,footprint.x));
			weave += .34*band_light*rib;
			if (open > .0) {
				// Furos em fileiras deslocadas. A orla rebatida recebe
				// a luz antes do fundo escuro. O forro fica sempre opaco.
				vec2 cell = yarn * vec2(9.6,11.1);
				cell.x += .5 * mod(floor(cell.y),2.);
				float radius = length(fract(cell)-.5);
				float pore = 1. - smoothstep(.08,.25 + 1.4*density,radius);
				float lip = 1. - smoothstep(.0,.09+density,abs(radius-.276));
				float vent = open*exposed*(1.-smoothstep(.021,.050,density))*(1.-.88*seam);
				weave += vent*(.32*lip - .95*pore);
				col *= 1. - .26*vent*pore;
			}
		}
		if (!compression && cloth_type == 2) {
			// Ripstop com reforços duplos a cada centímetro. A linha
			// some aos poucos quando fica estreita para um pixel.
			vec2 grid = abs(fract(yarn*9.)-.5);
			float d = min(grid.x, grid.y);
			float resolve = 1.-smoothstep(.028,.064,density);
			float cord = 1.-smoothstep(.022,.098 + 2.*density,d);
			float trough = 1.-smoothstep(.097,.224+1.5*density,d);
			weave += exposed * resolve * (.81*cord - .29*trough);
		} else if (!compression && cloth_type == 7) {
			// Jacquard em losangos. No avesso de cada motivo a luz
			// atravessa a urdidura na direção oposta à da face.
			vec2 v = yarn*vec2(2.82,2.27);
			float flip = abs(fract(v.x)-.5)+abs(fract(v.y)-.5);
			float motif = 1.-2.*smoothstep(.44-density,.56+density,flip);
			fiber_bias = .78*motif*exposed*(1.-smoothstep(.06,.18,density));
			weave += .34*fiber_bias;
		} else if (!compression && cloth_type == 5) {
			fiber_bias = .44*exposed;
			weave += .21*coarse*cos(dot(yarn,vec2(51.,39.)));
		}
		weave = mix(.5, clamp(weave,-.36,1.30), 1.-.82*transfer);
	} else {
		float px = length(fwidth(rest)) / dm;
		weave = cn(rest.xy / dm * 40.) * .5 + cn(rest.zy / dm * 40.) * .5;
		weave = mix(weave, .5, smoothstep(.01, .05, px));
		// Piquê: a malha da polo é um favo miúdo e regular, sem o granulado do algodão grosso.
		if (polo > .5) weave = .5 + .22 * cos(yarn.x * 190.) * cos(yarn.y * 120.) * (1. - smoothstep(.002, .0075, max(fwidth(yarn.x), fwidth(yarn.y))));
	}
	if (soak.y + soak.z > .03 && fight_kit && part == 0 && upper.x > .5 && t < cut.w - .02) {
		// No top o filete que vem do pescoço entra no pano pelo mesmo caminho da pele e se espalha na malha.
		vec2 at = vec2(.5 - atan(UV.y * blood_side, UV.x - .12) / 4.6, (6.55 - (.486 - 5.404 * t)) / 6.4);
		float far = max(0., log2(max(length(fwidth(at)) * 768., .001)));
		vec4 path = textureLod(body_blood, at, far + 1.2);
		float gone = soak.z > .06 ? .32 + .60 * soak.z : 0.;
		float run = smoothstep(-.05, .16, gone - path.r) * smoothstep(-.1, .35, UV.x);
		float dots = smoothstep(.0, .10, soak.y * .95 - textureLod(body_blood, at, far + .3).g);
		float k = max(run * (.70 + .30 * weave), dots * .92);
		vec3 soaked = mix(vec3(.16, .009, .011), col * vec3(.50, .09, .09), .30);
		col = mix(col, soaked, clamp(vec3(k * .85, k * 1.5, k * 1.6), 0., 1.));
		rough = mix(rough, .50, k * .5);
	} else if (soak.x + soak.y > .03 && part <= 1 && !shoes && !boxing_kit) {
		// O sangue entra pelo cós nos mesmos pontos em que os filetes do tronco chegam nele, abre na
		// malha e desce em línguas. Longe dos filetes o pano segue seco.
		float along = part == 1 ? t : -.14 + (t - cut.w) * .5;
		float ahead = smoothstep(-.1, .55, around.x);
		vec2 q = vec2(ang_z * 1.6 + cc.w * 3.1, along * 3.) + soak.w;
		float turn = .5 - atan(UV.y * blood_side, UV.x - .12) / 4.6;
		float mouth = textureLod(body_blood, vec2(turn, .905), 4.4).r;
		float fed = smoothstep(-.10, .34, .30 + .62 * soak.x - mouth) * step(.02, soak.x);
		float tongue = .30 * cn(vec2(q.x * 1.9, soak.w)) + .12 * cn(q * 3.);
		float reach = -.20 + soak.x * (.16 + .62 * fed * (.35 + 1.5 * tongue));
		float wetness = smoothstep(.05, -.06, along - reach) * smoothstep(.02, .2, soak.x) * (.35 + .65 * fed);
		float drops = smoothstep(.92 - .14 * soak.y, .95, cn(q * vec2(7., 9.))) * smoothstep(.05, .4, soak.y);
		float k = max(wetness * (.72 + .28 * cn(q * 9.)), drops * .9) * ahead;
		// O sangue tira primeiro o azul e o verde do pano. Misturado por igual, o calção azul meio molhado saía roxo.
		// No pano preto ele quase não tem cor: escurece, e o que se vê é o brilho do molhado.
		vec3 soaked = mix(vec3(.24, .014, .016), col * vec3(.55, .10, .10), .28);
		soaked = mix(vec3(.115, .010, .012), soaked, smoothstep(.10, .42, dot(col, vec3(.30, .59, .11))));
		col = mix(col, soaked, clamp(vec3(k * .88, k * 2.1, k * 2.4), 0., 1.));
		rough = mix(rough, .36, k * .6);
	}
	col *= .88 + .22 * weave;
	if (technical) {
		float luma = dot(col,vec3(.28,.60,.12));
		// Reflexão difusa da fibra. O pigmento escuro ainda espalha
		// luz e os brancos mantêm a trama sob os refletores da arena.
		col = mix(col,vec3(luma),.087);
		col = col*(.905-.18*luma) + vec3(.023,.024,.029)*(1. - luma);
		// A crista da prega retém a cor do uniforme. O fio da costura
		// abre uma linha curta de luz sem lavar o tecido em volta.
		col = col * (.977 + .79*crease_light - .24*stitch) + .063*stitch;
		// Microfibra, cetim e jacquard são panos lisos: a crista da prega acende e escorre com o movimento.
		// A urdidura comprida do cetim reflete em faixas. No ripstop,
		// na malha de compressão e nas bordas, as fibras curtas
		// interrompem o reflexo antes que o tecido pareça plástico.
		float smooth_fiber = smoothstep(.22, .82, textile.y);
		float tight = max(float(compression),1. - smoothstep(.024,.125,cut.y));
		float sealed = max(max(band_light, facing_tape),transfer);
		gloss = (.048 * textile.y + .96 * smooth_fiber) * (1. - .79 * tight);
		// Um short de cetim não transforma o top nem o forro em
		// cetim. As malhas justas devolvem luz ao esticar no corpo.
		float flex = smoothstep(.0,.078,abs(cc.w > 0. ? panel_shape.w : top_pull.w));
		if (!inner) flex = flexion(cc.w > 0. ? axis_a : axis_b);
		gloss = mix(gloss, .058 + .136*flex, tight);
		gloss *= (1. - .85*sealed) * (1. - .86*mesh_panel);
		col *= 1. - .126 * mesh_panel + .13 * stitch;
		float base_rough = mix(rough+.052,.678,tight);
		rough = clamp(base_rough - .294 * gloss + (.5-weave)*.153,.405,.938);
		rough = mix(rough,.83,mesh_panel);
		rough = mix(rough,.714,band_light);
		// A umidade sobe pelas fibras em frentes irregulares. As
		// áreas de transferência térmica não absorvem como o tecido.
		if (sweat > .04 && part <= 1) {
			float textile_noise = cn(UV * vec2(3.1, 2.2) + soak.w);
			float back = 1. - smoothstep(-.78, .58, UV.x);
			float height = abs(t - cut.w);
			float depth = sweat * (.091 + .14 * back + .18 * textile_noise);
			float wet = smoothstep(.04,.76,sweat);
			float damp = wet * (1. - smoothstep(depth*.47,depth+.045,height));
			if (inner && upper.x > .5) {
				// No top a transpiração parte da axila, do elástico e
				// da tira nas costas, variando com a ventilação da peça.
				float underarm = smoothstep(.71,1.46,abs(UV.y)) * (1.-smoothstep(.04,.23,abs(t+.644)));
				float band = 1. - smoothstep(.006,.12+.056*sweat,abs(t+.493));
				float spine = back * (1.-smoothstep(.05,.55,abs(UV.y)));
				damp = max(max(underarm,band),.82*spine) * wet * (.60+.47*textile_noise);
			}
			// O filete acompanha o tecido, inclusive ao girar a câmera.
			float capillary = .89+.18*weave;
			damp = clamp(damp * capillary * (1.-.68*transfer) * (1.-.37*mesh_panel),.0,1.);
			col *= 1. - damp * vec3(.32,.29,.26);
			rough = mix(rough,.402,damp*.77);
			gloss = mix(gloss,1.,damp*.52);
		}
		// Relevo da tinta prensada e do fio do arremate. A marca
		// recebe um reflexo próprio e continua legível na dobra.
		rough = mix(rough,.524,transfer*.86);
		gloss = mix(gloss,.152,transfer);
		gloss += .147 * stitch;
	}
	// No pano claro a costura é um fio de sombra, não um risco preto.
	col *= 1. - mix(.35, .16, smoothstep(.25, .7, dot(col, vec3(.33)))) * seam;
	// Onde o ângulo dá a volta no meio de um triângulo a dobra perde o sentido.
	// Na cava, o triângulo que mistura tronco e manga fica liso inteiro: um corte no meio dele vira pontilhado.
	float whole = smoothstep(.55, .9, length(around)) * (1. - step(2e-4, fwidth(arm)));
	h *= whole;
	cr *= whole;
	if (fight_kit) {
		// Dissolver o relevo nas faces que fazem a transição da pelve
		// para a perna. Assim os triângulos não riscam a frente do pano.
		float panel_weight = 1. - smoothstep(.0,.38,cc.x) * (1. - smoothstep(.5,1.,cc.x));
		h *= panel_weight;
		cr *= panel_weight;
		pleats *= whole * panel_weight;
		grain *= whole * panel_weight;
		tension_h *= whole * panel_weight;
		col *= 1. + .13 * grain + .135 * tension_h;
		rough -= .049 * grain;
		// O cetim é mais liso nas cristas. O atrito deixa o fundo fosco.
		col *= 1. + .76 * pleats + .074 * h - .060 * abs(cr);
		rough = clamp(rough - .109 * pleats + .046 * abs(cr),.345,.86);
	}
	col *= 1. + .16 * h * step(.5, float(part <= 1));
	// O vinco entra na cor, ponto a ponto: a crista pega luz e o fundo fica na sombra do próprio pano.
	// Como relevo forte ele quebrava em blocos, porque a inclinação sai da derivada da tela.
	col *= 1. + .12 * smoothstep(.0, .6, cr) - .26 * smoothstep(.10, .62, -cr);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float hh2 = h * (boxing_kit ? .065 : .10) + cr * .024 + weave * .006 + .086 * pleats + .035 * grain;
	if (technical) {
		hh2 = .70 * hh2 + .069*tension_h + .018*crease_light + .033*tape_relief;
		hh2 += .0051*stitch + .0024*weave + .0038*transfer;
	}
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(hh2) * r1 + dFdy(hh2) * r2);
	if (fight_kit) {
		// Na costura do quadril a derivada pode cruzar dois domínios
		// do molde. A normal geométrica continua válida nessa fileira.
		g *= smoothstep(.014,.23,abs(cc.x-.5));
	}
	g *= dm * .55 / max(abs(det), 1e-9);
	// Limite de inclinação na junção dos painéis. A derivada pode
	// atravessar a costura ou uma fenda da perna em ângulos rasantes.
	n = normalize(n - g * inversesqrt(1. + (fight_kit ? 1.47 : 3.2) * dot(g,g)));
	if (real_fold > 0.) {
		vec3 along_u = r1 * drop_uv.x + r2 * drop_uv.y;
		vec3 along_v = r1 * drop_uv.z + r2 * drop_uv.w;
		float inv = inversesqrt(max(max(dot(along_u, along_u), dot(along_v, along_v)), 1e-12));
		n = normalize(n + (along_u * drop_slope.x + along_v * drop_slope.y) * inv * sign(det));
	}
	NORMAL = n;
	// A tangente vem da direção do fio na malha já posada e acompanha
	// a rotação da perna. Enfraquece nas emendas e na faixa do cós.
	float grain_line = fight_kit ? yarn.y : rest.y;
	highp vec3 fiber = (dFdx(grain_line) * r1 + dFdy(grain_line) * r2) * 100.;
	fiber -= n * dot(fiber, n);
	// Manter a direção estável em closes de alta resolução. A
	// derivada em tela diminui com o cubo da escala do desenho.
	fiber += fiber_bias * cross(n,fiber);
	warp = fiber * inversesqrt(max(1e-14,dot(fiber,fiber)));
	satin = boxing_kit ? smoothstep(.27,.50,fabric.y) * whole * (1. - .74 * band_light) : gloss;
	if (!FRONT_FACING) col *= .35;
	weave_dark = 1. - clamp(dot(col, vec3(.28, .60, .12)),.0,1.);
	ALBEDO = col * visibility;
	ROUGHNESS = rough;
	SPECULAR = fabric.y;
	COR_SAIDA
}


// O cetim devolve o refletor em faixas que atravessam as fibras.
// A malha justa e o pano fosco mantêm um reflexo largo e discreto.
void light() {
	float nl = max(dot(NORMAL,LIGHT),0.);
	// Luz que a lona devolve à face inferior da bainha. A marca de
	// contato do uniforme continua controlando as regiões ocluídas.
	// Calça, polo e algodão: pano grosso, sem face lisa. A luz entra pelos lados e a sombra não fecha de uma vez.
	// Com a virada curta do calção a calça escura do árbitro parecia couro.
	bool coarse = upper.x > 1.5 && !fight_kit;
	if (fight_kit || coarse) {
		float below = max(.0,-dot(NORMAL,VIEW_MATRIX[1].xyz));
		// A lona clara enche por baixo também o que está na sombra do quadril: sem ela a virilha do calção
		// branco virava uma mancha.
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? .050 + .150*below : .029*below*ATTENUATION);
	}
	if ((fight_kit && !boxing_kit) || (upper.x > 1.5 && upper.w < .5)) {
		// A fibra curta espalha parte da luz para as faces oblíquas.
		// A penugem reflete mais no contorno, inclusive nos tecidos escuros.
		float turn = coarse ? .48 : .135;
		float wrap = max(.0,(dot(NORMAL,LIGHT) + turn)/(1. + turn)) * (coarse ? .80 : 1.);
		float view = clamp(dot(NORMAL,VIEW),0.,1.);
		float grazing = 1. - view;
		// O tecido fosco espalha o reflexo nos fios. O cetim concentra
		// a luz atravessando a dobra, em vez de acender o painel todo.
		float polish = 1. - ROUGHNESS;
		float nap = .00156 + .0064*polish + (.014 + .013 * ROUGHNESS) * grazing*grazing*grazing;
		vec3 half_dir = normalize(VIEW + LIGHT);
		float across = dot(cross(NORMAL,warp),half_dir);
		float nh = clamp(dot(NORMAL,half_dir),.0,1.);
		// Reflexo largo do fio curto, mais estreito na estampa
		// prensada. A face fosca ainda pega luz em ângulo rasante.
		float sheen = exp2(-19.*across*across) * pow(nh,10.+14.*polish);
		nap += sheen * (.004 + polish * (fight_kit ? .044 : .025));
		if (coarse) nap *= .45;
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap * (1. - .062*nl - .032*satin) / PI;
		if (satin > .0 && nl > .0) {
			// Reflexo alongado das fibras. Em uma prega o brilho
			// corre de um lado ao outro sem arrastar o pigmento.
			float along = dot(warp, half_dir);
			float silk = exp2(-4.5*along*along - (28.+63.*polish)*across*across);
			nap += satin * ((.070+.074*polish)*silk*pow(nh,4.) + .020*grazing*grazing);
		}
		vec3 hue = mix(vec3(1.), normalize(ALBEDO + .035)*1.48, .34*satin);
		SPECULAR_LIGHT += hue * visibility * nap * (.65+.35*weave_dark) * wrap * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
	} else if (nl > .0) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * nl / PI;
		vec3 h = normalize(VIEW + LIGHT);
		float nv = clamp(dot(NORMAL, VIEW), .0, 1.);
		float nh = clamp(dot(NORMAL, h), 0., 1.);
		float edge = pow(1. - nv, 2.64);
		float along = dot(warp,h);
		float across = dot(cross(NORMAL,warp),h);
		float broad = pow(nh, mix(75.,16.,ROUGHNESS)) * (.072 - .068 * ROUGHNESS);
		float streak = exp2(-5. * along * along - 42. * across * across) * pow(nh, 3.);
		float spec = broad + satin * (.134 * streak + .048 * edge);
		vec3 hue = mix(vec3(1.), normalize(ALBEDO + .025) * 1.4, .39 * satin);
		SPECULAR_LIGHT += visibility * hue * nl * spec * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
	}
}
