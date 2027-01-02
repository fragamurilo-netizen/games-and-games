shader_type canvas_item;
// A pausa da luta: a tela parada vira a foto do cartaz. Dentro de `window` a luta sai impressa em duas tintas (ou nas
// cores dela, com `ink` em zero, para ver um ajuste de imagem valer); fora dela é o preto do menu.

#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 paper : source_color = vec3(0.97, 0.96, 0.935);
uniform vec3 red_ink : source_color = vec3(0.87, 0.055, 0.04);
uniform vec3 board : source_color = vec3(0.043, 0.043, 0.047);
// O quadro da foto, em px da tela: x, y, largura, altura.
uniform vec4 window = vec4(0.0, 0.0, 1000.0, 1000.0);
uniform vec4 torn = vec4(0.0);
// De um ponto do quadro (a partir do canto dele) para o ponto da tela que aparece ali, em UV. Aceita a luta deitada.
uniform vec2 from = vec2(0.0);
uniform vec2 along_x = vec2(0.001, 0.0);
uniform vec2 along_y = vec2(0.0, 0.001);
uniform float ink : hint_range(0.0, 1.0) = 1.0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec2 at = place - window.xy;
	vec3 seen = textureLod(screen, from + along_x * at.x + along_y * at.y, 0.0).rgb;
	vec3 print = print_inks(seen, paper, red_ink, 1.34, 0.40, -0.05, 0.042, FRAGCOORD.xy);
	vec3 photo = mix(seen, print, ink);
	vec2 edge = tear_edges(at, window.zw, torn);
	photo = mix(photo, torn_fiber(at, paper), edge.y);
	vec2 inside = step(vec2(0.0), at) * step(at, window.zw);
	COLOR = vec4(mix(board, photo, edge.x * inside.x * inside.y), 1.0);
}
