shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Uma textura com mipmaps por aplicativo. O mesmo material atende a todas as mesas.
uniform sampler2D desktop : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int style = 0;
global uniform vec3 cv_focus;
global uniform float cv_cut_building;
global uniform float cv_cut_height;
instance uniform float building_id = -1.0;
instance uniform float base_y = 0.0;
varying vec2 main_fwd;
uniform int focus_status = 0;
uniform vec3 focus_origin;
uniform vec3 focus_right = vec3(1.0, 0.0, 0.0);
uniform vec3 focus_up = vec3(0.0, 1.0, 0.0);
uniform vec3 focus_normal = vec3(0.0, 0.0, 1.0);
uniform vec2 focus_size = vec2(0.0);
varying vec3 world_position;

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xz;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


float panel(vec2 p, vec2 lo, vec2 hi) {
	vec2 aa = max(fwidth(p), vec2(0.0001));
	vec2 a = smoothstep(lo - aa, lo + aa, p);
	vec2 b = vec2(1.0) - smoothstep(hi - aa, hi + aa, p);
	return a.x * a.y * b.x * b.y;
}

void fragment() {
	// Apenas a TV de parede recebe um building_id. Monitores continuam inteiros.
	if (building_id >= 0.0 && abs(building_id - cv_cut_building) < 0.5 &&
		world_position.y > base_y + cv_cut_height &&
		dot(world_position.xz - cv_focus.xz, normalize(main_fwd)) < 0.6) {
		discard;
	}
	vec2 p = UV;
	vec3 col = texture(desktop, p).rgb;
	// Coordenadas da arte original. Caret nas áreas editáveis e pulsos de estado
	// nas filas e nos gráficos. Os mipmaps da tela continuam estáticos.
	vec2 px = p * vec2(896.0, 504.0);
	float phase = TIME * 4.5 + dot(world_position.xz, vec2(1.8, 2.2));
	float pulse = smoothstep(-0.45, 0.45, sin(phase));
	if (style < 2) {
		vec2 origin = style == 0 ? vec2(329.0, 116.0) : vec2(492.0, 431.0);
		float height = style == 0 ? 80.0 : 16.0;
		col *= 1.0 - panel(px, origin, origin + vec2(2.4, height)) * pulse;
	} else {
		vec2 origin = style == 2 ? vec2(725.0, 70.0) : vec2(605.0, 253.0);
		float radius = 7.0 + pulse * 5.0;
		float ring = 1.0 - smoothstep(0.8, 2.5, abs(distance(px, origin) - radius));
		col = mix(col, vec3(0.02, 0.6, 0.47), ring * (1.0 - pulse * 0.7));
	}
	vec3 delta = world_position - focus_origin;
	bool selected = focus_status != 0 && abs(dot(delta, focus_normal)) < 0.008 &&
		abs(dot(delta, focus_right)) <= focus_size.x + 0.001 &&
		abs(dot(delta, focus_up)) <= focus_size.y + 0.001;
	if (selected && focus_status == 1) { // estação desocupada
		col = vec3(0.012, 0.02, 0.026);
		col += panel(p, vec2(0.465, 0.52), vec2(0.535, 0.53)) * vec3(0.09, 0.16, 0.19);
	} else if (selected && focus_status == 2) { // quadro de acesso bloqueado, nada privado
		vec2 local = (p - vec2(0.5, 0.44)) * vec2(1.78, 1.0);
		float ring = 1.0 - smoothstep(0.011, 0.019, abs(length(local) - 0.066));
		float body = panel(p, vec2(0.44, 0.44), vec2(0.56, 0.61));
		float key = panel(p, vec2(0.493, 0.495), vec2(0.507, 0.55));
		col = vec3(0.02, 0.035, 0.055) + vec3(0.24, 0.34, 0.39) * (max(ring, body) - key);
	} else if (selected && focus_status == 3) {
		col += panel(p, vec2(0.804, 0.038), vec2(0.88, 0.06)) * vec3(0.04, 0.6, 0.48) * (0.65 + 0.35 * sin(TIME * 3.0));
	}
	ALBEDO = col * 0.1;
	EMISSION = col * 0.75;
	ROUGHNESS = 0.3;
	SPECULAR = 0.22;
}
