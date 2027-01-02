shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"

// A escala da cadeira vem da distância na fila. A posição de uma escada
// vem da fração do perímetro, independente da lotação de cada fila.
uniform sampler2D people : filter_linear_mipmap, repeat_disable;
uniform vec2 reaction;
uniform float still = 0.;
uniform vec2 span = vec2(-1.4, 60.);
uniform float gap = 0.;
uniform float house = 1.;
uniform vec3 light : source_color, color_conversion_disabled = vec3(.6, .72, 1.);
uniform float soft = 1.;
uniform float wash = 0.; // luz ambiente do evento
uniform float pairs = 1.;
const vec2 SHEET = vec2(24., 5.);
uniform float boo = 0.; // quanto do público vaia agora
uniform float cage = 1.; // luz da jaula que alcança a arquibancada
// Fachos da treliça passando pela plateia (`cue_lights.gd`): lugar e raio, cor e força.
uniform float sweep_on = 0.;
uniform vec4 sweep[4];
uniform vec4 sweep_ink[4];
varying vec3 at;
varying flat float row;
varying flat float far;
varying float sector;
varying float pool;
varying vec3 bounce;
varying float haze;
varying flat float tele;
varying float behind;
varying flat float open_shot; // plano geral: a câmera longe da jaula abre o diafragma para a casa

float hash(float n) {
	vec3 p = fract(vec3(n) * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	row = UV2.x;
	// A lente longa foca a dupla. O plano geral ainda resolve as últimas filas.
	tele = smoothstep(2.30, 3.95, LENTE);
	sector = UV2.y;
	far = COLOR.a;
	haze = smoothstep(36., 248., length(at.xz));
	// Vista por trás (câmera no meio do público) a figura é só um vulto: a foto dela é de frente.
	open_shot = smoothstep(62., 112., length(CAMERA_POSITION_WORLD));
	behind = smoothstep(.12, -.22, dot(normalize(-at.xz), normalize(CAMERA_POSITION_WORLD.xz - at.xz)));
	// Aberturas no banho de luz onde os refletores alcançam as fileiras.
	float a = atan(at.z,at.x);
	pool = .51 + .30 * cos(a * 9. - at.y * .033) + .19 * sin(a * 14. + .78);
	// Fachos cruzados dos canhões no teto. O ângulo é o da cadeira,
	// nunca o da tela. A conta é por vértice da fila, inclusive no GL.
	float flank = .5 + .5*sin(a * 6. + at.y * .053);
	float gap_light = smoothstep(.31,.95,cos(a * 11. - at.y * .10));
	float cheer = (.14 + .23 * (1.-still)) * reaction.y;
	bounce = mix(vec3(.82,.85,.93),vec3(1.,.90,.78),smoothstep(.86,.99,flank));
	bounce *= .52 * wash * (.15 + .50*gap_light + .32*pool + cheer) * (1. - .48*far);
	if (sweep_on > 0.) {
		for (int i = 0; i < 4; i++) {
			vec3 gap_to = (at - sweep[i].xyz) / max(sweep[i].w, .1);
			bounce += sweep_ink[i].rgb * 1.9 * exp(-dot(gap_to, gap_to) * 1.6);
		}
	}
}

// Camisa cinza, preta ou branca ganha outra cor por pessoa: seis em cada dez vão de roupa escura, como numa noite de verdade.
// Pele e roupa já colorida ficam como estão.
vec3 wardrobe(vec3 c, float pick, float on) {
	float top = max(c.r, max(c.g, c.b));
	float gray = 1. - smoothstep(.16, .36, (top - min(c.r, min(c.g, c.b))) / max(.004, top));
	vec3 dye = pick < .08 ? vec3(.98,.34,.33) : (pick < .18 ? vec3(.40,.56,.96) : (pick < .23 ? vec3(.44,.74,.54) :
		(pick < .29 ? vec3(.96,.76,.46) : (pick < .41 ? vec3(1.45) : vec3(.38)))));
	return mix(c, vec3(dot(c, vec3(.25,.62,.13))) * dye, gray * on * .90);
}

vec4 person(float id, float local, float v, vec2 dx, vec2 dy, out float who) {
	who = hash(id * 1.37 + row * 57.31);
	float mood = hash(id * 2.71 + row * 13.7);
	float pace = hash(id * .77 + row * 31.1);
	if (mood > .967) return vec4(0.);
	float start = .13 + mood * .62 + far * .08;
	float rise = smoothstep(start, start+.15, reaction.y);
	float up = step(.55,rise);
	float beat = sin(reaction.x * (4.3 + 3.8 * pace) + who * 6.283) * (1. - still);
	float pose = up > .5 ? (pace < .62 ? 2. : 3.) : (mood < .55 ? 0. : 1.);
	if (boo > .01 && hash(id * 4.1 + row * 3.3) < boo) pose = 4.;
	float lean = .15 * (pace - .5) + .06 * beat * rise;
	float u = (local + lean * v) / (2.17 + .40 * mood) + .5;
	if (hash(id + row) > .5) u = 1. - u;
	float y = 1. - v * (.889 + .202 * pace) + max(0., beat) * .044 * rise + (rise-up)*.052*(1.-still);
	if (u < .02 || u > .98 || y < .012 || y > .988) return vec4(0.);
	vec2 cell = vec2(floor(who * 23.999), pose);
	return textureGrad(people, (cell + vec2(u, y)) / SHEET, dx, dy);
}

void fragment() {
	float focus = clamp(soft + tele * .56, 1., 2.28 + tele * .43);
	vec2 dx = vec2(dFdx(UV.x) / 2.35, -dFdx(UV.y)) / SHEET * focus;
	vec2 dy = vec2(dFdy(UV.x) / 2.35, -dFdy(UV.y)) / SHEET * focus;
	if (gap > 0. && at.x < -17. && abs(at.z) < gap && at.y > span.x - 1. && at.y < span.y) discard;
	float lane = abs(fract(sector) - .5);
	if (sector >= 0. && lane < .057) discard;
	float id = floor(UV.x);
	float side = fract(UV.x) - .5;
	float who = 0.;
	vec4 c = vec4(0.);
	float seat = id;
	for (int k = 0; k < 3; k++) {
		if (k > 0 && pairs < .5) break;
		float delta = k == 0 ? 0. : (k == 1 ? sign(side) : -sign(side));
		float w;
		vec4 p = person(id + delta, side - delta, UV.y, dx, dy, w);
		if (p.a > .34) { c = p; who = w; seat = id + delta; break; }
	}
	if (c.a < .34) discard;
	float shirt = hash(seat * 3.3 + row * 7.9);
	c.rgb = wardrobe(c.rgb, hash(seat * 6.7 + row * 2.3), 1.);
	vec3 tint = mix(vec3(1.), light, .18 + .32 * far) * COLOR.rgb;
	float luma = dot(c.rgb, vec3(.24,.66,.10));
	vec3 pigment = mix(c.rgb, vec3(luma), .31 + .28 * haze);
	vec3 key = mix(vec3(.87,.92,1.), vec3(1.,.92,.86), shirt);
	float edge = smoothstep(.25,.85,c.a);
	float spill = 1. - smoothstep(43., 86., length(at.xz));
	vec3 col = pigment * tint * key * (.75 + .46 * shirt) * (.56 + .81 * pool + .18 * spill);
	// Penumbra entre fileiras, sem silhuetas negras sobre fundo negro.
	vec3 air = mix(vec3(.030,.030,.032), vec3(.046,.046,.052), haze);
	col = mix(air + vec3(.044,.048,.056), col + air * .82, .48 + .52 * edge);
	col += (.019 + .064 * pool * pool) * vec3(.88,.91,1.);
	col *= house * (1. - .19 * tele);
	// Fio de luz nas cabeças. Escurecer entre as fileiras para evitar
	// que as pessoas do fundo formem uma mancha plana.
	float silhouette = (1. - smoothstep(.34,.94,c.a)) * smoothstep(.41,.76,UV.y);
	col += bounce * (vec3(.102 + .08*silhouette) + pigment * .38);
	// A jaula acesa é a maior fonte da casa: o lado virado para ela aparece, e cai com a distância.
	float gone = max(0., length(at.xz) - 30.) / 46.;
	float chest = smoothstep(.12, .62, UV.y);
	col += pigment * vec3(1., .98, .94) * (.70 + .45 * shirt) * cage * mix(.16, .52, chest) / (1. + gone * gone);
	// Luz fria da treliça de trás rebatendo em ombros e cabelos.
	col += pigment * light * cage * .085 * chest * (.35 + pool);
	col *= 1. - .88 * behind * (1. - .7 * open_shot);
	col *= mix(vec3(1.), vec3(1.62, 1.36, 1.30), open_shot);
	// O celular ilumina o rosto por um instante. Cada tela tem seu próprio ciclo.
	float phone = step(.939 - .06 * reaction.y, hash(seat * 5.1 + row * 3.7));
	if (phone > .5) {
		float phase = who * 6.283 + reaction.x * (1. - still) * (.41 + shirt);
		float pulse = .27 + .73 * smoothstep(.34,.94,sin(phase));
		vec2 q = vec2(UV.x - seat - .51, (UV.y - .52 - who * .086) * 2.7);
		// O brilho da tela é localizado. A bochecha recebe uma
		// fração, sem acender a camisa toda de azul.
		float cold = exp(-dot(q,q) * 38.);
		col += vec3(.64,.81,1.) * pulse * (.038 + 1.22*cold*cold + .29*cold) * (.93 - .4 * far);
	}
	if (reaction.y > .45 && still < .5) {
		float tick = reaction.x * 5. + hash(seat * 1.9 + row) * 7.;
		float shot = step(1. - .035 * reaction.y, hash(floor(tick) * 3.1 + seat * .73 + row * 11.3));
		vec2 f = vec2(side, (UV.y - .74) * 2.7);
		col += shot * exp(-fract(tick) * 5. - dot(f,f) * 25.) * vec3(1.7, 1.9, 2.3);
	}
	ALBEDO = col;
	COR_SAIDA
}
