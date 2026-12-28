shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Só o halo do perfil Cinema usa os níveis de resolução reduzida.
#define CINEMA_LENS
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#include "broadcast.gdshaderinc"
