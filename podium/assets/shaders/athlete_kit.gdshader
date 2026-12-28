shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, alpha_to_coverage;
#define CLOTH
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"
uniform vec4 pitch_top = vec4(0.0);
uniform vec4 pitch_shorts = vec4(0.0);
uniform float pitch_spray = 0.0;
uniform float suor = 0.0;
uniform float cloth_water = 0.0;
global uniform float stadium_rain;
uniform float absorption = 0.68;
uniform sampler2D dobras : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D malha : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tecido : filter_linear_mipmap_anisotropic, repeat_enable;     // fio modelado: tools/content/gerar_tecidos.py
uniform float tecido_escala = 66.0;                                             // repetições por metro
// Desenho e encaixe do cós escolhidos em Kits.make.
const int CUT_BASE = 0;
const int CUT_SPRINT = 1;
const int CUT_AQUATIC = 2;
const int CUT_POLO = 3;
const int CUT_GYM = 4;
const int CUT_WEIGHT = 5;
const int CUT_WRESTLING = 6;
const int CUT_GI = 7;
const int CUT_BOXING = 8;
const int CUT_FENCING = 9;
const int CUT_FOOTBALL = 10;
const int CUT_KEEPER = 11;
const int CUT_HOCKEY = 12;
const int CUT_RUGBY = 13;
const int CUT_BASKETBALL = 14;
const int CUT_VOLLEYBALL = 15;
const int CUT_BEACH = 16;
const int CUT_RACKET = 17;
const int CUT_CYCLING = 18;
const int CUT_ROWING = 19;
const int CUT_NEOPRENE = 20;
const int CUT_VEST = 21;
const int CUT_PRECISION = 22;
const int CUT_RIDING = 23;
const int CUT_SKATE = 24;
const int CUT_CLIMBING = 25;
const int CUT_BASEBALL = 26;
const int CUT_CRICKET = 27;
const int CUT_OFFICIAL = 28;
const int CUT_STAFF = 29;
uniform int design = 0;
uniform int panel_cut = 0;
#include "kit_supplier.gdshaderinc"
uniform bool tucked = false;
uniform bool undershirt = false;
uniform float seed = 0.0;
uniform float tela = 0.0;           // painéis de tela nas axilas e nas costas
uniform float brilho = 0.0;         // cristais do collant
uniform float elastico = 0.0;       // cós largo de elástico na peça de baixo
uniform float belt_bot = 0.0;      // cinto com passadores na calça
uniform int sub = 0;                // estampa tom sobre tom da camisa (0 = lisa)
uniform float sub_forca = 1.0;
uniform float crest = 0.0;          // escudo no peito esquerdo
uniform float lateral_cheia = 0.0;  // painel lateral na segunda cor (1) ou no mesmo tom (0)
uniform float recorte = 1.0;        // força das cores dos painéis do molde
uniform int punho = 0;              // 1 uma faixa, 2 duas, 3 canelado largo
uniform int gola = 0;               // 1 polo, 2 com botões, 3 V transpassado
uniform int num_estilo = 0;         // 0 contorno, 1 cheio, 2 sombra, 3 vazado
uniform float num_escala = 1.0;
// Casca do uniforme: UV2.x = 0 peça de cima, 1 peça de baixo, 2 saia; UV2.y = folga (dobras aparecem mais)

// Filetes em metros. A cobertura média de um fio fino cai com a distância.
float stitch(float offset, float radius, float pixel) {
	float aa = max(0.00015, pixel * 0.58);
	return (1.0 - smoothstep(max(0.0, radius - aa), radius + aa, abs(offset))) * min(1.0, radius / aa);
}

#include "kit_crest.gdshaderinc"
#include "kit_combat.gdshaderinc"
#include "kit_competition.gdshaderinc"
#include "kit_sand.gdshaderinc"
#include "kit_tailoring.gdshaderinc"
#include "kit_basket.gdshaderinc"

// O número é uma película de cor única. Quatro amostras da mesma fonte
// formam uma borda fina mesmo quando o algarismo cruza uma listra da camisa.
vec3 transfer(vec3 c, bool back, vec2 center, vec2 size, ivec3 glyph_ids, int count, float pixel) {
	float stroke = clamp(pixel * 0.76, 0.045 * size.y, 0.14 * size.y);
	if (abs(c0.x * 0.19 * (back ? -1.0 : 1.0) - center.x) > size.x + stroke || abs(c1.z - center.y) * torso_m > size.y + stroke) {
		return c;
	}
	float fill = text_mask(back, center, size, glyph_ids, count);
	if (num_estilo != 1 && pixel < stroke * 2.5) {
		// quatro amostras servem à borda (0), à sombra (2) e ao algarismo vazado (3)
		float afasta = num_estilo == 3 ? 1.5 : (num_estilo == 2 ? 0.8 : 1.0);
		vec2 desvio = num_estilo == 2 ? vec2(1.0, -1.0) * stroke : vec2(0.0);
		vec2 u = vec2(stroke * afasta, 0.0);
		vec2 v = vec2(0.0, stroke * afasta / torso_m);
		vec2 base = center + desvio * vec2(1.0, 1.0 / torso_m);
		vec4 em_volta = vec4(text_mask(back, base + u, size, glyph_ids, count), text_mask(back, base - u, size, glyph_ids, count),
			text_mask(back, base + v, size, glyph_ids, count), text_mask(back, base - v, size, glyph_ids, count));
		float perto = 1.0 - smoothstep(1.5 * stroke, 2.5 * stroke, pixel);
		if (num_estilo == 3) {
			float dentro = min(min(em_volta.x, em_volta.y), min(em_volta.z, em_volta.w));
			return mix(c, text_col, fill * (1.0 - 0.94 * dentro * perto));
		}
		float edge = max(max(em_volta.x, em_volta.y), max(em_volta.z, em_volta.w));
		vec3 outline = dot(text_col, vec3(0.30, 0.59, 0.11)) > 0.40 ? vec3(0.012, 0.019, 0.042) : vec3(0.92);
		c = mix(c, num_estilo == 2 ? top_col3 : outline, 0.87 * edge * perto);
	}
	return mix(c, text_col, fill);
}

// Nome em tira própria: país no peito, em arco suave, ou sobrenome nas costas. A mesma película e a mesma borda do número.
uniform sampler2D nome_peito : filter_linear_mipmap, repeat_disable;
uniform sampler2D nome_costas : filter_linear_mipmap, repeat_disable;
uniform bool letra_bloco = false;    // números e nomes no alfabeto de cantos cortados
uniform float nome_arco = 0.85;      // curva do nome no peito
uniform vec2 nome_prop = vec2(0.0);  // largura sobre altura de cada tira; 0 = sem nome

float nome_tinta(bool back, vec2 p, vec2 h) {
	vec2 uv = p / h * 0.5 + 0.5;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	uv.y = 1.0 - uv.y;
	return back ? textureLod(nome_costas, uv, 0.0).r : textureLod(nome_peito, uv, 0.0).r;
}

vec3 nome(vec3 c, bool back, float cy, float alto, float largo, float arco, float pixel) {
	float prop = back ? nome_prop.y : nome_prop.x;
	// nome comprido estreita a letra um pouco antes de encolher
	vec2 h = vec2(alto * prop, alto);
	float sobra = max(1.0, h.x / largo);
	h /= vec2(sobra, pow(sobra, 0.55));
	float x = c0.x * 0.19 * (back ? -1.0 : 1.0);
	vec2 p = vec2(x, (c1.z - cy) * torso_m + arco * x * x);
	if (back && letra_bloco) {
		// nas costas o nome acompanha um círculo: cada letra gira junto com a curva
		const float RAIO = 0.215;
		vec2 q = vec2(x, (c1.z - cy) * torso_m + RAIO);
		p = vec2(atan(q.x, q.y) * RAIO, length(q) - RAIO);
	}
	float traco = clamp(pixel * 0.76, 0.06 * h.y, 0.18 * h.y);
	if (abs(p.x) > h.x + traco || abs(p.y) > h.y + traco) {
		return c;
	}
	float tinta = nome_tinta(back, p, h);
	float borda = 0.0;
	if (num_estilo != 1 && pixel < traco * 2.5) {
		borda = max(max(nome_tinta(back, p + vec2(traco, 0.0), h), nome_tinta(back, p - vec2(traco, 0.0), h)),
			max(nome_tinta(back, p + vec2(0.0, traco), h), nome_tinta(back, p - vec2(0.0, traco), h)));
		vec3 outline = dot(text_col, vec3(0.30, 0.59, 0.11)) > 0.40 ? vec3(0.012, 0.019, 0.042) : vec3(0.92);
		c = mix(c, outline, 0.87 * borda * (1.0 - smoothstep(1.5 * traco, 2.5 * traco, pixel)));
	}
	return mix(c, text_col, tinta);
}

vec3 lettering(vec3 c, float d, float pixel) {
	if (bib > 0.5 || c0.z > 0.5) {
		return kit_text(c, d);
	}
	bool back = c0.y < 0.0;
	int side = back ? 2 : 1;
	if ((back ? nome_prop.y : nome_prop.x) > 0.0) {
		if (back) {
			c = letra_bloco ? nome(c, true, 0.862, 0.0265, 0.119, 0.0, pixel) : nome(c, true, 0.845, 0.0215, 0.128, 0.55, pixel);
		} else {
			float cima = 0.985 - top_neck.x - (trim_w + 0.030) / torso_m;
			c = nome(c, false, min(0.725, cima), letra_bloco ? 0.0270 : 0.0235, letra_bloco ? 0.118 : 0.104, nome_arco, pixel);
		}
	} else if ((code.w & side) != 0) {
		float cy = (back && (number.w & 2) != 0) ? 0.88 : 0.74;
		// O país fica abaixo do debrum inclusive no macacão de luta.
		if (!back) {
			cy = min(cy, 0.985 - top_neck.x - (trim_w + 0.034) / torso_m);
		}
		c = transfer(c, back, vec2(0.0, cy), vec2(0.08, 0.026), code.xyz, 3, pixel);
	}
	if ((number.w & side) != 0) {
		int n = number.y < 0 ? 1 : 2;
		bool large = design == CUT_BASKETBALL;
		vec2 h = back ? vec2(0.06 * float(n), 0.10) : (large ? vec2(0.047 * float(n), 0.081) : vec2(0.026 * float(n), 0.042));
		if (letra_bloco) {
			// o algarismo em bloco já enche a casa: proporção de camisa de seleção, 12 cm na frente e 20 cm nas costas
			h = back ? vec2(0.054 * float(n), 0.104) : (large ? vec2(0.041 * float(n), 0.070) : vec2(0.025 * float(n), 0.042));
		}
		float cy = back ? 0.62 : (large ? 0.515 : max(0.58, top_hem + 0.12));
		if (design == CUT_BEACH && top_hem > 0.36) {
			// Uma regata curta precisa de uma caixa menor, centrada
			// entre a barra e a cava, inclusive vista de costas.
			cy = mix(top_hem, 0.917, back ? 0.515 : 0.408);
			h = back ? vec2(0.039,0.061) : vec2(0.025,0.037);
		}
		if (back && design == CUT_SKATE) {
			cy = 0.591;
			h.y = 0.084;
		}
		if (!back && (design == CUT_FOOTBALL || design == CUT_KEEPER || design == CUT_HOCKEY || design == CUT_VOLLEYBALL)) {
			cy = 0.653;
		}
		h *= num_escala;
		c = transfer(c, back, vec2(0.0, cy), h, ivec3(number.xy, -1), n, pixel);
	}
	return c;
}

#include "kit_street.gdshaderinc"

// Gola escolhida no ateliê, por cima de qualquer molde. d: distância até a borda do decote, em metros.
vec3 gola_feita(vec3 c, float d, float pixel, inout float height) {
	float x = c0.x * 0.19;
	float ax = abs(x);
	bool frente = c0.y > 0.0;
	float abaixo = (0.985 - top_neck.x - c1.z) * torso_m;      // quanto desceu a partir do fundo do decote
	float s = max(pixel, 0.00035);
	if (gola == 3) {
		// uma ponta da tira passa por cima da outra e fica presa por um pesponto
		if (frente) {
			float aba = x * 0.62 - abaixo;
			float dobra_v = stitch(aba + 0.013, 0.0012, s) * smoothstep(-0.022, -0.014, x) * (1.0 - smoothstep(0.018, 0.026, x));
			c *= 1.0 - 0.42 * dobra_v;
			height += 0.0012 * dobra_v;
		}
		return c;
	}
	// carcela com botões, com a aba de cima costurada em volta
	float altura = gola == 1 ? 0.104 : 0.128;
	if (frente && ax < 0.03 && abaixo > -0.01 && abaixo < altura + 0.02) {
		float borda_c = min(0.0145 - ax, altura - abaixo);
		float tira = smoothstep(-s, s, borda_c);
		c *= 1.0 - 0.30 * exp(-max(-borda_c, 0.0) / 0.0022) * (1.0 - tira);
		c = mix(c, gola == 2 ? mix(top_col, trim_col, 0.12) : top_col * 0.96, tira);
		c *= 1.0 - 0.30 * stitch(borda_c - 0.0028, 0.0005, s) * step(0.35, fract(abaixo * 420.0));
		float passo = gola == 1 ? 0.042 : 0.036;
		float k = clamp(floor((abaixo - 0.012) / passo + 0.5), 0.0, gola == 1 ? 1.0 : 2.0);
		float r = length(vec2(x, abaixo - 0.016 - k * passo));
		float botao = 1.0 - smoothstep(0.0050 - s, 0.0050 + s, r);
		c *= 1.0 - 0.35 * (1.0 - smoothstep(0.0050, 0.0078, r)) * (1.0 - botao);
		float furo = 1.0 - smoothstep(0.0006, 0.0006 + s, abs(length(vec2(abs(x) - 0.0013, abs(abaixo - 0.016 - k * passo) - 0.0013))));
		c = mix(c, vec3(0.90, 0.91, 0.93) * (1.0 - 0.6 * furo) * (0.86 + 0.14 * smoothstep(0.0036, 0.0030, r)), botao);
		height += 0.0011 * tira + 0.0019 * botao;
	}
	if (gola == 1) {
		// aba dobrada: acompanha o decote por fora e termina em ponta de cada lado da carcela
		float aba = (frente ? 0.046 : 0.040) - d;
		if (frente) {
			aba = min(aba, (ax * 1.10 - abaixo + 0.003) * 0.67);
		}
		float por_cima = smoothstep(-s, s, aba);
		c *= 1.0 - 0.46 * exp(-max(-aba, 0.0) / 0.0042) * (1.0 - por_cima);
		float cana = 0.5 + 0.5 * sin((c0.x * 0.19 + c0.y) * 2100.0);
		vec3 malha_g = trim_col * (1.0 - 0.10 * cana * (1.0 - smoothstep(0.0009, 0.0030, pixel)));
		malha_g = mix(malha_g, top_col3, 0.92 * stitch(aba - 0.0068, 0.0013, s));
		c = mix(c, malha_g, por_cima);
		height += 0.0026 * smoothstep(-0.0008, 0.0016, aba);
	}
	return c;
}

// Detalhes de construção. Primeiro os painéis, depois números e escudos.
vec3 panels(vec3 c, bool bottom, bool skirt, float pixel, inout float height) {
	float t = c1.z;
	float x = c0.x * 0.19;
	float ax = abs(x);
	bool sleeve = c0.z > 0.5;
	bool front = c0.y > 0.0;
	float side = abs(c0.y - 0.01);
	float arm = c1.x;
	float leg = c1.y;
	float lateral = smoothstep(0.075, 0.117, ax);
	float s = max(pixel, 0.00035);
	float aa = s / torso_m;
	vec3 white = vec3(0.93, 0.94, 0.97);
	vec3 navy = vec3(0.008, 0.017, 0.038);
	if (design == CUT_AQUATIC || design == CUT_POLO) {
		// Tecido hidrorrepelente com costura soldada. A faixa curva continua
		// no macacão feminino e deixa a marca do país na coxa do nadador.
		float line = ax - (0.096 + 0.032 * sin(t * 6.4 - 0.6));
		float panel = smoothstep(-s, s, line);
		float taper = smoothstep(-0.58, -0.02, t);
		// União plana sem pesponto aparente. A fita é ligeiramente
		// mais escura e os dois bordos curvam com o recorte lateral.
		float bonded = stitch(line+0.008,0.0055,s);
		float seam = stitch(abs(line+0.008)-0.0051,0.00082,s);
		float band = stitch(line - 0.012, 0.008, s);
		c = mix(c, top_col2, 0.58 * panel);
		c = mix(c, top_col3, band * (0.30 + 0.65 * taper));
		c *= 1.0 - 0.18*bonded;
		c = mix(c, white, 0.34 * seam);
		height += 0.00023*bonded - 0.00012*seam;
		if (design == CUT_POLO) {
			float arc = t - 0.44 - 0.12 * sin(c0.x * 2.8);
			c = mix(c, top_col2, 0.85 * smoothstep(-aa, aa, -arc));
			c = mix(c, top_col3, stitch(arc - 0.03, 0.011, aa));
		}
		if (bottom && top_on < 0.5 && front) {
			float ty = bot_waist - 0.076;
			c = transfer(c, false, vec2(0.053, ty), vec2(0.039, 0.014), code.xyz, 3, s);
		}
	} else if (design == CUT_GYM || design == CUT_SPRINT || design == CUT_BEACH) {
		if (!bottom || (elastico < 0.5 && design != CUT_GYM)) {
			c = performance_panels(c,bottom,s,height);
		}
	} else if (design == CUT_WEIGHT || design == CUT_WRESTLING || design == CUT_ROWING || design == CUT_CLIMBING) {
		// Costados dos macacões e peças de compressão.
		float flare = abs(t - 0.36);
		float curve = ax - 0.137 + 0.079 * flare;
		if (design == CUT_WEIGHT) {
			curve += 0.025 * smoothstep(0.02, 0.40, t);
		}
		float panel = smoothstep(-s, s, curve);
		c = mix(c, bottom ? bot_col2 : top_col2, 0.78 * panel);
		c = mix(c, top_col3, stitch(curve + 0.0065, 0.0021, s));
		height += stitch(curve, 0.0016, s) * 0.00055;
		if (design == CUT_WRESTLING && bottom) {
			c = mix(c, top_col2, stitch(leg - bot_leg + 0.060, 0.025, s / limbs_m));
		}
	} else if (design == CUT_BASKETBALL) {
		c = basket_panels(c, bottom, s, height);
	} else if (design == CUT_BOXING) {
		// O cetim de boxe recebe a faixa branca de competição nas laterais.
		float width = bottom ? 0.023 + 0.019 * smoothstep(0.08,bot_leg,leg) : 0.022 + 0.011 * smoothstep(0.38,0.68,t);
		width += 0.007 * cos(12.0 * t) * lateral;
		float panel = lateral * (1.0 - smoothstep(width - s, width + s, side));
		float welt = lateral * stitch(side - width - 0.007, 0.0026, s);
		c = mix(c, white, panel * 0.95);
		c = mix(c, white, welt);
		height += 0.00065 * welt;
	} else if (design == CUT_KEEPER) {
		// A proteção se estende do quadril à costura lateral. Na camisa,
		// o recorte do ombro aponta para a pala sob o braço.
		if (bottom) {
			float arc = side + 0.044 * smoothstep(0.13, 0.38, leg) - 0.061;
			float panel = lateral * (1.0 - smoothstep(-s,s,arc));
			float pipe = lateral * stitch(arc + 0.006, 0.0018, s);
			c = mix(c, navy, panel);
			c = mix(c, top_col3, pipe);
			height += 0.0016 * panel + 0.00062 * pipe;
		} else if (sleeve) {
			float down = arm * arm_m;
			float z = c0.y - eixo_braco.y;
			float line = (arm - 0.355) * arm_m - 0.60 * z;
			float pip = stitch(line + 0.009, 0.0022, s);
			float slash = (fract(line * 41.0) - 0.5) / 41.0;
			float stripe = stitch(slash, 0.0046, s) * smoothstep(0.0, 0.19, arm);
			c = mix(c, top_col2, 0.53 * stripe);
			c = mix(c, navy, smoothstep(-s,s,line));
			c = mix(c, top_col3, pip);
			// Seis almofadas costuradas sobre o dorso do cotovelo.
			float y = (arm - 0.535) * arm_m;
			float mask = max(abs(y) - 0.071 + 0.40 * max(0.0,z + 0.014), z - 0.019);
			float pad = 1.0 - smoothstep(-s, s, mask);
			float seam = stitch(mask + 0.0035, 0.0009, s);
			float groove = (fract((y + 1.42 * z * z) * 43.0) - 0.5) / 43.0;
			float quilt = smoothstep(0.0006, 0.006, abs(groove)) * pad;
			vec3 shell = mix(navy, vec3(0.044,0.059,0.084), quilt);
			c = mix(c, shell, pad);
			c = mix(c, top_col, 0.54 * seam + stitch(down - 0.855 * arm_m, 0.0026, s));
			height += 0.0019 * quilt + 0.00053 * (pip + seam);
		} else {
			float arc = ax - 0.14 + 0.046 * smoothstep(0.2,0.83,t) - 0.057 * smoothstep(0.8,1.0,t);
			float wedge = smoothstep(-s,s,arc);
			float angle = ax - 0.48 * t * torso_m - 0.018 * sin(t * 6.1);
			float dash = (fract(angle * 43.0) - 0.5) / 43.0;
			float chevron = stitch(dash, 0.004, s) * smoothstep(0.017,0.155,ax);
			c = mix(c, top_col2, 0.42 * chevron + 0.56 * wedge);
			float side_inset = smoothstep(0.056,0.058,arc);
			float pipe = stitch(arc - 0.049, 0.0023, s);
			c = mix(c, navy, side_inset);
			c = mix(c, top_col3, pipe);
			height += 0.00053 * pipe;
		}
	} else if (design == CUT_VOLLEYBALL && !bottom) {
		float arc = t - 0.82 + 0.18 * c0.x;
		c = mix(c, top_col2, 0.75 * smoothstep(-aa, aa, arc));
		c = mix(c, top_col3, stitch(arc + 0.028, 0.009, aa));
	} else if (design == CUT_RACKET || design == CUT_HOCKEY) {
		if (skirt) {
			float hem = (t - skirt_hem) * torso_m;
			c = mix(c, top_col, stitch(hem - 0.021, 0.0038, s));
			c = mix(c, top_col3, stitch(hem - 0.032, 0.0017, s));
		} else if (!bottom && !sleeve) {
			float yoke = (t - 0.81 + 0.10 * abs(c0.x)) * torso_m;
			c = mix(c, top_col2, 0.65 * stitch(yoke, 0.014, s));
			c = mix(c, top_col3, stitch(yoke + 0.021, 0.0026, s));
		}
	} else if (winter_shell()) {
		c = snow_panels(c,bottom,s,height);
	} else if (design == CUT_CYCLING || design == CUT_NEOPRENE) {
		if (bottom) {
			float cuff = (bot_leg - leg) * limbs_m;
			c = mix(c, top_col, stitch(cuff - 0.032, 0.019, s));
			c = mix(c, top_col3, stitch(cuff - 0.062, 0.003, s));
		} else if (sleeve) {
			c = mix(c, top_col2, smoothstep(0.15, 0.24, arm));
		} else if (front) {
			c = zip_tape(c,x,(t-0.855)*torso_m,s,design == CUT_NEOPRENE,height);
		} else if (design == CUT_CYCLING) {
			// Três bolsos traseiros. A borda elástica fica abaixo da
			// identificação e chega à lateral em uma curva contínua.
			float edge = (t-top_hem)*torso_m - 0.137 + 1.52*x*x;
			float zone = (1.0-smoothstep(0.106,0.131,ax)) * (1.0-smoothstep(-s,s,edge));
			float lip = stitch(edge+0.006,0.005,s)*zone;
			float split = stitch(ax-0.041,0.0014,s)*zone;
			c = mix(c,top_col2,0.24*zone);
			c = mix(c,trim_col,0.62*lip);
			c *= 1.0-0.26*split;
			height += 0.0012*zone + 0.0014*lip - 0.00077*split;
		}
	} else if (design == CUT_VEST && !bottom && !sleeve) {
		float strap = stitch(t - 0.34, 0.028, aa) + stitch(t - 0.53, 0.028, aa);
		c = mix(c, navy, strap);
		height += strap * 0.002;
	} else if (design == CUT_SKATE) {
		if (bottom) {
			c = street_pants(c, x, s, height);
		} else {
			c = street_jersey(c, x, t, s, height);
		}
	}
	// Florete e sabre: colete de fio metálico sobre a jaqueta branca (60 só no tronco, 61 com mangas).
	if (!bottom && design == CUT_FENCING && top_pattern >= 60 && (!sleeve || top_pattern == 61)) {
		vec2 trama_m = abs(fract(vec2(x, t * torso_m) * 260.0) - 0.5);
		float fio = smoothstep(0.10, 0.42, max(trama_m.x, trama_m.y));
		c = mix(vec3(0.115, 0.125, 0.15), vec3(0.27, 0.285, 0.32), mix(0.5, fio, clamp(1.0 - s * 400.0, 0.0, 1.0)));
	}
	// Jaqueta de esgrima, paletó de hipismo e camisas com vista abotoada.
	if (!bottom && front && !sleeve) {
		if (design == CUT_FENCING) {
			float closure = x - 0.057 + (t - 0.53) * 0.075;
			float zip = stitch(closure, 0.005, s);
			c *= 1.0 - 0.19 * zip;
			height += zip * 0.0014;
		} else if (design == CUT_RIDING || design == CUT_BASEBALL || design == CUT_RUGBY || design == CUT_RACKET || design == CUT_CRICKET || design == CUT_OFFICIAL || design == CUT_STAFF || design == CUT_PRECISION) {
			bool jacket = design == CUT_RIDING;
			bool baseball = design == CUT_BASEBALL;
			float half_width = jacket ? 0.022 : 0.014;
			float base = (jacket || baseball) ? top_hem : (gola == 0 ? 0.68 : 2.0);
			float strip = smoothstep(base, base + 0.012, t) * stitch(x, half_width, s);
			float slot = abs(fract((0.838 - t) * 7.8 + 0.5) - 0.5) * torso_m / 7.8;
			float button = strip * stitch(length(vec2(x, slot)), jacket ? 0.0064 : 0.0047, s);
			c = mix(c, 0.73 * top_col, 0.80 * strip);
			c = mix(c, jacket ? vec3(0.81, 0.56, 0.22) : white, button);
			height += strip * 0.0010 + button * 0.0023;
			if (jacket) {
				float fold = ax - 0.21 * (t - 0.56);
				c = mix(c, white, (1.0 - smoothstep(-s, s, fold + 0.034)));
				c = mix(c, navy, 0.92 * stitch(fold, 0.018, s));
				height += 0.0017 * stitch(fold, 0.015, s);
			} else if (design == CUT_STAFF && gola == 0) {
				float fold = ax - 0.034 + (t - 0.84) * 0.16;
				float collar = stitch(fold, 0.022, s) * smoothstep(0.823, 0.863, t);
				c = mix(c, top_col * 1.85, collar);
				c = mix(c, top_col2, stitch(fold - 0.017, 0.0018, s) * collar);
				height += 0.003 * collar;
			} else if (baseball) {
				c = mix(c, trim_col, stitch(ax - 0.016, 0.0023, s));
			}
		}
	}
	return c;
}

// Umidade nas zonas de contato do corpo. A frente de absorção se
// espalha pelas fibras do molde com o esforço acumulado, sem usar TIME.
float moisture(bool bottom, float x, float y, float pixel) {
	if (suor < 0.015 || absorption <= 0.0 || pixel > 0.030) {
		return 0.0;
	}
	float amount = clamp(suor, 0.0, 1.0);
	float depth = abs(c0.y);
	float t = c1.z;
	float ax = abs(x);
	float zone;
	if (bottom) {
		// Umidade que migrou pelo cós, só nas costas e nos lados.
		zone = (1.0 - smoothstep(-0.003, 0.095, bot_waist - t)) * (1.0 - smoothstep(-0.010, 0.036, c0.y));
	} else {
		float underarm = smoothstep(0.069, 0.157, ax) * gomo(t, 0.718, 0.173)
			* (1.0 - smoothstep(0.023, 0.120, depth)) * (1.0 - smoothstep(0.06, 0.28, c1.x));
		float spine = gomo(x, 0.0, 0.072) * gomo(t, 0.67, 0.51);
		float neck = gomo(x, 0.0, 0.127) * gomo(t, 0.886, 0.145);
		float chest = gomo(x, 0.0, 0.062 + amount * 0.048) * gomo(t, 0.705, 0.15 + amount * 0.095);
		float clavicle = gomo(ax, 0.095, 0.072) * gomo(t + ax * 0.53, 0.902, 0.082);
		float seam = gomo(ax, 0.139, 0.046) * gomo(t, 0.56, 0.21);
		float back = 0.87 * spine + 0.53 * neck + 0.26 * clavicle;
		float front = 0.55 * neck + 0.48 * chest + 0.31 * clavicle;
		zone = max(underarm + 0.33 * seam, c0.y < 0.0 ? back : front);
	}
	vec2 uv = vec2(x + c0.y * 0.31, y) + vec2(0.38, 0.81) * seed;
	float grain = noise2(uv * vec2(41.0, 26.0)) - 0.5;
	grain += 0.53 * (noise2(uv * 138.0) - 0.5) * (1.0 - smoothstep(0.002, 0.005, pixel));
	// Pequenas saliências da frente de absorção acompanham as
	// colunas da malha. A área escura cresce a partir das costuras.
	float wick = noise2(uv * vec2(115.0, 17.0)) - 0.5;
	float absorbed = smoothstep(0.64 - 0.46 * amount, 0.90 - 0.39 * amount, zone + 0.22 * grain + 0.13 * wick);
	return absorbed * amount * absorption * (bottom ? 0.42 : 1.0) * (1.0 - smoothstep(0.016, 0.030, pixel));
}

// Água externa: a malha escurece primeiro no ombro e no topo da
// manga. Em superfícies pouco absorventes predomina a película refletiva.
float surface_water(bool bottom, vec2 p, float pixel) {
	float water = max(max(wet, cloth_water), stadium_rain * 0.41);
	if (water < 0.005 || pixel > 0.024) {
		return water;
	}
	vec2 uv = p + vec2(-0.71, 0.33) * seed;
	float trail = noise2(uv * vec2(81.0, 12.0)) - 0.5;
	float front = noise2(uv * 19.0) - 0.5;
	float exposed = bottom ? 0.0 : smoothstep(0.64, 0.92, c1.z);
	float flow = water + 0.21 * trail + 0.36 * front + 0.18 * exposed;
	float film = smoothstep(0.20, 0.77, flow);
	float saturation = water * (0.41 + 0.74 * film);
	// O primeiro contato das gotas fica nas mangas e ombros.
	// Quando a camisa encharca, a água ocupa também os espaços entre elas.
	if (stadium_rain > 0.0) {
		vec2 cell = uv * vec2(69.0, 57.0);
		vec2 id = floor(cell);
		float density = hash2(id + 14.73);
		vec2 center = vec2(hash2(id), hash2(id + 7.0)) * 0.40 + 0.30;
		vec2 delta = fract(cell) - center;
		float splash = 1.0 - smoothstep(0.012, 0.117, dot(delta, delta));
		splash *= smoothstep(0.76 - 0.28 * stadium_rain, 0.94, density);
		saturation += splash * stadium_rain * (0.23 + 0.52 * exposed) * (1.0 - smoothstep(0.002, 0.006, pixel));
	}
	return mix(min(1.0, saturation), water, smoothstep(0.009, 0.024, pixel));
}

void fragment() {
	bool tie = UV2.x < -0.5;
	bool bottom = UV2.x > 0.5;
	bool skirt = UV2.x > 1.5;
	float d = skirt ? min(bot_waist - c1.z, c1.z - skirt_hem) * torso_m : (bottom ? cover_bot() : cover_top());
	if (tie) {
		d = 0.12;
	} else if (!bottom && design == CUT_SKATE && !tucked && c0.z < 0.5) {
		// As laterais sobem com as coxas. Ao agachar, a frente
		// também recolhe para não formar uma ponta entre as pernas.
		float squat = smoothstep(0.12, 0.74, 0.5 * (dobra.z + dobra.w));
		float middle = 1.0 - smoothstep(0.0, 0.114, abs(c0.x * 0.19));
		float lift = 0.025 * squat * middle * smoothstep(0.0, 0.063, c0.y);
		d = min(d, (c1.z - top_hem) * torso_m - lift);
	}
	float borda = max(fwidth(d), 0.00005);
	if (d < -borda) {
		discard;
	}
	// Gola, cava e barra: a borda do pano vira cobertura das amostras do MSAA, em vez de um degrau por pixel. A opacidade
	// chega a 1 em um pixel: o motor descarta do passo de profundidade tudo que ficar abaixo de 0,99, e a tira da gola,
	// do punho e da barra sumia inteira.
	ALPHA = clamp(0.5 + 0.5 * d / borda, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.02;
	ALPHA_ANTIALIASING_EDGE = 0.5;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	// Na peça por dentro da calça o cós é a camada externa.
	if (!bottom && tucked && c1.z < bot_waist - 0.030 && c0.z < 0.5) {
		discard;
	}
	// Embaixo de uma barra solta fica só a pequena dobra que impede
	// frestas. Um excesso de tecido aqui atravessa a camisa ao levantar a coxa.
	float overlap_m = 0.0;
	if (bottom && !tucked && top_on > 0.5 && top_hem < bot_waist - 0.02) {
		overlap_m = cover_top();
		// A calça de skate e a de quimono sobem até a cintura.
		// Quando uma coxa empurra a aba para o lado, a perna da
		// calça continua fechada mesmo na flexão máxima.
		float fold = (design == CUT_SKATE || design == CUT_GI || (winter_shell() && top_pattern == 6)) ? torso_m : 0.009 + 0.009 * UV2.y;
		if (overlap_m > (skirt ? 0.004 : fold)) {
			discard;
		}
	}
	// A peça dita a resposta do tecido. Os recortes usam as coordenadas de
	// repouso para que a estampa e a costura não deslizem durante o movimento.
	bool canvas = belt > 0.5 && top_sleeve > 0.0;
	bool satin = elastico > 1.5;
	float loose = UV2.y;
	float coating = (satin && bottom) ? 0.79 : (canvas ? 0.0 : cloth_gloss);
	bool winter = winter_shell();
	bool sealed = design == CUT_AQUATIC || design == CUT_POLO || design == CUT_NEOPRENE;
	if (winter) {
		coating = top_pattern == 6 ? 0.19 : 0.36;
	}
	float ridge = 0.0;
	float patch = 0.0;
	float print_mask = 0.0;
	float x = c0.x * 0.19;
	float y = c1.z * torso_m;
	float span = max(fwidth(x), fwidth(y));
	// uma chamada só: o compilador embute o corpo inteiro a cada chamada
	int desenho = bottom ? (bot_pattern == 33 ? top_pattern : (bot_pattern < 20 ? bot_pattern : 0)) : top_pattern;
	vec3 c = kit_pattern(desenho, bottom ? bot_col : top_col, bottom ? bot_col2 : top_col2, bottom ? trim_col : top_col3);
	if (bottom) {
		if (bot_pattern >= 30) {
			float perna_m = (bot_leg - c1.y) * limbs_m;
			float ps = max(span, 0.0004);
			float fora = smoothstep(0.50, 0.60, abs(c0.x));
			float lz = abs(c0.y - 0.008);
			if (bot_pattern == 30) {
				c = mix(c, bot_col2, 1.0 - smoothstep(0.034 - ps, 0.034 + ps, perna_m));
				c = mix(c, trim_col, stitch(perna_m - 0.041, 0.0022, ps));
			} else if (bot_pattern == 31) {
				float cunha = 0.012 + 0.052 * smoothstep(-0.02, bot_leg, c1.y);
				c = mix(c, bot_col2, fora * (1.0 - smoothstep(cunha - ps, cunha + ps, lz)));
				c = mix(c, trim_col, fora * stitch(lz - cunha - 0.006, 0.0018, ps));
			} else if (bot_pattern == 32) {
				c = mix(c, bot_col2, fora * stitch(lz - 0.014, 0.0055, ps));
			}
		}
		if (bot_pattern == 20) { // friso lateral na perna: faixa reta na costura de fora, igual em qualquer quadril
			float fz = max(fwidth(c0.y), 0.0005) * 1.2;
			c = mix(bot_col, bot_col2, (1.0 - smoothstep(0.020 - fz, 0.020 + fz, abs(c0.y - 0.008))) * smoothstep(0.50, 0.60, abs(c0.x)));
		}
		// Recorte curvo nas coxas, mais estreito na roupa de compressão.
		if (!skirt && !canvas && (design == CUT_BASE || design == CUT_FOOTBALL || design == CUT_RUGBY || design == CUT_VOLLEYBALL) && crest > 0.5) {
			float length_f = clamp(c1.y / max(bot_leg, 0.14), 0.0, 1.0);
			float curve = 0.012 + (0.029 + 0.015 * loose) * (1.0 - 0.54 * length_f);
			float side = abs(c0.y - 0.008) - curve;
			float px = max(fwidth(side), 0.0003);
			float outer = smoothstep(0.50, 0.64, abs(c0.x));
			float panel = outer * (1.0 - smoothstep(-px, px, side));
			float tape = outer * stitch(side - 0.003, 0.0015, px);
			if (bot_pattern < 20) {
				c = mix(c, satin ? trim_col : (lateral_cheia > 0.5 ? bot_col2 : c * 0.68), panel * 0.90);
			}
			c = mix(c, satin ? bot_col : top_col3, tape * 0.82);
			ridge += 0.0007 * tape - 0.00045 * outer * stitch(side, 0.002, px);
		}
		c = panels(c, true, skirt, span, ridge);
		if (!tucked && top_on > 0.5 && top_hem < bot_waist - 0.02) {
			float shade = smoothstep(-0.032, 0.006, overlap_m);
			c *= 1.0 - 0.25 * shade;
		}
		// Frente do calção com o número do atleta em tamanho reduzido,
		// no lado oposto ao brasão da camisa.
		if (c0.y > 0.0 && !skirt && (number.w & 1) != 0 && (design == CUT_FOOTBALL || design == CUT_KEEPER || design == CUT_BASKETBALL || design == CUT_VOLLEYBALL || design == CUT_HOCKEY)) {
			int n = number.y < 0 ? 1 : 2;
			float scale = bot_leg < 0.20 ? 0.014 : 0.020;
			float margin = design == CUT_BASKETBALL ? 0.099 : 0.058;
			vec2 p = vec2((x + 0.092) / scale, ((bot_leg - c1.y) * limbs_m - margin) / scale);
			float index = (n == 1 || p.x < 0.0) ? 0.0 : 1.0;
			vec2 uv = p * vec2(0.70, 0.50) + vec2(0.50, 0.50);
			uv.x += n == 1 ? 0.0 : 0.50 - index;
			float mark = glyph(index == 0.0 ? number.x : number.y, uv);
			vec3 ink = design == CUT_BASKETBALL ? text_col : dot(bot_col, vec3(0.299, 0.587, 0.114)) > 0.36 ? vec3(0.01, 0.018, 0.04) : vec3(0.95);
			c = mix(c, ink, mark);
			print_mask = mark;
		}
	} else {
		// estampa tom sobre tom, como nas camisas sublimadas
		if (sub > 0) {
			vec2 sp = vec2(c0.x * 0.19 + (c0.z > 0.5 ? c1.x * arm_m : 0.0), c1.z * torso_m);
			float sv = 0.5;
			if (sub == 1) {
				sv = smoothstep(0.42, 0.58, abs(fract((sp.x * sign(c0.y + 0.0001) + sp.y) * 38.0) - 0.5) * 2.0);
			} else if (sub == 2) {
				vec2 hx = sp * 44.0;
				hx.x += 0.5 * floor(hx.y);
				sv = smoothstep(0.28, 0.40, length(fract(hx) - 0.5));
			} else if (sub == 3) {
				sv = smoothstep(0.30, 0.70, fract(sp.y * 12.0)) * smoothstep(0.25, 0.80, c1.z) + 0.5 * (1.0 - smoothstep(0.25, 0.80, c1.z));
			} else if (sub == 4) {
				sv = smoothstep(0.40, 0.60, fract(noise2(sp * 8.0 + seed * 9.0) * 6.0));
			} else if (sub == 5) {
				vec2 lo = abs(fract(vec2(sp.x + 0.6 * sp.y, sp.x - 0.6 * sp.y) * 30.0) - 0.5);
				sv = smoothstep(0.36, 0.44, max(lo.x, lo.y));
			} else if (sub == 6) {
				vec2 hx = vec2(sp.x * 1.1547, sp.y + 0.57735 * sp.x) * 34.0;
				vec2 pi_ = floor(hx);
				vec2 pf = fract(hx);
				float v3 = mod(pi_.x + pi_.y, 3.0);
				float ca = step(1.0, v3);
				float cb = step(2.0, v3);
				vec2 ma = step(pf.xy, pf.yx);
				float lado_ = dot(ma, 1.0 - pf.yx + ca * (pf.x + pf.y - 1.0) + cb * (pf.yx - 2.0 * pf.xy));
				sv = 1.0 - smoothstep(0.05, 0.13, lado_);
			} else if (sub == 7) {
				float an = atan(sp.x, sp.y + 0.10) * 13.0;
				sv = smoothstep(0.42, 0.58, abs(fract(an) - 0.5) * 2.0);
			} else if (sub == 8) {
				sv = smoothstep(0.40, 0.60, abs(fract(sp.y * 26.0 + 0.45 * sin(sp.x * 46.0)) - 0.5) * 2.0);
			} else {
				vec2 tr = sp * 32.0;
				float qual = mod(floor(tr.x) + floor(tr.y), 2.0);
				sv = smoothstep(0.25, 0.60, abs(fract(qual > 0.5 ? tr.x * 3.0 : tr.y * 3.0) - 0.5) * 2.0);
			}
			float fa = 1.0 - smoothstep(0.0020, 0.009, length(fwidth(sp)));
			c *= 1.0 + (sv - 0.5) * 0.21 * sub_forca * fa;
		}
		// Recorte lateral de tecido respirável, debruado na terceira cor do país.
		// Os grafismos ficam fora da área reservada ao número e ao escudo.
		if (crest > 0.5 && c0.z < 0.5 && (design == CUT_BASE || design == CUT_FOOTBALL || design == CUT_RUGBY || design == CUT_VOLLEYBALL)) {
			float height = clamp(c1.z, 0.0, 1.0);
			float edge = 0.60 + 0.13 * sin(height * 4.9 + 0.7) + 0.045 * float(sub % 3);
			float side = abs(c0.x) - edge;
			float pixel = clamp(fwidth(side), 0.002, 0.12);
			float panel = smoothstep(-pixel, pixel, side) * (1.0 - smoothstep(0.75, 0.88, height));
			float piping = (1.0 - smoothstep(0.007, 0.014 + pixel, abs(side + 0.04))) * min(1.0, 0.019 / pixel);
			// tom sobre tom em duas de cada três seleções, a segunda cor inteira na outra: misturar as duas dava uma cor suja
			vec3 accent = lateral_cheia > 0.5 ? top_col2 : c * 0.70;
			c = mix(c, accent, panel * mix(1.0, recorte, lateral_cheia) * 0.92);
			float tape = piping * (1.0 - smoothstep(0.75, 0.88, height));
			c = mix(c, top_col3, 0.90 * tape);
			ridge += 0.00085 * tape - 0.00055 * stitch(side * 0.19, 0.002, pixel * 0.19);
			// Costura raglã do ombro, apoiada na cava e fora do escudo.
			if (top_sleeve > 0.0) {
				float line = (abs(c0.x) - 0.48 - (0.98 - height) * 1.78) * 0.19;
				float px = fwidth(line);
				float shoulder = smoothstep(0.67, 0.81, height);
				float seam = shoulder * stitch(line, 0.002, px);
				c *= 1.0 - 0.17 * seam;
				c *= 1.0 - 0.10 * shoulder * smoothstep(0.0, 0.022, line);
				// Canal pespontado em duas agulhas ao longo do recorte.
				float holes = 0.5 + 0.5 * cos(y * 1560.0 + abs(x) * 711.0);
				float rows = stitch(abs(line) - 0.004, 0.00069, px) * (0.50 + 0.50 * holes) * shoulder;
				float lock = smoothstep(0.83, 0.97, height) * stitch(line, 0.0038, px);
				c *= 1.0 - 0.31 * rows;
				c = mix(c, top_col3, 0.76 * lock);
				ridge += 0.00065 * seam + 0.00034 * rows + 0.00024 * lock;
			}
		}
		if (canvas && !dobok && c0.y < 0.0 && c0.z < 0.50) {
			// Painel de identificação costurado no dorso do judogi.
			vec2 q = abs(vec2(x, (c1.z - 0.730) * torso_m)) - vec2(0.128,0.055);
			float line = max(q.x,q.y);
			float tab = (1.0 - smoothstep(-span,span,line)) * (1.0 - smoothstep(0.19,0.4,c0.z));
			float edge = stitch(line + 0.004,0.0014,span);
			c = mix(c,mix(top_col,vec3(0.41,0.45,0.56),0.134),tab);
			c *= 1.0 - 0.28 * edge;
			ridge += 0.0011 * tab - 0.00052 * edge;
		}
		if (canvas && c0.y > 0.0 && c0.z < 0.5) {
			c = gi_front(c, x, c1.z, span, ridge);
		}
		vec3 liso = c;
		c = panels(c, false, false, span, ridge);
		c = mix(liso, c, recorte);      // com estampa escolhida, as costuras ficam e as cores dos painéis do esporte saem
		if (gola > 0 && c0.z < 0.5 && c1.z > 0.55) {
			c = gola_feita(c, d, span, ridge);
		}
		vec3 printed = lettering(c, d, span);
		print_mask = smoothstep(0.02, 0.30, length(c - printed));
		c = printed;
		if (bib > 0.5 && c0.z < 0.5) {
			// Número de prova preso nos quatro cantos por ilhoses.
			vec2 q = abs(vec2(x, y - 0.52 * torso_m));
			float paper = max(q.x - 0.105, q.y - 0.075);
			float pin = length(q - vec2(0.096, 0.066));
			c *= 1.0 - 0.32 * stitch(paper, 0.0017, span);
			c = mix(c, vec3(0.23, 0.26, 0.29), stitch(pin, 0.0032, span));
			c = mix(c, vec3(0.83, 0.87, 0.9), stitch(pin, 0.0017, span));
			ridge += 0.0011 * (1.0 - smoothstep(-0.002, 0.0, paper));
		}
		if (crest > 0.5 && c0.y > 0.0 && c0.z < 0.5) {
			float chest = design == CUT_SPRINT || bib > 0.5 ? 0.857 : 0.835;
			c = team_crest(c, vec2(x - 0.071, y - chest * torso_m), span, ridge, patch);
		}
	}
	c = supplier_print(c, bottom, skirt, span, ridge, print_mask);
	float px = max(fwidth(d), 0.0002);
	float edge_aa = max(0.0007, 0.56 * px);
	vec3 edging = (bottom && (design == CUT_RIDING || design == CUT_SKATE || design == CUT_FENCING || design == CUT_STAFF || design == CUT_PRECISION)) ? bot_col : trim_col;
	if (design == CUT_GI && (bottom || c0.z > 0.5 || c1.z < 0.30)) {
		edging = bottom ? bot_col : top_col;
	}
	if (!bottom && c0.z < 0.5 && c1.z < 0.25 && (design == CUT_WRESTLING || design == CUT_WEIGHT || (design == CUT_AQUATIC && bot_on > 0.5))) {
		// A emenda do macacão é feita com fio da mesma cor.
		edging = c;
	}
	if (canvas && !bottom && c0.z < 0.5 && c0.y > 0.0 && c1.z > 0.42) {
		edging = c;
	}
	bool ribana = design == CUT_BASKETBALL && c0.z < 0.5 && !(bottom || c1.z < 0.5);
	if (ribana) {
		edging = basket_binding(edging, d, abs(c0.x) < 0.5, max(px, 0.00035), ridge);
	}
	c = mix(edging, c, smoothstep(trim_w - edge_aa, trim_w + edge_aa, d));
	float stripe = stitch(d - trim_w * 0.63, 0.0011, px);
	if (design == CUT_BASKETBALL) {
		c *= 1.0 - 0.30 * stitch(d - trim_w - 0.0022, 0.0005, px) * step(0.3, fract((c0.x * 0.19 + c1.z * torso_m) * 330.0));
	} else if (crest > 0.5 && !(gola == 1 && !bottom && c0.z < 0.5 && c1.z > 0.6)) {
		c = mix(c, top_col3, 0.80 * stripe);
	}
	float binding = 1.0 - smoothstep(trim_w - 0.0018, trim_w + 0.0018, d);
	ridge += binding * (canvas ? 0.0024 : 0.0011) + stripe * 0.0003;
	// barra canelada: gola, punho e perna
	float inb = 1.0 - smoothstep(trim_w * 0.8, trim_w, d);
	if (design == CUT_BASKETBALL && !bottom) {
		// O viés envolve cava e gola em duas cores, com variação
		// estável por fornecedor da delegação.
		float stripe2 = stitch(d-0.004,0.0017,px);
		float accent = stitch(d-0.010,0.0010,px);
		c = mix(c,top_col,supplier==1 ? stripe2 : accent);
		c = mix(c,top_col3,supplier==3 ? stripe2 : accent*0.70);
		ridge += 0.00044*stripe2 + 0.00027*accent;
	}
	if (punho > 0 && !bottom && c0.z > 0.5 && top_sleeve > 0.0) {
		float fim = (top_sleeve - c1.x) * arm_m;
		float ps = max(span, 0.0004);
		if (punho == 1) {
			c = mix(c, top_col2, stitch(fim - trim_w - 0.021, 0.0075, ps));
		} else if (punho == 2) {
			c = mix(c, top_col2, stitch(fim - trim_w - 0.015, 0.0042, ps));
			c = mix(c, top_col3, stitch(fim - trim_w - 0.029, 0.0042, ps));
		} else {
			float largo = 1.0 - smoothstep(0.030 - ps, 0.030 + ps, fim);
			c = mix(c, trim_col, largo);
			float risco = 0.5 + 0.5 * sin((c0.y + c0.x * 0.19) * 1500.0);
			c *= 1.0 - 0.16 * largo * risco * (1.0 - smoothstep(0.0012, 0.004, span));
			ridge += 0.0009 * largo;
		}
	}
	float cane = 0.5 + 0.5 * sin((c0.x * 0.19 + c0.y + c1.y * 0.02) * 1500.0);
	float fc0 = clamp(1.3 - fwidth(c0.x) * 90.0, 0.0, 1.0);
	c *= 1.0 - 0.13 * inb * cane * fc0 * (1.0 - cloth_gloss);
	// cós: elástico franzido e cordão
	if (elastico > 0.0 && bottom && !skirt) {
		float wd = (bot_waist - c1.z) * torso_m;
		// cós largo de outra cor (boxe) quando elastico = 2
		float ew = elastico > 1.5 ? 0.072 : 0.038;
		float el = 1.0 - smoothstep(ew, ew + 0.002, wd);
		c = mix(c, elastico > 1.5 ? trim_col : bot_col * 0.90, el);
		if (satin) {
			c *= 1.0 - 0.22 * el * (0.5 + 0.5 * sin(c0.x * 0.19 * 900.0)) * fc0;
		} else {
			// Elástico de quatro carreiras: o pano junta em gomos miúdos e irregulares, presos pelas costuras,
			// e as pregas descem abertas pelo quadril.
			float volta_cos = c0.x * 0.19 + c0.y * 0.9;
			float nitido = 1.0 - smoothstep(0.0008, 0.0022, span);
			float gomos = sin(volta_cos * 1150.0 + 1.7 * sin(volta_cos * 310.0) + 0.8 * sin(wd * 520.0));
			float carreira = 0.0;
			for (int r = 0; r < 4; r++) {
				carreira = max(carreira, stitch(wd - 0.0065 - 0.0083 * float(r), 0.0010, span));
			}
			float cai = smoothstep(ew - 0.002, ew + 0.004, wd) * (1.0 - smoothstep(ew + 0.012, ew + 0.085, wd));
			float prega = sin(volta_cos * 390.0 + 2.1 * sin(volta_cos * 120.0) + 6.0 * wd);
			// O gomo tem 5 mm e a prega 16 mm: cada um some antes de ficar menor que quatro pixels, senão o relevo serrilha.
			float rel_gomo = 1.0 - smoothstep(0.0006, 0.0015, span);
			float rel_prega = 1.0 - smoothstep(0.0018, 0.0042, span);
			c *= 1.0 - el * nitido * (0.13 * (0.5 - 0.5 * gomos) + 0.20 * carreira) - 0.10 * cai * rel_prega * (0.5 - 0.5 * prega);
			ridge += el * rel_gomo * (0.00075 * gomos - 0.0009 * carreira) + cai * rel_prega * 0.0011 * prega;
		}
		float cord = step(0.0, c0.y) * (1.0 - smoothstep(0.0022, 0.0034, abs(abs(c0.x * 0.19) - 0.012 - 0.05 * max(wd - 0.02, 0.0)))) * step(0.018, wd) * step(wd, 0.085);
		if (satin) {
			c = boxing_weave(c,wd,x,span,ridge);
			float plate = stitch(x, 0.049, span) * stitch(wd - 0.036, 0.025, span) * step(0.0, c0.y);
			c = mix(c, vec3(0.012, 0.018, 0.034), 0.93 * plate);
			if (plate > 0.1) {
				c = transfer(c, false, vec2(0.0, bot_waist - 0.036 / torso_m), vec2(0.036, 0.012), code.xyz, 3, span);
			}
		} else if (tucked) {
			// Ilhós duplo e cordão com as pontas seladas.
			float eye = length(vec2(abs(x) - 0.012, wd - 0.018));
			float grommet = stitch(eye - 0.0046, 0.0016, span) * step(0.0, c0.y);
			c = mix(c, vec3(0.32, 0.34, 0.38), grommet);
			c = mix(c, trim_col, cord);
			c = mix(c, vec3(0.63), cord * step(0.076, wd));
			ridge += 0.0018 * cord + 0.0010 * grommet;
		}
		float edging_band = stitch(wd - 0.006, 0.0015, span) + stitch(wd - ew + 0.006, 0.0014, span);
		c *= 1.0 - 0.17 * edging_band;
		ridge += 0.0017 * el - 0.0008 * edging_band;
	}
	if (belt_bot > 0.5 && bottom && !skirt) {
		float wd2 = (bot_waist - c1.z) * torso_m;
		float bb = step(0.008, wd2) * step(wd2, 0.040);
		float loop_ = step(abs(fract(c0.x * 2.2 + 0.5) - 0.5), 0.035) * step(0.002, wd2) * step(wd2, 0.046);
		float buckle = step(abs(c0.x), 0.085) * step(0.0, c0.y) * bb;
		c = mix(c, belt_col, bb);
		c = mix(c, bot_col * 0.9, loop_);
		ridge += 0.0012 * bb + 0.0008 * loop_;
		c = mix(c, vec3(0.75, 0.72, 0.62), buckle * step(0.014, wd2) * step(wd2, 0.034));
	}
	float buraco = 0.0;
	if (tela > 0.0 && !bottom) {
		float zone = max(smoothstep(0.70, 0.84, abs(c0.x)) * step(c0.z, 0.5), smoothstep(0.02, 0.05, -c0.y - 0.03) * smoothstep(0.78, 0.84, c1.z) * step(c0.z, 0.5));
		vec2 h = vec2(c0.x * 0.19 + c0.y, c1.z * torso_m) * 260.0;
		h.x += step(1.0, mod(h.y, 2.0)) * 0.5;
		buraco = zone * (1.0 - smoothstep(0.22, 0.32, length(fract(h) - 0.5))) * clamp(1.3 - fwidth(h.x) * 4.0, 0.0, 1.0);
		c *= 1.0 - 0.45 * buraco * tela - 0.06 * zone * tela;
	}
	float cris = 0.0;
	if (brilho > 0.0 && !bottom) {
		vec3 g = vec3(c0.x * 0.19, c0.y, c0.z > 0.5 ? c1.x * arm_m + 0.4 : c1.z * torso_m) * 62.0;
		vec3 ic = floor(g);
		vec3 h3 = fract(ic * vec3(0.1031, 0.1130, 0.0973));
		h3 += dot(h3, h3.yzx + 33.33);
		vec2 id = fract((h3.xx + h3.yz) * h3.zy) * 91.7;
		float line = abs(c1.z - 0.76 + abs(c0.x) * 0.21);
		float den = smoothstep(0.29, 0.97, c1.z) * 0.15 + 0.68 * (1.0 - smoothstep(0.02, 0.11, line));
		if (c0.z > 0.5) {
			den = 0.15 + 0.39 * (1.0 - smoothstep(0.01,0.059,abs(c1.x-0.42)));
		}
		float on = step(hash2(id), den * brilho);
		vec3 o = vec3(hash2(id + 3.1), hash2(id + 7.7), hash2(id + 5.3)) * 0.3 + 0.35;
		cris = on * (1.0 - smoothstep(0.072, 0.188, length(fract(g) - o)));
		float tw = pow(max(0.0, dot(VIEW, NORMAL)), 6.0) * hash2(id + 6.25);
		c = mix(c, vec3(0.93, 0.95, 1.0), cris * 0.8);
		EMISSION = vec3(1.0, 0.98, 0.94) * cris * tw * 1.6;
	}
	// costuras: pesponto junto da barra, lateral, ombro e cava
	float st = 0.0;
	float along = (c0.x * 0.19 + c0.y) * 1350.0;
	float dash = 0.70 + 0.30 * sin(along) * (1.0 - smoothstep(1.0, 3.1, fwidth(along)));
	st = max(st, (1.0 - smoothstep(0.0006, 0.0006 + px, abs(d - trim_w - 0.004))) * dash);
	float seam = 1.0;
	if (!bottom && c0.z < 0.4) {
		seam = min(seam, abs(c0.y + 0.012) + step(abs(c0.x), 0.45) * 1.0);
	}
	if (top_sleeve > 0.0 && !bottom) {
		seam = min(seam, abs(c0.z - 0.46) * 0.10);
	}
	if (bottom && !skirt) {
		seam = min(seam, abs(c0.y + 0.012) + step(abs(c0.x), 0.55) * 1.0);
		seam = min(seam, abs(c0.x) * 0.19 + step(0.02, c1.y) * 1.0);
	}
	float sw = max(fwidth(seam), 0.0002);
	st = max(st, (1.0 - smoothstep(0.0009, 0.0009 + sw, seam)) * 0.9);
	float fade = clamp(1.38 - px * 205.0, 0.0, 1.0);
	// O viés faz uma sombra estreita e reflete na borda elevada.
	float welt = exp(-abs(d - trim_w) / max(0.002, px)) * fade;
	float twin = stitch(d - trim_w - 0.007, 0.0006, px) * dash;
	if (sealed) {
		// O viés soldado não recebe a fileira de agulhas da camiseta.
		st *= 0.16;
		twin = 0.0;
		welt *= 0.55;
	}
	c *= 1.0 + 0.20 * welt - (0.38 * st + 0.19 * twin) * fade;
	ridge += (0.00055 * welt - 0.00032 * st - 0.00018 * twin) * fade;
	if (canvas && !bottom && c0.z < 0.5) {
		c = gi_wrap(c, x, c1.z, span, ridge);
	} else if (belt > 0.5 && !bottom && !canvas) {
		float b = abs(c1.z - 0.24);
		float knot = step(abs(c0.x), 0.16) * step(0.0, c0.y);
		float band = (1.0 - smoothstep(0.032 + 0.02 * knot, 0.035 + 0.02 * knot, b)) * step(c0.z, 0.5);
		float rib = stitch(b - 0.023, 0.0019, fwidth(b));
		c = mix(c, belt_col * (1.0 + 0.33 * rib + 0.24 * knot), band);
		ridge += (0.0028 + 0.0012 * knot) * band;
		if (c0.y > 0.0 && c0.z < 0.5) {
			float edge = max(abs(x) - 0.037, b * torso_m - 0.021);
			float buckle = stitch(edge, 0.004, span);
			c = mix(c, vec3(0.74, 0.68, 0.62), buckle);
			ridge += buckle * 0.002;
		}
	}
	// A estampa impermeável reflete a luz sem absorver o suor da malha.
	float film = surface_water(bottom, vec2(x + c0.y * 0.34, y), span);
	float sweat = moisture(bottom, x, y, span);
	float rain = film * (0.26 + 0.73 * absorption);
	float fabric_water = (rain + sweat * (1.0 - rain)) * (1.0 - max(patch, print_mask));
	if (bib > 0.5 && !bottom && abs(x) < 0.105 && abs(y - 0.52 * torso_m) < 0.075) {
		fabric_water = 0.0;
	}
	// Capilaridade escurece o fio sem tornar o tecido translúcido.
	c *= 1.0 - fabric_water * vec3(0.68, 0.69, 0.62);
	coating = min(0.88, coating + 0.21 * fabric_water + (0.21 - 0.13 * absorption) * film);
	// dobras do tecido: largas na peça solta, só junto das articulações na peça justa
	vec2 m = vec2(c0.x * 0.19 + c0.y * 0.35, bottom && !skirt ? c1.y * limbs_m : (c0.z > 0.5 ? c1.x * arm_m + 0.4 : c1.z * torso_m));
	vec2 fu = m * mix(vec2(1.5, 1.1), vec2(1.15, 0.95), loose) + vec2(seed, seed * 0.7 + (bottom ? 0.37 : 0.0));
	// O fio da trama acompanha o comprimento do molde. Um conjunto de
	// vincos nasce do cós e se desfaz no peito, com o miolo livre para o número.
	float joint = bottom ? exp(-pow((c1.y - 0.03) * 8.0, 2.0)) : max(exp(-pow((c1.z - 0.26) * 5.0, 2.0)), c0.z > 0.5 ? exp(-pow((c1.x - 0.5) * 6.0, 2.0)) : 0.0);
	float amt = mix(0.11 + 0.37 * joint, 0.67, loose);
	if (design == CUT_AQUATIC || design == CUT_POLO || design == CUT_NEOPRENE) {
		amt *= 0.32;
	}
	// A simulação entrega o encurtamento dos fios e a elevação
	// normal em cada vértice. Os vincos aparecem sobre as dobras
	// do próprio uniforme. A tinta e as costuras ficam no molde.
	float bunch = smoothstep(0.004, 0.12, cloth_response.x);
	float tight = smoothstep(0.008, 0.15, -cloth_response.x);
	float lift = cloth_response.y;
	float response = (tie || skirt ? 0.0 : loose) * (1.0 - 0.48 * fabric_water);
	float load = response * (0.38 * bunch - 0.46 * tight);
	amt = clamp(amt * (1.0 + load), 0.0, 1.0);
	// O tecido converge para os apoios. A projeção segue a largura
	// dos ombros em vez de usar uma ondulação horizontal no peito.
	// As pregas se acumulam no lado comprimido e somem sob tração.
	if (response > 0.02 && span < 0.013) {
		float side = smoothstep(-0.046, 0.046, x);
		float thigh = mix(forca.w, forca.z, side);
		float flank = (2.0 * side - 1.0) * torso_load.y;
		float front = smoothstep(-0.050, 0.064, c0.y);
		float turn = torso_load.z * (front * 2.0 - 1.0);
		float gather = bottom ? thigh * front : max(0.0, flank + (2.0 * front - 1.0) * torso_load.x);
		float fold_height = bottom ? c1.y * limbs_m : (c1.z - bot_waist) * torso_m;
		float width = abs(c0.x) * ombro_m;
		float fold_size = 1.0 - smoothstep(0.004, 0.013, span);
		float panel = bottom ? gomo(fold_height, 0.155, 0.139) : gomo(fold_height, 0.071, 0.160);
		float weight = panel * (0.24 + 0.76 * smoothstep(0.025, 0.108, width));
		float tension = min(1.0, 0.71 * bunch + 0.56 * gather + (bottom ? 0.0 : 0.45 * abs(turn)));
		// A diagonal liga o cós à axila. Na perna, a dobra gira
		// na direção da coxa que sobe e nasce abaixo do quadril.
		float slope = bottom ? -0.43 + 0.24 * thigh : 0.26 * turn;
		float path = fold_height + slope * (bottom ? width : x) + 0.008 * lift;
		float drape = 0.146 - width;
		float bias = bottom ? 0.14 * drape : drape * (0.42 + 0.14 * sin(17.0 * seed));
		// A sarja do quimono cede em pregas mais largas. A faixa
		// comprime o tecido e a pegada assume o relevo junto à lapela.
		float phase = (path + bias) * (canvas ? 76.0 : 111.0) + seed * 5.1 + sin(28.0 * x + 15.0 * c0.y);
		// No braço a direção se alinha com a curva da manga. A
		// transição contínua também serve para camisas sem manga.
		float sleeve = bottom ? 0.0 : smoothstep(0.22, 0.68, c0.z);
		float sleeve_bend = mix(dobra.y, dobra.x, side);
		float placket = (c1.x * arm_m + 0.34 * c0.y - 0.011 * sleeve_bend) * 142.0;
		float panel_fold = cos(phase) + 0.47 * sin(1.79 * phase + 2.7);
		float arm_fold = cos(placket) + 0.38 * cos(1.55 * placket + seed);
		float pulse_fold = mix(panel_fold, arm_fold, sleeve);
		float roll = mix(weight * (0.49 + 0.81 * tension), gomo(c1.x, 0.31, 0.171) * (0.31 + 0.46 * sleeve_bend), sleeve);
		roll *= response * fold_size * (1.0 - 0.85 * tight);
		if (canvas) {
			float wrap = bottom ? 1.0 : smoothstep(0.038, 0.128, abs(c1.z - 0.24));
			float grip = bottom ? 0.0 : mix(gi_pull.x, gi_pull.y, sleeve);
			roll *= (0.79 - 0.28 * min(1.0, grip)) * mix(wrap, 1.0, sleeve);
		}
		ridge += 0.00235 * roll * pulse_fold;
		c *= 1.0 - 0.18 * roll * max(-pulse_fold, 0.0);
	}
	// Em malhas elásticas, a tração abre a trama e desfaz vincos.
	// Nas peças de compressão o debrum envolve o quadríceps e o bíceps.
	float stretch = (1.0 - loose) * clamp(tensa, 0.0, 1.0) + 0.24 * response * tight;
	amt *= 1.0 - 0.47 * stretch - 0.28 * fabric_water;
	if (!skirt && loose < 0.10 && (bottom || c0.z > 0.5) && d < 0.044) {
		float spacing = stitch(d - trim_w - 0.012, 0.0024, span);
		float grip = stitch(d - trim_w - 0.017, 0.0012, span);
		c *= 1.0 - 0.115 * spacing + 0.12 * grip;
		ridge += 0.00051 * spacing + 0.00032 * grip;
	}
	vec2 fv = loose > 0.05 ? fu : fu.yx * vec2(2.0, 1.2);
	// A cava puxa o tecido em direção ao ombro. A normal recebe
	// a mesma dobra da cor, nos dois lados da regata.
	if (!bottom && c0.z < 0.5 && design != CUT_AQUATIC && design != CUT_POLO) {
		float armpit = smoothstep(0.12, 0.86, abs(c0.x)) * smoothstep(0.34, 0.78, c1.z);
		fv.y += 0.034 * armpit;
		amt = min(1.0, amt + 0.33 * armpit);
	}
	// Na face interna da articulação o tecido se acumula com a flexão.
	// A dobra se alarga de novo quando o braço ou a perna estende.
	float right = step(0.0, x);
	float elbow = mix(dobra.y, dobra.x, right);
	float knee = mix(dobra.w, dobra.z, right);
	float at_arm = smoothstep(0.38, 0.64, c0.z);
	float bend = bottom ? knee : elbow * at_arm;
	float coord = bottom ? c1.y : c1.x;
	float inner = bottom ? eixo_perna.y - c0.y : c0.y - eixo_braco.y;
	float compressed = (skirt ? 0.0 : bend) * smoothstep(-0.022, 0.035, inner) * gomo(coord, 0.5, 0.092);
	float folds = cos((coord - 0.5 + 0.09 * abs(x)) * 158.0);
	float compression = compressed * (1.0 - smoothstep(0.004, 0.012, span));
	ridge += folds * compression * mix(0.0005, 0.0023, loose);
	c *= 1.0 - 0.12 * (1.0 - folds) * compression;
	amt = min(1.0, amt + 0.56 * compressed);
	if (design == CUT_SKATE && !bottom && c0.z < 0.5) {
		// O algodão estruturado forma vincos mais rasos no peito.
		amt *= 0.51;
	}
	vec4 fo = texture(dobras, fv);
	// O pano dá a volta no tronco, em cada perna e em cada manga: a trama
	// tem a mesma largura na frente, na lateral e nas costas.
	vec2 warp = vec2(volta_do_pano(bottom && !skirt), y);
	if (bottom && !skirt) {
		warp.y = mix(y, -c1.y * limbs_m, smoothstep(0.0, 0.16, c1.y));
	} else if (c0.z > 0.5) {
		warp.y = c1.x * arm_m;
	}
	vec2 wu = warp * 13.5;
	wu *= canvas ? vec2(0.54, 0.72) : (satin ? vec2(1.35, 0.72) : vec2(1.05, 1.02));
	// O padrão fica preso à malha em repouso durante a flexão.
	vec4 we = texture(malha, wu);
	// Canais diagonais de ventilação tricotados nas costas e no peito.
	// A frequência cai antes que o canal fique menor que um pixel.
	// O relevo sai da diferença entre pixels vizinhos: mais longe que isto ele vira degraus em curva de nível no ombro.
	if (!bottom && !canvas && tela > 0.0 && span < 0.0021) {
		float channels = (1.0 - smoothstep(0.0006, 0.0021, span)) * (1.0 - max(patch, print_mask)) * tela;
		float pitch = warp.x * 1.5 + warp.y + 0.021 * sin(18.0 * warp.y);
		float wave = 0.5 + 0.5 * cos(pitch * 321.0);
		float arcs = smoothstep(0.73, 0.98, wave);
		float zone = smoothstep(0.044, 0.11, abs(x)) + 0.38 * (1.0 - smoothstep(0.02, 0.15, abs(x)));
		float thread = channels * zone * arcs;
		c *= 1.0 - 0.055 * thread;
		ridge += 0.00015 * thread;
	}
	c *= mix(1.0, 0.66 + 0.62 * fo.a, amt * 0.92);
	c = mix(c, vec3(1.0), 0.018 * stretch * (1.0 - print_mask));
	// fio a fio a cor nunca é igual: mescla fina e um desbotado leve onde o tecido estica
	float px_m = length(fwidth(m));
	float yarn = 0.0;
	// O fio vem da textura modelada laçada por laçada. Perto, a luz entra entre as laçadas; longe, os níveis menores da
	// própria textura entregam a média, sem pontilhado que treme.
	vec2 fio_uv = warp * tecido_escala;
	float fio_visivel = (canvas || tie || winter || sealed) ? 0.0 : (1.0 - smoothstep(0.00030, 0.00090, px_m)) * (1.0 - 0.82 * max(patch, print_mask));
	vec4 fio = texture(tecido, fio_uv);
	if (fio_visivel > 0.0) {
		if (satin && bottom) {
			fio.a = 0.92 + 0.08 * cos(2100.0 * (warp.y - 0.47 * warp.x));
		}
		yarn = (fio.a - 0.86) * 1.6 * fio_visivel;
		c *= mix(1.0, 0.36 + 0.72 * fio.a, fio_visivel * (1.0 - 0.45 * coating));
	}
	// A trama aberta é uma alteração de cor e relevo das zonas
	// ventiladas, preservando a cobertura opaca do uniforme.
	float weave_px = length(fwidth(warp));
	// Encaixe do ombro, pala e faixa do calção. Na regata o recorte
	// desce da cava, na camisa encontra a manga. Nenhum desenho
	// atravessa os números, o escudo ou a borda da peça.
	float jacquard = 0.0;
	float sewn = 0.0;
	if (panel_cut > 0 && !skirt && !winter && !tie && !canvas && px_m < 0.011) {
		float ax = abs(x);
		float arm_cut = top_sleeve < 0.0 ? 0.018 : 0.0;
		float t = c1.z;
		float line = ax - 0.13 + 0.05 * smoothstep(0.55,0.99,t) - arm_cut;
		float mask = smoothstep(0.35,0.58,t);
		float grain_pos = y;
		if (bottom) {
			line = abs(c0.y) - 0.042 + 0.016 * sin(c1.y * 9.0);
			mask = smoothstep(0.10,0.148,ax);
			grain_pos = c1.y * limbs_m;
		} else if (c0.z > 0.5) {
			line = (c1.x - top_sleeve + 0.045) * arm_m;
			grain_pos = m.x;
			mask = 1.0;
		} else if (panel_cut == 2) {
			line = y - (0.76 * torso_m + (0.122 - ax) * 0.46);
		} else if (panel_cut == 3) {
			line = ax - 0.15 + 0.036 * sin(t * 5.4);
			mask = 1.0;
		} else if (panel_cut == 4) {
			line = y - 0.82 * torso_m;
		}
		float px_line = max(0.00025,px_m);
		mask *= smoothstep(0.002,0.011,d) * (1.0-max(patch,print_mask)) * (1.0-smoothstep(0.004,0.011,px_line));
		float rail = abs(line+0.002);
		float seam = stitch(rail-0.0032,0.00076,px_line);
		float point = 0.78+0.22*cos(1210.0*grain_pos)*(1.0-smoothstep(0.00074,0.002,px_line));
		sewn = mask * seam * point;
		float inset = mask * smoothstep(-px_line,px_line,line);
		float chevron = grain_pos + 0.46 * abs(mod(line,0.031)-0.0155);
		jacquard = inset * cos(246.0*chevron) * (1.0-smoothstep(0.001,0.006,px_line));
		float edge = mask * stitch(line+0.008,panel_cut == 4 ? 0.0035 : 0.0016,px_line);
		c = mix(c,trim_col,edge*(panel_cut == 4 ? 0.82 : 0.53));
		c *= 1.0-0.105*inset+0.091*jacquard+0.21*sewn;
		ridge += 0.00036*sewn+0.00016*jacquard+0.00031*edge;
	}
	float porous = ventilation(warp,weave_px,bottom,d,stretch,1.0-max(patch,print_mask));
	ridge -= 0.00048*porous;
	c *= 1.0-0.37*porous;
	if (winter && weave_px < 0.006) {
		// Fio de reforço quadriculado da jaqueta e microcanais do
		// macacão laminado. A escala vem do molde e não da tela.
		float detail = (1.0-smoothstep(0.0014,0.0056,weave_px))*(1.0-max(patch,print_mask));
		vec2 grid = abs(fract(warp/0.0085)-0.5)*0.0085;
		float thread = stitch(min(grid.x,grid.y),0.00055,weave_px);
		float knit = 0.41*cos(1050.0*warp.x+44.0*warp.y);
		yarn = detail*(top_pattern == 6 ? thread-0.23 : knit);
		c *= 1.0+0.16*yarn;
		ridge += 0.00016*yarn;
	}
	float hea = mix(0.5, noise2(wu * 23.0), clamp(1.5 - px_m * 300.0, 0.0, 1.0)) * 0.6 + mix(0.5, noise2(wu * 61.0 + 3.0), clamp(1.5 - px_m * 800.0, 0.0, 1.0)) * 0.4;
	c *= 0.95 + 0.10 * hea;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.90);
	c *= mix(1.0, 0.85 + 0.24 * we.a, (1.0 - 0.6 * cloth_gloss) * clamp(1.6 - px_m * 1300.0, 0.0, 1.0));
	// Gotículas fixas no molde, menores sobre o algodão absorvente.
	// A curvatura altera a normal e a rugosidade sem inventar luz.
	float bead = 0.0;
	if (film > 0.025 && px_m < 0.0022) {
		vec2 grid = warp * vec2(144.0, 124.0);
		vec2 id = floor(grid);
		vec2 center = 0.29 + 0.42 * vec2(hash2(id), hash2(id + 31.4));
		float size = 0.106 + 0.128 * hash2(id + 7.71);
		vec2 drop = fract(grid) - center;
		drop.y *= 1.0 - 0.27 * stadium_rain;
		float disk = dot(drop, drop);
		float active = smoothstep(0.70 - 0.52 * film, 0.88 - 0.52 * film, hash2(id + 13.12));
		bead = active * (1.0 - smoothstep(0.0, size * size, disk)) * film;
		bead *= (1.0 - smoothstep(0.0006, 0.0022, px_m)) * (1.0 - 0.48 * absorption);
		ridge += 0.00071 * bead;
	}
	if (tie) {
		c = gi_tie(suv, UV2.x < -1.5, x < 0.0, ridge);
		amt = 0.065;
		print_mask = 0.0;
		coating = 0.35;
		span = fwidth(suv.x) * 0.044;
	} else if (design == CUT_SKATE && bottom) {
		float twill = cos(2850.0 * (warp.y + 0.59 * warp.x)) * (1.0 - smoothstep(0.0006, 0.0018, px_m));
		float wash = noise2(warp * vec2(166.0, 68.0)) - 0.5;
		c *= 1.0 + 0.084 * twill + 0.17 * wash;
		ridge += 0.00017 * twill;
	} else if (canvas) {
		c = gi_weave(c, bottom, warp, px_m, ridge);
		if (!bottom && !dobok) {
			c = gi_tension(c, span, ridge);
		}
	}
	// Terra aderida à face que tocou o campo. Os riscos e os respingos
	// usam o molde em repouso para permanecer no mesmo fio durante o giro.
	vec4 soil = bottom ? pitch_shorts : pitch_top;
	float dirt = 0.0;
	if (dot(soil,vec4(1.0)) + pitch_spray > 0.001 && !tie) {
		float face = smoothstep(-0.036,0.036,c0.y);
		float side = smoothstep(-0.04,0.04,x);
		float side_weight = smoothstep(0.042,0.158,abs(x));
		float exposure = mix(mix(soil.y,soil.x,face),mix(soil.w,soil.z,side),side_weight);
		vec2 spot = m + vec2(seed * 1.12,seed * 0.54);
		spot.y += spot.x * (side-0.5)*0.43;
		float patchiness = noise2(spot*vec2(16.0,9.0));
		float drag = noise2(spot*vec2(85.0,23.0));
		float dust = noise2(spot*183.0);
		float hem = 1.0-smoothstep(0.002, bottom ? 0.15 : 0.085,d);
		float spray = smoothstep(0.66,0.86,dust)*pitch_spray*hem*(bottom ? 0.82 : 0.24);
		float smudge = smoothstep(0.32,0.79,0.60*patchiness+0.27*drag+0.13*dust);
		dirt = min(0.90,exposure*(0.12+0.77*smudge)+spray);
		vec3 earth = mix(vec3(0.078,0.111,0.021),vec3(0.090,0.046,0.022),0.21+0.76*fabric_water);
		earth *= (0.65+0.62*drag)*(1.0-0.35*fabric_water);
		c = mix(c,earth,dirt);
		ridge += dirt*0.00055*dust*(1.0-smoothstep(0.001,0.006,px_m));
	}
	float grains = 0.0;
	if (sand_amount > 0.001) {
		// O quadril, a lateral da coxa e a dobra da barra retêm
		// mais grãos na aterrissagem que a parte alta do peito.
		float hem = 1.0 - smoothstep(0.0, 0.089, d);
		float outer = smoothstep(0.050,0.14,abs(x));
		float seat = 1.0 - smoothstep(-0.081,-0.007,c0.y);
		float zone = bottom ? 0.25 + 0.23 * outer + 0.33 * seat + 0.30 * hem : 0.09 + 0.36 * hem + 0.15 * outer;
		if (!bottom && c0.z < 0.5) {
			zone *= 1.0 - 0.64 * smoothstep(0.28, 0.67, c1.z);
		}
		grains = grit(c, ridge, m + vec2(seed, seed * 0.74), zone, fabric_water, px_m);
	}
	if (!FRONT_FACING) {
		// No Forward+ a normal já acompanha o verso da peça.
		// A trama deixa passar mais luz na malha esportiva que no judogi.
		c *= canvas ? 0.58 : (0.80 + 0.10 * buraco);
	}
	NORMAL = sewn_normal(NORMAL, VERTEX, ridge * (1.0 - smoothstep(0.003, 0.010, span)));
	NORMAL = relief(NORMAL, VERTEX, fv, fo.rgb, (canvas ? 1.02 : 0.94) * amt);
	// a trama só existe de perto: de longe ela viraria faixas que tremem
	float trama = (1.0 - smoothstep(0.00078, 0.0026, weave_px)) * (1.0 - 0.72 * max(print_mask, patch));
	NORMAL = relief(NORMAL, VERTEX, wu, we.rgb, (canvas ? 0.68 : 0.12) * trama * (1.0 - 0.39 * film));
	NORMAL = relief(NORMAL, VERTEX, fio_uv, fio.rgb, 0.62 * fio_visivel * (1.0 - 0.45 * coating) * (1.0 - 0.39 * film));
	ALBEDO = c;
	float fiber = (we.a - 0.5) * trama;
	// A água escurece o fio absorvente. Só os pingos e as
	// películas sobre as estampas produzem reflexos concentrados.
	// Fibras secas espalham luz. O brilho direcional fica no cetim,
	// na película d'água e na tinta aplicada sobre a trama.
	float nap = (1.0 - max(print_mask, patch)) * (1.0 - film) * (1.0 - coating);
	float finish = mix(0.91, 0.53, coating) + nap * (0.14 * (hea - 0.5) + (canvas ? 0.034 : 0.0)) + 0.070 * buraco - 0.19 * fiber + 0.051 * yarn;
	finish += 0.048*porous - 0.046*jacquard - 0.074*sewn;
	finish = mix(finish, 0.56 - 0.13 * film, print_mask);
	finish = mix(finish, 0.72 - 0.16 * film, patch);
	finish = mix(finish, 0.31 + 0.25 * absorption, film * (0.72 - 0.38 * absorption));
	finish = mix(finish, 0.16, bead);
	finish = mix(finish, 0.84 - 0.37 * fabric_water, dirt);
	finish = mix(finish, 0.88 - 0.28 * fabric_water, grains);
	ROUGHNESS = mix(clamp(finish - 0.086 * welt - 0.05 * binding, 0.22, 0.97), 0.12, cris);
	SPECULAR = mix(0.19 - 0.061 * nap + 0.042 * welt + 0.12 * coating + 0.043 * film + 0.31 * bead, 0.9, cris);
	// Fibras erguidas espalham luz rasante. A sombra no vale da
	// dobra apaga esse brilho. Uma peça de cetim retém um reflexo
	// estreito, que acompanha o sentido do fio.
	float valley = amt * (1.0 - smoothstep(0.17, 0.61, fo.a));
	float fuzz = nap * (1.0 - 0.81 * fabric_water) * (1.0 - 0.72 * valley);
	fuzz *= 1.0 - 0.20 * response * tight;
	RIM = (canvas ? 0.108 : mix(0.037, 0.081, loose)) * fuzz;
	RIM_TINT = 0.79;
	BACKLIGHT = ALBEDO * (canvas ? 0.014 : (0.042 + 0.065 * buraco)) * nap;
	vec3 thread = dFdy(VERTEX) * dFdx(warp.x) - dFdx(VERTEX) * dFdy(warp.x);
	vec2 flow = vec2(dot(thread, TANGENT), dot(thread, BINORMAL));
	float span_sq = dot(flow, flow);
	ANISOTROPY = (satin ? 0.29 : 0.056 * nap) * (1.0 - film) * step(1e-22, span_sq);
	ANISOTROPY_FLOW = span_sq > 1e-22 ? flow * inversesqrt(span_sq) : vec2(0.0, 1.0);
	AO = mix(1.0, clamp(0.50 + 0.7 * fo.a, 0.0, 1.0), amt);
	AO *= 1.0 - 0.16 * response * bunch * (0.5 - 0.5 * lift);
	AO_LIGHT_AFFECT = 0.3;
}
