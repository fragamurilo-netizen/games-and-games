shader_type spatial;
// Apenas as pontas abaixo do corte da primeira passada, sem gravar profundidade.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
#define SOFT_TIPS
#include "character_cards.gdshaderinc"
