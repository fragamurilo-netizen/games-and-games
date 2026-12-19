shader_type spatial;
// Corpo dos personagens (pele, rosto, olhos, mãos, pés). O código mora em character.gdshaderinc.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, sss_mode_skin;
#include "character.gdshaderinc"
