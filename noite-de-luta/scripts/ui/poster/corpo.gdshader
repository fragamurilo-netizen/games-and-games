shader_type canvas_item;
// O corpo em 3D impresso no cartaz. Preto sobre papel; o vermelho e o azul só aparecem onde a peça é mesmo dessa cor: a
// fita da luva de cada canto, o calção, uma bandeira.

#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.945, 0.92, 0.865);
uniform vec3 red_ink : source_color = vec3(0.87, 0.055, 0.04);
uniform vec3 blue_ink : source_color = vec3(0.10, 0.30, 0.72);
uniform float contrast = 1.42;
uniform float middle = 0.38;
uniform float lift = 0.03;
uniform float grain = 0.05;

// A opacidade do nó chega pelo vértice. Sem ela o corpo de quem saiu ficava na tela, com o nome de quem entrou.
varying float shown;

void vertex() {
	shown = COLOR.a;
}

void fragment() {
	vec4 photo = texture(TEXTURE, UV);
	vec3 c = photo.rgb;
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	float sat = (high - low) / max(high, 0.001);
	float blue = step(c.r, c.b) * step(c.g, c.b) * smoothstep(0.44, 0.60, sat) * smoothstep(0.14, 0.30, high);
	// A pele na sombra avermelha um pouco: só a cor cheia do tecido vira tinta vermelha.
	vec3 skin = mix(vec3(dot(c, vec3(0.45, 0.42, 0.13))), c, smoothstep(0.66, 0.78, sat));
	vec3 print = print_inks(skin, paper, red_ink, contrast, middle, lift, grain, FRAGCOORD.xy);
	vec3 tinted = mix(blue_ink * clamp(0.26 + 1.04 * c.b, 0.0, 1.0), paper, smoothstep(0.55, 0.95, low) * 0.5);
	COLOR = vec4(mix(print, tinted, blue), photo.a * shown);
}
