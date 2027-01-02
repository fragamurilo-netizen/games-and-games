shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://scripts/ui/fight2d/cor_saida.gdshaderinc"
// Grade da jaula vista de longe e de perto por quem anda no ginásio: o arame continua lá nos painéis da frente. De
// longe cada elo some e sobra o véu escuro que a malha faz na imagem.
uniform sampler2D chain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 repeats = vec2(30., 24.);
uniform float light = 1.;

void vertex() {
	UV *= repeats;
}

void fragment() {
	vec4 link = texture(chain, UV);
	float far = smoothstep(.10, .55, max(length(dFdx(UV)), length(dFdy(UV))));
	ALBEDO = link.rgb * light;
	ALPHA = mix(link.a, .30, far);
	COR_SAIDA
}
