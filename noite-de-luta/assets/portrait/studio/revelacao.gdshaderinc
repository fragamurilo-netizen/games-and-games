// A mesma resposta para a cabeça e o busto, inclusive no ensaio de meio corpo.
// A curva opera em luminância. Curvas RGB separadas deixam a pele escura cor
// de cobre e apagam a sombra no canal vermelho da pele clara.
vec3 develop(vec3 c) {
	c = max(c, vec3(0.0));
	float y = luma(c);
	float f = clamp(y, 0.0, 1.0);
	float value = f + 0.105 * f * (1.0 - f) + 0.32 * f * (1.0 - f) * (2.0 * f - 1.0);
	// Ombro contínuo e monotônico até nos reflexos acima de 1.0.
	// A exposição antiga invertia a ordem das luzes muito fortes.
	float top = max(y - 0.63, 0.0);
	if (top > 0.0) {
		value = 0.673862 + 1.10 * top / (1.0 + 1.54 * top);
	}
	float deep = 1.0 - smoothstep(0.03, 0.40, y);
	vec3 fill = vec3(0.006, 0.006, 0.007) * deep;
	float chroma = (1.09 - 0.09 * deep) * (1.0 - 0.36 * smoothstep(0.67, 0.95, y));
	// Comprime a cor inteira quando o canal mais claro se aproxima
	// do limite. Recortar só o vermelho deixa as têmporas amarelas.
	float headroom = max(max(c.r, max(c.g, c.b)) - y, 0.001);
	chroma = min(chroma, max(0.0, 0.999 - value) / headroom);
	return clamp(vec3(value) + (c - y) * chroma + fill, 0.0, 1.0);
}

// A mesma luz de imprensa alcança rosto, cabelo, pescoço e ombros.
// u vai da têmpora esquerda (-1) à direita (+1), inclusive com giro.
vec3 session_light(vec3 c, float u, float mode, float edge) {
	if (mode == 1.0) {
		float fill = smoothstep(-0.47, 0.63, u);
		c *= mix(vec3(1.09, 1.045, 0.981), vec3(0.65, 0.73, 0.85), fill);
		c += (1.0 - c) * mix(vec3(0.55, 0.33, 0.17), vec3(0.33, 0.53, 0.84), fill) * edge;
	} else if (mode == 2.0) {
		float fill = 0.055 + 0.131 * smoothstep(-0.4, 0.95, u);
		c += (1.0 - c) * vec3(1.10, 0.94, 0.84) * fill * smoothstep(0.01, 0.35, luma(c));
		c += (1.0 - c) * vec3(0.57, 0.51, 0.45) * edge;
	} else if (mode == 3.0) {
		// Dois refletores de arena atrás do atleta, uma fonte dourada
		// à esquerda do quadro e uma branca do lado oposto.
		float fill = smoothstep(-0.48, 0.74, u);
		c *= mix(vec3(1.072, 1.049, 1.02), vec3(0.77, 0.78, 0.82), fill);
		c += (1.0 - c) * mix(vec3(0.86, 0.58, 0.29), vec3(0.50, 0.58, 0.72), fill) * edge;
	}
	return c;
}

// Frequências fixadas à superfície. As mais finas desaparecem na miniatura.
float grain_at(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float pores(vec2 p, float footprint) {
	float coarse = grain_at(floor(p * 214.0)) - 0.5;
	float fine = grain_at(floor(p * 503.0)) - 0.5;
	return coarse * (1.0 - smoothstep(0.0029, 0.0070, footprint))
		+ fine * (1.0 - smoothstep(0.0014, 0.0038, footprint));
}

// Interpolação cúbica de pigmento em escala intermediária entre
// as manchas do doador e os poros. Sem texturas extras por atleta.
float pigment_field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(grain_at(i), grain_at(i + vec2(1.0, 0.0)), f.x),
		mix(grain_at(i + vec2(0.0, 1.0)), grain_at(i + vec2(1.0)), f.x), f.y) - 0.5;
}

float capillaries(vec2 p, float footprint) {
	float broad_color = pigment_field(p * 37.0);
	float speckles = pigment_field(p * 109.0);
	return broad_color * (1.0 - smoothstep(0.008, 0.017, footprint))
		+ 0.63 * speckles * (1.0 - smoothstep(0.003, 0.008, footprint));
}

// Sombra do queixo e tiras laterais no pescoço, a mesma conta na cabeça e no
// corpo. p em alturas de cabeça a partir do queixo. Nas fotos oficiais a
// garganta mede 0,3 do rosto sob o queixo e volta à luz cheia na clavícula,
// enquanto a borda do pescoço fica tão clara quanto a bochecha.
vec3 neck_light(vec3 c, vec2 p, float half_width, float tone) {
	float across = abs(p.x) / max(0.10, half_width);
	// Penumbra em arco: funda no meio, some antes do trapézio. Sem borda reta.
	float fall = max(0.0, p.y + 0.02) / 0.27;
	float depth = smoothstep(-0.13, -0.02, p.y) * exp(-1.55 * fall * fall);
	float core = exp(-0.95 * across * across * (1.0 + 2.4 * max(0.0, p.y)));
	vec3 absorb = mix(vec3(0.47, 0.55, 0.58), vec3(0.53, 0.58, 0.60), 1.0 - tone);
	c *= 1.0 - absorb * depth * core;
	float strip = exp(-pow((across - 0.93) / 0.17, 2.0)) * smoothstep(-0.16, 0.0, p.y) * (1.0 - smoothstep(0.05, 0.16, p.y));
	return c + (1.0 - c) * vec3(0.98, 0.95, 0.92) * 0.20 * strip * (0.45 + 0.85 * tone);
}
