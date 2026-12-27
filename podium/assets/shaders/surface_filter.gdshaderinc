// Todas as grandezas na mesma unidade. Integra um filtro parabólico entre
// as duas bordas. O peso soma um, inclusive quando o traço fica menor que
// um pixel, e a derivada contínua evita degraus durante o deslocamento.
float stroke_coverage(float distance_to_axis, float width, float footprint) {
	float radius = max(0.81 * footprint, 0.00001);
	float left = smoothstep(-radius, radius, distance_to_axis + 0.5 * width);
	float right = smoothstep(-radius, radius, distance_to_axis - 0.5 * width);
	return left - right;
}

// Para juntas e emendas, usa a derivada da coordenada contínua, antes
// de fract ou do deslocamento aleatório de cada peça. Em plano distante
// as repetições convergem para a fração da superfície coberta pela junta.
float seam_coverage(float x, float period, float width, float footprint) {
	float d = (fract(x / period + 0.5) - 0.5) * period;
	float line = stroke_coverage(d, width, footprint);
	return mix(line, width / period, smoothstep(0.42, 0.96, footprint / period));
}

// A frequência é dada em células por metro. Retira primeiro a variação
// dentro da célula, sem mudar a cor média ou apagar a textura mais larga.
float resolved_detail(float footprint, float frequency) {
	return 1.0 - smoothstep(0.35, 1.25, footprint * frequency);
}
