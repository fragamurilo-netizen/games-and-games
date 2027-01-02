shader_type canvas_item;
// O papel do cartaz de luta: a tinta chapada da liga em cima, o papel embaixo, com fibra, tinta gasta e a borda
// rasgada de quem foi colado na parede. Serve ao cartaz inteiro e à folha que cobre o peito dos retratos.

#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform vec2 extent = vec2(600.0, 600.0);
// Onde este pedaço começa dentro do cartaz, em px.
uniform vec2 origin = vec2(0.0);
// Rasgo por lado em px: esquerda, cima, direita, baixo.
uniform vec4 torn = vec4(0.0);
uniform vec3 paper : source_color = vec3(0.875, 0.845, 0.775);
uniform vec3 block : source_color = vec3(0.08, 0.08, 0.085);
// Até onde vai a tinta chapada, em px a partir do alto. Zero = papel puro.
uniform float fold = 0.0;
// O canhoto do ingresso: a tinta chapada vai da borda esquerda até aqui, em px.
uniform float side = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec2 at = place + origin;
	float stain = noise1(at.x * 0.013 + 4.0) * noise1(at.y * 0.011 + 9.0);
	float fiber = hash2(floor(at)) - 0.5;
	vec3 sheet = paper * (1.0 - 0.085 * stain + 0.035 * fiber);
	// O rolo não deita a tinta por igual: mais rala perto da borda de baixo do bloco.
	float flat_ink = 0.955 + 0.045 * noise1(at.y * 0.031 + 2.0) + 0.02 * fiber;
	float line = fold + (noise1(at.x * 0.19) - 0.5) * 1.6;
	float inked = max(clamp(line - at.y, 0.0, 1.0), clamp(side + (noise1(at.y * 0.19) - 0.5) * 1.6 - at.x, 0.0, 1.0));
	vec3 c = mix(sheet, block * flat_ink, inked);
	vec2 edge = tear_edges(at, extent, torn);
	c = mix(c, torn_fiber(at, paper * 1.06), edge.y);
	COLOR = vec4(c, edge.x * COLOR.a);
}
