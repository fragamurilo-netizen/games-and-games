shader_type spatial;
render_mode cull_disabled;
#include "cor_saida.gdshaderinc"
#include "contact_light.gdshaderinc"
// A camiseta de pano (shirt_3d.gd). Cada ponto do desenho é uma soma de até 16 pontos do pano simulado, com os pesos da
// superfície lisa que passa por eles. Os mesmos pesos dão as duas direções do tecido: delas saem a normal e o quanto a
// malha esticou ou sobrou ali, e é essa sobra que vira ruga fina.
// UV é o tecido aberto, em metros: s em volta do corpo (0 no meio do peito), t da costura do ombro para baixo.
uniform sampler2D weights : filter_nearest, repeat_disable; // índice, peso, e os pesos das derivadas em s e t
uniform sampler2D knots : filter_nearest, repeat_disable;
uniform sampler2D knots_rest : filter_nearest, repeat_disable;
uniform sampler2D wrinkles : filter_linear_mipmap_anisotropic, repeat_enable; // altura e as duas inclinações
uniform float round_s = 1.13; // volta do tronco, em metros
uniform vec4 main_c : source_color, color_conversion_disabled = vec4(.05, .05, .06, 1.);
uniform vec4 trim_c : source_color, color_conversion_disabled = vec4(.72, .55, .22, 1.);
uniform vec4 rib_c : source_color, color_conversion_disabled = vec4(.05, .05, .06, 1.);
uniform vec4 ink_c : source_color, color_conversion_disabled = vec4(.93, .92, .89, 1.);
uniform sampler2D prints : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable; // frente, costas: R tinta, G segunda cor
uniform float print_on = 0.;
uniform sampler2D marks : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable; // marcas pequenas, uma por linha
uniform vec3 mark_size : source_color, color_conversion_disabled = vec3(0.); // largura sobre altura de cada linha
uniform int design = 0; // 0 lisa, 1 raios no ombro e no lado, 2 retícula, 3 faixa do lado, 4 pala
uniform int piece = 0; // 0 camiseta, 1 roupão de cetim, 2 moletom, 3 paletó
uniform int neckwear = 0; // no paletó: 0 colarinho aberto, 1 gravata-borboleta, 2 gravata
uniform float waist_t = .484; // altura do cinto do roupão no tecido
uniform float seed = 0.;
uniform float worn = .25; // estampa gasta
uniform float damp = 0.; // suor no peito, nas costas e na axila
uniform bool still = false; // a malha já vem pronta e segue os ossos
varying vec2 fold_a; // sobra de pano: dupla volta do ângulo, com a força no comprimento
varying float spare;
varying vec3 dir_s;
varying vec3 dir_t;
varying flat float chart;
varying vec4 seam; // distância da gola, da cava, da barra e da costura do ombro: 1 = 6,4 cm
varying vec3 warp;
varying float satin;

void vertex() {
	chart = UV2.x;
	seam = COLOR;
	if (still) {
		// Dois dedos mais largo: sem o simulador ninguém empurra o pano para fora do braço que recua.
		float ease_k = .045 * smoothstep(.04, .3, seam.r) + (chart < .5 ? .12 * smoothstep(.40, .74, UV.y) : 0.);
		if (piece == 3) {
			// Na cava e no ombro as duas peças são uma costura só: afastadas pela normal de cada uma, abriam uma fresta.
			ease_k *= smoothstep(0., .30, min(seam.g, seam.a));
			// A manga do paletó fecha no pulso; a do moletom, que é a deste molde, é larga.
			if (chart > 1.5) ease_k -= .085 * smoothstep(.34, .54, UV.y);
		}
		VERTEX += NORMAL * ease_k;
		spare = .02;
		fold_a = vec2(.02, 0.);
		vec3 s0 = normalize(TANGENT - NORMAL * dot(TANGENT, NORMAL));
		dir_s = (MODELVIEW_MATRIX * vec4(s0, 0.)).xyz;
		dir_t = (MODELVIEW_MATRIX * vec4(cross(NORMAL, s0) * UV2.y, 0.)).xyz;
		visibility = contact_visibility((MODEL_MATRIX * vec4(VERTEX, 1.)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL));
	} else {
	vec3 p = vec3(0.);
	vec3 a = vec3(0.);
	vec3 b = vec3(0.);
	vec3 a0 = vec3(0.);
	vec3 b0 = vec3(0.);
	int first = VERTEX_ID * 16;
	int wide = textureSize(weights, 0).x;
	int span = textureSize(knots, 0).x;
	for (int k = 0; k < 16; k++) {
		int at = first + k;
		vec4 w = texelFetch(weights, ivec2(at % wide, at / wide), 0);
		int id = int(w.x + .5);
		ivec2 cell = ivec2(id % span, id / span);
		vec3 q = texelFetch(knots, cell, 0).xyz;
		vec3 r = texelFetch(knots_rest, cell, 0).xyz;
		p += q * w.y;
		a += q * w.z;
		b += q * w.w;
		a0 += r * w.z;
		b0 += r * w.w;
	}
	// Deformação do tecido em relação ao corte: a direção que mais encolheu é onde o pano sobra.
	float la = max(length(a0), .01);
	float lb = max(length(b0), .01);
	float ss = dot(a, a) / (la * la) - 1.;
	float tt = dot(b, b) / (lb * lb) - 1.;
	float st = (dot(a, b) - dot(a0, b0)) / (la * lb);
	float mid = .5 * (ss + tt);
	vec2 swing = vec2(.5 * (ss - tt), st);
	float r = length(swing);
	spare = clamp(-(mid - r) * .5, 0., .5);
	fold_a = r > 1e-4 ? -swing / r * spare : vec2(0.);
	NORMAL = normalize(cross(a, b)) * UV2.y;
	// A boca da manga abre meio dedo: a superfície lisa passa por dentro dos pontos, e o bíceps saía através dela.
	p += NORMAL * (chart > 1.5 ? .024 * (1. - smoothstep(.1, .9, seam.b)) : 0.);
	VERTEX = p;
	vec3 s1 = normalize(a);
	vec3 t1 = normalize(b - s1 * dot(b, s1));
	dir_s = (MODELVIEW_MATRIX * vec4(s1, 0.)).xyz;
	dir_t = (MODELVIEW_MATRIX * vec4(t1, 0.)).xyz;
	visibility = contact_visibility((MODEL_MATRIX * vec4(p, 1.)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL));
	}
}

float ch(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float cn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3. - 2. * f);
	return mix(mix(ch(i), ch(i + vec2(1., 0.)), f.x), mix(ch(i + vec2(0., 1.)), ch(i + vec2(1., 1.)), f.x), f.y);
}
float edge(float d, float w) { return clamp(d / max(w, 1e-6) + .5, 0., 1.); }

// Ponto corrido: 0 fora, 1 no fio. `along` corre a costura, 3 mm por ponto.
float stitch(float d, float along, float px) {
	float line = 1. - smoothstep(.0004, .0009 + px, abs(d));
	float gap = smoothstep(.18, .30, abs(fract(along / .0031) - .5) * 2.);
	return line * mix(gap, .72, smoothstep(.0006, .0016, px)) * clamp(.0016 / max(px, .0008), 0., 1.);
}

// Uma marca pequena de `marks`, centrada em `c`, com `h` metros de altura.
float mark(vec2 at, vec2 c, float h, int row) {
	float w = mark_size[row];
	if (w < .1) return 0.;
	vec2 q = (at - c) / h;
	q.x /= w;
	if (abs(q.x) > .5 || abs(q.y) > .5) return 0.;
	return texture(marks, vec2((q.x + .5) * w * 80. / 512., (float(row) + .5 + q.y * .96) / 3.)).r;
}

// Desenho sublimado no tecido. `side` é a distância da lateral do corpo, em metros.
float pattern(vec2 at, float side, float yoke, vec2 px) {
	float w = max(px.x, px.y);
	float k = 0.;
	if (design == 1) {
		// Lascas que descem do ombro e sobem da barra pela lateral.
		float lean = side * 1.35 + (at.y - .30) * .22;
		float band = smoothstep(.16, .02, side) * smoothstep(.16, .44, at.y);
		float cut = fract(lean / .019 + .35 * cn(vec2(at.y * 9., seed)));
		float wide = .78 * band * (.55 + .45 * cn(vec2(floor(lean / .019) * 3.7, at.y * 14. + seed)));
		k = edge(wide - cut, w / .019) * step(.01, band);
		if (wide < .03) k = 0.;
		float top = smoothstep(.060, .004, yoke);
		float c2 = fract((yoke * .9 + abs(at.x) * .25) / .016);
		if (top > .05) k = max(k, edge(.70 * top - c2, w / .016));
	} else if (design == 2) {
		// Retícula de pontos que cresce para a barra e para os lados.
		float heavy = max(smoothstep(.38, .70, at.y), smoothstep(.14, .02, side) * .8) * .62;
		mat2 turn = mat2(vec2(.707, .707), vec2(-.707, .707));
		vec2 c = fract(turn * at / .0105) - .5;
		k = edge(heavy * .62 - length(c), w / .0105) * step(.01, heavy);
		k = mix(k, heavy * heavy * 1.2, smoothstep(.003, .007, w));
	} else if (design == 3) {
		float d = abs(side - .018);
		k = edge(.021 - d, w) - edge(.0025 - abs(d - .014), w);
	} else if (design == 4) {
		k = edge(.118 + .022 * cos(at.x * 9.) - at.y, w);
	}
	return clamp(k, 0., 1.);
}

void fragment() {
	vec2 at = UV;
	vec2 px = fwidth(at);
	float w = length(px);
	float near = 1. - smoothstep(.0006, .0022, w);
	bool rib = chart > .5 && chart < 1.5;
	bool sleeve = chart > 1.5;
	vec3 col = main_c.rgb;
	float rough = .90;
	float relief_s = 0.;
	float relief_t = 0.;
	float cavity = 0.;
	float neck = seam.r * .064;
	float arm = seam.g * .064;
	float hem = seam.b * .064;
	float top = seam.a * .064;
	float ink = 0.;
	float thick = 0.;
	bool robe = piece == 1;
	float sheen = 0.;
	if (robe) {
		// Cetim: a cor do atleta, lapela, punho, barra e a beira da frente no vivo, e o cinto amarrado.
		float s = at.x;
		bool back = abs(s) > round_s * .25;
		float from_back = s > 0. ? s - round_s * .5 : s + round_s * .5;
		float facing_edge = 9.;
		float border = 9.;
		if (rib) {
			col = trim_c.rgb;
		} else if (sleeve) {
			border = hem - .058;
		} else {
			border = hem - .050;
			// A frente que passa por cima acaba quatro dedos para o lado esquerdo.
			if (!back) {
				float flap = s + .045 * smoothstep(.20, .42, at.y);
				facing_edge = flap;
				border = min(border, abs(flap - .024) - .024);
			}
			border = min(border, (back ? neck - .034 : neck - .046));
		}
		float edging = 1. - edge(border, w);
		col = mix(col, trim_c.rgb, rib ? 1. : edging);
		float line = stitch(border - .0035, sleeve || hem < .07 ? at.x : at.y, w) + stitch(border + .0042, sleeve || hem < .07 ? at.x : at.y, w);
		cavity -= .30 * (1. - smoothstep(.0, .0035 + w, abs(border)));
		if (facing_edge < 8.) cavity -= .62 * smoothstep(-.012, .0, facing_edge) * step(facing_edge, 0.) + .30 * (1. - smoothstep(.0, .003 + w, abs(facing_edge)));
		if (!sleeve && !rib) {
			if (back && print_on > .0) {
				vec2 q = vec2((-from_back + .17) / .34, (at.y - .095) / .34);
				if (q.x > .0 && q.x < 1. && q.y > .0 && q.y < 1.) {
					vec2 cover = textureGrad(prints, vec2((q.x + 1.) * .5, q.y), dFdx(at) / .34 * vec2(.5, 1.), dFdy(at) / .34 * vec2(.5, 1.)).rg;
					// Letra aplicada: outro cetim costurado por cima, com a beira em ponto cheio.
					ink = max(cover.r, cover.g);
					col = mix(col, trim_c.rgb, ink);
					cavity -= .30 * smoothstep(.05, .35, ink) * smoothstep(.95, .55, ink);
				}
			}
			if (!back) {
				float brand = mark(vec2(-s, at.y), vec2(.098, .175), .020, 0);
				col = mix(col, trim_c.rgb, brand);
			}
			float belt = abs(at.y - waist_t) - .029;
			float on = 1. - edge(belt, w);
			col = mix(col, trim_c.rgb, on);
			cavity *= mix(1., .25, on);
			cavity -= .45 * (1. - smoothstep(.0, .006 + w, abs(belt))) + .25 * smoothstep(.03, .0, belt) * (1. - on);
			line = mix(line, stitch(belt + .006, at.x, w) + stitch(belt + .030, at.x, w), on);
			// O pano franze em cima e embaixo do cinto apertado.
			float pinch = exp2(-max(belt, 0.) / .035) * (1. - on);
			relief_s += pinch * .95 * sin(at.x * 210. + 3. * cn(vec2(at.x * 30., seed)) + 9. * cn(at * 24.));
		}
		float pale = dot(col, vec3(.30, .59, .11));
		col = mix(col, pale > .45 ? col * .74 : col + .05, clamp(line, 0., 1.) * .5);
		rough = .46;
		sheen = 1.;
		thick = edging * .25;
	} else if (piece == 3) {
		// Paletó: lã lisa, lapela com entalhe, camisa e gravata por baixo, dois botões, bolsos com aba e três botões no punho.
		float s = at.x;
		bool back = abs(s) > round_s * .25;
		vec3 white = vec3(.70, .71, .73);
		// Na emenda de baixo da manga a volta recomeça do zero, e a largura do ponto na tela explodia ali num risco preto.
		if (sleeve) w = min(w, .003);
		float line = 0.;
		rough = .82;
		if (rib) {
			// O colarinho da camisa aparece um dedo acima da gola do paletó.
			col = white;
			cavity -= .22 * (1. - smoothstep(.0, .006, at.y));
			cavity -= neckwear > 0 ? .5 * (1. - smoothstep(.002, .006, abs(s))) : .0;
		} else if (sleeve) {
			float cuff = edge(.010 - hem, w);
			col = mix(col, white, cuff);
			cavity -= .45 * (1. - smoothstep(.0, .003 + w, abs(hem - .010)));
			vec2 q = vec2(abs(at.x) - round_s * .09, fract((hem - .024) / .016) - .5);
			if (hem > .024 && hem < .072) {
				float knob = length(vec2(q.x, q.y * .016)) - .0052;
				col = mix(col, main_c.rgb * .35 + .01, edge(-knob, w));
				cavity -= .25 * (1. - smoothstep(.0, .002 + w, abs(knob)));
			}
		} else {
			const float BUTTON = .425;
			float a = abs(s);
			float fall = clamp(at.y / BUTTON, 0., 1.);
			float open = .078 * pow(1. - fall, .82);
			bool front = !back;
			if (front && at.y < BUTTON && a < open) {
				col = white;
				rough = .74;
				float shade = smoothstep(.022, .0, open - a);
				cavity -= .42 * shade;
				float placket = neckwear == 2 ? 9. : abs(a - .012);
				cavity -= .12 * (1. - smoothstep(.0, .0015 + w, placket));
				float knob = length(vec2(s, (fract(at.y / .075) - .5) * .075)) - .0045;
				if (neckwear < 2) col = mix(col, neckwear == 1 ? vec3(.02) : white * .72, edge(-knob, w));
				if (neckwear == 2) {
					float y = at.y - .075;
					float half_w = y < .030 ? mix(.019, .013, clamp(y / .030, 0., 1.)) : mix(.015, .036, clamp((y - .030) / .30, 0., 1.));
					float tie = edge(half_w - a, w) * step(-.012, y);
					vec3 silk = trim_c.rgb * .55 + .01;
					silk *= 1. - .30 * edge(sin((at.y + s) / .011 * TAU) - .55, .12);
					col = mix(col, silk, tie);
					rough = mix(rough, .50, tie);
					cavity -= .30 * (1. - smoothstep(.0, .004 + w, abs(a - half_w))) * step(-.012, y);
					cavity -= .30 * (1. - smoothstep(.0, .003 + w, abs(y - .030))) * tie;
				} else if (neckwear == 1) {
					float y = abs(at.y - .094);
					float bow = edge(mix(.008, .023, smoothstep(.006, .048, a)) - y, w) * edge(.052 - a, w);
					col = mix(col, vec3(.018, .018, .021), bow);
					rough = mix(rough, .45, bow);
					cavity -= .35 * (1. - smoothstep(.0, .002 + w, abs(a - .009))) * bow;
				}
			} else if (front) {
				// Lapela: larga no peito, fecha no botão. O entalhe separa a gola dela.
				float flap = .070 * pow(1. - fall, .55) * smoothstep(.0, .05, BUTTON - at.y);
				float out_at = a - open;
				float notch = abs(at.y - .118 + (out_at - .05) * .45);
				bool on = at.y < BUTTON && out_at < flap;
				float cutin = smoothstep(.030, .055, out_at) * (1. - smoothstep(.004, .010, notch));
				if (on) {
					col = mix(neckwear == 1 ? main_c.rgb * .45 + .006 : main_c.rgb * 1.08 + .004, main_c.rgb * .55, cutin);
					rough = neckwear == 1 ? .48 : .80;
					thick = .5;
				}
				if (at.y < BUTTON) {
					cavity -= .46 * smoothstep(-.001, .0, out_at - flap) * exp2(-max(out_at - flap, 0.) / .006);
					line = max(line, stitch(out_at - flap + .0045, at.y, w) * .5);
					cavity += .10 * (1. - smoothstep(.0, .002 + w, abs(out_at - flap + .001)));
				} else {
					// Do botão para baixo a frente esquerda passa por cima e as pontas se abrem.
					float low = at.y - BUTTON;
					float rim = s + .014 - .9 * low * low;
					float gap = s + .014 + 2.6 * max(low - .07, 0.) * max(low - .07, 0.);
					cavity -= .50 * smoothstep(.004, .0, abs(rim)) + .30 * exp2(-max(-rim, 0.) / .008) * step(rim, 0.);
					line = max(line, stitch(rim - .006, at.y, w) * .5);
					if (gap > 0. && rim < 0. && low > .09) col *= .25;
				}
				for (int k = 0; k < 2; k++) {
					float knob = length(vec2(s - .006, at.y - BUTTON - .012 - float(k) * .095)) - .0085;
					col = mix(col, main_c.rgb * .35 + .012, edge(-knob, w));
					cavity -= .34 * (1. - smoothstep(.0, .003 + w, abs(knob)));
				}
				// Bolso do peito com o lenço e os dois de baixo, com aba.
				vec2 chest = vec2(-s - .118, at.y - .225 - (-s - .118) * .10);
				float welt = max(abs(chest.x) - .046, abs(chest.y) - .010);
				if (out_at > flap || at.y > BUTTON) {
					cavity -= .38 * (1. - smoothstep(.0, .0022 + w, abs(welt)));
					float cloth = max(abs(chest.x) - .036, abs(chest.y + .018 + .004 * sin(chest.x * 160.)) - .010);
					col = mix(col, neckwear == 0 ? trim_c.rgb * .7 : white, edge(-cloth, w));
					vec2 low = vec2(a - .175, at.y - .540);
					float aba = max(abs(low.x) - .070, abs(low.y) - .024);
					cavity -= .40 * (1. - smoothstep(.0, .0026 + w, abs(aba))) + .16 * exp2(-max(aba, 0.) / .006) * step(0., low.y);
					line = max(line, stitch(aba + .005, at.x + at.y, w) * .5);
				}
			} else {
				float from_back = s > 0. ? s - round_s * .5 : s + round_s * .5;
				cavity -= .22 * (1. - smoothstep(.0, .0024 + w, abs(from_back)));
				cavity -= .55 * (1. - smoothstep(.0, .004 + w, abs(from_back))) * step(.50, at.y);
				// A gola vira sobre as costas.
				cavity -= .36 * exp2(-max(neck - .034, 0.) / .005) * step(.034, neck);
			}
			cavity -= .22 * (1. - smoothstep(.0, .0024 + w, abs(abs(abs(s) - round_s * .25) - .035)));
		}
		float joint = sleeve ? arm : min(arm, top);
		if (!rib) cavity -= .30 * (1. - smoothstep(.0006, .0034 + w, joint));
		col = mix(col, col + .045, clamp(line, 0., 1.) * .5);
		// Sarja de lã: o fio corre em diagonal e só se vê de perto.
		float twill = sin((at.x + at.y) / .0016 * TAU) * (1. - smoothstep(.00020, .00070, w));
		col *= 1. + .07 * twill + .10 * (cn(at * 420.) - .5) * near;
	} else if (rib) {
		// Gola canelada: nervuras de 2,6 mm na altura da tira.
		col = rib_c.rgb;
		float turn = at.x / .0026 * TAU;
		float seen = 1. - smoothstep(.0005, .0013, px.x);
		relief_s += .55 * cos(turn) * seen;
		cavity -= (.5 - .5 * sin(turn)) * .22 * seen;
		cavity -= .30 * (1. - smoothstep(.0, .0035, at.y));
	} else {
		// O meio das costas fica em s = meia volta. Na manga, s = 0 é o alto.
		float s = at.x;
		bool back = abs(s) > round_s * .25;
		float from_back = s > 0. ? s - round_s * .5 : s + round_s * .5;
		vec2 face = vec2(back ? -from_back : -s, at.y); // lida por quem olha
		float side = abs(abs(s) - round_s * .25);
		if (!sleeve) {
			float k = pattern(vec2(face.x, at.y), side, top, px);
			col = mix(col, trim_c.rgb, k);
			if (print_on > .0) {
				// 34 cm de largura por 34 de altura, 7 cm abaixo da gola na frente e 5 atrás.
				vec2 q = vec2((face.x + .17) / .34, (face.y - (back ? .075 : .120)) / .34);
				if (q.x > .0 && q.x < 1. && q.y > .0 && q.y < 1.) {
					vec2 uv = vec2((q.x + (back ? 1. : 0.)) * .5, q.y);
					vec2 cover = textureGrad(prints, uv, dFdx(at) / .34 * vec2(.5, 1.), dFdy(at) / .34 * vec2(.5, 1.)).rg;
					// Tinta gasta: falha em grãos e quebra nas dobras.
					float grain = cn(at * 1100.) * .30 + cn(at * 310. + 7.) * .38 + cn(at * 70. + 3.) * .32;
					float gone = smoothstep(.79 - worn * .40, .87 - worn * .36, grain + .9 * spare);
					cover *= 1. - gone * (.55 + .45 * near);
					col = mix(col, trim_c.rgb, cover.g);
					col = mix(col, ink_c.rgb, cover.r);
					ink = max(cover.r, cover.g);
				}
			}
			// Marca da casa embaixo da gola, atrás, e a etiqueta tecida perto da barra.
			float brand = back ? mark(face, vec2(0., .052), .013, 0) : mark(face, vec2(.098, .135), .017, 0);
			col = mix(col, ink_c.rgb, brand);
			ink = max(ink, brand);
			if (!back) {
				vec2 tag = (vec2(face.x, hem) - vec2(.175, .040)) / vec2(.024, .0105);
				float box = max(abs(tag.x), abs(tag.y));
				if (box < 1.) {
					vec3 cloth = mix(ink_c.rgb, trim_c.rgb, .25);
					float word = mark(vec2(face.x, -hem), vec2(.175, -.040), .0125, 0);
					col = mix(cloth, main_c.rgb * .8, word);
					thick = 1. - smoothstep(.90, 1., box);
					rough = .68;
					cavity -= .25 * smoothstep(.86, 1., box);
				}
			}
		} else {
			float k = design == 1 || design == 3 ? edge(.0185 - abs(hem - .040), w) : 0.;
			if (design == 1) k *= edge(.5 - fract((hem + at.x * .5) / .012), w / .012);
			if (design == 4) k = edge(.024 - hem, w);
			col = mix(col, trim_c.rgb, k);
			float brand = mark(vec2(at.x * (chart > 2.5 ? -1. : 1.), at.y), vec2(.0, .105), .020, 1);
			col = mix(col, ink_c.rgb, brand);
			ink = max(ink, brand);
		}
		// Barra de duas agulhas: dobra de 2,2 cm com os dois fios.
		float line = max(stitch(hem - .0205, at.x, w), stitch(hem - .0262, at.x, w));
		float fold = smoothstep(.0235, .0205, hem);
		cavity -= .16 * (1. - smoothstep(.0, .0028, abs(hem - .0272))) * near;
		relief_t += .16 * (1. - smoothstep(.0, .0035, abs(hem - .0260))) * near;
		// Costura da cava e do ombro: um degrau com sombra de um lado.
		float joint = min(arm, top);
		cavity -= .34 * (1. - smoothstep(.0006, .0030 + w, joint));
		line = max(line, stitch(joint - .0062, sleeve ? at.x : at.y, w) * .8);
		// Pesponto em volta da gola.
		line = max(line, stitch(neck - .0060, at.x, w));
		cavity -= .30 * (1. - smoothstep(.0, .0026 + w, neck));
		float pale = dot(col, vec3(.30, .59, .11));
		col = mix(col, pale > .45 ? col * .72 : col + .055, line * .62);
		cavity -= .10 * line;
		thick = max(thick, fold * .3);
	}
	// Ruga fina: quatro direções fixas, cada uma com a força da sobra naquela direção.
	float idle = rib ? 0. : .0025 + .0045 * smoothstep(.20, .62, at.y);
	float ease = (1. - .75 * thick) * (rib ? .15 : 1.) * (piece == 3 ? .30 : 1.); // a entretela do paletó segura a ruga
	vec2 dir = fold_a / max(spare, 1e-3);
	float rise = 0.;
	for (int k = 0; k < 4; k++) {
		float ang = float(k) * .7853982;
		float turn = cos(2. * ang) * dir.x + sin(2. * ang) * dir.y;
		float share = ease * (max(spare - .012, 0.) * pow(max(turn, 0.), 3.) + idle * (k == 0 ? 1. : k == 2 ? .1 : .35));
		if (robe) share = min(share, .016); // o franzido do cinto não vira veio de madeira
		vec2 across = vec2(cos(ang), sin(ang));
		vec2 q = vec2(dot(at, across), dot(at, vec2(-across.y, across.x)));
		vec3 m = texture(wrinkles, q * 2. + vec2(.37, .61) * float(k) + chart * .29 + seed).rgb * 2. - 1.;
		// A altura cresce com a raiz da sobra: é o arco que cabe no pano que encurtou.
		float tall = sqrt(share) * (robe ? .62 : 1.5); // no cetim cada ruga já brilha
		vec2 slope = m.gb * 2.2 * tall;
		relief_s += slope.x * across.x - slope.y * across.y;
		relief_t += slope.x * across.y + slope.y * across.x;
		rise += m.r * tall;
	}
	cavity += clamp(rise * .16, -.14, .05);
	// Malha de algodão: colunas de ponto a cada 0,9 mm, e a fibra que arrepia.
	if (robe) {
		// O cetim marca a trama só de muito perto.
		col *= 1. + .03 * sin(at.y / .0006 * TAU) * (1. - smoothstep(.0001, .0003, w));
	} else if (piece == 2 && !rib) {
		// Moletom flanelado: punho e barra de ribana, bolso canguru.
		float band = (sleeve ? .062 : .058) - hem;
		if (band > 0.) {
			float turn2 = at.x / .0034 * TAU;
			float seen2 = 1. - smoothstep(.0006, .0016, px.x);
			relief_s += .60 * cos(turn2) * seen2;
			col *= .97 - .16 * (.5 - .5 * sin(turn2)) * seen2;
		}
		col *= 1. - .30 * (1. - smoothstep(.0, .004 + w, abs(band)));
		if (!sleeve && abs(at.x) < round_s * .25) {
			vec2 q = vec2(abs(at.x), hem - .058);
			float slant = .165 - clamp((q.y - .045) / .13, 0., 1.) * .062;
			float pocket = max(q.x - slant, q.y - .175);
			col *= 1. - .34 * (1. - smoothstep(.0, .0035 + w, abs(pocket))) * step(0., q.y);
			col = mix(col, dot(col, vec3(.3, .6, .1)) > .45 ? col * .75 : col + .05, stitch(pocket + .006, at.x + at.y, w) * .6 * step(0., q.y));
		}
	}
	float knit = robe || piece == 3 ? 0. : sin(at.x / .0009 * TAU) * sin(at.y / .0012 * TAU);
	float fuzz = cn(at * 900.) - .5;
	float close = 1. - smoothstep(.00012, .00040, w);
	col *= 1. + .07 * knit * close + (robe ? .02 : .10) * fuzz * near * (1. - ink);
	relief_s += robe || piece == 3 ? 0. : .10 * cos(at.x / .0009 * TAU) * close;
	// Suor que passa para o pano no peito, no meio das costas e embaixo do braço.
	if (damp > .01 && !rib) {
		float wet = cn(at * 9. + seed) * .5 + cn(at * 27.) * .25;
		float mid = sleeve ? smoothstep(.10, .0, arm) * smoothstep(.10, .22, abs(at.x)) : max(exp2(-pow(min(abs(at.x), abs(abs(at.x) - round_s * .5)) / .085, 2.)) * smoothstep(.62, .18, at.y) , smoothstep(.055, .0, arm) * smoothstep(.12, .26, at.y));
		float k = smoothstep(.55, .75, mid * (.6 + damp) + wet * .55) * damp;
		col *= 1. - k * vec3(.40, .37, .33);
		rough = mix(rough, .62, k);
	}
	col *= 1. + cavity;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float flip = FRONT_FACING ? 1. : -1.;
	vec3 ts = normalize(dir_s);
	vec3 tt = normalize(dir_t);
	vec2 tilt = vec2(relief_s, relief_t);
	tilt *= inversesqrt(1. + .55 * dot(tilt, tilt));
	n = normalize(n - (ts * tilt.x + tt * tilt.y) * flip);
	NORMAL = n;
	warp = tt;
	if (!FRONT_FACING) col *= robe ? .84 : .42; // o roupão é forrado do mesmo cetim
	ALBEDO = clamp(col, 0., 1.) * visibility;
	ROUGHNESS = mix(rough, .74, ink * .7 * (1. - sheen));
	SPECULAR = .16 + .24 * sheen;
	satin = sheen;
	COR_SAIDA
}

// Algodão grosso, sem face lisa: a mesma conta da polo do árbitro em human_cloth.
void light() {
	float below = max(0., -dot(NORMAL, VIEW_MATRIX[1].xyz));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? .050 + .150 * below : .029 * below * ATTENUATION);
	float nl = max(dot(NORMAL, LIGHT), 0.);
	float wrap = max(0., (dot(NORMAL, LIGHT) + .36) / 1.36) * .86;
	float view = clamp(dot(NORMAL, VIEW), 0., 1.);
	float grazing = 1. - view;
	float polish = 1. - ROUGHNESS;
	float nap = .00156 + .0064 * polish + (.014 + .013 * ROUGHNESS) * grazing * grazing * grazing;
	vec3 half_dir = normalize(VIEW + LIGHT);
	float across = dot(cross(NORMAL, warp), half_dir);
	float nh = clamp(dot(NORMAL, half_dir), 0., 1.);
	nap += exp2(-19. * across * across) * pow(nh, 10. + 14. * polish) * (.004 + polish * .025);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap * (1. - .062 * nl) / PI;
	if (satin > .5) {
		// O brilho do cetim corre atravessado ao fio: uma faixa larga e macia, na cor do pano.
		float band = exp2(-5.5 * across * across) * pow(nh, 5.);
		float thin = exp2(-40. * across * across) * pow(nh, 22.);
		SPECULAR_LIGHT += mix(vec3(1.), ALBEDO * 2.4 + .12, .72) * visibility * (band * .085 + thin * .11) * wrap * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
	}
	float dark = 1. - clamp(dot(ALBEDO, vec3(.28, .60, .12)), 0., 1.);
	SPECULAR_LIGHT += vec3(1.) * visibility * nap * .55 * (.65 + .35 * dark) * wrap * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
}
