shader_type canvas_item;
// Acabamento da imagem da luta: a lente escurece de leve os cantos e a jaula iluminada segura o olhar.
// Só multiplica a cor da cena; placar e legendas são desenhados por cima, sem passar por aqui.
uniform float vignette = .24;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 q = (UV - .5) * vec2(1., .9);
	float edge = smoothstep(.36, .82, length(q));
	c.rgb *= 1. - vignette * edge;
	COLOR = c;
}
