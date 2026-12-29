shader_type sky;
// A posição da lente e o relógio chegam no buffer global. Só o fundo
// visível usa esses valores. A luz indireta amostra a atmosfera da partida.
global uniform vec4 sky_motion;
// Céu das provas ao ar livre. A atmosfera (atm) e as nuvens em volume (nuvens) são calculadas uma vez por
// tools/content/gerar_ceu.py, uma para cada altura do sol; aqui elas giram para o lado do sol da cena e recebem cor.
// atm: u = azimute a partir do sol (0 a 180 graus), v = raiz da altura. nuvens: R luz do sol, G luz do céu, B distância,
// A opacidade; u = volta inteira, v = altura elevada a 1 / 1,6.
uniform sampler2D atm : filter_linear, repeat_disable;
uniform sampler2D nuvens : filter_linear, repeat_enable;
uniform float ganho = 0.5;                  // brilho do céu
uniform vec3 sol_cor : source_color = vec3(1.0, 0.9, 0.76);
uniform float sol_nuvem = 2.4;              // sol nas nuvens
uniform vec3 chao : source_color = vec3(0.30, 0.31, 0.27);     // luz que sobe do chão
uniform float viva = 1.25;                  // saturação do azul
uniform float cirros = 0.5;
uniform float luz = 1.0;                    // reforço da luz ambiente com sol baixo (a câmera abre para a sombra)
uniform float noite = 0.0;                  // 1: estrelas, céu escuro com clarão da cidade no horizonte
float h(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) * 1.7); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.3); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 5; i++) { s += a * n(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.1; a *= 0.5; }
	return s;
}
vec3 limpo(float az, float el) {
	vec3 c = texture(atm, vec2(abs(az) / PI, 1.0 - clamp(sqrt(el), 0.004, 0.996))).rgb * ganho * vec3(0.93, 0.98, 1.10);
	return max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, viva), vec3(0.0));
}
uniform float storm = 0.0;
uniform float sea_layer = 0.0;
uniform float city_glow = 1.0;
// Céu fotográfico (tools/content/gerar_ceu_foto.py): suave = luz larga do céu, detalhe = nuvens em pontos de diafragma sobre ela.
// Só guarda a metade de cima; o disco do sol é o desenhado aqui embaixo, no lugar da luz da cena.
uniform sampler2D foto_suave : filter_linear, repeat_enable;
uniform float foto_ganho = 1.0;             // céu encoberto aceso pelo sol de trás
uniform sampler2D foto_detalhe : filter_linear, repeat_enable;
uniform float foto = 0.0;
// Horizonte fotográfico (tools/content/gerar_horizonte.py): cidade, serra ou parque recortado, na frente do céu.
uniform sampler2D terra : filter_linear, repeat_enable;
uniform float terra_on = 0.0;
uniform float terra_giro = 0.0;             // radianos somados ao azimute, para pôr o melhor lado atrás da câmera da TV
uniform vec3 terra_cor = vec3(1.0);         // luz da hora sobre a paisagem
uniform float terra_bruma = 0.12;
uniform float terra_corte = -90.0;          // graus: abaixo disto a paisagem some (mar aberto)
const float TERRA_ALTO = 26.235;
const float TERRA_BAIXO = -8.92;
vec3 suave(float az, float up) { return texture(foto_suave, vec2(az / TAU, clamp(1.0 - up, 0.004, 0.996))).rgb * foto_ganho; }
vec3 horizonte(float az) {
	vec3 a = vec3(0.0);
	for (int i = -3; i <= 3; i++) { a += suave(az + float(i) * 0.22, 0.022); }
	return a / 7.0;
}
uniform int layers = 0;

// Amostras em altura entre a base e o topo do banco de nuvens.
// O vento movimenta o volume inteiro. O topo recebe mais luz direta.
float cloud3(vec3 p) {
	// Um campo contínuo, também na amostra deslocada em direção ao sol.
	// As ondas oblíquas não têm juntas paralelas à borda do campo.
	vec4 q = vec4(dot(p, vec3(1.51, 2.31, -0.86)), dot(p, vec3(-1.84, 1.05, 2.12)),
				  dot(p, vec3(0.91, -1.13, 2.94)), dot(p, vec3(3.25, 1.47, 1.34)));
	vec4 wave = sin(q + vec4(1.89, 3.42, 5.03, 0.71));
	return 0.5 + dot(wave, vec4(0.15, 0.14, 0.11, 0.10));
}

vec3 cloud_deck(vec3 color, vec3 d, vec3 sun, vec3 haze, vec2 observer) {
	vec3 volume = vec3(0.0);
	float transmit = 1.0;
	float path = 1.0 / max(0.085, d.y);
	float steps = float(layers);
	vec2 wind = sky_motion.w * vec2(0.008,-0.003);
	float toward_sun = max(dot(d, sun), 0.0);
	float forward_scatter = pow(toward_sun, 12.0) + 2.4 * pow(toward_sun, 110.0);
	float solar_path = 1.0 / max(sun.y, 0.26);
	// A base recebe a luz devolvida pelo solo e a abóbada azul ilumina
	// o topo. Os refletores do estádio não iluminam o céu de madrugada.
	vec3 under = mix(vec3(0.21, 0.25, 0.31) + 0.36 * chao, vec3(0.041, 0.035, 0.036), noite);
	vec3 over = mix(vec3(0.58, 0.71, 0.90), vec3(0.021, 0.027, 0.037), noite);
	for (int i=0; i<layers; i++) {
		float y = (float(i)+0.5)/steps;
		vec3 p = vec3(d.xz*path*(1.4+y*0.79)+wind+observer*0.00079,y*1.4).xzy;
		float base = cloud3(p);
		// As duas oitavas menores somam no máximo 0,32. Em céu
		// aberto, poupar as leituras de volume e o cálculo da sombra.
		if (0.68 * base + 0.32 + 0.4 * storm <= 0.52) { continue; }
		float billow = 0.68*base + 0.22*cloud3(p*3.21) + 0.10*cloud3(p*7.13);
		float density = smoothstep(0.52,0.81,billow+0.4*storm) * (1.0-smoothstep(0.65,1.0,y));
		if (density <= 0.0) { continue; }
		// Em tempo seco deixar o detalhe fino a cargo dos cúmulos da
		// atmosfera. A camada baixa ganha espessura com a chuva.
		float opacity = 1.0-exp(-min(path,3.8)*density*(0.72+storm*3.28)/steps);
		// Estimar a espessura até o sol com a amostra adiante. A borda
		// fina deixa passar luz rasante e o núcleo ganha sombra própria.
		float shadow = cloud3(p + sun * 0.24);
		float thickness = smoothstep(0.46, 0.82, shadow + storm * 0.3) * (1.0 - y);
		float direct = exp(-2.1 * thickness * solar_path);
		float rim = forward_scatter * (1.0 - density);
		vec3 diffuse = mix(under, over, y) * mix(ganho, 1.0, noite);
		// A luz quente rasante atravessa primeiro as bordas. Dentro da
		// massa de nuvens, a abóbada azul preenche as áreas sombreadas.
		diffuse *= mix(vec3(0.80, 0.88, 0.99), vec3(1.0), direct + noite * (1.0 - direct));
		float edge = (1.0 - density) * (1.0 - direct) * forward_scatter;
		vec3 lit = diffuse + sol_cor * (direct * (0.79 + rim) + 0.14 * y + 0.17 * edge)
			* (1.0 - storm * 0.74) * (1.0 - noite);
		volume += lit*opacity*transmit;
		transmit *= 1.0-opacity;
		if (transmit<0.02) {break;}
	}
	return mix(mix(color,haze,0.08+storm*0.52),color*transmit+volume,smoothstep(0.01,0.24,d.y));
}

void sky() {
	vec3 d = EYEDIR;
	vec3 sd = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float az = atan(d.z, d.x) - atan(sd.z, sd.x);
	az = mod(az + PI, TAU) - PI;
	float el = asin(clamp(d.y, -1.0, 1.0)) / (0.5 * PI);
	float up = max(el, 0.0);
	float ch = max(dot(d, sd), 0.0);
	float pixel_angle = max(0.00035, length(fwidth(d)) * 0.45);
	vec3 c;
	vec3 hz;
	if (noite > 0.5) {
		hz = vec3(0.060, 0.058, 0.075);
		c = mix(hz, vec3(0.010, 0.014, 0.034), smoothstep(0.0, 0.42, sqrt(up)));
		c += vec3(0.06, 0.035, 0.018) * exp(-up * 16.0) * city_glow;
		vec2 sp = d.xz / (abs(d.y) + 0.3) * 110.0;
		float st = h(floor(sp));
		float stars = 1.0 - smoothstep(0.35, 0.95, length(fwidth(sp)));
		c += vec3(0.8, 0.9, 1.0) * step(0.993, st) * (1.0 - smoothstep(0.0, 0.42, length(fract(sp) - 0.5))) * (0.08 + 0.7 * pow(fract(st * 371.0), 3.0)) * smoothstep(0.03, 0.25, up) * stars;
	} else if (foto > 0.5) {
		hz = horizonte(az);
		float giro = az + sky_motion.w * 0.00006;      // as nuvens andam 1 grau em 5 minutos: o clarão da foto não larga o sol
		c = suave(giro, up);
		if (!AT_CUBEMAP_PASS) {
			c *= exp2((texture(foto_detalhe, vec2(giro / TAU, clamp(1.0 - up, 0.0003, 0.9997))).rgb - 0.5) * 6.0);
		}
		c = mix(hz, c, smoothstep(0.0, 0.03, el));
	} else {
		c = limpo(az, up);
		hz = limpo(az, 0.012);
	}
	if (foto > 0.5 && noite < 0.5 && el > 0.0) {
		if (!AT_CUBEMAP_PASS) {
			// nuvem espessa na frente do sol segura o disco: a foto é escura ali
			float aberto = smoothstep(0.55, 1.5, dot(suave(sky_motion.w * 0.00006, asin(clamp(sd.y, 0.0, 1.0)) / (0.5 * PI)), vec3(0.2126, 0.7152, 0.0722))) * (1.0 - storm);
			float radius = length(d - sd);
			float disk = 1.0 - smoothstep(0.00464 - pixel_angle, 0.00464 + pixel_angle, radius);
			vec3 sun_light = LIGHT0_COLOR * mix(vec3(1.0, 0.53, 0.22), vec3(1.0), smoothstep(0.0, 0.32, sd.y));
			c += sun_light * (disk * 84.0 + 0.55 / (1.0 + radius * radius * 900.0)) * smoothstep(0.004, 0.065, sd.y) * aberto;
		}
	} else if (el > 0.0) {
		// cirros: véu alto e penteado pelo vento
		if (cirros > 0.0 && !AT_CUBEMAP_PASS && d.y > 0.05) {
			vec2 q = d.xz / (d.y + 0.10);
			q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q + sky_motion.w * 0.0006;
			// fios finos que se abrem em leque: manchas largas decidem onde há gelo, o resto do céu fica limpo
			vec2 dobra = vec2(fbm(q * 0.9 + 3.1), fbm(q * 0.9 + 9.7)) - 0.5;
			float w = fbm(q * vec2(0.42, 0.30) + dobra * 0.6);
			if (w > 0.50) {
				float f = fbm(q * vec2(9.0, 1.5) + dobra * vec2(5.0, 2.0));
				float g = fbm(q * vec2(26.0, 4.4) + dobra * vec2(12.0, 4.0));
				float k = smoothstep(0.50, 0.72, w) * smoothstep(0.30, 0.78, f * 0.66 + g * 0.34) * cirros * 1.25 * smoothstep(0.05, 0.30, d.y);
				vec3 cc = noite > 0.5 ? vec3(0.035, 0.036, 0.05) : sol_cor * (0.85 + 0.9 * pow(ch, 6.0)) * ganho * 2.1;
				c = mix(c, cc, k * 0.62);
			}
		}
		float drift = AT_CUBEMAP_PASS ? 0.0 : sky_motion.w * 0.00004;
		vec4 t = texture(nuvens, vec2(az / TAU + drift, 1.0 - clamp(pow(up, 0.625), 0.001, 0.999)));
		float sun = t.r * t.r * 3.0;
		vec3 cc;
		if (noite > 0.5) {
			// de noite as nuvens recebem a cidade por baixo e um resto de lua por cima
			cc = vec3(0.055, 0.046, 0.045) * (1.35 - t.g) + vec3(0.03, 0.035, 0.05) * sun;
		} else {
			cc = sol_cor * sun * sol_nuvem + mix(limpo(1.6, 0.75), vec3(0.62) * ganho, 0.45) * (0.5 + t.g * 1.35);
			cc += sol_cor * ganho * 0.16;                                 // chão claro refletido na base
		}
		float dist = t.b * t.b * 45.0;                                    // km
		cc = mix(hz, cc, exp(-dist / 24.0));
		c = mix(c, cc, t.a * smoothstep(0.0, 0.012, el));
		if (!AT_CUBEMAP_PASS && noite < 0.5) {
			// Raio angular de 0,266 grau, halo de aerossóis e borda mais quente no poente.
			float radius = length(d - sd);
			float disk = 1.0 - smoothstep(0.00464 - pixel_angle, 0.00464 + pixel_angle, radius);
			float extinction = smoothstep(0.004,0.065,sd.y);
			vec3 sun_light = LIGHT0_COLOR*mix(vec3(1.0,0.53,0.22),vec3(1.0),smoothstep(0.,0.32,sd.y));
			c += sun_light*(disk*84.0+0.79/(1.0+radius*radius*645.0))*extinction*(1.0-t.a);
			c += sol_cor * (pow(ch, 1800.0) * 3.0 + pow(ch, 90.0) * 0.10) * (1.0 - t.a * 0.6);
		}
	} else {
		// abaixo do horizonte: a bruma encosta no chão distante, e mais embaixo é a luz que o terreno devolve
		vec3 g = chao * (noite > 0.5 ? 0.12 : 1.0) * (LIGHT0_ENABLED && noite < 0.5 ? 1.15 : 1.0);
		c = mix(hz * 0.92, g, smoothstep(0.0, 0.10, -el));
	}
	if (el > 0.0 && layers > 0 && !AT_CUBEMAP_PASS) {
		c = cloud_deck(c,d,sd,hz,sky_motion.xz);
	}
	if (sea_layer > 0.0) {
		// Névoa baixa de costa. A faixa acompanha o horizonte, varia
		// com o azimute e mantém a continuidade na volta de 360°.
		float shelf = 0.079 + 0.024 * d.z + 0.016 * d.x * d.z;
		float bank = (1.0 - smoothstep(0.0, shelf * 2.7, abs(d.y - shelf * 0.24))) * sea_layer;
		vec3 tint = mix(hz * vec3(1.13, 1.04, 0.95), hz * vec3(1.42, 1.16, 1.10), noite);
		c = mix(c, tint, bank * (1.0 - pow(ch, 54.0)));
	}
	if (terra_on > 0.5) {
		float graus = el * 90.0;
		if (graus < TERRA_ALTO && graus > -30.0) {
			float v = (TERRA_ALTO - graus) / (TERRA_ALTO - TERRA_BAIXO);
			vec4 t = textureLod(terra, vec2((az + terra_giro) / TAU, clamp(v, 0.002, 0.996)), 0.0);
			vec3 g = 2.0 * pow(t.rgb, vec3(2.2)) * terra_cor;
			// o ar entre a câmera e a serra: mais denso junto ao horizonte
			float ar = clamp(terra_bruma * (0.55 + 0.75 * exp(-max(graus, 0.0) / 4.0)) * smoothstep(-9.0, 0.0, graus), 0.0, 0.92);
			ar = max(ar, storm * clamp(0.30 + 0.66 * exp(-max(graus, 0.0) / 6.0), 0.0, 0.95));      // na chuva a serra some de baixo para cima
			g = mix(g, hz, ar);
			if (terra_corte > -80.0) { c *= mix(1.0, 0.55, 1.0 - smoothstep(-0.25, 0.02, graus)); }      // mar aberto: a linha do horizonte fecha escura
			c = mix(c, g, t.a * smoothstep(terra_corte - 0.06, terra_corte + 0.06, graus) * smoothstep(-24.0, -9.0, graus));
		}
	}
	if(storm > 0.0) {
		float value = dot(c,vec3(0.2126,0.7152,0.0722));
		c = mix(c,vec3(0.68,0.77,0.91)*min(value,1.55),storm*0.86);
	}
	// a câmera da transmissão compensa o azul da sombra: a luz ambiente entra menos colorida que o céu que se vê
	if (AT_CUBEMAP_PASS) { c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 0.62) * luz; }
	COLOR = c;
}
