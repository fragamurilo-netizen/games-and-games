shader_type spatial;
render_mode cull_disabled;
#include "cor_saida.gdshaderinc"

// O molde já tem duas faixas por olho. A curvatura dos cílios acompanha
// a abertura, o piscar e a pressão da pálpebra pelas formas da própria face.
uniform vec4 tint : source_color, color_conversion_disabled = vec4(.07,.04,.03,1.);
uniform float fullness = .5;

void fragment() {
	bool top = UV.y > .041;
	float u = abs(UV.x - .70825);
	float side = (u - .023) * 50.;
	float edge = abs(side);
	float v = top ? (.0624 - UV.y + .007*side*side) / .0096
		: (UV.y - .024 + .006*side*side) / .0088;
	// Fios curtos no canto interno. Na ponta os vizinhos convergem em
	// pequenos grupos. Nas vistas abertas só resta a sombra da raiz.
	float x = side * (top ? 16. : 12.);
	float phase = x - v * (.41 + .27*side + .15*sin(x*1.34));
	float group = floor(phase);
	float len = (.71 + .17*sin(2.31*group)) * smoothstep(-.93,-.49,side)
		* (1. - smoothstep(.66,1.02,side)) * (.78+.19*fullness);
	float width = ((top ? .18 : .073) + .011 * fullness) * (1.-smoothstep(.0,.92,v));
	float aa = fwidth(x);
	float root = (top ? .127 : .016) * (1.-smoothstep(.41,.81,edge));
	float radial = abs(fract(phase)-.5);
	if (v < -.06 || v > len || edge > .98 || (v > root && (radial > width || aa > (top ? .82 : .35)))) discard;
	ALBEDO = tint.rgb * (.80 + .25 * v) + (top ? .021 : .093);
	ROUGHNESS = .69;
	SPECULAR = .09;
	COR_SAIDA
}
