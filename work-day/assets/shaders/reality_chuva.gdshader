shader_type spatial;
// Risco de chuva: cartão fino que encara a câmera só no eixo vertical, claro no meio e transparente nas pontas.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float claro = 1.0;
varying float sorte;
varying float longe;
void vertex() {
	sorte = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	vec3 to = normalize(vec3(INV_VIEW_MATRIX[3].x, 0.0, INV_VIEW_MATRIX[3].z) - vec3(MODEL_MATRIX[3].x, 0.0, MODEL_MATRIX[3].z) + vec3(1e-4));
	vec3 side = vec3(to.z, 0.0, -to.x);
	vec3 up = normalize(vec3(0.10, 1.0, 0.05));
	// colado na lente o pingo é um risco fino e quase transparente, nunca uma tira branca
	float dist = distance(INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
	longe = smoothstep(0.7, 3.4, dist);
	vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x * min(1.0, dist / 4.0) * (0.7 + 0.6 * sorte) + up * VERTEX.y * (0.6 + 0.9 * sorte);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}
void fragment() {
	float a = (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
	ALBEDO = vec3(0.78, 0.85, 0.93) * claro;
	ALPHA = a * (0.26 + 0.30 * sorte) * mix(0.10, 1.0, longe);
}
