shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Do desenho chapado da marca para o que o metal precisa saber: R e G = inclinação da borda, B = sombra que ela faz em
// volta, A = .5 sem marca, acima em relevo, abaixo letra funda. Os zeros caem num valor exato (128), para a placa lisa
// continuar lisa. A metade de baixo (bandeiras) só passa.
uniform sampler2D tinta : filter_linear, repeat_disable;
uniform vec4 mm = vec4(.002, .002, 2., 1.6);
const vec2 ANEL[8] = vec2[8](vec2(1., 0.), vec2(.7071, .7071), vec2(0., 1.), vec2(-.7071, .7071), vec2(-1., 0.), vec2(-.7071, -.7071), vec2(0., -1.), vec2(.7071, -.7071));

float cabe(float v) {
	return (clamp(v, -1., 1.) * 127. + 128.) / 255.;
}

void fragment() {
	vec4 gr = texture(tinta, UV);
	COLOR = gr;
	if (UV.y < .5) {
		// Dois anéis: o de dentro acha a borda, o de fora a alarga no boleado do ourives.
		vec2 inc = vec2(0.);
		float longe = 0.;
		float halo = 0.;
		for (int i = 0; i < 8; i++) {
			vec2 d = ANEL[i];
			vec2 e = d * vec2(1., -.75) * mm.xy * mm.w;
			float a1 = texture(tinta, UV + e * .5).a;
			float a2 = texture(tinta, UV + e).a;
			inc += d * (a1 * 1.3 + a2);
			longe += a2;
			halo += texture(tinta, UV + e * 2.6).a;
		}
		inc *= -mm.z / mm.w * .10;
		float k = gr.a * (gr.r > .5 * gr.a ? 1. : -1.);
		COLOR = vec4(cabe(inc.x), cabe(inc.y), (1. - .50 * longe * .125) * (1. - .42 * halo * .125), cabe(k));
	}
}
