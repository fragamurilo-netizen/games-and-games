// Costura, bolso, punho, estampa e listra das peças de avatar_tecido.gd. "molde" é o ponto de repouso em escala de uma
// pessoa de 1,75 m (x para o lado, y para cima, z para a frente) e w = quanto do membro já passou (0 raiz, 1 junta do
// meio, 2 ponta; negativo no tronco). Tudo é desenhado por pixel, então vale para qualquer corpo.
varying vec4 molde;
uniform int peca_tipo = 0;               // soma de T_*
uniform vec4 peca_medida = vec4(1.0, 0.8, 0.82, 1.4);   // cós, virilha, barra da camisa, ombro (metros, na mesma escala)
uniform vec4 peca_cor = vec4(1.0);       // rgb da listra e da estampa (linear), a = sorteio 0..1
uniform float eixo_perna = 0.09;

const int T_JEANS = 1;
const int T_CANGURU = 2;
const int T_CARGO = 4;
const int T_BOLSO = 8;
const int T_LISTRA = 16;      // listra lateral esportiva
const int T_ESTAMPA = 32;     // desenho no peito
const int T_CORDAO = 64;      // elástico e cordão no cós
const int T_BICOLOR = 128;    // manga de outra cor (raglã)
const int T_ZIPER = 256;      // jaqueta aberta de cima a baixo no zíper
const int T_RIBANA = 512;     // punho e barra canelados

float traco(float d, float larg, float aa) {
	return 1.0 - smoothstep(larg - aa, larg + aa, abs(d));
}
float caixa(vec2 p, vec2 m, float r) {
	vec2 q = abs(p) - m + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}
// pesponto: pontinhos ao longo de s
float ponto(float d, float s, float aa) {
	return traco(d, 0.0007, aa) * mix(0.72, smoothstep(0.25, 0.40, abs(fract(s * 260.0) - 0.5) * 2.0), clamp(1.4 - aa * 900.0, 0.0, 1.0));
}

void detalhe(float edge, float px, inout vec3 c, inout float rough, inout float h) {
	float aa = max(px * 0.7, 0.0003);
	float perto = clamp(1.4 - px * 330.0, 0.0, 1.0);
	bool perna = molde.w >= 0.0 && peca_medida.x > 0.0 && (peca_tipo & 1024) != 0;
	bool manga = molde.w >= 0.0 && !perna;
	vec3 linha = c * 0.62;
	float lado = abs(molde.x);
	float frente = step(0.0, molde.z);
	if ((peca_tipo & T_BICOLOR) != 0) {
		float raglan = manga ? 1.0 : smoothstep(-aa, aa, lado - 0.075 - (peca_medida.w - molde.y) * 0.55);
		c = mix(c, peca_cor.rgb, raglan);
	}
	if ((peca_tipo & T_RIBANA) != 0) {
		// canelado: 5,5 cm no punho e na barra, 1,8 cm na gola
		float larg = manga ? 0.055 : (molde.y > peca_medida.w - 0.16 ? 0.020 : 0.058);
		float zona = 1.0 - smoothstep(larg - aa, larg + aa, edge);
		float ang = manga ? atan(molde.z, molde.y - peca_medida.w) * 0.5 : molde.x + molde.z * 0.8;
		float nerv = sin((manga ? molde.z + molde.x * 0.2 : ang) * 1150.0);
		h += zona * nerv * 0.30 * perto;
		c *= 1.0 - zona * (0.05 - 0.07 * nerv * perto);
		c *= 1.0 - 0.30 * traco(edge - larg, 0.0012, aa);
		h -= 0.8 * traco(edge - larg, 0.0018, aa) * perto;
	}
	if (perna) {
		float desce = peca_medida.x - molde.y;                   // do cós para baixo
		float fora = lado - eixo_perna;                          // do eixo da perna para fora
		float costura = traco(molde.z + 0.006, 0.0011, aa) * step(0.0, fora);
		float dentro = traco(molde.z + 0.004, 0.0011, aa) * step(fora, 0.0) * step(0.02, molde.w);
		c = mix(c, linha, 0.65 * max(costura, dentro));
		h -= 0.7 * max(costura, dentro) * perto;
		if ((peca_tipo & T_LISTRA) != 0 && fora > 0.0) {
			float s1 = traco(abs(molde.z) - 0.011, 0.0062, aa);
			c = mix(c, peca_cor.rgb, s1);
		}
		// bolso da frente: boca curva
		if ((peca_tipo & T_BOLSO) != 0 && molde.z > -0.01) {
			vec2 q = vec2(lado - (eixo_perna + 0.085), desce - 0.035);
			float d = length(q * vec2(1.0, 0.72)) - 0.062;
			float vale = step(0.030, desce) * step(desce, 0.16);
			c = mix(c, linha * 0.8, 0.75 * traco(d, 0.0013, aa) * vale);
			h -= 1.2 * traco(d, 0.0020, aa) * vale * perto;
			vec3 fio = (peca_tipo & T_JEANS) != 0 ? vec3(0.42, 0.20, 0.055) : linha;
			c = mix(c, fio, 0.8 * (ponto(d - 0.0045, molde.y, aa) + ponto(d - 0.0095, molde.y, aa)) * vale);
		}
		if ((peca_tipo & T_JEANS) != 0) {
			vec3 fio = vec3(0.42, 0.20, 0.055);
			// cós, passantes e botão
			c = mix(c, linha * 0.75, 0.7 * traco(desce - 0.040, 0.0012, aa));
			h -= 0.9 * traco(desce - 0.040, 0.0020, aa) * perto;
			c = mix(c, fio, 0.8 * (ponto(desce - 0.0375, molde.x + molde.z, aa) + ponto(desce - 0.004, molde.x + molde.z, aa)));
			float passa = max(traco(lado - 0.075, 0.0055, aa), traco(lado, 0.0055, aa) * step(molde.z, 0.0)) * step(desce, 0.046);
			h += 0.8 * passa * perto;
			c *= 1.0 - 0.10 * passa;
			float bot = length(vec2(molde.x, desce - 0.020));
			float metal = (1.0 - smoothstep(0.0075 - aa, 0.0075 + aa, bot)) * frente;
			c = mix(c, vec3(0.42, 0.33, 0.20) * (0.8 + 0.4 * smoothstep(0.004, 0.0, bot)), metal);
			rough = mix(rough, 0.32, metal);
			h += 1.4 * metal * perto;
			// braguilha em J
			if (molde.z > 0.0 && desce > 0.040 && desce < 0.19) {
				float j_x = molde.x - 0.030 * (1.0 - smoothstep(0.125, 0.165, desce)) ;
				c = mix(c, fio, 0.8 * (ponto(j_x, molde.y, aa) + ponto(j_x + 0.004, molde.y, aa)) * step(desce, 0.160));
				c = mix(c, linha * 0.7, 0.6 * traco(molde.x, 0.0012, aa));
			}
			// pala e bolsos de trás
			if (molde.z < 0.0 && molde.w < 0.6) {
				float pala = desce - 0.075 - 0.030 * (1.0 - clamp(lado / 0.13, 0.0, 1.0));
				c = mix(c, fio, 0.8 * (ponto(pala, molde.x, aa) + ponto(pala + 0.004, molde.x, aa)));
				vec2 b = vec2(lado - eixo_perna * 0.98, desce - 0.165);
				float bico = caixa(vec2(b.x, b.y), vec2(0.060 - 0.010 * smoothstep(0.0, 0.07, b.y), 0.066 - 0.55 * abs(b.x) * step(0.0, b.y) * 0.4), 0.006);
				c = mix(c, fio, 0.8 * (ponto(bico, molde.y + molde.x, aa) + ponto(bico + 0.005, molde.y + molde.x, aa)));
				h += 0.7 * (1.0 - smoothstep(-0.001, 0.001, bico)) * perto;
			}
			// desgaste: coxa, joelho e barra mais claros; vinco do bolso mais escuro
			float gasto = exp(-pow((molde.w - 0.45) / 0.34, 2.0)) * smoothstep(0.01, 0.07, molde.z) * (1.0 - smoothstep(0.02, 0.07, abs(fora)));
			gasto += 0.6 * exp(-pow((molde.w - 1.02) / 0.12, 2.0)) * smoothstep(0.0, 0.05, molde.z);
			float bigode = 0.5 + 0.5 * sin((desce * 1.0 + abs(fora) * 0.5) * 230.0);
			gasto += 0.35 * bigode * exp(-pow((desce - 0.20) / 0.045, 2.0)) * smoothstep(0.02, 0.06, molde.z);
			c = mix(c, c * 1.55 + vec3(0.020, 0.024, 0.030), 0.75 * clamp(gasto, 0.0, 1.0) * (0.4 + 0.6 * peca_cor.a));
			c *= 1.0 + 0.35 * (1.0 - smoothstep(0.001, 0.010, edge)) * step(0.5, molde.w);
		}
		if ((peca_tipo & T_CARGO) != 0 && fora > 0.0) {
			vec2 b = vec2(molde.z + 0.004, molde.w - 0.60);
			b.y *= 0.42;
			float d = caixa(b, vec2(0.064, 0.082), 0.008);
			float aba = caixa(b + vec2(0.0, 0.066), vec2(0.068, 0.024), 0.006);
			float dentro_b = 1.0 - smoothstep(-0.0015, 0.0015, min(d, aba));
			h += 1.5 * dentro_b * perto;
			c *= 1.0 - 0.45 * traco(min(d, aba), 0.0024, aa);
			c = mix(c, linha, 0.7 * (ponto(d + 0.005, molde.y, aa) + ponto(aba + 0.005, molde.y, aa) + traco(b.x, 0.0010, aa) * step(d, 0.0) * step(0.0, aba)));
			c *= 1.0 - 0.35 * traco(aba, 0.0020, aa) * step(-0.066, b.y);
		}
		if ((peca_tipo & T_CORDAO) != 0) {
			float zona = 1.0 - smoothstep(0.036 - aa, 0.036 + aa, desce);
			h += zona * 0.8 * sin((molde.x + molde.z * 0.9) * 620.0) * perto;
			c *= 1.0 - 0.25 * traco(desce - 0.037, 0.0014, aa);
			if (molde.z > 0.0 && desce > 0.012) {
				float bal = 0.004 * sin(desce * 60.0);
				float fio = max(traco(molde.x - 0.013 - bal - desce * 0.06, 0.0026, aa), traco(molde.x + 0.013 + bal + desce * 0.10, 0.0026, aa)) * step(desce, 0.135);
				c = mix(c, peca_cor.rgb, fio);
				h += 1.6 * fio * perto;
			}
		}
		return;
	}
	// ---------------------------------------------------------------- peça de cima
	float cai = peca_medida.w - molde.y;                         // do ombro para baixo
	if (!manga) {
		float costura = traco(molde.z + 0.012, 0.0010, aa) * step(0.10, lado) * step(0.12, cai);
		c = mix(c, linha, 0.5 * costura);
		h -= 0.5 * costura * perto;
	}
	float cava = traco(lado - 0.168 + 0.018 * smoothstep(0.02, 0.10, cai), 0.0011, aa) * step(-0.05, cai) * step(cai, 0.17);
	if ((peca_tipo & T_BICOLOR) == 0) {
		c = mix(c, linha, 0.45 * cava);
		h -= 0.6 * cava * perto;
	}
	if ((peca_tipo & T_LISTRA) != 0 && manga) {
		float s1 = traco(abs(molde.z) - 0.009, 0.0052, aa) * step(0.0, molde.y - 0.0);
		c = mix(c, peca_cor.rgb, s1 * smoothstep(0.05, 0.10, molde.w));
	}
	if ((peca_tipo & T_CANGURU) != 0 && molde.z > 0.0 && !manga) {
		float sobe = molde.y - peca_medida.z;
		float topo = 0.225;
		float larg = mix(0.150, 0.092, smoothstep(0.075, topo, sobe));
		float d = max(lado - larg, max(sobe - topo, 0.060 - sobe));
		h += 1.2 * (1.0 - smoothstep(-0.0015, 0.0015, d)) * perto;
		c *= 1.0 - 0.45 * traco(d, 0.0022, aa);
		c = mix(c, linha, 0.6 * ponto(d + 0.007, molde.y + molde.x, aa));
	}
	if ((peca_tipo & T_CORDAO) != 0 && molde.z > 0.0 && !manga) {
		float alc = cai - 0.045;
		float fio = max(traco(molde.x - 0.030 - 0.004 * sin(alc * 30.0), 0.0030, aa), traco(molde.x + 0.032 + 0.005 * sin(alc * 26.0), 0.0030, aa)) * step(0.0, alc) * step(alc, 0.155);
		c = mix(c, peca_cor.rgb, fio);
		h += 1.7 * fio * perto;
	}
	if ((peca_tipo & T_ZIPER) != 0 && molde.z > 0.0 && !manga) {
		float dz = abs(molde.x);
		float dentes = traco(dz, 0.0042, aa);
		c = mix(c, mix(vec3(0.05), vec3(0.45, 0.44, 0.42), step(0.5, fract(molde.y * 330.0))), dentes);
		rough = mix(rough, 0.35, dentes);
		c = mix(c, linha, 0.7 * (ponto(dz - 0.0105, molde.y, aa) + ponto(dz - 0.016, molde.y, aa)));
		h += (0.9 * traco(dz - 0.011, 0.006, aa) - 0.6 * dentes) * perto;
	}
	if ((peca_tipo & T_BOLSO) != 0 && molde.z > 0.0 && !manga) {
		vec2 b = vec2(molde.x - 0.082, cai - 0.175);
		float d = caixa(b, vec2(0.046, 0.052 - 0.18 * abs(b.x) * step(0.0, b.y)), 0.005);
		h += 0.8 * (1.0 - smoothstep(-0.001, 0.001, d)) * perto;
		c = mix(c, linha, 0.7 * (ponto(d + 0.004, molde.x + molde.y, aa) + 0.5 * traco(d, 0.0010, aa)));
	}
	if ((peca_tipo & T_ESTAMPA) != 0 && molde.z > 0.0 && !manga) {
		// desenhos próprios, sem marca: sol em faixas, arco, onda, tipografia em blocos, montanha
		vec2 q = vec2(molde.x, 0.205 - cai) / 0.105;
		int qual = int(peca_cor.a * 5.999);
		float a2 = max(px / 0.105, 0.004);
		float t = 0.0;
		vec3 tinta = peca_cor.rgb;
		if (qual == 0) {
			float r = length(q);
			t = (1.0 - smoothstep(0.80 - a2, 0.80 + a2, r)) * smoothstep(-a2, a2, abs(fract(q.y * 4.0 - 0.1) - 0.5) - 0.10 - 0.16 * clamp(-q.y, 0.0, 1.0));
			tinta = mix(tinta, vec3(0.75, 0.18, 0.05), 0.5 - 0.5 * q.y);
		} else if (qual == 1) {
			for (int k = 0; k < 4; k++) {
				t = max(t, traco(length(q + vec2(0.0, 0.45)) - 0.35 - 0.20 * float(k), 0.055, a2) * step(-0.45, q.y));
			}
		} else if (qual == 2) {
			for (int k = 0; k < 5; k++) {
				t = max(t, traco(q.y + 0.42 - 0.21 * float(k) - 0.10 * sin(q.x * 6.5 + float(k) * 0.9), 0.042, a2) * step(abs(q.x), 0.85));
			}
		} else if (qual == 3) {
			// palavra em blocos, no peito
			vec2 g = vec2(q.x * 3.3 + 3.0, q.y * 2.6 + 0.4);
			vec2 id = floor(g);
			vec2 f = fract(g);
			if (id.y == 0.0 && id.x >= 0.0 && id.x < 6.0) {
				float n = fract(sin(id.x * 12.9 + 4.1) * 437.5);
				t = step(0.10, f.x) * step(f.x, 0.90) * step(0.06, f.y) * step(f.y, 0.94);
				float furo = n < 0.33 ? step(0.34, f.x) * step(f.x, 0.66) * step(0.30, f.y) * step(f.y, 0.70) : (n < 0.66 ? step(0.38, f.x) * step(0.36, f.y) * step(f.y, 0.64) : step(0.34, f.x) * step(f.x, 0.66) * step(0.42, f.y));
				t *= 1.0 - furo;
			}
			t = max(t, traco(q.y + 0.34, 0.022, a2) * step(abs(q.x), 0.88));
		} else if (qual == 4) {
			float m1 = 0.55 - 1.15 * abs(q.x + 0.18);
			float m2 = 0.25 - 0.95 * abs(q.x - 0.38);
			float serra = max(m1, m2);
			t = smoothstep(-a2, a2, serra - q.y) * smoothstep(-a2, a2, q.y + 0.45);
			t *= 1.0 - 0.8 * smoothstep(-a2, a2, q.y - serra + 0.16) * step(0.12, q.y);
			t = max(t, 1.0 - smoothstep(0.13 - a2, 0.13 + a2, length(q - vec2(0.52, 0.52))));
		} else {
			// marca pequena no lado do coração
			vec2 b = vec2(molde.x - 0.075, 0.165 - cai) / 0.020;
			t = max(traco(length(b) - 0.72, 0.16, px / 0.020), 1.0 - smoothstep(0.24, 0.24 + px / 0.020, length(b)));
		}
		// serigrafia gasta: a trama aparece por baixo
		c = mix(c, tinta, 0.90 * t);
		rough = mix(rough, 0.62, 0.6 * t);
	}
}
