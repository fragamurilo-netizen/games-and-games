// Fotogrametria em escala física. ARM traz oclusão e rugosidade nos canais R e G.
// A faixa superior, mais solta, muda gradualmente para areia compactada pela água.
uniform sampler2D sand_loose : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_shore : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_loose_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_shore_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_loose_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_shore_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_loose_h : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_shore_h : filter_linear_mipmap, repeat_enable;

void cv_sand(vec2 pos, float footprint, float moisture, float weight, float wave,
		mat3 world_to_view, inout vec3 n, inout vec3 color, inout float rough, inout float ao) {
	if (weight < 0.002) return;
	// O deslocamento longo quebra a repetição do mesmo punhado de conchas.
	vec2 along = vec2(dot(pos, vec2(0.62, 0.785)), dot(pos, vec2(-0.785, 0.62)));
	vec2 uv = along + sin(along.yx * vec2(0.53, 0.42) + 0.5 * sin(pos * 0.83)) * 0.63;
	float far_mix = smoothstep(0.018, 0.095, footprint);
	float lod = max(log2(max(1.0, footprint * 1024.0)), 0.0) + 2.6 * far_mix;
	float damp = smoothstep(0.04, 0.96, moisture);
	vec3 albedo = vec3(0.0);
	vec2 gradient = vec2(0.0);
	vec2 ar = vec2(0.0);
	float micro = 0.0;
	// Em areia totalmente seca ou encharcada, lê só uma das duas superfícies.
	if (damp < 1.0) {
		vec2 st = uv * 0.5;
		float f = 1.0 - damp;
		albedo += textureLod(sand_loose, st, lod).rgb * vec3(4.12, 4.12, 4.02) * f;
		gradient += (textureLod(sand_loose_n, st, lod).rg * 2.0 - 1.0) * f;
		ar += textureLod(sand_loose_arm, st, lod).rg * f;
		micro += (textureLod(sand_loose_h, st, lod).r - 0.56) * f;
	}
	if (damp > 0.0) {
		vec2 st = uv / 1.87;
		albedo += textureLod(sand_shore, st, lod).rgb * vec3(3.02, 2.9, 2.73) * damp;
		gradient += (textureLod(sand_shore_n, st, lod).rg * 2.0 - 1.0) * damp;
		ar += textureLod(sand_shore_arm, st, lod).rg * damp;
		micro += (textureLod(sand_shore_h, st, lod).r - 0.50) * damp;
	}
	vec3 grain = world_to_view * vec3(0.62 * gradient.x + 0.785 * gradient.y, 0.0,
			0.785 * gradient.x - 0.62 * gradient.y);
	n = normalize(n + (grain - n * dot(grain, n)) * weight * (1.0 - damp * 0.28));
	float crest = 0.77 + 0.34 * wave + micro * 0.44;
	color = mix(color, albedo * crest, (0.78 - 0.28 * far_mix) * weight);
	rough = mix(rough, clamp(ar.g - damp * 0.51, 0.17, 0.97), weight * 0.67);
	ao *= mix(1.0, ar.r, weight * 0.66);
}
