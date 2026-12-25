shader_type sky;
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
void sky() {
	vec3 d = EYEDIR;
	vec3 sd = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float az = atan(d.z, d.x) - atan(sd.z, sd.x);
	az = mod(az + PI, TAU) - PI;
	float el = asin(clamp(d.y, -1.0, 1.0)) / (0.5 * PI);
	float up = max(el, 0.0);
	float ch = max(dot(d, sd), 0.0);
	vec3 c;
	vec3 hz;
	if (noite > 0.5) {
		hz = vec3(0.060, 0.058, 0.075);
		c = mix(hz, vec3(0.010, 0.014, 0.034), smoothstep(0.0, 0.42, sqrt(up)));
		c += vec3(0.06, 0.035, 0.018) * exp(-up * 16.0);                 // clarão da cidade
		vec2 sp = d.xz / (abs(d.y) + 0.3) * 110.0;
		float st = h(floor(sp));
		c += vec3(0.8, 0.9, 1.0) * step(0.993, st) * smoothstep(0.42, 0.0, length(fract(sp) - 0.5)) * (0.08 + 0.7 * pow(fract(st * 371.0), 3.0)) * smoothstep(0.03, 0.25, up);
	} else {
		c = limpo(az, up);
		hz = limpo(az, 0.012);
	}
	if (el > 0.0) {
		// cirros: véu alto e penteado pelo vento
		if (cirros > 0.0 && !AT_CUBEMAP_PASS) {
			vec2 q = d.xz / (d.y + 0.06);
			q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q + TIME * 0.0006;
			float w = fbm(q * vec2(0.55, 0.16) + fbm(q * 0.5) * 0.9);
			float f = fbm(q * vec2(4.2, 0.75) + w * 2.4);
			float k = smoothstep(0.50, 0.92, w * 0.62 + f * 0.48) * cirros * smoothstep(0.03, 0.22, d.y);
			vec3 cc = noite > 0.5 ? vec3(0.035, 0.036, 0.05) : sol_cor * (0.85 + 0.9 * pow(ch, 6.0)) * ganho * 2.1;
			c = mix(c, cc, k * 0.75);
		}
		vec4 t = texture(nuvens, vec2(az / TAU + TIME * 0.00004, 1.0 - clamp(pow(up, 0.625), 0.001, 0.999)));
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
			c += LIGHT0_COLOR * smoothstep(0.99990, 0.99997, ch) * 60.0 * (1.0 - t.a);
			c += sol_cor * (pow(ch, 1800.0) * 3.0 + pow(ch, 90.0) * 0.10) * (1.0 - t.a * 0.6);
		}
	} else {
		// abaixo do horizonte: a bruma encosta no chão distante, e mais embaixo é a luz que o terreno devolve
		vec3 g = chao * (noite > 0.5 ? 0.12 : 1.0) * (LIGHT0_ENABLED && noite < 0.5 ? 1.15 : 1.0);
		c = mix(hz * 0.92, g, smoothstep(0.0, 0.10, -el));
	}
	// a câmera da transmissão compensa o azul da sombra: a luz ambiente entra menos colorida que o céu que se vê
	if (AT_CUBEMAP_PASS) { c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 0.62) * luz; }
	COLOR = c;
}
