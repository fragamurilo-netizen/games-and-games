shader_type spatial;
// Casca de árvore: foto CC0 enrolada no tronco e nos galhos, com musgo do lado da sombra e raiz mais escura.
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foto_n : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 lp;
varying float tom;
void vertex() {
	lp = VERTEX;
	tom = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5);
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL) + vec3(0.0001, 0.0, 0.0));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}
void fragment() {
	// duas faces do tronco, sem emenda: a foto entra por x e por z conforme a normal
	vec3 n = normalize(lp * vec3(1.0, 0.0, 1.0) + vec3(0.0001));
	vec2 a = vec2(lp.x + tom, lp.y * 0.8) * 0.9;
	vec2 b = vec2(lp.z + tom * 3.0, lp.y * 0.8) * 0.9;
	float k = smoothstep(0.35, 0.65, abs(n.x));
	vec3 c = mix(texture(foto, a).rgb, texture(foto, b).rgb, k);
	ALBEDO = c * mix(0.75, 1.15, tom) * mix(0.55, 1.0, smoothstep(0.0, 0.7, lp.y));
	NORMAL_MAP = mix(texture(foto_n, a).rgb, texture(foto_n, b).rgb, k);
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
