shader_type canvas_item;
render_mode unshaded;
// Lente da câmera de TV: recupera a nitidez que o anti-serrilhado temporal tira, escurece de leve os cantos e
// põe um grão quase invisível, que quebra o liso de computador. Fica embaixo da interface.
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;
uniform float nitidez = 0.25;
uniform float vinheta = 0.10;
uniform float grao = 0.012;

float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = textureLod(tela, SCREEN_UV, 0.0).rgb;
	vec3 n = textureLod(tela, SCREEN_UV + vec2(0.0, -px.y), 0.0).rgb;
	vec3 s = textureLod(tela, SCREEN_UV + vec2(0.0, px.y), 0.0).rgb;
	vec3 e = textureLod(tela, SCREEN_UV + vec2(px.x, 0.0), 0.0).rgb;
	vec3 w = textureLod(tela, SCREEN_UV + vec2(-px.x, 0.0), 0.0).rgb;
	// nitidez que respeita o contraste local: não cria halo em volta das pessoas
	vec3 lo = min(c, min(min(n, s), min(e, w)));
	vec3 hi = max(c, max(max(n, s), max(e, w)));
	vec3 amp = sqrt(clamp(min(lo, 1.0 - hi) / max(hi, vec3(0.001)), 0.0, 1.0));
	vec3 k = -amp * mix(0.0, 0.2, nitidez);
	c = clamp((c + (n + s + e + w) * k) / (1.0 + 4.0 * k), 0.0, 1.0);
	vec2 d = SCREEN_UV - 0.5;
	c *= 1.0 - vinheta * smoothstep(0.18, 0.62, dot(d, d) * 1.6);
	float g = h(FRAGCOORD.xy + fract(TIME) * 317.0) - 0.5;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c += g * grao * (1.0 - smoothstep(0.55, 1.0, l));
	COLOR = vec4(c, 1.0);
}
