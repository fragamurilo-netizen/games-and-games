shader_type sky;
// Reflexo e luz ambiente dos ginásios: teto escuro com fileiras de refletores e público em volta.
uniform vec3 top : source_color = vec3(0.10, 0.12, 0.18);
uniform vec3 mid : source_color = vec3(0.34, 0.36, 0.46);
uniform vec3 low : source_color = vec3(0.42, 0.38, 0.34);
uniform float lamps = 9.0;
void sky() {
	vec3 d = EYEDIR;
	vec3 c = d.y > 0.0 ? mix(mid, top, smoothstep(0.0, 0.55, d.y)) : mix(mid, low, smoothstep(0.0, -0.3, d.y));
	if (d.y > 0.18) {
		vec2 q = d.xz / d.y;
		vec2 g = abs(fract(q * vec2(1.3, 0.9)) - 0.5);
		float l = smoothstep(0.20, 0.15, g.x) * smoothstep(0.10, 0.06, g.y) * smoothstep(3.2, 2.2, length(q));
		c += vec3(1.0, 0.97, 0.92) * l * lamps;
	}
	COLOR = c;
}
