// Camisa e calção de basquete. O desenho corre pela volta do corpo: u é a distância até a costura lateral, em metros,
// negativa para a frente e positiva para as costas. Assim a mesma faixa passa de um lado para o outro sem quebrar.
// 0 tira canelada dos dois lados da axila, 1 duas faixas em curva, 2 lisa com debrum fino, 3 barra em onda, 4 lateral cheia
uniform int basq = 2;

float basq_faixa(float d, float meia, float s) {
	return 1.0 - smoothstep(meia - s, meia + s, abs(d));
}

// Ribana de verdade: cordões na horizontal, com o fundo de cada sulco mais escuro.
vec3 basq_ribana(vec3 cor, float y, float s, float onde, inout float height) {
	float perto = 1.0 - smoothstep(0.0011, 0.0034, s);
	float cordao = 0.5 + 0.5 * cos(y * TAU / 0.0046);
	height += 0.00055 * cordao * onde * perto;
	return cor * (1.0 - 0.26 * (1.0 - cordao) * perto - 0.05 * (1.0 - perto));
}

vec3 basket_panels(vec3 c, bool bottom, float s, inout float height) {
	float x = c0.x * 0.19;
	float volta = abs(atan(x, c0.y - 0.004));
	float u = (volta - PI * 0.5) * 0.150;
	float t = c1.z;
	float y = t * torso_m;
	float perna = clamp(c1.y / max(bot_leg, 0.05), 0.0, 1.0);
	float barra = (bot_leg - c1.y) * limbs_m;
	// a lateral para na cava, e na perna só existe do lado de fora
	float fora = bottom ? smoothstep(0.080, 0.092, abs(x)) : 1.0 - smoothstep(0.790, 0.800, t);
	vec3 liso = c;
	float relevo = height;
	if (basq == 0) {
		float w = bottom ? 0.047 + 0.016 * perna : 0.046 + 0.020 * smoothstep(0.62, 0.12, t);
		float vao = 1.0 - smoothstep(-s, s, abs(u) - w);
		c = mix(c, bottom ? bot_col2 : top_col3, vao);
		if (!bottom) {
			// o verde da axila desce em cunha e o azul toma a barra
			float cunha = smoothstep(-s, s, (0.40 - t) * torso_m - 0.9 * abs(u) + 0.03);
			c = mix(c, top_col2, vao * cunha);
			c = mix(c, top_col, vao * stitch((0.40 - t) * torso_m - 0.9 * abs(u) + 0.03, 0.0016, s));
		}
		float tira = basq_faixa(abs(u) - w, 0.0105, s);
		c = mix(c, basq_ribana(top_col2, bottom ? c1.y * limbs_m : y, s, tira, height), tira);
		float bordo = stitch(abs(abs(u) - w) - 0.0118, 0.0006, s);
		c *= 1.0 - 0.34 * bordo;
		height += 0.0005 * tira;
	} else if (basq == 1) {
		float desce = clamp((0.70 - t) / 0.62, 0.0, 1.0);
		float centro = bottom ? 0.004 : 0.004 + 0.095 * pow(desce, 2.1);
		float meia = bottom ? 0.0125 : 0.0085 + 0.0050 * desce;
		float vao = bottom ? 0.020 : 0.015 + 0.007 * desce;
		float faixas = max(basq_faixa(u - centro - vao, meia, s), basq_faixa(u - centro + vao, meia, s));
		c = mix(c, bottom ? bot_col2 : top_col2, faixas);
		float costura = stitch(u - centro, 0.0007, s);
		c *= 1.0 - 0.26 * costura;
		height -= 0.0004 * costura;
	} else if (basq == 2) {
		if (bottom) {
			// painel estreito no cós que se abre em curva e acompanha a barra
			float abre = 0.014 + 0.058 * pow(perna, 3.0) + 0.09 * smoothstep(0.030, 0.0, barra);
			float d = abs(u) - abre;
			float painel = max(1.0 - smoothstep(-s, s, d), 1.0 - smoothstep(-s, s, barra - 0.020));
			c = mix(c, bot_col2, painel);
			c *= 1.0 - 0.24 * stitch(d + 0.003, 0.0006, s) * (1.0 - smoothstep(0.02, 0.03, 0.05 - barra));
		} else {
			float costura = stitch(abs(u) - 0.040, 0.0007, s);
			c *= 1.0 - 0.22 * costura;
			height -= 0.0004 * costura;
			// recorte estreito debaixo do braço
			float d = abs(u) - 0.030 * smoothstep(0.30, 0.74, t);
			c = mix(c, top_col2, (1.0 - smoothstep(-s, s, d)) * smoothstep(0.30, 0.34, t));
		}
	} else if (basq == 3) {
		float onda;
		if (bottom) {
			onda = 0.030 + 0.055 * smoothstep(-0.9, 1.0, c0.x) + 0.012 * sin(c0.x * 4.0) - barra;
		} else {
			onda = (0.235 + 0.150 * smoothstep(-1.0, 1.0, c0.x) + 0.030 * sin(c0.x * 3.2 + 0.6) - t) * torso_m;
		}
		c = mix(c, bottom ? bot_col2 : top_col2, smoothstep(-s, s, onda));
		c = mix(c, top_col3, stitch(onda + 0.010, 0.0032, s));
	} else {
		float w = bottom ? 0.034 + 0.026 * perna * perna : 0.040 + 0.010 * cos(t * 9.0);
		float d = abs(u) - w;
		float painel = 1.0 - smoothstep(-s, s, d);
		c = mix(c, bottom ? bot_col2 : top_col2, painel);
		c = mix(c, top_col3, basq_faixa(d - 0.0045, 0.0045, s));
		c = mix(c, bottom ? bot_col2 : top_col2, basq_faixa(d - 0.0145, 0.0022, s));
		height += 0.0005 * basq_faixa(d - 0.0045, 0.0050, s);
		if (bottom) {
			c = mix(c, top_col3, stitch(barra - 0.026, 0.0030, s) * (1.0 - painel));
		}
	}
	if (basq != 3) {
		// a barra colorida do calção liso dá a volta na perna inteira
		if (bottom && basq == 2) {
			liso = mix(liso, bot_col2, 1.0 - smoothstep(-s, s, barra - 0.020));
		} else if (bottom && basq == 4) {
			liso = mix(liso, top_col3, stitch(barra - 0.026, 0.0030, s));
		}
		c = mix(liso, c, fora);
		height = mix(relevo, height, fora);
	}
	if (!bottom) {
		// costura do ombro
		float ombro = stitch((t - 0.955) * torso_m - 0.02 * abs(c0.x), 0.0006, s) * step(0.42, abs(c0.x));
		c *= 1.0 - 0.18 * ombro;
	}
	return c;
}

// Debrum largo de ribana, com pesponto duplo e a emenda em V no meio do decote.
vec3 basket_binding(vec3 cor, float d, bool gola_, float s, inout float height) {
	float perto = 1.0 - smoothstep(0.0009, 0.0030, s);
	float cordao = 0.5 + 0.5 * cos(d * TAU / 0.0036);
	height += 0.0004 * cordao * perto;
	cor *= 1.0 - 0.07 * (1.0 - cordao) * perto;
	if (gola_ && c0.y > 0.0 && top_neck.y > 0.4) {
		float emenda = stitch(c0.x * 0.19 - 0.25 * d, 0.0006, s);
		cor *= 1.0 - 0.45 * emenda;
		height -= 0.0006 * emenda;
	}
	return cor;
}
