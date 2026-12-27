shader_type spatial;
// Casca de árvore: foto CC0 enrolada no tronco e nos galhos, com musgo do lado da sombra e raiz mais escura.
// Coqueiro (`aneis`): a mesma foto clareada, com as cicatrizes das folhas em anéis.
#include "vento.gdshaderinc"
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foto_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float aneis = 0.0;
uniform float claro = 1.0;
varying vec3 lp;
varying vec3 ln;
varying float tom;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	tom = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5);
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL) + vec3(0.0001, 0.0, 0.0));
	BINORMAL = normalize(cross(NORMAL, TANGENT));
	VERTEX.xz += balanco(VERTEX, MODEL_MATRIX[3].xyz);
}
void fragment() {
	// duas faces do tronco, sem emenda: a foto entra por x e por z conforme a normal
	vec3 n = normalize(ln * vec3(1.0, 0.0, 1.0) + vec3(0.0001));
	vec2 a = vec2(lp.x + tom, lp.y * 0.8) * 0.9;
	vec2 b = vec2(lp.z + tom * 3.0, lp.y * 0.8) * 0.9;
	float k = smoothstep(0.35, 0.65, abs(n.x));
	vec3 c = mix(texture(foto, a).rgb, texture(foto, b).rgb, k);
	c *= mix(0.75, 1.15, tom) * mix(0.55, 1.0, smoothstep(0.0, 0.7, lp.y));
	if (aneis > 0.0) {
		float g = dot(c, vec3(0.3, 0.6, 0.1));
		c = mix(c, vec3(g) * vec3(1.55, 1.40, 1.20), 0.80);
		float u = lp.y / 0.135 + 0.35 * sin(lp.y * 2.3 + tom * 6.0) + 0.10 * sin(atan(lp.z, lp.x) * 3.0);
		float f = fract(u);
		float som = smoothstep(0.62, 0.95, f) * (1.0 - smoothstep(0.95, 1.0, f));
		float px = fwidth(u);
		c *= 1.0 - aneis * 0.46 * som * (1.0 - smoothstep(0.35, 1.0, px));
		c *= 1.0 + 0.12 * (f - 0.5) * (1.0 - smoothstep(0.35, 1.0, px));
	}
	ALBEDO = min(c * claro, vec3(0.62));
	NORMAL_MAP = mix(texture(foto_n, a).rgb, texture(foto_n, b).rgb, k);
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
