shader_type sky;
// Céu físico do Cidades Vivas (cap. 22.1). Quem manda nos números é o `Atmosphere`
// (scripts/world/atmosphere.gd), que também calcula a cor da neblina com a mesma conta.
//
// - Dispersão de Rayleigh (azul do meio-dia, laranja e rosa no pôr do sol, hora azul) e de Mie
//   (halo em volta do sol, horizonte esbranquiçado no tempo úmido), integradas pelo raio de visão.
// - Sol com borda escurecida, lua com fase de verdade (lado iluminado aponta para o sol).
// - Estrelas que cintilam e Via Láctea, apagadas pela poluição luminosa da cidade e pela nuvem.
// - Duas camadas de nuvem (cúmulos baixos e cirros altos) que andam com o vento, iluminadas pelo
//   sol que atravessou a atmosfera, com borda prateada contra a luz e base escura na chuva.
// - Brilho alaranjado da cidade na base das nuvens à noite, clarão de relâmpago e arco-íris.

// A câmera isométrica normalmente só vê o céu nos reflexos. Um subpasse em meia tela
// ignoraria a oclusão dos prédios e repetiria a integração até nos pixels cobertos.
// A luz incidente e a cor do zênite são as mesmas em todos os pixels e vêm de Atmosphere.
uniform bool economy = false;
uniform vec3 direct_sun = vec3(0.95, 0.89, 0.78);
uniform vec3 cloud_ambient = vec3(0.35, 0.48, 0.7);
uniform float twinkle_time = 0.0;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float sun_energy = 22.0;       // intensidade do sol que entra na conta da dispersão
uniform float sky_exposure = 1.0;      // multiplicador final do céu
uniform float haze = 1.0;              // turbidez: multiplica o Mie (umidade, poeira, fumaça)
uniform float moon_phase = 0.5;        // 0 nova, 0.5 cheia
uniform float moon_light = 1.0;        // quanto a lua ilumina (fase e altura)
uniform float night = 0.0;
uniform float cloud_cover = 0.2;       // 0 limpo .. 1 fechado
uniform float cloud_dark = 0.0;        // base escura (chuva, temporal)
uniform vec2 cloud_offset = vec2(0.0); // deslocamento pelo vento (km)
uniform float cirrus = 0.35;
uniform float light_pollution = 0.6;   // 0 campo .. 1 centro da metrópole
uniform vec3 city_glow : source_color = vec3(1.0, 0.56, 0.26);
uniform float flash = 0.0;             // relâmpago
uniform vec3 flash_dir = vec3(0.0, 0.3, 1.0);
uniform float rainbow = 0.0;
uniform float star_rot = 0.0;          // giro do céu pela hora

const float RE = 6360e3;
const float RA = 6420e3;
const vec3 BR = vec3(5.802e-6, 13.558e-6, 33.1e-6);
const float BM = 3.996e-6;
const float HR = 8000.0;
const float HM = 1200.0;

vec2 ray_sphere(vec3 ro, vec3 rd, float r) {
	float b = dot(ro, rd);
	float c = dot(ro, ro) - r * r;
	float d = b * b - c;
	if (d < 0.0) {
		return vec2(1e9, -1e9);
	}
	d = sqrt(d);
	return vec2(-b - d, -b + d);
}

// Luz que chega por um raio de visão (por unidade de energia do sol), com transmissão até o
// observador. Mesmo algoritmo de Atmosphere.scatter() (lá com menos passos).
vec3 scatter(vec3 rd, vec3 sd, float mie_k, bool coarse) {
	vec3 ro = vec3(0.0, RE + 50.0, 0.0);
	float tmax = ray_sphere(ro, rd, RA).y;
	vec2 g = ray_sphere(ro, rd, RE);
	if (g.x > 0.0) {
		tmax = min(tmax, g.x);
	}
	int N = coarse ? 8 : 14;
	int L = coarse ? 3 : 4;
	float seg = tmax / float(N);
	float odr = 0.0;
	float odm = 0.0;
	vec3 sr = vec3(0.0);
	vec3 sm = vec3(0.0);
	for (int i = 0; i < N; i++) {
		vec3 p = ro + rd * (seg * (float(i) + 0.5));
		float h = length(p) - RE;
		float hr = exp(-h / HR) * seg;
		float hm = exp(-h / HM) * seg;
		odr += hr;
		odm += hm;
		float tl = ray_sphere(p, sd, RA).y;
		float segl = tl / float(L);
		float odrl = 0.0;
		float odml = 0.0;
		bool lit = true;
		for (int j = 0; j < L; j++) {
			vec3 q = p + sd * (segl * (float(j) + 0.5));
			float hl = length(q) - RE;
			if (hl < 0.0) {
				lit = false;
				break;
			}
			odrl += exp(-hl / HR) * segl;
			odml += exp(-hl / HM) * segl;
		}
		if (lit) {
			vec3 tau = BR * (odr + odrl) + BM * mie_k * 1.11 * (odm + odml);
			vec3 att = exp(-tau);
			sr += att * hr;
			sm += att * hm;
		}
	}
	float mu = dot(rd, sd);
	float pr = 3.0 / (16.0 * PI) * (1.0 + mu * mu);
	float gg = 0.76;
	float pm = 3.0 / (8.0 * PI) * ((1.0 - gg * gg) * (1.0 + mu * mu)) / ((2.0 + gg * gg) * pow(1.0 + gg * gg - 2.0 * gg * mu, 1.5));
	return sr * BR * pr + sm * BM * mie_k * pm;
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float h31(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p, int oct) {
	float a = 0.5;
	float s = 0.0;
	mat2 r = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	for (int i = 0; i < oct; i++) {
		s += a * vnoise(p);
		p = r * p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return s;
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), u.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), u.x), u.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), u.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}

// Densidade dos cúmulos num ponto da camada (coordenadas em km).
float cumulus(vec2 p) {
	vec2 w = vec2(fbm(p * 0.35 + 3.1, 3), fbm(p * 0.35 - 7.7, 3));
	float n = fbm(p * 0.9 + w * 1.6, 5);
	float c = clamp(cloud_cover, 0.0, 1.0);
	float lo = mix(0.78, 0.18, c);
	return smoothstep(lo, lo + mix(0.16, 0.4, c), n);
}

vec3 rainbow_col(float t) {
	// t: 0 vermelho (por fora) .. 1 violeta (por dentro)
	vec3 c = vec3(
		smoothstep(0.55, 0.0, t),
		1.0 - abs(t - 0.45) * 2.6,
		smoothstep(0.35, 1.0, t));
	return clamp(c, 0.0, 1.0);
}

void sky() {
	vec3 rd = EYEDIR;
	vec3 sd = normalize(sun_dir);
	float mk = haze;
	// abaixo do horizonte: continua a névoa do horizonte, escurecendo (a neblina cobre o resto)
	vec3 rdh = rd;
	if (rdh.y < 0.0) {
		rdh = normalize(vec3(rd.x, 0.0, rd.z) + vec3(0.0, 0.002, 0.0));
	}
	// A reflexão do céu já passa por convolução. Oito segmentos são
	// suficientes para a radiância difusa e as resoluções menores.
	bool coarse = AT_CUBEMAP_PASS || economy;
	vec3 col = scatter(rdh, sd, mk, coarse) * sun_energy;
	// a lua também espalha um pouco de luz azulada
	vec3 md = normalize(moon_dir);
	if (night > 0.001 && md.y > -0.1) {
		col += scatter(rdh, md, mk, coarse) * sun_energy * night * 0.0025 * moon_light * vec3(0.8, 0.9, 1.15);
	}
	// fundo noturno e poluição luminosa no horizonte
	float hz = exp(-max(rdh.y, 0.0) * 7.0);
	col += vec3(0.0016, 0.0026, 0.0055) * night;
	col += city_glow * light_pollution * night * hz * 0.03;

	float up = max(rd.y, 0.0);
	float mu = dot(rd, sd);
	vec3 strans = direct_sun;

	// estrelas e Via Láctea (só de noite, só sem nuvem e longe das luzes)
	float stars_vis = night * (1.0 - light_pollution * 0.88) * smoothstep(0.0, 0.25, up);
	float cloud_a = 0.0;
	if (stars_vis > 0.001 && !AT_CUBEMAP_PASS) {
		float cr = cos(star_rot);
		float sr = sin(star_rot);
		vec3 sp = vec3(rd.x * cr - rd.z * sr, rd.y, rd.x * sr + rd.z * cr);
		vec3 cell = floor(sp * 220.0);
		float hs = h31(cell);
		if (hs > 0.985) {
			vec3 cp = (cell + 0.5 + (vec3(h31(cell + 3.1), h31(cell + 7.7), h31(cell + 1.3)) - 0.5) * 0.7) / 220.0;
			float d = length(sp - cp) * 220.0;
			float tw = 0.75 + 0.25 * sin(twinkle_time * (3.0 + hs * 20.0) + hs * 100.0);
			float mag = pow((hs - 0.985) / 0.015, 3.0);
			vec3 sc = mix(vec3(1.0, 0.82, 0.65), vec3(0.75, 0.85, 1.0), h31(cell + 9.0));
			col += sc * smoothstep(0.5, 0.0, d) * mag * tw * stars_vis * 0.35;
		}
		vec3 mw_n = normalize(vec3(0.35, 0.55, -0.76));
		float dist_mw = dot(sp, mw_n) / 0.16;
		float band = exp(-dist_mw * dist_mw);
		float mw = band * (0.55 + 0.45 * vnoise3(sp * 9.0)) * (1.0 - 0.6 * smoothstep(0.35, 0.8, vnoise3(sp * 22.0 + 4.0)) * band);
		col += vec3(0.75, 0.8, 1.0) * mw * stars_vis * 0.012;
	}

	// sol
	float sun_r = 0.0047 * 1.4;
	float dsun = acos(clamp(mu, -1.0, 1.0));
	if (dsun < sun_r && rd.y > -0.01) {
		float r = dsun / sun_r;
		float limb = 1.0 - 0.6 * (1.0 - sqrt(max(1.0 - r * r, 0.0)));
		col += strans * 30.0 * limb * smoothstep(1.0, 0.85, r);
	}
	// lua com fase: o disco é uma esfera iluminada pelo sol
	float mmu = dot(rd, md);
	float moon_r = 0.0045 * 1.8;
	float dmoon = acos(clamp(mmu, -1.0, 1.0));
	if (dmoon < moon_r && rd.y > -0.01) {
		vec3 t1 = normalize(cross(md, vec3(0.0, 1.0, 0.0) + vec3(0.0001)));
		vec3 t2 = cross(t1, md);
		vec2 q = vec2(dot(rd - md, t1), dot(rd - md, t2)) / moon_r;
		float z = sqrt(max(1.0 - dot(q, q), 0.0));
		vec3 n = normalize(t1 * q.x + t2 * q.y - md * z);
		// direção do sol vista da lua: pela fase (0 nova: sol atrás da lua; 0.5 cheia: sol atrás de nós)
		float ph = moon_phase * 2.0 * PI;
		vec3 ldir = normalize(md * cos(ph) - t1 * sin(ph));
		float lit = max(dot(-n, -ldir), 0.0);
		float maria = 0.75 + 0.25 * fbm(q * 3.0 + 11.0, 3);
		vec3 mcol = vec3(1.0, 0.97, 0.92) * (lit * maria * 1.6 + 0.015);
		col = mix(col, mcol, smoothstep(1.0, 0.92, length(q)) * smoothstep(-0.02, 0.05, md.y));
	}

	// nuvens
	if (rd.y > 0.0) {
		float t = 1.6 / max(rd.y, 0.03);            // km até a camada (base a ~1,6 km)
		vec2 p = rd.xz * t - cloud_offset;
		float dens = cumulus(p);
		float fade = exp(-t * 0.012) * smoothstep(0.0, 0.06, rd.y);
		// auto-sombra: densidade um pouco na direção do sol
		vec2 tos = normalize(sd.xz + vec2(0.0001)) * 0.35;
		float occl = 0.0;
		if (dens > 0.001 || cloud_cover > 0.75) occl = cumulus(p + tos);
		vec3 sunc = strans * sun_energy * 0.065;
		vec3 amb = cloud_ambient;
		// Sol rasante ilumina a franja quente das nuvens e deixa a base mais fria.
		float sunset = (1.0 - smoothstep(0.05, 0.36, sd.y)) * smoothstep(-0.12, 0.025, sd.y);
		float facing = 0.3 + 0.7 * max(mu, 0.0);
		amb *= mix(vec3(1.0), vec3(1.12, 0.83, 0.86), sunset * facing);
		sunc += vec3(0.17, 0.049, 0.022) * sunset * facing * (1.0 - cloud_dark);
		float silver = pow(max(mu, 0.0), 6.0) * (1.0 - dens) * 2.5;
		vec3 ccol = sunc * (1.0 - 0.7 * occl) * (0.65 + silver) + amb;
		ccol *= mix(1.0, 0.32, cloud_dark * dens);
		// Base mais baixa que a camada principal. Avança mais rápido e
		// forma cortinas escuras de precipitação sob o teto fechado.
		if (cloud_dark > 0.45) {
			vec2 low = rd.xz * (0.68 / max(rd.y, 0.025)) - cloud_offset * 1.22;
			float sheet = fbm(low * vec2(0.82, 1.65), coarse ? 2 : 4);
			float veil = smoothstep(0.45, 0.96, cloud_dark) * smoothstep(0.17, 0.77, sheet);
			ccol *= mix(vec3(1.0), vec3(0.47, 0.56, 0.68), veil);
		}
		// cidade acesa pinta a base das nuvens de laranja
		ccol += city_glow * light_pollution * night * 0.035 * (0.4 + dens);
		// relâmpago dentro da nuvem
		ccol += vec3(0.85, 0.88, 1.0) * flash * (0.35 + 0.65 * pow(max(dot(rd, normalize(flash_dir)), 0.0), 6.0)) * 6.0;
		cloud_a = clamp(dens * fade * 1.15, 0.0, 1.0);
		// céu fechado: um teto uniforme além dos flocos
		float deck = smoothstep(0.75, 1.0, cloud_cover) * smoothstep(0.0, 0.05, rd.y);
		cloud_a = max(cloud_a, deck * 0.97);
		col = mix(col, ccol, cloud_a);
		// cirros altos e finos
		if (cloud_a < 0.94) {
			vec2 pc = rd.xz * (8.0 / max(rd.y, 0.05)) * 0.18 - cloud_offset * 0.25;
			float ci = smoothstep(0.55, 0.95, fbm(vec2(pc.x * 0.6, pc.y * 2.2), coarse ? 3 : 5)) * cirrus * (1.0 - cloud_a);
			ci *= exp(-t * 0.004);
			col = mix(col, sunc * 1.1 + amb, ci * 0.6);
		}
	}

	// arco-íris: 40,7° a 42,3° do ponto oposto ao sol, só onde ainda chove e o sol aparece
	if (rainbow > 0.001 && rd.y > 0.0) {
		float a = degrees(acos(clamp(dot(rd, -sd), -1.0, 1.0)));
		float tb = (a - 40.4) / 2.2;
		if (tb > -0.2 && tb < 1.2) {
			float w = smoothstep(-0.2, 0.15, tb) * smoothstep(1.2, 0.85, tb);
			col += rainbow_col(1.0 - clamp(tb, 0.0, 1.0)) * w * rainbow * strans * 0.35;
		}
	}

	if (rd.y < 0.0) {
		col *= mix(1.0, 0.55, smoothstep(0.0, -0.3, rd.y));
	}
	COLOR = col * sky_exposure;
}
