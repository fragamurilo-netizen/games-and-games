shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
// Folhagem em cartões: luz atravessa, vento balança pela altura, cor varia por planta.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float com_n = 0.0;
uniform vec3 tinta = vec3(1.0);
uniform float vento = 0.5;
uniform float corte = 0.42;
uniform float lado_px = 1024.0;
uniform float brilho = 0.0;
varying float var;
varying float sombra;
varying float flor;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	var = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float a = COLOR.r;      // quanto balança
	sombra = COLOR.g;       // luz que chega (dentro da copa é mais escuro)
	flor = COLOR.b;         // 1 = não tinge (flor)
	float f = TIME * (1.1 + var * 0.5) + o.x * 0.15 + o.z * 0.1;
	vec3 w = vec3(sin(f) + 0.5 * sin(f * 2.3 + VERTEX.y), 0.25 * sin(f * 1.7 + VERTEX.x * 2.0), cos(f * 0.8) * 0.6 + 0.4 * sin(f * 3.1 + VERTEX.z * 2.0));
	// a ponta do galho treme mais que a base
	w += vec3(sin(f * 5.3 + VERTEX.x * 7.0), sin(f * 6.1 + VERTEX.z * 6.0), sin(f * 4.7 + VERTEX.y * 5.0)) * 0.22;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * w) * a * vento * 0.16;
	if (dot(NORMAL, NORMAL) < 0.1) NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 c = texture(tex, UV);
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(UV), dFdx(UV)), dot(dFdy(UV), dFdy(UV))) * lado_px * lado_px));
	ALPHA = clamp((c.a * (1.0 + mip * 0.24) - corte) / max(fwidth(c.a), 0.0001) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 k = c.rgb * mix(tinta * mix(vec3(0.80, 0.88, 0.8), vec3(1.25, 1.10, 0.92), var), vec3(1.0), flor);
	ALBEDO = k * mix(0.30, 1.0, sombra);
	ROUGHNESS = 0.50; SPECULAR = 0.35 * sombra;
	BACKLIGHT = k * vec3(0.95, 1.0, 0.40) * 0.85 * sombra;
	if (!FRONT_FACING) NORMAL = -NORMAL;     // a normal é a da copa, vale para os dois lados do cartão
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.12));
	if (com_n > 0.5) { NORMAL_MAP = texture(tex_n, UV).xyz; NORMAL_MAP_DEPTH = 0.9; }
	AO = mix(0.45, 1.0, sombra); AO_LIGHT_AFFECT = 0.25;
}
