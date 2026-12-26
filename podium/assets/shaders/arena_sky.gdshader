shader_type sky;
// Reflexo e luz ambiente dos ginásios: teto escuro com fileiras de refletores e público em volta.
// ginasio = 1 (Lights, quando o ginásio tem treliças de luz): teto bem escuro e só duas fileiras de refletores
// redondos sobre a quadra; no piso envernizado viram pontos de luz borrados, e não um teto todo aceso.
uniform vec3 top : source_color = vec3(0.10, 0.12, 0.18);
uniform vec3 mid : source_color = vec3(0.34, 0.36, 0.46);
uniform vec3 low : source_color = vec3(0.42, 0.38, 0.34);
uniform float lamps = 9.0;
uniform float ginasio = 0.0;
uniform float rows_x = 1.0;          // 1: treliças ao longo de x; 0: ao longo de z
uniform float rows_off = 0.55;       // afastamento das fileiras (tangente do ângulo visto do centro)
void sky() {
	vec3 d = EYEDIR;
	if (ginasio > 0.5) {
		vec3 t2 = vec3(0.03, 0.035, 0.05);
		vec3 m2 = vec3(0.13, 0.13, 0.16);
		vec3 l2 = vec3(0.17, 0.15, 0.13);
		vec3 c = d.y > 0.0 ? mix(m2, t2, smoothstep(0.0, 0.45, d.y)) : mix(m2, l2, smoothstep(0.0, -0.3, d.y));
		// público e placas na altura do horizonte: faixa um pouco mais viva e quente
		c += vec3(0.05, 0.035, 0.02) * smoothstep(0.25, 0.0, abs(d.y - 0.08));
		if (d.y > 0.1) {
			vec2 q = d.xz / d.y;
			vec2 r = rows_x > 0.5 ? q : q.yx;
			float fy = abs(abs(r.y) - rows_off);
			float fx = abs(fract(r.x / 0.2) - 0.5) * 0.2;
			float lamp = smoothstep(0.05, 0.022, length(vec2(fx, fy))) * smoothstep(1.7, 1.2, abs(r.x));
			c += vec3(1.0, 0.97, 0.92) * lamp * lamps;
			c += vec3(0.30, 0.29, 0.27) * smoothstep(0.2, 0.0, fy) * smoothstep(1.8, 1.0, abs(r.x)) * 0.3;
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
