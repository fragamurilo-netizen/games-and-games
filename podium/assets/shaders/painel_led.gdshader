shader_type spatial;
// Painel de LED com imagem desenhada na hora (PainelLed). De perto aparecem os pontinhos e as emendas dos módulos;
// de longe só a imagem. O vidro fosco preto entre os pontos escurece a tela e segura o reflexo do sol.
uniform sampler2D tela : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 metros = vec2(2.0, 1.0);
uniform float passo = 0.0048;         // distância entre LEDs, em metros
uniform float forca = 1.25;
global uniform float crowd_light;
varying vec3 olho;

void fragment() {
	vec2 m = UV * metros;
	float w = max(fwidth(m.x), fwidth(m.y));
	float near = clamp(1.15 - w / passo * 1.8, 0.0, 1.0);
	// de perto a imagem anda em degraus, um por LED
	vec2 uv = mix(UV, (floor(m / passo) + 0.5) * passo / metros, near);
	vec3 c = textureGrad(tela, uv, dFdx(UV), dFdy(UV)).rgb;
	vec2 g = fract(m / passo) - 0.5;
	float ponto = mix(1.0, smoothstep(0.47, 0.24, length(g)) * 2.05, near);
	vec2 q = abs(fract(m / 0.32 + 0.5) - 0.5) * 0.32;
	float emenda = 1.0 - smoothstep(0.0006, 0.0016 + w, min(q.x, q.y));
	float borda = smoothstep(0.0, 0.010, min(min(m.x, metros.x - m.x), min(m.y, metros.y - m.y)));
	// visto de lado o LED perde força e esfria
	float lado = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	c *= mix(vec3(0.42, 0.45, 0.52), vec3(1.0), smoothstep(0.03, 0.42, lado));
	ALBEDO = mix(vec3(0.012, 0.013, 0.016), vec3(0.030), emenda);
	EMISSION = c * ponto * forca * borda * (1.0 - 0.45 * emenda) * mix(1.12, 1.0, crowd_light);
	ROUGHNESS = 0.36;
	SPECULAR = 0.45;
}
