shader_type spatial;
render_mode cull_back, diffuse_burley;
#include "cor_saida.gdshaderinc"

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

// A marca parcial acompanha a largura do apoio. As cristas do antepé
// imprimem arcos com falhas. Nas pisadas seguintes só resta o centro.
float sole_ink(vec2 uv, float coverage, float seed, float pixel, float detail) {
	float span = .37 + .51 * coverage;
	vec2 q = uv * vec2(1.45,1.3);
	q.y -= .4 * seed - .2;
	float u = q.y / span;
	float local_x = q.x - .09 * u + .14 * u*u;
	float noise = hash21(floor(q*38. + seed)) - .5;
	float grain = hash21(floor(q*vec2(59.,123.) + seed)) - .5;
	float boundary = .073 * sin(26. * u + 18. * seed) + .27 * noise * detail;
	float pressed = length(vec2(local_x / (.24 + .16 * coverage), u)) + boundary;
	float aa = min(1., 2. * pixel);
	float body = 1. - smoothstep(.73-aa,1.04+aa,pressed);
	float ridges = cos(63. * (local_x - .067 * u*u) + 12. * seed);
	float print = body * (.74 + detail * (.17 * ridges + .42 * grain));
	for(int i = 0; i < 5; i++) {
		float k = float(i);
		vec2 c = vec2(.8 - .055*k,(.61 - .3*k)*span);
		float d = length((q-c) * vec2(1.,1.14)) - coverage * (.19 - .024*k);
		float toe = 1. - smoothstep(-.048 - pixel,.011 + pixel,d + .15 * boundary);
		print = max(print, toe * (.75 - .12*k + .36 * grain * detail));
	}
	return print * coverage;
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
	// Coroa da batida: dedos curtos na borda, mais compridos quando a gota cai de alto ou de lado.
	float round_a = atan(core.y, core.x);
	float spikes = pow(.5 + .5 * sin(round_a * floor(7. + 6. * fract(seed * 17.)) + phase), 5.) * (.55 + .45 * sin(round_a * 3. + phase * 2.));
	d -= (1. - pool) * (.030 + .105 * force) * spikes * smoothstep(.16, .40, length(core));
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
	vec3 color = mix(vec3(.105,.020,.012),vec3(.300,.007,.012),film);
	color *= 1. - .24 * pool - .28 * fresh - .22 * rim + .074 * ridges + (.115 * grain + .084 * threads) * fine;
	// Pouca espessura no menisco, sem fazer a mancha parecer elevada.
	vec2 slope = core * (.22 * fresh * smoothstep(.09,.40,d));
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	if ((state.a > .76 && state.a < .79) || (state.a > .87 && state.a < .9)) {
		vec2 foot = vec2(p.x,p.y * (state.a > .87 ? 1. : -1.));
		opacity = sole_ink(foot,state.b,seed,px,fine);
		glaze = wet * wet * opacity * .42;
		color = mix(vec3(.13,.019,.012),vec3(.250,.010,.013),wet) * (.86 + .18 * threads);
	} else if (state.a > .79 && state.a < .87) {
		// No arrasto a sola ou o ombro distribui o filme em faixas.
		// As fibras em relevo absorvem primeiro e a ponta se fragmenta.
		float t = clamp(.5 + .64 * p.x,0.,1.);
		float lateral = p.y + .061 * sin(phase + p.x * 4.) + .053 * grain * fine;
		float ribs = .5 + .5 * cos(36. * lateral + phase);
		float striation = mix(.58, ribs, 1. - smoothstep(.045,.24,px));
		float finish = .49 + .29 * striation + .19 * sin(11. * lateral + phase);
		float fibre = hash21(floor(vec2(p.x * 14., lateral * 91.) + phase));
		float reach = finish + .22 * (fibre - .5) * fine - .31 * lateral*lateral;
		float coverage = smoothstep(-1.,-.68,p.x) * (1. - smoothstep(reach-.23-aa,reach+.08+aa,p.x));
		coverage *= 1. - smoothstep(.43-.29*t,.74-.19*t+aa,abs(lateral));
		float ink = .26 + .59 * striation + (.32 * (fibre-.5) + .18 * threads) * fine;
		opacity = coverage * ink * (.56 + .44 * state.b) * (1. - .56 * t);
		glaze = wet * wet * opacity * .46;
		color = mix(vec3(.102,.016,.011),vec3(.240,.010,.013),wet) * (.89 + .16 * grain);
	}
	ALBEDO = color;
	ALPHA = opacity * (.81 + .16 * wet);
	ROUGHNESS = mix(.94, .23, glaze);
	SPECULAR = .17 + .34 * glaze;
	COR_SAIDA
}
