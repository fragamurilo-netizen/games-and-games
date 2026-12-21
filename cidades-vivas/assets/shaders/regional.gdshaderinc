// Dados lineares em duas camadas do mesmo atlas de Costa Verde. O centro de
// cada texel coincide com a amostra correspondente de relevo.dat.
uniform sampler2D region_atlas : hint_default_black, filter_linear, repeat_disable;
uniform vec4 region_grid = vec4(0.0);

vec4 cv_region(vec2 p, float layer) {
	if (region_grid.z == 0.0) return vec4(0.0);
	vec2 q = clamp((p + region_grid.xy) * region_grid.zw, vec2(0.0005), vec2(0.9995));
	return textureLod(region_atlas, vec2(q.x, (q.y + layer) * 0.5), 0.0);
}

// Na borda entre dois tipos de passeio, a tinta desaparece dos dois lados
// antes de o filtro linear alcançar o índice vizinho.
vec3 cv_enamel(vec4 district, out float amount) {
	amount = max(district.r, max(district.g, district.b));
	vec3 tone = district.rgb / max(amount, 0.01);
	return tone * tone * 0.24 + vec3(0.022);
}

// Asfalto, terra, laje e pedra retêm resíduos distintos. A chuva lava o pó
// e deixa mais escura a área já úmida. O grão e a cor de base continuam visíveis.
void cv_weathering(vec4 air, float strength, float wetness, inout vec3 col, inout float roughness) {
	vec4 deposit = air * strength;
	float powder = deposit.r * (1.0 - 0.74 * wetness);
	float salt = deposit.b * (1.0 - 0.66 * wetness);
	col *= vec3(1.0) + vec3(0.18, -0.13, -0.28) * powder
			- vec3(0.21, 0.12, 0.19) * deposit.g - vec3(0.19, 0.18, 0.14) * deposit.a;
	col += vec3(0.048, 0.018, 0.005) * powder + vec3(0.023, 0.029, 0.032) * salt;
	roughness = clamp(roughness + 0.09 * powder - 0.11 * deposit.g + 0.04 * salt, 0.06, 1.0);
}

// A umidade sobe da base de forma irregular. Uma auréola de sal se concentra
// no limite de evaporação e o musgo se instala na parte mais baixa do muro.
void cv_wall_weather(vec2 p, float above, float stain, float grain, float wetness,
		inout vec3 col, inout float roughness, inout float occlusion) {
	vec4 air = cv_region(p, 0.0);
	float level = above - (0.13 + stain * 0.62 + grain * 0.15) * (0.52 + air.g);
	float foot = 1.0 - smoothstep(-0.38, 0.2, level);
	float moss = foot * air.g * smoothstep(0.38, 0.84, stain * 0.6 + grain * 0.4);
	float salt = air.b * (1.0 - smoothstep(0.0, 0.16, abs(level))) * smoothstep(0.25, 0.7, grain);
	cv_weathering(air, 0.16 + 0.86 * foot + 0.23 * stain, wetness, col, roughness);
	col = mix(col, col * vec3(0.39, 0.57, 0.31) + vec3(0.016, 0.021, 0.009), moss);
	col = mix(col, vec3(0.61, 0.59, 0.55), salt * 0.33);
	occlusion *= 1.0 - 0.13 * foot;
}
