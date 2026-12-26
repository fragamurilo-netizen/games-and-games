// Personagens: um material só para todo mundo. A cor vem do vértice; o tipo de superfície vem do
// UV.x (0 pele, 1 malha, 2 jeans, 3 couro/calçado, 4 cabelo, 5 olho, 6 metal, 7 tecido liso, 8 corpo em
// camadas, 9 pelo curto, 10 rosto pintado aqui, 11 borracha, 12 unha, 13 moletom, 14 elastano,
// 17 mechas com textura própria, 18 dente e língua) e a
// coordenada do padrão vem do UV2 (volta x comprimento, em metros, no corpo em repouso), então a
// trama acompanha o corpo quando ele anima.

global uniform float cv_wet;
global uniform float cv_night;
// 1ª pessoa: centro e raio da cabeça do jogador (raio 0 = desligado).
global uniform vec4 cv_fp_head;
// Molhado pela água (Swimmer): quanto e até que altura do corpo, em metros a partir dos pés.
instance uniform float soak = 0.0;
instance uniform float soak_h = 0.0;
// Boca aberta (0 fechada, 1 aberta), mandada pelo HumanAnimator: com a boca fechada os dentes
// escurecem, senão apareceriam como pontos claros na fresta entre os lábios.
instance uniform float mouth_open = 0.0;
// Rosto (material 10): medidas e cores da pessoa, na unidade da cabeça (HeadMesh._face_params).
// a = (meia distância dos olhos, altura dos olhos, altura da sobrancelha, grossura da sobrancelha)
// b = (meia largura da boca, altura da boca, lábio de cima, lábio de baixo)
// c = (base do nariz, sombra ou volume da barba, barba: 1 cheia 2 bigode 3 cavanhaque, couro cabeludo: 0 nada 0,6 raspado 1 cabelo 2 calvo)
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
// k = (raio das pálpebras, subida dos lábios, relevo da arcada, inclinação dos olhos)
// l = (sementes das pintas e sardas, sinal do retrato, intensidade das olheiras)
instance uniform vec4 face_k = vec4(0.076, 0.1, 0.0, 0.0);
instance uniform vec4 face_l = vec4(0.0);
// m = desenho da sobrancelha na camada `brow_layer` de tex_fios (u de dentro, v de cima, u da ponta, v de baixo)
instance uniform vec4 face_m = vec4(0.49, 0.17, 0.01, 0.27);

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
// Olho do acervo: RGB = veias do branco em volta de 0,5; A = fibras da íris em volta de 0,5.
uniform sampler2D tex_olho : filter_linear_mipmap_anisotropic, repeat_disable;
// Pelos do corpo, na textura do corpo: R = braços e pernas, G = peito e barriga, B = direção.
uniform sampler2D tex_pelos : filter_linear_mipmap, repeat_disable;
uniform bool use_tex = false;
// Pele (tools/content/makehuman_pele.py): variação em volta da cor da pessoa, 0,5 = a própria cor.
// Camadas: tom * 2 + sexo, + 4 para a pele idosa. O corpo inteiro e o recorte da cabeça.
uniform sampler2DArray tex_pele_corpo : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray tex_pele_rosto : filter_linear_mipmap_anisotropic, repeat_disable;
// Fios (tools/content/makehuman_pecas.py): mechas de cabelo e sobrancelhas, r = luz, a = recorte.
uniform sampler2DArray tex_fios : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float brow_layer = 10.0;
uniform float lash_layer = 11.0;

varying flat int mid;
varying flat int lay;
varying vec4 lt;
varying vec4 lb;
varying vec2 puv;
varying float body_y;
varying vec4 stx;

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

void vertex() {
	mid = int(UV.x + 0.5);
	lay = int(UV.y + 0.5);
	lt = CUSTOM0;
	lb = CUSTOM1;
	puv = UV2;
	stx = CUSTOM2;
	if (cv_fp_head.w > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// Só para a lente do jogador: nas sombras a "câmera" é a luz, longe daqui, e a sombra
		// continua com cabeça. O que fica dentro do raio desce para dentro do pescoço.
		if (distance(wp, cv_fp_head.xyz) < cv_fp_head.w && distance(CAMERA_POSITION_WORLD, cv_fp_head.xyz) < 0.95) {
			VERTEX = (inverse(MODEL_MATRIX) * vec4(cv_fp_head.xyz - vec3(0.0, cv_fp_head.w * 1.8, 0.0), 1.0)).xyz;
		}
	}
	body_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

// Superfície de cada material: mexe na cor e dá aspereza, especular e relevo (h).
// Lê o ladrilho com as derivadas de fora (o material muda por triângulo; dentro do if não há derivada).
vec4 dtx(sampler2D t, vec2 uv, vec2 tile, vec2 dx, vec2 dy) {
	if (!use_tex) {
		return vec4(0.5, 0.5, 1.0, 0.5);
	}
	return textureGrad(t, uv / tile, dx / tile, dy / tile);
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
	// dobras largas do tecido (só roupa): mais na horizontal, como em cintura, cotovelo e joelho
	float fold = 0.75;
	if ((m == 1 || m == 2 || m == 7 || m == 13 || m == 14) && fw < 0.018) {
		fold = vnoise(vec2(uv.x * 7.0, uv.y * 16.0)) + 0.5 * vnoise(vec2(uv.x * 15.0 + 3.1, uv.y * 31.0));
		fold = mix(fold, 0.75, smoothstep(0.008, 0.018, fw));
	}
	if (m == 0) {
		// pele: tom que varia de leve, poros e linhas finas só de perto, brilho suave
		float tone = vnoise(uv * 7.0);
		vec4 tx = dtx(tex_pele, uv, vec2(0.06), dx, dy);
		c *= 0.965 + 0.05 * tone;
		apply_tx(tx, 0.55, 0.35, 0.18, c, dn);
		// pele não é plástico: brilho baixo e espalhado, menos ainda no fundo dos poros
		rough = 0.72 - 0.05 * tone + 0.16 * (1.0 - tx.b);
		spec = 0.2 * mix(0.5, 1.0, tx.b);
		rim = 0.12;
	} else if (m == 1) {
		// malha: canelado fino, fibra e dobras
		vec4 tx = dtx(tex_malha, uv, vec2(0.055), dx, dy);
		c *= 0.97 + 0.05 * (vnoise(uv * 14.0) - 0.5);
		apply_tx(tx, 1.2, 0.6, 0.45, c, dn);
		// As fibras comprimidas na crista da dobra refletem mais que o fundo da trama.
		rough = 0.95 - 0.13 * tx.b * smoothstep(0.45, 1.1, fold);
		rim = 0.09;
		spec = 0.2;
		h = fold * 1.1;
	} else if (m == 2) {
		// jeans: sarja diagonal fina, fio irregular na vertical e desbotado
		vec4 tx = dtx(tex_jeans, uv, vec2(0.032), dx, dy);
		float bleach = vnoise(uv * 5.0);
		// desbotado: mais claro onde o tecido dobra e gasta
		c *= (0.88 + 0.24 * bleach) * (1.0 + 0.18 * smoothstep(0.55, 1.0, fold));
		apply_tx(tx, 1.0, 0.75, 0.3, c, dn);
		rough = 0.96 - 0.15 * tx.b * bleach;
		spec = 0.22;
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
	} else if (m == 4) {
		// cabelo: fios ao longo do comprimento
		// mechas largas suaves + fios finos (somem de longe)
		vec4 tx = dtx(tex_cabelo, uv, vec2(0.22, 0.45), dx, dy);
		float s3 = vnoise(vec2(uv.x * 45.0, uv.y * 2.0));
		float lock = vnoise(vec2(uv.x * 23.0, uv.y * 1.6));
		float stroke = smoothstep(0.37, 0.62, lock);
		c *= 0.82 + 0.19 * stroke + 0.17 * s3;
		apply_tx(tx, 0.78, 0.58, 0.57, c, dn);
		rough = 0.69 - 0.17 * tx.b * s3;
		spec = 0.17 + 0.12 * tx.b;
		rim = 0.13;
		h = s3 * 0.3;
	} else if (m == 15) {
		// cabelo cacheado ou crespo: cachos miúdos em vez de fios corridos
		vec4 tx = dtx(tex_cachos, uv, vec2(0.12), dx, dy);
		float k2 = vnoise(uv * 75.0);
		c *= 0.84 + 0.33 * smoothstep(0.22, 0.83, k2);
		apply_tx(tx, 0.73, 0.51, 0.53, c, dn);
		rough = 0.8 - 0.21 * tx.b;
		spec = 0.2 + 0.15 * tx.b;
		rim = 0.16;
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
		float r = length(uv);
		float aa = clamp(fw * 0.58, 0.01, 0.24);
		vec3 iris = c;
		float ang = atan(uv.y, uv.x);
		vec3 veins = vec3(1.0);
		if (use_tex) {
			// fibras de íris de verdade: raiadas, com criptas escuras, e um anel mais claro e
			// quente em volta da pupila, como em quase todo olho
			vec4 eye = textureGrad(tex_olho, uv * 0.5 + 0.5, dx * 0.5, dy * 0.5);
			iris *= clamp(0.25 + 1.5 * eye.a, 0.4, 1.9);
			iris = mix(iris, iris * vec3(1.4, 1.16, 0.78), 0.4 * (1.0 - smoothstep(0.18, 0.3, r)));
			veins = clamp(eye.rgb * 2.0, 0.6, 1.2);
		} else {
			iris *= 0.84 + 0.42 * vnoise(vec2(ang * 9.0, r * 30.0));
		}
		iris = mix(iris * 1.32, iris * 0.5, smoothstep(0.31 - aa, 0.42 + aa, r));
		// O branco do olho é quente e escurece para os cantos, onde aparece a carne rosada;
		// um anel escuro fecha a íris.
		// (a luz do céu que chega ao olho na sombra da testa é azul: o branco compensa)
		vec3 sclera = vec3(0.62, 0.5, 0.41) * veins * mix(1.0, 0.7, smoothstep(0.5, 0.9, r));
		sclera = mix(sclera, vec3(0.2, 0.09, 0.08), 0.7 * smoothstep(0.66, 0.96, r));
		float ir = 1.0 - smoothstep(0.47 - aa, 0.47 + aa, r);
		float pu = 1.0 - smoothstep(0.17 - aa, 0.17 + aa, r);
		iris *= 1.0 - 0.55 * smoothstep(0.38, 0.47, r);
		vec3 col = mix(sclera, iris, ir);
		col = mix(col, vec3(0.004, 0.005, 0.012), pu);
		// sombra da pálpebra de cima sobre o globo
		col *= 1.0 - 0.51 * smoothstep(-0.15, 0.4, uv.y);
		// ponto de luz na córnea: sem ele o olho na sombra parece de vidro fosco
		col += vec3(0.3, 0.31, 0.33) * (1.0 - smoothstep(0.015, 0.055 + aa, length(uv - vec2(-0.13, 0.13)))) * clamp(1.6 - aa * 8.0, 0.0, 1.0);
		c = col;
		// Só a córnea é espelhada: no branco o reflexo do céu deixava o olho azulado e vidrado.
		rough = mix(0.4, 0.14, ir);
		spec = mix(0.14, 0.5, ir);
	} else if (m == 6) {
		rough = 0.3;
		spec = 0.5;
	} else if (m == 17) {
		// mechas com textura própria: o desenho dos fios já veio dela
		rough = 0.6;
		spec = 0.24;
		rim = 0.12;
	} else if (m == 18) {
		// dente e língua: úmidos, mas foscos o bastante para não espelhar o céu dentro da boca
		c *= mix(0.07, 1.0, mouth_open);
		rough = 0.46;
		spec = 0.22 * mouth_open;
	} else if (m == 11) {
		// borracha, plástico (sola, chinelo, botão)
		c *= 0.97 + 0.04 * vnoise(uv * 90.0);
		rough = 0.62;
		spec = 0.4;
	} else if (m == 12) {
		// unha
		rough = 0.28;
		spec = 0.55;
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
		rough = 0.91 - 0.13 * tx.b;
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
	// A câmera da rua ainda distingue maçãs, dorso do nariz e têmporas
	// quando os poros já somem. As medidas vêm da cabeça de cada morador.
	float portrait = front * smoothstep(0.009, 0.041, px) * (1.0 - smoothstep(0.14, 0.24, px));
	if (portrait > 0.0) {
		float cheekbone = g2((ax - ex * 1.32) / 0.097, (y - ey + 0.107) / 0.073);
		float bridge = g2(ax / (0.044 * nw), (y - ey + 0.081) / 0.114);
		float temple = smoothstep(0.21, 0.33, ax) * (1.0 - smoothstep(0.14, 0.28, abs(y - ey)));
		c *= 1.0 - 0.13 * portrait * temple;
		c += portrait * (c + vec3(0.032, 0.018, 0.012)) *
				(cheekbone * vec3(0.145, 0.057, 0.043) + bridge * vec3(0.19, 0.17, 0.16));
	}
	// Com poucos pixels por cabeça, um fio de sobrancelha cobria a
	// órbita inteira e o corte de pálpebra deixava o olho piscando.
	// Integra a mancha de cada feição na área de um pixel. Continua
	// usando as medidas, pigmentos e tipo de barba de cada pessoa.
	if (px > 0.065) {
		float blur = min(px * 0.46, 0.092);
		float eye = g2((ax - ex) / (0.069 + blur), (y - ey) / (0.037 + blur));
		float brow = g2((ax - ex) / (0.086 + blur), (y - ybr) / (0.018 + blur));
		float mouth = g2(ax / (mw + blur), (y - yst) / (0.023 + blur));
		float chin = 1.0 - smoothstep(ysn - blur - 0.025, ysn + blur, y);
		float whiskers = face_c.z == 1.0 ? 1.0 : (1.0 - smoothstep(0.1, 0.19, ax));
		if (face_c.z == 2.0) chin *= smoothstep(yst - blur, yst + blur, y);
		float beard = chin * front * (face_c.z < 0.5 ? 0.16 * face_c.y : (0.72 + 0.25 * face_c.y) * whiskers);
		c = mix(c, hair, beard);
		c *= 1.0 - front * min(0.66, 0.38 * eye + 0.23 * brow * face_a.w + 0.27 * mouth);
		if (face_c.w > 0.01) {
			float hairline = hairline_y(th, face_d.xyz);
			float cover = smoothstep(hairline - blur, hairline + blur, y);
			if (face_c.w > 1.5) cover *= smoothstep(1.0, 1.30, th) * (1.0 - smoothstep(0.7, 0.86, y));
			c = mix(c, hair * 0.80, min(face_c.w, 1.0) * cover);
		}
		return;
	}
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
	flush *= front * (0.22 + 0.3 * kid + 0.5 * makeup) * (1.0 - 0.6 * mel);
	c *= mix(vec3(1.0), vec3(1.07, 0.79, 0.82), clamp(flush, 0.0, 1.0));
	float socket = g2((ax - ex) / 0.085, (y - ey - 0.012) / 0.045) * front;
	c *= mix(vec3(1.0), vec3(0.86, 0.8, 0.8), socket * 0.22);
	float under = g2((ax - ex * 0.95) / 0.06, (y - ey + 0.052 * fsv) / 0.02) * front;
	c *= mix(vec3(1.0), vec3(0.83, 0.78, 0.82), under * (0.05 + 0.75 * face_l.w));
	// testa e dorso do nariz um pouco mais claros e lisos (zona oleosa)
	float tz = (g2(ax / 0.16, (y - ybr - 0.1) / 0.08) + g2(ax / (0.03 * nw), (y - ysn - 0.12 * fsv) / 0.08)) * front;
	rough -= 0.07 * tz;
	// Sinais e marcas da ficha. A posição em repouso acompanha o esqueleto
	// na fala e no sorriso, os detalhes finos se dissolvem com a distância.
	int mark = int(face_l.z + 0.5);
	float near_face = front * (1.0 - smoothstep(0.008, 0.029, px));
	if (mark == 1) {
		float side = face_l.x < 0.5 ? -1.0 : 1.0;
		vec2 center = vec2(side * (0.127 + face_l.y * 0.089), 0.337 + face_l.x * 0.092);
		float spot = 1.0 - smoothstep(0.004, 0.009 + 0.4 * px, length(hp.xy - center));
		c *= 1.0 - 0.62 * spot * near_face;
	} else if (mark == 2) {
		vec2 v = hp.xy - vec2(-0.054, 0.102);
		float scar = g2((v.y - 0.42 * v.x) / (0.004 + px * 0.33), v.x / 0.037) * near_face;
		c = mix(c, c * vec3(1.5, 1.34, 1.35), scar);
		rough -= 0.09 * scar;
	} else if (mark == 3) {
		float dimple = g2((ax - mw - 0.045) / 0.018, (y - yst - 0.04) / 0.031) * near_face;
		c *= 1.0 - 0.19 * dimple;
		h -= 0.08 * dimple;
	}
	if ((face_g.w > 0.01 || mark == 4) && near_face > 0.0) {
		vec2 fq = vec2(hp.x, y) * 104.0 + face_l.xy * 39.0;
		vec2 cell = floor(fq);
		vec2 ff = fract(fq) - 0.5 - (vec2(hash12(cell), hash12(cell + 5.7)) - 0.5) * 0.6;
		float dot_k = (1.0 - smoothstep(0.08, 0.2, length(ff))) * step(0.45, hash12(cell + 2.3));
		float area = g2(ax / 0.2, (y - ysn - 0.07) / 0.085) * front;
		float speck = dot_k * area * near_face;
		c *= 1.0 - 0.4 * speck * face_g.w;
		if (mark == 4) {
			c *= 1.0 - 0.17 * speck;
			h -= 0.075 * speck;
		}
	}
	// --- narinas
	float nos = 1.0 - smoothstep(0.5, 1.0, length(vec2((ax - 0.03 * nw) / (0.018 * nw), (y - ysn - 0.012 * fsv) / (0.0095 * fsv))));
	c *= 1.0 - 0.45 * nos * smoothstep(0.3, 0.36, hp.z);
	// --- rugas: vêm da textura de pele idosa. O traço desenhado só reforça de bem perto.
	if (old > 0.02 && !use_tex) {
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
		float shade = my > 0.0 ? 0.83 : 1.0 + 0.11 * g2(ax / (mw * 0.55), (my + lo * 0.5) / (hl * 0.4));
		float lines = vnoise(vec2(hp.x * 520.0, y * 40.0)) - 0.5;
		// A textura de pele já traz o lábio no lugar da malha: aqui entra a cor da pessoa e o batom.
		c = mix(c, lc * shade * (1.0 + 0.1 * lines * det), lip * (use_tex ? 0.42 + 0.5 * makeup : 0.86 + 0.1 * makeup));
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
	if (use_tex) {
		// Desenho de fios do acervo aplicado na pele, espelhado nos dois lados. A posição em
		// repouso acompanha os ossos da sobrancelha na expressão.
		float width = 0.196;
		float bu = (ax - x0 + 0.006) / width;
		float height = width * abs((face_m.w - face_m.y) / (face_m.z - face_m.x));
		float tilt = (0.011 * face_k.w + 0.005) * (bu - 0.5) + 0.004 * (face_l.y - 0.5) * sign(hp.x);
		float bv = 0.5 - (y - ybr - tilt) / height;
		if (bu > 0.0 && bu < 1.0 && bv > 0.0 && bv < 1.0 && hp.z > 0.05) {
			vec2 buv = vec2(mix(face_m.x, face_m.z, bu), mix(face_m.y, face_m.w, bv));
			float texel = width / (abs(face_m.z - face_m.x) * 1024.0);
			float lod = clamp(log2(px / texel), 0.0, 4.0);
			float hairs = textureLod(tex_fios, vec3(buv, brow_layer), lod).a;
			// Reduzida, a média dos fios finos perde força: compensa para a sobrancelha não sumir.
			float k = clamp(hairs * (0.95 + 0.3 * face_a.w) * mix(1.15, 2.6, lod * 0.25), 0.0, 1.0) * (0.95 - 0.3 * kid);
			if (mark == 5 && hp.x > 0.0) {
				k *= smoothstep(0.003, 0.009 + px, abs(ax - ex - 0.027 - 0.39 * (y - ybr)));
			}
			vec3 bc = pow(max(face_e.rgb, vec3(0.0)), vec3(2.2));
			c = mix(c, bc, k);
			rough = mix(rough, 0.72, k);
		}
	} else if (u > -0.1 && u < 1.1 && abs(y - ybr) < 0.07 && hp.z > 0.05) {
		float uc = clamp(u, 0.0, 1.0);
		float amp = 0.009 + 0.012 * fem + 0.008 * face_k.z;
		float arch = uc < 0.62 ? sin(uc / 0.62 * 1.5708) : 1.2 * cos((uc - 0.62) / 0.38 * 1.5708) - 0.2;
		float slope_brow = (0.011 * face_k.w + 0.005) * (uc - 0.5);
		float yc = ybr - 0.006 + amp * arch + slope_brow + 0.004 * (face_l.y - 0.5) * sign(hp.x);
		float tk = face_a.w * mix(0.0136, 0.0038, smoothstep(0.2, 1.0, uc)) * smoothstep(-0.06, 0.1, u);
		float dv = (y - yc) / max(tk, 1e-4);
		// fios: inclinados para fora e para cima no começo, deitando para fora na cauda
		float slope = mix(1.1, -0.25, smoothstep(0.0, 0.8, uc));
		float st1 = vnoise(vec2((y - yc - slope * (ax - x0)) * 950.0, ax * 120.0 + y * 60.0));
		float st2 = vnoise(vec2(ax * 60.0, y * 60.0));
		float edge_n = (st1 - 0.5) * 0.55 * det;
		float k = (1.0 - smoothstep(0.55 + edge_n, 1.05 + edge_n + px / max(tk, 1e-4), abs(dv))) * smoothstep(-0.03, 0.03, u) * (1.0 - smoothstep(0.95, 1.03, u));
		k *= mix(1.0, 0.62 + 0.6 * st1, det) * (0.8 + 0.2 * st2);
		k = clamp(k, 0.0, 1.0) * (0.93 - 0.25 * kid);
		if (mark == 5 && hp.x > 0.0) {
			k *= smoothstep(0.003, 0.009 + px, abs(ax - ex - 0.027 - 0.39 * (y - yc)));
		}
		vec3 bc = pow(max(face_e.rgb, vec3(0.0)), vec3(2.2));
		c = mix(c, bc * (0.75 + 0.5 * st1), k);
		rough = mix(rough, 0.72, k);
		h += st1 * 0.02 * k * det;
	}
	// --- barba e barba por fazer: da costeleta ao canto do bigode, até um pouco abaixo da mandíbula
	float stub = face_c.z < 0.5 ? face_c.y : 0.0;
	float beard_volume = face_c.z > 0.5 ? face_c.y : 0.0;
	int bid = int(face_c.z + 0.5);
	if ((stub > 0.01 || bid > 0) && th < 1.5 && y < 0.62) {
		float yj = 0.175 * fsv * sin(th) * sin(th) - 0.045 * beard_volume;
		float bs = smoothstep(0.25, 1.3, th);
		float cheek = mix(ysn - 0.012, face_d.z + 0.03, bs) - 0.07 * sin(3.14159 * bs) * (1.0 - 0.3 * bs);
		cheek += 0.04 * beard_volume;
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
		c = mix(c, hair * (0.7 + 0.5 * s1), bkk * (0.82 + 0.18 * beard_volume));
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
		if (scalp > 0.9) {
			// Raiz do cabelo: não é um risco. Abaixo da linha os fios vão rareando por uns
			// 7 mm, em fiapos finos, até sobrar só pele; de longe vira um esfumado.
			float wide = smoothstep(yh - 0.034 - px, yh + 0.012 + px, y);
			float wisp = vnoise(vec2(th * 620.0, y * 26.0)) * 0.65 + vnoise(vec2(th * 190.0, y * 9.0)) * 0.35;
			float thin = smoothstep(0.42, 0.58, wide + (wisp - 0.5) * 1.1 * (1.0 - wide));
			k = max(k, mix(wide * wide * 0.6, thin * (0.35 + 0.65 * wide), det));
		}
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
vec3 pattern(int id, vec2 uv, float scale, vec3 a, vec3 b, float fw) {
	if (id == 0) {
		return a;
	}
	float aa = max(fw, 1e-4);
	if (id == 1 || id == 2) {
		float w = (id == 1 ? 0.045 : 0.014) * scale;
		float f = abs(fract(uv.y / w) - 0.5) * w;
		return mix(a, b, smoothstep(w * 0.25 - aa, w * 0.25 + aa, f) * fd(6.28 / w, fw));
	}
	if (id == 3) {
		float w = 0.016 * scale;
		float f = abs(fract(uv.x / w) - 0.5) * w;
		return mix(a, b, (1.0 - smoothstep(0.0009 - aa * 0.5, 0.0009 + aa, f)) * 0.75 * fd(6.28 / w, fw));
	}
	if (id == 4) {
		float w = 0.05 * scale;
		float fx = step(0.5, fract(uv.x / w));
		float fy = step(0.5, fract(uv.y / w));
		float k = (fx + fy) * 0.5;
		float lines = 1.0 - smoothstep(0.0, 0.003, min(abs(fract(uv.x / w + 0.25) - 0.5), abs(fract(uv.y / w + 0.25) - 0.5)) * w);
		return mix(mix(a, b, k * 0.6 * fd(6.28 / w, fw)), b, lines * 0.5 * fd(12.0 / w, fw));
	}
	if (id == 5) {
		float w = 0.03 * scale;
		vec2 g = fract(uv / w + vec2(0.5 * floor(uv.y / w), 0.0)) - 0.5;
		return mix(a, b, (1.0 - smoothstep(0.2 - aa / w, 0.2 + aa / w, length(g))) * fd(6.28 / w, fw));
	}
	// floral: manchas miúdas espalhadas
	vec2 q = uv / (0.035 * scale);
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	vec2 off = vec2(hash12(cell), hash12(cell + 7.3)) - 0.5;
	float r = length(f - off * 0.5);
	float pet = 0.5 + 0.5 * cos(atan(f.y - off.y * 0.5, f.x - off.x * 0.5) * 5.0);
	float k = (1.0 - smoothstep(0.1, 0.16 + 0.1 * pet, r)) * step(0.35, hash12(cell + 3.1));
	return mix(a, mix(b, a * 0.6, step(r, 0.05)), k * fd(180.0 / scale, fw));
}

#ifdef WEAR
// Gabarito da peça em repouso (Wear.shell). O ângulo parte da frente
// e os anéis seguem do gancho ao pescoço ou descem em direção ao pé.
// As costuras e pregas ficam no mesmo ponto nos três níveis de detalhe.
void tailoring(vec3 q, int cut, float pixel, inout vec3 c, inout float h) {
	float visible = 1.0 - smoothstep(0.016, 0.032, pixel);
	if (visible <= 0.0) return;
	float a = q.x;
	float row = q.y;
	bool pants = (cut & 128) != 0;
	float seam = abs(a - 1.571) * 0.11;
	float depth = 0.0;
	float relief = 0.0;
	if (pants) {
		// Pregas oblíquas acima do joelho e tecido que se acumula no tornozelo.
		float knee = row + 4.12 - 0.26 * a;
		float ankle = row + 7.34 + 0.12 * a;
		relief = (1.0 - smoothstep(0.0, 0.92, abs(knee))) * sin(knee * 6.8)
				+ 0.68 * (1.0 - smoothstep(0.0, 0.74, abs(ankle))) * sin(ankle * 8.0);
		if ((cut & 256) != 0) {
			// Vinco passado na frente e atrás da calça social.
			float pressed = (1.0 - smoothstep(0.01, 0.14, min(a, 3.142 - a))) * smoothstep(0.0, 1.0, -row);
			relief += pressed * 1.25;
		}
	} else {
		// Tensão na cintura e no cotovelo. A dobra estreita perto da cava
		// segue a emenda do braço, sem atravessar a estampa do peito.
		float torso = 1.0 - smoothstep(0.0, 0.34, q.z);
		float waist = row - 2.72 + 0.56 * a - 0.48 * face_l.x;
		float elbow = row - 4.8 + 0.32 * a;
		relief = torso * (1.0 - smoothstep(0.0, 1.44, abs(waist))) * sin(waist * 5.9)
				+ smoothstep(0.82, 1.0, q.z) * (1.0 - smoothstep(0.0, 1.0, abs(elbow))) * sin(elbow * 7.2);
		seam = min(seam + 0.1 * (1.0 - torso), abs(q.z - 0.61) * 0.064);
	}
	if ((cut & 32) != 0 && q.z < 0.15) {
		// Vista dos botões ou braguilha.
		float cover = smoothstep(0.0, 0.4, row) * (1.0 - smoothstep(0.056, 0.14, a));
		relief += 0.74 * cover;
		seam = min(seam, abs(a - 0.104) * 0.154 + max(0.0, 0.18 - row));
	}
	if ((cut & 64) != 0 && q.z < 0.15) {
		// Bolsos com a ponta dobrada atrás do jeans e no peito da farda.
		float u = (pants ? 3.142 - a : a) - 0.637;
		vec2 p = vec2(u * 0.16, (row - (pants ? 0.65 : 5.54)) * 0.06);
		float pocket = max(abs(p.x) - 0.053, max(p.y - 0.058, -p.y + 0.34 * abs(p.x) - 0.062));
		seam = min(seam, abs(pocket));
		depth += 0.084 * (1.0 - smoothstep(-pixel, max(pixel, 0.001), pocket));
	}
	float thread = (1.0 - smoothstep(0.001, 0.004 + pixel * 0.85, seam)) * min(1.0, 0.006 / max(pixel, 0.001));
	depth += 0.34 * thread;
	c *= 1.0 + visible * (0.117 * relief - depth);
	h += visible * (0.24 * relief - 0.31 * thread);
}
#endif

// Os pigmentos respondem à luz difusa do céu e à luz refletida no chão.
// Usa a normal lisa antes da trama, mantendo o reflexo e o relevo do PBR.
vec3 palette(vec3 c, int m, float up, float facing, float far_view) {
	if (m == 5 || m == 6) return c;
	bool skin = m == 0;
	vec3 cool = skin ? vec3(0.99, 0.94, 0.95) : vec3(0.89, 0.92, 0.97);
	c *= mix(cool, vec3(1.065, 1.034, 1.01), smoothstep(-0.52, 0.72, up));
	if (m == 4 || m == 15 || m == 17) {
		float glint = 1.0 - smoothstep(0.0, 0.42, abs(up - 0.6));
		c += (0.13 * c + vec3(0.006, 0.005, 0.004)) * glint;
	} else if (!skin) {
		float gray = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = max(c + (c - gray) * 0.072, 0.81 * c);
	}
	// O perfil fica um pouco mais definido nos planos abertos.
	float silhouette = (1.0 - smoothstep(0.0, 0.35, facing)) * far_view;
	return c * (1.0 - (skin ? 0.1 : 0.24) * silhouette);
}

void fragment() {
	// cor do vértice vem em sRGB (paletas do JSON): converte para linear
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float fw = length(fwidth(puv));
	float fade = clamp(1.0 - fw * 140.0, 0.0, 1.0);
	vec2 pdx = dFdx(puv);
	vec2 pdy = dFdy(puv);
	vec3 vdx = dFdx(VERTEX);
	vec3 vdy = dFdy(VERTEX);
	float pixel = max(length(vdx.xy), length(vdy.xy));
	float far_view = smoothstep(0.002, 0.019, pixel);
	float plane_y = dot(NORMAL, VIEW_MATRIX[1].xyz);
	int m = mid == 10 ? 0 : mid;
	float hpx = length(fwidth(lt.xyz));
	float edge = 1.0;
	// Textura pela coordenada da malha (CUSTOM2). As derivadas saem daqui de fora.
	vec2 sdx = dFdx(stx.xy);
	vec2 sdy = dFdy(stx.xy);
	float strand_l = 0.5;
	float skin_l = 0.0;
#ifdef WEAR
	if (mid == 17) {
		// Mechas: recorte pela transparência da textura, pontilhado de perto para a ponta
		// sumir aos poucos; de longe o corte afrouxa, senão o cabelo rareia nos mipmaps.
		vec4 strand = use_tex ? textureGrad(tex_fios, vec3(stx.xy, stx.z), sdx, sdy) : vec4(0.5, 0.5, 0.5, 1.0);
		float cut = mix(0.4, 0.15, far_view) + (hash12(FRAGCOORD.xy) - 0.5) * 0.3 * (1.0 - far_view);
		if (stx.z > lash_layer - 0.5) {
			// Cílios: de longe a média dos fios vira uma faixa escura junto à pálpebra, sem chuvisco.
			cut = 0.2;
		}
		if (strand.a * COLOR.a < cut) {
			discard;
		}
		strand_l = strand.r;
		// Grisalho: parte dos fios perde a cor com a idade. Quem embranquece primeiro são os
		// fios mais claros do próprio desenho, então as mechas brancas seguem o penteado.
		float gray = clamp(stx.w - 1.0, 0.0, 1.0);
		if (gray > 0.01) {
			// (o desenho menos a média em volta: o brilho pintado na textura não vira mecha branca)
			float fine = strand.r - textureLod(tex_fios, vec3(stx.xy, stx.z), 5.0).r;
			float lock = clamp(0.5 + 2.2 * fine + 0.12 * (hash12(floor(stx.xy * 900.0)) - 0.5), 0.0, 1.0);
			float level = 1.0 - gray;
			// no começo são poucos fios no meio dos escuros: a mecha só clareia um pouco
			c = mix(c, vec3(0.62, 0.61, 0.59), smoothstep(level - 0.35, level + 0.2, lock) * pow(min(1.0, gray * 1.6), 2.0));
		}
		// O desenho dos fios: a sombra entre as mechas não chega ao preto (cabelo claro continua
		// claro por dentro) e o fio mais iluminado puxa um pouco para o dourado.
		c *= clamp(0.28 + 1.44 * strand.r, 0.36, 1.75);
		c = mix(c, c * vec3(1.1, 1.02, 0.88), 0.5 * smoothstep(0.55, 0.95, strand.r));
	}
#else
	if (use_tex && stx.w > 0.5 && (mid == 0 || mid == 8 || mid == 10)) {
		// z = camada da pele (0 a 7) + 8 x quantidade de pelos do corpo (0 a 7)
		int code = int(stx.z + 0.5);
		int layer = code & 7;
		float fur_amount = float(code >> 3) / 7.0;
		float age = stx.w - 1.0;
		bool minor = age > 1.5;
		if (minor) {
			age -= 2.0;
		}
		vec3 young;
		vec3 aged;
		if (layer >= 4) {
			young = textureGrad(tex_pele_rosto, vec3(stx.xy, float(layer - 4)), sdx, sdy).rgb;
			aged = textureGrad(tex_pele_rosto, vec3(stx.xy, float(layer)), sdx, sdy).rgb;
		} else {
			young = textureGrad(tex_pele_corpo, vec3(stx.xy, float(layer)), sdx, sdy).rgb;
			aged = textureGrad(tex_pele_corpo, vec3(stx.xy, float(layer + 4)), sdx, sdy).rgb;
			if (minor) {
				// Menores de idade: o tronco fica liso, só com a cor da pessoa (0,5 é o neutro da
				// textura), sem nenhum detalhe anatômico.
				float torso = smoothstep(0.15, 0.21, stx.x) * (1.0 - smoothstep(0.55, 0.61, stx.x))
						* smoothstep(0.16, 0.22, stx.y) * (1.0 - smoothstep(0.68, 0.74, stx.y));
				young = mix(young, vec3(0.5), torso);
				aged = young;
			}
		}
		// Criança: a textura é de adulto; metade do contraste basta para a pele lisa da idade.
		vec3 detail = 2.0 * mix(young, aged, clamp(age, 0.0, 1.0));
		detail = mix(detail, vec3(1.0), 0.5 * face_h.w);
		c *= pow(detail, vec3(2.2));
		skin_l = dot(detail, vec3(0.3, 0.59, 0.11));
		if (fur_amount > 0.0 && layer < 4 && !minor) {
			// Pelos do corpo (só adulto): fios curtos deitados ao longo do braço, da perna e,
			// no homem, do peito e da linha da barriga. De longe viram um sombreado leve.
			vec3 fur = textureGrad(tex_pelos, stx.xy, sdx, sdy).rgb;
			float cover = fur_amount * (fur.r + ((layer & 1) == 1 ? fur.g : 0.0));
			if (cover > 0.01) {
				float turn = fur.b * 3.14159;
				vec2 lie = vec2(cos(turn), sin(turn));
				vec2 at = vec2(dot(stx.xy, vec2(-lie.y, lie.x)), dot(stx.xy, lie));
				float strands = 0.6 * vnoise(at * vec2(5200.0, 250.0)) + 0.4 * vnoise(at * vec2(7900.0, 410.0) + 7.3);
				float level = 0.7 - 0.3 * min(cover, 1.0);
				float hairs = smoothstep(level, level + 0.14, strands);
				float close = clamp(1.5 - (length(sdx) + length(sdy)) * 2600.0, 0.0, 1.0);
				float tufts = vnoise(at * vec2(700.0, 60.0));
				float fur_k = mix(cover * (0.45 + 0.5 * tufts), hairs * min(1.0, cover * 2.0), close);
				// sempre mais escuro que a pele: cabelo branco ou loiro não vira risco claro na perna
				vec3 fur_c = min(pow(max(face_g.rgb, vec3(0.0)), vec3(2.2)) * 0.8, c * 0.42);
				c = mix(c, fur_c, 0.75 * fur_k);
				skin_l -= 0.25 * fur_k;
			}
		}
	}
#endif
	bool shell = (lay & 512) != 0;
	if (shell) {
		// peça de roupa: cortada na borda (gola, cava, manga, barra) pela distância em CUSTOM0.a
		if (lt.a < 0.0) {
			discard;
		}
		edge = lt.a;
		c = pattern(lay & 31, puv, lb.r, c, pow(max(lt.rgb, vec3(0.0)), vec3(2.2)), fw);
	}
	if (mid == 16) {
		// calçado: sola (e salto) até a altura de repouso em CUSTOM1.a, cabedal acima; costura na emenda
		float yr = -puv.y;
		float aa = max(fwidth(yr), 1e-4);
		float so = 1.0 - smoothstep(lb.a - aa, lb.a + aa, yr);
		m = so > 0.5 ? 11 : int(lt.r + 0.5);
		c = mix(c, pow(max(lb.rgb, vec3(0.0)), vec3(2.2)), so);
		c *= 1.0 - 0.35 * exp(-pow((yr - lb.a - 0.0025) / 0.0009, 2.0)) * fd(900.0, fw);
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.004, yr + 0.002)) * so;
	}
	if ((lay & 1024) != 0) {
		// cabelo: a borda (raiz, pontas) se desfaz em mechas e fios
		float fn;
		if (mid == 15) {
			fn = 0.6 * vnoise(puv * 60.0) + 0.4 * vnoise(puv * 190.0);
		} else {
			fn = 0.45 * vnoise(vec2(puv.x * 55.0, 1.3)) + 0.33 * vnoise(vec2(puv.x * 210.0, 4.2)) + 0.22 * vnoise(vec2(puv.x * 1100.0, 7.7));
		}
		// pontilhado: a borda de cada mecha some aos poucos
		fn = mix(fn, 0.48, far_view);
		float dith = (hash12(FRAGCOORD.xy) - 0.5) * 0.19 * (1.0 - far_view);
		if (lt.a < -lb.r * clamp(fn * 1.25 - 0.1 + dith, 0.0, 1.0)) {
			discard;
		}
	}
	// derivadas fora do if (o material é por triângulo e o if não é uniforme no quadradinho 2x2)
	float fwt = max(fwidth(lt.a), 1e-5);
	float fwb = max(fwidth(lb.a), 1e-5);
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
	float rough;
	float spec;
	float h;
	float rim;
	vec2 dn;
	surf(m, puv, fw, pdx, pdy, c, rough, spec, h, rim, dn);
	if (mid == 10) {
		face_paint(lt.xyz, hpx, c, rough, spec, h);
		// face interna dos lábios (alfa da cor do vértice): sombra de dentro da boca
		c *= mix(0.12, 1.0, COLOR.a);
	}
	if (mid == 17) {
		// Relevo e brilho pelo desenho dos fios: cada mecha pega a luz por conta própria.
		h += (strand_l - 0.5) * 0.22;
		spec *= 0.55 + 1.1 * strand_l;
		rough -= 0.16 * smoothstep(0.5, 0.95, strand_l);
	} else if (skin_l > 0.0) {
		// Relevo da pele pela própria textura: poro, dobra e ruga afundam, e o fundo deles
		// brilha menos que a pele esticada em volta.
		float pit = clamp(1.0 - skin_l, -0.35, 0.6);
		h -= pit * 0.14;
		spec *= 1.0 - 0.6 * max(pit, 0.0);
		rough += 0.2 * max(pit, 0.0);
	}
	if (m == 6) {
		METALLIC = 0.8;
	}
	if ((mid == 8 || shell) && (m == 1 || m == 2 || m == 7 || m == 13 || m == 14)) {
		// barra: dobra do tecido um pouco mais escura e levantada, com a linha da costura
		float hem = 1.0 - smoothstep(0.008, 0.0125, edge);
		float stitch = (1.0 - smoothstep(0.0006, 0.0014, abs(edge - 0.0115))) * fd(900.0, fw);
		float trim = 1.0 - smoothstep(0.015, 0.021 + pixel * 0.34, edge);
		float piping = 1.0 - smoothstep(0.0017, 0.0032 + min(pixel, 0.012), abs(edge - 0.021));
		c += (0.13 * c + vec3(0.008, 0.006, 0.005)) * piping * (1.0 - far_view);
		c *= 1.0 - 0.09 * hem - 0.18 * stitch - 0.065 * trim;
		h += hem * 0.6 - stitch * 0.5;
	}
#ifdef WEAR
	if (mid == 16 && (lay & 32) != 0 && m != 11) {
		// Língua, ilhoses e cadarços cruzados de tênis e coturnos.
		// Integra a trama quando o espaçamento cai abaixo de dois pixels.
		float instep = lt.b;
		float lateral = abs(lt.g - 0.062 * instep);
		float tongue = (1.0 - smoothstep(0.074, 0.114, lateral)) *
				smoothstep(0.08, 0.15, instep) * (1.0 - smoothstep(0.42, 0.5, instep));
		float step_y = abs(fract((instep - 0.13) * 13.0 + 0.5) - 0.5);
		float eyelet = 1.0 - smoothstep(0.01, 0.019, length(vec2(lateral - 0.079, step_y * 0.077)));
		float crossing = abs(step_y - (0.5 - lateral * 6.25));
		float lace = 1.0 - smoothstep(0.052, 0.15, crossing);
		float detail = 1.0 - smoothstep(0.024, 0.074, hpx);
		c *= 1.0 - tongue * (0.37 + 0.39 * detail * eyelet);
		c = mix(c, pow(lb.rgb, vec3(2.2)) * 0.81 + 0.018, tongue * mix(0.22, lace, detail));
		h += detail * tongue * (0.29 * lace - 0.16 * eyelet);
	} else if (shell && mid != 16 && m != 14) {
		tailoring(lb.gba, lay, pixel, c, h);
	}
	if (!FRONT_FACING && mid != 17) {
		// avesso da peça
		NORMAL = -NORMAL;
		plane_y = -plane_y;
		c *= 0.5;
		rough = 0.95;
	}
#endif
	c = palette(c, m, plane_y, abs(dot(NORMAL, VIEW)), far_view);
	dn *= 0.94 * (1.0 - far_view);
	if (rim > 0.0) {
		RIM = rim * 0.85;
		RIM_TINT = 0.8;
	}
	rough = mix(rough, 0.25, cv_wet * 0.5);
	// encharcado: tecido escurece e perde o fosco; pele e cabelo brilham; linha d'água suave
	float sw = soak * (1.0 - smoothstep(soak_h - 0.04, soak_h + 0.06, body_y));
	if (sw > 0.001) {
		bool cloth = m == 1 || m == 2 || m == 7 || m == 13 || m == 14;
		c *= mix(1.0, cloth ? 0.5 : ((m == 4 || m == 15 || m == 17) ? 0.7 : 0.94), sw);
		rough = mix(rough, cloth ? 0.55 : 0.22, sw);
		spec = mix(spec, 0.6, sw);
	}
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(vdy, NORMAL);
	vec3 r2 = cross(NORMAL, vdx);
	float det = dot(vdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	// Relevo pela derivada da tela. Na borda da silhueta (det perto de zero) e quando a pessoa fica
	// pequena na tela a conta degenera e a normal vira zero ou NaN: a luz estoura e o brilho da tela
	// espalha uma bola branca. Nesses casos fica a normal lisa da malha.
	vec3 nb = abs(det) * NORMAL - grad * 0.012;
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
		if ((m == 4 || m == 9 || m == 15) && min(dot(tt, tt), dot(bb, bb)) > 1e-8) {
			// cabelo: brilho esticado de través dos fios
			TANGENT = normalize(tt);
			BINORMAL = normalize(bb);
			ANISOTROPY = m == 15 ? 0.2 : 0.42;
		}
	}
	if (m == 0) {
		// A orelha e os dedos recebem luz transmitida. O espalhamento
		// reduz no zoom distante para não lavar sobrancelhas e lábios.
		float close_up = 1.0 - smoothstep(0.003, 0.019, fw);
		SSS_STRENGTH = 0.225 * close_up;
		vec3 warm = vec3(0.34, 0.125, 0.085);
		float grazing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float transmission = 0.19 + grazing * grazing;
		if (mid == 10) {
			float ear = smoothstep(0.245, 0.325, abs(lt.x)) * (1.0 - smoothstep(0.12, 0.21, abs(lt.y - 0.42)));
			transmission += ear * 0.84;
			// Compensa o contraste do sol alto nos planos voltados para
			// baixo. A contribuição desaparece com a luz do dia.
			float down = max(0.0, -(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
			c *= 1.0 + 0.18 * down * (1.0 - cv_night);
		}
		BACKLIGHT = c * warm * transmission;
	} else if (m == 5) {
		// A curvatura da córnea concentra o reflexo do alto do céu.
		// Filtrar pelo tamanho da íris impede um ponto branco na rua.
		vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float reflection = smoothstep(0.77, 0.99, reflected.y) * (1.0 - cv_night);
		float cornea = 1.0 - smoothstep(0.43, 0.51, length(puv));
		c += vec3(0.09, 0.13, 0.15) * reflection * cornea * (1.0 - smoothstep(0.08, 0.24, fw));
		rough = mix(rough - 0.035 * cornea, 0.33, smoothstep(0.08, 0.34, fw));
	}
	// No vão entre dois postes, aproxima a luz indireta das superfícies
	// da rua pela orientação do rosto e do tecido. O piso recebe menos céu.
	float skylight = smoothstep(-0.64, 0.82, plane_y);
	float ambient_wrap = mix(0.016, 0.058, skylight);
	vec3 bounce = mix(c, sqrt(max(c, vec3(0.0))), m == 0 ? 0.45 : 0.18);
	EMISSION = bounce * vec3(0.79, 0.86, 1.0) * (cv_night * ambient_wrap);
	// Preserva a cor das áreas claras da pele e dos tecidos sob sol direto.
	ALBEDO = c / (vec3(1.0) + c * (0.18 * (1.0 - cv_night)));
	ROUGHNESS = rough;
	SPECULAR = spec;
}
