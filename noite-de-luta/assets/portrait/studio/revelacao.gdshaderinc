// A mesma resposta para a cabeça e o busto, inclusive no ensaio de meio corpo.
// A curva opera em luminância. Curvas RGB separadas deixam a pele escura cor
// de cobre e apagam a sombra no canal vermelho da pele clara.
vec3 develop(vec3 c) {
	c = max(c, vec3(0.0));
	float y = luma(c);
	float f = clamp(y, 0.0, 1.0);
	float value = f + 0.105 * f * (1.0 - f) + 0.32 * f * (1.0 - f) * (2.0 * f - 1.0);
	float top = max(y - 0.72, 0.0);
	value -= top * top * 0.67;
	float deep = 1.0 - smoothstep(0.03, 0.40, y);
	vec3 fill = vec3(0.007, 0.010, 0.016) * deep;
	float chroma = (0.97 - 0.09 * deep) * (1.0 - 0.36 * smoothstep(0.67, 0.95, y));
	return clamp(vec3(value) + (c - y) * chroma + fill, 0.0, 1.0);
}

// Frequências fixadas à superfície. As mais finas desaparecem na miniatura.
float grain_at(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float pores(vec2 p, float footprint) {
	float coarse = grain_at(floor(p * 214.0)) - 0.5;
	float fine = grain_at(floor(p * 503.0)) - 0.5;
	return coarse * (1.0 - smoothstep(0.0029, 0.0070, footprint))
		+ fine * (1.0 - smoothstep(0.0014, 0.0038, footprint));
}
