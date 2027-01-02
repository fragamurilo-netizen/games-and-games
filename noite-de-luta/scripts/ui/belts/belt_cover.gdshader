shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Acabamento da foto "capa": nítida na placa, desfocada no couro que vai embora, com a luz quente da arena e as
// duas beiras sumindo no escuro. Corre uma vez, no estúdio. A textura chega com a cor já multiplicada pelo alfa.
uniform vec3 luz_quente = vec3(1.16, 1.03, .84);

void fragment() {
	float longe = smoothstep(.48, 1., UV.x);
	vec2 raio = vec2(1., TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x) * longe * longe * .020;
	float giro = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715)))) * 6.2831853;
	vec4 soma = vec4(0.);
	for (int i = 0; i < 48; i++) {
		float a = giro + float(i) * 2.3999632;
		soma += textureLod(TEXTURE, UV + vec2(cos(a), sin(a)) * sqrt((float(i) + .5) / 48.) * raio, 0.);
	}
	soma /= 48.;
	// O texto da ficha escurece este lado do quadro: o meio-tom sobe para o metal continuar metal.
	vec3 cor = pow(soma.rgb / max(soma.a, .001), vec3(.80)) * luz_quente;
	COLOR = vec4(cor, soma.a * smoothstep(0., .20, UV.x) * (1. - smoothstep(.72, 1., UV.x)));
}
