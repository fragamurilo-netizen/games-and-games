shader_type spatial;
// Cachoeira do mapa de Costa Verde (WildBuilder): a lâmina que despenca de cada degrau e a
// espuma no pé da queda. UV.y = metros descendo a queda; UV2.x = altura da queda; UV2.y = 1 na
// espuma. Listras brancas correm para baixo, mais rápidas e mais brancas embaixo; a espuma
// ferve em manchas que giram devagar. Água em volta e fundo ficam por conta do water_world.
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 water_col : source_color = vec4(0.62, 0.74, 0.74, 1.0);
uniform vec4 foam_col : source_color = vec4(0.94, 0.96, 0.95, 1.0);

varying vec3 wpos;

float h2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), u.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	bool foam = UV2.y > 0.5;
	vec3 col;
	float a;
	if (foam) {
		vec2 q = UV * 1.6;
		float n = vn(q + vec2(TIME * 0.4, -TIME * 0.7)) * 0.55 + vn(q * 2.7 - vec2(TIME * 0.9, TIME * 0.3)) * 0.45;
		col = mix(water_col.rgb, foam_col.rgb, smoothstep(0.35, 0.7, n));
		a = clamp(smoothstep(0.25, 0.65, n) * 0.85 * (1.0 - smoothstep(1.6, 3.6, UV.y)), 0.0, 0.9) * COLOR.a;
	} else {
		float drop = max(UV2.x, 1.0);
		float t = clamp(UV.y / drop, 0.0, 1.0);
		float speed = 2.5 + 7.0 * t;
		float streak = vn(vec2(UV.x * 4.0, UV.y * 0.7 - TIME * speed));
		float streak2 = vn(vec2(UV.x * 9.0 + 3.0, UV.y * 1.6 - TIME * speed * 1.3));
		float white = smoothstep(0.35, 0.8, streak * 0.6 + streak2 * 0.4 + t * 0.35);
		col = mix(water_col.rgb, foam_col.rgb, white);
		a = mix(0.72, 0.96, white);
	}
	ALBEDO = col;
	ALPHA = a;
	ROUGHNESS = 0.2;
	SPECULAR = 0.6;
}
