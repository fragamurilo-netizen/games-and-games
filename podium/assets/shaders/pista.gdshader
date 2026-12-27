shader_type spatial;
// Pista de skate: concreto alisado com juntas serradas, pintura gasta, granito encerado de tanto raspar, laterais de forma e calçada.
// UV.x material (0 concreto, 1 pintura, 2 granito, 3 lateral, 4 degrau, 5 calçada, 6 azulejo), UV.y gasto de borda, UV2 metros na superfície.
uniform sampler2D relevo : filter_linear_mipmap_anisotropic, repeat_enable;   // R, G normal; B aspereza; A cor
uniform bool photo = false;
varying flat float mt;
varying vec3 wp;

void vertex() {
	mt = UV.x;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return n(p) * 0.52 + n(p * 2.17 + 7.1) * 0.30 + n(p * 4.6 + 3.3) * 0.18; }

// linha fina que se repete a cada `passo`, com a largura do pixel quando está longe
float grade(float x, float passo, float larg, float w) {
	float d = abs(fract(x / passo + 0.5) - 0.5) * passo;
	return clamp((larg * 0.5 - d) / w + 0.5, 0.0, 1.0) * min(1.0, larg / max(w * 0.7, 0.0001));
}

void fragment() {
	int m = int(mt + 0.5);
	vec2 p = UV2;
	vec2 w = max(fwidth(p), vec2(0.0003));
	float px = max(w.x, w.y);
	float perto = clamp(1.3 - px * 130.0, 0.0, 1.0);
	float medio = clamp(1.4 - px * 22.0, 0.0, 1.0);
	float uso = UV.y;
	vec3 c = COLOR.rgb;
	float r = 0.62;
	float rn = 0.30;                 // força do relevo
	float ao = 1.0;
	vec4 t = texture(relevo, p * 0.62);
	vec4 t2 = texture(relevo, p * 0.137 + 0.31);
	float nuvem = fb(p * 0.42);
	float graos = (h(floor(p * 380.0)) - 0.5) * perto;

	if (m == 0 || m == 1 || m == 4) {
		// concreto alisado: nuvens claras do desempeno, manchas e poros
		vec3 k = c * (0.86 + 0.26 * nuvem) * (0.94 + 0.12 * t2.a) * (0.93 + 0.14 * t.a);
		float polido = smoothstep(0.35, 0.75, fb(p * 0.9 + 3.0));
		r = 0.66 - 0.20 * polido;
		if (photo) {
			// Matriz de cimento escurecida pelo tráfego, borda polida.
			float pores = mix(t.a, t2.a, 0.38);
			k *= 1.0 + (pores - 0.5) * (0.61 - 0.28 * polido);
			r = mix(r, t.b, 0.54) + 0.12 * (0.5 - pores) - 0.11 * uso;
			rn = 0.98;
		}
		k *= 1.0 + graos * 0.10;
		if (m == 1) {
			// tinta de piso: fina, falha onde a roda passa
			float falha = smoothstep(0.60, 0.74, fb(p * 3.1) * 0.7 + fb(p * 17.0) * 0.3 + uso * 0.18);
			k = mix(c * (0.90 + 0.16 * nuvem) * (0.96 + 0.08 * t.a), vec3(0.42, 0.40, 0.37) * (0.8 + 0.3 * nuvem), falha * 0.62 * max(medio, 0.4));
			r = mix(0.52, 0.70, falha);
			rn = 0.20;
		}
		c = k;
		if (m != 4) {
			// juntas serradas a cada 3 m, com o pó que fica nelas
			float j = max(grade(p.x, 3.0, 0.007, w.x), grade(p.y, 3.0, 0.007, w.y));
			vec2 dj = abs(fract(p / 3.0 + 0.5) - 0.5) * 3.0;
			float po = exp(-min(dj.x, dj.y) * 16.0) * (0.3 + 0.9 * fb(p * 5.0));
			c *= 1.0 - 0.13 * po;
			c *= 1.0 - 0.72 * j;
			// riscos de roda: pares longos e curvos
			for (int i = 0; i < 2; i++) {
				float a = i == 0 ? 0.35 : 1.45;
				vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
				float o = q.x + 1.1 * n(q * vec2(0.23, 0.17) + float(i) * 9.0) + 0.16 * n(q * vec2(0.9, 0.6));
				float l = floor(o / 1.7);
				float d = abs(fract(o / 1.7) - 0.5) * 1.7;
				float par = max(1.0 - smoothstep(0.006, 0.020 + px, abs(d - 0.085)), 0.0);
				par *= smoothstep(0.52, 0.72, n(vec2(l * 7.3, q.y * 0.35))) * medio;
				c *= 1.0 - 0.20 * par;
				r -= 0.06 * par;
			}
		} else {
			c *= 0.92 + 0.10 * t.a;
			r = 0.80;
			rn = 0.5;
		}
		// perto da borda de cima: borracha e cera arrastadas na direção da subida
		float raspa = smoothstep(0.50, 0.80, fb(vec2(p.x * 7.0, p.y * 0.9)) + uso * 0.22) * uso;
		c *= 1.0 - 0.52 * raspa;
		r -= 0.16 * raspa;
	} else if (m == 2) {
		// granito polido: cristais em três tamanhos; a quina escurece de cera
		float g1 = h(floor(p * 210.0));
		float g2 = n(p * 95.0);
		vec3 g = c * (0.82 + 0.30 * g2);
		g = mix(g, vec3(0.030), step(0.86, g1) * perto * 0.85);
		g = mix(g, vec3(0.72, 0.70, 0.67), step(g1, 0.12) * perto * 0.7);
		g *= 0.93 + 0.14 * nuvem;
		float cera = uso * smoothstep(0.30, 0.70, fb(p * vec2(3.0, 1.3) + 2.0));
		c = g * (1.0 - 0.62 * cera);
		r = 0.30 - 0.12 * cera + 0.10 * nuvem;
		rn = 0.08;
		float j = grade(p.y, 1.6, 0.005, w.y);
		c *= 1.0 - 0.6 * j;
	} else if (m == 3) {
		// lateral moldada: emenda das chapas, furos dos tirantes, escorrido de chuva e pé sujo
		float esc = fb(vec2(p.x * 5.0, p.y * 0.55));
		c *= (0.80 + 0.32 * esc) * (0.92 + 0.14 * t.a);
		c *= 1.0 - 0.45 * grade(p.x, 1.22, 0.006, w.x);
		vec2 f = (fract(p / vec2(0.61, 0.61) + vec2(0.5, 0.25)) - 0.5) * 0.61;
		c *= 1.0 - 0.6 * (1.0 - smoothstep(0.010, 0.014 + px, length(f))) * medio;
		c *= 1.0 + graos * 0.12;
		r = 0.82;
		rn = 0.55;
	} else if (m == 5) {
		// calçada de placas assentadas em fiada
		vec2 s = vec2(0.60, 0.30);
		float fi = floor(p.y / s.y);
		vec2 q = vec2(p.x + 0.3 * mod(fi, 2.0), p.y);
		vec2 id = floor(q / s);
		c *= 0.84 + 0.26 * h(id) + 0.10 * (nuvem - 0.5);
		c *= (0.90 + 0.18 * t.a) * (1.0 + graos * 0.10);
		c *= 1.0 - 0.55 * max(grade(q.x, s.x, 0.008, w.x), grade(q.y, s.y, 0.008, w.y));
		r = 0.80;
		rn = 0.4;
	} else {
		// azulejo de borda de piscina
		vec2 s = vec2(0.10);
		vec2 id = floor(p / s);
		c *= 0.80 + 0.36 * h(id + 3.0);
		float j = max(grade(p.x, s.x, 0.005, w.x), grade(p.y, s.y, 0.005, w.y));
		c = mix(c, vec3(0.55, 0.53, 0.50), j * 0.8);
		r = mix(0.16, 0.7, j);
		rn = 0.04;
		c *= 1.0 - 0.30 * uso * smoothstep(0.45, 0.8, fb(p * vec2(6.0, 1.0)));
	}
	if (m == 2 || m == 3) {
		ao = 0.62 + 0.38 * smoothstep(0.0, 0.16, wp.y - floor(wp.y / 1.2 + 0.02) * 1.2);
	}
	// relevo pela textura, no plano da própria superfície
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec2 ux = dFdx(p);
	vec2 uy = dFdy(p);
	float det = ux.x * uy.y - ux.y * uy.x;
	if (abs(det) > 1e-12) {
		vec3 T = normalize((dx * uy.y - dy * ux.y) / det);
		vec3 B = normalize((dy * ux.x - dx * uy.x) / det);
		vec2 g = (t.rg - 0.5) * rn * medio + (t2.rg - 0.5) * rn * 0.5;
		NORMAL = normalize(NORMAL - T * g.x - B * g.y);
	}
	ALBEDO = clamp(c, vec3(0.0), vec3(0.86)) * ao;
	ROUGHNESS = clamp(r, 0.12, 1.0);
	SPECULAR = 0.42;
	AO = ao;
}
