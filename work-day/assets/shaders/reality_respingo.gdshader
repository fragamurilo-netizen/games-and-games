shader_type spatial;
// Pingo batendo no chão: anel que abre e some, deitado no piso.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float claro = 1.0;
varying float vida;
void vertex() {
	vida = INSTANCE_CUSTOM.y;
	VERTEX.xz *= 0.25 + 1.0 * vida;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float anel = smoothstep(0.62, 0.82, r) * (1.0 - smoothstep(0.86, 1.0, r));
	float gota = (1.0 - smoothstep(0.05, 0.22, r)) * (1.0 - vida);
	ALBEDO = vec3(0.86, 0.91, 0.97) * claro;
	ALPHA = (anel * 0.5 + gota) * (1.0 - vida) * 0.7;
}
