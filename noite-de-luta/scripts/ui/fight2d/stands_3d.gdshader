shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
#include "cor_saida.gdshaderinc"

// Público fotografado do próprio corpo humano do jogo: 24 pessoas em 5 poses. Cada assento reage
// no seu tempo, com o mesmo relógio do palco e da reprise.
uniform sampler2D people : filter_linear_mipmap, repeat_disable;
uniform vec2 reaction; // tempo, intensidade
uniform float still = 0.;
uniform float gap = 0.; // meia largura do corredor aberto na arquibancada
uniform float turn = 0.; // 1: a pessoa acompanha a câmera (corredor visto de frente)
uniform vec4 star : source_color, color_conversion_disabled = vec4(0.); // refletor que segue o atleta: posição e alcance
uniform vec3 star_tint : source_color, color_conversion_disabled = vec3(1.);
uniform float house = 1.; // luz da plateia
uniform float spill = 1.; // luz da jaula que volta da lona e alcança as primeiras filas
uniform float fine = 1.; // contraluz na cabeça e nos ombros
varying flat float cage;
const vec2 SHEET = vec2(24., 5.);
uniform float boo = 0.; // quanto do público vaia agora
// Fachos da treliça passando pela plateia (`cue_lights.gd`): lugar e raio, cor e força.
uniform float sweep_on = 0.;
uniform vec4 sweep[4];
uniform vec4 sweep_ink[4];
varying flat float wear;
varying flat vec2 cell;
varying flat vec3 tint;
varying flat float lit;
varying flat vec3 ambient;
varying flat float blur;

// Camisa cinza, preta ou branca ganha outra cor por pessoa: seis em cada dez vão de roupa escura, como numa noite de verdade.
// Pele e roupa já colorida ficam como estão.
vec3 wardrobe(vec3 c, float pick, float on) {
	float top = max(c.r, max(c.g, c.b));
	float gray = 1. - smoothstep(.16, .36, (top - min(c.r, min(c.g, c.b))) / max(.004, top));
	vec3 dye = pick < .08 ? vec3(.98,.34,.33) : (pick < .18 ? vec3(.40,.56,.96) : (pick < .23 ? vec3(.44,.74,.54) :
		(pick < .29 ? vec3(.96,.76,.46) : (pick < .41 ? vec3(1.45) : vec3(.38)))));
	return mix(c, vec3(dot(c, vec3(.25,.62,.13))) * dye, gray * on * .90);
}

void vertex() {
	float phase = INSTANCE_CUSTOM.x * 6.283185;
	float limit = .07 + INSTANCE_CUSTOM.y * .64 + INSTANCE_CUSTOM.w * .10;
	// A reação começa no tronco antes de se erguerem os braços.
	float rise = smoothstep(limit+.035,limit+.191,reaction.y);
	float up = step(.58,rise);
	float t = reaction.x * (1. - still);
	float beat = sin(t * (4.3 + 3.8 * INSTANCE_CUSTOM.z) + phase);
	float sway = sin(t * 1.1 + phase);
	float row = up > .5 ? (fract(INSTANCE_CUSTOM.z * 7.3 + floor(t * .35 + INSTANCE_CUSTOM.x) * .37) < .62 ? 2. : 3.)
		: (fract(INSTANCE_CUSTOM.y * 5.1 + floor(t * .12 + INSTANCE_CUSTOM.x) * .41) < .6 ? 0. : 1.);
	if (boo > .01 && fract(INSTANCE_CUSTOM.z * 5.3 + INSTANCE_CUSTOM.x * 2.1) < boo) row = 4.;
	wear = fract(INSTANCE_CUSTOM.x * 91.7 + INSTANCE_CUSTOM.y * 37.3);
	cell = vec2(floor(INSTANCE_CUSTOM.x * 23.999), row);
	VERTEX.x *= .92 + .16 * INSTANCE_CUSTOM.z;
	VERTEX.x += (sway * .05 + beat * .05 * up) * (VERTEX.y + .5) * (1. - still);
	VERTEX.y += (rise * max(0., beat) * .17 + .03 * sway) * (1. - still);
	VERTEX.y += (rise - up) * .54 * (1. - still);
	if (fract(INSTANCE_CUSTOM.y * 13.7) > .5) VERTEX.x *= -1.;
	vec3 seat = MODEL_MATRIX[3].xyz;
	float distance_to_cage = length(seat.xz);
	float tele = smoothstep(2.30,5.50, LENTE) * (1. - turn);
	float pool = .5 + .5 * sin(seat.x * .17 + seat.z * .09);
	float fall = smoothstep(30., 52., distance_to_cage);
	vec3 cloth = mix(vec3(.84,.92,1.), vec3(1.,.92,.86), INSTANCE_CUSTOM.y);
	tint = COLOR.rgb * cloth * house * (1.02 + .17 * pool - .20 * fall - .20 * tele);
	// Banhos intercalados nas arquibancadas. O eco da reação chega
	// mais tarde à galeria superior. O tempo é o do lance, inclusive na pausa.
	float delay = t - .048 * distance_to_cage;
	float wave = smoothstep(.34,.94, reaction.y) * (.5 + .5*sin(2.6*delay + phase));
	float sector = sin(atan(seat.z,seat.x)*9. + .41*seat.y);
	vec3 lamp = mix(vec3(.60,.62,.68),vec3(.95,.84,.72),smoothstep(.18,.99,sector));
	tint *= vec3(1.) + lamp * (.26 + .49 * wave + .17 * pool);
	ambient = mix(vec3(.040,.039,.040), vec3(.050,.050,.055), fall) * house;
	ambient += lamp * (.016 + .019*wave) * house;
	// Banho de luz da galeria nas filas de baixo. A luz dos refletores
	// não apaga a frente dos rostos iluminada pelo rebote da lona.
	vec3 wash = mix(vec3(.38,.44,.56),vec3(.62,.48,.38),smoothstep(.64,.98,sector));
	ambient += wash * house * (.066 + .132*fall + .045*wave);
	tint += COLOR.rgb * wash * (.15 + .27*pool) * house;
	// As primeiras fileiras ficam abaixo do facho. Manter a
	// reação do público sem deixar as camisetas competir com a pele.
	float crowd = 1. - turn;
	float spilloff = mix(.62, .77, fall) + .087*wave;
	tint *= mix(1.,spilloff,crowd);
	ambient = mix(ambient,ambient * vec3(.90,.90,.94) + vec3(.014,.014,.015),crowd);
	float depth = distance(seat,CAMERA_POSITION_WORLD);
	blur = 1. + (.68 + 2.14 * tele) * smoothstep(16.,49.,depth);
	blur += crowd * (.44+.62*tele) * smoothstep(14.,33.,depth);
	if (sweep_on > 0.) {
		for (int i = 0; i < 4; i++) {
			vec3 gap_to = (seat - sweep[i].xyz) / max(sweep[i].w, .1);
			tint += COLOR.rgb * sweep_ink[i].rgb * exp(-dot(gap_to, gap_to) * 1.6);
		}
	}
	if (star.w > 0.) tint += COLOR.rgb * star_tint * exp(-pow(distance(seat.xz, star.xz) / star.w, 2.));
	// Vista por trás (câmera no meio do público) a figura é só um vulto: a foto dela é de frente.
	float away_from = 1. - turn;
	away_from *= smoothstep(.12, -.22, dot(normalize(vec3(MODEL_MATRIX[2].x, 0., MODEL_MATRIX[2].z)), normalize(CAMERA_POSITION_WORLD - seat)));
	tint *= 1. - .93 * away_from;
	ambient *= 1. - .45 * away_from;
	// Plano geral: a câmera longe da jaula abre o diafragma e a casa aparece.
	float open_shot = crowd * smoothstep(62., 112., length(CAMERA_POSITION_WORLD));
	tint *= mix(vec3(1.), vec3(1.45, 1.24, 1.18), open_shot);
	ambient *= 1. + .6 * open_shot;
	lit = up;
	// Queda com o quadrado da distância até a beira da plataforma.
	float away = max(0., distance_to_cage - 24.) / 27.;
	cage = spill * (1. - .49 * crowd) / (1. + away * away) * (1. - away_from);
	if (gap > 0. && seat.x < -17. && abs(seat.z) < gap) VERTEX = vec3(0., -400., 0.);
	if (turn > .5) {
		vec3 to = CAMERA_POSITION_WORLD - seat;
		vec3 dir = normalize(normalize(vec3(to.x, 0., to.z)) * 1.6 + normalize(vec3(MODEL_MATRIX[2].x, 0., MODEL_MATRIX[2].z)));
		float k = length(MODEL_MATRIX[1].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0., 1., 0.), dir)) * k, 0.), vec4(0., k, 0., 0.), vec4(dir * k, 0.), vec4(seat, 1.));
	}
}

void fragment() {
	vec2 uv = (cell + clamp(UV, vec2(.012), vec2(.988))) / SHEET;
	vec4 c = textureGrad(people, uv, dFdx(UV) * blur / SHEET, dFdy(UV) * blur / SHEET);
	if (c.a < .33) discard;
	c.rgb = wardrobe(c.rgb, wear, 1.);
	float lum = dot(c.rgb, vec3(.24,.66,.10));
	vec3 pigment = mix(c.rgb, vec3(lum), mix(.35,.22,turn));
	vec3 body = pigment * tint * (1. + .12 * lit);
	// A lona acesa ilumina peito e rosto de quem está perto. As pernas ficam na sombra da fila da frente.
	float chest = smoothstep(.90, .38, UV.y);
	body += pigment * COLOR.rgb * vec3(1., .985, .95) * cage * mix(.10, .62, chest);
	if (fine > .5) {
		// Refletores atrás da arquibancada: um fio de luz no alto da cabeça e dos ombros.
		float sky = textureGrad(people, uv - vec2(0., .020) / vec2(1., SHEET.y), dFdx(UV) * blur / SHEET, dFdy(UV) * blur / SHEET).a;
		body += COLOR.rgb * vec3(.80, .84, .94) * (1. - smoothstep(.1, .8, sky)) * (.05 + .10 * house) * (.4 + .6 * chest);
	}
	ALBEDO = ambient + mix(vec3(.055,.065,.081),body,smoothstep(.16,.81,c.a));
	COR_SAIDA
}
