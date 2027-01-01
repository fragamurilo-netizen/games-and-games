shader_type canvas_item;
// Foto do próprio jogo impressa em duas tintas: o preto e o vermelho da fita da luva, sobre papel.
// Tudo que não é vermelho de verdade (luva, sangue, poste, calção) vira preto e branco.
// A borda rasgada é a do papel colado na parede: fibra branca e dente irregular, sempre no mesmo lugar.

#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform vec2 extent = vec2(1000.0, 1000.0);
uniform vec3 paper : source_color = vec3(0.97, 0.96, 0.935);
uniform vec3 red_ink : source_color = vec3(0.87, 0.055, 0.04);
uniform float contrast = 1.34;
uniform float middle = 0.40;
uniform float lift = -0.05;
uniform float grain = 0.042;
// Quanto cada lado é rasgado, em px: esquerda, cima, direita, baixo. Zero = corte reto.
uniform vec4 torn = vec4(0.0);
// Quanto da foto já foi colada, da esquerda para a direita.
uniform float reveal = 1.0;
// Faixa do alto que escurece para a marca e os botões ficarem legíveis, em px.
uniform float roof = 0.0;
// 0 = a foto inteira; 1 = preta (pausa e folhas por cima).
uniform float shade = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec3 print = print_inks(texture(TEXTURE, UV).rgb, paper, red_ink, contrast, middle, lift, grain, FRAGCOORD.xy);
	print *= 1.0 - shade;
	print *= mix(0.16, 1.0, smoothstep(0.0, max(roof, 0.001), place.y + step(roof, 0.5) * 1000.0));
	vec2 edge = tear_edges(place, extent, torn);
	print = mix(print, torn_fiber(place, paper) * (1.0 - shade), edge.y);
	COLOR = vec4(print, edge.x * step(place.x, reveal * extent.x));
}
