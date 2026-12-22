shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Para-brisa e janelas usam a mesma cor de fábrica. A reflexão cresce em
// ângulo rasante, mas preserva a leitura do motorista de frente.
global uniform float cv_night;
global uniform float cv_wet;
uniform vec4 tint : source_color = vec4(0.16, 0.2, 0.24, 0.48);

void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float edge = pow(1.0 - facing, 3.0);
	float reflection_y = (mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL)).y;
	float sky = smoothstep(-0.08, 0.18, reflection_y);
	vec3 sky_color = mix(vec3(0.17, 0.21, 0.24), vec3(0.045, 0.085, 0.14), clamp(reflection_y, 0.0, 1.0));
	float wet = clamp(cv_wet, 0.0, 1.0);
	ALBEDO = tint.rgb * mix(0.65, 1.0, sky);
	// Reforço tênue da linha do horizonte quando o ambiente não tem sonda local.
	EMISSION = sky_color * sky * (1.0 - cv_night) * (0.23 + 0.39 * edge);
	ROUGHNESS = mix(0.085, 0.035, wet);
	METALLIC = 0.1;
	SPECULAR = 0.75;
	ALPHA = mix(tint.a, 0.92, edge);
	// De dentro para fora o vidro é quase limpo: quem dirige precisa enxergar a rua.
	if (!FRONT_FACING) {
		ALPHA = 0.10 + 0.22 * edge;
		EMISSION *= 0.35;
	}
}
