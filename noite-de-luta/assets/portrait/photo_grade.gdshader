shader_type canvas_item;
render_mode blend_disabled;

// Revelação de foto dos retratos (1.37.0): o desenho vetorial sai liso e de baixo contraste; as
// fotos oficiais de atleta têm pele com microcontraste, sombras densas, meios-tons um pouco
// dessaturados e grão fino. Lê o que já foi desenhado na tela e devolve a imagem "revelada",
// com o mesmo alfa (os retratos recortados continuam recortados).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
// Raio do desfoque usado no microcontraste, em pixels da tela (cresce com o retrato).
uniform float radius_px = 3.0;
uniform float clarity = 0.6;
uniform float contrast = 0.3;
uniform float saturation = 0.9;
uniform float grain = 0.02;
uniform float seed = 0.0;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE * radius_px;
	vec4 src = texture(screen_tex, uv);
	// Média local em dois anéis (12 amostras): a diferença para ela é a textura fina
	vec3 sum = src.rgb * 2.0;
	float wsum = 2.0;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		vec2 d = vec2(cos(a), sin(a));
		sum += texture(screen_tex, uv + d * px).rgb;
		sum += texture(screen_tex, uv + d.yx * vec2(1.0, -1.0) * px * 2.0).rgb * 0.7;
		wsum += 1.7;
	}
	vec3 blur = sum / wsum;
	vec3 c = src.rgb;
	float l = luma(c);
	// Microcontraste: mais forte nos meios-tons, quase nada no preto e no branco
	float mid = smoothstep(0.03, 0.2, l) * (1.0 - smoothstep(0.75, 0.98, l));
	c += (c - blur) * clarity * mid;
	// Curva em S suave em torno dos meios-tons (sombra mais densa, luz que respira)
	vec3 s = c * c * (3.0 - 2.0 * c);
	c = mix(c, s, contrast);
	// Meios-tons um pouco menos saturados; sombras levemente frias, luzes neutras
	float l2 = luma(c);
	c = mix(vec3(l2), c, saturation);
	c += vec3(-0.008, 0.0, 0.012) * (1.0 - smoothstep(0.0, 0.35, l2));
	// Grão fino, mais visível nas sombras
	float g = hash(FRAGCOORD.xy + seed) - 0.5;
	c += g * grain * (1.0 - l2 * 0.6);
	COLOR = vec4(clamp(c, 0.0, 1.0), src.a);
}
