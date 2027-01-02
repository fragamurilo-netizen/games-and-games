shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;
#include "cor_saida.gdshaderinc"
#include "human_head.gdshaderinc"
// Fio por fio (human_strands.gd). VERTEX.x é o número do fio no bloco, y a altura (0 raiz, 1 ponta) e z o lado da fita.
// A raiz está presa a uma face da cabeça; o corte, o degradê e a direção são os de human_head.gdshaderinc, os mesmos
// da pele e das camadas. Aqui entram a mecha (os fios fecham na ponta), o cacho, o fio molhado e o brilho ao longo dele.
uniform int kind = 0; // 0 cabelo, 1 barba, 2 sobrancelha
uniform sampler2D roots : filter_nearest, repeat_disable;
uniform sampler2D mould : filter_nearest, repeat_disable; // 0 posição e orelha, 1 boca aberta e pescoço, 2 dentes, 3 sorriso, 4 testa, 5 olho apertado
uniform sampler2D form : filter_nearest, repeat_disable; // 0 posição deste atleta, 1 normal
uniform float was = 0.; // criador de personagem: quanto vale a cabeça de antes, nas páginas 2 e 3 de `form`
uniform int block = 67;
uniform float girth = .0030; // grossura do fio, em dm
uniform float dm = .44;
uniform mat4 neck_turn = mat4(1.); // o osso do pescoço visto da cabeça
uniform vec3 mood : source_color, color_conversion_disabled = vec3(0.);
uniform vec3 lag_mid[6]; // atraso do meio e da ponta do fio em volta da cabeça (hair_motion.gd): +x -x +y -y +z -z, em dm
uniform vec3 lag_tip[6];
uniform float damp_k = 0.;
uniform float comb = 0.;
uniform float gather = .5; // quanto a mecha fecha na ponta
uniform vec4 root_tone : source_color, color_conversion_disabled = vec4(.5, .34, .24, 1.);
uniform vec4 tint : source_color, color_conversion_disabled = vec4(.1, .07, .05, 1.);
uniform vec4 tips : source_color, color_conversion_disabled = vec4(.1, .07, .05, 0.);
uniform sampler2D hair_photo : filter_linear_mipmap, repeat_disable;
uniform float dyed = 0.;
uniform vec4 brow_style : source_color, color_conversion_disabled = vec4(.10, .018, .009, .016);
uniform vec2 brow_trim = vec2(0.);
uniform float brow_drop = 0.;
uniform float brow_photo = 0.; // 1: a sobrancelha segue a da foto
varying vec3 pigment;
varying vec3 strand; // direção do fio na câmera
varying vec3 across;
varying float along;
varying float edge;
varying float deep;
varying float grain;
varying float wet_shine;

#define AT(tex, i, row) texelFetch(tex, ivec2((i) & 63, ((i) >> 6) + (row) * block), 0)
#define MIX3(tex, row) (AT(tex, f.x, row) * w.x + AT(tex, f.y, row) * w.y + AT(tex, f.z, row) * w.z)

void vertex() {
	int id = INSTANCE_ID * 1024 + int(VERTEX.x + .5);
	along = VERTEX.y;
	edge = VERTEX.z * 2.;
	ivec2 cell = ivec2((id & 127) * 2, id >> 7);
	vec4 ra = texelFetch(roots, cell, 0);
	vec4 rb = texelFetch(roots, cell + ivec2(1, 0), 0);
	ivec3 f = ivec3(ra.xyz + .5);
	float part = mod(ra.w, 4096.);
	vec3 w = vec3(0., (ra.w - part) / 4096., part) / 4095.;
	w.x = 1. - w.y - w.z;
	vec4 m = MIX3(mould, 0);
	vec3 p = m.xyz;
	float ear = m.w;
	vec3 at = MIX3(form, 0).xyz;
	vec3 nn = MIX3(form, 1).xyz;
	if (was != 0.) {
		at = mix(at, MIX3(form, 2).xyz, was);
		nn = mix(nn, MIX3(form, 3).xyz, was);
	}
	nn = normalize(nn);
	// Cada fio tem a sua sorte; a da mecha é a do fio do meio dela.
	float n = float(id);
	vec3 luck = fract(n * vec3(.61803399, .75487767, .56984029) + vec3(.13, .57, .31));
	vec2 lock = vec2(hh(vec3(rb.w, 3., 7.)), hh(vec3(rb.w, 11., 5.)));
	vec3 rise;
	vec3 lie = vec3(0.);
	vec3 curl_a = vec3(0.);
	float turns = 0.;
	float radius = 0.;
	float len;
	float cover;
	float hold = gather;
	float fine = 1.;
	vec3 pig = tint.rgb;
	float tone_k = 1.;
	if (kind == 1) {
		vec4 open = MIX3(mould, 1);
		at += dm * (open.xyz * mood.x + MIX3(mould, 2).xyz * mood.y + MIX3(mould, 3).xyz * mood.z);
		at = mix(at, (neck_turn * vec4(at, 1.)).xyz, open.w);
		cover = beard_cover(p, ear);
		len = beard_length(p);
		float mustache = smoothstep(6.64, 6.78, p.y) * smoothstep(1.10, 1.30, p.x);
		float fall = (1. - mustache) * smoothstep(.12, .5, len);
		float fork = beard_cut.w * (1. - smoothstep(.012, .159, abs(p.z)));
		len *= 1. - (.39 + .37 * beard_growth.w) * fall * smoothstep(.23, .62, abs(p.z)) - .32 * fall * fork;
		len *= mix(1., .80 + .30 * lock.x, fall);
		len = mix(len, min(len, .105), mustache);
		float turn = sign(p.z);
		vec3 dir = normalize(nn * .71 + vec3(0., -mix(.48, 1.85, fall), 0.) + vec3(.097, 0., .71 * mustache * turn - .83 * p.z * fall));
		// Barba curta deita na pele: desce na bochecha e vem para a frente embaixo da mandíbula. Espetada, vira escova.
		float low = smoothstep(.25, .90, -nn.y);
		vec3 flow = vec3(.20 + .80 * low, -1. + .85 * low, .55 * mustache * turn);
		flow = normalize(flow - nn * dot(flow, nn) + vec3(1e-4));
		dir = normalize(mix(normalize(nn * .46 + flow * .88), dir, smoothstep(.05, .22, len)));
		dir.z += (beard_growth.x * .133 + .18 * fork * turn) * fall;
		// Pelo da barba é grosso e torto: cada um sai um pouco para o seu lado.
		dir += (luck - .5) * mix(.62, .40, fall) + vec3(0., 0., lock.y - .5) * .30;
		rise = normalize(dir);
		lie = vec3(.03, -.34, 0.) * fall;
		len *= .62 + .62 * luck.y;
		// Barba por fazer: toco de um a três milímetros, também quando é a foto que diz onde ela está.
		len *= mix(.46, 1., smoothstep(.02, .11, beard_b.w));
		radius = mix(.010, .020, fall) * (.5 + beard_cut.z) * smoothstep(.06, .2, len);
		turns = len * 3.2;
		hold *= fall;
		fine = 1.25;
	} else if (kind == 2) {
		at += dm * (MIX3(mould, 4).xyz * mood.x + MIX3(mould, 5).xyz * mood.y);
		float u = (abs(p.z) - .335) / max(.08, brow_style.x * 2.17);
		float turn = sign(p.z);
		float tail = smoothstep(.21, 1.07, u);
		float arch = brow_style.y * (1. - .67 * u * u) + brow_style.z * u;
		float d = p.y - 7.48 - 2. * (brow_drop + arch) + .048 * tail;
		float thick = max(.012, brow_style.w * 1.12) * (1. - .50 * tail - .13 * u);
		float drawn = (1. - smoothstep(.5, 1.5, abs(d) / thick)) * smoothstep(-1.17, -.72, u) * (1. - smoothstep(.62, 1.10, u));
		float shade = drawn;
		if (brow_photo > .5) {
			// O desenho é o da foto: nasce fio onde ela está mais escura que a testa.
			// O mapa é aberto pelos pontos do rosto, então a sobrancelha cai sempre na mesma faixa: a têmpora escura fica fora.
			vec2 uv = face_uv(p);
			vec4 seen = textureLod(face_map, uv, 1.);
			float here = dot(seen.rgb, vec3(.3, .6, .1));
			float side = abs(uv.x - .5);
			float v = uv.y - (side < .124 ? mix(.380, .373, clamp((side - .039) / .044, 0., 1.)) : mix(.373, .412, clamp((side - .124) / .056, 0., 1.)));
			shade = smoothstep(mix(.26, .17, soft_line), mix(.54, .50, soft_line), 1. - here / max(.05, photo_skin)) * smoothstep(-.010, .002, v) * smoothstep(.056, .042, v)
				* smoothstep(.030, .044, side) * smoothstep(.172, .142, side);
			// O fio acaba onde acaba o rosto da foto: passada a borda o mapa só tem a sombra do cabelo, e a ponta abria em garfo.
			shade *= smoothstep(.45, .90, seen.a);
			d = p.y - 7.50 - .05 * u;
		}
		float slit = (p.z > 0. ? brow_trim.x : brow_trim.y) * (1. - smoothstep(.025, .092, abs(u - .45 - 1.35 * d)));
		cover = shade * (1. - slit);
		// Junto do nariz o fio sobe; depois do arco ele deita para a têmpora, e a fileira de cima desce.
		float lay = smoothstep(-1.05, .05, u);
		vec3 dir = vec3(-.10 * lay, mix(1., .30, lay) - .62 * lay * smoothstep(-.2, .9, d / thick), turn * mix(.16, 1., lay));
		dir = normalize(dir - nn * dot(dir, nn));
		rise = normalize(dir + nn * .13 + (luck - .5) * .15);
		lie = (dir - nn * .30) * .30;
		len = .058 * (.62 + .5 * luck.y) * mix(.8, 1., lay) * smoothstep(.02, .5, cover) * mix(1., .66, smoothstep(.42, .60, abs(p.z)));
		hold = .12;
		fine = .80;
	} else {
		float bent = MIX3(mould, 1).w;
		at = mix(at, (neck_turn * vec4(at, 1.)).xyz, bent);
		float edge_at = hair_edge(p);
		cover = hair_cover_at(p, ear, edge_at);
		len = hair_length_at(p, edge_at);
		// As camadas precisavam afinar na linha da testa para não virar degrau. O fio não: na frente ele nasce quase inteiro
		// e cai sobre a pele, e é isso que desfaz a cara de capacete.
		float brink = smoothstep(.55, .95, p.x) * smoothstep(7.60, 7.90, p.y) * (1. - tie.w);
		len *= mix(1., mix(.62, 1., smoothstep(-.02, .09, edge_at)) / max(smoothstep(-.02, mix(.30, .42, soft_line), edge_at), .10), brink);
		// O fio da costeleta puxado para trás atravessava a orelha: perto dela fica só a penugem pintada na pele.
		float ear_side = soft_line * smoothstep(-.05, .15, p.x) * smoothstep(7.58, 7.44, p.y);
		len *= mix(1., .30, ear_side * smoothstep(1.00, .84, p.x));
		cover *= 1. - ear_side * smoothstep(.82, .74, p.x);
		float long_k = smoothstep(.07, .30, len);
		vec3 way = strand_flow(p);
		float top = smoothstep(7.7, 8.2, p.y);
		float tuft = lock.x - .5;
		float small = lock.y - .5;
		float loose = long_k * (1. - tie.w) * (1. - step(.5, hair_c.y)) * (1. - hair_b.z);
		len *= 1. + (.34 * tuft + .22 * small) * loose;
		len *= mix(1.03, .70 + .46 * luck.y, mix(.5, 1., loose) * (1. - .8 * hair_b.z));
		float flat_k = clamp(comb, 0., 1.) * (1. - hair_b.z);
		float quiff = hair_a.w * smoothstep(.5, 1.3, p.x) * top;
		if (hair_c.x > .5) {
			way = normalize(way + vec3(0., small, tuft)) * .34;
			// O cacho é da mecha: os fios dela giram juntos e só abrem na ponta.
			radius = mix(.030, .058, lock.x) * smoothstep(.05, .22, len);
			turns = clamp(len * mix(5.2, 3.4, lock.x), .5, 2.4);
			curl_a = vec3(lock.y * 6.283 + luck.z * .9);
			hold = .80;
		} else {
			// `hair_c.x` abaixo de meio é a onda do cabelo liso, medida na foto: a mecha inteira faz o mesmo S.
			float wave = min(hair_c.x * 2.2, 1.) * long_k;
			radius = .012 * loose + wave * mix(.020, .038, lock.x) * smoothstep(.05, .20, len);
			turns = mix(.6 + .5 * luck.x, clamp(len * mix(4.2, 2.8, lock.x), .4, 1.7), wave);
			curl_a = vec3(mix(luck.z * 6.283, lock.y * 6.283 + luck.z * 1.1, wave));
		}
		// Na beira o fio é penugem: fino, curto e fora de ordem. É o que tira a cara de peruca.
		float rim = 1. - smoothstep(.02, .30, edge_at);
		len *= 1. - .42 * rim * (1. - luck.y) * (1. - hair_c.w);
		fine = mix(1., .62, rim);
		vec3 scatter = (luck - .5) * mix(.20, .44, loose) * (1. - .6 * flat_k);
		rise = normalize(mix(nn, vec3(0., 1., 0.), .55 * max(hair_b.z * top, quiff)) + scatter * .5) * mix(1., .90, flat_k);
		float bangs = smoothstep(.10, .60, hair_a.z) * smoothstep(.75, 1.05, p.x) * top;
		lie = way * (mix(.55, 1.15, flat_k) * (1. - .55 * quiff) + 1.1 * bangs) + vec3(0., 0., .30 * tuft + .22 * small) * loose + scatter * .55;
		// Cabelo liso de dois dedos não fica em pé: deita no sentido do pente, em mechas que abrem para lados diferentes.
		float drape = smoothstep(.07, .17, len) * (1. - step(.5, hair_c.x)) * (1. - hair_b.z) * (1. - .85 * quiff) * (1. - .8 * hair_b.y);
		vec3 athwart = normalize(cross(nn, way) + vec3(1e-4));
		rise *= mix(1., .60, drape);
		lie += (way * .42 + athwart * (1.15 * tuft + .35 * small) + vec3(0., -.30, 0.) * bangs) * drape;
		// O fio comprido acompanha a volta do crânio e cai com o próprio peso. Sem isto a franja saía reta para a frente, como aba de boné.
		float heavy = smoothstep(.10, .30, len) * drape;
		lie -= nn * min(1.1, 1.9 * len) * heavy;
		lie += vec3(0., -1., 0.) * heavy * (.25 + .75 * (1. - clamp(nn.y, 0., 1.))) * min(1.2, 3.2 * len);
		// Subir e deitar não pode esticar o fio: a ponta fica à distância do comprimento dele.
		len *= mix(1., min(1., 1.12 / max(length(rise + lie), .01)), heavy);
		if (tie.w > .5) {
			// Cabelo preso: o fio sai rente ao couro, estica até o elástico e acompanha a volta do crânio. O volume é
			// só a pilha de fios, e perto da testa sobra uma penugem que não alcançou o rabo.
			float pile = clamp(len, .016, mix(.085, .19, rimmed)) * (.25 + .80 * luck.y);
			float baby = (1. - smoothstep(.0, .14, edge_at)) * step(.84, luck.z);
			len = mix(.27 + .09 * lock.x, .10, baby);
			// O pente corre sobre uma esfera; a cabeça é mais comprida que ela, e sem assentar no couro o fio da nuca entrava no crânio.
			vec3 pull = normalize(way - nn * dot(way, nn) + vec3(1e-4));
			vec3 turned = strand_flow(p + pull * len) - way;
			turned -= nn * dot(turned, nn);
			rise = nn * (pile / len * 1.6 + .12 * baby) + pull * .96 + scatter * mix(.04, .30, baby);
			lie = turned * .5 - nn * (pile / len + len * .55) + athwart * .08 * small;
			hold = .30;
		}
		// Com a raiz grudada pelo suor o cabelo baixa e as mechas fecham.
		rise *= 1. - .30 * damp_k * long_k;
		hold *= mix(.35, 1., long_k) * (1. - hair_b.z);
		hold = mix(hold, max(hold, .74), drape);
		if (dyed > .5 && photo_root < .5) {
			vec3 seen = (textureLod(hair_photo, vec2(.5 - p.z / 3.8, (9.75 - p.y) / 4.45), 5.).rgb + root_lift) * root_gain;
			pig = mix(pig, seen * clamp(dot(tint.rgb, vec3(.3, .6, .1)) / max(dot(seen, vec3(.3, .6, .1)), .02), .3, 1.6), .30);
		}
		if (photo_root > .0) {
			vec2 uv = face_uv(p);
			vec3 fur = textureLod(fur_map, uv, 0.).rgb;
			float seen_k = photo_reach(p, fur) * smoothstep(.35, .70, fur.g);
			float own = dot(textureLod(face_map, uv, 0.).rgb, vec3(.3, .6, .1)) / max(.001, photo_lit);
			tone_k = mix(1., clamp(own, .42, 1.40), .70 * seen_k);
		}
	}
	// Molhado, o fio cola no vizinho.
	hold = mix(hold, .93, damp_k * .8);
	float body = smoothstep(.043, .185, len);
	float born = step(luck.x * .97 + .02, smoothstep(.02, .74, cover)) * step(kind == 2 ? .012 : .016, len);

	// Inércia e gravidade: cada lado da cabeça tem o seu atraso, e cada mecha responde um pouco antes ou depois.
	vec3 lag_a = vec3(0.);
	vec3 lag_b = vec3(0.);
	if (kind < 2) {
		vec3 d = normalize(p - SKULL);
		vec3 q = kind == 1 ? vec3(0., 1., 0.) : d * d;
		ivec3 face = kind == 1 ? ivec3(0) : ivec3(d.x < 0. ? 1 : 0, d.y < 0. ? 3 : 2, d.z < 0. ? 5 : 4);
		lag_a = q.x * lag_mid[face.x] + q.y * lag_mid[face.y] + q.z * lag_mid[face.z];
		lag_b = q.x * lag_tip[face.x] + q.y * lag_tip[face.y] + q.z * lag_tip[face.z];
		float free = (kind == 1 ? smoothstep(.08, .60, len) : smoothstep(.05, .48, len)) * (.72 + .56 * lock.x) * (1. - .30 * step(.5, hair_b.z));
		if (kind == 0) free *= 1. - .88 * step(.5, tie.w);
		lag_a = mix(lag_a, lag_b, .30 * (lock.y - .5)) * free;
		lag_b *= free;
		// O couro não deixa o fio entrar na cabeça.
		lag_a -= nn * min(0., dot(lag_a, nn)) * .85;
		lag_b -= nn * min(0., dot(lag_b, nn)) * .85;
	}

	// A curva: sobe na raiz, deita na ponta, fecha na mecha e enrola. O balanço vira o fio sem esticar.
	vec3 e1 = normalize(cross(rise, vec3(.31, .17, .93)));
	vec3 e2 = cross(normalize(rise), e1);
	float s = along;
	vec3 c1 = vec3(0.);
	vec3 c2 = vec3(0.);
	for (int k = 0; k < 2; k++) {
		float h = s + .06 * float(k);
		float a = curl_a.x + 6.2832 * turns * h;
		vec3 c = (rise * h * (kind == 1 ? 1. : 1.18 - .18 * h) + lie * h * h) * len + rb.xyz * hold * h * mix(1., h, .4)
			+ (e1 * (cos(a) - cos(curl_a.x)) + e2 * (sin(a) - sin(curl_a.x))) * radius * smoothstep(0., .5, h);
		float whole = length(c);
		vec3 moved = c + lag_a * h * (2. - h) * .7 + (lag_b - .7 * lag_a) * h * h;
		c = moved * (whole / max(length(moved), 1e-4));
		if (k == 0) c1 = c;
		else c2 = c;
	}
	vec3 run = normalize(c2 - c1 + rise * 1e-5);
	vec3 seat = (MODELVIEW_MATRIX * vec4(at + c1 * dm * born - nn * .004 * dm, 1.)).xyz;
	strand = normalize(mat3(MODELVIEW_MATRIX) * run);
	across = normalize(cross(strand, seat));
	// Um ponto da imagem nesta distância: o fio nunca fica mais fino que isso, e quem some é a quantidade.
	float dot_size = 2. * -seat.z / (VIEWPORT_SIZE.y * LENTE);
	float wide = max(girth * fine * dm, dot_size * .86) * mix(1., .34, s * s);
	VERTEX = seat + across * VERTEX.z * wide * born;
	NORMAL = normalize(mat3(MODELVIEW_MATRIX) * normalize(mix(nn, run, .18)));

	float rare = 1. - smoothstep(.25, .85, cover);
	// Na raiz chega pouca luz; a ponta e a mecha mais alta recebem tudo.
	float shade_k = mix(.74 + .36 * s, (.44 + .66 * smoothstep(.02, .95, s)) * (.84 + .32 * lock.x), body);
	deep = mix(shade_k, 1., .6 * rare);
	// Entre uma mecha e outra a luz não entra: o fio da beira da mecha é o fundo do sulco.
	float gap = smoothstep(.006, .034, length(rb.xyz - nn * dot(rb.xyz, nn)));
	deep *= 1. - .46 * gap * body * (1. - .5 * s) * (kind == 0 ? 1. : .5);
	if (kind == 2) deep = .84 + .2 * s;
	grain = luck.z;
	float lum = dot(pig, vec3(.3, .6, .1));
	pig = mix(pig, vec3(lum), .26 * smoothstep(.115, .28, lum) * smoothstep(.016, .09, pig.g - pig.b));
	tone_k *= 1. + .40 * (luck.y - .5) + (kind == 0 ? .52 : .30) * (lock.y - .5) * body;
	pig *= tone_k * mix(.90, 1.10, s * body + .5 * (1. - body));
	if (kind < 2) pig = silver_tint(pig, silver_ratio(p, kind == 1), fract(luck.z * 7.31 + luck.x), .95);
	pig = mix(pig, tips.rgb * (.8 + .4 * luck.y), tips.a * smoothstep(.3, .8, s));
	float skin_k = (1. - smoothstep(.25, .95, cover)) * (1. - smoothstep(.06, .24, len));
	pig = mix(pig, root_tone.rgb, (kind == 1 ? .34 : .40) * skin_k * (1. - .6 * s));
	if (kind == 2 && brow_photo > .5) pig = mix(pig, textureLod(face_map, face_uv(p), 1.).rgb * root_gain * .86, brow_photo > 1.5 ? .82 : .55);
	// O pelo escuro guarda um resto de castanho: preto puro vira um buraco na barba.
	if (kind == 1) pig += (1. - smoothstep(.056, .14, lum)) * vec3(.036, .025, .022) * (.5 + .7 * luck.y);
	pigment = pig;
	wet_shine = mix(.55, 1., s) * mix(.5, 1., body) * (.62 + .76 * luck.y);
}

void fragment() {
	ALBEDO = pigment * deep * (1. - .35 * damp_k);
	// A fita imita um fio redondo.
	NORMAL = normalize(NORMAL + across * edge * .55);
	ROUGHNESS = mix(.62, .36, damp_k);
	SPECULAR = .3;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	SPECULAR = .06;
#endif
	AO = mix(.66, 1., along);
	AO_LIGHT_AFFECT = .35;
	COR_SAIDA
}

void light() {
	vec3 t = normalize(strand);
	vec3 t1 = normalize(t + NORMAL * (.15 + .20 * (grain - .5)));
	vec3 t2 = normalize(t - NORMAL * (.12 - .30 * (grain - .5)));
	vec3 h = normalize(LIGHT + VIEW);
	float a1 = dot(t1, h);
	float a2 = dot(t2, h);
	float tl = dot(t, LIGHT);
	float wrap = kind == 1 ? clamp(dot(NORMAL, LIGHT) * .56 + .44, 0., 1.) : clamp(dot(NORMAL, LIGHT) * .70 + .30, 0., 1.);
	// O fio escuro engole a luz que entra nele; o claro espalha. Sem isto o cabelo preto saía cinza debaixo do refletor.
	float pale = smoothstep(.012, .16, dot(ALBEDO, vec3(.3, .6, .1)));
	wrap *= mix(.34, 1., pale);
	DIFFUSE_LIGHT += wrap * mix(.72, 1.12, sqrt(max(0., 1. - tl * tl))) * .92 * ATTENUATION * LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(.69, .79, .88) * (kind == 1 ? .20 : .047) * LIGHT_COLOR / PI;
	}
	float shine = pow(max(0., 1. - a1 * a1), mix(64., 130., damp_k));
	float glow = pow(max(0., 1. - a2 * a2), mix(13., 24., damp_k));
	float lit = smoothstep(-.10, .45, dot(NORMAL, LIGHT)) * wet_shine * (kind == 1 ? .55 : (kind == 2 ? .22 : 1.)) * (.8 + 1.3 * damp_k);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// No PC são vários refletores somados: o brilho branco de cada um deixava o cabelo preto grisalho.
	lit *= mix(.36, 1., pale);
#endif
	SPECULAR_LIGHT += ((ALBEDO * .14 + .0050) * shine + ALBEDO * .17 * glow) * lit * ATTENUATION * LIGHT_COLOR;
}
