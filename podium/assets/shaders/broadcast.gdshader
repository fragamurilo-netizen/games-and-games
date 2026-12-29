shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Natural e Transmissão só amostram a imagem nativa. Evitar gerar a pirâmide da tela.
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear;
#include "broadcast.gdshaderinc"
