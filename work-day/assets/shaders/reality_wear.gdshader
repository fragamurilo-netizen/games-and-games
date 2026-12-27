shader_type spatial;
// Peças por cima do corpo (roupa, calçado, cabelo, chapéu): o mesmo código do corpo, em dupla
// face (dá para ver o avesso da manga, da barra e da saia).
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#define WEAR
#define VIGIADOS
#include "reality_body.gdshaderinc"
