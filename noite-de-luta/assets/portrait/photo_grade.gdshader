shader_type canvas_item;
#include "res://assets/portrait/luz_estudio.gdshaderinc"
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
uniform bool skin_finish = false;
uniform bool studio = false;
uniform float seed = 0.0;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Variação contínua de pigmentação em duas escalas. O padrão fica preso
// ao retrato e não muda entre quadros nem depende do relógio.
float pigment(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), f.x), f.y) - 0.5;
}

float softbox(vec2 p) {
	return exp(-dot(p, p));
}

// A pose frontal de transmissão permite posicionar os refletores em relação
// ao eixo do rosto. Fora dela, seguimos apenas o relevo do próprio desenho.
vec3 finish_skin(vec3 c, vec2 uv, float y, float relief, float detail, float noise) {
	float skin = smoothstep(0.015, 0.105, c.r - c.b) * smoothstep(0.07, 0.26, y)
		* (1.0 - smoothstep(0.90, 1.0, y));
	vec2 p = uv * 512.0 + seed;
	float mottling = pigment(p * 0.104);
	float pores = pigment(p * 0.46);
	c += skin * detail * (vec3(0.028, 0.012, 0.009) * mottling + 0.036 * pores + 0.010 * noise);
	if (studio) {
		vec2 q = vec2(abs(uv.x - 0.5), uv.y);
		float cheeks = softbox((q - vec2(0.145, 0.49)) * vec2(14.0, 23.0));
		float brow = softbox((q - vec2(0.045, 0.312)) * vec2(9.0, 19.0));
		float nose = softbox((q - vec2(0.0, 0.465)) * vec2(39.0, 13.0));
		float sockets = softbox((q - vec2(0.105, 0.418)) * vec2(11.0, 20.0));
		float rim = smoothstep(0.145, 0.265, q.x) * (1.0 - smoothstep(0.58, 0.82, q.y));
		float key = softbox((uv - vec2(0.44, 0.39)) * vec2(3.4, 2.25));
		float shine = skin * (0.062 * cheeks + 0.055 * brow + 0.071 * nose);
		c *= 0.84 + 0.20 * key - 0.12 * sockets;
		c += vec3(0.058, 0.085, 0.14) * rim;
		c += shine * clamp(1.0 + 3.5 * relief + detail * (0.50 * pores + 0.28 * noise), 0.0, 2.0);
		c += vec3(0.034, -0.012, -0.013) * skin * (0.45 + cheeks);
		// Resposta gradual nos brancos da pele e preenchimento frio nas sombras.
		c -= 0.25 * max(c - 0.78, vec3(0.0));
		c += vec3(0.0, 0.006, 0.021) * (1.0 - smoothstep(0.12, 0.52, y));
		// Pele das fotos oficiais (3.35.0): mais cor e mais calor nos meios-tons (a pele
		// clara não fica rosa-acinzentada), luz que cai do rosto para o peito e um pouco
		// mais de corpo nas sombras, sem apagar a rebarba branca dos lados.
		float tone = luma(c);
		float mids = smoothstep(0.1, 0.32, tone) * (1.0 - smoothstep(0.86, 1.0, tone));
		c = mix(vec3(tone), c, 1.0 + skin * 0.058 * mids);
		c += skin * mids * vec3(0.008, 0.002, -0.006);
		c *= 1.0 - 0.3 * smoothstep(0.8, 1.0, uv.y) * (1.0 - 0.6 * rim);
		c -= skin * 0.05 * (1.0 - smoothstep(0.08, 0.4, tone)) * tone;
		// O rosto vira para longe do painel nas têmporas e nas bochechas de fora; a pele
		// clara não estoura nos planos de frente; o pescoço fica na sombra do queixo e as
		// órbitas um pouco mais fundas. O quadro é o mesmo em todo tamanho (queixo a 74%).
		c *= 1.0 - skin * 0.15 * smoothstep(0.1, 0.24, q.x) * (1.0 - 0.5 * rim);
		c *= 1.0 - skin * 0.09 * smoothstep(0.62, 0.92, tone);
		c *= 1.0 - 0.114 * softbox((q - vec2(0.0, 0.777)) * vec2(6.0, 19.0));
		c *= 1.0 - skin * 0.044 * sockets;
		// Luz neutra do mesmo painel do retrato sintético. Recupera
		// sombra nos olhos e pescoço sem tingir cabelo e equipamento.
		float fill = (1.0 - smoothstep(0.18, 0.55, tone)) * smoothstep(0.02, 0.145, tone);
		c += vec3(0.035, 0.045, 0.055) * fill * (0.32 + 0.68 * skin);
		c += skin * vec3(-0.018, 0.004, 0.009);
	}
	return c;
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
	if (skin_finish && src.a > 0.98) {
		c = finish_skin(c, UV, l2, relief, smoothstep(1.05, 2.7, radius_px), g);
	}
	if (studio) {
		c = studio_lighting(c, UV, 0.383, 0.68);
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), src.a);
}
