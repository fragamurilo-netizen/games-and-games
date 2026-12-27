// Personagens: um material só para todo mundo. A cor vem do vértice; o tipo de superfície vem do
// UV.x (0 pele, 1 malha, 2 jeans, 3 couro/calçado, 4 cabelo, 5 olho, 6 metal, 7 tecido liso, 8 corpo em
// camadas, 9 pelo curto, 10 rosto pintado aqui, 11 borracha, 12 unha, 13 moletom, 14 elastano) e a
// coordenada do padrão vem do UV2 (volta x comprimento, em metros, no corpo em repouso), então a
// trama acompanha o corpo quando ele anima.

global uniform float cv_wet;
// Molhado pela água (Swimmer): quanto e até que altura do corpo, em metros a partir dos pés.
instance uniform float soak = 0.0;
#ifdef VIGIADOS
#include "reality_motion.gdshaderinc"
#else
instance uniform float soak_h = 0.0;
#endif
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
uniform float skin_detail_k = 0.8;
instance uniform float skin_layer = -1.0;

varying flat int mid;
varying flat int lay;
varying vec4 lt;
varying vec4 lb;
varying vec2 puv;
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

vec2 uv_foam(vec2 u) {
	return u * 95.0;
}

void vertex() {
	mid = int(UV.x + 0.5);
	lay = int(UV.y + 0.5);
	lt = CUSTOM0;
	lb = CUSTOM1;
	puv = UV2;
	#ifdef VIGIADOS
	if ((lay & 544) == 544) {
		// Saia: pesos das pernas já aplicados pelo esqueleto. A inércia
		// aumenta do cós preso à barra solta e diminui com o tecido molhado.
		if (coast.w > 0.5) {
			vec4 force = unpack_six(coast.w)*2.0-1.0;
			float fall = smoothstep(0.17,1.0,lb.g);
			float free_edge = fall*(1.0-0.46*clamp(mod(soak,2.0),0.0,1.0));
			float fold = sin(22.0*lb.b+11.0*lb.a+4.2*lb.g);
			vec2 drag = cloth_pull(soak);
			float lateral = dot(drag,vec2(lb.a,-lb.b));
			VERTEX.xz -= (drag*0.034 + vec2(lb.a,-lb.b)*lateral*0.21)*free_edge;
			VERTEX.y += free_edge*(0.013*dot(drag,drag)+0.016*lateral*fold);
			VERTEX.x -= force.z*free_edge*0.012;
			VERTEX.z -= force.w*free_edge*0.012;
			VERTEX.y += free_edge*(0.007*abs(force.z)+0.005*force.w*fold);
			VERTEX += NORMAL*free_edge*0.0038*fold*force.y;
		}
	} else if (mid == 14 && (lay & 512) != 0) {
		VERTEX += settle(lb.gba,NORMAL,mod(body_height,4.0));
	}
#endif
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
		float r = length(uv);
		// Um filtro de meio pixel preserva a pupila quando o rosto encolhe.
		float aa = clamp(fw * 0.48, 0.01, 0.29);
		// Estrias radiais, colarete quente e anel limbar. O filtro usa o
		// raio em pixels e preserva a cor da íris mesmo à distância.
		float ring = 1.0 - smoothstep(0.46 - aa, 0.46 + aa, r);
		float pupil = 1.0 - smoothstep(0.20 - aa, 0.20 + aa, r);
		float close = 1.0 - smoothstep(0.055, 0.26, fw);
		vec3 iris = c;
		if (close > 0.0 && ring > 0.0) {
			float angle = atan(uv.y, uv.x + 1e-6);
			float strand = vnoise(vec2(angle * 24.0, r * 6.0));
			float curl = vnoise(vec2(angle * 9.0, r * 17.0 + strand));
			float detail = (strand - 0.5) * 1.25 + (curl - 0.5) * 0.82;
			float collar = 1.0 - smoothstep(0.014,0.068,abs(r - 0.26 - 0.044 * curl));
			iris *= 1.0 + close * detail;
			iris += vec3(0.035,0.014,0.003) * close * collar;
		}
		// A íris é mais clara embaixo. A pálpebra faz sombra em cima.
		iris *= 1.04 - 0.62 * smoothstep(0.31 - aa, 0.46 + aa, r);
		iris *= 1.18 - 0.66 * smoothstep(-0.30,0.20,uv.y);
		float corner = smoothstep(0.45,1.0,abs(uv.x));
		vec3 sclera = mix(vec3(0.42,0.392,0.35),vec3(0.24,0.14,0.11),corner);
		sclera *= 1.0 - 0.39 * smoothstep(0.06,0.53,abs(uv.y));
		vec3 col = mix(sclera,iris,ring);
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
	rough = clamp(rough + 0.08 * blush + 0.045 * age - 0.115 * nose, 0.37, 0.79);
	rough = mix(rough, 0.57 - 0.107 * lower_lip, lip);
	spec = mix(spec, 0.31, lip);
	// Pinta e sardas variam por pessoa. Some antes de ficar subpixel.
	float fine = 1.0 - smoothstep(0.0007, 0.0032, px);
	if (face * fine > 0.001) {
		vec2 cell = local.xy * 195.0 + seed * 14.0;
		vec2 tile = floor(cell);
		vec2 center = vec2(hash12(tile), hash12(tile + 1.33)) * 0.66 + 0.17;
		float spot = 1.0 - smoothstep(0.045, 0.16, length(fract(cell) - center));
		float freckles = step(0.72, hash12(tile + seed)) * spot * fine * (blush + 0.45 * nose);
		c *= vec3(1.0) - vec3(0.32, 0.45, 0.52) * freckles * smoothstep(0.22, 0.69, seed);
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
		float lock = vnoise(tangent_uv * vec2(490.0, 165.0) + seed);
		float grain = mix(0.5, lock, fine);
		float depth = smoothstep(0.07, 1.055, beard + (grain - 0.5) * 0.69);
		vec3 color = pow(face_g.rgb * 0.92, vec3(2.2)) + vec3(0.009, 0.006, 0.004);
		// Mechas acompanham a curvatura do queixo. Evita blocos de cor no maxilar.
		float strand = 0.5;
		if (fine > 0.0) {
			vec2 dir = tangent_uv * vec2(1170.0, 204.0);
			strand = mix(0.5, vnoise(dir + vec2(lock * 1.8,seed)), fine);
		}
		color *= 0.33 + 0.96 * grain + 0.59 * strand;
		c = mix(c, color, 0.94 * depth);
		h += ((grain - 0.5) * 0.05 + (strand - 0.5)*0.021) * beard;
		rough = mix(rough, 0.76, beard);
		spec = mix(spec, 0.23, beard);
	}
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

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
		c = pattern(lay & 31, puv, max(0.1, lb.r), c, pow(max(lt.rgb, vec3(0.0)), vec3(2.2)), fw, body_height);
	}
	if ((lay & 8192) != 0 && edge < 0.022 * body_height) {
		// Cinto de couro justo no cós. A calça não pode atravessar o cinto ao dobrar o quadril.
		m = 3;
		c = vec3(0.038, 0.021, 0.013);
		float stitch = abs(abs(edge / body_height - 0.011) - 0.008);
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
		c *= 1.0 - 0.35 * exp(-pow((yr - lb.a - 0.0025) / 0.0009, 2.0)) * fd(900.0, fw);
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
#ifdef VIGIADOS
		// raiz esfumada: perto da borda sobram só alguns fios finos, em vez de um recorte
		if (lb.r > 0.003 && fw < 0.004 && lt.a < 0.017) {
			float fio = vnoise(vec2(puv.x * 1500.0, puv.y * 70.0)) * 0.7 + vnoise(vec2(puv.x * 620.0, puv.y * 40.0)) * 0.3;
			if (fio > smoothstep(-lb.r, 0.005, lt.a) + 0.23) {
				discard;
			}
		}
#endif
#ifdef VIGIADOS
		if (lt.a < -lb.r * clamp(fn * 0.77 - 0.15, 0.0, 0.62)) {
#else
		if (lt.a < -lb.r * clamp(fn * 1.25 - 0.1, 0.0, 1.0)) {
#endif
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
	if ((lay & 4096) != 0 && m == 0 && skin_layer >= 0.0) {
		vec2 suv = puv / 1.9;
		vec4 sd = texture(skin_detail, vec3(suv.x, 1.0 - suv.y, skin_layer));
		vec3 ratio = pow(max(sd.rgb * 2.0, vec3(0.0)), vec3(2.2));
		// As camadas de pele têm exposição diferente. Limite o ganho
		// nos destaques para reter pigmento nas testas e nas bochechas.
		vec3 tone = mix(vec3(1.0), clamp(ratio,vec3(0.26),vec3(1.58)), skin_detail_k);
		c *= tone * vec3(0.946,0.921,0.9);
		h += (sd.a - 0.5) * 0.16 * fade;
		rough += (0.5 - sd.a) * 0.15 * fade;
		if (lt.b + lt.r > 0.001 && face_px < 0.02) {
			skin_zones(lb, lt, face_px, c, rough, spec, h);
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
	// A trama ainda existe no mip, mas o relevo subpixel deve desaparecer à distância.
	dn *= 1.0 - smoothstep(0.0015, 0.014, fw);
	if (mid == 10) {
		face_paint(lt.xyz, hpx, c, rough, spec, h);
	}
	if (m == 5) {
		// Reflexo da janela na superfície da córnea. A posição depende
		// da curvatura e da visão, enquanto a íris acompanha o olhar.
		vec2 reflection = reflect(-VIEW, NORMAL).xy;
		vec2 light = abs(reflection - vec2(-0.32, 0.26));
		float filter_width = clamp(fw * 0.8, 0.028, 0.25);
		float window = 1.0 - smoothstep(-filter_width,filter_width,max(light.x-0.127,light.y-0.094));
		float secondary = 1.0 - smoothstep(0.055-filter_width,0.055+filter_width,length(reflection-vec2(0.46,0.13)));
		float sheen = 1.0 - smoothstep(0.0,0.42,length(light));
		EMISSION = vec3(0.82,0.925,1.0)*(window*1.25 + secondary*0.35 + sheen*0.056)
			*(1.0 - smoothstep(0.13,0.45,fw));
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
	rough = mix(rough, 0.25, cv_wet * 0.5);
	// encharcado: tecido escurece e perde o fosco; pele e cabelo brilham; linha d'água suave
	#ifdef VIGIADOS
	float soak_h = waterline();
#endif
	float sw = mod(soak, 2.0) * (1.0 - smoothstep(soak_h - 0.04, soak_h + 0.06, body_y));
#ifdef VIGIADOS
	if (m == 4 || m == 15) {sw = damp_hair();}
	if (shell && (lay & 32) != 0) {
		float angle = atan(lb.a*1.32,lb.b);
		float folds = cos(12.0*angle+0.54*lb.g);
		float weight = smoothstep(0.19,0.82,lb.g);
		c *= 1.0+0.088*folds*weight;
		rough = max(0.36,rough-0.072*weight);
		if (m == 14 && OUTPUT_IS_SRGB) {c = pow(max(c,vec3(0.0)),vec3(0.57));}
	} else if (m == 14 && shell) {
		// Elástico arredondado, costura dupla e trama canelada. A largura
		// aparente da costura é filtrada antes de cair abaixo de um pixel.
		float aa = clamp(fwt, 0.0006, 0.006);
		float piping = 1.0-smoothstep(0.006-aa,0.008+aa,edge);
		float seam = 1.0-smoothstep(0.0004,0.0007+aa,abs(edge-0.008));
		float rib = cos((lb.g + 0.21*lb.a + 0.018*lb.b)*2210.0)*(1.0-smoothstep(0.0006,0.003,face_px));
		float weave = vnoise(puv*vec2(945.0,684.0))-0.5;
		c = mix(c,pow(max(lt.rgb,vec3(0.0)),vec3(2.2)),piping*0.87);
		c *= (1.0+0.08*rib+0.15*weave*fade-0.24*seam);
		float ridge = smoothstep(0.0,0.004,edge)*piping;
		h = 0.066*ridge - 0.020*seam + rib*0.007;
		rough = 0.49 + 0.10*weave - 0.08*piping;
		spec = 0.33+0.08*ridge;
		if (OUTPUT_IS_SRGB) {c = pow(max(c,vec3(0.0)),vec3(0.57));}
	}
	if (OUTPUT_IS_SRGB && (m == 1 || m == 2 || m == 7 || m == 13 || m == 14)) {
		if (m != 14 && shell) {c = pow(max(c,vec3(0.0)),vec3(0.68));}
		float high = dot(c, vec3(0.25, 0.60, 0.15));
		c /= 1.0 + 0.83 * max(high - 0.20, 0.0);
		spec *= 1.0 - 0.36 * smoothstep(0.3, 0.96, high);
	}
	if (m == 4 || m == 15 || m == 9) {
		// As fibras usam a distância ao longo da mecha em repouso. O filtro
		// converge para a média quando os fios ficam menores que um pixel.
		float close = 1.0 - smoothstep(0.00035,0.0024,fw);
		float sweep = vnoise(puv*vec2(44.0,20.0));
		float flow = puv.x+0.003*sweep+0.0009*sin(puv.y*110.0+puv.x*57.0);
		float lock = vnoise(vec2(flow*126.0,puv.y*23.0));
		float thread = 0.34*(vnoise(vec2(flow*1740.0,puv.y*74.0))-0.5);
		float root = (lay & 1024) != 0 ? smoothstep(0.0,0.038,lt.a) : smoothstep(0.0,0.047,abs(puv.y));
		bool ribbon = (lay & 16384)!=0;
		// Mesmo pigmento das camadas de base. O brilho acompanha a direção
		// longitudinal da fibra em vez de desenhar uma faixa em cada tira.
		float bridge = ribbon ? 1.0 : 0.0;
		float micro = vnoise(vec2(flow*2140.0,puv.y*29.0));
		float feature = sin(71.0*puv.y+4.8*lock);
		float glint = pow(clamp(dot(NORMAL,normalize(VIEW+vec3(-0.29,0.5,0.12))),0.0,1.0),5.0);
		float rim_hair = pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),2.0);
		c *= (0.73+0.31*root+0.21*bridge)*(0.81+0.29*lock + close*thread + 0.13*micro);
		c = c/(1.0+0.39*c);
		h *= 0.29;
		float hl = dot(c,vec3(0.3,0.59,0.11));
		c += vec3(0.020,0.017,0.015)*(1.0-0.77*smoothstep(0.0,0.18,hl));
		c += vec3(0.022,0.020,0.017)*(glint+0.48*rim_hair)*(0.88+0.48*micro+feature*0.22);
		if (ribbon && lt.b < 0.5) {
			// Penteado com direção local. Os fios semelhantes se agrupam
			// em mechas, mas a margem se desfaz em intervalos diferentes.
			float delta = max(abs(pdx.x),abs(pdy.x));
			float fine = 1.0-smoothstep(0.00032,0.0021,delta);
			float angle = lt.r*7.1+lt.a+1.35*sin(puv.y*52.0+lt.a);
			float fiber = 0.44*sin(3.0*angle)+0.56*sin(5.0*angle+sin(angle));
			float width = abs(lt.r);
			float end = 1.0-smoothstep(0.0,0.26,lt.g)+smoothstep(0.75,0.96,lt.g);
			float ribbon_edge = smoothstep(0.52,1.0,width);
			if (fine>0.02 && 0.62*fiber+0.66*ribbon_edge+end*0.43 > 1.05+(1.0-fine)*0.52) discard;
			vec3 along = vdx*pdy.x-vdy*pdx.x;
			float span = dot(along,along);
			if (span>1e-20) {
				float angle_to_light = dot(along*inversesqrt(span),normalize(VIEW+vec3(-0.32,0.52,0.15)));
				float band = exp(-15.0*angle_to_light*angle_to_light);
				c += vec3(0.025,0.023,0.021)*band*(0.82+fiber*fine*0.54);
			}
			c *= 0.98 + fine*(fiber*0.195 + sin(angle)*0.086 - ribbon_edge*0.14);
			rough += 0.072*ribbon_edge;
		}
		if (OUTPUT_IS_SRGB) c = pow(max(c,vec3(0.0)),vec3(0.551)) * 0.815;
		rough = clamp(rough - 0.065 - 0.06*close*thread,0.41,0.76);
		spec *= mix(0.66,0.91,smoothstep(0.02,0.30,hl));
		BACKLIGHT = c * 0.17;
	}
#endif
	float foam_k = floor(mod(soak,32.0)*0.5+0.001)/10.0;
	if (foam_k > 0.05 && (m == 4 || m == 15)) {
		// Xampu nas mechas. Preserve a cor da raiz entre as bolhas.
		float fb = vnoise(uv_foam(puv) * 1.0) * 0.6 + vnoise(uv_foam(puv) * 2.7) * 0.4;
#ifdef VIGIADOS
		float fm = 0.74*foam_k*smoothstep(0.82,1.08,fb+0.40*foam_k);
#else
		float fm = smoothstep(1.0 - foam_k, 1.12 - foam_k, fb + 0.25);
#endif
		c = mix(c, vec3(0.90, 0.93, 0.95), fm);
		rough = mix(rough, 0.5, fm);
	}
	if (sw > 0.001) {
		bool cloth = m == 1 || m == 2 || m == 7 || m == 13 || m == 14;
		c *= mix(1.0, cloth ? 0.5 : ((m == 4 || m == 15) ? 0.7 : 0.94), sw);
		rough = mix(rough, cloth ? 0.55 : 0.22, sw);
		spec = mix(spec, 0.6, sw);
#ifdef VIGIADOS
		if (m == 14) {
			c *= (1.0-0.22*sw)/(1.0-0.5*sw);
			rough = mix(rough,0.48,sw);
			spec = mix(spec,0.44,sw);
		}
#endif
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
		if ((m == 4 || m == 9) && dot(tt, tt) > 1e-12 && dot(bb, bb) > 1e-12) {
			// UV degenerada não pode produzir normalize(0) e faíscas na silhueta.
			TANGENT = normalize(tt);
			BINORMAL = normalize(bb);
			ANISOTROPY = 0.28;
		}
	}
	if (m == 0) {
		SSS_STRENGTH = 0.31 * (1.0 - clamp(lt.r, 0.0, 1.0) * float((lay & 4096) != 0));
	}
#ifdef VIGIADOS
	// pano e cabelo pretos de verdade ainda devolvem luz: sem piso a dobra some e vira um buraco
	c = max(c, vec3((m == 4 || m == 15) ? 0.011 : ((m == 1 || m == 2 || m == 7 || m == 13 || m == 14) ? 0.026 : 0.0)));
#endif
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	SPECULAR = clamp(spec, 0.0, 1.0);
	LUZ_DA_CASA
}
