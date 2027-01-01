shader_type canvas_item;
// A luta sem o acabamento de cinema, com o brilho escolhido pela pessoa. O preto fica preto e o branco não estoura.
uniform float bright = 1.;

void fragment() {
	vec3 c = clamp(texture(TEXTURE,UV).rgb,0.,1.);
	COLOR = vec4(1. - pow(1. - c,vec3(bright)),1.);
}
