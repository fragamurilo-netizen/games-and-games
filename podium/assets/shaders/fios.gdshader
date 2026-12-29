shader_type spatial;
// Penteado em fitas (scripts/athlete/hair_cards.gd). CUSTOM0 = (sorteio da fita, da raiz à ponta 0..1, distância da pele 0..1, altura).
// Cada fio reflete em dois brilhos: um claro na superfície e outro da cor do cabelo, mais perto da raiz (Kajiya e Marschner).
render_mode blend_mix, depth_draw_opaque, cull_disabled;
#include "fios.gdshaderinc"
