shader_type sky;
// Reflexo e luz ambiente dos ginásios: teto escuro com fileiras de refletores e público em volta.
// ginasio = 1 (Lights, quando o ginásio tem treliças de luz): teto bem escuro e só duas fileiras de refletores
// redondos sobre a quadra; no piso envernizado viram pontos de luz borrados, e não um teto todo aceso.
uniform vec3 top : source_color = vec3(0.10, 0.12, 0.18);
uniform vec3 mid : source_color = vec3(0.34, 0.36, 0.46);
uniform vec3 low : source_color = vec3(0.42, 0.38, 0.34);
uniform float lamps = 9.0;
uniform float ginasio = 0.0;
uniform vec2 row_axis = vec2(1.0, 0.0);
uniform float row_length = 2.2;      // comprimento dividido pela altura
uniform float row_count = 12.0;
uniform vec3 bank_a : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 bank_b : source_color = vec3(0.84, 0.91, 1.0);
uniform vec3 frieze : source_color = vec3(0.0);
uniform float rows_off = 0.55;       // afastamento das fileiras (tangente do ângulo visto do centro)
void sky() {
	vec3 d = EYEDIR;
	if (ginasio > 0.5) {
		vec3 t2 = vec3(0.03, 0.035, 0.05);
		vec3 m2 = vec3(0.13, 0.13, 0.16);
		vec3 l2 = vec3(0.17, 0.15, 0.13);
		vec3 c = d.y > 0.0 ? mix(m2, t2, smoothstep(0.0, 0.45, d.y)) : mix(m2, l2, smoothstep(0.0, 0.3, -d.y));
		// público e placas na altura do horizonte: faixa um pouco mais viva e quente
		c += vec3(0.05, 0.035, 0.02) * (1.0 - smoothstep(0.0, 0.25, abs(d.y - 0.08)));
		c += frieze * 0.27 * (1.0 - smoothstep(0.008, 0.038, abs(d.y - 0.32)));
		if (d.y > 0.1) {
			vec2 q = d.xz / d.y;
			vec2 r = vec2(dot(q, row_axis), dot(q, vec2(-row_axis.y, row_axis.x)));
			float fy = abs(abs(r.y) - rows_off);
			float pitch = max(0.04, row_length / row_count);
			float fx = abs(fract((r.x + 0.5 * row_length) / pitch) - 0.5) * pitch;
			float ends = 1.0 - smoothstep(-0.012, 0.012, abs(r.x) - 0.5 * row_length);
			// Cada bateria deixa um reflexo retangular com cantos arredondados.
			// A meia borda mantém o brilho mesmo se a lâmpada ocupa poucos texels.
			float lamp = length(max(vec2(fx, fy) - vec2(0.15, 0.065) * pitch, vec2(0.0)));
			vec3 tint = mix(bank_a, bank_b, smoothstep(-0.3, 0.3, r.y));
			c += tint * lamps * (1.0 - smoothstep(0.003, 0.021, lamp)) * ends;
			c += tint * (0.09 / (1.0 + 155.0 * fy * fy)) * ends;
		}
		COLOR = c;
	} else {
		vec3 c = d.y > 0.0 ? mix(mid, top, smoothstep(0.0, 0.55, d.y)) : mix(mid, low, smoothstep(0.0, -0.3, d.y));
		if (d.y > 0.18) {
			vec2 q = d.xz / d.y;
			vec2 g = abs(fract(q * vec2(1.3, 0.9)) - 0.5);
			float l = smoothstep(0.20, 0.15, g.x) * smoothstep(0.10, 0.06, g.y) * smoothstep(3.2, 2.2, length(q));
			c += vec3(1.0, 0.97, 0.92) * l * lamps;
		}
		COLOR = c;
	}
}
