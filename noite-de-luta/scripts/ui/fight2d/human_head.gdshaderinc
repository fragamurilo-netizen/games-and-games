// Cabelo e barba da luta 3D no espaço do molde (CUSTOM0, em decímetros). A pele usa os mesmos
// campos para a raiz e o degradê, e as camadas de fio para o volume. Olhos em (1.35, 7.28, 0.31),
// topo da cabeça em y 8.49, queixo em y 6.19.
uniform bool ultra_groom = false;
uniform vec4 whorl : source_color, color_conversion_disabled = vec4(0., 1., 0., 0.); // ângulo, espessura, têmporas, direção da coroa
uniform vec4 scalp_growth : source_color, color_conversion_disabled = vec4(0.); // da semente do cabelo
uniform vec4 beard_growth : source_color, color_conversion_disabled = vec4(0., 1., 0., 0.); // inclinação, grão, semente, afunilamento
uniform vec4 beard_cut : source_color, color_conversion_disabled = vec4(0.); // degradê, curvatura da borda, ondulação, ponta dupla
uniform vec2 scalp_silver = vec2(0.); // idade, têmporas
uniform vec3 beard_silver : source_color, color_conversion_disabled = vec3(0.); // idade ou sal e pimenta, costeleta, queixo
uniform vec4 hair_a : source_color, color_conversion_disabled = vec4(0.); // alto, lados, franja, topete
uniform vec4 hair_b : source_color, color_conversion_disabled = vec4(0.); // degradê, crista, topo reto, risca
uniform vec4 hair_c : source_color, color_conversion_disabled = vec4(0.); // cacho, fileiras de trança, cobertura, contorno marcado
uniform float soft_line = 0.; // 1: implantação arredondada e fina, sem entradas
uniform vec4 tie : source_color, color_conversion_disabled = vec4(0.); // ponto onde o cabelo é preso e o quanto ele é puxado para lá
uniform vec4 hair_d : source_color, color_conversion_disabled = vec4(8.03, 0., 0., 0.); // linha da testa, entradas, coroa rala
uniform sampler2D fur_map : hint_default_black, filter_linear_mipmap, repeat_disable; // barba (r) e cabelo (g) medidos na foto
uniform float furred = 0.;
#ifndef SEM_CASCA // a pele não levanta fio: sem esta textura cabe a do sorteio, e a placa do celular só lê 16
uniform sampler2D hair_rim : hint_default_black, filter_linear, repeat_disable; // altura do cabelo em volta do crânio, lida no retrato
#endif
uniform float rimmed = 0.;
uniform float under_locks = 0.; // as mechas soltas dão o volume: a casca fica rente
uniform sampler2D face_map : hint_default_transparent, filter_linear_mipmap, repeat_disable; // pele e cabelo medidos na foto, abertos em volta do rosto
uniform float photo_root = 0.; // a foto mostra o cabelo de frente: raiz, fio e ponta da franja vêm dela
uniform float photo_lit = .2; // claridade do fio iluminado na foto
uniform float photo_skin = .55; // claridade da pele na foto
uniform vec3 root_gain : source_color, color_conversion_disabled = vec3(.78, .78, .735); // da cor vista na foto para a cor do material
uniform vec3 root_lift : source_color, color_conversion_disabled = vec3(.016, .045, .072);
uniform vec3 root_scale : source_color, color_conversion_disabled = vec3(1.); // da cor da foto para a cor certa do fio
uniform vec3 root_c : source_color, color_conversion_disabled = vec3(.09, .06, .045); // cor pronta do fio junto da raiz
uniform float whole_fur = 0.; // 1: a barba inteira segue o retrato, inclusive fora do rosto visto; 2: o mapa já vem completo até a orelha
uniform float partial_beard = 0.;
uniform vec4 beard_a : source_color, color_conversion_disabled = vec4(0.); // bochecha, costeleta, mandíbula, queixo
uniform vec4 beard_b : source_color, color_conversion_disabled = vec4(0.); // bigode, mosca, pescoço, comprimento
uniform vec4 beard_c : source_color, color_conversion_disabled = vec4(0.); // cobertura, falhas, contorno, desenho próprio

// Fios assados em mapa que se repete (tools/corpo3d/assar_fios.py e assar_cachos.py): R claridade, G altura,
// B mecha, A a vez de cada fio sumir quando o cabelo rareia.
uniform sampler2D strand_map : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 strand_from : source_color, color_conversion_disabled = vec4(-.42, .9075, 0., .6); // de onde os fios saem, como direção no crânio, e o giro do redemoinho
uniform vec3 strand_run : source_color, color_conversion_disabled = vec3(1.1, 3., 6.); // repetições por dm ao longo do fio, no alto e longe dele, e na volta inteira
uniform float swept = 0.; // penteado que sai da testa: atrás do redemoinho o fio volta a descer para a nuca
const vec3 SKULL = vec3(.42, 7.50, 0.);
const vec4 WHORL = vec4(-.4197, .9069, .0366, .35);

// Caminho do fio sobre o crânio: volta em torno do polo, distância até ele e raio dessa volta.
vec3 strand_path(vec3 p, vec4 pole) {
	vec3 d = normalize(p - SKULL);
	float c = clamp(dot(d, pole.xyz), -.9999, .9999);
	vec3 b = normalize(vec3(pole.y, -pole.x, 0.));
	float far = acos(c);
	return vec3(atan(dot(d, cross(pole.xyz, b)), dot(d, b)) + pole.w * exp(-2.6 * far), far, sqrt(1. - c * c));
}

// 1 atrás do redemoinho, onde quem penteia para trás deixa o cabelo descer.
float swept_back(vec3 p) {
	return swept * smoothstep(.16, -.16, p.x - .12 - .30 * (7.9 - p.y));
}

// Para onde o fio corre rente ao couro, no espaço do molde.
vec3 pole_flow(vec3 p, vec4 pole) {
	vec3 d = normalize(p - SKULL);
	float c = clamp(dot(d, pole.xyz), -.9999, .9999);
	float s = max(.05, sqrt(1. - c * c));
	return normalize((d * c - pole.xyz) / s + cross(pole.xyz, d) * 2.6 * pole.w * exp(-2.6 * acos(c)));
}

vec3 strand_flow(vec3 p) {
	vec3 way = pole_flow(p, strand_from);
	float back = swept_back(p);
	if (back > .0) way = normalize(mix(way, pole_flow(p, WHORL), back));
	return way * (1. - 2. * step(.5, tie.w));
}

// Leitura do mapa ao longo do penteado. Perto do polo a volta encurta e cabe a metade das repetições.
// A derivada é tirada antes de fechar a volta, senão uma emenda borrada cortaria a cabeça de cima a baixo.
vec4 pole_sheet(vec3 p, vec4 pole) {
	vec3 w = strand_path(p, pole);
	float k = clamp((w.y - .50) / .60, 0., 1.);
	float along = strand_run.x * w.y + (strand_run.y - strand_run.x) * (.60 * k * k * k * (1. - .5 * k) + max(0., w.y - 1.10));
	vec2 dx = vec2(dFdx(w.x), dFdx(along));
	vec2 dy = vec2(dFdy(w.x), dFdy(along));
	dx.x -= TAU * round(dx.x / TAU);
	dy.x -= TAU * round(dy.x / TAU);
	float many = smoothstep(.40, .62, w.z);
	vec2 full = vec2(strand_run.z / TAU, 1.);
	vec2 less = vec2(floor(strand_run.z * .5) / TAU, 1.);
	vec4 near_pole = textureGrad(strand_map, vec2(w.x, along) * less + vec2(.37, .61), dx * less, dy * less);
	vec4 away = textureGrad(strand_map, vec2(w.x, along) * full, dx * full, dy * full);
	return mix(near_pole, away, many);
}

vec4 combed(vec3 p) {
	float back = swept_back(p);
	if (back <= .0) return pole_sheet(p, strand_from);
	if (back >= 1.) return pole_sheet(p, WHORL);
	return mix(pole_sheet(p, strand_from), pole_sheet(p, WHORL), back);
}

// Barba: os fios descem da costeleta para o queixo e o bigode abre para os lados.
vec4 bearded(vec3 p) {
	float around = atan(p.z, p.x - .45);
	float lip = smoothstep(6.62, 6.72, p.y) * smoothstep(1.10, 1.30, p.x);
	float lean = mix(.16, 1.2, lip) * sign(p.z) * (6.75 - p.y);
	return texture(strand_map, vec2((around + lean) * 2.4 * beard_growth.y + beard_growth.z, -p.y * 4.6 + .40 * abs(p.z)));
}

// O rosto aberto em volta de um eixo dentro da cabeça: 0 e 1 são os lados, 0,5 é o nariz.
vec2 face_uv(vec3 p) {
	return vec2(.5 - atan(p.z, p.x - .45) / 3.5, (8.45 - p.y) / 2.5);
}

// Quanto a foto manda no cabelo deste ponto: cheia na testa, some na lateral e no alto, que ela não vê de frente.
float photo_reach(vec3 p, vec3 fur) {
	return photo_root * fur.b * smoothstep(7.36, 7.52, p.y) * step(.3, p.x);
}

float hh(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

#include "ruido.gdshaderinc"

// Mechas de um a três centímetros, compridas no sentido do fio, que se veem no plano aberto. O fio fino some ali, e sem
// elas o cabelo vira massa de modelar. Em volta de 1.
float locks_far(vec3 p) {
	vec3 w = strand_path(p, swept_back(p) > .5 ? WHORL : strand_from);
	vec2 at = vec2(cos(w.x), sin(w.x)) * w.z;
	float wide = hn(vec3(at * 7., w.y * 1.8) + scalp_growth.z * 19.) - .5;
	float thin = hn(vec3(at * 21., w.y * 3.6) + scalp_growth.w * 23.) - .5;
	return clamp(1. + .79 * wide + 1.27 * thin, .54, 1.44);
}

// A raiz determina a pigmentação da mecha inteira. Preservar a média
// quando os fios ficam menores que o pixel evita cintilação em movimento.
float silver_ratio(vec3 p, bool facial) {
	if (facial) {
		float wing = smoothstep(.33, .67, abs(p.z)) * smoothstep(6.24, 7.09, p.y);
		float chin = (1. - smoothstep(.018,.48,abs(p.z))) * (1. - smoothstep(6.23,6.62,p.y));
		return max(.58 * beard_silver.x, max(wing * beard_silver.y, chin * beard_silver.z));
	}
	float temple = smoothstep(.42,.64,abs(p.z)) * (1. - smoothstep(7.57,8.12,p.y));
	return max(scalp_silver.x * (.33 + .51 * temple), scalp_silver.y * temple);
}

vec3 silver_tint(vec3 pigment, float gray, float grain, float detail) {
	float white_fiber = smoothstep(.555 - gray * .16, .794 - gray * .10, grain);
	float amount = gray * mix(.26, .037 + .81 * white_fiber, detail);
	return mix(pigment, vec3(.42,.399,.373), amount);
}

float smin(float a, float b, float k) {
	float h = clamp(.5 + .5 * (b - a) / k, 0., 1.);
	return mix(b, a, h) - k * h * (1. - h);
}

// Risco do pente no cabelo preso: fios que convergem para o elástico. x: volta, y: caminho.
vec2 pulled(vec3 p) {
	vec3 a = normalize(tie.xyz - vec3(.50, 7.40, 0.));
	vec3 u = normalize(vec3(a.y, -a.x, 0.));
	vec3 d = p - tie.xyz;
	return vec2(atan(d.z, dot(d, u)), length(d));
}

// Distância (positiva dentro) até a borda da implantação do cabelo.
float hair_edge(vec3 p) {
	float z = abs(p.z);
	// Testa com entradas, têmpora que desce até a costeleta e nuca que passa por trás da orelha.
	float front = hair_d.x - hair_a.z * .10 + mix(.06 + .26 * hair_d.y, -.10, soft_line) * smoothstep(.14, .48, z);
	front += sign(p.z) * whorl.z * smoothstep(.09, .49, z);
	front -= .048 * scalp_growth.x * (1. - smoothstep(.02, .28, abs(p.z + .08 * scalp_growth.y)));
	// Cabelo solto não termina em linha reta: cada mecha da testa acaba numa altura.
	float jag = 0.;
	if (hair_a.x > .07 && hair_c.x + hair_c.y + soft_line + tie.w < .5 && p.x > .5) {
		jag = (.24 * (hn(vec3(p.z * 8.5 + scalp_growth.z * 7., p.y * 1.6, 3.)) - .5) + .10 * (hn(vec3(p.z * 23., p.y * 3., scalp_growth.w * 5.)) - .5))
			* smoothstep(.62, 1., p.x) * smoothstep(7.5, 7.75, p.y);
		// Fio curto não faz mecha: a beira anda milímetros, não um dente de serra.
		jag *= mix(.22, 1., smoothstep(.12, .40, hair_a.x));
	}
	// Nela e no cabelo preso a beira é fina: pontas de um milímetro, não mechas.
	jag += .085 * max(soft_line, tie.w) * (hn(vec3(p.z * 19. + scalp_growth.z * 5., p.y * 2., 9.)) - .5) * smoothstep(.55, .9, p.x);
	float line = p.y - front - jag - .06 * (hn(p * 6. + scalp_growth.z) - .5) - .03 * (hn(p * 21. + scalp_growth.w) - .5);
	// Nela a têmpora é coberta: o cabelo desce quatro centímetros atrás do canto do olho e acaba numa costeleta fina na
	// frente da orelha. Com a linha dos homens o rosto ficava nu até a orelha, e o cabelo preso virava touca.
	float side = mix(mix(.84, .90, soft_line), mix(.98, 1.09, soft_line), smoothstep(mix(7.36, 7.22, soft_line), mix(7.62, 7.66, soft_line), p.y)) + mix(.20, .17, soft_line) * smoothstep(7.70, 8.08, p.y);
	// A costeleta dela afina até sumir na frente da orelha, sem canto.
	side -= .30 * soft_line * smoothstep(7.34, 6.96, p.y);
	// União suave da testa com a lateral: a têmpora faz curva, não bico.
	float rim = -smin(-(line + .01), -(side - p.x), mix(.16, .30, soft_line));
	if (furred > .0 && p.x > .5 && p.y > 7.3) {
		vec2 uv = face_uv(p);
		// De frente a foto espreme a lateral da cabeça: passada a quina da testa quem desenha a têmpora é o corte.
		float mine = 1. - smoothstep(.115, .20, abs(uv.x - .5));
		if (mine > .0) rim = mix(rim, max(max((textureLod(fur_map, uv, whole_fur > 1.5 ? 2.7 : 1.6).g - .5) * mix(.30, .40, rimmed), (p.y - 8.10) * .8), min(rim - .11, .36)) + .04 * (hn(p * 21.) - .5) - .7 * jag, mine * furred);
	}
	float nape = mix(6.50, 6.98, smoothstep(-.15, .62, p.x));
	return smin(rim, p.y - nape, .08);
}

// A trança segue a volta da cabeça. A largura projetada de cada
// carreira diminui na têmpora e as mechas se reúnem perto da nuca.
float cornrow(vec3 p) {
	float fan = smoothstep(7.41,8.23,p.y);
	float lane = p.z * (.843 - .144 * fan + .127 * p.z*p.z);
	float path = p.x - .55 * p.y;
	// O desenho das tranças muda de pessoa para pessoa. Na têmpora
	// a curva desaparece antes de encontrar a amarra.
	float braid_bend = ultra_groom ? .096 * scalp_growth.x * sin(3.1 * p.x + whorl.x) * fan : 0.;
	return lane * hair_c.y + .047 * sin(path * 5.9 + lane*8.) + braid_bend;
}

// 0 fora, 1 cobertura cheia; já com o degradê das laterais. edge_at é hair_edge(p).
float hair_cover_at(vec3 p, float ear, float edge_at) {
	if (hair_c.z <= .0) return 0.;
	// A navalha recorta a testa. Na nuca e junto à orelha a mesma
	// máquina deixa uma faixa progressivamente mais curta de raízes.
	float short_side = (1. - smoothstep(.035,.088,hair_a.y)) * (1.-soft_line);
	float temple = (1.-smoothstep(7.64,8.04,p.y)) * (1.-smoothstep(.86,1.24,p.x));
	float taper = max(short_side*.66,step(.5,hair_b.x)) * temple;
	float soft = mix(mix(.14, .22, soft_line), .053, hair_c.w) + .242 * taper;
	float n = (hn(p * 9. + scalp_growth.z) - .5) * .09 * (1. - hair_c.w);
	// Penugem irregular na implantação. Não atravessa a linha raspada.
	if (hair_c.w < .5 && p.y > 7.48 && p.x > .62) {
		n += .052 * (hn(vec3(p.x * 62., p.y * 8., (p.z + .19 * p.y * scalp_growth.y) * 75.)) - .5);
	}
	float k = smoothstep(-.031 - .094*taper, soft, edge_at + n) * (1. - smoothstep(.78, .97, ear));
	if (hair_b.x > .5) {
		// Degradê baixo, médio e alto: raspado junto da orelha, cheio perto do alto.
		float from = hair_b.x > 2.5 ? 7.52 : (hair_b.x > 1.5 ? 7.34 : 7.10);
		// A máquina sobe trocando de pente: a passagem ocupa uns cinco centímetros, sem degrau na têmpora.
		float fade = smoothstep(from - .58, from + .60, p.y + .16 * (1.-smoothstep(-.5,.2,p.x)));
		k *= mix(hair_b.x > 1.5 ? .12 : .22, 1., fade);
	}
	// A coroa rala abre aos poucos até a frente, com borda irregular: sem degrau de tonsura.
	k *= 1. - .6 * hair_d.z * smoothstep(7.92, 8.42, p.y + .22 * (hn(p * 5. + scalp_growth.w) - .5)) * smoothstep(1.52, .55, p.x);
	if (hair_b.y > .5) k *= mix(.0, 1., 1. - smoothstep(.2, .3, abs(p.z)));
	if (hair_b.w > 1.5) k *= smoothstep(.012, .03, abs(p.z - .36 - .087 * scalp_growth.x));
	if (hair_c.y > .5) {
		float lane = cornrow(p);
		// Fios curtos puxados para as tranças cobrem o couro entre elas.
		float root = .57 + .43 * (1.-smoothstep(.312,.481,abs(fract(lane)-.5)));
		k *= mix(.93,root,smoothstep(7.47,7.96,p.y));
		k *= 1. - .30 * soft_line * smoothstep(.48,.68,abs(p.z)) * (1.-smoothstep(7.34,7.77,p.y));
	}
	return k * hair_c.z;
}

float hair_cover(vec3 p, float ear) {
	return hair_c.z <= .0 ? 0. : hair_cover_at(p, ear, hair_edge(p));
}

// Comprimento do fio (dm) na raiz `p`. edge_at é hair_edge(p).
float hair_length_at(vec3 p, float edge_at) {
	float crown = smoothstep(7.55, 8.15, p.y);
	// O alto cresce para cima; quase nada da altura vai para os lados.
	float len = mix(hair_a.y, mix(hair_a.x, hair_a.y, .55 * smoothstep(.30, .62, abs(p.z))), crown);
	len *= mix(1., .55 + .9 * smoothstep(.4, 1.25, p.x), hair_a.w * crown);
#ifndef SEM_CASCA
	if (rimmed > .0) {
		// O contorno do retrato vale no alto e nos lados; a nuca segue o corte.
		float around = clamp(atan(p.z, p.y - 7.35) / 4.8 + .5, 0., 1.);
		float mine = textureLod(hair_rim, vec2(around, .5), 0.).r * .86;
		mine = mix(mine, min(mine, .035), under_locks);
		// Na máquina baixa o contorno é o do crânio, não de fio em pé.
		if (hair_a.x < .045) mine = min(mine, .012 + hair_a.x * .5);
		float low = mix(smoothstep(7.35, 7.70, p.y), smoothstep(6.75, 7.25, p.y), smoothstep(.10, .50, p.x));
		len = mix(len, mine, rimmed * low);
	}
#endif
	if (hair_b.x > .5) len *= mix(.03, 1., smoothstep(7.12, 8.16, p.y + (hair_b.x > 2.5 ? -.12 : (hair_b.x > 1.5 ? .04 : .24))));
	if (hair_b.z > .5) len = max(.0, mix(len, 8.55 + hair_a.x - p.y, crown));
	if (hair_b.w > .5) len *= .55 + .45 * smoothstep(.0, .12, abs(p.z - .36 - .087 * scalp_growth.x));
	if (hair_c.y > .5) {
		float lane = cornrow(p);
		float q = abs(fract(lane) - .5) * 2.;
		float scalp = smoothstep(7.29,7.85,p.y) + (1.-smoothstep(-.1,.36,p.x));
		len = .012 + .081 * min(1.,scalp) * sqrt(max(0., 1. - q*q));
	}
	return len * smoothstep(-.02, mix(.30, .42, soft_line), edge_at);
}

float hair_length(vec3 p) {
	return hair_length_at(p, hair_edge(p));
}

float beard_cover(vec3 p, float ear) {
	if (beard_c.x <= .0 || p.y > 7.45 || p.y < 5.4 || p.x < .45) return 0.;
	float z = abs(p.z);
	float n = hn(p * 8. + beard_growth.z * 13.) - .5;
	// Linha da bochecha: desce da costeleta até o canto da boca.
	float run = smoothstep(.72, 1.36, p.x);
	float line = mix(7.16, 6.70, smoothstep(.72, 1.24, p.x)) + .22 * beard_a.x * run * smoothstep(.2, .5, z);
	// Barba com bigode e mandíbula fechada sobe até a costeleta. Parando no meio da bochecha, virava uma cunha colada.
	float joined = max(beard_a.y, .88 * smoothstep(.35, .80, beard_a.z) * step(.5, beard_b.x));
	line -= .42 * (1. - joined) * smoothstep(1.24, .94, p.x);
	float curve = (beard_c.z * .05 + .14 * beard_cut.y) * sin(run * 3.14);
	float jawy = smoothstep(-.081, .19, line - curve - p.y + n * (.139 - .109*beard_c.z));
	// A barba acaba um dedo abaixo do osso, que sobe do queixo para a orelha. Descendo reto, sobravam uma quina no
	// pescoço e duas pontas dos lados da garganta.
	float neck = mix(6.46, 6.20, smoothstep(.56, 1.12, p.x)) - .09 * beard_b.z;
	float low = smoothstep(neck - .10, neck + .13, p.y + n * .14);
	float ahead = smoothstep(mix(.566, .47, joined), mix(.807, .66, joined), p.x+.062*n) * (1. - smoothstep(.45, .8, ear));
	float side = smoothstep(1.12, .96, p.x) * joined;
	float jaw = smoothstep(.96, 1.1, p.x) * smoothstep(.24, .34, z) * beard_a.z;
	float chin = (1. - smoothstep(.27, .38, z)) * smoothstep(6.49, 6.42, p.y) * beard_a.w * step(.9, p.x);
	// O meio da barba acaba embaixo do queixo: descendo reto, ele virava uma faixa na garganta.
	chin *= smoothstep(6.20, 6.30, p.y + .06 * n + .10 * beard_b.z * beard_a.z + .5 * clamp(p.x - 1.05, -.2, .2) - .12 * z);
	float k = max(max(side, jaw), chin) * jawy * low * ahead;
	k *= 1. - beard_cut.x * .81 * smoothstep(6.46, 7.17, p.y) * smoothstep(.31,.67,z);
	float soul = (1. - smoothstep(.05, .1, z)) * smoothstep(6.34, 6.39, p.y) * smoothstep(6.49, 6.45, p.y) * step(1.2, p.x) * beard_b.y;
	k = max(k, soul);
	// Bigode, com a ligação até o cavanhaque nos cantos da boca.
	if (beard_b.x > .5) {
		float top = 6.885 - 1.0 * z * z + n * .05;
		float must = smoothstep(top + .03, top - .06, p.y) * smoothstep(6.70 - .34 * max(0., z - .1), 6.76 - .34 * max(0., z - .1), p.y);
		must *= (1. - smoothstep(.27, .42, z)) * step(1.15, p.x);
		k = max(k, must);
		if (beard_a.w > .3 || beard_b.x > 2.5) {
			float corner = smoothstep(.21, .27, z) * (1. - smoothstep(.31, .37, z));
			corner *= smoothstep(6.28, 6.4, p.y) * smoothstep(6.84, 6.70, p.y + n * .06) * step(1.15, p.x);
			k = max(k, corner);
		}
	}
	// O vermelho dos lábios fica limpo.
	vec2 lip = vec2(p.z / .245, (p.y - 6.605) / (p.y > 6.605 ? .098 : .118));
	k *= smoothstep(.95, 1.30, length(lip) + n * .25 + step(p.x, 1.15) * 2.);
	if (furred > .0) {
		vec2 uv = face_uv(p);
		// Atrás do que a foto vê, a costeleta continua com a densidade da borda.
		float seen = 1. - smoothstep(.17, .26, abs(uv.x - .5));
		float mine = max(seen, min(whole_fur, 1.)) * smoothstep(6.05, 6.2, p.y) * furred;
		float dense = textureLod(fur_map, vec2(clamp(uv.x, .30, .70), uv.y), 3.5).r;
		float card = mix(1., smoothstep(.02, .30, k), partial_beard);
		// Barba cheia fecha embaixo do osso da mandíbula. A foto de frente só vê esse trecho de quina e
		// media pele ali, o que separava a costeleta do queixo.
		float shut = k * smoothstep(.06, .10, beard_b.w) * smoothstep(.3, .6, min(beard_a.y, beard_a.z)) * (1. - partial_beard)
			* smoothstep(.30, .46, z) * smoothstep(6.98, 6.66, p.y) * (1. - min(whole_fur, 1.));
		// A bochecha de lado a foto de frente não vê. Medida ali, a barba parava numa cunha no meio da mandíbula.
		float flank = joined * smoothstep(.98, .78, p.x);
		k = mix(k, card * mix(min(k, mix(smoothstep(.15, .5, dense), .86 + .5 * n, flank)), texture(fur_map, uv).r, seen * (1. - flank)) * step(1.02 - .5 * step(.2, z), p.x), mine);
		k = max(k, shut);
		// Mapa completo (human_likeness.gd): já traz a costeleta e o lado da mandíbula que a foto de frente não vê.
		if (whole_fur > 1.5) {
			float own = texture(fur_map, uv).r;
			// Falha de um tufo dentro da barba cheia era brilho da foto, não pele.
			own = max(own, .86 * joined * smoothstep(.34, .62, dense) * smoothstep(.06, .12, beard_b.w));
			// A beira de cima rareia fio a fio na bochecha: fechada de uma vez, ela virava uma barba postiça.
			float thin = hn(p * 31. + beard_growth.z * 7.) - .5;
			k = smoothstep(.08, .86, own + (.20 * n + .26 * thin) * smoothstep(.02, .30, own) * (1. - smoothstep(.70, .95, own))) * smoothstep(.45, .60, p.x + .16 * n) * (1. - smoothstep(.30, .66, ear)) * low;
			// Debaixo do queixo a foto mede a sombra do pescoço como pelo, e sobrava um tufo solto na garganta.
			k *= smoothstep(6.13, 6.25, p.y + n * .08 + min(.10, .5 * max(0., beard_b.w - .06)));
		}
		k *= mix(1., smoothstep(.90, 1.22, length(lip) + step(p.x, 1.15) * 2.), min(whole_fur, 1.));
	}
	k *= 1. - beard_c.y * (1. - furred) * smoothstep(.42, .7, hn(p * 4.3 + 7.));
	return clamp(k, 0., 1.) * beard_c.x;
}

float beard_length(vec3 p) {
	// O fio é mais comprido no queixo; na lateral do maxilar ele fica rente, como na foto.
	float front = smoothstep(.72, 1.35, p.x) * mix(1., .36, smoothstep(.20, .54, abs(p.z)));
	// O comprido nasce no queixo. Embaixo do osso o fio é aparado: inteiro, ele descia colado na garganta.
	float low = smoothstep(6.95, 6.32, p.y) * mix(.22, 1., smoothstep(6.08, 6.30, p.y + .10 * smoothstep(1.0, 1.25, p.x)));
	// Barba curta medida na foto já está pintada na pele: os fios só dão a borda e o volume.
	float density = beard_cover(p, 0.);
	return mix(.045, .06 + min(beard_b.w * 1.55, .30 + .50 * beard_b.w), front * low) * mix(1., mix(.42, 1., smoothstep(.10, .30, beard_b.w)), furred)
		* smoothstep(.0, .68, density);
}

// As raízes junto ao nariz sobem quase na vertical. Depois do arco os fios
// se deitam e convergem para a cauda. A direção varia também entre os lados.
vec3 brow_strokes(vec3 skin, vec3 p, vec4 style, float drop, vec3 tint, float cut, float detail, float seed) {
	float u = (abs(p.z) - .335) / max(.08, style.x * 2.17);
	float side = sign(p.z);
	float tail = smoothstep(.21, 1.07, u);
	float growth = smoothstep(-1.17, -.66, u) * (1. - smoothstep(.58, 1.12, u));
	float offset = .008 * side * sin(seed * 5. + u);
	float rise = style.y * (1. - .67 * u * u) + style.z * u;
	float d = p.y - 7.48 - 2. * (drop + rise) + .048 * tail - offset;
	float group = hn(vec3(u * 8., d * 23., seed + side * 7.)) - .5;
	float tilt = mix(42., 217., smoothstep(-.98, .23, u)) + group * 30.;
	float fib = hn(vec3(31. * u - d * tilt, d * 57., seed + side * 4.));
	// A largura da ficha vem do retrato, desenhado para uma imagem pequena. Na escala do rosto ela virava uma tarja.
	float width = max(.012, style.w * 1.12) * (1. - .50 * tail - .13 * u);
	float margin = abs(d + .010 * group) / width;
	float gap = cut * (1. - smoothstep(.025, .092, abs(u - .45 - 1.35 * d)));
	float density = 1. - smoothstep(.06, 1.53, margin + (fib - .5) * .59 * detail);
	float k = density * growth * (1. - gap) * (.85 - .16 * group - .11 * (fib - .5) * detail);
	if (ultra_groom && detail > .001 && growth > .001 && margin < 2.4) {
		// A metade inferior sobe até a crista. Acima dela os fios
		// se deitam no sentido oposto, com falhas presas à raiz.
		float crest = smoothstep(-.37,.71, d / width);
		float along = mix(.10,.68,smoothstep(-.97,.08,u));
		float angle = along * (1. - 1.62 * crest) - .17 * group;
		float line = d - .014 * sin(u * 2.26 + seed + side) + .023 * group;
		vec2 stroke = vec2(u * .235, line);
		vec2 direction = normalize(vec2(along, angle + .19));
		vec2 axes = vec2(dot(stroke,direction), dot(stroke,vec2(-direction.y,direction.x)));
		float brush = hn(vec3(axes * vec2(21., 143.), side * 2. + seed * 8.));
		float shaft = smoothstep(.21,.77,brush * .75 + fib * .25);
		float tips = 1. - smoothstep(.12,2.14,margin + (brush - .5)*.61);
		float hairs = growth * (1. - gap) * tips * (.56 + .63 * shaft);
		k = mix(k, hairs, detail * .66);
		tint *= 1. + .52 * (shaft - .5) * detail;
	}
	return mix(skin, mix(tint, skin, .10) * (.83 + .44 * fib), clamp(k, 0., .86));
}

float feature(vec2 p, vec2 width) {
	vec2 q = p / width;
	return exp(-dot(q, q));
}

// Detalhes ancorados na topologia, inclusive quando a boca abre ou o
// lutador pisca. A pele fotografada já traz essa variação de cor.
vec3 face_accents(vec3 p, vec2 eye, float lashes, float beard, float detail) {
	float z = abs(p.z);
	vec3 color = vec3(1.);
	if (p.y > 7.05) {
		float upper = eye.y - .060 + 1.37 * eye.x * eye.x + .048 * eye.x;
		float lower = eye.y + .054 - .90 * eye.x * eye.x;
		float lash = feature(vec2(eye.x - .008, upper), vec2(.139, .022));
		float moist = feature(vec2(eye.x, lower), vec2(.125, .011));
		float tear = feature(eye - vec2(-.131, -.007), vec2(.032, .028));
		float trough = feature(vec2(eye.x + .03, lower + .082 - .15 * eye.x), vec2(.154, .034));
		color -= mix(.40, .74, lashes) * lash + vec3(.052, .084, .070) * trough;
		color += detail * (vec3(.16, .095, .09) * moist - vec3(.035, .26, .20) * tear);
	} else if (z < .35) {
		float nostril = feature(vec2(z - .115, p.y - 6.856 - .25 * (z - .115)), vec2(.052, .032));
		float tip = feature(vec2(z, p.y - 6.95), vec2(.13, .087));
		float philtrum = feature(vec2(z, p.y - 6.762), vec2(.036, .068));
		float bow = feature(vec2(z - .066, p.y - 6.705 + 1.32 * (z - .066) * (z - .066)), vec2(.091, .017));
		float lip = feature(vec2(z, p.y - 6.541 - .35 * z * z), vec2(.158, .032));
		float chin = feature(vec2(z, p.y - 6.441 - .31 * z * z), vec2(.171, .054));
		color -= vec3(.28, .38, .36) * nostril + vec3(-.043, .047, .053) * tip;
		color += (1. - beard) * (detail * (.13 * bow - .13 * philtrum) + vec3(.15, .19, .20) * lip - .15 * chin);
	}
	return color;
}

// Uma faixa de pele acompanha a abertura do olho. No retrato aberto
// ela pode conter a sombra do estúdio e até uma borda da esclera.
// Recuperar a pele ali preserva a sobrancelha, inclusive ao piscar.
// O alfa é a altura da dobra no mesmo referencial das rugas.
vec4 expression_folds(vec3 skin, vec3 tone, vec3 p, vec2 eye, vec4 action,
		float lid, float beard, float scan, float detail, float grain) {
	float tight = clamp(.56 * action.x + .8 * action.y + .32 * lid, 0., 1.);
	float crease = 0.;
	if (p.y > 7.04) {
		float edge = eye.y - .018 * eye.x;
		float span = feature(vec2(eye.x, edge), vec2(.208, .111));
		float rim = feature(vec2(eye.x, edge), vec2(.139, .056));
		float trough = edge + .102 - 1.28 * eye.x * eye.x;
		float lower = feature(vec2(eye.x + .006,trough),vec2(.153,.018));
		float pad = feature(vec2(eye.x + .006,trough - .028),vec2(.137,.026));
		// O sulco desce da cauda da pálpebra sobre a maçã ao apertar
		// os olhos. Dissolve-se no repouso, inclusive na reprise.
		float outer = eye.x - .222;
		float fold = feature(vec2(outer,edge + .017 + .42 * outer),vec2(.076,.012));
		float root = feature(vec2(eye.x, edge - .051 + 1.32 * eye.x * eye.x),vec2(.136,.015));
		skin = mix(skin, tone * vec3(.91,.85,.83), scan * (.45 * span + .45 * rim));
		skin *= 1. + .19 * span + .14 * pad - .19 * root * (1.-lid)
			- vec3(.056,.093,.091) * lower * (.83 + tight + action.w) - .17 * tight * fold;
		crease = .48 * lower - .28 * pad + .62 * tight * fold;
	} else {
		// A comissura escurece ao cerrar os dentes. Os sulcos do
		// vermelhão seguem a boca, com o brilho no lábio inferior.
		float x = abs(p.z);
		float lip = feature(vec2(x,p.y - 6.587 - .28*x*x),vec2(.192,.089));
		float ridge = feature(vec2(x,p.y - 6.554 - .32*x*x),vec2(.145,.034));
		float corner = feature(vec2(x - .219,p.y - 6.593),vec2(.055,.029));
		float groove = hn(vec3(99.*p.z + 15.*p.z*(p.y-6.6), 13.*p.y, grain)) - .5;
		float clean = 1. - beard;
		skin *= 1. + clean * (lip * vec3(.071,-.025,-.012) + ridge * (.12 + .20 * detail * groove)
			- corner * (.092 + .14 * tight));
		crease = clean * (.31 * lip * groove + .51 * corner * tight);
	}
	return vec4(skin, crease);
}
