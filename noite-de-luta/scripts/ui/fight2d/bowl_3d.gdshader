shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Fileiras da arquibancada em tamanho real. Cada faixa é uma fila inteira: a posição ao longo dela
// (UV.x, em cadeiras) sorteia a pessoa, a pose, a camisa e quem filma com o celular.
uniform sampler2D people : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 reaction; // tempo, intensidade
uniform float still = 0.;
uniform vec2 span = vec2(-1.4, 60.);
uniform float gap = 0.; // meia largura do corredor aberto na entrada
uniform float house = 1.;
uniform vec3 light : source_color = vec3(.6, .72, 1.);
uniform float blocks = 22.; // cadeiras entre as escadas
uniform float soft = 1.; // 1 nítida; acima disso a lente longa tira a torcida de foco
uniform float pairs = 1.; // 1: soma os vizinhos de cadeira, que se sobrepõem
varying vec3 at;
varying flat float row;
varying flat float far;

float hash(float n) { return fract(sin(n * 12.9898 + 4.1414) * 43758.5453); }

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	row = UV2.x;
	far = UV2.y;
}

vec4 person(float id, float local, float v, vec2 dx, vec2 dy, out float who) {
	who = hash(id * 1.37 + row * 57.31);
	float mood = hash(id * 2.71 + row * 13.7);
	float pace = hash(id * .77 + row * 31.1);
	if (mood > .965) return vec4(0.);
	float up = step(.20 + mood * .62 + far * .08, reaction.y);
	float beat = sin(reaction.x * (4.3 + 3.8 * pace) + who * 6.283) * (1. - still);
	float pose = up > .5 ? (pace < .62 ? 2. : 3.) : (mood < .55 ? 0. : 1.);
	float u = (local + beat * .05 * up * v) / 2.35 + .5;
	if (hash(id + row) > .5) u = 1. - u;
	float y = 1. - v + max(0., beat) * .05 * up;
	if (u < .02 || u > .98 || y < .012 || y > .988) return vec4(0.);
	vec2 cell = vec2(floor(who * 15.999), pose);
	return textureGrad(people, (cell + vec2(u, y)) / vec2(16., 4.), dx, dy);
}

void fragment() {
	if (gap > 0. && at.x < -17. && abs(at.z) < gap && at.y > span.x - 1. && at.y < span.y) discard;
	float s = UV.x;
	vec2 dx = vec2(dFdx(UV.x) / 2.35, -dFdx(UV.y)) / vec2(16., 4.) * soft;
	vec2 dy = vec2(dFdy(UV.x) / 2.35, -dFdy(UV.y)) / vec2(16., 4.) * soft;
	float id = floor(s);
	float side = fract(s) - .5;
	float who = 0.;
	vec4 c = vec4(0.);
	float seat = id;
	for (int k = 0; k < 3; k++) {
		float step_ = k == 0 ? 0. : (k == 1 ? sign(side) : -sign(side));
		if (k > 0 && pairs < .5) break;
		float n = id + step_;
		if (mod(n + floor(hash(row * .17) * 1.99) * 0., blocks) < 2.) continue;
		float w;
		vec4 p = person(n, side - step_, UV.y, dx, dy, w);
		if (p.a > .42) { c = p; who = w; seat = n; break; }
	}
	if (c.a < .42) discard;
	float shirt = hash(seat * 3.3 + row * 7.9);
	vec3 tint = mix(vec3(1.), light, .30 + .35 * far) * COLOR.rgb * (.70 + .55 * shirt);
	float phone = step(.955 - .05 * reaction.y, hash(seat * 5.1 + row * 3.7 + floor(reaction.x * .09)));
	// A jaula acesa derrama luz nas primeiras filas; quem está no alto fica na penumbra.
	float spill = 1. - smoothstep(24., 78., length(at.xz));
	vec3 col = c.rgb * tint * house * (1. + .55 * spill);
	vec2 q = vec2(side, UV.y - .70) * vec2(1., 2.7);
	col += phone * step(max(abs(q.x + .12) * 2.1, abs(q.y)), .085) * vec3(.62, .76, 1.) * (.9 - .5 * far);
	// Flash de câmera: no nocaute e na queda pipoca pela arquibancada, cada um dura um instante.
	if (reaction.y > .45 && still < .5) {
		float tick = reaction.x * 5. + hash(seat * 1.9 + row) * 7.;
		float shot = step(1. - .035 * reaction.y, hash(floor(tick) * 3.1 + seat * .73 + row * 11.3));
		vec2 f = vec2(side, (UV.y - .74) * 2.7);
		col += shot * exp(-fract(tick) * 5.) * smoothstep(.42, .0, length(f)) * vec3(2.4, 2.6, 3.);
	}
	ALBEDO = col;
}
