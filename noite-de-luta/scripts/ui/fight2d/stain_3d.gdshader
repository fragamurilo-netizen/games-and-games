shader_type spatial;
render_mode cull_back, diffuse_burley;

// Cada instância conserva a umidade, a semente, o avanço dos satélites e o
// volume. O tempo vem do lance gravado, inclusive na pausa e na câmera lenta.
varying vec4 state;
varying vec2 local;
varying vec4 landing;
varying vec2 last_drop;

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	state = COLOR;
	local = VERTEX.xz * 2.;
	// Mesmos pontos de retorno de _rebound. Cálculo por vértice no GL.
	float a = 5.8 * state.g;
	landing = vec4(.820 * vec2(cos(a),sin(a)), .762 * vec2(cos(a+2.22),sin(a+2.22)));
	last_drop = .704 * vec2(cos(a+4.44),sin(a+4.44));
}

void fragment() {
	vec2 p = local;
	float wet = state.r;
	float seed = state.g;
	float pool = step(.9,state.a);
	float force = state.a * 1.33333 * (1. - pool);
	float phase = seed * 28.;
	float px = clamp(length(fwidth(p)), .006, .47);
	// O volume grande infiltra a trama. A gota rasante alonga a borda
	// na direção de chegada e deixa uma pequena cauda.
	float ridges = sin(p.y * 24. + phase) * cos(p.x * 13. - phase);
	vec2 core = p + vec2(.05 * (1. - pool), .023 * sin(11. * p.x + phase));
	float grain = hash21(floor(p * 53. + phase)) - .5;
	float fine = 1. - smoothstep(.02, .14, px);
	float threads = hash21(floor(p * vec2(51.,16.) + phase)) - .5;
	float d = length(core * vec2(1., 1.08)) + (.019 + .033 * pool) * ridges;
	d += (.055 * grain + .044 * threads + .009 * cos(75. * p.y)) * fine;
	vec2 tail = vec2((p.x - .34) * .48, p.y + .046 * sin(9. * p.x + phase));
	d = min(d, length(tail) + .276 + .085 * p.x + .22 * pool + .054 * seed);
	float edge = .427 + .027 * pool;
	float aa = .58 * px;
	float center = 1. - smoothstep(edge - aa, edge + aa, d);
	float absorbed = 1. - smoothstep(edge, edge + .094 + aa + .055 * (1. - wet), d + .058 * threads * fine);
	// Satélites distribuídos por gota, legíveis nos planos de detalhe.
	vec2 field = (p - vec2(.08, 0.)) * 6.5 / (.61 + .39 * state.b);
	vec2 cell = floor(field);
	float chance = hash21(cell + phase);
	vec2 c = .20 + .6 * vec2(hash21(cell + seed), hash21(cell + seed + 3.57));
	float r = .08 + .21 * chance * chance;
	float nearby = 1. - smoothstep(r - .03, r + max(.04, px * 3.2), length(fract(field) - c));
	nearby *= smoothstep(.84 + .09 * seed, .993, chance) * (1. - smoothstep(.79, .96, length(p)));
	nearby *= state.b * (1. - pool) * (1. - smoothstep(.055, .19, px));
	// O rebote só deixa a marca destacada quando a gota volta à lona.
	float landing_d = min(length(p-landing.xy)-.057, min(length(p-landing.zw)-.044, length(p-last_drop)-.035));
	float rebound = 1. - smoothstep(-aa, aa, landing_d + .007 * grain);
	nearby = max(nearby, rebound * force * smoothstep(.64,.99,state.b) * (1. - smoothstep(.09,.36,px)));
	float opacity = max(center, max(.29 * absorbed, nearby));
	// A borda oxida primeiro, enquanto o centro ainda reflete a luz.
	float rim = smoothstep(edge-.14-aa,edge+aa,d);
	float drying = (1. - wet) * (1. + rim * 1.35 + .37 * threads * fine);
	float film = 1. - smoothstep(.05,1.02,drying);
	float fresh = film * (1. - smoothstep(.19, .46, d + .018 * ridges));
	float glaze = fresh * fresh;
	vec3 color = mix(vec3(.115,.018,.008),vec3(.408,.006,.013),film);
	color *= 1. - .24 * pool - .28 * fresh - .22 * rim + .074 * ridges + (.115 * grain + .084 * threads) * fine;
	// Pouca espessura no menisco, sem fazer a mancha parecer elevada.
	vec2 slope = core * (.22 * fresh * smoothstep(.09,.40,d));
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	ALBEDO = color;
	ALPHA = opacity * (.81 + .16 * wet);
	ROUGHNESS = mix(.94, .23, glaze);
	SPECULAR = .17 + .34 * glaze;
}
