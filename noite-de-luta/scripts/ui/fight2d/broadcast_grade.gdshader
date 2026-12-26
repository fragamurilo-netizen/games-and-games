shader_type canvas_item;
// Acabamento da imagem da luta, como na mesa de corte: nitidez de lente, meio-tom com mais contraste,
// sombra fria e luz quente, e os cantos um pouco mais escuros para a jaula segurar o olhar.
// Só trata a cor da cena; placar e legendas são desenhados por cima, sem passar por aqui.
uniform float vignette = .24;
uniform float sharp = .30;
uniform float grade = 1.;

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 around = texture(TEXTURE, UV + vec2(px.x, 0.)).rgb + texture(TEXTURE, UV - vec2(px.x, 0.)).rgb
		+ texture(TEXTURE, UV + vec2(0., px.y)).rgb + texture(TEXTURE, UV - vec2(0., px.y)).rgb;
	// O limite evita a borda branca em volta do atleta.
	c = max(c + clamp((c - around * .25) * sharp, vec3(-.05), vec3(.05)), vec3(0.));
	float l = dot(c, vec3(.299, .587, .114));
	vec3 curve = mix(c, c * c * (3. - 2. * c), .22);
	vec3 toned = curve * mix(vec3(.95, .99, 1.07), vec3(1.03, 1.005, .965), smoothstep(.10, .62, l));
	c = mix(c, toned, grade);
	vec2 q = (UV - .5) * vec2(1., .9);
	float edge = smoothstep(.36, .82, length(q));
	COLOR = vec4(c * (1. - vignette * edge), 1.);
}
