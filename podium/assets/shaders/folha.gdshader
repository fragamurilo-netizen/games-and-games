shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, alpha_to_coverage;
// Folhagem em cartões: recorte pela textura, sombra macia da copa, luz que atravessa e vento.
#include "vento.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lado = 1024.0;     // pixels da textura: o recorte não rareia nos níveis de longe
uniform float viva = 1.0;        // 0 deixa a folhagem seca
uniform float escuro = 1.0;      // a palma de verdade reflete pouco: sem isto o coqueiro parecia de plástico
varying float tom;
varying float haste;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a * vento;
	float a = sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.27) * 0.6 + sin(TIME * 3.1 + w.x * 1.7 + w.y * 1.3) * 0.25;
	float b = sin(TIME * 4.7 + w.x * 3.1 + w.z * 2.3) * 0.5 + sin(TIME * 7.9 + w.y * 4.1 + w.x * 2.0) * 0.25;
	vec2 geral = balanco(VERTEX, o);
	VERTEX.xz += geral + vec2(a, a * 0.6) * 0.09 * k;
	VERTEX.y += a * 0.03 * k;
	VERTEX += NORMAL * b * 0.018 * k;
	tom = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5);
	haste = UV2.y;
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec2 dx = dFdx(UV) * lado;
	vec2 dy = dFdy(UV) * lado;
	float nivel = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(t.a * (1.0 + nivel * 0.30), 0.0, 1.0);
	// a borda da folha vira cobertura de amostras do MSAA: a copa não serrilha nem cintila
	ALPHA_SCISSOR_THRESHOLD = 0.16;
	ALPHA_ANTIALIASING_EDGE = 0.40;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * t.rgb * 2.9;
	c *= mix(vec3(0.80, 0.92, 0.82), vec3(1.18, 1.06, 0.88), tom);
	float g = dot(c, vec3(0.25, 0.65, 0.10));
	c = mix(vec3(g), c, 0.88);
	c = mix(g * vec3(1.45, 1.02, 0.52), c, viva);
	c = mix(vec3(dot(c, vec3(0.25, 0.65, 0.10))), c, mix(0.55, 1.0, escuro)) * escuro;
	float luz = UV2.x * UV2.x * 0.55 + UV2.x * 0.45;
	ALBEDO = c * mix(0.20, 1.0, luz);      // miolo da copa mais escuro
	AO = mix(0.35, 1.0, luz);
	AO_LIGHT_AFFECT = 0.55;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// a normal da copa manda: os dois lados do cartão recebem a mesma luz
	NORMAL = normalize(mix(NORMAL, normalize(NORMAL + VIEW * 0.25), 0.5));
	ROUGHNESS = 0.58;
	SPECULAR = 0.30;
	BACKLIGHT = c * vec3(0.78, 0.86, 0.34) * (0.35 + 0.65 * luz);
}
