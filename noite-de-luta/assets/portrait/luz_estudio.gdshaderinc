// Luz de retrato no espaço do quadro, com a mesma direção nos dois estilos.
// A faixa sob a mandíbula não alcança as laterais iluminadas dos ombros.
float studio_panel(vec2 delta, vec2 radius) {
	vec2 q = delta / radius;
	float a = max(0.0, 1.0 - dot(q,q));
	return a * a;
}

vec3 studio_lighting(vec3 c, vec2 uv, float eyes, float chin) {
	float x = uv.x - 0.5;
	float ax = abs(x);
	float y = uv.y - eyes;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float skin = smoothstep(0.045, 0.28, l) * (1.0 - smoothstep(0.72, 0.99, l));
	float forehead = studio_panel(vec2(x + 0.018, y + 0.145), vec2(0.148, 0.096));
	float nose = studio_panel(vec2(x + 0.005, y - 0.043), vec2(0.029, 0.112));
	float cheek = studio_panel(vec2(ax - 0.119, y - 0.066), vec2(0.099, 0.058));
	float orbit = studio_panel(vec2(ax - 0.087, y + 0.013), vec2(0.107, 0.048));
	float neck = studio_panel(vec2(x, uv.y - chin - 0.047), vec2(0.20, 0.133));
	float side = smoothstep(0.104, 0.21, ax) * (1.0 - smoothstep(chin - 0.13, chin, uv.y));
	float rim = studio_panel(vec2(ax - 0.192, y + 0.048), vec2(0.046, 0.22));
	vec3 light_color = vec3(1.0, 0.94, 0.89);
	float softbox = 0.115 * forehead + 0.07 * nose + 0.071 * cheek;
	c *= 1.018 - 0.099 * orbit - 0.26 * neck - 0.11 * side;
	c += skin * (1.0 - c) * (light_color * softbox + vec3(0.074,0.09,0.119) * rim);
	c += vec3(0.008, 0.004, 0.0) * skin;
	// Preserve o relevo da pele sob o flash sem estourar a testa.
	float roll = smoothstep(0.57, 0.98, l);
	c += 0.115 * (l - 0.426) * skin;
	c *= 1.0 - roll * vec3(0.051, 0.083, 0.088);
	float ridge = studio_panel(vec2(x + 0.009, y - 0.032), vec2(0.014, 0.079));
	c += (1.0 - c) * (0.112 * ridge + 0.055 * cheek) * skin;
	// O mesmo painel lateral da malha fotográfica, aqui limitado ao
	// contorno do desenho. A luz da direita recorta o rosto e o cabelo.
	float right = smoothstep(-0.12, 0.22, x);
	float cheekbone = studio_panel(vec2(ax - 0.138, y - 0.134), vec2(0.083, 0.073));
	float portrait = 1.0 - smoothstep(chin, chin + 0.18, uv.y);
	c *= (1.122 - 0.249 * right) * (1.0 + 0.10 * cheek - 0.14 * cheekbone);
	vec3 edge = mix(vec3(0.036, 0.033, 0.029), vec3(0.118, 0.147, 0.176), right);
	c += (1.0 - c) * edge * smoothstep(0.10, 0.245, ax) * portrait;
	float shade = 1.0 - smoothstep(0.03, 0.36, l);
	c += vec3(0.025, 0.028, 0.034) * shade;
	float value = dot(c, vec3(0.299, 0.587, 0.114));
	return clamp(mix(vec3(value), c, 0.93 - 0.09 * shade), 0.0, 1.0);
}
