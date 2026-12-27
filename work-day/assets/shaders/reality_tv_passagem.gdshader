shader_type canvas_item;
render_mode unshaded;
// Passagem entre cartelas: lâminas de diafragma varrem a tela na diagonal, na cor da noite. `p` vai de 0 a 1.
uniform float p : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor : source_color = vec4(1.0, 0.18, 0.49, 1.0);

void fragment() {
	float d = (UV.x * 1.78 + (1.0 - UV.y) * 0.6) / 2.38;
	float x = p * 1.9 - 0.45;                      // frente da faixa
	float a = 0.0;
	vec3 c = cor.rgb;
	for (int i = 0; i < 3; i++) {
		float o = x - float(i) * 0.13;
		float w = 0.085 - float(i) * 0.02;
		float b = smoothstep(o - w - 0.002, o - w, d) * (1.0 - smoothstep(o + w, o + w + 0.002, d));
		c = mix(c, i == 1 ? vec3(0.04, 0.05, 0.14) : mix(cor.rgb, vec3(1.0), i == 2 ? 0.75 : 0.0), b);
		a = max(a, b);
	}
	COLOR = vec4(c, a);
}
