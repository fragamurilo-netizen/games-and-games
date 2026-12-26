shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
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
// Cobertura da faixa quando o eixo está a d metros: nunca passa de um pixel de largura sem perder força na mesma medida.
float tinta(float d) {
	float w = max(length(vec2(dFdx(d), dFdy(d))), 0.0001);
	float r = faixa * 0.5;
	float larg = max(r, w * 0.62);
	return clamp((larg - abs(d)) / w + 0.5, 0.0, 1.0) * min(1.0, 0.30 + r / larg * 0.85);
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
	a = max(a, tinta(max(0.0, length(p - vec2(0.0, L - 11.0)) - 0.05)));
	a = max(a, tinta(max(0.0, length(p) - 0.05)));
	float px = length(fwidth(wp.xz));
	ALBEDO = vec3(0.86, 0.88, 0.86);
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = a * smoothstep(0.018, 0.045, px);
}
