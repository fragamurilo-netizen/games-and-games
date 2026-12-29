// Onde a grama cresce. O chão (terra e fundo) e as lâminas (grama) leem a mesma conta, por isso sempre concordam.
// Quem inclui declara antes: ruido, costa_tex, x0, dx.
uniform sampler2D verde_t : filter_linear, repeat_disable;     // r: grama, g: perto da estrada, b: terreiro (Relevo.plantar)
uniform vec4 verde_a = vec4(0.0);                              // x0, z0, 1/largura, 1/fundura
uniform float estrada_r = 0.0;                                 // metros da linha da praia até o meio da estrada; 0 = sem
uniform vec3 capim = vec3(0.16, 0.17, 0.06);
uniform float capim_farto = 1.0;                               // quanto o lugar é verde (flora.capim do pico)

float costa_em(float x) { return textureLod(costa_tex, vec2((x - x0) / (512.0 * dx), 0.5), 0.0).x; }
vec4 verde_em(vec2 p) {
	if (verde_a.z <= 0.0) return vec4(0.0);
	vec2 uv = (p - verde_a.xy) * verde_a.zw;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return vec4(0.0);
	return textureLod(verde_t, uv, 0.0);
}
/// Distância até o meio da estrada (m), já com a beira irregular; 99 = longe.
float da_estrada(vec2 p, vec4 vd) {
	if (estrada_r <= 0.0 || vd.g <= 0.02) return 99.0;
	return abs(p.y - costa_em(p.x) - estrada_r);
}
/// Cobertura de grama, 0 a 1. A beira se desfaz em moitas e sobra uma faixa rala entre os dois trilhos de roda.
float gramado(vec2 p, vec4 vd) {
	float a = textureLod(ruido, p * 0.021, 0.0).g, b = textureLod(ruido, p * 0.113 + 0.3, 0.0).r;
	float g = smoothstep(0.34, 0.66, vd.r * (0.55 + 0.45 * capim_farto) + (a - 0.5) * 0.85 + (b - 0.5) * 0.45);
	float de = da_estrada(p, vd) + (b - 0.5) * 1.1;
	float beira = smoothstep(2.3, 3.7, de), meio = smoothstep(0.42, 0.12, de) * 0.55 * smoothstep(0.38, 0.6, a + b * 0.4);
	return g * max(beira, meio) * (1.0 - smoothstep(0.25, 0.8, vd.b + (b - 0.5) * 0.5));
}
/// Cor do chão embaixo da grama: terra com palha de perto, a média das lâminas de longe.
vec3 chao_verde(vec2 p, vec3 terra, float dist) {
	float a = textureLod(ruido, p * 0.017, 0.0).b, b = texture(ruido, p * 0.31).r, c = texture(ruido, p * 1.7).g;
	vec3 solo = terra * mix(vec3(0.26, 0.22, 0.13), vec3(0.50, 0.44, 0.24), c) * mix(0.8, 1.15, b);
	vec3 longe = capim * mix(vec3(0.82, 0.95, 0.85), vec3(1.30, 1.18, 1.0), a) * mix(0.62, 1.16, b);
	return mix(mix(solo, longe * 0.62, 0.65), longe, smoothstep(6.0, 60.0, dist));
}
