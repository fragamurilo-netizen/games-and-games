shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx, depth_draw_never;
// Vidro de janela: de dia espelha o céu e deixa ver a sala; à noite a luz de dentro aparece em algumas.
uniform float noite = 0.0;
void fragment() {
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.05, 0.075, 0.085); METALLIC = 0.0; ROUGHNESS = 0.04; SPECULAR = 0.9;
	EMISSION = vec3(1.0, 0.62, 0.28) * noite * step(0.35, COLOR.r) * (0.35 + 0.5 * COLOR.g);
	ALPHA = clamp(mix(0.42, 0.95, f) + noite * 0.25, 0.0, 1.0);
}
