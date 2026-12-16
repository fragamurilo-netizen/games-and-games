shader_type spatial;
// Chama de fogueira (acampamento): línguas de fogo que sobem e tremem, sem luz própria (a luz
// vem da OmniLight da fogueira). UV.y = 0 na base, 1 na ponta.
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

varying float vy;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), u.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	vy = UV.y;
	float sway = (vn(vec2(TIME * 3.0, VERTEX.y * 2.0 + NODE_POSITION_WORLD.x)) - 0.5) * 0.18 * UV.y;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	float n = vn(vec2(UV.x * 6.0, UV.y * 3.0 - TIME * 4.0));
	float shape = (1.0 - UV.y) * (0.6 + 0.6 * n);
	vec3 c = mix(vec3(1.0, 0.85, 0.35), vec3(0.95, 0.28, 0.05), UV.y);
	ALBEDO = c * 2.2;
	ALPHA = clamp(shape - 0.15, 0.0, 1.0);
}
