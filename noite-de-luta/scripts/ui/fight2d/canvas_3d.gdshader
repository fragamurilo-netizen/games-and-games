shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "cor_saida.gdshaderinc"
// Lona de luta: trama do tecido, vincos da montagem, marcas de pé e manchas antigas já lavadas. O desenho do pano está
// assado em três imagens (tools/arena/assar_lona.py); na câmera da TV a lona ocupa metade da tela, e a mesma conta feita
// por ponto era o que mais pesava na placa do celular.
uniform float ap = 18.;
uniform float detail = 1.;
uniform float edge_span = 0.;
uniform float lona = .80;
uniform sampler2D marks : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // quanto do pano chega claro
uniform sampler2D folds : hint_default_black, filter_linear_mipmap, repeat_enable; // pregas: inclinação (rg) e pano esticado (b)
uniform sampler2D weave : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // fio: claridade e inclinação (gb)
uniform vec2 marks_at = vec2(1., 0.); // cada arena gira o mesmo desenho para um lado
uniform bool padded_edge = false;
uniform bool pressed = false;
uniform vec4 pressure_map[8];
uniform vec4 grain_axis[8];
uniform vec3 press_near = vec3(0., 0., 99.); // centro e raio que guardam todos os apoios
varying vec3 wp;
varying vec2 sheet;
const float SHEET = 33.;

varying float gloss;
// Quanto da sombra da treliça a lona mostra. São dezenas de refletores em volta: de um só deles a sombra do corpo inteiro
// fica fraca, e quem prende o atleta no chão é a mancha curta debaixo do pé (canvas_shadows.gd).
uniform float cast = .46;

void vertex() {
	wp = VERTEX;
	sheet = mat2(vec2(marks_at.x, marks_at.y), vec2(-marks_at.y, marks_at.x)) * VERTEX.xz / SHEET + .5;
}

void fragment() {
	// A cor do vértice já é a que o pano reflete para sair na tela como foi pedida (`CanvasArt.paint`).
	vec3 col = COLOR.rgb * texture(marks, sheet).rgb * 1.06;
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	float facing = clamp(dot(NORMAL, VIEW), 0., 1.);
	vec3 fold = texture(folds, sheet).rgb;
	float wide = fold.b;
	vec2 lean = (fold.rg - .5019608) * .25;
	lean = vec2(dot(lean, marks_at), dot(lean, vec2(-marks_at.y, marks_at.x)));
	// A luz do teto se espalha nas fibras quando a câmera olha rente à lona.
	float sheen = (1. - facing) * (1. - facing);
	col *= 1. + .05 * sheen * (.41 + .59 * wide);
	float r = length(p);
	float rail = abs(UV2.x);
	if (detail > .5) {
		vec3 yarn = texture(weave, p * .5).rgb;
		col *= yarn.r * 1.10;
		lean += (yarn.gb - .5019608) * .92;
	}
	if (rail < 1.2) {
		if (padded_edge) {
			// Distâncias físicas até o encontro entre os módulos e a espuma.
			float post = length(vec2(rail, max(0., edge_span - abs(UV2.y))));
			col *= (1. - .30 * (1. - smoothstep(.0, .55, rail))) * (1. - .30 * (1. - smoothstep(.29, 1.16, post)));
		}
		// Bainha dupla a uma distância constante do rodapé, inclusive nos ringues e nas jaulas pequenas. Some abaixo de um ponto.
		float seam = abs(rail - .94);
		float line = 1. - smoothstep(.007, .019 + px, abs(seam - .041));
		float visible = 1. - smoothstep(.034, .126, px);
		float thread = smoothstep(-.3, .4, sin(67. * UV2.y)) * (1. - smoothstep(.017, .061, px));
		col *= 1. + detail * visible * (.050 * (1. - smoothstep(.0, .092, seam)) - line * (.20 - .10 * thread));
	}
	if (padded_edge) {
		// A lona vem em panos de 3,60 m costurados: duas emendas atravessam o octógono.
		float sewn = abs(abs(p.y + 1.1) - 6.9);
		col *= 1. - .20 * (1. - smoothstep(.006, .016 + px * .8, sewn)) * min(1., .016 / max(px, .004));
		// Do lado de fora da grade: a chapa clara de alumínio canelado, que a câmera vê pelo arame como uma faixa de luz em
		// volta da lona, e depois a passarela de borracha em placas até a beira.
		if (UV2.x < 0.) {
			float aa = clamp(px * .43, .007, .19);
			vec2 base = vec2(UV2.y, rail);
			vec2 tiles = vec2(UV2.y * ap / max(.001, ap - UV2.x), rail) / 2.5;
			vec2 rim = abs(fract(tiles) - .5);
			float joint = smoothstep(.488 - .13 * px, .495, max(rim.x, rim.y));
			float lip = 1. - smoothstep(.031, .042 + aa, abs(rail - 4.64));
			float grip_grid = sin(47. * base.x + 37. * base.y) * sin(47. * base.x - 37. * base.y) * (1. - smoothstep(.023, .066, px));
			vec3 rubber = vec3(.060, .066, .076) * (.78 + .4 * wide + .042 * grip_grid - .34 * joint) + .05 * lip;
			float ribs = .5 + .5 * sin(base.x * 16.) * (1. - smoothstep(.05, .20, px));
			vec3 metal = vec3(.33, .36, .41) * (.62 + .50 * ribs) * (1. - .35 * joint);
			col = mix(rubber, metal, 1. - smoothstep(1.92, 1.95 + aa, rail));
			lean *= .3;
		}
	}
	// A pressão altera o relevo óptico da espuma, sem abrir espaço entre o pé e o chão rígido das juntas. O contorno
	// devolve parte do volume e estica o fio na direção do apoio. Em dois contatos coincidentes a mesma fibra só recebe a
	// maior deformação.
	float dent = 0.;
	float damp = 0.;
	if (pressed && detail > .5 && distance(p, press_near.xy) < press_near.z) {
		float crest = 0.;
		vec2 sink = vec2(0.);
		vec2 rise = vec2(0.);
		for (int i = 0; i < 8; i++) {
			vec4 spot = pressure_map[i];
			vec2 v = p - spot.xy;
			if (spot.w <= 0. || dot(v, v) >= 4. * spot.z * spot.z) { continue; }
			vec4 strand = grain_axis[i];
			v -= strand.xy * (dot(v, strand.xy) * strand.z / (1. + strand.z));
			float r2 = dot(v, v) / (spot.z * spot.z);
			vec2 out_way = 2. * v / (spot.z * spot.z);
			float pad = max(0., 1. - r2);
			float rim = max(0., 1. - abs(r2 - .70) * 2.06);
			if (spot.w * pad * pad > dent) { dent = spot.w * pad * pad; sink = 2. * spot.w * pad * out_way; }
			if (spot.w * rim * rim > crest) { crest = spot.w * rim * rim; rise = -2. * spot.w * rim * 2.06 * sign(r2 - .70) * out_way; }
			damp = max(damp, spot.w * strand.w * pad);
		}
		float pull_line = sin(59. * p.x + 23. * p.y + 7.) * (1. - smoothstep(.024, .068, px));
		lean += sink + (.21 + .075 * pull_line) * rise;
		col *= 1. - min(.19, 2.5 * dent + 2. * damp);
	}
	// A lona é um plano: a inclinação do fio, da prega e do apoio vira a normal sem precisar de derivada.
	NORMAL = normalize(NORMAL - mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * vec3(lean.x, 0., lean.y)));
	// A treliça cobre a lona inteira: do centro à grade a luz cai pouco, como na transmissão.
	ALBEDO = col * mix(1.02, .86, smoothstep(.34, .95, r / ap));
	float worn = .5 * (1. - smoothstep(2., 11., r));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// No PC os refletores e as caixas de luz somam luz de verdade: a lona clara estourava antes de a pele ficar exposta.
	ALBEDO *= lona;
	// A tinta preta também recebe todos eles, e virava chumbo.
	ALBEDO *= mix(.56, 1., smoothstep(.06, .34, dot(ALBEDO, vec3(.3, .6, .1))));
	// A lona comprimida perto do centro reflete a treliça em ângulo rasante. Não encobrir logotipos com o reflexo.
	ALBEDO += vec3(.019, .022, .024) * worn * smoothstep(.09, .88, sheen) * .2;
#endif
	ROUGHNESS = clamp(.814 - .11 * wide + .063 * worn - 2.3 * dent - 5.4 * damp, .36, .94);
	SPECULAR = .31 + .09 * (1. - worn) + 2.6 * damp;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// O reflexo das caixas de luz compridas lavava a tinta dos patrocinadores.
	SPECULAR *= mix(.16, .30, smoothstep(.06, .34, dot(ALBEDO, vec3(.3, .6, .1))));
#endif
	gloss = .16 * SPECULAR * SPECULAR;
	COR_SAIDA
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0., 1.);
	float nv = max(dot(NORMAL, VIEW), 1e-4);
	float fall = LIGHT_IS_DIRECTIONAL ? mix(1., ATTENUATION, cast) : ATTENUATION;
	vec3 h = normalize(VIEW + LIGHT);
	float lh = clamp(dot(LIGHT, h), 0., 1.);
	float nh = clamp(dot(NORMAL, h), 0., 1.);
	vec3 lit = LIGHT_COLOR * fall * nl;
	float lift = 2. * lh * lh * ROUGHNESS - .5;
	float graze_l = 1. - nl;
	float graze_v = 1. - nv;
	graze_l *= graze_l * graze_l * graze_l * graze_l;
	graze_v *= graze_v * graze_v * graze_v * graze_v;
	DIFFUSE_LIGHT += lit * (1. + lift * graze_l) * (1. + lift * graze_v) / PI;
	float a = ROUGHNESS * ROUGHNESS;
	float k = nh * nh * (a * a - 1.) + 1.;
	float glare = 1. - lh;
	glare *= glare * glare * glare * glare;
	float front = gloss + (clamp(50. * gloss, 0., 1.) - gloss) * glare;
	SPECULAR_LIGHT += lit * front * SPECULAR_AMOUNT * (a * a / (PI * k * k)) * .5 / mix(2. * nl * nv, nl + nv, a);
}
