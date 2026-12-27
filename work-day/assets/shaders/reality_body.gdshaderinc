// CÓPIA de character.gdshaderinc para os corpos do reality: pele clara menos branca, mais espalhamento
// de luz, brilho da zona T e íris menos acesa. Mude aqui sem afetar o escritório.
// Personagens: um material só para todo mundo. A cor vem do vértice; o tipo de superfície vem do
// UV.x (0 pele, 1 malha, 2 jeans, 3 couro/calçado, 4 cabelo, 5 olho, 6 metal, 7 tecido liso, 8 corpo em
// camadas, 9 pelo curto, 10 rosto pintado aqui, 11 borracha, 12 unha, 13 moletom, 14 elastano) e a
// coordenada do padrão vem do UV2 (volta x comprimento, em metros, no corpo em repouso), então a
// trama acompanha o corpo quando ele anima.

// Molhado pela água (Swimmer): quanto e até que altura do corpo, em metros a partir dos pés.
instance uniform float soak = 0.0;
#include "reality_motion.gdshaderinc"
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
uniform sampler2DArray skin_detail : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray skin_relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_relief = false;
float sq(float x) { return x * x; }
uniform float skin_detail_k = 0.8;
instance uniform float skin_layer = -1.0;
// O que muda no rosto durante a cena: (rubor de raiva, vergonha ou bebida; lágrimas; gotas de suor; cansaço)
instance uniform vec4 alive = vec4(0.0);

varying flat int mid;
varying flat int lay;
varying vec4 lt;
varying vec4 lb;
varying vec2 puv;
varying float body_y;
varying flat float translucency;
varying flat float undertone;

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

void vertex() {
	mid = int(UV.x + 0.5);
	float lens = floor(10000.0*UV.x+0.5);
	translucency = floor(lens/64.0)/63.0;
	undertone = mod(lens,64.0)/63.0;
	lay = int(UV.y + 0.5);
	lt = CUSTOM0;
	lb = CUSTOM1;
	puv = UV2;
	// Contrações enviadas pelo animador. A máscara é calculada na
	// posição de repouso, a normal já acompanha a cabeça animada.
	if (mid == 0 && (lay & 4096) != 0 && lt.b > 0.0 && alive.z>=2.0) {
		float smile = mod(floor(alive.z/2.0),32.0)/31.0;
		float furrow = floor(alive.z/64.0)/31.0;
		float cheek = exp(-sq((abs(lb.x)-face_a.x-0.011)/0.018)-sq((lb.y+0.025)/0.014));
		float forehead = exp(-sq(lb.x/0.013)-sq((lb.y-0.020)/0.008));
		VERTEX += NORMAL*lt.b*(cheek*smile*0.0024 + forehead*furrow*0.0012);
	}
	if (lay >= 4096 && lt.b < 0.001 && lt.a > 1.5) {
		// bíceps: o braço dobra com força e o músculo sobe
		float dir = step(3.5, lt.a);
		float fr = floor(body_height / 64.0);
		float fl = floor((body_height - fr * 64.0) / 4.0);
		VERTEX += NORMAL * (lt.a - 2.0 - 2.0 * dir) * mix(fl, fr, dir) / 15.0 * 0.0135;
	}
	// Projeção suave do centro dos lábios, além da aproximação por IK.
	float mouth_code = floor(max(0.0,coast.x-3.0)/256.0);
	if (mid == 19) {
		float lift = mod(floor(mouth_code/16.0),16.0)/15.0;
		float tip = smoothstep(-0.044,-0.012,lb.z)*(1.0-smoothstep(0.005,0.021,abs(lb.x)));
		VERTEX += NORMAL*0.0038*tip*lift;
	}
	if (mid == 0 && (lay & 4096) != 0) {
		float seal = mod(mouth_code,16.0)/15.0;
		float center = 1.0-smoothstep(0.003,max(0.014,face_a.z),abs(lb.x));
		VERTEX += NORMAL*(0.0026*seal*center*smoothstep(0.08,0.93,lt.g));
		VERTEX += settle(lb.xyz,NORMAL,bh());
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
	// Só tecidos usam dobras. Pele, olhos, metal e cabelo não pagam essas duas amostras.
	float fold = 0.0;
	if (m == 1 || m == 2 || m == 7 || m == 13 || m == 14) {
		fold = vnoise(vec2(uv.x * 7.0, uv.y * 16.0)) + 0.5 * vnoise(vec2(uv.x * 15.0 + 3.1, uv.y * 31.0));
	}
	if (m == 0) {
		// pele: tom que varia de leve, poros e linhas finas só de perto, brilho suave
		float tone = vnoise(uv * 7.0);
		vec4 tx = dtx(tex_pele, uv, vec2(0.06), dx, dy);
		c *= 0.965 + 0.05 * tone;
		// Poros são micro-relevo, não manchas escuras ou escamas. Preserva o tom escolhido.
		apply_tx(tx, 0.155, 0.105, 0.042, c, dn);
		// segunda escala, mais fina: poro e linha da pele em close
		float micro = clamp(1.0 - fw * 900.0, 0.0, 1.0);
		if (micro > 0.0) {
			vec4 tx2 = dtx(tex_pele, uv + vec2(0.013, 0.007), vec2(0.021), dx, dy);
			dn += (tx2.rg * 2.0 - 1.0) * 0.13 * micro;
			c *= 1.0 - 0.05 * micro * (1.0 - tx2.b);
		}
		rough = 0.56 - 0.055 * tone + 0.09 * (1.0 - tx.b);
		spec = 0.32 * mix(0.8, 1.0, tx.b);
		rim = 0.06;
	} else if (m == 1) {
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
	} else if (m == 4) {
		// cabelo: fios ao longo do comprimento
		// mechas largas suaves + fios finos (somem de longe)
		float sweep = vnoise(uv*vec2(39.0,14.0));
		vec2 flow = uv+vec2(0.0029*sweep+0.0012*sin(uv.y*175.0+uv.x*63.0),0.0);
		vec4 tx = dtx(tex_cabelo, flow, vec2(0.074,0.16), dx, dy);
		float s3 = vnoise(vec2(flow.x * 99.0, uv.y * 12.0));
		float curl = vnoise(vec2(flow.x * 1630.0, uv.y * 80.0));
		c *= 0.72 + 0.26 * s3 + 0.19*(curl-0.5)*fd(1980.0,fw);
		c += vec3(0.009,0.007,0.006)*(0.56+s3);
		apply_tx(tx, 0.43, 0.34, 0.22, c, dn);
		// Mechas com brilho largo; cavidades não esmagam cabelos castanhos em preto.
		rough = 0.62 + 0.12 * (1.0 - tx.b);
		spec = 0.24;
		h = s3 * 0.086;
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
		float r = length(uv);
		// Um filtro de meio pixel preserva a pupila quando o rosto encolhe.
		float aa = clamp(fw * 0.54, 0.01, 0.29);
		// Estrias radiais, colarete quente e anel limbar. O filtro usa o
		// raio em pixels e preserva a cor da íris mesmo à distância.
		float ring = 1.0 - smoothstep(0.46 - aa, 0.46 + aa, r);
		// A pupila dilata com a reação de rubor e o esforço físico.
		float radius = mix(0.114,0.267,lb.r) + 0.028*alive.x + 0.015*mod(alive.z,2.0);
		float pupil = 1.0 - smoothstep(radius - aa, radius + aa, r);
		float close = 1.0 - smoothstep(0.055, 0.26, fw);
		vec3 iris = c * 0.82 + vec3(0.021,0.016,0.011);
		if (close > 0.0 && ring > 0.0) {
			float angle = atan(uv.y, uv.x + 1e-6);
			float strand = vnoise(vec2(angle * 24.0, r * 6.0));
			float curl = vnoise(vec2(angle * 9.0, r * 17.0 + strand));
			float detail = (strand - 0.5) * 1.25 + (curl - 0.5) * 0.82;
			float collar = 1.0 - smoothstep(0.014,0.053,abs(r - radius - 0.047 - 0.067*curl));
			// Fibras radiais ondulam em torno do colarete. Os pontos
			// pigmentados têm frequência menor e somem a meia distância.
			float fiber = vnoise(vec2(58.0*angle+curl*2.4,7.5*r+strand));
			float seed = vnoise(uv*41.0+face_g.a*13.2);
			float point = smoothstep(0.66,0.92,seed)*smoothstep(0.53,0.95,curl);
			detail += (0.73*(fiber-0.5)-0.61*point)*(1.0-smoothstep(0.026,0.10,fw));
			float rim_band = smoothstep(0.34-aa,0.41+aa,r);
			iris *= (1.0 + close * detail * 0.78) * (1.0 - rim_band * 0.41);
			iris += vec3(0.028,0.021,0.014) * close * (1.0-rim_band) * (1.0-smoothstep(-0.31,0.04,uv.y));
			iris += vec3(0.076,0.039,0.011) * lt.b * close * collar;
		}
		// A íris é mais clara embaixo. A pálpebra faz sombra em cima.
		iris *= 0.93 - mix(0.16,0.76,lt.g) * smoothstep(0.31 - aa, 0.46 + aa, r);
		iris *= 1.18 - 0.66 * smoothstep(-0.30,0.20,uv.y);
		float corner = smoothstep(0.47,1.23,abs(uv.x));
		float canthus = smoothstep(0.60,1.15,-uv.x*lb.a);
		vec3 sclera = mix(vec3(0.42,0.392,0.35),vec3(0.24,0.14,0.11),corner);
		sclera *= mix(0.53,1.25,lb.g)*vec3(1.02,1.08,1.17);
		sclera *= 1.0 - vec3(0.08,0.29,0.32)*canthus;
		float veins = vnoise(vec2(uv.x*5.0,uv.y*23.0+sin(uv.x*15.0)));
		sclera *= 1.0 - vec3(0.04,0.22,0.17)*corner*close*smoothstep(0.60,0.85,veins);
		sclera *= 1.0 - 0.30 * smoothstep(0.06,0.53,abs(uv.y));
		vec3 col = mix(sclera,iris,ring);
		col = mix(col,vec3(0.003,0.002,0.003),pupil);
		col *= 1.0 - 0.49 * smoothstep(-0.11,0.32,uv.y);
		// A margem úmida entre os cílios e a córnea reflete a luz.
		float tear = 1.0-smoothstep(0.008,0.052+aa,abs(uv.y+0.307-0.34*uv.x*uv.x));
		col += vec3(0.043,0.052,0.067)*tear*close*(0.25+lb.b);
		c = col;
		rough = mix(0.29,0.143,ring);
		spec = 0.28;
	} else if (m == 18 || m == 19) {
		float deep = smoothstep(-0.031,-0.006,lb.z);
		float shade = (0.25+0.66*deep)*(1.0-0.46*smoothstep(0.015,0.036,abs(lb.x)));
		float near = 1.0-smoothstep(0.0006,0.0025,fw);
		float fine = vnoise(uv*vec2(720.0,470.0))-0.5;
		if (m == 18) {
			// Esmalte quente na raiz, translúcido na margem incisal.
			float edge = 1.0-smoothstep(0.002,0.009,abs(lb.y));
			float root = smoothstep(0.006,0.015,abs(lb.y));
			c *= mix(vec3(0.90,0.77,0.59),vec3(1.0,0.99,1.01),1.0-root);
			c *= shade*(0.92+0.07*edge+0.052*near*fine);
			rough = 0.27 + 0.12*root;
			spec = 0.34;
			h = 0.002*fine*near;
		} else {
			float crease = exp(-sq(lb.x/0.0017))*(1.0-smoothstep(-0.031,-0.019,lb.z));
			c *= shade*(1.0-0.24*crease+0.23*near*fine);
			rough = 0.31+0.10*fine;
			spec = 0.39;
			h = 0.015*near*fine-0.026*crease;
		}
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
			float crease = exp(-sq((dl - crv) / 1.1)) * inr * step(0.5, face_j.z);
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
		float bow = 1.0 + 0.22 * exp(-sq((ax - 0.03) / 0.022)) - 0.2 * exp(-sq(ax / 0.013));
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
	float burn = clamp(waterline() - 3.0, 0.0, 1.0);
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
	if (alive.z >= 2.0 && px < 0.004) {
		float smile = mod(floor(alive.z/2.0),32.0)/31.0;
		float furrow = floor(alive.z/64.0)/31.0;
		float strength = (1.0-smoothstep(0.00075,0.004,px))*face;
		float wave = 0.00072*sin(local.x*89.0+face_g.a*6.5);
		float groove = abs(p.x - 0.0049 - 0.11*(p.y-0.02) + wave);
		float frown = exp(-sq(groove/0.00145)-sq((p.y-0.021)/0.012))*furrow;
		float lower = abs(eye.y + 0.0094 - 9.7*eye.x*eye.x + wave);
		float squint = exp(-sq(lower/0.00123)-sq((eye.x-0.005)/0.011))*smile;
		vec2 lip = p - vec2(face_a.z,face_a.y);
		float d = abs(lip.x + lip.y*0.34 - 0.0034 + wave);
		float cheek = exp(-sq(d/0.00235)-sq((lip.y-0.012)/0.014))*smile;
		float stress = (frown+squint*0.73+cheek*0.86)*strength;
		c *= 1.0 - stress*vec3(0.18,0.24,0.25);
		h -= 0.018*stress;
	}
	if (alive.x > 0.01) {
		float cheeks = exp(-sq((p.x - 0.041) / 0.021) - sq((p.y + 0.030) / 0.022));
		float nose = exp(-sq(p.x / 0.014) - sq((p.y + 0.034) / 0.018));
		float ears = smoothstep(0.066, 0.076, p.x);
		float brow = 0.35 * exp(-sq(p.x / 0.03) - sq((p.y - 0.03) / 0.018));
		float m = clamp(cheeks + 0.7 * nose + 0.85 * ears + brow, 0.0, 1.0) * (0.75 + 0.5 * vnoise(local.xy * 60.0 + seed));
		// em pele escura o rubor aparece como calor e brilho, quase sem mudar a cor
		float show = mix(0.28, 0.65, smoothstep(0.03, 0.28, lum));
		c *= vec3(1.0) + vec3(0.13, -0.24, -0.20) * m * alive.x * show;
		rough -= 0.05 * m * alive.x;
	}
	if (tired_k() > 0.02) {
		float bag = exp(-sq(eye.x / 0.017) - sq((eye.y + 0.014 - eye.x * eye.x * 9.0) / 0.0075));
		c *= vec3(1.0) - vec3(0.17, 0.25, 0.17) * bag * tired_k();
		c = mix(c, vec3(dot(c, vec3(0.34, 0.5, 0.16))) * vec3(1.05, 1.0, 0.95), 0.12 * tired_k() * face);
	}
	if (alive.y > 0.01) {
		// pálpebra inchada e vermelha, e o rastro molhado que serpenteia pela bochecha
		float rim = exp(-sq(eye.x / 0.019) - sq(eye.y / 0.0125));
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
	if (mod(alive.z,2.0) > 0.01 && px < 0.003) {
		float area = smoothstep(0.018, 0.035, p.y) + exp(-sq(p.x / 0.02) - sq((p.y - face_a.y - 0.012) / 0.007)) + smoothstep(0.05, 0.062, p.x) * 0.7;
		for (int k = 0; k < 2; k++) {
			vec2 q = local.xy * (230.0 + 170.0 * float(k)) + seed * 5.0;
			vec2 id = floor(q);
			vec2 o = vec2(hash12(id), hash12(id + 2.2)) * 0.6 + 0.2;
			float sz = 0.10 + 0.17 * hash12(id + 9.1);
			float d = length((fract(q) - o) * vec2(1.0, 0.8));
			float bead = (1.0 - smoothstep(sz * 0.7, sz, d)) * step(1.0 - 0.46 * mod(alive.z,2.0), hash12(id + 5.5)) * clamp(area, 0.0, 1.0) * face;
			rough = mix(rough, 0.07, bead);
			spec = mix(spec, 0.6, bead);
			h += 0.16 * bead * sqrt(max(0.0, 1.0 - sq(d / max(sz, 0.01))));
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
		float area = exp(-sq(p.x / 0.050) - sq((p.y + 0.026) / 0.026)) + 0.35 * exp(-sq(p.x / 0.05) - sq((p.y - 0.045) / 0.03));
		float dots = 0.0;
		for (int k = 0; k < 3; k++) {
			float f = 210.0 + 135.0 * float(k);
			vec2 q = local.xy * f + seed * 11.0 + float(k) * 7.7;
			vec2 id = floor(q);
			vec2 o = vec2(hash12(id), hash12(id + 1.9)) * 0.6 + 0.2;
			float s = 0.10 + 0.16 * hash12(id + 4.4);
			dots += step(1.02 - 0.72 * fr, hash12(id + 2.7)) * (1.0 - smoothstep(s * 0.35, s, length(fract(q) - o))) * (0.45 + 0.55 * hash12(id + 6.1));
		}
		c *= vec3(1.0) - vec3(0.27, 0.40, 0.48) * clamp(dots, 0.0, 1.0) * area * fine * (0.5 + 0.7 * fr);
	}
	// olheira funda, arroxeada
	float bag = exp(-sq(eye.x / 0.016) - sq((eye.y + 0.0145 - eye.x * eye.x * 9.0) / 0.0065));
	c *= vec3(1.0) - vec3(0.20, 0.29, 0.20) * bag * face_d.z * face;
	// rugas: testa, entre as sobrancelhas, pé de galinha e bigode chinês
	float wr = face_d.w;
	if (wr > 0.01) {
		float wave = 0.0016 * sin(local.x * 105.0 + seed * 9.0);
		float fh = pow(0.5 + 0.5 * sin((p.y + wave) * 760.0), 10.0) * smoothstep(0.040, 0.052, p.y) * (1.0 - smoothstep(0.072, 0.088, p.y)) * (1.0 - smoothstep(0.026, 0.046, p.x));
		float gl = exp(-sq((p.x - 0.0062) / 0.0011)) * smoothstep(0.016, 0.024, p.y) * (1.0 - smoothstep(0.034, 0.042, p.y));
		vec2 cr = eye - vec2(0.0185, 0.0);
		float ang = atan(cr.y, cr.x);
		float cf = pow(0.5 + 0.5 * cos(ang * 9.0), 14.0) * smoothstep(0.001, 0.005, cr.x) * (1.0 - smoothstep(0.010, 0.019, cr.x));
		float na = exp(-sq((mp.x + mp.y * 0.55 - 1.10) / 0.055)) * smoothstep(-0.15, 0.15, mp.y) * (1.0 - smoothstep(0.75, 1.05, mp.y));
		float w = clamp(fh * 0.8 + gl + cf * 0.9 + na * 1.1, 0.0, 1.0) * wr * mix(0.35, 1.0, fine);
		c *= vec3(1.0) - vec3(0.20, 0.25, 0.27) * w;
		h -= 0.075 * w;
	}
	// vermelhidão com espinhas pequenas
	float red = face_e.x;
	if (red > 0.01) {
		float area = exp(-sq((p.x - 0.036) / 0.021) - sq((p.y + 0.040) / 0.024)) + 0.5 * exp(-sq(p.x / 0.012) - sq((p.y + 0.040) / 0.014)) + 0.4 * exp(-sq(p.x / 0.03) - sq((p.y + 0.098) / 0.014));
		c *= vec3(1.0) + vec3(0.07, -0.17, -0.14) * area * red * (0.6 + 0.8 * vnoise(local.xy * 140.0));
		vec2 q = local.xy * 88.0 + seed * 23.0;
		vec2 id = floor(q);
		vec2 o = vec2(hash12(id), hash12(id + 7.0)) * 0.6 + 0.2;
		float sp = step(1.0 - 0.30 * red, hash12(id + 3.3)) * (1.0 - smoothstep(0.03, 0.17, length(fract(q) - o))) * area;
		c *= vec3(1.0) - vec3(0.02, 0.33, 0.30) * sp;
		h += 0.10 * sp * fine;
	}
	float oil = face_e.y;
	float tz = exp(-sq(p.x / 0.024)) * (smoothstep(-0.055, -0.03, p.y)) + 0.35 * exp(-sq((p.x - 0.040) / 0.016) - sq((p.y + 0.024) / 0.016));
	rough = clamp(rough - 0.20 * oil * tz * face, 0.26, 0.85);
	// contorno: sombra embaixo das maçãs e da mandíbula, luz no alto
	float ct = face_f.y;
	if (ct > 0.01) {
		float sh = exp(-pow((p.y + 0.050 - (p.x - 0.045) * 0.62) / 0.0075, 2.0)) * smoothstep(0.026, 0.040, p.x);
		float hi = exp(-pow((p.y + 0.024 - (p.x - 0.040) * 0.45) / 0.0068, 2.0)) * smoothstep(0.026, 0.036, p.x) * (1.0 - smoothstep(0.056, 0.066, p.x)) + exp(-sq(p.x / 0.0032)) * smoothstep(-0.034, -0.02, p.y) * (1.0 - smoothstep(0.0, 0.012, p.y));
		c *= vec3(1.0) - vec3(0.20, 0.26, 0.28) * sh * ct;
		c *= 1.0 + 0.20 * hi * ct;
		rough -= 0.13 * hi * ct;
	}
	// blush
	vec3 bl = pow(max(face_b.rgb, vec3(0.0)), vec3(2.2));
	float bk = exp(-sq((p.x - 0.042) / 0.0165) - pow((p.y + 0.031 - (p.x - 0.042) * 0.4) / 0.0125, 2.0));
	c = mix(c, c * mix(vec3(1.0), bl * 1.9 + 0.12, 0.85), bk * face_b.a * 0.41);
	// sombra: do cílio até perto da sobrancelha, mais forte no canto de fora
	vec3 sc = pow(max(face_c.rgb, vec3(0.0)), vec3(2.2));
	float up = smoothstep(0.002, 0.007, eye.y + 0.012 * sq(abs(eye.x) / 0.02));
	float sk = up * (1.0 - smoothstep(0.011, 0.021, eye.y - 0.10 * max(eye.x, 0.0))) * (1.0 - smoothstep(0.016, 0.026, abs(eye.x - 0.002)));
	c = mix(c, mix(sc, c * sc * 2.4, 0.35), sk * face_c.a * (0.62 + 0.38 * smoothstep(-0.01, 0.014, eye.x)) * 0.86);
	rough = mix(rough, 0.44, sk * face_c.a * 0.4);
	// delineado colado na linha dos cílios; o gatinho passa do canto
	float ln = face_f.x;
	if (ln > 0.01) {
		float arc = 0.0068 - 0.0072 * sq(eye.x / 0.0162) + 0.010 * max(eye.x, 0.0) * 0.4;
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

// Coordenadas em metros, na malha de repouso em torno do ponto entre
// os olhos. As marcas acompanham a expressão e o movimento da mandíbula.
// Para o corpo MakeHuman, face_a guarda distância do olho, altura e meia
// largura da boca e idade, face_g guarda cor do cabelo e semente individual.
// A pigmentação é amostrada na posição de repouso. Os poros usam
// o mapa da pele, a distribuição de sangue atravessa as costuras UV.
void complexion(vec3 p, vec4 zones, float px, inout vec3 c, inout float rough, inout float spec, inout float h) {
	float near_k = 1.0-smoothstep(0.0013,0.009,px);
	if (near_k <= 0.0) return;
	float face = zones.b;
	float age = face_a.w;
	vec3 loc = p + vec3(0.037,0.011,0.043)*face_g.a;
	vec2 field = loc.xy + loc.z * vec2(0.61,-0.38);
	float mottled = vnoise(field * 76.0) - 0.5;
	float pigment = vnoise((loc.yz + loc.x * vec2(0.54,0.8))*177.0) - 0.5;
	float blood = (0.68*mottled+0.32*pigment) * near_k;
	float dry = smoothstep(0.025,0.062,abs(p.x)) * face;
	float soft = max(zones.g,clamp(zones.r,0.0,1.0));
	float amount = (1.0 - soft)*near_k;
	vec3 chroma = vec3(0.16,-0.115,-0.156)*blood + vec3(0.067,0.092,0.115)*pigment;
	c *= 1.0 + chroma * amount;
	rough += (mottled*0.092+pigment*0.078+dry*0.025)*amount;
	// Textura irregular de folículos. Desaparece com a distância.
	float detail = (1.0-smoothstep(0.00061,0.0022,px))*amount;
	if (detail>0.001) {
		float dots = vnoise(field*1540.0+pigment*2.0);
		float pore_scale = mix(0.18,1.82,float(lay & 127)/127.0);
		float pores = pore_scale*smoothstep(0.62,0.94,dots)*(0.44+0.56*face);
		c *= 1.0 + detail*((dots-0.5)*0.055-pores*(0.115+age*0.052));
		rough += detail*(0.075*pores+0.042*dry);
		h -= 0.0067*pores*detail;
	}
	if (face > 0.0) {
		float cheek = g2((abs(p.x)-0.045)*43.0,(p.y+0.025)*64.0);
		float lower = g2((abs(p.x)-face_a.x)*51.0,(p.y+0.014)*170.0);
		float forehead = g2(p.x*27.0,(p.y-0.044)*57.0);
		float tzone = g2(p.x*82.0,(p.y+0.014)*28.0)+0.68*forehead;
		float hot = (0.07 + 0.086*alive.x + 0.064*face_g.a) * cheek;
		// Esmalte superficial mais fino na pálpebra, têmpora e abaixo dos
		// olhos. Variação de cor em repouso atravessa as costuras UV.
		float flush = vnoise(field*34.0 + 0.43*pigment);
		float capillary = vnoise(field*403.0 + mottled*7.0);
		float pulse = (0.33*blood + 0.30*(flush-0.5)+0.20*(capillary-0.5))*amount;
		c *= 1.0 + vec3(0.29,-0.18,-0.20)*pulse;
		c *= 1.0 + vec3(0.036,0.012,-0.017)*forehead;
		c *= 1.0 + face*(hot*vec3(0.26,-0.14,-0.10) + lower*vec3(-0.035,-0.04,0.029));
		rough -= 0.082 * tzone * amount * face;
		spec += (0.065*tzone+0.022*cheek)*face;
		// Duas dobras finas interrompidas. O lado da testa e a
		// distância entre sobrancelhas variam conforme o modelo.
		float y = p.y + 2.8*p.x*p.x + 0.0008*mottled + 0.00065*sin(p.x*167.0);
		float crease = min(abs(y-0.038),abs(y-0.046-0.002*face_g.a));
		float line = (1.0-smoothstep(0.00015,0.0012+px,crease))*forehead*age*detail;
		c *= 1.0-0.21*line;
		h -= 0.006*line;
	}
}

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
	c *= vec3(1.0) - vec3(0.095, 0.14, 0.13) * socket - vec3(0.09, 0.12, 0.08) * bag * (0.45 + age);
	c *= 1.0 - 0.17 * lid - 0.052 * brow;
	float arch_y = eye.y - 0.019 + eye.x*eye.x*8.4;
	float fine_hair = 1.0-smoothstep(0.00052,0.0019,px);
	float slope = mix(0.29,1.8,smoothstep(-0.018,0.021,eye.x));
	vec2 hair_uv = vec2((p.x-slope*arch_y)*1690.0,arch_y*186.0);
	float hairs = vnoise(hair_uv+vnoise(hair_uv*0.16)*1.35);
	c *= 1.0 - vec3(0.31,0.40,0.49)*brow*fine_hair*smoothstep(0.42,0.79,hairs);
	h += 0.009*brow*fine_hair*(hairs-0.5);
	float lash_y = eye.y-0.0067+28.5*sq(eye.x);
	float lash_base = exp(-sq(lash_y/0.0013))*(1.0-smoothstep(0.010,0.0167,abs(eye.x)));
	c *= 1.0-0.21*lash_base*face;
	float brow_depth = g2((eye.x-0.002)/0.019,(eye.y-0.017+eye.x*eye.x*9.0)/0.005);
	c *= 1.0 - face * brow_depth * 0.112;
	float under = g2((eye.x-0.001)/0.013,(eye.y+0.0085-eye.x*eye.x*9.5)/0.0012);
	rough -= 0.125 * under * face;
	c += c * vec3(0.155,0.093,0.070) * under * face;
	float plane = g2(p.x/0.012,(p.y+0.029)/0.021);
	c *= vec3(1.0) + vec3(0.036,-0.038,-0.047)*plane*face;
	// Transição de planos entre têmpora, bochecha, órbita e filtro labial.
	float temple = smoothstep(0.043,0.076,p.x) * g2(0.0,p.y/0.051);
	float hollow = g2((p.x-0.052)/0.023,(p.y+0.057-(p.x-0.045)*0.64)/0.016);
	float arch = g2((eye.x-0.002)/0.022,(eye.y-0.014+eye.x*eye.x*9.0)/0.006);
	float trough = g2(p.x/0.0038,(p.y-face_a.y-0.016)/0.006);
	c *= 1.0 - face*(temple*0.17+hollow*0.16+trough*0.15-arch*0.11);
	c *= vec3(1.0) + vec3(-0.07,0.006,0.062)*face*temple;
	// Pequenos sulcos verticais seguem o lábio quando a boca abre.
	float furrow = vnoise(vec2(local.x*1450.0 + 3.0*local.x/max(face_a.z,0.01),p.y*97.0));
	float ridges = (furrow-0.5)*lip*(1.0-smoothstep(0.00035,0.0017,px));
	float wet = smoothstep(0.45,0.78,furrow)*lip*lower_lip;
	c *= 1.0 + 0.196*ridges;
	float folded = exp(-sq((p.y-face_a.y)/0.00165))*(1.0-smoothstep(0.46,1.1,p.x/max(face_a.z,0.012)));
	c *= 1.0-0.34*folded*lip;
	c += sqrt(max(c,vec3(0.0)))*vec3(0.019,0.011,0.008)*wet;
	float local_close = 1.0-smoothstep(0.0004,0.0027,px);
	// Relevo fino dos lábios e cor que se dissolve nas bordas.
	c *= 1.0 + vec3(0.066,0.078,0.057)*wet*local_close;
	h += 0.009*ridges;
	// Sombra de contato da asa do nariz e do queixo. Usa a largura
	// real da boca para não deslocar os contornos com genes diferentes.
	float width = max(face_a.z, 0.016);
	vec2 mp = vec2(p.x/width,(p.y-face_a.y)/width);
	float chin = 1.0 - smoothstep(0.0, 0.52, length(vec2(mp.x * 0.46,mp.y + 0.68)));
	float corner = 1.0 - smoothstep(0.08, 0.41, length(mp - vec2(0.95,0.02)));
	float crease = abs(mp.x + mp.y*0.55 - 0.98);
	float fold = (1.0 - smoothstep(0.015,0.235,crease)) * smoothstep(0.02,0.39,mp.y) * (1.0-smoothstep(0.69,1.17,mp.y));
	float wing = 1.0 - smoothstep(0.0,0.39,length((mp - vec2(0.41,0.87))*vec2(0.78,1.3)));
	c *= 1.0 - face * (0.13*chin + 0.16*corner + fold*(0.041 + 0.137*age) + 0.135*wing);
	c *= vec3(1.0) + vec3(0.043, -0.048, -0.038) * (blush * (0.68 + 0.62 * seed) + nose * 0.48);
	c *= 1.0 - 0.14 * lip * (1.0 - lower_lip);
	rough = clamp(rough + 0.08 * blush + 0.045 * age - 0.115 * nose, 0.37, 0.79);
	rough = mix(rough, 0.57 - 0.107 * lower_lip, lip);
	spec = mix(spec,0.30+lower_lip*0.119,lip);
	rough -= wet*local_close*0.067;
	// Pinta e sardas variam por pessoa. Some antes de ficar subpixel.
	float fine = 1.0 - smoothstep(0.0007, 0.0032, px);
	if (face * fine > 0.001) {
		vec2 cell = local.xy * 195.0 + seed * 14.0;
		vec2 tile = floor(cell);
		vec2 center = vec2(hash12(tile), hash12(tile + 1.33)) * 0.66 + 0.17;
		float spot = 1.0 - smoothstep(0.045, 0.16, length(fract(cell) - center));
		float freckles = step(0.72, hash12(tile + seed)) * spot * fine * (blush + 0.45 * nose);
		c *= vec3(1.0) - vec3(0.24, 0.31, 0.39) * freckles * smoothstep(0.22, 0.69, seed);
		// Pequenas rugas de expressão laterais nos rostos maduros.
		float outer = smoothstep(0.01, 0.017, eye.x) * (1.0 - smoothstep(0.018, 0.033, eye.x));
		float crease = abs(eye.y + (0.34 + seed * 0.1) * eye.x - 0.003);
		float line = (1.0 - smoothstep(0.00025, 0.001, crease)) * outer * age * fine;
		c *= 1.0 - line * 0.23;
		h -= line * 0.029;
	}
	float beard = clamp(mask.r, 0.0, 1.0);
	if (beard > 0.001) {
		float direction = (local.y - face_a.y) / max(face_a.z, 0.012);
		vec2 tangent_uv = vec2(local.x * (1.0 + 0.17 * clamp(direction, -1.0, 1.0)), local.y);
		float cluster = vnoise(tangent_uv*vec2(199.0,97.0)+seed);
		float lock = vnoise(tangent_uv * vec2(925.0, 234.0) + seed + cluster*2.1);
		float grain = mix(0.5, lock, fine);
		float depth = smoothstep(0.11, 0.98, beard + (grain - 0.5) * 0.36);
		float roots = smoothstep(0.58,0.87,vnoise(tangent_uv*975.0+seed))*fine;
		c *= 1.0 - 0.22*roots*beard;
		vec3 color = pow(face_g.rgb * 0.92, vec3(2.2)) + vec3(0.009, 0.006, 0.004);
		// Mechas acompanham a curvatura do queixo. Evita blocos de cor no maxilar.
		float strand = 0.5;
		if (fine > 0.0) {
			vec2 dir = tangent_uv * vec2(1170.0, 204.0);
			strand = mix(0.5, vnoise(dir + vec2(lock * 1.8,seed)), fine);
		}
		color *= 0.35 + 0.53 * grain + 0.92 * strand;
		color += vec3(0.014,0.012,0.009)*(grain+strand)*cluster;
		c = mix(c, color, (0.76 + 0.09*cluster) * depth);
		h += ((grain - 0.5) * 0.05 + (strand - 0.5)*0.021) * beard;
		rough = mix(rough, 0.76, beard);
		spec = mix(spec, 0.23, beard);
	}
}

#include "reality_dermis.gdshaderinc"

void fragment() {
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
		c = pattern(lay & 31, puv, max(0.1, lb.r>4.0 ? lb.r-4.0 : lb.r), c, pow(max(lt.rgb, vec3(0.0)), vec3(2.2)), fw, bh());
	}
	if ((lay & 8192) != 0 && edge < 0.022 * bh()) {
		// Cinto de couro justo no cós. A calça não pode atravessar o cinto ao dobrar o quadril.
		m = 3;
		c = vec3(0.038, 0.021, 0.013);
		float stitch = abs(abs(edge / bh() - 0.011) - 0.008);
		c *= 1.0 + 0.55 * (1.0 - smoothstep(0.0004, 0.001, stitch)) * fd(850.0, fw);
	}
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
		c *= 1.0 - 0.35 * exp(-sq((yr - lb.a - 0.0025) / 0.0009)) * fd(900.0, fw);
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.004, yr + 0.002)) * so;
	}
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
		float edge_noise = vnoise(vec2(puv.x*1780.0+1.7*sin(puv.y*186.0), puv.y*55.0));
		float root = 1.0-smoothstep(0.0,0.027,lt.a);
		// A implantação possui fios espaçados. Conservar o tom da pele
		// entre eles evita uma faixa escura cortando a testa.
		c *= 1.0 - root*(0.045 + 0.16*edge_noise);
		float velvet = vnoise(vec2(puv.x*813.0,puv.y*74.0));
		c *= mix(1.0,0.88+0.23*velvet,fd(1190.0,fw));
		if (lt.a < -lb.r * clamp(fn * 1.35 + 0.77*(edge_noise-0.5) - 0.18, -0.25, 1.35)) {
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
	vec2 base_uv = puv;
	if (m == 5) {
		// A íris fica atrás da córnea: ao olhar de lado ela anda um pouco (paralaxe).
		base_uv += clamp((NORMAL.xy - VIEW.xy) * 0.075, vec2(-0.05), vec2(0.05)) * (1.0 - smoothstep(0.0, 0.52, length(puv)));
	}
	surf(m, base_uv, fw, pdx, pdy, c, rough, spec, h, rim, dn);
	if ((lay & 4096) != 0 && m == 0 && skin_layer >= 0.0) {
		vec2 suv = puv / 1.9;
		vec4 sd = texture(skin_detail, vec3(suv.x, 1.0 - suv.y, skin_layer));
		vec3 ratio = pow(max(sd.rgb * 2.0, vec3(0.0)), vec3(2.2));
		// As camadas de pele têm exposição diferente. Limite o ganho
		// nos destaques para reter pigmento nas testas e nas bochechas.
		vec3 tone = mix(vec3(1.0), clamp(ratio,vec3(0.26),vec3(1.58)), skin_detail_k * (1.0 - smoothstep(0.02, 0.05, fw)));
		c *= mix(vec3(1.0), tone, 0.89) * vec3(0.968,0.943,0.93);
		// pele clara de quem vive no sol: menos porcelana, mais sangue por baixo
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c *= mix(vec3(1.0), vec3(0.91, 0.837, 0.787), smoothstep(0.22, 0.62, lum));
		// Frêmitos abaixo de um pixel devem desaparecer sem formar manchas.
		float grain = sd.a - 0.5;
		if (has_relief) {
			vec2 uv_d = vec2(1.0,-1.0) / 1.9;
			float micro = textureGrad(skin_relief, vec3(suv.x,1.0-suv.y,skin_layer), pdx*uv_d, pdy*uv_d).r - 0.502;
			float near_skin = 1.0 - smoothstep(0.0009,0.004,fw);
			grain = mix(grain, micro, near_skin);
			c *= 1.0 + micro * 0.44 * near_skin;
		}
		grain *= mix(0.33,1.67,float(lay & 127)/127.0);
		h += grain * 0.027 * fade;
		rough -= grain * 0.22 * fade;
		skin_body(suv, fw / 1.9, c);
		complexion(lb.xyz,lt,face_px,c,rough,spec,h);
		tan_skin(lb.xyz, c, rough);
		body_marks(lb.xyz,face_px,c,rough,h);
		tattoo(face_h, suv, fw, c);
		tattoo(face_i, suv, fw, c);
		tattoo(face_j, suv, fw, c);
		tattoo(face_k, suv, fw, c);
		if (lt.b + lt.r > 0.001 && face_px < 0.02) {
			skin_zones(lb, lt, face_px, c, rough, spec, h);
			creator_face(lb, lt, face_px, c, rough, spec, h);
			alive_face(lb, lt, face_px, c, rough, spec, h);
			if (lt.r > 0.001) {
				vec4 hair = dtx(tex_cabelo, puv, vec2(0.02, 0.035), pdx, pdy);
				apply_tx(hair, 0.32 * lt.r, 0.39 * lt.r, 0.17 * lt.r, c, dn);
			}
		}
	}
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
	// Tensão e compressão de tecido no espaço da peça (UV em metros).
	// Vincos mais curtos perto da barra. Sombra de cavidade e brilho de fibra
	// desaparecem gradualmente com a distância para não cintilar na TV.
	if (m == 1 || m == 2 || m == 7 || m == 13 || m == 14) {
		float close = 1.0 - smoothstep(0.0035,0.019,fw);
		float lint = vnoise(puv*vec2(12.0, 28.0)) - 0.5;
		float bend = vnoise(puv*vec2(7.4, 10.5)) - 0.5;
		float tension = 1.0 - smoothstep(0.016,0.14,abs(edge));
		float ridge = sin(puv.y*89.0 + 7.5*bend + 0.83*sin(29.0*puv.x));
		float fold = pow(max(ridge,0.0), 4.0) - 0.21;
		float amount = close * (0.26 + tension*0.74) * (0.82 + lint);
		float thread = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
		h += 0.28 * fold * amount;
		c *= 0.975 + 0.102*lint + 0.096*bend - 0.19*fold*amount;
		c += vec3(0.013,0.015,0.018) * thread;
		rough = clamp(rough + lint * 0.086 - thread * 0.08, 0.23, 0.97);
	}
	// Bordado sobre forro opaco. O fio segue a distância à borda do
	// molde e some gradualmente antes de ficar menor que um pixel.
	if (shell && lb.r>4.0 && (m==14 || m==1 || m==7)) {
		float scale = max(0.00013, fw);
		float seam = 1.0-smoothstep(0.014,0.019,edge);
		float u = dot(puv,vec2(0.73,0.68))*385.0;
		float loop = abs(edge - 0.0085 - 0.0042*cos(u));
		float loop2 = abs(edge - 0.0085 + 0.0042*cos(u));
		float strand = 1.0-smoothstep(0.00034,0.00076+scale,min(loop,loop2));
		float line = 1.0-smoothstep(0.00035,0.00097+scale,abs(edge-0.002));
		float lace = seam*max(strand,line)*(1.0-smoothstep(0.001,0.006,fw));
		c = mix(c,c*1.48+vec3(0.068,0.053,0.037),lace*0.70);
		h += lace*0.13;
		rough = mix(rough,0.36,lace);
	}
	// A trama ainda existe no mip, mas o relevo subpixel deve desaparecer à distância.
	dn *= 1.0 - smoothstep(0.0015, 0.014, fw);
	if (mid == 10) {
		face_paint(lt.xyz, hpx, c, rough, spec, h);
	}
	if (m == 5) {
		// Reflexo da janela na superfície da córnea. A posição depende
		// da curvatura e da visão, enquanto a íris acompanha o olhar.
		vec2 reflection = reflect(-VIEW, NORMAL).xy;
		vec2 light = abs(reflection - vec2(-0.265, 0.164));
		float filter_width = clamp(fw * 0.8, 0.019, 0.22);
		float window = 1.0 - smoothstep(-filter_width,filter_width,max(light.x-0.092,light.y-0.066));
		float secondary = 1.0 - smoothstep(0.055-filter_width,0.055+filter_width,length(reflection-vec2(0.42,0.082)));
		float sheen = 1.0 - smoothstep(0.0,0.42,length(light));
		// o brilho desenhado fica fraco: quem acende o olho é a luz da cena na córnea lisa
		float sky = smoothstep(-0.19,0.31,reflection.y)*(1.0-smoothstep(0.39,0.68,reflection.y));
		EMISSION = vec3(0.83,0.91,1.0)*(window*0.93 + secondary*0.40 + sheen*0.093 + sky*0.05)*lb.b*1.56
			*(1.0 - smoothstep(0.13,0.45,fw));
		float dot_glint = 1.0-smoothstep(0.017,0.057+filter_width,length(puv-vec2(-0.112,0.139)));
		float margin = exp(-sq((puv.y+0.24-0.27*puv.x*puv.x)/0.031));
		EMISSION += vec3(0.85,0.927,1.0)*(0.92*dot_glint+0.087*margin)*lb.b*(1.0-smoothstep(0.082,0.42,fw));
		CLEARCOAT = 0.17+0.21*lb.b;
		CLEARCOAT_ROUGHNESS = 0.16;
		// lacrimejando, a parte branca avermelha e o olho brilha mais
		c = mix(c, c * vec3(1.12, 0.74, 0.70), 0.6 * alive.y * smoothstep(0.45, 0.8, length(puv)));
		rough = mix(rough, 0.06, 0.6 * alive.y);
	}
	if (m == 18 || m == 19) {
		if (OUTPUT_IS_SRGB) {c = pow(max(c,vec3(0.0)),vec3(0.55));}
		CLEARCOAT = 0.18;
		CLEARCOAT_ROUGHNESS = 0.24;
	}
	if (m == 6) {
		METALLIC = 0.8;
	}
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
	if ((mid == 8 || shell) && (m == 1 || m == 2 || m == 7 || m == 13 || m == 14)) {
		// barra: dobra do tecido um pouco mais escura e levantada, com a linha da costura
		float hem = 1.0 - smoothstep(0.008, 0.0125, edge);
		float stitch = (1.0 - smoothstep(0.0006, 0.0014, abs(edge - 0.0115))) * fd(900.0, fw);
		c *= 1.0 - 0.1 * hem - 0.22 * stitch;
		h += hem * 0.6 - stitch * 0.5;
	}
#ifdef WEAR
	if (!FRONT_FACING) {
		// avesso da peça
		NORMAL = -NORMAL;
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
		rough = max(rough, mix(0.44, 0.07, clamp(alive.y + mod(alive.z,2.0), 0.0, 1.0)));
	}
	float soak_h = waterline();
	float sw = (m == 4 || m == 15 ? damp_hair() : mod(soak, 2.0)) * (1.0 - smoothstep(soak_h - 0.04, soak_h + 0.06, body_y));
	if (sw > 0.001) {
		bool cloth = m == 1 || m == 2 || m == 7 || m == 13 || m == 14;
		c *= mix(1.0, cloth ? 0.5 : ((m == 4 || m == 15) ? 0.7 : 0.94), sw);
		rough = mix(rough, cloth ? 0.55 : (m == 0 ? 0.38 : 0.22), sw);
		spec = mix(spec, m == 0 ? 0.37 : 0.6, sw);
		if (m == 0 && fw < 0.004) {
			// gotas soltas e filetes que escorrem pelo corpo
			for (int k = 0; k < 2; k++) {
				vec2 gq = puv * (150.0 + 130.0 * float(k)) * vec2(1.0, 0.62);
				vec2 gi = floor(gq);
				vec2 go = vec2(hash12(gi + 1.3), hash12(gi + 7.9)) * 0.6 + 0.2;
				float gs = 0.09 + 0.20 * hash12(gi + 4.1);
				float gd = length((fract(gq) - go) * vec2(1.0, 0.7));
				float bead = (1.0 - smoothstep(gs * 0.7, gs, gd)) * step(1.0 - 0.5 * sw, hash12(gi + 11.0)) * (1.0 - fw / 0.004);
				rough = mix(rough, 0.19, bead);
				h += 0.14 * bead * sqrt(max(0.0, 1.0 - sq(gd / gs)));
			}
		}
	}
	if (m == 0 && (lay & 4096) != 0) {
		float film = perspiration(lb.xyz,face_px,sw,TIME,c,h);
		// Direção da luz da casa em espaço de câmera. O lóbulo especular
		// ainda é iluminado pelas luzes reais e recebe a sombra do cenário.
		float sun = floor(coast.z/65536.0)/255.0;
		float orient = 0.0;
		if (sun > 0.0) {
			float alt = mod(floor(coast.z/256.0),256.0)/255.0;
			float az = (mod(coast.z,256.0)/255.0-0.5)*6.2831853;
			vec2 flat_dir = vec2(sin(az),cos(az))*sqrt(max(0.0,1.0-alt*alt));
			vec3 ray = mat3(VIEW_MATRIX)*vec3(flat_dir.x,alt,flat_dir.y);
			orient = max(0.0,dot(NORMAL,ray))*sun;
			c *= 1.0+orient*vec3(0.050,0.013,-0.015);
		}
		spec = mix(spec,0.39+0.05*orient,film);
		rough = mix(rough,0.235,film);
		CLEARCOAT = (0.065+0.20*orient)*film;
		CLEARCOAT_ROUGHNESS = 0.39-0.12*film;
	}
	float foam_k = floor(mod(soak,32.0)*0.5+0.001)/10.0;
	if (foam_k > 0.05 && m == 0) {
		// espuma: ilhas de bolha que escorrem devagar, mais no peito, ombro e braço
		vec3 q = lb.xyz;
		vec2 fp = vec2(q.x * 1.3 + q.z, q.y);
		float ilha = vnoise(vec2(fp.x * 13.0, fp.y * 9.0 + TIME * 0.22)) * 0.65 + vnoise(vec2(fp.x * 31.0, fp.y * 24.0 + TIME * 0.35)) * 0.35;
		// A espuma se concentra nos braços e escorre pelo tronco.
		// As coordenadas de repouso separam a face mesmo com a mão no alto.
		float arm = smoothstep(0.10,0.19,abs(q.x));
		float below_neck = 1.0-smoothstep(-0.19,-0.105,q.y);
		float torso = smoothstep(-0.98,-0.43,q.y);
		float wash = max(arm*0.96,below_neck*torso*0.65);
		float film = wash*foam_k*(1.0-clamp(lt.b,0.0,1.0));
		float flecks = vnoise(fp*86.0+vec2(0.0,TIME*0.56));
		float fm = smoothstep(0.82,1.00,ilha+0.36*film+0.13*(flecks-0.5));
		fm *= min(1.0,2.1*film)*(0.50+0.34*flecks);
		vec2 bq = fp * 240.0;
		vec2 bi = floor(bq);
		float bolha = 1.0 - smoothstep(0.2, 0.5, length(fract(bq) - 0.5 - 0.25 * (vec2(hash12(bi), hash12(bi + 3.7)) - 0.5)));
		c = mix(c, vec3(0.90, 0.93, 0.96) * (0.88 + 0.12 * bolha), fm);
		rough = mix(rough, 0.42, fm);
		spec = mix(spec, 0.5, fm);
		h += fm * (0.35 + 0.30 * bolha * clamp(1.0 - fw * 500.0, 0.0, 1.0));
	}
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
	vec3 nb = abs(det) * NORMAL - grad * (m == 0 ? 0.005 : 0.012);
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
			TANGENT = normalize(tt);
			BINORMAL = normalize(bb);
			ANISOTROPY = 0.28;
		}
	}
	if (m == 0) {
		float hairy = clamp(lt.r, 0.0, 1.0) * float((lay & 4096) != 0);
		// A luz atravessa a orelha muito mais que a zona T. Reduz a
		// dispersão junto aos cílios para conservar a dobra da pálpebra.
		float face_skin = clamp(lt.b,0.0,1.0);
		if ((lay & 4096) != 0) {
			// Visibilidade hemisférica calculada na topologia MakeHuman.
			// A luz indireta tinge cavidades de vermelho sem apagar detalhes.
			float cavity = 1.0 - clamp(COLOR.a,0.0,1.0);
			// Rebate da gola e do peito. Suaviza a linha sob a mandíbula
			// sem clarear cavidades da boca, narinas ou cabelo.
			float throat = smoothstep(0.078,0.113,-lb.y)*(1.0-smoothstep(0.146,0.232,-lb.y));
			cavity *= 1.0 - 0.61*throat;
			c *= 1.0 + 0.088*throat;
			float blood = cavity * (0.4 + 0.60*translucency);
			float shade = clamp(0.15 + 0.62*cavity + 0.51*(1.0 - dot(NORMAL,VIEW)),0.0,1.0);
			c *= 1.0 + vec3(0.56,0.074,-0.65)*(undertone-0.5)*shade;
			AO = 1.0 - 0.66*cavity;
			AO_LIGHT_AFFECT = 0.43;
			c *= 1.0 - vec3(0.48,0.52,0.50)*cavity + vec3(0.19,-0.07,-0.07)*blood;
			spec *= 1.0 - 0.56*cavity;
			rough += 0.13*cavity;
		}
		float lid_mask = clamp(lt.a,0.0,1.0) * face_skin;
		rough = max(rough, (0.46 - 0.115*lt.g - 0.13*alive.x) * face_skin);
		spec *= 1.0 - 0.115*face_skin;
		SSS_STRENGTH = (0.32 - 0.106*face_skin - 0.078*lid_mask) * (1.0 - hairy)*mix(0.19,1.95,translucency);
	}
	// A compatibilidade do Godot calcula luz sobre cores sRGB. Os mapas
	// de detalhe e pigmentos acima, em ambos os caminhos, estão em linear.
	if (m == 0) {
		float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec3 warm = vec3(1.0, 0.45, 0.29);
		BACKLIGHT = min(c, vec3(0.51)) * warm * (0.11 + 0.27 * side) * mix(0.18,2.0,translucency);
		if ((lay & 4096) != 0) {
			float lateral = smoothstep(0.054,0.076,abs(lb.x))*(1.0-smoothstep(0.005,0.033,lb.y));
			float ears = lateral * smoothstep(-0.115,-0.092,lb.z) * (1.0-smoothstep(-0.064,-0.045,lb.z));
			float scattering = translucency * (0.07 + 0.22*side + 0.22*ears);
			c += sqrt(max(c,vec3(0.0)))*vec3(0.092,0.050,0.033)*scattering;
			BACKLIGHT += ears*translucency*vec3(0.23,0.065,0.029);
			// A zona T e o lábio úmido recebem reflexos largos. Este termo
			// é ligado à normal e reduzido quando o rosto fica distante.
			float reflectance = clamp(0.86-rough,0.0,0.6);
			float shine = max(dot(normalize(NORMAL),normalize(VIEW+vec3(-0.24,0.44,0.02))),0.0);
			float pearl = pow(shine,29.0)*reflectance*(1.0-smoothstep(0.002,0.009,face_px));
			c += vec3(0.041,0.036,0.032)*pearl*lt.b*(1.0-lt.r);
		}
		c *= 1.0 + 0.125 * side;
		// Reflexo difuso dos pelos finos e passagem de luz nas bordas.
		c += (vec3(0.015,0.009,0.007)+0.047*sqrt(max(c,vec3(0.0))))*side;
		rough += 0.09*side;
		if (OUTPUT_IS_SRGB) {
			// Aproxima a dispersão ausente no OpenGL sem achatar os volumes.
			float deep = 1.0 - smoothstep(0.024, 0.24, c.g);
			vec3 albedo = pow(max(c, vec3(0.0)), vec3(0.545 - 0.069 * deep));
			c = albedo * (0.96 - 0.256 * smoothstep(0.22, 0.83, albedo.g));
			c *= mix(vec3(1.0),vec3(1.08,0.998,0.954),deep);
			spec *= 0.81 + 0.24 * deep;
		} else {
			// Em linear, rebote amplo sobre pele nas zonas de sombra.
			BACKLIGHT *= 1.16;
			c *= 1.0 + 0.115 * (1.0 - smoothstep(0.0,0.22,c.g));
		}
	} else if (m == 1 || m == 2 || m == 7 || m == 13 || m == 14) {
		if (OUTPUT_IS_SRGB) {
			vec3 dyed = pow(max(c, vec3(0.0)),vec3(0.61));
			float bright = max(max(c.r,c.g),c.b);
			c = mix(c, dyed * 0.835, 1.0 - smoothstep(0.18,0.74,bright));
			// O tecido claro conserva as dobras no renderizador sem HDR.
			float high = dot(c, vec3(0.25, 0.60, 0.15));
			c /= 1.0 + 0.83 * max(high - 0.20, 0.0);
			spec *= 1.0 - 0.36 * smoothstep(0.3, 0.96, high);
		}
	} else if (m == 4 || m == 15) {
		c = c / (1.0+0.56*c);
		if (OUTPUT_IS_SRGB) {
			float area = float((lay & 1024) != 0);
			c = (0.74+0.095*area)*pow(max(c,vec3(0.0)),vec3(0.578-0.087*area));
		}
	} else if (OUTPUT_IS_SRGB && (m == 5 || m == 9 || m == 12)) {
		c = pow(max(c, vec3(0.0)), vec3(m == 9 ? 0.53 : 0.59)) * 0.895;
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	SPECULAR = clamp(spec, 0.0, 1.0);
}
