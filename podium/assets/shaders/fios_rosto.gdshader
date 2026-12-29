shader_type spatial;
// Fios curtos da barba e das laterais (scripts/athlete/short_hair.gd): o mesmo cabelo de fios.gdshader, preso à pele do rosto.
render_mode blend_mix, depth_draw_opaque, cull_disabled;
#define ROSTO
#include "fios.gdshaderinc"
