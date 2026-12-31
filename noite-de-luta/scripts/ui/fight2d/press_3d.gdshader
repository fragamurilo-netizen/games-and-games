shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
#include "cor_saida.gdshaderinc"

// Fotógrafos, cinegrafistas e fiscais em volta da jaula, fotografados do corpo do próprio jogo por
// tools/corpo3d/assar_imprensa.gd: 12 pessoas em 2 momentos. O relógio é o do lance, como o da torcida.
uniform sampler2D people : filter_linear_mipmap, repeat_disable;
uniform vec2 reaction; // tempo, intensidade
uniform float still = 0.;
uniform float gap = 0.; // meia largura do corredor aberto na entrada
uniform float house = 1.;
varying flat vec4 who; // coluna, passagem entre os dois momentos, clarão, desfoque
varying flat vec3 tint;

float hash(float n) {
	vec3 p = fract(vec3(n) * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz;
	vec3 cam = CAMERA_POSITION_WORLD;
	float t = reaction.x * (1. - still);
	float col = floor(INSTANCE_CUSTOM.x * 12. + .5);
	// De vez em quando a câmera desce e o olho procura o lance. No golpe que acende o público, ninguém desce.
	float cycle = sin(t * (.19 + .16 * INSTANCE_CUSTOM.z) + INSTANCE_CUSTOM.y * 6.283);
	float lower = smoothstep(.58, .64, cycle) * (1. - smoothstep(.30, .42, reaction.y));
	// Clarão curto de quem tem flash; no nocaute eles disparam juntos.
	float tick = t * mix(1.1, 4.6, smoothstep(.35, .9, reaction.y)) + INSTANCE_CUSTOM.y * 9.;
	float shot = step(1. - mix(.05, .30, smoothstep(.35, .9, reaction.y)), hash(floor(tick) * 3.1 + INSTANCE_CUSTOM.z * 71.));
	float lamp = shot * exp(-fract(tick) * 26.) * (1. - still) * (1. - lower) * step(abs(col - 2.5), 1.6);
	VERTEX.x += .035 * sin(t * .9 + INSTANCE_CUSTOM.y * 11.) * VERTEX.y * .2;
	// Quem está entre a lente e a luta sai da frente.
	vec2 out_cam = cam.xz;
	float away = length(out_cam);
	bool blocks = away > 15. && dot(normalize(spot.xz), out_cam / max(away, .01)) > .22;
	if (blocks || distance(cam, spot + vec3(0., 4., 0.)) < 8. || (gap > 0. && spot.x < -17. && abs(spot.z) < gap)) {
		VERTEX = vec3(0., -400., 0.);
	}
	// A placa olha para o meio da jaula e acompanha a lente até a metade do giro.
	vec3 side = normalize(vec3(cam.x - spot.x, 0., cam.z - spot.z));
	vec3 dir = normalize(side + normalize(vec3(-spot.x, 0., -spot.z)) * .9);
	float k = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0., 1., 0.), dir)) * k, 0.), vec4(0., k, 0., 0.), vec4(dir * k, 0.), vec4(spot, 1.));
	// A luz deles é a que vaza da jaula: cai com a distância até a grade.
	float tele = smoothstep(2.3, 5.5, PROJECTION_MATRIX[1][1]);
	tint = COLOR.rgb * mix(.34, 1., house) * (1. - .16 * tele);
	who = vec4(col, lower, lamp, 1. + .9 * tele);
}

void fragment() {
	vec2 cell = vec2(1. / 12., .5);
	vec2 uv = clamp(UV, vec2(.012), vec2(.988));
	vec2 dx = dFdx(UV) * cell * who.w;
	vec2 dy = dFdy(UV) * cell * who.w;
	vec4 c = textureGrad(people, (vec2(who.x, 0.) + uv) * cell, dx, dy);
	if (who.y > .002) c = mix(c, textureGrad(people, (vec2(who.x, 1.) + uv) * cell, dx, dy), who.y);
	if (c.a < .36) discard;
	// A luz que chega ali vem da lona e é fria: braço de fora não pode acender laranja no escuro.
	vec3 body = mix(vec3(dot(c.rgb, vec3(.25, .62, .13))), c.rgb, .66) * tint;
	// Rosto e ombro virados para a lona pegam mais luz que a perna, escondida pela plataforma.
	body *= mix(.62, 1.30, smoothstep(.85, .20, UV.y));
	body += tint * vec3(.030, .033, .040) * smoothstep(.75, .15, UV.y);
	ALBEDO = mix(vec3(.010, .011, .013), body, smoothstep(.2, .8, c.a));
	if (who.z > .01) {
		vec2 q = (uv - vec2(.60, .165)) * vec2(.53, 1.);
		ALBEDO += who.z * vec3(3.2, 3.4, 3.8) * exp(-dot(q, q) * 420.);
	}
	COR_SAIDA
}
