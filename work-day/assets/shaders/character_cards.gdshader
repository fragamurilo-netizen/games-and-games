shader_type spatial;
// Passada opaca dos cartões do MakeHuman, com recorte por cobertura.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "character_cards.gdshaderinc"
