uniform sampler2D meia_perna : filter_linear_mipmap_anisotropic, repeat_enable;   // jersey, fio modelado
uniform sampler2D meia_punho : filter_linear_mipmap_anisotropic, repeat_enable;   // canelado 2 x 2
const float VOLTAS = 25.0;       // repetições da trama em volta da canela: as colunas da máquina não mudam, só esticam

// Tricô de verdade em volta da perna. Punho canelado de elastano, perna em malha lisa, listras com o degrau das
// fileiras e pano que escorrega e junta dobras no tornozelo. altura: relevo em metros. trama: normal do fio e força.
uniform int meia_des = -1;       // desenho da meia escolhido no ateliê; −1 = o do esporte
void meia(inout vec3 c, inout float rough, inout float skin, vec3 pos, inout float altura, inout vec4 trama, inout vec2 uv) {
	float ds = c1.w < -0.5 ? 1.0 : (c1.y - (1.0 - sock)) * limbs_m;
	if (ds <= 0.0) {
		// a pele ao lado do punho: aperto do elástico e a sombra da borda
		c *= 1.0 - 0.34 * exp(ds / 0.0028) * step(-0.02, ds);
		return;
	}
	float v = c1.y;
	vec2 osso = v < 0.5 ? mix(vec2(eixo_perna.x, leg_axis_x.x), vec2(eixo_perna.y, leg_axis_x.y), v * 2.0)
		: mix(vec2(eixo_perna.y, leg_axis_x.y), vec2(eixo_perna.z, leg_axis_x.z), min(v * 2.0 - 1.0, 1.0));
	vec2 lado = vec2(c0.y - osso.x, abs(c0.x) * ombro_m - osso.y);
	float volta = atan(-lado.y, -lado.x) / 6.28318;       // a emenda fica na face de dentro, atrás
	uv = vec2(volta * VOLTAS, ds * 70.0);
	vec2 gx = dFdx(uv), gy = dFdy(uv);
	gx.x -= VOLTAS * round(gx.x / VOLTAS);
	gy.x -= VOLTAS * round(gy.x / VOLTAS);
	float px = max(length(dFdx(pos)), length(dFdy(pos)));
	float alto_punho = mix(0.032, 0.046, smoothstep(0.2, 0.4, sock));
	float punho = 1.0 - smoothstep(alto_punho - 0.0008, alto_punho + 0.0008, ds);
	vec4 liso = textureGrad(meia_perna, uv, gx, gy);
	vec4 cane = textureGrad(meia_punho, uv, gx, gy);
	vec4 fio = mix(liso, cane, punho);
	// listras de jacquard: a cor só muda no fim de uma fileira de laçadas
	float fileira = floor(ds * 70.0 * 26.0) / (70.0 * 26.0);
	float dl = mix(fileira, ds, smoothstep(0.0003, 0.0010, px));
	float aa = max(px * 0.7, 0.00012);
	float pin = abs(dl - alto_punho - 0.016);
	float faixa = (1.0 - smoothstep(0.0045 - aa, 0.0045 + aa, pin)) + (1.0 - smoothstep(0.0016 - aa, 0.0016 + aa, abs(pin - 0.0095)));
	if (meia_des < 0) {
		c = mix(sock_col, trim_col, faixa * smoothstep(0.14, 0.2, sock));
	} else {
		c = sock_col;
		float alto = max(0.0, dl - alto_punho);
		float listra = 0.0;
		if (meia_des >= 1 && meia_des <= 3) {
			for (int i = 0; i < meia_des; i++) {
				listra = max(listra, 1.0 - smoothstep(0.0058 - aa, 0.0058 + aa, abs(alto - 0.018 - 0.021 * float(i))));
			}
		} else if (meia_des == 4) {
			float f = abs(fract(alto / 0.052) - 0.5) * 0.052;
			listra = 1.0 - smoothstep(0.013 - aa, 0.013 + aa, f);
		} else if (meia_des == 5) {
			listra = smoothstep(0.42 * sock * limbs_m - aa, 0.42 * sock * limbs_m + aa, dl);
		} else if (meia_des == 6) {
			listra = max(punho, smoothstep(0.90, 0.905, v + (c1.w < -0.5 ? 1.0 : 0.0)));
		}
		c = mix(c, trim_col, listra);
	}
	// entre as laçadas aparece o avesso, mais escuro; na panturrilha o fio estica e clareia
	float perto = 1.0 - smoothstep(0.0008, 0.0034, px);
	c *= mix(0.92, 0.30 + 0.78 * fio.a, 0.35 + 0.65 * perto);
	float estica = gomo(v, 0.655, 0.10);
	c = mix(c, c * 0.90 + 0.05, 0.5 * estica * (1.0 - punho));
	// dobras: o pano sobra acima do calçado e atrás do tornozelo
	float sobra = smoothstep(0.76, 0.90, v) * (1.0 - punho) * (1.0 - smoothstep(0.975, 1.0, v));
	float ang = volta * 6.28318;
	float onda = ds * 205.0 + 0.9 * sin(ang + 0.7) + 0.55 * sin(2.0 * ang + ds * 31.0);
	float dobra_ = pow(0.5 + 0.5 * cos(onda), 1.7) * (0.55 + 0.45 * sin(ang * 1.5 + ds * 60.0));
	c *= 1.0 - 0.20 * sobra * (1.0 - dobra_) * (0.5 + 0.5 * sin(ang + 2.0));
	// borda dobrada do punho, com o elástico marcado
	float borda = 1.0 - smoothstep(0.0016, 0.0044, ds);
	float emenda = exp(-pow((ds - alto_punho) / 0.0011, 2.0));
	c *= 1.0 - 0.16 * emenda;
	altura = 0.0014 * sobra * dobra_ + 0.0011 * punho + 0.0009 * borda - 0.0006 * emenda;
	trama = vec4(fio.rgb, 0.85 * perto);
	rough = 0.93;
	skin = 0.0;
}

// Acabamento das peças coladas à pele. Posições do molde em metros,
// antes de dobrar a mão e girar a cabeça.
void accessories(inout vec3 c, inout float rough, inout float skin, float scalp_mask) {
	if (cap > 0.5 && c0.w > 0.5) {
		float y = (c1.z - eye_t) * torso_m;
		float edge = y - mix(0.014, 0.042, smoothstep(0.02, 0.095, c0.y));
		if (scalp_mask > 0.35 || edge > 0.0) {
			float lip = 1.0 - smoothstep(0.002, 0.005, abs(edge - 0.005));
			float seam = 1.0 - smoothstep(0.001, 0.003, abs(abs(c0.x) * 0.19 - 0.046));
			c = mix(cap_col, trim_col, 0.92 * lip);
			c *= 1.0 - 0.18 * seam;
			rough = 0.34 + 0.08 * lip;
			skin = 0.0;
		}
	}
}

// Ativo apenas enquanto a luva acolchoada está presa à mão respectiva.
uniform bool boxing_left = false;
uniform bool boxing_right = false;

void glove_material(inout vec3 c, inout float rough, inout float skin) {
	if (c1.w > 0.78 && (c0.x > 0.0 ? boxing_left : boxing_right)) {
		discard;
	}
	if (glove > 0.0 && c0.z > 0.5) {
		float along = (c1.x - 1.0 + glove * 0.20) * arm_m;
		// A luva curta do ciclista termina na articulação dos dedos.
		if (along > 0.0 && (glove > 0.5 || (c1.x - 1.0) * arm_m < 0.090)) {
			float strap = 1.0 - smoothstep(0.032, 0.034, along);
			float welt = 1.0 - smoothstep(0.001, 0.0025, abs(along - 0.026));
			float pads = 1.0 - smoothstep(0.004, 0.008, abs(along - 0.058));
			vec3 accent = distance(glove_col, trim_col) > 0.23 ? trim_col : top_col;
			c = mix(glove_col, accent, 0.56 * strap + 0.16 * pads);
			c *= 1.0 - 0.28 * welt;
			rough = 0.49 + 0.22 * strap - 0.10 * pads;
			skin = 0.0;
		}
	}
}
