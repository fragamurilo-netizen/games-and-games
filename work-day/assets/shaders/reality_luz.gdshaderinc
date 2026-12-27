// Luz que rebate na casa, calculada por tools/reality/luz_assar.py e carregada por house_light.gd.
// Três camadas somadas: céu, sol (duas posições vizinhas do dia) e luminárias, com o brilho de cada
// sala vindo de cv_luz_salas. Fora da casa, ou no jogo do escritório, tudo volta ao ambiente comum.
//
// Uso, na última linha do fragment():  LUZ_DA_CASA
// Estúdio de retrato, editor e palco têm mundo próprio na mesma origem da casa: a câmera deles desliga a
// camada 20 (cull_mask sem o bit 19) e o cálculo é pulado.
global uniform float cv_luz_liga;            // 0 = sem casa carregada
global uniform vec4 cv_luz_origem;           // xyz = canto da grade, w = 1 / célula
global uniform vec3 cv_luz_dims;
global uniform vec3 cv_luz_ceu;
global uniform vec3 cv_luz_sol;
global uniform float cv_luz_hora;            // quanto anda da posição A para a B do sol
global uniform sampler3D cv_luz_ceu_c : filter_linear, repeat_disable;
global uniform sampler3D cv_luz_ceu_d : filter_linear, repeat_disable;
global uniform sampler3D cv_luz_sol_a_c : filter_linear, repeat_disable;
global uniform sampler3D cv_luz_sol_a_d : filter_linear, repeat_disable;
global uniform sampler3D cv_luz_sol_b_c : filter_linear, repeat_disable;
global uniform sampler3D cv_luz_sol_b_d : filter_linear, repeat_disable;
global uniform sampler3D cv_luz_lamp_c : filter_linear, repeat_disable;
global uniform sampler3D cv_luz_lamp_d : filter_linear, repeat_disable;
global uniform sampler2D cv_luz_salas : filter_nearest, repeat_disable;   // rgb = brilho e cor das luminárias da sala, a = quanto elas mandam na luz direta
global uniform sampler2D cv_luz_piso : filter_linear, repeat_disable;     // r = sombra das luminárias no chão, g = oclusão

// Luz de uma camada para quem olha na direção n. d.xyz diz de onde ela vem e o quanto é concentrada.
vec3 luz_lado(vec3 l_c, vec3 l_d, vec3 l_n) {
	float l_m = min(length(l_d) + 1e-4, 0.97);
	float l_q = 0.5 + 0.5 * dot(l_n, normalize(l_d + vec3(1e-5)));
	float l_p = 1.0 + 2.0 * l_m;
	float l_a = (1.0 - l_m) / (1.0 + l_m);
	return l_c * (l_a + (1.0 - l_a) * (l_p + 1.0) * pow(max(l_q, 1e-3), l_p));
}

// O olho e a câmera se acostumam com a cor do ambiente: o rebote guarda a tinta da parede, mas não banha a sala nela.
vec3 luz_neutra(vec3 l_c, float l_k) {
	return mix(vec3(dot(l_c, vec3(0.2126, 0.7152, 0.0722))), l_c, l_k);
}

// p e n em coordenada de mundo; r é o reflexo do olhar. Devolve o quanto a casa manda aqui (0 fora dela).
float luz_casa(vec3 l_p, vec3 l_n, vec3 l_r, float l_aspero, out vec3 l_difusa, out vec3 l_brilho, out float l_lampada, out float l_contato, out float l_dentro) {
	vec3 l_g = (l_p + l_n * 0.15 - cv_luz_origem.xyz) * cv_luz_origem.w;
	vec3 l_uvw = clamp(l_g, vec3(0.5), cv_luz_dims - 0.5) / cv_luz_dims;
	vec2 l_fora = max(-l_g.xz, l_g.xz - cv_luz_dims.xz);
	float l_peso = cv_luz_liga * (1.0 - smoothstep(-3.0, 0.0, max(l_fora.x, l_fora.y))) * (1.0 - smoothstep(24.0, 40.0, l_g.y)) * step(-40.0, l_g.y);
	l_difusa = vec3(0.0);
	l_brilho = vec3(0.0);
	l_lampada = 1.0;
	l_contato = 1.0;
	l_dentro = 0.0;
	if (l_peso <= 0.0) {
		return 0.0;
	}
	vec4 l_sala = texelFetch(cv_luz_salas, ivec2(clamp(floor(l_g.xz * 0.25), vec2(0.0), cv_luz_dims.xz * 0.25 - 1.0)), 0);
	vec3 l_c = texture(cv_luz_ceu_c, l_uvw).rgb;
	l_dentro = 1.0 - smoothstep(0.1, 0.3, l_c.g);       // pouco céu à vista: o reflexo do céu não chega
	l_c *= cv_luz_ceu;
	vec3 l_d = texture(cv_luz_ceu_d, l_uvw).xyz * 2.0 - 1.0;
	l_difusa += luz_lado(l_c, l_d, l_n);
	// o brilho usa a direção mais fechada quanto mais polida a superfície
	float l_fecha = mix(1.35, 1.0, l_aspero);
	l_brilho += luz_lado(l_c, l_d * l_fecha, l_r);
	if (cv_luz_sol.r + cv_luz_sol.g + cv_luz_sol.b > 0.001) {
		l_c = luz_neutra(mix(texture(cv_luz_sol_a_c, l_uvw).rgb, texture(cv_luz_sol_b_c, l_uvw).rgb, cv_luz_hora), 0.82) * cv_luz_sol;
		l_d = mix(texture(cv_luz_sol_a_d, l_uvw).xyz, texture(cv_luz_sol_b_d, l_uvw).xyz, cv_luz_hora) * 2.0 - 1.0;
		l_difusa += luz_lado(l_c, l_d, l_n);
		l_brilho += luz_lado(l_c, l_d * l_fecha, l_r);
	}
	l_c = luz_neutra(texture(cv_luz_lamp_c, l_uvw).rgb, 0.56) * l_sala.rgb;
	vec4 l_dl = texture(cv_luz_lamp_d, l_uvw);
	l_d = l_dl.xyz * 2.0 - 1.0;
	l_difusa += luz_lado(l_c, l_d, l_n);
	l_brilho += luz_lado(l_c, l_d * l_fecha, l_r);
	float l_v = l_dl.a;
	if (l_p.y < 0.06 && l_p.y > -0.05 && l_n.y > 0.8) {      // chão e tapete: sombra e contato calculados a cada 4 cm
		vec2 l_f = texture(cv_luz_piso, (l_p.xz) / vec2(cv_luz_dims.x * 0.25 - 2.0, cv_luz_dims.z * 0.25 - 2.0)).rg;
		l_v = l_f.r;
		l_contato = l_f.g * sqrt(l_f.g);          // encosto do móvel no chão mais firme
	}
	l_lampada = mix(1.0, l_v, l_sala.a * l_peso * clamp(0.65 + 0.35 * l_n.y, 0.0, 1.0));
	l_contato = mix(1.0, l_contato, l_peso);
	return l_peso;
}

// Metal: a grade só guarda a luz borrada, e sem contraste ele parece tinta cinza; forro claro, linha do horizonte
// e chão escuro voltam pelo lado do reflexo, com a mesma média.
// A luz direta das luminárias sem sombra própria é tapada pelo canal de oclusão (AO_LIGHT_AFFECT = 1);
// a luz que rebate já nasce tapada, então é dividida pelo mesmo valor para não escurecer duas vezes.
#define LUZ_DA_CASA { \
	vec3 lc_p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; \
	vec3 lc_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); \
	vec3 lc_r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz); \
	vec3 lc_dif; vec3 lc_bri; float lc_lamp; float lc_cont; float lc_den; \
	float lc_w = 0.0; \
	if ((CAMERA_VISIBLE_LAYERS & 524288u) != 0u) { \
		lc_w = luz_casa(lc_p, lc_n, lc_r, ROUGHNESS, lc_dif, lc_bri, lc_lamp, lc_cont, lc_den); \
	} \
	if (lc_w > 0.0) { \
		if (METALLIC > 0.3) { \
			float lc_forro = smoothstep(0.18, 0.62, lc_r.y); \
			float lc_faixa = smoothstep(-0.16, -0.02, lc_r.y) * (1.0 - smoothstep(0.02, 0.22, lc_r.y)); \
			lc_bri *= mix(1.0, 0.42 + 1.05 * lc_forro + 0.75 * lc_faixa, METALLIC * (1.0 - 0.75 * smoothstep(0.2, 0.75, ROUGHNESS))); \
		} \
		float lc_ao = AO * lc_cont; \
		float lc_dir = max(mix(1.0, AO, AO_LIGHT_AFFECT) * lc_lamp, 0.04); \
		IRRADIANCE = vec4(lc_dif * lc_ao / lc_dir, lc_w); \
		RADIANCE = vec4(lc_bri * lc_ao / lc_dir, lc_w * max(lc_den, smoothstep(0.08, 0.3, ROUGHNESS))); \
		AO = mix(AO, lc_dir, lc_w); \
		AO_LIGHT_AFFECT = mix(AO_LIGHT_AFFECT, 1.0, lc_w); \
	} \
}
