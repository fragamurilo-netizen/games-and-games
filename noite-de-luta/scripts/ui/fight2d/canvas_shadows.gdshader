shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
#include "cor_saida.gdshaderinc"
// Um retângulo por osso. O quarto canal indica qual ponta é mais larga.
varying flat vec4 shape;

void vertex() {
	shape = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float along = clamp(.5 + .5 * p.x / max(shape.x,.001),0.,1.);
	float slope = 2. * shape.w - 1.;
	float width = 1. - max(slope,0.) + slope*along;
	p.x = max(0., abs(p.x) - shape.x) / max(1. - shape.x, .001);
	float d2 = dot(p,p) / max(width * width,.0001);
	float profile = max(0.,1. - d2);
	float density = mix(shape.y,shape.z,along);
	ALBEDO = vec3(.012,.017,.028);
	ALPHA = density * profile * profile * (1. - .66 * min(1.,d2));
	COR_SAIDA
}
