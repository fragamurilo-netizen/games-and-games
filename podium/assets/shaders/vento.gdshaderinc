// Vento das árvores: o tronco e a copa inteira cedem juntos (quanto mais alto, mais), em rajadas que atravessam o bosque.
// `p` é o vértice no espaço da árvore, `o` a posição dela no mundo.
uniform float vento = 1.0;
vec2 balanco(vec3 p, vec3 o) {
	float frente = o.x * 0.045 + o.z * 0.031;
	float raj = 0.55 + 0.45 * sin(TIME * 0.42 - frente) * sin(TIME * 0.173 - frente * 0.6 + 1.3);
	float fase = o.x * 0.7 + o.z * 1.1;
	float q = 0.60 * raj + 0.22 * sin(TIME * 1.05 + fase) + 0.09 * sin(TIME * 2.3 + fase * 1.7);
	float h2 = p.y * p.y;
	return vec2(0.92, 0.39) * q * h2 * 0.0021 * vento;
}
