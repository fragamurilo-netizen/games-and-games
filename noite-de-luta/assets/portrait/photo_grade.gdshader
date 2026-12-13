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
uniform float contrast = 0.24;
uniform float saturation = 0.92;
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
	// Média local em dois anéis (12 amostras): a diferença para ela é a textura fina.
	// (1.56: pesada pelo alfa: no recorte, o transparente em volta puxava a média para o preto)
	vec3 sum = src.rgb * 2.0 * src.a;
	float wsum = 2.0 * src.a;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		vec2 d = vec2(cos(a), sin(a));
		vec4 s1 = texture(screen_tex, uv + d * px);
		vec4 s2 = texture(screen_tex, uv + d.yx * vec2(1.0, -1.0) * px * 2.0);
		sum += s1.rgb * s1.a + s2.rgb * s2.a * 0.7;
		wsum += s1.a + s2.a * 0.7;
	}
	vec3 c = src.rgb;
	vec3 blur = wsum > 0.001 ? sum / wsum : c;
	float l = luma(c);
	// Microcontraste: mais forte nos meios-tons, quase nada no preto e no branco
	float mid = smoothstep(0.03, 0.2, l) * (1.0 - smoothstep(0.75, 0.98, l));
	// 1.56: só a textura fina; num contorno forte (rosto contra o fundo escuro, ombro, cabelo) o
	// realce fazia um fio claro em volta de tudo, o recorte de "máscara" e de adesivo
	vec3 dt = c - blur;
	dt *= 1.0 - smoothstep(0.05, 0.14, abs(luma(dt)));
	// Conserva o relevo dos fios escuros sem aumentar a granulação
	// cromática da pele nas zonas iluminadas.
	float fibers = 1.0 - smoothstep(0.12, 0.42, l);
	c += mix(vec3(luma(dt)), dt, 0.28) * clarity * (mid + 0.33 * fibers);
	c += vec3(0.009, 0.009, 0.012) * fibers;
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
