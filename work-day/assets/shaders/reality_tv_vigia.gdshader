shader_type canvas_item;
render_mode unshaded;
// Câmera de canto da casa: cor lavada para o verde-azul, linhas finas, borda escura e cantoneiras de enquadramento.
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 q = UV - 0.5;
	vec3 t = textureLod(tela, SCREEN_UV, 0.0).rgb;
	float l = dot(t, vec3(0.3, 0.59, 0.11));
	t = mix(t, vec3(l) * vec3(0.86, 1.04, 1.0), 0.62);
	t *= 0.965 + 0.035 * sin(FRAGCOORD.y * 2.1);
	t *= 1.0 - 0.5 * smoothstep(0.16, 0.5, dot(q, q));
	vec2 m = vec2(0.5) - abs(q);
	m.x *= 1.78;
	float k = float(min(m.x, m.y) > 0.045 && min(m.x, m.y) < 0.049 && max(m.x, m.y) < 0.12);
	COLOR = vec4(mix(t, vec3(0.93, 0.97, 1.0), k * 0.8), COLOR.a);
}
