shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;
// Vidro e acrílico das peças do Build (superfície à parte). COLOR.rgb tom, UV.y classe (13 vidro, 14 acrílico),
// UV2.x borda lapidada (mais opaca e esverdeada), UV.x emissão.
varying vec3 mp;
void vertex() { mp = VERTEX; }
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	bool acr = UV.y > 13.5;
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float edge = UV2.x;
	// marcas de mão e pó: manchas largas quase invisíveis de frente
	float smear = n3(mp * 3.1) * n3(mp * 9.0 + 4.0);
	float a = acr ? 0.26 : 0.10;
	a += 0.10 * smear;
	a = mix(a, 0.80, f);
	a = mix(a, 0.85, edge);
	ALBEDO = mix(c * 0.55, c * vec3(0.55, 0.85, 0.72), edge * (acr ? 0.3 : 0.8));
	ROUGHNESS = clamp(0.04 + 0.25 * smear + (acr ? 0.05 : 0.0), 0.03, 1.0);
	SPECULAR = 0.85;
	METALLIC = 0.0;
	EMISSION = c * UV.x;
	ALPHA = clamp(a, 0.0, 1.0);
}
