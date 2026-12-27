shader_type spatial;
// Pele, olhos e unhas dos corpos do reality (scripts/reality/view/avatar_skin.gd).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, sss_mode_skin;
#define ROSTO_FINO
#include "reality_rosto.gdshaderinc"
#include "reality_body.gdshaderinc"
