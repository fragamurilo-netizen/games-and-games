shader_type spatial;
render_mode cull_back, diffuse_burley;

// Cada instância conserva a umidade, a semente, o avanço dos satélites e o
// volume. O tempo vem do lance gravado, inclusive na pausa e na câmera lenta.
varying vec4 state;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	state = COLOR;
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float wet = state.r;
	float seed = state.g;
	float pool = state.a;
	float phase = seed * 28.;
	float px = clamp(length(fwidth(p)), .006, .47);
	// O volume grande infiltra a trama. A gota rasante alonga a borda
	// na direção de chegada e deixa uma pequena cauda.
	float ridges = sin(p.y * 24. + phase) * cos(p.x * 13. - phase);
	vec2 core = p + vec2(.05 * (1. - pool), .023 * sin(11. * p.x + phase));
	float grain = hash21(floor(p * 53. + phase)) - .5;
	float d = length(core * vec2(1., 1.08)) + (.023 + .034 * pool) * ridges;
	d += (.042 * grain + .014 * cos(75. * p.y)) * (1. - smoothstep(.02, .14, px));
	vec2 tail = vec2((p.x - .34) * .48, p.y + .046 * sin(9. * p.x + phase));
	d = min(d, length(tail) + .28 + .086 * p.x + .22 * pool);
	float edge = .427 + .027 * pool;
	float aa = .58 * px;
	float center = 1. - smoothstep(edge - aa, edge + aa, d);
	float absorbed = 1. - smoothstep(edge, edge + .12 + aa, d);
	// Satélites distribuídos por gota, legíveis nos planos de detalhe.
	vec2 field = (p - vec2(.08, 0.)) * 6.5 / (.61 + .39 * state.b);
	vec2 cell = floor(field);
	float chance = hash21(cell + phase);
	vec2 c = .20 + .6 * vec2(hash21(cell + seed), hash21(cell + seed + 3.57));
	float r = .08 + .21 * chance * chance;
	float nearby = 1. - smoothstep(r - .03, r + max(.04, px * 3.2), length(fract(field) - c));
	nearby *= smoothstep(.84 + .09 * seed, .993, chance) * (1. - smoothstep(.79, .96, length(p)));
	nearby *= state.b * (1. - pool) * (1. - smoothstep(.055, .19, px));
	float opacity = max(center, max(.27 * absorbed, nearby));
	float fresh = wet * (1. - smoothstep(.06, .48, d));
	float glaze = fresh * fresh;
	vec3 color = mix(vec3(.101, .013, .011), vec3(.38, .009, .017), wet);
	color *= 1. - .27 * pool - .22 * fresh + .07 * ridges + .13 * grain;
	ALBEDO = color;
	ALPHA = opacity * (.70 + .27 * wet);
	ROUGHNESS = mix(.91, .26, glaze);
	SPECULAR = .17 + .34 * glaze;
}
