shader_type spatial;
// Roupa cortada e costurada (avatar_tecido.gd): o mesmo pano de reality_wear, movido pela física.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#define WEAR
#define PANO
#define VIGIADOS
#include "reality_body.gdshaderinc"
