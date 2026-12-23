shader_type sky;
render_mode use_half_res_pass;
// Céu: espalhamento de Rayleigh, Mie e ozônio; nuvens volumétricas marchadas em 3D
// (base plana, topo de couve-flor, luz atravessando a borda); cirros, sol, lua e estrelas.
uniform sampler3D nuvem3d : filter_linear_mipmap, repeat_enable;     // r forma, g erosão
uniform sampler2D cobertura : filter_linear_mipmap, repeat_enable;   // r grupos, g altura, b cirros
uniform float nuvens = 0.42;        // fração do céu coberta
uniform float chuva = 0.0;          // 0 bom tempo .. 1 temporal
uniform float cirros = 0.45;
uniform float t = 0.0;
uniform vec2 vento_ceu = vec2(7.0, 2.5);   // metros por segundo lá em cima
uniform vec3 chao_cor = vec3(0.02, 0.07, 0.09);
uniform float turvo = 1.0;
uniform vec3 sol_dir = vec3(0.3, 0.6, 0.2);
uniform vec3 lua_dir = vec3(-0.3, 0.6, -0.2);
uniform vec3 sol_luz = vec3(1.0);   // cor do sol já filtrada pelo ar, na altura das nuvens
uniform float lua_luz = 0.0;
uniform float raio = 0.0;
uniform vec3 mergulho = vec3(0.0);   // cor da água em volta quando a câmera está embaixo
uniform float base = 900.0;
uniform float topo = 2500.0;
const float RT = 6371e3;

vec2 esfera(vec3 o, vec3 d, float r) { float b = dot(o, d), c = dot(o, o) - r * r, h = b * b - c; if (h < 0.0) return vec2(-1.0); h = sqrt(h); return vec2(-b - h, -b + h); }

vec3 atmos(vec3 d, vec3 s, int n) {
	vec3 br = vec3(5.8e-6, 13.5e-6, 33.1e-6); float bm = 5e-6 * turvo;
	vec3 o = vec3(0.0, RT + 30.0, 0.0);
	float tm = esfera(o, d, RT + 80e3).y; if (d.y < 0.0) { float g = -30.0 / min(d.y, -1e-4); tm = min(tm, max(g, 25e3)); }
	float mu = dot(d, s);
	float pr = 0.0597 * (1.0 + mu * mu); float g = 0.76; float pm = 0.1194 * ((1.0 - g * g) * (1.0 + mu * mu)) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
	vec3 sr = vec3(0.0), sm = vec3(0.0); float or = 0.0, om = 0.0; float ant = 0.0;
	for (int i = 1; i <= n; i++) {
		float x = tm * pow(float(i) / float(n), 1.8); float ds = x - ant; float xm = (x + ant) * 0.5; ant = x;
		vec3 q = o + d * xm; float h = max(length(q) - RT, 0.0);
		float hr = exp(-h / 8000.0) * ds, hm = exp(-h / 1200.0) * ds; or += hr; om += hm;
		// sombra da Terra: é ela que dá a faixa azul e rosa do crepúsculo
		float b = dot(q, s); float per = sqrt(max(dot(q, q) - b * b, 0.0)) - RT;
		float vis = b > 0.0 ? 1.0 : smoothstep(-4000.0, 9000.0, per);
		if (vis <= 0.0) continue;
		float ts = esfera(q, s, RT + 80e3).y; float olr = 0.0, olm = 0.0;
		for (int j = 0; j < 5; j++) { vec3 w = q + s * ts * (float(j) + 0.5) / 5.0; float hh = max(length(w) - RT, 0.0); olr += exp(-hh / 8000.0) * ts / 5.0; olm += exp(-hh / 1200.0) * ts / 5.0; }
		vec3 oz = vec3(0.65e-6, 1.88e-6, 0.085e-6) * 0.9;
		vec3 at = exp(-(br * (or + olr) + oz * (or + olr) + bm * 1.1 * (om + olm))) * vis;
		sr += at * hr; sm += at * hm;
	}
	return 22.0 * (sr * br * pr + sm * bm * pm) + 22.0 * sr * br * 0.016;
}

float hg(float mu, float g) { float q = 1.0 + g * g - 2.0 * g * mu; return (1.0 - g * g) / (q * sqrt(q)); }

/// Densidade 0..1 no ponto p (x, altitude, z em metros).
float dens(vec3 p, bool fino, float lod) {
	vec2 w = p.xz + t * vento_ceu;
	// a borda do grupo entorta com a altura: sem isso a nuvem vira parede reta
	vec2 tor = (textureLod(nuvem3d, vec3(w.x, p.y * 2.2, w.y) / 5200.0, 1.0).rg - 0.5) * 1500.0;
	vec3 c = textureLod(cobertura, (w + tor) / 21000.0, lod * 0.5).rgb;
	float alto = mix(0.35, 1.0, c.g) * (1.0 + chuva * 0.6);
	float h = (p.y - base) / ((topo - base) * alto);
	if (h <= 0.0 || h >= 1.0) return 0.0;
	float cob = clamp(c.r * 1.15 - (1.0 - mix(nuvens, 1.0, chuva * 0.9)) * 0.98 + 0.075, 0.0, 1.0);
	if (cob <= 0.01) return 0.0;
	cob = smoothstep(0.0, 0.42, cob);
	float perfil = smoothstep(0.0, 0.06, h) * (1.0 - smoothstep(0.30, 1.0, h));
	float f = textureLod(nuvem3d, vec3(w.x, p.y * 1.25, w.y) / 3300.0, lod).r;
	float d = clamp((f * perfil - (1.0 - cob * 0.86)) / max(cob * 0.86, 0.01), 0.0, 1.0);
	if (d <= 0.0) return 0.0;
	if (fino) {
		float e = textureLod(nuvem3d, vec3(w.x + t * 1.5, p.y * 1.1 - t * 2.0, w.y) / 760.0, lod).g;
		float e2 = textureLod(nuvem3d, vec3(w.x, p.y, w.y + t * 2.0) / 210.0, lod).g;
		e = mix(1.0 - e * 0.7 - e2 * 0.3, e * 0.7 + e2 * 0.3, smoothstep(0.05, 0.35, h));   // base esfiapada, topo em bolas
		d = clamp((d - (1.0 - e) * 0.42) / 0.62, 0.0, 1.0);
	}
	return d * smoothstep(0.0, 0.16, h);
}

vec4 marcha(vec3 d, vec2 px, int passos, int luzes, vec3 amb) {
	// rgb = luz que chega, a = quanto do fundo passa
	if (d.y < 0.004) return vec4(0.0, 0.0, 0.0, 1.0);
	vec3 o = vec3(0.0, RT + 2.0, 0.0);
	float a = esfera(o, d, RT + base).y, b = esfera(o, d, RT + topo).y;
	if (a > 60000.0) return vec4(0.0, 0.0, 0.0, 1.0);
	b = min(b, a + 9000.0);
	float ds = (b - a) / float(passos);
	float jit = fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
	float x = a + ds * (0.5 + (jit - 0.5) * 0.55);
	vec3 s = sol_dir.y > -0.05 ? sol_dir : lua_dir;
	float mu = dot(d, s);
	vec3 L = vec3(0.0); float T = 1.0; float peso = 0.0, dist = 0.0;
	float lod = clamp(log2(ds / 60.0) * 0.5 + a / 16000.0, 0.0, 4.0);
	vec3 luzc = sol_dir.y > -0.05 ? sol_luz * 3.3 : vec3(0.55, 0.7, 1.0) * lua_luz;
	// passo largo no vazio; achou nuvem, volta um passo e segue fino até sair dela
	float grande = ds, fino = ds * 0.28; bool dentro = false; int vazio = 0;
	for (int i = 0; i < passos * 2; i++) {
		if (x > b) break;
		vec3 q = o + d * x; float alt = length(q) - RT; vec3 p = vec3(q.x, alt, q.z);
		if (!dentro) {
			if (dens(p, false, lod) > 0.0) { dentro = true; vazio = 0; x = max(x - grande + fino, a); }
			else x += grande;
			continue;
		}
		float n = dens(p, true, lod);
		if (n > 0.003) {
			vazio = 0;
			float od = 0.0; float pl = 45.0; float xl = 0.0;
			for (int j = 0; j < luzes; j++) { xl += pl; od += dens(p + s * xl, j < 2, lod + float(j) * 0.4) * pl; pl *= 1.9; }
			float sig = 0.048 * (1.0 + chuva);
			od *= sig;
			// três ordens de espalhamento: a luz se difunde dentro da nuvem
			float lum = 0.0; float ka = 1.0, kb = 1.0, kg = 1.0;
			for (int m = 0; m < 3; m++) { lum += kb * mix(hg(mu, -0.18 * kg), hg(mu, 0.74 * kg), 0.42) * exp(-od * ka); ka *= 0.24; kb *= 0.46; kg *= 0.5; }
			lum *= 1.0 - 0.55 * exp(-n * 9.0) * (0.5 - 0.5 * mu);      // borda escura do lado de cá
			float h = clamp((alt - base) / (topo - base), 0.0, 1.0);
			vec3 S = luzc * lum * 0.60 + amb * mix(0.30, 0.95, sqrt(h)) * mix(1.0, 0.55, chuva);
			float Tp = exp(-n * sig * fino);
			L += T * S * (1.0 - Tp);
			peso += T * (1.0 - Tp); dist += T * (1.0 - Tp) * x;
			T *= Tp;
			if (T < 0.02) { T = 0.0; break; }
		} else { vazio++; if (vazio > 6) dentro = false; }
		x += fino;
	}
	if (peso > 0.0) {
		dist /= peso;
		float ar = exp(-dist / 26000.0) * smoothstep(0.004, 0.03, d.y);
		L *= ar; T = 1.0 - (1.0 - T) * ar;     // longe, a nuvem se dissolve no azul
	}
	return vec4(L, T);
}

float acaso(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }

void sky() {
	vec3 d = EYEDIR; vec3 s = sol_dir;
	vec3 zen = vec3(0.0);
	if (AT_HALF_RES_PASS) {
		zen = atmos(vec3(0.0, 1.0, 0.0), s, 6) * 1.25 + atmos(normalize(vec3(-s.x, 0.25, -s.z)), s, 6) * 0.45 + vec3(0.004, 0.006, 0.012);
		vec4 q = marcha(d, FRAGCOORD.xy, 64, 6, zen);
		COLOR = q.rgb; ALPHA = q.a;
	} else {
		vec3 c = atmos(vec3(d.x, max(d.y, -0.004), d.z), s, AT_CUBEMAP_PASS ? 8 : 14);
		float noite = smoothstep(0.02, -0.18, s.y);
		c += vec3(0.0016, 0.0024, 0.0050) * noite;
		// azul do crepúsculo: luz espalhada várias vezes, que a integral simples não pega
		c += vec3(0.020, 0.040, 0.092) * smoothstep(-0.30, -0.02, s.y) * smoothstep(0.22, 0.0, s.y) * (0.55 + 0.45 * d.y);
		vec4 q;
		if (AT_CUBEMAP_PASS) { zen = atmos(vec3(0.0, 1.0, 0.0), s, 5) * 1.5; q = marcha(d, FRAGCOORD.xy, 14, 3, zen); }
		else q = HALF_RES_COLOR;
		if (!AT_CUBEMAP_PASS && d.y > 0.0) {
			// estrelas e lua
			if (noite > 0.01) {
				vec3 g = d * 260.0; vec3 ce = floor(g); float r = acaso(ce);
				if (r > 0.9965) { vec3 m = ce + 0.5; float dd = length(g - m); float b = pow(fract(r * 7919.0), 6.0) * 2.0 + 0.12; c += smoothstep(0.45, 0.0, dd) * b * noite * mix(vec3(1.0, 0.82, 0.65), vec3(0.75, 0.86, 1.0), fract(r * 331.0)) * 0.12 * (0.75 + 0.25 * sin(t * 6.0 + r * 9000.0)) * smoothstep(0.0, 0.2, d.y); }
				float ml = dot(d, lua_dir); float rl = 0.0085;
				if (ml > cos(rl)) {
					vec3 ex = normalize(cross(lua_dir, vec3(0.0, 1.0, 0.0))); vec3 ey = cross(ex, lua_dir);
					vec2 uvl = vec2(dot(d, ex), dot(d, ey)) / rl; vec3 nl = vec3(uvl, sqrt(max(1.0 - dot(uvl, uvl), 0.0)));
					float manchas = 0.72 + 0.4 * textureLod(cobertura, uvl * 0.16 + 0.3, 1.0).r;
					c += vec3(1.0, 0.97, 0.90) * 0.55 * manchas * pow(clamp(dot(nl, normalize(vec3(0.5, 0.2, 0.85))), 0.0, 1.0), 0.6) * noite;
				}
				c += vec3(0.6, 0.75, 1.0) * lua_luz * 0.10 * pow(max(ml, 0.0), 180.0);
			}
			// sol: disco com borda mais escura e coroa
			float mu = dot(d, s);
			float ang = acos(clamp(mu, -1.0, 1.0));
			float disco = smoothstep(0.0052, 0.0044, ang) * (0.55 + 0.45 * sqrt(max(1.0 - pow(ang / 0.0052, 2.0), 0.0)));
			c += sol_luz * (disco * 420.0 + 0.9 * exp(-ang * 26.0) + 0.16 * exp(-ang * 6.0)) * smoothstep(-0.02, 0.01, s.y);
		}
		// cirros a 9 km: fibras puxadas pelo vento de altitude
		if (d.y > 0.02) {
			vec2 p = d.xz / (d.y + 0.05) * 9000.0 + t * vento_ceu * 2.2;
			vec2 r = vec2(p.x * 0.83 + p.y * 0.55, p.y * 0.83 - p.x * 0.55);
			float f = texture(cobertura, r * vec2(1.0, 0.24) / 52000.0).b * 0.62 + texture(cobertura, r * vec2(1.0, 0.16) / 15000.0 + 0.4).b * 0.38;
			float ci = smoothstep(0.52, 0.95, f + (cirros - 0.5) * 0.4) * smoothstep(0.02, 0.22, d.y) * 0.42 * cirros * 2.0;
			float mu = dot(d, s);
			c = mix(c, c * 0.7 + sol_luz * (0.75 + 0.9 * pow(max(mu, 0.0), 8.0)), clamp(ci, 0.0, 0.85));
		}
		c = c * mix(1.0, 0.45, chuva) * q.a + q.rgb;
		if (chuva > 0.0) { float cz = dot(c, vec3(0.3, 0.55, 0.15)); c = mix(c, vec3(cz) * vec3(0.93, 0.98, 1.04), chuva * 0.7); }
		if (d.y < 0.0) c = mix(c, chao_cor * (0.3 + c), smoothstep(0.0, -0.06, d.y));
		c += vec3(0.55, 0.62, 0.80) * raio * 0.30 * (1.0 - q.a * 0.7);
		if (mergulho.g > 0.0 && !AT_CUBEMAP_PASS) c = mix(mergulho * mix(1.0, 0.45, smoothstep(0.0, -0.9, d.y)), c, smoothstep(0.0, 0.02, d.y));
		COLOR = c;
	}
}
