shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled;
// Vidro e acrílico das peças do Build (superfície à parte). COLOR.rgb tom, UV.y classe (13 vidro, 14 acrílico),
// UV2.x borda lapidada (mais opaca e esverdeada), UV.x emissão.
void fragment() {
	// (com cull_disabled o motor já vira a normal das faces de trás)
	bool acr = UV.y > 13.5;
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float edge = UV2.x;
	float a = acr ? 0.20 : 0.055;
	a = mix(a, acr ? 0.7 : 0.5, f);
	a = mix(a, 0.85, edge);
	// o vidro quase não tem cor própria (só reflexo); a borda lapidada é que mostra o verde da massa
	ALBEDO = mix(c * (acr ? 0.35 : 0.10), c * vec3(0.55, 0.85, 0.72), edge * (acr ? 0.3 : 0.8));
	ROUGHNESS = clamp(0.22 + (acr ? 0.05 : 0.0), 0.03, 1.0);   // liso demais espelha os refletores do teto como uma grade
	SPECULAR = 0.5;
	METALLIC = 0.0;
	EMISSION = c * UV.x;
	ALPHA = clamp(a, 0.0, 1.0);
}
