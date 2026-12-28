shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "surface_filter.gdshaderinc"
// Marcação do campo de futebol vista de longe. A faixa de 12 cm fica mais fina que um pixel na câmera de TV e a malha
// das linhas virava tracejado; aqui a tinta é calculada por distância, com a cobertura certa do pixel. De perto
// este plano some e ficam a malha e a tinta nas lâminas (Stage.lines).
uniform vec2 meio = vec2(34.0, 52.5);     // meia largura e meio comprimento
uniform float faixa = 0.12;
varying vec3 wp;
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v.xyz *= 0.998;
	POSITION = PROJECTION_MATRIX * v;
}
// Integra a tinta na direção normal à linha. Uma faixa muito distante
// conserva contraste suficiente para leitura sem virar um fio branco opaco.
float tinta(float d) {
	// Em ângulo rasante um pixel chega a cobrir muitos metros. Limitar
	// a largura a 95 cm de cada lado e atenuar a tinta no horizonte.
	float span = 1.22 * length(vec2(dFdx(d), dFdy(d)));
	float w = min(span, 0.76);
	float target = max(faixa, 0.87 * w);
	return stroke_coverage(d, target, w) * mix(0.48, 1.0, sqrt(faixa / target)) * (1.0 - smoothstep(0.74, 2.6, span));
}
float caixa(vec2 p, vec2 c, vec2 h) {
	vec2 q = abs(p - c) - h;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}
void fragment() {
	vec2 p = vec2(abs(wp.x), abs(wp.z));      // o campo é simétrico nos dois eixos
	float L = meio.y;
	float a = tinta(caixa(p, vec2(0.0), meio));
	float dentro = step(p.x, meio.x) * step(p.y, meio.y);
	a = max(a, tinta(wp.z) * step(p.x, meio.x));
	a = max(a, tinta(length(p) - 9.15));
	a = max(a, tinta(caixa(p, vec2(0.0, L), vec2(20.16, 16.5))) * dentro);
	a = max(a, tinta(caixa(p, vec2(0.0, L), vec2(9.16, 5.5))) * dentro);
	a = max(a, tinta(length(p - vec2(0.0, L - 11.0)) - 9.15) * step(p.y, L - 16.5));
	a = max(a, tinta(length(p - meio) - 1.0) * dentro);
	float marker = min(length(p - vec2(0.0, L - 11.0)), length(p));
	a = max(a, stroke_coverage(marker, 0.22, min(0.95, fwidth(marker))));
	float px = length(fwidth(wp.xz));
	if (a <= 0.0 || px <= 0.018) { discard; }
	ALBEDO = vec3(0.86, 0.88, 0.86);
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = a * smoothstep(0.018, 0.039, px);
}
