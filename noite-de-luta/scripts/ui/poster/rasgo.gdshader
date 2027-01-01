shader_type canvas_item;
// A moldura rasgada sozinha: pinta o papel de fora e deixa transparente o miolo. Vai por cima do que não é foto
// parada (a luta de amostra das Opções).

#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform vec2 extent = vec2(100.0);
uniform vec4 torn = vec4(0.0);
uniform vec3 wall : source_color = vec3(0.039, 0.039, 0.043);
uniform vec3 paper : source_color = vec3(0.965, 0.953, 0.925);

void fragment() {
	vec2 at = UV * extent;
	vec2 cut = tear_edges(at, extent, torn);
	vec3 c = mix(wall, torn_fiber(at, paper), cut.x * cut.y);
	COLOR = vec4(c, max(1.0 - cut.x, cut.y));
}
