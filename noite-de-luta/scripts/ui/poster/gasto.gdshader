shader_type canvas_item;
// A tinta que não pegou: pontos de papel por cima de tudo que foi impresso, sempre nos mesmos lugares. É o que faz
// letra, foto e bloco parecerem da mesma impressão.

#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.875, 0.845, 0.775);
uniform float amount = 0.5;
uniform vec4 inner = vec4(0.0);
uniform vec2 extent = vec2(600.0, 600.0);
uniform float fold = 0.0;

varying vec2 place;

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	float patch_ = cloud(place * 0.021) * 0.6 + cloud(place * 0.083 + 7.0) * 0.4;
	float speck = cloud(place * 0.62 + 31.0) * 0.55 + cloud(place * 1.31) * 0.45;
	float gone = smoothstep(0.70, 0.86, speck * (0.72 + 0.62 * patch_));
	vec2 inside = step(inner.xy, place) * step(place, extent - inner.zw);
	// Nos rostos a falha é mais rala: ninguém pode perder o olho numa mancha.
	gone *= mix(1.0, 0.34, smoothstep(0.0, 30.0, fold - place.y) * smoothstep(54.0, 80.0, place.y));
	COLOR = vec4(paper, gone * amount * inside.x * inside.y * COLOR.a);
}
