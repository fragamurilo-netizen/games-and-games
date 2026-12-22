// Mesmo concreto do calçamento em ambos os lados da sarjeta e nos pátios.
// A intensidade do relevo diminui nos ladrilhos polidos ou vitrificados.
uniform sampler2D paving_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_rough : filter_linear_mipmap, repeat_enable;

vec3 cv_paving(vec2 p, float px, out vec2 slope, out float roughness) {
	vec2 st = p / 1.8;
	float lod = max(0.0, log2(max(px, 0.001) * (1024.0 / 1.8)));
	slope = (textureLod(paving_normal, st, lod).rg * 2.0 - 1.0) * 0.32;
	roughness = textureLod(paving_rough, st, lod).r;
	return textureLod(paving_base, st, lod).rgb * vec3(0.76, 0.88, 1.01);
}

// Integral do traço periódico no pixel. A largura é calculada antes de
// ramificar por padrão de bairro, onde as derivadas seriam indefinidas.
float paving_stripe(float x, float on, float period, float px) {
	vec2 ends = (mod(x, period) + vec2(-0.5, 0.5) * px) / period;
	vec2 amount = floor(ends) * on + min(fract(ends) * period, vec2(on));
	return clamp((amount.y - amount.x) / px, 0.0, 1.0);
}

// Na orla de Porto Aurora a crista acompanha a praia, que corre de leste
// a oeste. A mesma onda prossegue para fora da fatia feita à mão.
float cv_wave(vec2 p) {
	return p.y + 0.47 * sin(p.x * 1.46) + 0.09 * sin(p.x * 2.92);
}
