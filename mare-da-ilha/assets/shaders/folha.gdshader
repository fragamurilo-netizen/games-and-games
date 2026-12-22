shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
// Folhagem em cartões: luz atravessa, vento balança pela altura, cor varia por planta.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tinta = vec3(1.0);
uniform float vento = 0.5;
uniform float corte = 0.42;
uniform float t_mar = 0.0;
varying float var;
varying float sombra;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	var = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float a = COLOR.r;      // quanto balança
	sombra = COLOR.g;       // luz que chega (dentro da copa é mais escuro)
	float f = TIME * (1.1 + var * 0.5) + o.x * 0.15 + o.z * 0.1;
	vec3 w = vec3(sin(f) + 0.5 * sin(f * 2.3 + VERTEX.y), 0.25 * sin(f * 1.7 + VERTEX.x * 2.0), cos(f * 0.8) * 0.6 + 0.4 * sin(f * 3.1 + VERTEX.z * 2.0));
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * w) * a * vento * 0.16;
	if (dot(NORMAL, NORMAL) < 0.1) NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 c = texture(tex, UV);
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(UV), dFdx(UV)), dot(dFdy(UV), dFdy(UV))) * 262144.0));
	ALPHA = clamp((c.a * (1.0 + mip * 0.22) - corte) / max(fwidth(c.a), 0.0001) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 k = c.rgb * tinta * mix(vec3(0.82, 0.88, 0.8), vec3(1.22, 1.08, 0.92), var);
	ALBEDO = k * mix(0.35, 1.0, sombra);
	ROUGHNESS = 0.62; SPECULAR = 0.25;
	BACKLIGHT = k * vec3(0.9, 1.0, 0.45) * 0.75 * sombra;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.25));
}
