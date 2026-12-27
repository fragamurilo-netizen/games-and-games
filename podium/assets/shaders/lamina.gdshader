shader_type spatial;
// Lâmina de esgrima: malha reta ao longo de +Z (0 no copo, `comp` na ponta). Ao tocar, encurta e arqueia para +Y; solta, chicoteia.
uniform float comp = 0.9;
uniform float corda = 0.9;      // distância do copo até a ponta apoiada
uniform float arco = 0.0;       // altura do arco no meio (m)
uniform float vibra = 0.0;      // desvio da ponta (m) enquanto oscila
varying float t;
void vertex() {
	t = VERTEX.z / comp;
	float inc = 4.0 * arco * (1.0 - 2.0 * t) / comp;
	VERTEX.y += 4.0 * arco * t * (1.0 - t) + vibra * t * t;
	VERTEX.z *= corda / comp;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0, -inc * NORMAL.y));
}
void fragment() {
	// aço forjado, fita na ponta e o botão de contato
	float fita = smoothstep(0.845, 0.85, t) * (1.0 - smoothstep(0.985, 0.99, t));
	ALBEDO = mix(vec3(0.62, 0.64, 0.67), vec3(0.11, 0.11, 0.12), fita);
	METALLIC = mix(0.95, 0.0, fita);
	ROUGHNESS = mix(0.24, 0.62, fita);
	SPECULAR = 0.6;
}
