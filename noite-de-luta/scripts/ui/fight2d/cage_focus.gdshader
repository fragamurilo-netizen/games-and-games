shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// A câmera acompanha os atletas. Na grade a malha continua nítida.
// Quando a dupla volta ao centro, a lente longa reduz a frequência do
// arame distante. O filtro usa a pirâmide já calculada da textura do elo.
uniform sampler2D chain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 repeats = vec2(16.,14.);
uniform vec3 focus = vec3(0.,4.,0.);
uniform bool cinema = true;
varying float focal_depth;

void vertex() {
	UV *= repeats;
	focal_depth = -(VIEW_MATRIX * vec4(focus,1.)).z;
}

void fragment() {
	float behind = max(0., -VERTEX.z - focal_depth);
	float lens = smoothstep(2.9,7.3,PROJECTION_MATRIX[1][1]);
	float blur = cinema ? smoothstep(1.8,15.,behind) * (.42 + .58*lens) : 0.;
	float footprint = 1. + blur * (1.8 + 1.75*lens);
	vec4 link = textureGrad(chain,UV,dFdx(UV)*footprint,dFdy(UV)*footprint);
	ALBEDO = link.rgb;
	ALPHA = link.a * (1. - blur * .31);
}
