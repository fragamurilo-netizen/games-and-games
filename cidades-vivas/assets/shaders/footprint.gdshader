shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Impressão na areia com salto, arco, ponta e sulcos. Cada marca é local ao
// triângulo de chão que recebeu o passo. A mesma malha atende aos dois pés.
varying vec3 step_data;
void vertex() {
	step_data = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= step_data.y;
	float toe = length((p - vec2(-0.05, -0.37)) / vec2(0.70, 0.49));
	float heel = length((p - vec2(0.04, 0.52)) / vec2(0.56, 0.32));
	float arch = length((p - vec2(0.24, 0.10)) / vec2(0.36, 0.43));
	float d = min(toe, min(heel, arch));
	float aa = clamp(fwidth(d), 0.04, 0.5);
	float mask = 1.0 - smoothstep(0.92 - aa, 1.08 + aa, d);
	float rim = smoothstep(0.65, 1.03, d);
	float treads = smoothstep(0.6, 0.8, sin(34.0 * p.y + 6.0 * abs(p.x)));
	ALBEDO = mix(vec3(0.16, 0.096, 0.043), vec3(0.91, 0.77, 0.57), rim);
	ROUGHNESS = mix(0.88, 0.54, step_data.z);
	ALPHA = mask * step_data.x * (0.62 - 0.16 * treads - 0.14 * rim);
}
