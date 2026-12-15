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
	vec4 src = texture(screen_tex, uv);
	vec3 c = src.rgb;
	float l = luma(c);
	vec2 sum = vec2(l * src.a);
	vec2 mass = vec2(src.a);
	vec2 radii = vec2(max(0.75, radius_px * 0.54), radius_px * 3.4);
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		vec2 d = vec2(cos(a), sin(a));
		vec4 s1 = texture(screen_tex, uv + d * SCREEN_PIXEL_SIZE * radii.x);
		vec4 s2 = texture(screen_tex, uv + d.yx * vec2(1.0, -1.0) * SCREEN_PIXEL_SIZE * radii.y);
		// Um fio diante da pele ou a orelha diante da arena não
		// devem trazer a cor do outro plano para dentro do retrato.
		vec2 light = vec2(luma(s1.rgb), luma(s2.rgb));
		vec2 w = vec2(s1.a, s2.a) * (1.0 - smoothstep(vec2(0.075), vec2(0.23, 0.31), abs(light - l)));
		sum += light * w;
		mass += w;
	}
	// O anel interno resolve fios, íris e poros. O externo dá relevo
	// à sobrancelha e à barba sem aumentar o ruído de cor.
	vec2 blur = sum / max(mass, vec2(0.001));
	float fine = l - blur.x;
	float shape = blur.x - blur.y;
	float mid = smoothstep(0.03, 0.2, l) * (1.0 - smoothstep(0.75, 0.98, l));
	float fibers = 1.0 - smoothstep(0.12, 0.42, l);
	float micro = fine * (1.0 - smoothstep(0.057, 0.16, abs(fine)));
	float relief = shape * (1.0 - smoothstep(0.09, 0.195, abs(shape)));
	c += (micro * 0.91 + relief * 0.47) * clarity * (mid + 0.43 * fibers);
	c += vec3(0.009, 0.009, 0.012) * fibers;
	// A curva da luz preserva a matiz, inclusive no vermelho dos lábios.
	float y = clamp(luma(c), 0.0, 1.0);
	c += (y * y * (3.0 - 2.0 * y) - y) * contrast * 1.19;
	// Meios-tons um pouco menos saturados; sombras levemente frias, luzes neutras
	float l2 = luma(c);
	c = mix(vec3(l2), c, saturation + 0.043 * mid);
	c += vec3(-0.008, 0.0, 0.012) * (1.0 - smoothstep(0.0, 0.35, l2));
	// Grão fino, mais visível nas sombras
	float g = hash(FRAGCOORD.xy + seed) - 0.5;
	c += g * grain * (1.0 - l2 * 0.6);
	COLOR = vec4(clamp(c, 0.0, 1.0), src.a);
}
