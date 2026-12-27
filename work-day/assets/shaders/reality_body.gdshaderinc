// CÓPIA de character.gdshaderinc para os corpos do reality: pele clara menos branca, mais espalhamento
// de luz, brilho da zona T e íris menos acesa. Mude aqui sem afetar o escritório.
// Personagens: um material só para todo mundo. A cor vem do vértice; o tipo de superfície vem do
// UV.x (0 pele, 1 malha, 2 jeans, 3 couro/calçado, 4 cabelo, 5 olho, 6 metal, 7 tecido liso, 8 corpo em
// camadas, 9 pelo curto, 10 rosto pintado aqui, 11 borracha, 12 unha, 13 moletom, 14 elastano) e a
// coordenada do padrão vem do UV2 (volta x comprimento, em metros, no corpo em repouso), então a
// trama acompanha o corpo quando ele anima.

// Molhado pela água (Swimmer): quanto e até que altura do corpo, em metros a partir dos pés.
instance uniform float soak = 0.0;
instance uniform float soak_h = 0.0;
// Altura em repouso para estampas ancoradas na roupa, independente da estatura.
instance uniform float body_height = 1.7;
// Rosto (material 10): medidas e cores da pessoa, na unidade da cabeça (HeadMesh._face_params).
// a = (meia distância dos olhos, altura dos olhos, altura da sobrancelha, grossura da sobrancelha)
// b = (meia largura da boca, altura da boca, lábio de cima, lábio de baixo)
// c = (base do nariz, barba por fazer, barba: 1 cheia 2 bigode 3 cavanhaque, couro cabeludo: 0 nada 0,6 raspado 1 cabelo 2 calvo)
// d = (raiz do cabelo na frente, na têmpora, costeleta, velhice)
// e = (cor da sobrancelha, traço feminino)   f = (cor dos lábios, maquiagem)
// g = (cor do cabelo, sardas)                h = (largura do nariz, comprimento do rosto, pele escura, criança)
instance uniform vec4 face_a = vec4(0.137, 0.5, 0.57, 1.0);
instance uniform vec4 face_b = vec4(0.108, 0.21, 0.031, 0.04);
instance uniform vec4 face_c = vec4(0.3, 0.0, 0.0, 1.0);
instance uniform vec4 face_d = vec4(0.8, 0.755, 0.55, 0.0);
instance uniform vec4 face_e = vec4(0.1, 0.07, 0.05, 0.5);
instance uniform vec4 face_f = vec4(0.6, 0.3, 0.3, 0.0);
instance uniform vec4 face_g = vec4(0.1, 0.07, 0.05, 0.0);
instance uniform vec4 face_h = vec4(1.0, 1.0, 0.4, 0.0);
// i = (z do centro do olho, canto de fora, canto de dentro, inclinação da fenda), em graus na esfera das pálpebras
// j = (pálpebra de cima, de baixo, dobra, cílios)
instance uniform vec4 face_i = vec4(0.3, 56.0, -56.0, 5.5);
instance uniform vec4 face_j = vec4(15.5, 17.5, 8.0, 0.6);
// k = (raio da esfera das pálpebras, quanto a linha dos lábios sobe para os lados)
instance uniform vec4 face_k = vec4(0.076, 0.1, 0.0, 0.0);

// Texturas de detalhe (tools/content/texturas_gente.py): RG = relevo, B = cavidade, A = cor.
// Ladrilhos repetidos pela coordenada de padrão (UV2, em metros); tamanhos em TILE_*.
uniform sampler2D tex_pele : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_malha : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_jeans : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_tecido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_moletom : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_couro : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_cabelo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_cachos : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = false;
// Corpo MakeHuman: detalhe da pele pintado (poros, rugas, barba rala, rubor) em camadas por idade e
// sexo; RGB = cor relativa à média da região (0.5 = igual), A = relevo fino.
uniform sampler2D pele_relevo : filter_linear_mipmap_anisotropic, repeat_disable;   // volume do peito, abdômen, costas e joelho
uniform sampler2D pele_zonas : filter_linear_mipmap, repeat_disable;                // sangue, melanina, poro, oleosidade
uniform sampler2D pele_musculos : filter_linear_mipmap_anisotropic, repeat_disable; // sulcos, veias
uniform sampler2D pele_fina : filter_linear_mipmap_anisotropic, repeat_enable;      // poro e linhas miúdas
uniform vec3 pele_corpo = vec3(0.0);      // liga, definição muscular, veias
uniform sampler2DArray skin_detail : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float skin_detail_k = 0.8;
instance uniform float skin_layer = -1.0;
// O que muda no rosto durante a cena: (rubor de raiva, vergonha ou bebida; lágrimas; gotas de suor; cansaço)
instance uniform vec4 alive = vec4(0.0);

varying flat int mid;
varying flat int lay;
varying vec4 lt;
varying vec4 lb;
varying vec2 puv0;
varying float body_y;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
// Some com o detalhe quando ele fica menor que um pixel (freq em radianos por metro).
float fd(float freq, float fw) {
	return clamp(1.5 - fw * freq * 0.5, 0.0, 1.0);
}

// body_height leva três números: altura (0..4), flexão do braço esquerdo (x4) e do direito (x64).
float bh() {
	return mod(body_height, 4.0);
}

#ifdef PANO
uniform sampler2D pano_tex : filter_nearest, repeat_disable;
uniform float pano_on = 0.0;
uniform int pano_linhas = 1;
#include "res://assets/shaders/reality_pano_detalhe.gdshaderinc"
#endif

void vertex() {
	mid = int(UV.x + 0.5);
	lay = int(UV.y + 0.5);
	lt = CUSTOM0;
	lb = CUSTOM1;
	puv0 = UV2;
#ifdef ROSTO_FINO
	if (mid == 5) {
		// com a pálpebra fechada, a saliência da córnea não atravessa a pele
		float pisca = clamp(lb.x > 0.0 ? expr_a.x : expr_a.y, 0.0, 1.0);
		VERTEX -= normalize(rosto_giro(NORMAL, TANGENT, CUSTOM2.xyz)[2]) * 0.0034 * pisca * expr_k.y;
	} else {
		rosto(VERTEX, NORMAL, TANGENT, CUSTOM2, lb.x);
	}
#endif
	if (lay >= 4096 && lt.b < 0.001 && lt.a > 1.5) {
		// bíceps: o braço dobra com força e o músculo sobe
		float dir = step(3.5, lt.a);
		float fr = floor(body_height / 64.0);
		float fl = floor((body_height - fr * 64.0) / 4.0);
		VERTEX += NORMAL * (lt.a - 2.0 - 2.0 * dir) * mix(fl, fr, dir) / 15.0 * 0.0135;
	}
#ifdef PANO
	molde = CUSTOM2;
	if (pano_on > 0.5) {
		// física na placa de vídeo (avatar_pano.gd): posição e normal prontas, no espaço do esqueleto
		ivec2 vc = ivec2(VERTEX_ID % 128, VERTEX_ID / 128);
		VERTEX = texelFetch(pano_tex, vc, 0).xyz;
		NORMAL = normalize(texelFetch(pano_tex, vc + ivec2(0, pano_linhas), 0).xyz);
	}
#endif
	body_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

#ifdef PANO
// O desenho do pano segue o molde, não as ilhas de UV: listra e trama dão a volta no corpo sem emenda torta. A volta
// fecha atrás do tronco e por dentro da perna e do braço, onde a roupa de verdade tem costura.
vec2 puv_molde() {
	if (molde.y > 5.0) {
		return puv0;
	}
	if (molde.w >= 0.0) {
		float eixo = (peca_tipo & 1024) != 0 ? eixo_perna : mix(0.185, 0.27, clamp(molde.w * 0.5, 0.0, 1.0));
		float raio = (peca_tipo & 1024) != 0 ? 0.085 : 0.055;
		return vec2(atan(molde.z, abs(molde.x) - eixo) * raio, -molde.y);
	}
	return vec2(atan(molde.x, molde.z) * 0.155, -molde.y);
}
#endif

// Superfície de cada material: mexe na cor e dá aspereza, especular e relevo (h).
// Lê o ladrilho com as derivadas de fora (o material muda por triângulo; dentro do if não há derivada).
vec4 dtx(sampler2D t, vec2 uv, vec2 tile, vec2 dx, vec2 dy) {
	if (!use_tex) {
		return vec4(0.5, 0.5, 1.0, 0.5);
	}
	return textureGrad(t, uv / tile, dx / tile, dy / tile);
}

vec3 relevo_uv(vec3 n, vec3 v, vec2 uv, vec2 tx, float k) {
	vec3 a = dFdx(v);
	vec3 b = dFdy(v);
	vec2 u1 = dFdx(uv);
	vec2 u2 = dFdy(uv);
	vec3 p2 = cross(b, n);
	vec3 p1 = cross(n, a);
	vec3 t = p2 * u1.x + p1 * u2.x;
	vec3 w = p2 * u1.y + p1 * u2.y;
	float m = inversesqrt(max(max(dot(t, t), dot(w, w)), 1e-20));
	vec2 q = (tx * 2.0 - 1.0) * k * sign(dot(a, p2) + 1e-20);
	return normalize(n + (t * q.x + w * q.y) * m);
}

// Aplica o ladrilho: relevo fino em dn (x ao longo de u, y ao longo de v), cor e cavidade.
void apply_tx(vec4 tx, float k_n, float k_a, float k_c, inout vec3 c, inout vec2 dn) {
	dn += (tx.rg * 2.0 - 1.0) * k_n;
	c *= (1.0 + (tx.a - 0.5) * 2.0 * k_a) * mix(1.0 - k_c, 1.0, tx.b);
}

void surf(int m, vec2 uv, float fw, vec2 dx, vec2 dy, inout vec3 c, out float rough, out float spec, out float h, out float rim, out vec2 dn) {
	rough = 0.7;
	spec = 0.5;
	h = 0.0;
	rim = 0.0;
	dn = vec2(0.0);
	// Só tecidos usam dobras. Pele, olhos, metal e cabelo não pagam essas duas amostras.
	float fold = 0.0;
	if (m == 1 || m == 2 || m == 7 || m == 13 || m == 14) {
		fold = vnoise(vec2(uv.x * 7.0, uv.y * 16.0)) + 0.5 * vnoise(vec2(uv.x * 15.0 + 3.1, uv.y * 31.0));
	}
#ifndef PANO
	if (m == 0) {
		// pele: tom que varia de leve, poros e linhas finas só de perto, brilho suave
		float tone = vnoise(uv * 7.0);
		vec4 tx = dtx(tex_pele, uv, vec2(0.06), dx, dy);
		c *= 0.965 + 0.05 * tone;
		// Poros são micro-relevo, não manchas escuras ou escamas. Preserva o tom escolhido.
		apply_tx(tx, 0.27, 0.14, 0.085, c, dn);
		// sangue e melanina nunca são uniformes: manchas largas e suaves, quase imperceptíveis uma a uma
		float blood = vnoise(uv * 62.0 + 3.0) * 0.6 + vnoise(uv * 168.0 + 9.0) * 0.4 - 0.5;
		float melanin = vnoise(uv * 31.0 + 17.0) - 0.5;
		c *= vec3(1.0) + vec3(0.020, -0.075, -0.065) * blood * 1.5 - vec3(0.05, 0.075, 0.09) * melanin;
		// ondulação de alguns milímetros, a que ainda aparece no enquadramento de rosto
		vec4 tx3 = dtx(tex_pele, uv.yx + vec2(0.05, 0.11), vec2(0.23), dx.yx, dy.yx);
		dn += (tx3.gr * 2.0 - 1.0) * 0.12;
		c *= 1.0 - 0.07 * (1.0 - tx3.b);
		// segunda escala, mais fina: poro e linha da pele em close
		float micro = clamp(1.0 - fw * 900.0, 0.0, 1.0);
		if (micro > 0.0) {
			vec4 tx2 = dtx(tex_pele, uv + vec2(0.013, 0.007), vec2(0.021), dx, dy);
			dn += (tx2.rg * 2.0 - 1.0) * 0.46 * micro;
			c *= 1.0 - 0.17 * micro * (1.0 - tx2.b);
		}
		rough = 0.60 - 0.07 * tone + 0.12 * (1.0 - tx.b);
		spec = 0.34 * mix(0.6, 1.0, tx.b);
		rim = 0.0;
	} else
#endif
	if (m == 1) {
		// malha: canelado fino, fibra e dobras
		// malha de camiseta é fina (jérsei): o ladrilho fica pequeno e o relevo suave
		vec4 tx = dtx(tex_malha, uv, vec2(0.022), dx, dy);
		c *= 0.97 + 0.05 * (vnoise(uv * 14.0) - 0.5);
		apply_tx(tx, 0.65, 0.3, 0.25, c, dn);
		rough = 0.93;
		spec = 0.2;
		h = fold * 1.1;
	} else if (m == 2) {
		// jeans: sarja diagonal fina, fio irregular na vertical e desbotado
		vec4 tx = dtx(tex_jeans, uv, vec2(0.032), dx, dy);
		float bleach = vnoise(uv * 5.0);
		// desbotado: mais claro onde o tecido dobra e gasta
		c *= (0.88 + 0.24 * bleach) * (1.0 + 0.18 * smoothstep(0.55, 1.0, fold));
		apply_tx(tx, 0.80, 0.46, 0.18, c, dn);
		rough = mix(0.89, 0.99, 1.0 - tx.b);
		spec = 0.23;
		h = fold * 1.3;
	} else if (m == 3) {
		// couro / calçado
		vec4 tx = dtx(tex_couro, uv, vec2(0.05), dx, dy);
		float n = vnoise(uv * 50.0);
		c *= 0.95 + 0.06 * n;
		apply_tx(tx, 0.6, 0.3, 0.3, c, dn);
		rough = 0.38 + 0.25 * (1.0 - tx.b);
		spec = 0.55;
		h = n * 0.2;
#ifndef PANO
	} else if (m == 4) {
		// cabelo: fios ao longo do comprimento
		// mechas largas suaves + fios finos (somem de longe)
		vec4 tx = dtx(tex_cabelo, uv, vec2(0.22, 0.45), dx, dy);
		float s3 = vnoise(vec2(uv.x * 45.0, uv.y * 2.0));
		c *= 0.92 + 0.16 * s3;
		apply_tx(tx, 0.7, 0.34, 0.22, c, dn);
		// Mechas com brilho largo; cavidades não esmagam cabelos castanhos em preto.
		rough = 0.62 + 0.12 * (1.0 - tx.b);
		spec = 0.24;
		h = s3 * 0.3;
	} else if (m == 15) {
		// cabelo cacheado ou crespo: cachos miúdos em vez de fios corridos
		vec4 tx = dtx(tex_cachos, uv, vec2(0.12), dx, dy);
		float k2 = vnoise(uv * 75.0);
		c *= 0.92 + 0.16 * k2;
		apply_tx(tx, 0.65, 0.32, 0.22, c, dn);
		rough = 0.65 + 0.1 * (1.0 - tx.b);
		spec = 0.26;
		h = k2 * 0.9;
	} else if (m == 9) {
		// pelo curto (sobrancelha, barba, raspado): fosco, fios finos
		vec4 tx = dtx(tex_cabelo, uv, vec2(0.012, 0.03), dx, dy);
		float s2 = vnoise(uv * 120.0);
		c *= 0.9 + 0.1 * s2;
		apply_tx(tx, 0.4, 0.5, 0.4, c, dn);
		rough = 0.78;
		spec = 0.28;
	} else if (m == 5) {
		// olho: UV2 = direção no olho (x, y); íris e pupila desenhadas aqui, a cor da íris vem do vértice
		// lt = íris desta pessoa: diâmetro, contorno, âmbar e pupila (0..1)
		uv /= mix(0.93, 1.07, lt.x);
		float r = length(uv);
		// Um filtro de meio pixel preserva a pupila quando o rosto encolhe.
		float aa = clamp(fw * 0.48, 0.01, 0.29);
		// Estrias radiais, colarete quente e anel limbar. O filtro usa o
		// raio em pixels e preserva a cor da íris mesmo à distância.
		float ring = 1.0 - smoothstep(0.46 - aa, 0.46 + aa, r);
		float pupil = 1.0 - smoothstep(mix(0.16, 0.25, lt.w) - aa, mix(0.16, 0.25, lt.w) + aa, r);
		float close = 1.0 - smoothstep(0.055, 0.26, fw);
		// castanho de olho é escuro e pouco saturado; laranja aceso é de boneco
		float ilum = dot(c, vec3(0.3, 0.59, 0.11));
		float quente = clamp((c.r - c.b) / max(c.r, 0.01), 0.0, 1.0);
		vec3 iris = mix(c, mix(vec3(ilum), c, 0.72) * 0.74, quente);
		if (close > 0.0 && ring > 0.0) {
			float angle = atan(uv.y, uv.x + 1e-6);
			float strand = vnoise(vec2(angle * 24.0, r * 6.0));
			float curl = vnoise(vec2(angle * 9.0, r * 17.0 + strand));
			float detail = (strand - 0.5) * 1.25 + (curl - 0.5) * 0.82;
			float collar = 1.0 - smoothstep(0.014,0.068,abs(r - 0.26 - 0.044 * curl));
			iris *= 1.0 + close * detail;
			iris += vec3(0.050,0.027,0.008) * lt.z * close * collar;
		}
		// A íris é mais clara embaixo. A pálpebra faz sombra em cima.
		iris *= 0.93 - mix(0.30, 0.70, lt.y) * smoothstep(0.31 - aa, 0.46 + aa, r);
		iris *= 1.18 - 0.66 * smoothstep(-0.30,0.20,uv.y);
		float corner = smoothstep(0.45,1.0,abs(uv.x));
		vec3 sclera = mix(vec3(0.42,0.392,0.35),vec3(0.24,0.14,0.11),corner);
		sclera *= 1.0 - 0.39 * smoothstep(0.06,0.53,abs(uv.y));
		// o limbo não é um risco: a íris escurece e se dissolve no branco em meio milímetro
		float limbo = 1.0 - smoothstep(0.405 - aa, 0.515 + aa, r);
		sclera = mix(sclera, sclera * vec3(0.62, 0.64, 0.70), 1.0 - smoothstep(0.46, 0.60, r));
		vec3 col = mix(sclera,iris,limbo);
		col = mix(col,vec3(0.003,0.002,0.003),pupil);
		col *= 1.0 - 0.61 * smoothstep(-0.045,0.44,uv.y);
		c = col;
		rough = mix(0.36,0.115,ring);
		spec = 0.52;
	} else if (m == 6) {
		rough = 0.3;
		spec = 0.5;
	} else if (m == 11) {
		// borracha, plástico (sola, chinelo, botão)
		c *= 0.97 + 0.04 * vnoise(uv * 90.0);
		rough = 0.62;
		spec = 0.4;
	} else if (m == 12) {
		// Unha: reflexo mais suave junto à cutícula.
		float cuticle = 1.0 - smoothstep(0.002, 0.011, uv.y);
		rough = mix(0.38, 0.52, cuticle);
		spec = 0.38;
		if (uv.x > 8.5) {
			// Dente: marfim translúcido. Dentro da boca só chega luz de preenchimento, fria, e o reflexo dela virava metal.
			c *= vec3(1.22, 1.04, 0.80);
			rough = 0.55;
			spec = 0.10;
		}
#endif
	} else if (m == 13) {
		// moletom / lã: felpudo, sem brilho
		vec4 tx = dtx(tex_moletom, uv, vec2(0.05), dx, dy);
		c *= 0.96 + 0.06 * (vnoise(uv * 11.0) - 0.5);
		apply_tx(tx, 0.7, 0.4, 0.25, c, dn);
		rough = 0.98;
		spec = 0.12;
		h = fold * 1.5;
		rim = 0.2;
	} else if (m == 14) {
		// elastano (banho, legging): liso, brilho suave, quase sem dobra
		vec4 tx = dtx(tex_malha, uv, vec2(0.012), dx, dy);
		c *= 0.97 + 0.04 * (vnoise(uv * 20.0) - 0.5);
		apply_tx(tx, 0.3, 0.15, 0.15, c, dn);
		rough = 0.5;
		spec = 0.45;
		h = fold * 0.25;
	} else {
		// tecido liso (camisa, farda, saia): trama fina e dobras
		vec4 tx = dtx(tex_tecido, uv, vec2(0.028), dx, dy);
		c *= 0.96 + 0.04 * (vnoise(uv * 30.0) - 0.5);
		apply_tx(tx, 0.8, 0.4, 0.35, c, dn);
		rough = 0.84;
		spec = 0.25;
		h = fold * 0.9;
	}
}

float g2(float dx, float dy) {
	return exp(-dx * dx - dy * dy);
}
float hl_seg(float a0, float y0, float a1, float y1, float a) {
	return mix(y0, y1, smoothstep(a0, a1, a));
}
// Linha da raiz do cabelo pelo azimute (os mesmos pontos de HeadMesh.hairline_table).
float hairline_y(float a, vec3 k) {
	if (a <= 0.38) { return hl_seg(0.0, k.x, 0.38, k.x - 0.012, a); }
	if (a <= 0.8) { return hl_seg(0.38, k.x - 0.012, 0.8, k.y, a); }
	if (a <= 1.1) { return hl_seg(0.8, k.y, 1.1, 0.645, a); }
	if (a <= 1.21) { return hl_seg(1.1, 0.645, 1.21, k.z + 0.03, a); }
	if (a <= 1.32) { return hl_seg(1.21, k.z + 0.03, 1.32, k.z, a); }
	if (a <= 1.42) { return hl_seg(1.32, k.z, 1.42, 0.62, a); }
	if (a <= 1.78) { return hl_seg(1.42, 0.62, 1.78, 0.64, a); }
	if (a <= 2.15) { return hl_seg(1.78, 0.64, 2.15, 0.47, a); }
	if (a <= 2.6) { return hl_seg(2.15, 0.47, 2.6, 0.39, a); }
	return hl_seg(2.6, 0.39, 3.14159, 0.38, a);
}

// Pintura do rosto por pixel. hp = ponto na cabeça em repouso (origem embaixo do queixo, +z frente);
// px = tamanho do pixel nessa unidade.
void face_paint(vec3 hp, float px, inout vec3 c, inout float rough, inout float spec, inout float h) {
	float ax = abs(hp.x);
	float y = hp.y;
	float th = atan(ax, hp.z);
	float front = smoothstep(0.02, 0.18, hp.z);
	float ex = face_a.x;
	float ey = face_a.y;
	float ybr = face_a.z;
	float mw = face_b.x;
	float yst = face_b.y;
	float hu = face_b.z;
	float hl = face_b.w;
	float ysn = face_c.x;
	float old = face_d.w;
	float fem = face_e.w;
	float makeup = face_f.w;
	float nw = face_h.x;
	float fsv = face_h.y;
	float mel = face_h.z;
	float kid = face_h.w;
	vec3 hair = pow(max(face_g.rgb, vec3(0.0)), vec3(2.2));
	float det = clamp(1.5 - px * 260.0, 0.0, 1.0);      // detalhe fino só de perto
	// --- olhos: a fenda é recortada aqui (a mesma conta de HeadMesh.lid_edges), com a linha dos
	// cílios, a dobra da pálpebra de cima e a sombra da pálpebra
	vec3 ev = vec3(ax - ex, y - ey, hp.z - face_i.x);
	float lidk = 0.0;
	float rho = length(ev);
	if (ev.z > 0.0 && rho < face_k.x * 1.12) {
		float ea = degrees(atan(ev.x, ev.z));
		float eb = degrees(asin(clamp(ev.y / rho, -1.0, 1.0)));
		float al = face_i.y;
		float am = face_i.z;
		float u = clamp((ea - am) / (al - am), 0.0, 1.0);
		float base = mix(-3.0, -3.0 + face_i.w, u);
		if (ea > al) {
			base = -3.0 + face_i.w + (ea - al) * 0.3;
		} else if (ea < am) {
			base = -3.0 - (am - ea) * 0.1;
		}
		float up = base + face_j.x * pow(max(sin(3.14159 * pow(u, 0.82)), 0.0), 0.72);
		float lo = base - face_j.y * pow(max(sin(3.14159 * pow(u, 1.12)), 0.0), 0.9);
		if (ea > am && ea < al && eb < up && eb > lo) {
			discard;
		}
		float inr = smoothstep(am - 3.0, am + 5.0, ea) * (1.0 - smoothstep(al - 1.0, al + 6.0, ea));
		float arch = pow(max(sin(3.14159 * u), 0.0), 0.5);
		float crv = face_j.z * (0.5 + 0.5 * arch);
		vec3 lashc = hair * 0.22 + vec3(0.004);
		if (eb >= up) {
			float dl = eb - up;
			lidk = (1.0 - smoothstep(crv - 1.0, crv + 1.5, dl)) * inr;
			c *= mix(vec3(1.0), vec3(0.9, 0.84, 0.85), lidk * (0.6 + 0.4 * old));
			c = mix(c, vec3(0.2, 0.13, 0.17), lidk * 0.45 * makeup * (1.0 - smoothstep(0.0, crv, dl) * 0.6));
			float crease = exp(-pow((dl - crv) / 1.1, 2.0)) * inr * step(0.5, face_j.z);
			c *= 1.0 - 0.32 * crease;
			float lk = (1.0 - smoothstep(0.3, 1.6 + 1.6 * u + 1.5 * makeup, dl)) * inr;
			c = mix(c, lashc, lk * min(0.5 + 0.6 * face_j.w, 1.0));
		} else {
			float dl = lo - eb;
			float lk = (1.0 - smoothstep(0.2, 1.5, dl)) * smoothstep(0.15, 0.55, u) * inr;
			c = mix(c, lashc, lk * 0.45 * face_j.w);
			c *= mix(vec3(1.0), vec3(1.0, 0.9, 0.9), (1.0 - smoothstep(0.0, 6.0, dl)) * inr * 0.6);
		}
	}
	// --- tom da pele: corado nas maçãs, na ponta do nariz e no queixo; sombra em volta dos olhos
	float flush = 0.55 * g2((ax - 0.165) / 0.085, (y - ysn - 0.025) / 0.065) + 0.3 * g2(ax / (0.05 * nw), (y - ysn - 0.05 * fsv) / 0.035)
		+ 0.18 * g2(ax / 0.07, (y - 0.07) / 0.05);
	// Pele escura quase não mostra o corado; o tom é mais rosado que laranja (antes deixava o rosto
	// de pele morena alaranjado em relação ao corpo).
	float light_skin = 1.0 - smoothstep(0.25, 0.8, mel);
	flush *= front * (0.55 + 0.45 * kid + 0.5 * makeup) * mix(0.2, 1.0, light_skin);
	c *= mix(vec3(1.0), vec3(1.03, 0.88, 0.9), clamp(flush, 0.0, 1.0));
	float socket = g2((ax - ex) / 0.085, (y - ey - 0.012) / 0.045) * front;
	c *= mix(vec3(1.0), vec3(0.86, 0.8, 0.8), socket * (0.45 + 0.3 * old));
	float under = g2((ax - ex * 0.95) / 0.06, (y - ey + 0.052 * fsv) / 0.02) * front;
	c *= mix(vec3(1.0), vec3(0.83, 0.78, 0.82), under * (0.25 + 0.5 * old));
	// testa e dorso do nariz um pouco mais claros e lisos (zona oleosa)
	float tz = (g2(ax / 0.16, (y - ybr - 0.1) / 0.08) + g2(ax / (0.03 * nw), (y - ysn - 0.12 * fsv) / 0.08)) * front;
	rough -= 0.07 * tz;
	// --- sardas
	if (face_g.w > 0.01) {
		vec2 fq = vec2(hp.x, y) * 150.0;
		vec2 cell = floor(fq);
		vec2 ff = fract(fq) - 0.5 - (vec2(hash12(cell), hash12(cell + 5.7)) - 0.5) * 0.6;
		float dot_k = (1.0 - smoothstep(0.08, 0.2, length(ff))) * step(0.45, hash12(cell + 2.3));
		float area = g2(ax / 0.2, (y - ysn - 0.07) / 0.085) * front;
		c *= 1.0 - 0.3 * dot_k * area * face_g.w * det;
	}
	// --- narinas
	float nos = 1.0 - smoothstep(0.5, 1.0, length(vec2((ax - 0.03 * nw) / (0.018 * nw), (y - ysn - 0.012 * fsv) / (0.0095 * fsv))));
	c *= 1.0 - 0.8 * nos * smoothstep(0.3, 0.36, hp.z);
	// --- rugas: testa, pés de galinha, entre as sobrancelhas
	if (old > 0.02) {
		float wob = vnoise(vec2(hp.x * 7.0, y * 22.0));
		float fl = pow(0.5 + 0.5 * sin(y * 200.0 + 5.0 * wob), 8.0) * smoothstep(ybr + 0.035, ybr + 0.07, y) * (1.0 - smoothstep(0.2, 0.3, ax)) * front;
		vec2 cf = vec2(ax - ex - 0.07, y - ey);
		float cfa = atan(cf.y, cf.x);
		float crow = pow(0.5 + 0.5 * sin(cfa * 11.0), 6.0) * g2((length(cf) - 0.035) / 0.03, cfa / 1.1) * step(0.0, cf.x);
		float gl = pow(0.5 + 0.5 * cos((ax - 0.018) * 260.0), 6.0) * g2((ax - 0.018) / 0.012, (y - ybr - 0.005) / 0.035) * front;
		float wr = clamp(fl * 0.9 + crow + gl, 0.0, 1.0) * old * det;
		c *= 1.0 - 0.16 * wr;
		h -= 0.03 * wr;
	}
	// --- lábios
	float qx = ax / mw;
	float ms2 = sin(th) * sin(th);
	float my = y - yst - face_k.y * ms2 * (0.25 + 0.75 * ms2);
	float lip = 0.0;
	if (qx < 1.4 && abs(my) < 0.12 && hp.z > 0.12) {
		float xs = max(1.0 - qx * qx, 0.0);
		float bow = 1.0 + 0.22 * exp(-pow((ax - 0.03) / 0.022, 2.0)) - 0.2 * exp(-pow(ax / 0.013, 2.0));
		float up = hu * 0.96 * sqrt(xs) * bow;
		float lo = hl * 0.96 * pow(xs, 0.6);
		float d = my > 0.0 ? up - my : lo + my;
		float soft = 0.0045 + px;
		lip = smoothstep(-soft * 0.4, soft, d) * step(0.0001, xs);
		vec3 lc = pow(max(face_f.rgb, vec3(0.0)), vec3(2.2));
		lc = mix(lc, lc * vec3(1.15, 0.55, 0.6), 0.6 * makeup);
		// o de cima fica na sombra; o de baixo pega luz no meio
		float shade = my > 0.0 ? 0.86 : 1.0 + 0.1 * g2(ax / (mw * 0.55), (my + lo * 0.5) / (hl * 0.4));
		float lines = vnoise(vec2(hp.x * 520.0, y * 40.0)) - 0.5;
		c = mix(c, lc * shade * (1.0 + 0.1 * lines * det), lip * (0.86 + 0.1 * makeup));
		rough = mix(rough, 0.34 - 0.1 * makeup, lip);
		spec = mix(spec, 0.5, lip);
		h += lines * 0.012 * lip * det;
		// linha da boca e cantos
		float line = (1.0 - smoothstep(0.0012 + px * 0.5, 0.0045 + px, abs(my + 0.0015 * (1.0 - xs)))) * (1.0 - smoothstep(0.9, 1.06, qx));
		c *= 1.0 - 0.62 * line;
		c *= 1.0 - 0.25 * g2((ax - mw) / 0.014, my / 0.012);
	}
	// --- sobrancelhas
	float x0 = ex - 0.08;
	float x1 = ex + 0.098;
	float u = (ax - x0) / (x1 - x0);
	if (u > -0.1 && u < 1.1 && abs(y - ybr) < 0.07 && hp.z > 0.05) {
		float uc = clamp(u, 0.0, 1.0);
		float amp = 0.011 + 0.012 * fem;
		float arch = uc < 0.62 ? sin(uc / 0.62 * 1.5708) : 1.2 * cos((uc - 0.62) / 0.38 * 1.5708) - 0.2;
		float yc = ybr - 0.006 + amp * arch;
		float tk = face_a.w * mix(0.0125, 0.0035, smoothstep(0.2, 1.0, uc)) * smoothstep(-0.06, 0.1, u);
		float dv = (y - yc) / max(tk, 1e-4);
		// fios: inclinados para fora e para cima no começo, deitando para fora na cauda
		float slope = mix(1.1, -0.25, smoothstep(0.0, 0.8, uc));
		float st1 = vnoise(vec2((y - yc - slope * (ax - x0)) * 950.0, ax * 120.0 + y * 60.0));
		float st2 = vnoise(vec2(ax * 60.0, y * 60.0));
		float edge_n = (st1 - 0.5) * 0.55 * det;
		float k = (1.0 - smoothstep(0.55 + edge_n, 1.05 + edge_n + px / max(tk, 1e-4), abs(dv))) * smoothstep(-0.03, 0.03, u) * (1.0 - smoothstep(0.95, 1.03, u));
		k *= mix(1.0, 0.62 + 0.6 * st1, det) * (0.8 + 0.2 * st2);
		k = clamp(k, 0.0, 1.0) * (0.93 - 0.25 * kid);
		vec3 bc = pow(max(face_e.rgb, vec3(0.0)), vec3(2.2));
		c = mix(c, bc * (0.75 + 0.5 * st1), k);
		rough = mix(rough, 0.72, k);
		h += st1 * 0.02 * k * det;
	}
	// --- barba e barba por fazer: da costeleta ao canto do bigode, até um pouco abaixo da mandíbula
	float stub = face_c.y;
	int bid = int(face_c.z + 0.5);
	if ((stub > 0.01 || bid > 0) && th < 1.5 && y < 0.62) {
		float yj = 0.175 * fsv * sin(th) * sin(th);
		float bs = smoothstep(0.25, 1.3, th);
		float cheek = mix(ysn - 0.012, face_d.z + 0.03, bs) - 0.07 * sin(3.14159 * bs) * (1.0 - 0.3 * bs);
		float region = smoothstep(yj - 0.09, yj - 0.04, y) * (1.0 - smoothstep(cheek - 0.05, cheek + 0.02, y))
			* (1.0 - smoothstep(1.3, 1.45, th)) * (1.0 - lip);
		float mou = region * smoothstep(-0.014, 0.004, my) * (1.0 - smoothstep(mw * 1.12, mw * 1.34, ax));
		float goat = region * (1.0 - smoothstep(mw * 1.0, mw * 1.28, ax));
		float bk = 0.0;
		if (bid == 1) { bk = region; }
		else if (bid == 2) { bk = mou; }
		else if (bid == 3) { bk = goat; }
		float s1 = vnoise(vec2(hp.x * 700.0 + y * 150.0, y * 260.0));
		float s2 = vnoise(vec2(hp.x, y) * 90.0);
		float dots = vnoise(vec2(hp.x, y + hp.z) * 1100.0);
		// por fazer: sombra com pontinhos
		float sk = clamp(region * stub * (1.0 - bk) * mix(1.0, 0.55 + 0.9 * dots, det), 0.0, 1.0);
		c = mix(c, mix(c * 0.7, hair, 0.22), sk);
		rough = mix(rough, 0.68, sk);
		float bkk = clamp(bk * (0.9 + 0.2 * s2) * mix(1.0, 0.7 + 0.5 * s1, det), 0.0, 1.0);
		c = mix(c, hair * (0.7 + 0.5 * s1), bkk * 0.96);
		rough = mix(rough, 0.78, bkk);
		spec = mix(spec, 0.28, bkk);
		h += s1 * 0.05 * bkk * det;
	}
	// --- couro cabeludo: da linha da raiz para cima tem a cor do cabelo (raiz), raspado ou calvo
	float scalp = face_c.w;
	if (scalp > 0.01 && y > 0.3) {
		float jag = (vnoise(vec2(th * 55.0, 1.7)) - 0.5) * 0.018 + (vnoise(vec2(th * 300.0, 4.1)) - 0.5) * 0.012 * det;
		float yh = hairline_y(th, face_d.xyz) + jag;
		float k = smoothstep(yh - 0.004 - px, yh + 0.012 + px, y);
		float dens = 1.0;
		if (scalp > 1.5) {
			// calvo: sobra a ferradura dos lados e atrás
			k *= smoothstep(1.0, 1.3, th) * (1.0 - smoothstep(0.76, 0.84, y + 0.08 * (1.0 - smoothstep(1.2, 2.2, th))));
			dens = 0.8;
		} else if (scalp < 0.9) {
			dens = scalp;
		}
		float s1 = vnoise(vec2(th * 420.0, y * 60.0));
		float dots = vnoise(vec2(th * 900.0, y * 1100.0));
		float kk = clamp(k * dens * mix(1.0, (dens < 0.9 ? 0.6 + 0.8 * dots : 0.85 + 0.3 * s1), det), 0.0, 1.0);
		c = mix(c, hair * (0.62 + 0.3 * s1), kk);
		rough = mix(rough, 0.75, kk);
		spec = mix(spec, 0.3, kk);
	}
}

// Estampa das peças: 1 listras, 2 listras finas, 3 risca de giz, 4 xadrez, 5 poá, 6 floral.
#include "res://assets/shaders/character_print.gdshaderinc"

// ---------------------------------------------------------------- criador de personagem
// No corpo MakeHuman os vetores do rosto antigo (b a k) carregam o que o criador escolhe:
// b = blush (cor, força)          c = sombra dos olhos (cor, força)
// d = (sardas, pintas, olheiras, rugas)   e = (vermelhidão, oleosidade, vitiligo, manchas de sol)
// f = (delineado, contorno, brilho nos lábios, cicatriz)
// h, i, j, k = até quatro tatuagens: (desenho + 32 * lugar, tamanho em metros, giro, força + 2 * tinta)
#include "res://assets/shaders/reality_tatuagem_lugares.gdshaderinc"

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0));
}
float sd_star(vec2 p, float n, float r0, float r1) {
	float a = atan(p.x, p.y);
	float k = 0.5 + 0.5 * cos(a * n);
	return length(p) - mix(r0, r1, k * k);
}
// Desenhos em coordenadas de -1 a 1. Devolve distância com sinal (negativo = tinta).
float tattoo_shape(int id, vec2 p) {
	float r = length(p);
	float a = atan(p.x, p.y);
	if (id == 0) { return sd_star(p, 5.0, 0.36, 0.95); }
	if (id == 1) {
		vec2 q = vec2(abs(p.x), p.y + 0.12);
		return q.x + q.y * 0.86 > 0.74 ? length(q - vec2(0.42, 0.42)) - 0.48 : max(dot(q, normalize(vec2(1.0, -0.98))) - 0.62, -9.0);
	}
	if (id == 2) {
		float d = sd_seg(p, vec2(0.0, -0.78), vec2(0.0, 0.55)) - 0.06;
		d = min(d, abs(length(p - vec2(0.0, 0.74)) - 0.15) - 0.05);
		d = min(d, sd_seg(p, vec2(-0.32, 0.36), vec2(0.32, 0.36)) - 0.05);
		float arc = abs(length(p - vec2(0.0, -0.08)) - 0.68) - 0.07;
		d = min(d, max(arc, p.y + 0.26));
		return min(d, sd_seg(vec2(abs(p.x), p.y), vec2(0.66, -0.24), vec2(0.78, -0.40)) - 0.09);
	}
	if (id == 3) {
		// rosa: pétalas em espiral, cabo e duas folhas
		vec2 q = p - vec2(0.0, 0.32);
		float rr = length(q);
		float aa = atan(q.x, q.y);
		float d = abs(rr - 0.12 - 0.075 * fract(aa / 6.28318 + 0.5) * 6.0 * 0.32 - 0.035 * sin(aa * 5.0)) - 0.03;
		d = min(d, abs(rr - 0.46 - 0.05 * sin(aa * 5.0 + 1.0)) - 0.035);
		d = min(d, sd_seg(p, vec2(0.0, -0.14), vec2(0.05, -0.92)) - 0.03);
		vec2 l = vec2(abs(p.x - 0.02), p.y + 0.52);
		float leaf = max(length(l - vec2(0.06, 0.18)) - 0.30, length(l - vec2(0.30, -0.06)) - 0.30);
		return min(d, abs(leaf) - 0.02);
	}
	if (id == 4) {
		vec2 q = vec2(p.x + 0.26 * sin(p.y * 4.2), p.y);
		float w = 0.17 * (1.0 - abs(p.y) * 0.98);
		float d = abs(q.x) - w;
		vec2 h1 = vec2(p.x - 0.22 * sign(p.y + 0.001), abs(p.y) - 0.42);
		d = min(d, max(length(h1) - 0.34, 0.28 - length(h1 - vec2(0.10 * sign(p.y + 0.001), 0.08))));
		return max(d, abs(p.y) - 0.98);
	}
	if (id == 5) {
		float d = abs(p.y + 0.42 - 0.12 * sin(p.x * 7.0)) - 0.04;
		d = min(d, abs(p.y + 0.62 - 0.10 * sin(p.x * 7.0 + 1.0)) - 0.03);
		vec2 q = p - vec2(-0.05, -0.02);
		float curl = max(abs(length(q) - 0.52) - 0.07, -q.y - 0.18);
		d = min(d, curl);
		d = min(d, max(abs(length(q - vec2(0.26, 0.10)) - 0.24) - 0.05, -(q.x - 0.18)));
		return max(d, abs(p.x) - 0.95);
	}
	if (id == 6) {
		float ray = abs(fract(a / 6.28318 * 12.0) - 0.5);
		return min(r - 0.40, max(max(0.50 - r, r - 0.92), ray * r * 0.9 - 0.10 * (1.0 - r)));
	}
	if (id == 7) { return max(r - 0.82, 0.66 - length(p - vec2(0.34, 0.12))); }
	if (id == 8) {
		vec2 q = vec2(abs(p.x), p.y);
		float w1 = length((q - vec2(0.48, 0.32)) * vec2(1.0, 1.15)) - 0.42;
		float w2 = length((q - vec2(0.36, -0.36)) * vec2(1.1, 1.0)) - 0.32;
		float d = abs(min(w1, w2)) - 0.045;
		d = min(d, length(q - vec2(0.54, 0.34)) - 0.12);
		d = min(d, length(q - vec2(0.38, -0.38)) - 0.08);
		d = min(d, length(q * vec2(1.0, 0.16)) - 0.075);
		return min(d, sd_seg(q, vec2(0.02, 0.46), vec2(0.20, 0.82)) - 0.02);
	}
	if (id == 9) {
		float d = sd_seg(p, vec2(0.0, -0.9), vec2(0.0, 0.8)) - 0.025;
		vec2 q = vec2(abs(p.x), p.y);
		d = min(d, sd_seg(q, vec2(0.0, 0.92), vec2(0.20, 0.62)) - 0.04);
		for (int k = 0; k < 4; k++) {
			d = min(d, sd_seg(q, vec2(0.0, -0.46 - 0.11 * float(k)), vec2(0.18, -0.60 - 0.11 * float(k))) - 0.02);
		}
		return d;
	}
	if (id == 10) {
		float d = 9.0;
		for (int k = 0; k < 3; k++) {
			vec2 q = p - vec2(0.0, 0.12 - 0.26 * float(k));
			q.x = abs(q.x);
			float t = max(dot(q, vec2(0.866, 0.5)) - 0.28, -q.y - 0.28);
			d = min(d, abs(t) - 0.028);
		}
		return d;
	}
	if (id == 11) {
		float d = abs(r - 0.92) - 0.025;
		d = min(d, abs(r - 0.60 - 0.13 * abs(cos(a * 6.0))) - 0.025);
		d = min(d, abs(r - 0.34 - 0.12 * abs(cos(a * 4.0))) - 0.025);
		d = min(d, r - 0.10);
		return min(d, length(vec2(abs(fract(a / 6.28318 * 12.0) - 0.5) * r * 0.52, r - 0.83)) - 0.035);
	}
	if (id == 12) {
		// escrita cursiva: laços ao longo de uma linha
		float x = clamp(p.x, -0.95, 0.95);
		float amp = 0.20 + 0.16 * step(0.55, fract(sin(floor(x * 5.0) * 12.9) * 43758.5));
		float y = amp * sin(x * 26.0) * (0.75 + 0.25 * sin(x * 7.0));
		float d = abs(p.y - y) * 0.24 - 0.018;
		d = min(d, sd_seg(p, vec2(-0.9, -0.42), vec2(0.86, -0.36)) - 0.014);
		return max(d, abs(p.x) - 0.97);
	}
	if (id == 13) {
		float d = sd_seg(p, vec2(0.0, -0.95), vec2(0.0, 0.85)) - 0.022;
		vec2 q = vec2(abs(p.x), p.y);
		for (int k = 0; k < 5; k++) {
			vec2 c = q - vec2(0.24 - 0.025 * float(k), -0.52 + 0.30 * float(k));
			c = vec2(c.x * 0.77 + c.y * 0.64, c.y * 0.77 - c.x * 0.64);
			d = min(d, length(c * vec2(1.0, 2.3)) - 0.20 + 0.018 * float(k));
		}
		return d;
	}
	if (id == 14) {
		float d = max(max(p.x - 0.30 - p.y * 0.20, -p.x - 0.12 + p.y * 0.42), -p.y - 0.02);
		vec2 q = -p;
		d = min(d, max(max(q.x - 0.30 - q.y * 0.20, -q.x - 0.12 + q.y * 0.42), -q.y - 0.02));
		return max(d, abs(p.y) - 0.95);
	}
	if (id == 15) {
		float lid = max(length(p - vec2(0.0, -0.62)) - 1.05, length(p - vec2(0.0, 0.62)) - 1.05);
		float d = abs(lid) - 0.035;
		d = min(d, max(abs(r - 0.29) - 0.035, lid));
		d = min(d, r - 0.12);
		float ray = abs(fract(a / 6.28318 * 16.0) - 0.5) * r * 0.42 - 0.02;
		return min(d, max(max(ray, 0.62 - r), max(r - 0.86, -p.y + 0.30)));
	}
	if (id == 16) { return min(abs(p.y) - 0.22, abs(abs(p.y) - 0.36) - 0.04); }
	// cobra
	float sx = 0.34 * sin(p.y * 6.0);
	float d2 = abs(p.x - sx) * 0.62 - 0.085 * (1.0 - smoothstep(0.3, 1.0, -p.y));
	d2 = max(d2, abs(p.y) - 0.80);
	d2 = min(d2, length((p - vec2(0.34 * sin(4.8), 0.84)) * vec2(1.0, 0.72)) - 0.13);
	return d2;
}

void tattoo(vec4 t, vec2 suv, float fw, inout vec3 c) {
	if (t.w <= 0.01 || t.y <= 0.001) {
		return;
	}
	int code = int(t.x + 0.5);
	int id = code & 31;
	int pl = code >> 5;
	if (pl >= TAT_N) {
		return;
	}
	float ink_id = floor(t.w * 0.5);
	float k = clamp(t.w - ink_id * 2.0, 0.0, 1.0);
	for (int part = 0; part < 2; part++) {
		int ix = pl + part * TAT_N;
		if (part == 1 && distance(TAT_C[ix], TAT_C[pl]) < 0.001) {
			break;
		}
		vec2 d = suv - TAT_C[ix];
		if (abs(d.x) > 0.085 || abs(d.y) > 0.085) {
			continue;
		}
		vec4 m = TAT_M[ix];
		vec2 q = vec2(m.x * d.x + m.y * d.y, m.z * d.x + m.w * d.y) + TAT_O[ix];
		float cs = cos(t.z);
		float sn = sin(t.z);
		q = vec2(q.x * cs + q.y * sn, q.y * cs - q.x * sn) / t.y;
		if (id == 16) {
			q.x = clamp(q.x, -0.1, 0.1);
		}
		float px = max(fw * 1.15 / t.y, 0.004);
		if (max(abs(q.x), abs(q.y)) > 1.15 && id != 16) {
			continue;
		}
		float sd = tattoo_shape(id, q);
		// tinta velha espalha um pouco na pele e nunca é preto puro
		float ink = 1.0 - smoothstep(-px, px + 0.018, sd);
		float worn = 0.86 + 0.14 * vnoise(q * 34.0);
		vec3 col = vec3(0.028, 0.034, 0.042);
		if (ink_id > 0.5 && ink_id < 1.5) { col = vec3(0.30, 0.020, 0.022); }
		else if (ink_id > 1.5 && ink_id < 2.5) { col = vec3(0.018, 0.060, 0.20); }
		else if (ink_id > 2.5 && ink_id < 3.5) { col = vec3(0.020, 0.13, 0.060); }
		else if (ink_id > 3.5) { col = 0.05 + 0.24 * (0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + q.x * 2.2 + q.y * 2.9)); }
		c = mix(c, mix(col, c * col * 3.2, 0.30), ink * worn * k * 0.90);
	}
}

// Pele do corpo todo: vitiligo, pintas e manchas de sol, em coordenadas do mapa da pele.
void skin_body(vec2 suv, float px, inout vec3 c) {
	float seed = face_g.a;
	float vit = face_e.z;
	if (vit > 0.01) {
		float n = vnoise(suv * 21.0 + seed * 31.0) * 0.6 + vnoise(suv * 57.0 + seed * 17.0) * 0.28 + vnoise(suv * 170.0) * 0.12;
		float k = smoothstep(0.80 - 0.42 * vit, 0.83 - 0.42 * vit, n);
		c = mix(c, vec3(0.80, 0.60, 0.50) * mix(1.0, 0.9, vnoise(suv * 300.0)), k * 0.9);
	}
	float moles = face_d.y;
	if (moles > 0.01 && px < 0.004) {
		vec2 cell = suv * 46.0 + seed * 9.0;
		vec2 id = floor(cell);
		vec2 o = vec2(hash12(id), hash12(id + 3.1)) * 0.7 + 0.15;
		float on = step(1.0 - 0.34 * moles, hash12(id + 8.7));
		float r = 0.018 + 0.030 * hash12(id + 5.9);
		c *= vec3(1.0) - vec3(0.52, 0.62, 0.66) * on * (1.0 - smoothstep(r * 0.6, r, length(fract(cell) - o)));
	}
	float sun = face_e.w;
	if (sun > 0.01) {
		float n = vnoise(suv * 44.0 + seed * 5.0) * vnoise(suv * 13.0 + 4.0);
		c *= vec3(1.0) - vec3(0.13, 0.20, 0.23) * sun * smoothstep(0.26, 0.46, n);
	}
}

// alive.w guarda três coisas: cansaço (parte decimal), bronzeado (inteiro / 50) e 100 a mais no corpo feminino.
float tired_k() {
	return fract(alive.w) / 0.98;
}

// Bronzeado: a cor sobe onde o sol bate e a roupa de banho deixa a marca. Queimadura fica vermelha e quente.
// p é a posição em repouso, contada a partir dos olhos.
void tan_skin(vec3 p, inout vec3 c, inout float rough) {
	float aw = alive.w;
	float fem = step(100.0, aw);
	float tn = floor(aw - 100.0 * fem) / 50.0;
	float burn = clamp(soak_h - 3.0, 0.0, 1.0);
	if (tn < 0.02 && burn < 0.02) {
		return;
	}
	float H = bh();
	float ax = abs(p.x) / H;
	float y = p.y / H;
	float edge = 0.004;
	// parte de baixo: sunga ou biquíni
	float low = mix(-0.520, -0.462 + 0.055 * smoothstep(0.03, 0.10, ax), fem);
	float hip = smoothstep(low - edge, low + edge, y) * (1.0 - smoothstep(-0.372 - edge, -0.372 + edge, y)) * (1.0 - smoothstep(0.118, 0.126, ax));
	// parte de cima: bojo, tira em volta do tronco e alça até o ombro
	vec2 q = vec2((ax - 0.045) / 0.040, (y + 0.212) / 0.042);
	float cup = (1.0 - smoothstep(0.92, 1.05, length(q))) * step(0.0, p.z + 0.02);
	float band = (1.0 - smoothstep(0.006, 0.010, abs(y + 0.243))) * (1.0 - smoothstep(0.100, 0.106, ax));
	float strap = (1.0 - smoothstep(0.004, 0.007, abs(ax - 0.052))) * step(-0.20, y) * step(y, -0.115);
	float cloth = max(hip, fem * max(cup, max(band, strap)));
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	// pele escura também escurece e ganha brilho, só que menos
	float show = mix(0.45, 1.0, smoothstep(0.04, 0.30, lum));
	float k = tn * show * (1.0 - 0.92 * cloth);
	c *= mix(vec3(1.0), vec3(0.70, 0.575, 0.465), k);
	rough -= 0.05 * k;
	float up = smoothstep(-0.30, -0.10, y) * 0.6 + 0.4;
	float red = burn * show * (1.0 - cloth) * up * (0.85 + 0.3 * vnoise(p.xy * 40.0));
	c *= mix(vec3(1.0), vec3(1.10, 0.60, 0.56), clamp(red, 0.0, 1.0));
}

// Rosto que reage: sangue sobe nas bochechas, no nariz e nas orelhas, os olhos marejam, a lágrima desce, a testa sua.
void alive_face(vec4 local, vec4 mask, float px, inout vec3 c, inout float rough, inout float spec, inout float h) {
	float face = clamp(mask.b, 0.0, 1.0);
	vec2 p = vec2(abs(local.x), local.y);
	vec2 eye = p - vec2(face_a.x, -0.001);
	float seed = face_g.a;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	if (alive.x > 0.01) {
		float cheeks = exp(-pow((p.x - 0.041) / 0.021, 2.0) - pow((p.y + 0.030) / 0.022, 2.0));
		float nose = exp(-pow(p.x / 0.014, 2.0) - pow((p.y + 0.034) / 0.018, 2.0));
		float ears = smoothstep(0.066, 0.076, p.x);
		float brow = 0.35 * exp(-pow(p.x / 0.03, 2.0) - pow((p.y - 0.03) / 0.018, 2.0));
		float m = clamp(cheeks + 0.7 * nose + 0.85 * ears + brow, 0.0, 1.0) * (0.75 + 0.5 * vnoise(local.xy * 60.0 + seed));
		// em pele escura o rubor aparece como calor e brilho, quase sem mudar a cor
		float show = mix(0.35, 1.0, smoothstep(0.03, 0.28, lum));
		c *= vec3(1.0) + vec3(0.13, -0.24, -0.20) * m * alive.x * show;
		rough -= 0.05 * m * alive.x;
	}
	if (tired_k() > 0.02) {
		float bag = exp(-pow(eye.x / 0.017, 2.0) - pow((eye.y + 0.014 - eye.x * eye.x * 9.0) / 0.0075, 2.0));
		c *= vec3(1.0) - vec3(0.17, 0.25, 0.17) * bag * tired_k();
		c = mix(c, vec3(dot(c, vec3(0.34, 0.5, 0.16))) * vec3(1.05, 1.0, 0.95), 0.12 * tired_k() * face);
	}
	if (alive.y > 0.01) {
		// pálpebra inchada e vermelha, e o rastro molhado que serpenteia pela bochecha
		float rim = exp(-pow(eye.x / 0.019, 2.0) - pow(eye.y / 0.0125, 2.0));
		c *= vec3(1.0) + vec3(0.06, -0.22, -0.18) * rim * alive.y;
		float fall = clamp((-0.011 - p.y) / 0.062, 0.0, 1.0);
		float wob = 0.0032 * (vnoise(vec2(p.y * 95.0, seed * 7.0 + step(0.0, local.x) * 3.0)) - 0.5) + 0.0045 * fall;
		float w = mix(0.0022, 0.0013, fall);
		float track = 0.0;
		for (int k = 0; k < 2; k++) {
			float x0 = face_a.x + (k == 0 ? -0.0065 : 0.0050);
			track = max(track, (1.0 - smoothstep(w * 0.5, w + px, abs(p.x - x0 - wob * (k == 0 ? 1.0 : 1.6)))) * (k == 0 ? 1.0 : 0.6));
		}
		track *= step(p.y, -0.0105) * (1.0 - smoothstep(0.55 + 0.45 * alive.y, 0.75 + 0.45 * alive.y, fall)) * smoothstep(0.15, 0.5, alive.y) * face;
		rough = mix(rough, 0.09, track);
		spec = mix(spec, 0.62, track);
		h += 0.05 * track;
		c *= 1.0 - 0.07 * track;
		rough = mix(rough, 0.30, rim * alive.y * 0.6);
	}
	if (alive.z > 0.01 && px < 0.003) {
		float area = smoothstep(0.018, 0.035, p.y) + exp(-pow(p.x / 0.02, 2.0) - pow((p.y - face_a.y - 0.012) / 0.007, 2.0)) + smoothstep(0.05, 0.062, p.x) * 0.7;
		for (int k = 0; k < 2; k++) {
			vec2 q = local.xy * (230.0 + 170.0 * float(k)) + seed * 5.0;
			vec2 id = floor(q);
			vec2 o = vec2(hash12(id), hash12(id + 2.2)) * 0.6 + 0.2;
			float sz = 0.10 + 0.17 * hash12(id + 9.1);
			float d = length((fract(q) - o) * vec2(1.0, 0.8));
			float bead = (1.0 - smoothstep(sz * 0.7, sz, d)) * step(1.0 - 0.46 * alive.z, hash12(id + 5.5)) * clamp(area, 0.0, 1.0) * face;
			rough = mix(rough, 0.07, bead);
			spec = mix(spec, 0.6, bead);
			h += 0.16 * bead * sqrt(max(0.0, 1.0 - pow(d / max(sz, 0.01), 2.0)));
		}
	}
}

void creator_face(vec4 local, vec4 mask, float px, inout vec3 c, inout float rough, inout float spec, inout float h) {
	float face = clamp(mask.b, 0.0, 1.0);
	if (face < 0.01) {
		return;
	}
	float seed = face_g.a;
	vec2 p = vec2(abs(local.x), local.y);
	vec2 eye = p - vec2(face_a.x, -0.001);
	float width = max(face_a.z, 0.016);
	vec2 mp = vec2(p.x / width, (p.y - face_a.y) / width);
	float lip = smoothstep(0.12, 0.92, mask.g);
	float fine = 1.0 - smoothstep(0.0007, 0.0034, px);
	// sardas escolhidas: mais densas no nariz e nas maçãs, com tamanhos diferentes
	float fr = face_d.x;
	if (fr > 0.01 && fine > 0.0) {
		float area = exp(-pow(p.x / 0.050, 2.0) - pow((p.y + 0.026) / 0.026, 2.0)) + 0.35 * exp(-pow(p.x / 0.05, 2.0) - pow((p.y - 0.045) / 0.03, 2.0));
		float dots = 0.0;
		for (int k = 0; k < 3; k++) {
			float f = 210.0 + 135.0 * float(k);
			vec2 bent = local.xy + 0.0016 * vec2(vnoise(local.xy * 170.0 + seed * 3.0), vnoise(local.yx * 170.0 + 4.0)) - 0.0008;
			float ca = cos(0.7 + float(k) * 1.1);
			float sa = sin(0.7 + float(k) * 1.1);
			vec2 q = mat2(vec2(ca, sa), vec2(-sa, ca)) * bent * f + seed * 11.0 + float(k) * 7.7;      // grades giradas: sem fileira
			vec2 id = floor(q);
			vec2 o = vec2(hash12(id), hash12(id + 1.9)) * 0.6 + 0.2;
			float big = hash12(id + 4.4);
			float s = 0.10 + 0.26 * big * big;
			// aglomera: há trechos cheios e trechos quase limpos
			float many = fr * (0.45 + 0.9 * vnoise(local.xy * 75.0 + seed * 17.0));
			dots += step(1.02 - 0.72 * many, hash12(id + 2.7)) * (1.0 - smoothstep(s * 0.15, s, length((fract(q) - o) * vec2(1.0, 0.75 + 0.5 * hash12(id + 8.2))))) * (0.20 + 0.70 * hash12(id + 6.1));
		}
		c *= vec3(1.0) - vec3(0.22, 0.38, 0.50) * clamp(dots, 0.0, 1.0) * area * fine * (0.5 + 0.7 * fr);
	}
	// olheira funda, arroxeada
	float bag = exp(-pow(eye.x / 0.016, 2.0) - pow((eye.y + 0.0145 - eye.x * eye.x * 9.0) / 0.0065, 2.0));
	c *= vec3(1.0) - vec3(0.20, 0.29, 0.20) * bag * face_d.z * face;
	// rugas: testa, entre as sobrancelhas, pé de galinha e bigode chinês
	float wr = face_d.w;
	if (wr > 0.01) {
		float wave = 0.0016 * sin(local.x * 105.0 + seed * 9.0);
		float fh = pow(0.5 + 0.5 * sin((p.y + wave) * 760.0), 10.0) * smoothstep(0.040, 0.052, p.y) * (1.0 - smoothstep(0.072, 0.088, p.y)) * (1.0 - smoothstep(0.026, 0.046, p.x));
		float gl = exp(-pow((p.x - 0.0062) / 0.0011, 2.0)) * smoothstep(0.016, 0.024, p.y) * (1.0 - smoothstep(0.034, 0.042, p.y));
		vec2 cr = eye - vec2(0.0185, 0.0);
		float ang = atan(cr.y, cr.x);
		float cf = pow(0.5 + 0.5 * cos(ang * 9.0), 14.0) * smoothstep(0.001, 0.005, cr.x) * (1.0 - smoothstep(0.010, 0.019, cr.x));
		float na = exp(-pow((mp.x + mp.y * 0.55 - 1.10) / 0.055, 2.0)) * smoothstep(-0.15, 0.15, mp.y) * (1.0 - smoothstep(0.75, 1.05, mp.y));
		float w = clamp(fh * 0.8 + gl + cf * 0.9 + na * 1.1, 0.0, 1.0) * wr * mix(0.35, 1.0, fine);
		c *= vec3(1.0) - vec3(0.20, 0.25, 0.27) * w;
		h -= 0.075 * w;
	}
	// vermelhidão com espinhas pequenas
	float red = face_e.x;
	if (red > 0.01) {
		float area = exp(-pow((p.x - 0.036) / 0.021, 2.0) - pow((p.y + 0.040) / 0.024, 2.0)) + 0.5 * exp(-pow(p.x / 0.012, 2.0) - pow((p.y + 0.040) / 0.014, 2.0)) + 0.4 * exp(-pow(p.x / 0.03, 2.0) - pow((p.y + 0.098) / 0.014, 2.0));
		c *= vec3(1.0) + vec3(0.07, -0.17, -0.14) * area * red * (0.6 + 0.8 * vnoise(local.xy * 140.0));
		vec2 q = local.xy * 88.0 + seed * 23.0;
		vec2 id = floor(q);
		vec2 o = vec2(hash12(id), hash12(id + 7.0)) * 0.6 + 0.2;
		float sp = step(1.0 - 0.30 * red, hash12(id + 3.3)) * (1.0 - smoothstep(0.03, 0.17, length(fract(q) - o))) * area;
		c *= vec3(1.0) - vec3(0.02, 0.33, 0.30) * sp;
		h += 0.10 * sp * fine;
	}
	float oil = face_e.y;
	float tz = exp(-pow(p.x / 0.024, 2.0)) * (smoothstep(-0.055, -0.03, p.y)) + 0.35 * exp(-pow((p.x - 0.040) / 0.016, 2.0) - pow((p.y + 0.024) / 0.016, 2.0));
	rough = clamp(rough - 0.20 * oil * tz * face, 0.26, 0.85);
	// contorno: sombra embaixo das maçãs e da mandíbula, luz no alto
	float ct = face_f.y;
	if (ct > 0.01) {
		float sh = exp(-pow((p.y + 0.050 - (p.x - 0.045) * 0.62) / 0.0075, 2.0)) * smoothstep(0.026, 0.040, p.x);
		float hi = exp(-pow((p.y + 0.024 - (p.x - 0.040) * 0.45) / 0.0068, 2.0)) * smoothstep(0.026, 0.036, p.x) * (1.0 - smoothstep(0.056, 0.066, p.x)) + exp(-pow(p.x / 0.0032, 2.0)) * smoothstep(-0.034, -0.02, p.y) * (1.0 - smoothstep(0.0, 0.012, p.y));
		c *= vec3(1.0) - vec3(0.20, 0.26, 0.28) * sh * ct;
		c *= 1.0 + 0.20 * hi * ct;
		rough -= 0.13 * hi * ct;
	}
	// blush
	vec3 bl = pow(max(face_b.rgb, vec3(0.0)), vec3(2.2));
	float bk = exp(-pow((p.x - 0.042) / 0.0165, 2.0) - pow((p.y + 0.031 - (p.x - 0.042) * 0.4) / 0.0125, 2.0));
	c = mix(c, c * mix(vec3(1.0), bl * 1.9 + 0.12, 0.85), bk * face_b.a * 0.72);
	// sombra: do cílio até perto da sobrancelha, mais forte no canto de fora
	vec3 sc = pow(max(face_c.rgb, vec3(0.0)), vec3(2.2));
	float up = smoothstep(0.002, 0.007, eye.y + 0.012 * pow(abs(eye.x) / 0.02, 2.0));
	float sk = up * (1.0 - smoothstep(0.011, 0.021, eye.y - 0.10 * max(eye.x, 0.0))) * (1.0 - smoothstep(0.016, 0.026, abs(eye.x - 0.002)));
	c = mix(c, mix(sc, c * sc * 2.4, 0.35), sk * face_c.a * (0.62 + 0.38 * smoothstep(-0.01, 0.014, eye.x)) * 0.86);
	rough = mix(rough, 0.44, sk * face_c.a * 0.4);
	// delineado colado na linha dos cílios; o gatinho passa do canto
	float ln = face_f.x;
	if (ln > 0.01) {
		float arc = 0.0068 - 0.0072 * pow(eye.x / 0.0162, 2.0) + 0.010 * max(eye.x, 0.0) * 0.4;
		float th = mix(0.0009, 0.0024, clamp(ln, 0.0, 1.0));
		float line = (1.0 - smoothstep(th * 0.6, th * 1.25 + px, abs(eye.y - arc - th * 0.5))) * smoothstep(-0.0165, -0.011, eye.x) * (1.0 - smoothstep(0.0145, 0.0165, eye.x));
		float wing = (1.0 - smoothstep(0.0007, 0.0019 + px, sd_seg(eye, vec2(0.0140, 0.0016), vec2(0.0140 + 0.0085 * ln, 0.0016 + 0.0056 * ln)))) * step(0.55, ln);
		c = mix(c, vec3(0.010, 0.008, 0.010), clamp(line + wing, 0.0, 1.0) * 0.90);
	}
	rough = mix(rough, 0.24, lip * face_f.z);
	spec = mix(spec, 0.56, lip * face_f.z);
	// cicatriz: um lado só, tecido liso e mais claro
	int scar = int(face_f.w + 0.5);
	if (scar > 0) {
		vec2 q = local.xy;
		vec2 a;
		vec2 b;
		if (scar == 1) { a = vec2(face_a.x + 0.006, 0.034); b = vec2(face_a.x + 0.011, 0.014); }
		else if (scar == 2) { a = vec2(0.030, -0.028); b = vec2(0.052, -0.052); }
		else if (scar == 3) { a = vec2(-0.004, face_a.y - 0.024); b = vec2(0.008, face_a.y - 0.034); }
		else if (scar == 4) { a = vec2(0.008, face_a.y + 0.016); b = vec2(0.0105, face_a.y - 0.006); }
		else if (scar == 5) { a = vec2(-0.030, 0.066); b = vec2(-0.012, 0.050); }
		else { a = vec2(-0.008, -0.016); b = vec2(0.009, -0.021); }
		float jag = 0.0011 * (vnoise(q * 420.0) - 0.5);
		float dd = sd_seg(q, a, b) + jag;
		float k = 1.0 - smoothstep(0.0007, 0.0019 + px, dd);
		c = mix(c, c * vec3(1.26, 1.13, 1.12) + vec3(0.02, 0.004, 0.004), k * 0.85);
		c *= 1.0 - 0.20 * (1.0 - smoothstep(0.0, 0.0011, abs(dd - 0.0020)));
		rough = mix(rough, 0.42, k);
		h += 0.05 * k;
	}
}

// Couro cabeludo: CUSTOM0.r negativo guarda a distância até a linha do cabelo (0,5 = na linha, 1 = 2 cm para
// dentro). A borda se desfaz em pontos de raiz; por dentro a pele fica na sombra dos fios.
void scalp_skin(float along, vec2 suv, float px, vec3 paint, inout vec3 c, inout float rough, inout float spec) {
	float d = (along - 0.5) * 0.04;
	float ragged = (vnoise(suv * 150.0) - 0.5) * 0.007 + (vnoise(suv * 620.0) - 0.5) * 0.005;
	float k = smoothstep(-0.003, 0.007, d + ragged);
	float near = clamp(1.0 - px * 900.0, 0.0, 1.0);
	vec2 q = suv * 900.0;
	vec2 id = floor(q);
	vec2 o = vec2(hash12(id), hash12(id + 3.3)) * 0.6 + 0.2;
	float dots = (1.0 - smoothstep(0.10, 0.34, length(fract(q) - o))) * near;
	// cabelo descolorido em pele escura: a raiz é mais clara que a pele, então o ponto não escurece
	float pale = smoothstep(0.02, 0.14, dot(paint - c, vec3(0.2126, 0.7152, 0.0722)));
	c = mix(c, paint, k * mix(0.86, 0.92, pale));
	c *= 1.0 - k * mix(0.30, 0.16 + 0.58 * dots, near) * (1.0 - 0.78 * pale);
	rough = mix(rough, 0.72, k);
	spec = mix(spec, 0.10, k);
}

// Coordenadas em metros, na malha de repouso em torno do ponto entre
// os olhos. As marcas acompanham a expressão e o movimento da mandíbula.
// Para o corpo MakeHuman, face_a guarda distância do olho, altura e meia
// largura da boca e idade, face_g guarda cor do cabelo e semente individual.
void skin_zones(vec4 local, vec4 mask, float px, inout vec3 c, inout float rough, inout float spec, inout float h) {
	vec2 p = vec2(abs(local.x), local.y);
	float face = clamp(mask.b, 0.0, 1.0);
	float age = face_a.w;
	float seed = face_g.a;
	vec2 eye = p - vec2(face_a.x, -0.002);
	float lid = clamp(mask.a, 0.0, 1.0);
	float socket = (1.0 - smoothstep(0.008, 0.025, length(eye * vec2(0.78, 1.1)))) * face;
	float bag = (1.0 - smoothstep(0.002, 0.009, abs(eye.y + 0.011 - eye.x * eye.x * 13.0))) * socket;
	float blush = (1.0 - smoothstep(0.008, 0.033, length(p - vec2(face_a.x + 0.01, -0.029)))) * face;
	float nose = (1.0 - smoothstep(0.003, 0.016, p.x)) * smoothstep(-0.056, -0.038, p.y) * (1.0 - smoothstep(0.017, 0.038, p.y)) * face;
	float brow = clamp(local.w, 0.0, 1.0);
	float lip = smoothstep(0.12, 0.92, mask.g);
	float lower_lip = 1.0 - smoothstep(face_a.y - 0.004, face_a.y + 0.003, p.y);
	// Distribuição de sangue e oleosidade, com sombra suave na órbita.
	c *= vec3(1.0) - vec3(0.14, 0.2, 0.18) * socket - vec3(0.09, 0.12, 0.08) * bag * (0.45 + age);
	c *= 1.0 - 0.29 * lid - 0.08 * brow;
	// Sombra de contato da asa do nariz e do queixo. Usa a largura
	// real da boca para não deslocar os contornos com genes diferentes.
	float width = max(face_a.z, 0.016);
	vec2 mp = vec2(p.x/width,(p.y-face_a.y)/width);
	float chin = 1.0 - smoothstep(0.0, 0.52, length(vec2(mp.x * 0.46,mp.y + 0.68)));
	float corner = 1.0 - smoothstep(0.08, 0.41, length(mp - vec2(0.95,0.02)));
	float crease = abs(mp.x + mp.y*0.55 - 0.98);
	float fold = (1.0 - smoothstep(0.015,0.235,crease)) * smoothstep(0.02,0.39,mp.y) * (1.0-smoothstep(0.69,1.17,mp.y));
	float wing = 1.0 - smoothstep(0.0,0.39,length((mp - vec2(0.41,0.87))*vec2(0.78,1.3)));
	c *= 1.0 - face * (0.25*chin + 0.21*corner + fold*(0.041 + 0.137*age) + 0.135*wing);
	c *= vec3(1.0) + vec3(0.069, -0.087, -0.062) * (blush * (0.68 + 0.62 * seed) + nose * 0.48);
	c *= 1.0 - 0.14 * lip * (1.0 - lower_lip);
	// Oleosidade por região: nariz e meio da testa brilham, bochecha e lateral são foscas, e a pálpebra e a
	// linha d'água junto do olho são úmidas. Manchas largas quebram o reflexo contínuo de plástico.
	float forehead = smoothstep(0.022, 0.045, p.y) * (1.0 - smoothstep(0.018, 0.046, p.x)) * face;
	float flank = smoothstep(0.040, 0.066, p.x) * face;
	float patchy = vnoise(local.xy * 95.0 + seed * 21.0) * 0.6 + vnoise(local.xy * 260.0 + seed * 5.0) * 0.4 - 0.5;
	rough = clamp(rough + 0.07 * blush + 0.045 * age - 0.13 * nose - 0.055 * forehead + 0.09 * flank + 0.13 * patchy * face, 0.36, 0.84);
	spec *= 1.0 - 0.35 * flank - 0.18 * blush;
	float waterline = lid * (1.0 - smoothstep(0.0095, 0.0135, length(eye * vec2(0.72, 1.25))));
	rough = mix(rough, 0.30, 0.65 * waterline);
	c *= vec3(1.0) + vec3(0.05, -0.10, -0.08) * waterline;
	float crack = vnoise(vec2(local.x * 1150.0 + 1.5 * vnoise(local.xy * 300.0), local.y * 130.0));
	float lip_near = 1.0 - smoothstep(0.0005, 0.0020, px);
	c *= 1.0 - 0.32 * lip * (1.0 - smoothstep(0.12, 0.50, crack)) * lip_near;
	// sangue desigual, sombra onde os lábios se encostam e volume claro no meio do de baixo
	c *= vec3(1.0) + vec3(0.03, -0.09, -0.07) * lip * (vnoise(local.xy * vec2(210.0, 330.0)) - 0.4);
	float seam = exp(-pow((mp.y - 0.02) / 0.075, 2.0)) * lip;
	c *= 1.0 - 0.38 * seam;
	c *= 1.0 + 0.13 * lip * exp(-pow(mp.x / 0.42, 2.0) - pow((mp.y + 0.20) / 0.11, 2.0));
	h += 0.030 * lip * (crack - 0.5) * (1.0 - smoothstep(0.0004, 0.0016, px));
	rough = mix(rough, 0.55 - 0.09 * lower_lip + 0.14 * (1.0 - crack), lip);
	spec = mix(spec, 0.34, lip);
	// no canto da boca a carne se encosta: sem brilho, senão a luz de trás acende um risco branco
	rough = mix(rough, 0.86, corner);
	spec *= 1.0 - 0.85 * corner;
	// Pinta e sardas variam por pessoa. Some antes de ficar subpixel.
	float fine = 1.0 - smoothstep(0.0007, 0.0032, px);
	if (face * fine > 0.001) {
		vec2 cell = local.xy * 195.0 + seed * 14.0;
		vec2 tile = floor(cell);
		vec2 center = vec2(hash12(tile), hash12(tile + 1.33)) * 0.66 + 0.17;
		float grain = hash12(tile + 5.7);
		float spot = (1.0 - smoothstep(0.02, 0.07 + 0.12 * grain * grain, length(fract(cell) - center))) * (0.15 + 0.6 * hash12(tile + 3.1));
		float freckles = step(0.80, hash12(tile + seed)) * spot * fine * (blush + 0.45 * nose);
		c *= vec3(1.0) - vec3(0.32, 0.45, 0.52) * freckles * smoothstep(0.22, 0.69, seed);
		// Pequenas rugas de expressão laterais nos rostos maduros.
		float outer = smoothstep(0.01, 0.017, eye.x) * (1.0 - smoothstep(0.018, 0.033, eye.x));
		float crease = abs(eye.y + (0.34 + seed * 0.1) * eye.x - 0.003);
		float line = (1.0 - smoothstep(0.00025, 0.001, crease)) * outer * age * fine;
		c *= 1.0 - line * 0.23;
		h -= line * 0.029;
	}
	// Poro: furinho irregular no nariz, na bochecha e na testa, mais aberto perto do nariz. Só de perto.
	vec2 wrap = vec2(atan(local.x, max(local.z + 0.085, 0.004)) * 0.088, local.y);      // desenrola o rosto: de lado o poro não estica
	float pore_near = (1.0 - smoothstep(0.00028, 0.0010, px)) * face * (1.0 - lip) * (1.0 - lid);
	if (pore_near > 0.001) {
		float open = clamp(0.35 + 0.65 * nose + 0.55 * (1.0 - smoothstep(0.010, 0.040, length(p - vec2(0.022, -0.030)))) + 0.2 * forehead, 0.0, 1.0);
		vec2 q = (wrap + 0.0007 * vec2(vnoise(wrap * 420.0), vnoise(wrap.yx * 420.0 + 9.0))) * 820.0;
		vec2 id = floor(q);
		vec2 o = vec2(hash12(id + 0.7), hash12(id + 6.3)) * 0.6 + 0.2;
		float pore = (1.0 - smoothstep(0.05, 0.20 + 0.22 * hash12(id + 2.9), length(fract(q) - o))) * (0.3 + 0.7 * hash12(id + 4.6));
		float skinny = vnoise(wrap * 1500.0) * 0.5 + vnoise(wrap * 640.0) * 0.5 - 0.5;
		c *= vec3(1.0) - vec3(0.13, 0.17, 0.18) * pore * open * pore_near;
		c *= 1.0 + 0.09 * skinny * pore_near;
		h -= (0.040 * pore * open - 0.030 * skinny) * pore_near;
		rough = clamp(rough + (0.10 * pore * open - 0.12 * skinny) * pore_near, 0.3, 0.9);
	}
	float beard = clamp(mask.r, 0.0, 1.0);
	if (beard > 0.001) {
		// A pele por baixo da barba: sombra azulada e a saída de cada fio. As mechas de verdade são malha
		// (avatar_groom.gd); pintar fio comprido aqui vira borrão.
		float patchy = vnoise(local.xy * 210.0 + seed * 9.0);
		vec3 color = pow(face_g.rgb * 0.92, vec3(2.2)) + vec3(0.009, 0.006, 0.004);
		float cover = smoothstep(0.05, 0.95, beard + (patchy - 0.5) * 0.35);
		c = mix(c, mix(c * vec3(0.72, 0.70, 0.72), color, 0.42), mix(0.30, 0.62, smoothstep(0.55, 0.95, beard)) * cover);
		float near = 1.0 - smoothstep(0.00030, 0.0012, px);
		if (near > 0.0) {
			vec2 q = wrap * vec2(1250.0, 1000.0);
			vec2 id = floor(q);
			vec2 o = vec2(hash12(id), hash12(id + 2.7)) * 0.56 + 0.22;
			vec2 e = fract(q) - o;
			e.x += e.y * (hash12(id + 5.1) - 0.5) * 0.8;
			float hair = 1.0 - smoothstep(0.10, 0.26, length(e * vec2(1.0, 0.52)));
			hair *= step(hash12(id + 9.4), cover * 1.05) * near;
			c = mix(c, color * 0.7, 0.72 * hair);
			h += 0.03 * hair;
		}
		rough = mix(rough, 0.76, beard);
		spec = mix(spec, 0.23, beard);
	}
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
#ifdef PANO
	vec2 puv = puv_molde();
#else
	vec2 puv = puv0;
#endif
	// cor do vértice vem em sRGB (paletas do JSON): converte para linear
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float fw = length(fwidth(puv));
	float fade = clamp(1.0 - fw * 140.0, 0.0, 1.0);
	vec2 pdx = dFdx(puv);
	vec2 pdy = dFdy(puv);
	vec3 vdx = dFdx(VERTEX);
	vec3 vdy = dFdy(VERTEX);
	int m = mid == 10 ? 0 : mid;
	float hpx = length(fwidth(lt.xyz));
	float face_px = length(fwidth(lb.xyz));
	float edge = 1.0;
	bool shell = (lay & 512) != 0;
	if (shell) {
		// peça de roupa: cortada na borda (gola, cava, manga, barra) pela distância em CUSTOM0.a
		if (lt.a < 0.0) {
			discard;
		}
		edge = lt.a;
		c = pattern(lay & 31, puv, max(0.1, lb.r), c, pow(max(lt.rgb, vec3(0.0)), vec3(2.2)), fw, bh());
	}
	if ((lay & 8192) != 0 && edge < 0.022 * bh()) {
		// Cinto de couro justo no cós. A calça não pode atravessar o cinto ao dobrar o quadril.
		m = 3;
		c = vec3(0.038, 0.021, 0.013);
		float stitch = abs(abs(edge / bh() - 0.011) - 0.008);
		c *= 1.0 + 0.55 * (1.0 - smoothstep(0.0004, 0.001, stitch)) * fd(850.0, fw);
	}
#ifndef PANO
	if (mid == 16) {
		// calçado: sola (e salto) até a altura de repouso em CUSTOM1.a, cabedal acima; costura na emenda
		float yr = -puv.y;
		float aa = max(fwidth(yr), 1e-4);
		// Tiras em coordenadas de repouso, da linha do tornozelo até os dedos.
		// O recorte acompanha a passada mesmo com poucos triângulos no cabedal.
		if (lt.b > 0.5 && yr > lb.a) {
			float band = 0.14 - abs(lt.g - 0.87);
			if (lt.b > 1.5) {
				band = max(band, 0.10 - abs(lt.g - 0.49 - yr));
				band = max(band, -0.10 - lt.g);
			}
			if (band < 0.0) {
				discard;
			}
		}
		float so = 1.0 - smoothstep(lb.a - aa, lb.a + aa, yr);
		m = so > 0.5 ? 11 : int(lt.r + 0.5);
		c = mix(c, pow(max(lb.rgb, vec3(0.0)), vec3(2.2)), so);
		c *= 1.0 - 0.35 * exp(-pow((yr - lb.a - 0.0025) / 0.0009, 2.0)) * fd(900.0, fw);
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.004, yr + 0.002)) * so;
	}
#endif
#ifndef PANO
	if ((lay & 1024) != 0) {
		// cabelo: a borda (raiz, pontas) se desfaz em mechas e fios
		float fn;
		if (mid == 15) {
			fn = 0.6 * mix(0.5, vnoise(puv * 60.0), fd(380.0, fw))
				+ 0.4 * mix(0.5, vnoise(puv * 190.0), fd(1200.0, fw));
		} else {
			fn = 0.45 * mix(0.5, vnoise(vec2(puv.x * 55.0, 1.3)), fd(350.0, fw))
				+ 0.33 * mix(0.5, vnoise(vec2(puv.x * 210.0, 4.2)), fd(1320.0, fw))
				+ 0.22 * mix(0.5, vnoise(vec2(puv.x * 1100.0, 7.7)), fd(6900.0, fw));
		}
		// A borda pertence à mecha, não ao pixel da tela. Não rasteja durante a animação.
		if (lt.a < -lb.r * clamp(fn * 1.25 - 0.1, 0.0, 1.0)) {
			discard;
		}
	}
#endif
	// derivadas fora do if (o material é por triângulo e o if não é uniforme no quadradinho 2x2)
	float fwt = max(fwidth(lt.a), 1e-5);
	float fwb = max(fwidth(lb.a), 1e-5);
#ifndef PANO
	if (mid == 8) {
		// corpo com roupa: pele, depois a peça de baixo e a de cima (ou o contrário se está
		// para dentro), cada uma cortada na sua borda por pixel
		bool tuck = (lay & 256) != 0;
		vec4 under = tuck ? lt : lb;
		vec4 over = tuck ? lb : lt;
		int mu = tuck ? (lay & 15) : ((lay >> 4) & 15);
		int mo = tuck ? ((lay >> 4) & 15) : (lay & 15);
		float wu = clamp(under.a / (tuck ? fwt : fwb) + 0.5, 0.0, 1.0);
		float wo = clamp(over.a / (tuck ? fwb : fwt) + 0.5, 0.0, 1.0);
		m = 0;
		c = mix(c, pow(max(under.rgb, vec3(0.0)), vec3(2.2)), wu);
		if (wu > 0.5) {
			m = mu;
			edge = under.a;
		}
		c = mix(c, pow(max(over.rgb, vec3(0.0)), vec3(2.2)), wo);
		if (wo > 0.5) {
			m = mo;
			edge = over.a;
		}
	}
#endif
	float rough;
	float spec;
	float h;
	float rim;
	vec2 dn;
	vec2 base_uv = puv;
#ifndef WEAR
	if (m == 5) {
		// A íris fica atrás da córnea: ao olhar de lado ela anda um pouco (paralaxe).
		base_uv += clamp((NORMAL.xy - VIEW.xy) * 0.075, vec2(-0.05), vec2(0.05)) * (1.0 - smoothstep(0.0, 0.52, length(puv)));
	}
#endif
	vec4 pr_rel = vec4(0.5);
	vec4 pr_mus = vec4(0.5);
	vec4 pr_fina = vec4(0.5);
	vec4 pr_k = vec4(0.0);
	surf(m, base_uv, fw, pdx, pdy, c, rough, spec, h, rim, dn);
	CLEARCOAT = 0.0;          // só a córnea tem verniz; sem zerar aqui a pele ganha um ponto branco de brilho
#ifndef WEAR
	if ((lay & 4096) != 0 && m == 0 && skin_layer >= 0.0) {
		vec2 suv = puv / 1.9;
		vec4 sd = texture(skin_detail, vec3(suv.x, 1.0 - suv.y, skin_layer));
		vec3 ratio = pow(max(sd.rgb * 2.0, vec3(0.0)), vec3(2.2));
		// As camadas de pele têm exposição diferente. Limite o ganho
		// nos destaques para reter pigmento nas testas e nas bochechas.
		vec3 tone = mix(vec3(1.0), clamp(ratio,vec3(0.26),vec3(1.58)), skin_detail_k * (1.0 - smoothstep(0.02, 0.05, fw)));
		c *= tone * vec3(0.946,0.921,0.9);
		// pele clara de quem vive no sol: menos porcelana, mais sangue por baixo
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c *= mix(vec3(1.0), vec3(0.84, 0.705, 0.615), smoothstep(0.20, 0.60, lum));
		h += (sd.a - 0.5) * 0.16 * fade;
		rough += (0.5 - sd.a) * 0.15 * fade;
		if (pele_corpo.x > 0.5) {
			vec2 tuv = vec2(suv.x, 1.0 - suv.y);
			float hw = smoothstep(0.0, 0.4, lt.b);
			vec4 zona = texture(pele_zonas, tuv);
			pr_rel = texture(pele_relevo, tuv);
			pr_mus = texture(pele_musculos, tuv);
			pr_fina = mix(texture(pele_fina, suv * 45.0), texture(pele_fina, suv * 23.0), hw);
			pr_k = vec4(1.0, pele_corpo.y * 0.62 * (1.0 - hw), mix(0.59, 1.32, zona.b) * (1.0 - smoothstep(0.0015, 0.006, fw)), hw);
			float claro = smoothstep(0.05, 0.42, dot(c, vec3(0.3, 0.59, 0.11)));
			float sangue = (zona.r - 0.5) * 2.0;
			c *= mix(vec3(1.0), sangue > 0.0 ? vec3(1.06, 0.66, 0.63) : vec3(0.96, 1.08, 1.10), abs(sangue) * mix(0.36, 0.20, hw));
			c *= mix(vec3(1.0), zona.g > 0.5 ? vec3(0.66, 0.54, 0.47) : vec3(1.30, 1.32, 1.34), abs(zona.g - 0.5) * 2.0 * mix(0.40, 0.55, hw));
			float ma = vnoise(suv * 38.0) * 0.6 + vnoise(suv * 111.0) * 0.4;
			c *= mix(vec3(0.95, 0.90, 0.88), vec3(1.05, 1.06, 1.07), ma);
			c *= 1.0 + (pr_fina.b - 0.5) * 0.30 * pr_k.z;
			float veia = pr_mus.b * pele_corpo.z * (1.0 - hw);
			c *= mix(vec3(1.0), mix(vec3(0.84, 0.93, 0.97), vec3(0.87, 0.90, 0.92), claro), 0.62 * veia);
			h += 0.075 * veia * fade;
			// dobra guarda sombra quente, saliência clareia
			float curva = clamp((pr_rel.a - 0.5) * 2.2 + (pr_mus.a - 0.5) * 1.3 * pr_k.y, -1.0, 1.0);
			c *= mix(vec3(1.0), vec3(0.62, 0.44, 0.38), max(-curva, 0.0) * mix(0.70, 0.40, hw));
			c *= 1.0 + 0.14 * max(curva, 0.0);
			c *= mix(vec3(0.72, 0.55, 0.50), vec3(1.0), mix(smoothstep(0.15, 0.85, pr_rel.b), 1.0, 0.5 * hw));
			rough = mix(rough, mix(0.62, 0.42, zona.a) + (pr_fina.a - 0.5) * 0.24, 0.7);
		}
		skin_body(suv, fw / 1.9, c);
		tan_skin(lb.xyz, c, rough);
		tattoo(face_h, suv, fw, c);
		tattoo(face_i, suv, fw, c);
		tattoo(face_j, suv, fw, c);
		tattoo(face_k, suv, fw, c);
		if (lt.r < -0.001) {
			dn *= 1.0 - 0.75 * smoothstep(0.45, 0.6, -lt.r);
			scalp_skin(-lt.r, suv, fw / 1.9, pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)), c, rough, spec);
		}
		if (lt.b + max(lt.r, 0.0) > 0.001 && face_px < 0.02) {
			skin_zones(lb, lt, face_px, c, rough, spec, h);
			creator_face(lb, lt, face_px, c, rough, spec, h);
			alive_face(lb, lt, face_px, c, rough, spec, h);
			if (lt.r > 0.001) {
				vec4 hair = dtx(tex_cabelo, puv, vec2(0.02, 0.035), pdx, pdy);
				apply_tx(hair, 0.32 * lt.r, 0.39 * lt.r, 0.17 * lt.r, c, dn);
			}
		}
	}
#endif
	if ((lay & 2048) != 0 && m == 7) {
		// CUSTOM1.g = acabamento; b = x em repouso e a = direção frontal.
		// Sarja fosca da calça e popeline da camisa reagem diferente sob a luz.
		float woven = smoothstep(0.5, 1.0, lb.g);
		float poplin = smoothstep(1.5, 2.0, lb.g);
		rough = mix(rough, 0.89, woven);
		// Vinco frontal da calça. O eixo da perna está em CUSTOM1.b em repouso.
		float crease = (1.0 - smoothstep(0.001, 0.009, abs(lb.b))) * smoothstep(0.6, 0.95, lb.a);
		crease *= (woven - poplin) * fd(270.0, fw);
		h += 0.22 * crease;
		rough -= 0.09 * crease;
		rough = mix(rough, 0.73, poplin);
		spec = mix(spec, 0.34, poplin);
		if (poplin > 0.0) {
			float placket_x = abs(lb.b);
			float placket_aa = max(fw, 0.0007);
			float supported = smoothstep(0.35, 0.75, lb.a) * smoothstep(0.008, 0.025, edge);
			float strip = (1.0 - smoothstep(0.008 - placket_aa, 0.008 + placket_aa, placket_x)) * supported;
			float stitch = (1.0 - smoothstep(0.0009, 0.0024, abs(placket_x - 0.008))) * supported * fd(1250.0, fw);
			c *= 1.0 + 0.026 * strip - 0.12 * stitch;
			h += 0.15 * strip;
		}
	}
	// A trama ainda existe no mip, mas o relevo subpixel deve desaparecer à distância.
	dn *= 1.0 - smoothstep(0.0015, 0.014, fw);
#ifndef WEAR
	if (mid == 10) {
		face_paint(lt.xyz, hpx, c, rough, spec, h);
	}
#endif
#ifndef WEAR
	if (m == 5) {
		// Reflexo da janela na superfície da córnea. A posição depende
		// da curvatura e da visão, enquanto a íris acompanha o olhar.
		vec2 reflection = reflect(-VIEW, NORMAL).xy;
		vec2 light = abs(reflection - vec2(-0.32, 0.26));
		float filter_width = clamp(fw * 0.8, 0.028, 0.25);
		float window = 1.0 - smoothstep(-filter_width,filter_width,max(light.x-0.127,light.y-0.094));
		float secondary = 1.0 - smoothstep(0.055-filter_width,0.055+filter_width,length(reflection-vec2(0.46,0.13)));
		float sheen = 1.0 - smoothstep(0.0,0.42,length(light));
		// o brilho desenhado fica fraco: quem acende o olho é a luz da cena na córnea lisa
		EMISSION = vec3(0.82,0.925,1.0)*(window*0.34 + secondary*0.10 + sheen*0.02)
			*(1.0 - smoothstep(0.13,0.45,fw));
		CLEARCOAT = 1.0;
		CLEARCOAT_ROUGHNESS = 0.035;
		// lacrimejando, a parte branca avermelha e o olho brilha mais
		c = mix(c, c * vec3(1.12, 0.74, 0.70), 0.6 * alive.y * smoothstep(0.45, 0.8, length(puv)));
		rough = mix(rough, 0.06, 0.6 * alive.y);
	}
#endif
#ifdef ROSTO_FINO
	if (m == 18) {
		// Dentes, gengiva e língua. UV2 = (fundura, 0 em cima / 1 embaixo / 2 língua); COLOR = altura na coroa,
		// gengiva, sorteio do dente e posição de um lado ao outro do dente.
		float expose = clamp(expr_c.w + 0.39 * max(expr_c.x, expr_c.y), 0.0, 1.0);
		bool lingua = puv.y > 1.5;
		bool gengiva = !lingua && COLOR.g > 0.5;
		float enamel = 1.0;
		if (lingua) {
			c = vec3(0.42, 0.105, 0.096) * (0.77 + 0.40 * vnoise(lb.xy * 1500.0));
			rough = 0.36;
		} else if (gengiva) {
			c = mix(vec3(0.38, 0.093, 0.080), vec3(0.54, 0.194, 0.154), smoothstep(0.14, 0.86, abs(2.0 * COLOR.r - 1.0)));
			rough = 0.39;
		} else {
			float side = 2.0 * COLOR.a - 1.0;
			float contact = smoothstep(0.68, 0.99, abs(side));
			c = mix(vec3(0.58, 0.525, 0.455), vec3(0.435, 0.33, 0.225), smoothstep(0.30, 0.86, COLOR.r));
			c = mix(c, vec3(0.47, 0.47, 0.455), (1.0 - smoothstep(0.01, 0.18, COLOR.r)) * 0.66);
			c *= (0.93 + 0.12 * COLOR.b) * (1.0 - 0.34 * contact);
			rough = 0.34 + 0.064 * contact;
			enamel = (1.0 - 0.7 * contact) * (1.0 - 0.42 * smoothstep(0.28, 0.73, COLOR.r));
		}
		// o lábio faz sombra: a borda da coroa recebe a luz, o fundo da boca quase nada
		float deep = smoothstep(0.06, 0.59, puv.x);
		float light_in = (1.0 - 0.95 * deep) * mix(0.21, 0.80, smoothstep(0.06, 0.68, expose));
		light_in *= mix(0.16, 1.0, smoothstep(0.0, 0.22, expose));
		if (!lingua && !gengiva && puv.y < 0.5) {
			light_in += (0.16 + 0.25 * min(expr_c.x, expr_c.y)) * smoothstep(0.06, 0.30, expose) * (1.0 - smoothstep(0.06, 0.68, COLOR.r)) * (1.0 - deep);
		}
		if (puv.y > 0.5 && !lingua) {
			light_in *= 0.75;
		}
		c *= light_in;
		spec = 0.34 * light_in * enamel;
		h = 0.0;
		rim = 0.0;
		dn = vec2(0.0);
	}
#endif
	if (m == 6) {
		METALLIC = 0.8;
	}
#ifndef PANO
	if (m == 17) {
		// Cartão do crachá. Face e cabelo repetem a paleta do personagem.
		vec3 ink = vec3(0.025, 0.043, 0.064);
		vec3 paper = vec3(0.86, 0.89, 0.93);
		float aa = clamp(fw * 0.45, 0.002, 0.1);
		float x = abs(puv.x - 0.5);
		float y = puv.y;
		vec3 print_color = mix(c, paper, smoothstep(0.25 - aa, 0.25 + aa, y));
		vec2 photo = vec2((puv.x - 0.5) * 0.69, y - 0.31);
		float frame = 1.0 - smoothstep(0.19 - aa, 0.19 + aa, length(photo));
		vec3 portrait = vec3(0.59, 0.68, 0.76);
		vec3 skin = pow(max(lt.rgb, vec3(0.0)), vec3(2.2));
		vec3 hair = pow(max(lb.rgb, vec3(0.0)), vec3(2.2));
		float head = length(photo * vec2(1.24, 1.0));
		portrait = mix(portrait, mix(hair, skin, smoothstep(-0.07 - aa, -0.07 + aa, photo.y)), 1.0 - smoothstep(0.12 - aa, 0.12 + aa, head));
		portrait = mix(portrait, ink, 1.0 - smoothstep(0.16 - aa, 0.16 + aa, length(photo - vec2(0.0, 0.26))));
		print_color = mix(print_color, portrait, frame);
		float line = (1.0 - smoothstep(0.28 - aa, 0.28 + aa, x)) * (1.0 - smoothstep(0.022 - aa, 0.022 + aa, abs(y - 0.61)));
		line += (1.0 - smoothstep(0.19 - aa, 0.19 + aa, x)) * (1.0 - smoothstep(0.012 - aa, 0.012 + aa, abs(y - 0.69)));
		float bars = step(0.48, hash12(vec2(floor(puv.x * 32.0), lt.a)));
		float code = mix(bars, 0.5, smoothstep(0.02, 0.055, fw));
		code *= step(x, 0.36) * (1.0 - smoothstep(0.055 - aa, 0.055 + aa, abs(y - 0.86)));
		c = mix(print_color, ink, clamp(line + code, 0.0, 1.0));
		rough = 0.38;
		spec = 0.42;
	}
#endif
	if ((m == 1 || m == 2 || m == 7 || m == 13) && fw < 0.012) {
		// dobras longas do caimento: poucas, tortas, mais fundas longe da costura
		vec2 dq = vec2(puv.x * 15.0 + 2.2 * vnoise(puv * 6.0 + 2.0), puv.y * 4.0 + 1.0 * vnoise(puv * 4.0));
		float d1 = 1.0 - abs(vnoise(dq) * 2.0 - 1.0);
		vec2 dq2 = vec2(puv.x * 8.0 - puv.y * 13.0, puv.x * 6.0 + puv.y * 4.0) + 1.6 * vnoise(puv * 7.0 + 8.0);
		float d2 = 1.0 - abs(vnoise(dq2) * 2.0 - 1.0);
		float drape = (d1 * d1 * 0.6 + d2 * d2 * d2 * 0.6) * smoothstep(0.004, 0.05, edge) * (m == 2 ? 0.7 : 1.0) * (1.0 - smoothstep(0.006, 0.012, fw));
#ifdef PANO
		// vinco redondo: a crista em ponta riscava o pano como um corte
		float v1 = vnoise(dq) * 2.0 - 1.0;
		float v2 = vnoise(dq2) * 2.0 - 1.0;
		d1 = 1.0 - sqrt(v1 * v1 + 0.06);
		d2 = 1.0 - sqrt(v2 * v2 + 0.06);
		drape = (d1 * d1 * 0.6 + d2 * d2 * d2 * 0.6) * smoothstep(0.004, 0.05, edge) * (m == 2 ? 0.7 : 1.0) * (1.0 - smoothstep(0.006, 0.012, fw));
		// a dobra grande vem do molde e da física; aqui fica só o amassado leve do uso
		h += drape * 0.8;
		c *= 0.985 + 0.025 * drape;
#else
		h += drape * 2.6;
		c *= 0.94 + 0.10 * drape;
#endif
	}
	if ((mid == 8 || shell) && (m == 1 || m == 2 || m == 7 || m == 13 || m == 14)) {
		// barra: dobra do tecido um pouco mais escura e levantada, com a linha da costura
		float hem = 1.0 - smoothstep(0.008, 0.0125, edge);
		// a borda tem espessura: o tecido vira para dentro e a aresta fica na sombra
		float lip_e = 1.0 - smoothstep(0.0004, 0.0026, edge);
		c *= 1.0 - 0.42 * lip_e * fd(420.0, fw);
		h -= 0.55 * lip_e * fd(420.0, fw);
		float stitch = (1.0 - smoothstep(0.0006, 0.0014, abs(edge - 0.0115))) * fd(900.0, fw);
		c *= 1.0 - 0.1 * hem - 0.22 * stitch;
		h += hem * 0.6 - stitch * 0.5;
	}
#ifdef PANO
	detalhe(edge, length(fwidth(molde.xyz)), c, rough, h);
#endif
#ifdef WEAR
	if (!FRONT_FACING) {
		// avesso da peça: virado para quem olha (o Godot já inverte a normal em material de dupla face)
		NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
		c *= 0.5;
		rough = 0.95;
	}
#endif
	if (rim > 0.0) {
		RIM = rim;
		RIM_TINT = 0.8;
	}
	// encharcado: tecido escurece e perde o fosco; pele e cabelo brilham; linha d'água suave
	if (m == 0) {
		rough = max(rough, mix(0.44, 0.07, clamp(alive.y + alive.z, 0.0, 1.0)));
	}
	float sw = mod(soak, 2.0) * (1.0 - smoothstep(soak_h - 0.04, soak_h + 0.06, body_y));
	if (sw > 0.001) {
		bool cloth = m == 1 || m == 2 || m == 7 || m == 13 || m == 14;
		c *= mix(1.0, cloth ? 0.5 : ((m == 4 || m == 15) ? 0.7 : 0.94), sw);
		rough = mix(rough, cloth ? 0.55 : 0.22, sw);
		spec = mix(spec, 0.6, sw);
		if (m == 0 && fw < 0.004) {
			// gotas soltas e filetes que escorrem pelo corpo
			for (int k = 0; k < 2; k++) {
				vec2 gq = puv * (150.0 + 130.0 * float(k)) * vec2(1.0, 0.62);
				vec2 gi = floor(gq);
				vec2 go = vec2(hash12(gi + 1.3), hash12(gi + 7.9)) * 0.6 + 0.2;
				float gs = 0.09 + 0.20 * hash12(gi + 4.1);
				float gd = length((fract(gq) - go) * vec2(1.0, 0.7));
				float bead = (1.0 - smoothstep(gs * 0.7, gs, gd)) * step(1.0 - 0.5 * sw, hash12(gi + 11.0)) * (1.0 - fw / 0.004);
				rough = mix(rough, 0.05, bead);
				h += 0.14 * bead * sqrt(max(0.0, 1.0 - pow(gd / gs, 2.0)));
			}
		}
	}
#ifdef VIGIADOS
#ifndef PANO
	if (m == 4 || m == 15 || m == 9) {
		// trança, dread e chapéu: cabelo escuro absorve a luz, o brilho é menor
		float hl = dot(c, vec3(0.3, 0.59, 0.11));
		spec *= mix(0.22, 0.85, smoothstep(0.02, 0.30, hl));
		rough = min(1.0, rough + 0.10);
	}
#endif
	// pano e cabelo pretos de verdade ainda devolvem luz: sem piso a dobra some e vira um buraco
	c = max(c, vec3((m == 4 || m == 15) ? 0.011 : ((m == 1 || m == 2 || m == 7 || m == 13 || m == 14) ? 0.026 : 0.0)));
#endif
	float foam_k = floor(soak * 0.5 + 0.001) / 10.0;
#ifndef PANO
	if (foam_k > 0.05 && (m == 4 || m == 15)) {
		// xampu: o cabelo some debaixo da espuma
		float xb = vnoise(puv * 95.0) * 0.6 + vnoise(puv * 256.0) * 0.4;
		float xm = smoothstep(1.0 - foam_k, 1.12 - foam_k, xb + 0.25);
		c = mix(c, vec3(0.90, 0.93, 0.95), xm);
		rough = mix(rough, 0.5, xm);
	}
#endif
#ifndef PANO
	if (foam_k > 0.05 && m == 0) {
		// espuma: ilhas de bolha que escorrem devagar, no peito, ombro e braço. Mesmo no auge a pele aparece entre elas
		vec3 q = lb.xyz;
		vec2 fp = vec2(q.x * 1.3 + q.z, q.y);
		float ilha = vnoise(vec2(fp.x * 15.0, fp.y * 10.0 + TIME * 0.22)) * 0.55 + vnoise(vec2(fp.x * 37.0, fp.y * 25.0 + TIME * 0.35)) * 0.30 + vnoise(fp * 120.0) * 0.15;
		float alto = smoothstep(-0.95, -0.15, q.y) * (1.0 - clamp(lt.b, 0.0, 1.0));
		float corte = 0.98 - 0.40 * foam_k;
		float grossa = ilha + 0.16 * alto - 0.30 * clamp(lt.b, 0.0, 1.0);
		float fm = smoothstep(corte, corte + 0.07, grossa);
		// película de sabão em volta das ilhas
		float filme = smoothstep(corte - 0.22, corte, grossa) * 0.30;
		float perto = clamp(1.0 - fw * 420.0, 0.0, 1.0);
		float bolha = 0.0;
		for (int k = 0; k < 2; k++) {
			vec2 bq = fp * (170.0 + 210.0 * float(k)) + float(k) * 7.0;
			vec2 bi = floor(bq);
			vec2 bo = vec2(hash12(bi), hash12(bi + 3.7)) * 0.4 + 0.3;
			float bd = length(fract(bq) - bo) / (0.24 + 0.22 * hash12(bi + 9.0));
			bolha = max(bolha, sqrt(max(0.0, 1.0 - bd * bd)));
		}
		c = mix(c, vec3(0.80, 0.83, 0.85), filme * (1.0 - fm));
		c = mix(c, vec3(0.86, 0.89, 0.91) * mix(0.92, 0.70 + 0.30 * bolha, perto), fm * 0.94);
		rough = mix(rough, 0.34, max(fm, filme));
		spec = mix(spec, 0.5, fm);
		h += fm * (0.30 + 0.42 * bolha * perto);
	}
#endif
#ifndef PANO
	if (pr_k.x > 0.5) {
		vec2 suv = puv / 1.9;
		NORMAL = relevo_uv(NORMAL, VERTEX, suv, pr_rel.rg, 1.0);
		NORMAL = relevo_uv(NORMAL, VERTEX, suv, pr_mus.rg, 2.0 * pr_k.y);
		NORMAL = relevo_uv(NORMAL, VERTEX, suv, pr_fina.rg, mix(0.95, 1.2, pr_k.w) * pr_k.z);
	}
#endif
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	// Relevo pela derivada da tela. Na borda da silhueta (det perto de zero) e quando a pessoa fica
	// pequena na tela a conta degenera e a normal vira zero ou NaN: a luz estoura e o brilho da tela
	// espalha uma bola branca. Nesses casos fica a normal lisa da malha.
	// Um degrau no relevo (pinta, borda de textura) viraria uma quina que acende sozinha: limita a inclinação.
	vec3 tilt = grad * 0.012;
	tilt *= min(1.0, 0.45 * abs(det) / max(length(tilt), 1e-20));
	vec3 nb = abs(det) * NORMAL - tilt;
	vec3 fio_pano = vec3(0.0);   // direção da trama; zero = brilho igual para todo lado
	float l2 = dot(nb, nb);
	if (fade > 0.0 && l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.3) {
			NORMAL = normalize(mix(NORMAL, bn, fade));
		}
	}
	// relevo fino das texturas pelo referencial tirado das derivadas (sem tangente na malha)
	vec3 p2 = cross(vdy, NORMAL);
	vec3 p1 = cross(NORMAL, vdx);
	vec3 tt = p2 * pdx.x + p1 * pdy.x;
	vec3 bb = p2 * pdx.y + p1 * pdy.y;
	float tmax = max(dot(tt, tt), dot(bb, bb));
	if (tmax > 1e-30 && dot(dn, dn) > 1e-8) {
		float im = inversesqrt(tmax);
		tt *= im;
		bb *= im;
		vec3 nn = normalize(NORMAL + (tt * dn.x + bb * dn.y));
		if (dot(nn, NORMAL) > 0.2) {
			NORMAL = nn;
		}
		if ((m == 4 || m == 9) && dot(tt, tt) > 1e-12 && dot(bb, bb) > 1e-12) {
			// UV degenerada não pode produzir normalize(0) e faíscas na silhueta.
			fio_pano = normalize(tt);
		}
	}
	if (m == 0) {
		float hairy = clamp(lt.r, 0.0, 1.0) * float((lay & 4096) != 0);
		// pele clara espalha mais a luz; na retinta a melanina segura, mas ainda há sangue na borda da sombra
		SSS_STRENGTH = mix(0.38, 0.58, smoothstep(0.04, 0.40, dot(c, vec3(0.3, 0.6, 0.1)))) * (1.0 - hairy);
		// orelha, nariz e dedos contra a luz ficam vermelhos
		SSS_TRANSMITTANCE_COLOR = vec4(0.95, 0.26, 0.13, 1.0);
	}
	// A fundura vale para todo pixel do material: zero no olho e no dente vira divisão por zero e mancha preta.
	SSS_TRANSMITTANCE_DEPTH = 0.035;
	SSS_TRANSMITTANCE_BOOST = 0.0;
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	if (m == 0) {
		// de raspão o reflexo de Schlick vira espelho branco na têmpora e no ombro; a pele tem penugem e poro
		float raso = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float couro = (lay & 4096) != 0 ? step(0.5, -lt.r) : 0.0;
		spec *= 1.0 - 0.72 * raso * raso;
		ROUGHNESS = min(1.0, ROUGHNESS + 0.16 * raso * raso);
		spec *= 1.0 - 0.6 * couro;
	}
	SPECULAR = clamp(spec, 0.0, 1.0);
	// O brilho usa tangente e binormal em todo pixel, mesmo sem anisotropia. A malha não tem tangente:
	// sem isto a conta sai errada e a pele ganha pontos brancos no queixo e no pescoço.
	bool trama = dot(fio_pano, fio_pano) > 0.5;
	vec3 lado = trama ? fio_pano : (abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0));
	lado -= NORMAL * dot(NORMAL, lado);
	TANGENT = lado * inversesqrt(max(dot(lado, lado), 1e-8));
	BINORMAL = cross(NORMAL, TANGENT);
	ANISOTROPY = trama ? 0.28 : 0.0;
	LUZ_DA_CASA
}
