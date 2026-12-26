shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Folhagem em cartões: recorte pela textura, sombra macia da copa, luz que atravessa e vento.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float vento = 1.0;
varying float tom;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a * vento;
	float a = sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.27) * 0.6 + sin(TIME * 3.1 + w.x * 1.7 + w.y * 1.3) * 0.25;
	VERTEX.xz += vec2(a, a * 0.6) * 0.09 * k;
	VERTEX.y += a * 0.03 * k;
	tom = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5);
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.34;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * t.rgb * 2.7;
	c *= mix(vec3(0.82, 0.92, 0.80), vec3(1.16, 1.06, 0.92), tom);
	c = mix(vec3(dot(c, vec3(0.25, 0.65, 0.10))), c, 0.86);
	ALBEDO = c * mix(0.30, 1.0, UV2.x);      // miolo da copa mais escuro
	ROUGHNESS = 0.72;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.55;
}
