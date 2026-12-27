// Oito apoios mais recentes na vizinhança da câmera, em coordenadas do mundo.
uniform vec4 steps[8];
float flattening(vec2 p) {
	float weight = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 offset = p - steps[i].xy;
		weight = max(weight, steps[i].z * (1.0 - smoothstep(0.0016, 0.0196, dot(offset, offset))));
	}
	return weight;
}
