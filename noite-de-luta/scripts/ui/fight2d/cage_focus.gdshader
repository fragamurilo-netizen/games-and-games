shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "cor_saida.gdshaderinc"

// A câmera acompanha os atletas. Na grade a malha continua nítida.
// Quando a dupla volta ao centro, a lente longa reduz a frequência do
// arame distante. O filtro usa a pirâmide já calculada da textura do elo.
uniform sampler2D chain : filter_linear_mipmap, repeat_enable;
uniform vec2 repeats = vec2(16.,14.);
uniform vec3 focus : source_color, color_conversion_disabled = vec3(0.,4.,0.);
uniform bool cinema = true;
uniform bool loaded = false;
uniform vec4 contact[16];
uniform float bow[24];
uniform vec2 panel_frame = vec2(0.,1.);
varying float focal_depth;
varying float tension;

void vertex() {
	tension = 0.;
	if (loaded) {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
		vec3 axis = MODEL_MATRIX[2].xyz;
		// Contato local. Só há carga se o raio do corpo
		// alcançar o painel. Duas áreas vizinhas não somam a mesma força.
		for (int i=0; i<16; i++) {
			vec3 diff = p - contact[i].xyz;
			float gap = dot(diff,axis);
			float depth = contact[i].w - gap;
			float proximity = smoothstep(-.12,.18,depth);
			vec3 planar = diff - gap*axis;
			float r = .94 + contact[i].w;
			tension = max(tension,proximity * (1. - smoothstep(.0,r*r,dot(planar,planar))));
		}
		vec2 edge = min(UV,vec2(1.)-UV);
		tension *= smoothstep(.0,.09,min(edge.x,edge.y));
		// O painel vibra entre o rodapé e o corrimão. A fase segue
		// a tela quando a câmera muda de eixo. Postes ficam fixos.
		float step_angle = max(panel_frame.y,.01);
		float theta = mod(atan(axis.x,axis.z)+panel_frame.x+.5*step_angle,6.2831853);
		int panel = clamp(int(floor(theta/step_angle)),0,23);
		float mode = sin(3.14159265*UV.x)*sin(3.14159265*UV.y);
		float travel = bow[panel]*mode;
		VERTEX.z += .125*tension + travel;
		tension += 1.65*travel;
	}
	UV *= repeats;
	focal_depth = -(VIEW_MATRIX * vec4(focus,1.)).z;
}

void fragment() {
	float behind = max(0., -VERTEX.z - focal_depth);
	float lens = smoothstep(2.9,7.3,LENTE);
	// Nos quadros de transmissão o losango preto do fundo aparece inteiro, riscando a torcida. Só a lente bem longa o desmancha.
	float blur = cinema ? smoothstep(4.,24.,behind) * (.04 + .55*lens*lens) : 0.;
	// O arame entre a lente e a dupla sai de foco e quase some, como na câmera colada na grade.
	// Meio nítido, ele riscava a pele de quem luta com listras verticais.
	float near = smoothstep(.4,3.4,focal_depth + VERTEX.z);
	float footprint = .70 + blur * (1.8 + 1.75*lens) + 7.5*near;
	vec4 link = textureGrad(chain,UV,dFdx(UV)*footprint,dFdy(UV)*footprint);
	// De longe o fio tem menos de um ponto de largura e a média da textura o apagava: a força volta aqui.
	float thin = smoothstep(.02,.12,length(fwidth(UV)));
	float wire = link.a * (1. + .42*thin*(1. - near));
	ALBEDO = link.rgb * (1. - .37*tension);
	ALPHA = min(wire,.93) * (1. - blur * .31) * (1. - .68*near);
	COR_SAIDA
}
