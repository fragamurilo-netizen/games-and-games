shader_type canvas_item;
render_mode unshaded;
// Fundo das cartelas do programa: a casa ao vivo continua atrás. `cheio` 0 deixa a imagem livre em cima e só assenta o
// letreiro embaixo; 1 cobre tudo para ler lista de votos. Faixas diagonais correm devagar na cor da noite.
uniform vec4 cor : source_color = vec4(1.0, 0.18, 0.49, 1.0);
uniform vec4 noite : source_color = vec4(0.024, 0.035, 0.086, 1.0);
uniform float cheio : hint_range(0.0, 1.0) = 1.0;
uniform float arquivo : hint_range(0.0, 1.0) = 0.0;      // lembrança: a imagem de agora esfria e perde cor
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 u = UV;
	float base = smoothstep(0.46, 0.80, u.y) * 0.90 + smoothstep(0.75, 1.0, abs(u.x - 0.5) * 2.0) * 0.18;
	float a = mix(base, 0.80, cheio);
	float d = u.x * 1.78 + u.y * 0.55 - TIME * 0.018;
	float f = smoothstep(0.42, 0.44, abs(fract(d * 1.6) - 0.5)) * 0.10 + smoothstep(0.482, 0.488, abs(fract(d * 1.6 + 0.21) - 0.5)) * 0.35;
	vec3 c = noite.rgb + cor.rgb * f * mix(smoothstep(0.55, 1.0, u.y), 0.8, cheio);
	vec3 t = textureLod(tela, SCREEN_UV, 0.0).rgb;
	vec3 velha = vec3(dot(t, vec3(0.3, 0.59, 0.11))) * vec3(0.74, 0.84, 1.08);
	velha *= 1.0 - 0.45 * smoothstep(0.12, 0.62, dot(u - 0.5, u - 0.5) * 1.8);
	t = mix(t, velha, arquivo * 0.85);
	COLOR = vec4(mix(t, c, clamp(a, 0.0, 1.0)), COLOR.a);
}
