shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, shadows_disabled;
#include "res://scripts/ui/fight2d/cor_saida.gdshaderinc"

// Plateia, repórteres e fotógrafos da semana da luta: as mesmas pessoas fotografadas do corpo do jogo que enchem a arena.
// Quem é visto pelas costas vira contorno escuro com um fio de luz do palco no cabelo e nos ombros.
uniform sampler2D people : filter_linear_mipmap, repeat_disable;
uniform vec2 sheet = vec2(24., 5.);
uniform vec2 reaction; // tempo, intensidade
uniform float boo = 0.;
uniform float still = 0.;
uniform float press = 0.; // 1: folha da imprensa, com flash
uniform float lens = 5.2; // quem está mais perto da câmera do que isto some
uniform vec3 front : source_color, color_conversion_disabled = vec3(1., .96, .90);
uniform vec3 back : source_color, color_conversion_disabled = vec3(.55, .68, 1.);
varying flat vec2 cell;
varying flat vec3 tint;
varying flat float behind;
varying flat float lamp;
varying flat float wear;

float noise(float n) {
	vec3 p = fract(vec3(n) * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 wardrobe(vec3 c, float pick) {
	float top = max(c.r, max(c.g, c.b));
	float gray = 1. - smoothstep(.16, .36, (top - min(c.r, min(c.g, c.b))) / max(.004, top));
	vec3 dye = pick < .22 ? vec3(1.30,.46,.42) : (pick < .40 ? vec3(.48,.72,1.40) : (pick < .52 ? vec3(.55,1.12,.72) :
		(pick < .62 ? vec3(1.35,1.02,.50) : (pick < .78 ? vec3(1.6) : vec3(.72)))));
	return mix(c, vec3(dot(c, vec3(.25,.62,.13))) * dye, gray * .7 * (1. - press));
}

void vertex() {
	float phase = INSTANCE_CUSTOM.x * 41. + INSTANCE_CUSTOM.y * 6.283;
	float t = reaction.x * (1. - still);
	float limit = .12 + INSTANCE_CUSTOM.y * .70;
	float rise = smoothstep(limit, limit + .15, reaction.y);
	float up = step(.5, rise);
	float beat = sin(t * (4.4 + 3.4 * INSTANCE_CUSTOM.z) + phase);
	float row;
	lamp = 0.;
	if (press > .5) {
		float lower = smoothstep(.55, .62, sin(t * (.20 + .15 * INSTANCE_CUSTOM.z) + phase)) * (1. - step(.35, reaction.y));
		row = step(.5, lower);
		float tick = t * mix(.9, 5.0, smoothstep(.3, .9, reaction.y)) + INSTANCE_CUSTOM.y * 9.;
		float shot = step(1. - mix(.05, .34, smoothstep(.3, .9, reaction.y)), noise(floor(tick) * 3.1 + INSTANCE_CUSTOM.z * 71.));
		lamp = shot * exp(-fract(tick) * 24.) * (1. - still) * (1. - row);
	} else {
		float seated = step(.5, INSTANCE_CUSTOM.w);
		float idle = mix(3., fract(INSTANCE_CUSTOM.y * 5.1 + floor(t * .12 + INSTANCE_CUSTOM.x)) < .6 ? 0. : 1., seated);
		row = up > .5 ? 2. : idle;
		if (boo > .01 && fract(INSTANCE_CUSTOM.z * 5.3 + INSTANCE_CUSTOM.x * 2.1) < boo) row = 4.;
		VERTEX.y += rise * max(0., beat) * .07 * (1. - still) * (1. - seated * (1. - up));
	}
	VERTEX.x += sin(t * 1.1 + phase) * .022 * UV.y * (1. - still);
	cell = vec2(floor(INSTANCE_CUSTOM.x * (sheet.x - .01)), row);
	wear = fract(INSTANCE_CUSTOM.x * 91.7 + INSTANCE_CUSTOM.y * 37.3);
	if (fract(INSTANCE_CUSTOM.y * 13.7) > .5 && press < .5) VERTEX.x *= -1.;
	vec3 seat = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - seat;
	vec3 dir = normalize(vec3(to.x, 0., to.z));
	vec3 fwd = normalize(vec3(MODEL_MATRIX[2].x, 0., MODEL_MATRIX[2].z));
	behind = smoothstep(.20, -.20, dot(dir, fwd));
	vec3 face = normalize(dir * 1.5 + fwd * (behind > .5 ? -1. : 1.) * .5);
	float k = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0., 1., 0.), face)) * k, 0.), vec4(0., k, 0., 0.), vec4(face * k, 0.), vec4(seat, 1.));
	// Encostado na lente some: uma cabeça gigante borrada só atrapalha.
	if (length(to) < lens) VERTEX = vec3(0., -400., 0.);
	tint = COLOR.rgb;
}

void fragment() {
	vec2 q = clamp(UV, vec2(.012), vec2(.988));
	vec2 uv = (cell + q) / sheet;
	vec4 c = textureGrad(people, uv, dFdx(UV) / sheet, dFdy(UV) / sheet);
	if (c.a < .36) discard;
	float sky = textureGrad(people, (cell + clamp(UV - vec2(.0, .016), vec2(.012), vec2(.988))) / sheet, dFdx(UV) / sheet, dFdy(UV) / sheet).a;
	float rim = 1. - smoothstep(.1, .85, sky);
	float chest = smoothstep(.95, .30, UV.y);
	vec3 body = wardrobe(c.rgb, wear) * tint * front * mix(.45, 1.1, chest);
	vec3 dark = c.rgb * tint * .05 + back * tint * rim * .42 * chest;
	ALBEDO = mix(body, dark, behind);
	if (lamp > .01) {
		vec2 f = (UV - vec2(.60, .165)) * vec2(.53, 1.);
		ALBEDO += lamp * (1. - behind) * vec3(3.2, 3.4, 3.8) * exp(-dot(f, f) * 420.);
	}
	COR_SAIDA
}
