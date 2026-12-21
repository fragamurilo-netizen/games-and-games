// O mesmo tempo no mapa inteiro, publicado por Weather. x = chuva, y = água
// acumulada, z = qualidade (0..3), w = agitação com rajadas. cv_wet é a umidade
// do material poroso, que continua escuro depois que as poças já escoaram.
global uniform vec4 cv_weather;

float cv_drop_hash(vec2 cell) {
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	h += dot(h, h.yzx + 19.19);
	return fract((h.x + h.y) * h.z);
}

// Valor e as duas derivadas analíticas. Uma só interpolação para a inclinação
// da água, sem repetir a amostragem para duas posições vizinhas.
vec3 cv_water_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = cv_drop_hash(cell);
	float b = cv_drop_hash(cell + vec2(1, 0));
	float c = cv_drop_hash(cell + vec2(0, 1));
	float d = cv_drop_hash(cell + vec2(1, 1));
	float k = a + d - b - c;
	vec2 grad = vec2(b - a, c - a) + k * u.yx;
	return vec3(a + (b - a) * u.x + grad.y * u.y, du * grad);
}

// Um impacto muda de posição a cada ciclo. O centro e a atenuação limitam
// o anel ao interior da célula. As malhas de cada camada têm escalas distintas.
vec2 cv_ripples(vec2 p, float px, float t, float intensity) {
	float resolved = 1.0 - smoothstep(0.052, 0.16, px);
	if (intensity < 0.01 || resolved < 0.001) return vec2(0.0);
	vec2 slope = vec2(0.0);
	int layers = 1 + int(cv_weather.z >= 1.0) + int(cv_weather.z >= 2.0 && intensity > 0.4);
	for (int i = 0; i < layers; i++) {
		float fi = float(i);
		float drop_scale = 1.19 + 0.41 * fi;
		vec2 grid = p * drop_scale + vec2(1.37, 2.81) * fi;
		vec2 cell = floor(grid);
		float cycle = t * (1.34 + 0.31 * fi) + cv_drop_hash(cell);
		float age = fract(cycle);
		vec2 seed = cell + mod(floor(cycle), 1531.0) * vec2(0.37, 1.31);
		vec2 center = 0.35 + 0.30 * vec2(cv_drop_hash(seed + 5.2), cv_drop_hash(seed - 3.6));
		vec2 offset = fract(grid) - center;
		float r = length(offset);
		float width = 0.041 + min(px * drop_scale * 0.54, 0.085);
		float x = (r - 0.325 * age) / width;
		float envelope = smoothstep(0.0, 0.08, age) * (1.0 - age) * (1.0 - smoothstep(0.29, 0.35, r));
		// As duas faces da crista desviam o reflexo em sentidos opostos.
		float ring = clamp(x, -1.0, 1.0) * max(0.0, 1.0 - x * x * 0.35);
		float density = i < 2 ? 1.0 : smoothstep(0.4, 0.68, intensity);
		slope += offset * (ring * envelope * density / max(r, 0.001));
	}
	return slope * resolved * intensity;
}

// Coordenadas do mundo, inclusive sobre tinta, emendas e cruzamentos. O nível
// sobe devagar, ocupa primeiro a sarjeta e recua nas rampas onde há escoamento.
void cv_puddle(vec2 p, float px, float basin, float up, mat3 view_mat,
		inout vec3 n, inout vec3 color, inout float pool_rough) {
	float level = cv_weather.y * smoothstep(0.976, 0.999, up);
	if (level < 0.005 || px > 1.2) return;
	float low = 0.72 * cv_water_noise(p * 0.32 + 31.0).x + 0.28 * cv_water_noise(p * 1.03 - 4.2).x;
	float gap = low + basin - mix(0.87, 0.505, level);
	float feather = 0.028 + min(px, 0.34) * 0.30;
	float water = smoothstep(-feather, feather, gap) * smoothstep(0.0, 0.24, level);
	water *= 1.0 - smoothstep(0.44, 1.2, px);
	if (water < 0.001) return;
	vec2 wave = cv_ripples(p, px, TIME, cv_weather.x);
	vec3 surface = normalize(view_mat * vec3(-wave.x * 0.34, 1.0, -wave.y * 0.34));
	n = normalize(mix(n, surface, water));
	// Mantém a via opaca para receber os reflexos de tela e do céu. Reflexo
	// mais nítido no centro da poça, disperso na faixa úmida e sob o temporal.
	color *= 1.0 - water * 0.38;
	pool_rough = mix(pool_rough, 0.046 + cv_weather.x * 0.075 + dot(wave, wave) * 0.065, water);
}
