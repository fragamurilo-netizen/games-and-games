// Cabelo e barba da luta 3D no espaço do molde (CUSTOM0, em decímetros). A pele usa os mesmos
// campos para a raiz e o degradê, e as camadas de fio para o volume. Olhos em (1.35, 7.28, 0.31),
// topo da cabeça em y 8.49, queixo em y 6.19.
uniform vec4 hair_a = vec4(0.); // alto, lados, franja, topete
uniform vec4 hair_b = vec4(0.); // degradê, crista, topo reto, risca
uniform vec4 hair_c = vec4(0.); // cacho, fileiras de trança, cobertura, contorno marcado
uniform float soft_line = 0.; // 1: implantação arredondada e fina, sem entradas
uniform vec4 tie = vec4(0.); // ponto onde o cabelo é preso e o quanto ele é puxado para lá
uniform vec4 hair_d = vec4(8.03, 0., 0., 0.); // linha da testa, entradas, coroa rala
uniform sampler2D fur_map : hint_default_black, filter_linear, repeat_disable; // barba (r) e cabelo (g) medidos na foto
uniform float furred = 0.;
uniform vec4 beard_a = vec4(0.); // bochecha, costeleta, mandíbula, queixo
uniform vec4 beard_b = vec4(0.); // bigode, mosca, pescoço, comprimento
uniform vec4 beard_c = vec4(0.); // cobertura, falhas, contorno, desenho próprio

// O rosto aberto em volta de um eixo dentro da cabeça: 0 e 1 são os lados, 0,5 é o nariz.
vec2 face_uv(vec3 p) {
	return vec2(.5 - atan(p.z, p.x - .45) / 3.5, (8.45 - p.y) / 2.5);
}

float hh(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float hn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3. - 2. * f);
	vec4 a = vec4(hh(i), hh(i + vec3(1., 0., 0.)), hh(i + vec3(0., 1., 0.)), hh(i + vec3(1., 1., 0.)));
	vec4 b = vec4(hh(i + vec3(0., 0., 1.)), hh(i + vec3(1., 0., 1.)), hh(i + vec3(0., 1., 1.)), hh(i + vec3(1.)));
	vec4 c = mix(a, b, f.z);
	vec2 d = mix(c.xz, c.yw, f.x);
	return mix(d.x, d.y, f.y);
}

float smin(float a, float b, float k) {
	float h = clamp(.5 + .5 * (b - a) / k, 0., 1.);
	return mix(b, a, h) - k * h * (1. - h);
}

// Risco do pente no cabelo preso: fios que convergem para o elástico. x: volta, y: caminho.
vec2 pulled(vec3 p) {
	vec3 a = normalize(tie.xyz - vec3(.50, 7.40, 0.));
	vec3 u = normalize(vec3(a.y, -a.x, 0.));
	vec3 d = p - tie.xyz;
	return vec2(atan(d.z, dot(d, u)), length(d));
}

// Distância (positiva dentro) até a borda da implantação do cabelo.
float hair_edge(vec3 p) {
	float z = abs(p.z);
	// Testa com entradas, têmpora que desce até a costeleta e nuca que passa por trás da orelha.
	float front = hair_d.x - hair_a.z * .10 + mix(.06 + .26 * hair_d.y, -.10, soft_line) * smoothstep(.14, .48, z);
	float line = p.y - front - .06 * (hn(p * 6.) - .5) - .03 * (hn(p * 21.) - .5);
	float side = mix(mix(.84, .62, soft_line), .98, smoothstep(7.36, mix(7.62, 7.78, soft_line), p.y)) + mix(.20, .26, soft_line) * smoothstep(7.70, 8.08, p.y);
	// União suave da testa com a lateral: a têmpora faz curva, não bico.
	float rim = -smin(-(line + .01), -(side - p.x), mix(.16, .30, soft_line));
	if (furred > .0 && p.x > .5 && p.y > 7.3) {
		vec2 uv = face_uv(p);
		float mine = 1. - smoothstep(.20, .29, abs(uv.x - .5));
		if (mine > .0) rim = mix(rim, max((texture(fur_map, uv).g - .5) * .30, (p.y - 8.10) * .8) + .04 * (hn(p * 21.) - .5), mine * furred);
	}
	float nape = mix(6.50, 6.98, smoothstep(-.15, .62, p.x));
	return smin(rim, p.y - nape, .08);
}

// 0 fora, 1 cobertura cheia; já com o degradê das laterais.
float hair_cover(vec3 p, float ear) {
	if (hair_c.z <= .0) return 0.;
	float soft = mix(mix(.13, .20, soft_line), .04, hair_c.w);
	float n = (hn(p * 9.) - .5) * .09 * (1. - hair_c.w);
	float k = smoothstep(-.015, soft, hair_edge(p) + n) * (1. - smoothstep(.45, .8, ear));
	if (hair_b.x > .5) {
		// Degradê baixo, médio e alto: raspado junto da orelha, cheio perto do alto.
		float from = hair_b.x > 2.5 ? 7.52 : (hair_b.x > 1.5 ? 7.34 : 7.10);
		float fade = smoothstep(from - .52, from + .34, p.y + .16 * smoothstep(.2, -.5, p.x));
		k *= mix(hair_b.x > 1.5 ? .10 : .22, 1., fade);
	}
	k *= 1. - .6 * hair_d.z * smoothstep(8.05, 8.4, p.y) * smoothstep(1.1, .5, p.x);
	if (hair_b.y > .5) k *= mix(.0, 1., 1. - smoothstep(.2, .3, abs(p.z)));
	if (hair_b.w > 1.5) k *= smoothstep(.012, .03, abs(p.z - .36));
	if (hair_c.y > .5) {
		float lane = p.z * hair_c.y * .72 / (1. + .25 * max(0., 7.9 - p.y));
		k *= .3 + .7 * smoothstep(.06, .2, abs(fract(lane) - .5) < .5 ? .5 - abs(fract(lane) - .5) : 0.);
	}
	return k * hair_c.z;
}

// Comprimento do fio (dm) na raiz `p`.
float hair_length(vec3 p) {
	float up = smoothstep(7.55, 8.15, p.y);
	// O alto cresce para cima; quase nada da altura vai para os lados.
	float len = mix(hair_a.y, mix(hair_a.x, hair_a.y, .55 * smoothstep(.30, .62, abs(p.z))), up);
	len *= mix(1., .55 + .9 * smoothstep(.4, 1.25, p.x), hair_a.w * up);
	if (hair_b.x > .5) len *= mix(.03, 1., smoothstep(7.25, 8.0, p.y + (hair_b.x > 2.5 ? -.12 : (hair_b.x > 1.5 ? .04 : .24))));
	if (hair_b.z > .5) len = max(.0, mix(len, 8.55 + hair_a.x - p.y, up));
	if (hair_b.w > .5) len *= .55 + .45 * smoothstep(.0, .12, abs(p.z - .36));
	if (hair_c.y > .5) {
		float lane = p.z * hair_c.y * .72 / (1. + .25 * max(0., 7.9 - p.y));
		float q = abs(fract(lane) - .5) * 2.;
		len = .10 * sqrt(max(0., 1. - q * q)) * (.72 + .28 * sin(p.x * 34. + p.y * 21.));
	}
	return len * smoothstep(-.02, mix(.30, .42, soft_line), hair_edge(p));
}

float beard_cover(vec3 p, float ear) {
	if (beard_c.x <= .0 || p.y > 7.45 || p.x < .45) return 0.;
	float z = abs(p.z);
	float n = (hn(p * 8.) - .5);
	// Linha da bochecha: desce da costeleta até o canto da boca.
	float run = smoothstep(.72, 1.36, p.x);
	float line = mix(7.16, 6.70, smoothstep(.72, 1.24, p.x)) + .22 * beard_a.x * run * smoothstep(.2, .5, z);
	line -= .42 * (1. - beard_a.y) * smoothstep(1.24, .94, p.x);
	float curve = beard_c.z * .05 * sin(run * 3.14);
	float jawy = smoothstep(-.04, .15, line - curve - p.y + n * .09 * (1. - beard_c.z));
	float neck = mix(6.24, 6.02, smoothstep(.75, 1.2, p.x)) - .34 * beard_b.z;
	float low = smoothstep(neck - .10, neck + .16, p.y + n * .12);
	float ahead = smoothstep(.62, .74, p.x) * (1. - smoothstep(.45, .8, ear));
	float side = smoothstep(1.12, .96, p.x) * beard_a.y;
	float jaw = smoothstep(.96, 1.1, p.x) * smoothstep(.24, .34, z) * beard_a.z;
	float chin = (1. - smoothstep(.27, .38, z)) * smoothstep(6.49, 6.42, p.y) * beard_a.w * step(.9, p.x);
	float k = max(max(side, jaw), chin) * jawy * low * ahead;
	float soul = (1. - smoothstep(.05, .1, z)) * smoothstep(6.34, 6.39, p.y) * smoothstep(6.49, 6.45, p.y) * step(1.2, p.x) * beard_b.y;
	k = max(k, soul);
	// Bigode, com a ligação até o cavanhaque nos cantos da boca.
	if (beard_b.x > .5) {
		float top = 6.885 - 1.0 * z * z + n * .05;
		float must = smoothstep(top + .03, top - .06, p.y) * smoothstep(6.70 - .34 * max(0., z - .1), 6.76 - .34 * max(0., z - .1), p.y);
		must *= (1. - smoothstep(.27, .42, z)) * step(1.15, p.x);
		k = max(k, must);
		if (beard_a.w > .3 || beard_b.x > 2.5) {
			float corner = smoothstep(.21, .27, z) * (1. - smoothstep(.31, .37, z));
			corner *= smoothstep(6.28, 6.4, p.y) * smoothstep(6.84, 6.70, p.y + n * .06) * step(1.15, p.x);
			k = max(k, corner);
		}
	}
	// O vermelho dos lábios fica limpo.
	vec2 lip = vec2(p.z / .245, (p.y - 6.605) / (p.y > 6.605 ? .098 : .118));
	k *= smoothstep(.95, 1.30, length(lip) + n * .25 + step(p.x, 1.15) * 2.);
	if (furred > .0) {
		vec2 uv = face_uv(p);
		float mine = (1. - smoothstep(.17, .26, abs(uv.x - .5))) * smoothstep(6.05, 6.2, p.y) * furred;
		k = mix(k, texture(fur_map, uv).r * step(1.02 - .5 * step(.2, z), p.x), mine);
	}
	k *= 1. - beard_c.y * (1. - furred) * smoothstep(.42, .7, hn(p * 4.3 + 7.));
	return clamp(k, 0., 1.) * beard_c.x;
}

float beard_length(vec3 p) {
	float front = smoothstep(.72, 1.35, p.x);
	float low = smoothstep(6.95, 6.32, p.y);
	// Barba curta medida na foto já está pintada na pele: os fios só dão a borda e o volume.
	return mix(.045, .06 + beard_b.w * 1.55, front * low) * mix(1., mix(.42, 1., smoothstep(.10, .30, beard_b.w)), furred) * smoothstep(.0, .5, beard_cover(p, 0.));
}
