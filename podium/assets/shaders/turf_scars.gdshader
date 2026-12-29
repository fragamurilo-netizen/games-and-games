shader_type spatial;
render_mode depth_draw_never, shadows_disabled, cull_disabled;
varying vec2 mark;

void vertex() {
	mark = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	float seed = mark.y * 31.0;
	float width = max(fwidth(p.x), 0.02);
	float edge = p.x + 0.09 * sin(p.y * 4.0 + seed);
	float groove = (0.06 * sin(edge * 23.0 + seed) + 0.05 * cos(p.y * 15.0)) * (1.0 - smoothstep(0.05, 0.23, width));
	float mask = 1.0 - smoothstep(0.15, 1.0, edge * edge + p.y * p.y + groove);
	float dirt = smoothstep(0.16, 0.8, mask + groove);
	ALBEDO = mix(vec3(0.065, 0.105, 0.025), vec3(0.114, 0.067, 0.027), dirt);
	ROUGHNESS = 0.87;
	ALPHA = mark.x * mask * (1.0 - smoothstep(1.2, 2.0, width));
}
