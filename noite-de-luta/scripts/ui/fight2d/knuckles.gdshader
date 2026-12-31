shader_type spatial;
render_mode cull_disabled, unshaded;
#include "cor_saida.gdshaderinc"
#include "fight_ink.gdshaderinc"

// A transferência se concentra no couro que faz contato. Dedos, fita
// de identificação e punho mantêm suas cores originais.
uniform float transfer;
uniform bool boxing;
uniform vec4 base : source_color, color_conversion_disabled;
varying vec3 point;

void vertex() {
	point = VERTEX;
	if (boxing) {
		point = point * vec3(.38,.47,.41) + vec3(.04,.203,0.);
	}
}

float hash31(vec3 v) {
	v = fract(v * vec3(.1074,.096,.1014));
	v += dot(v,v.yzx+27.117);
	return fract((v.x+v.y)*v.z);
}

void fragment() {
	vec3 color = boxing ? base.rgb : COLOR.rgb;
	float contact = smoothstep(.23,.41,point.y) * smoothstep(-.079,.049,point.x);
	float leather = hash31(floor(point*164.0));
	float stain = 0.;
	if (transfer > 0.) {
		float noise = sin(point.z*138. + 2.21*sin(point.y*42.))*.117;
		noise += sin(point.z*254.+point.y*24.)*.124 + leather*.31;
		float knuckle = dot(vec2(point.y-.406,point.z+.023),vec2(4.5,1.7));
		float patch = (1.0-abs(knuckle))*.66 + noise;
		float smear = smoothstep(.004,.29,transfer);
		stain = smear*smoothstep(.61-.32*smear,.95,patch)*contact;
	}
	float wear = .033*smoothstep(.25,.42,point.y) * leather * contact;
	vec3 dye = mix(color+vec3(wear),vec3(.403,.023,.032),stain);
	float hide = boxing ? 1. : smoothstep(-.144,.016,point.x);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = sports_ink(dye,n,VIEW,1.-hide,0.,hide,0.,0.);
	COR_SAIDA
}
