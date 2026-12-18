shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Interfaces cenográficas autorais. Sem texto falso legível, vídeo ou Viewport por mesa.
// UV e materiais compartilhados mantêm o custo independente do número de linhas/botões.
uniform int style = 0;

float panel(vec2 p, vec2 lo, vec2 hi) {
	vec2 aa = max(fwidth(p), vec2(0.0001));
	vec2 a = smoothstep(lo - aa, lo + aa, p);
	vec2 b = vec2(1.0) - smoothstep(hi - aa, hi + aa, p);
	return a.x * a.y * b.x * b.y;
}

void fragment() {
	vec2 p = UV;
	vec3 col = vec3(0.022, 0.033, 0.052);
	vec3 accent = style == 0 ? vec3(0.08, 0.38, 0.52) : (style == 1 ? vec3(0.16, 0.38, 0.28) : vec3(0.32, 0.22, 0.42));
	col = mix(col, accent * 0.6, panel(p, vec2(0.025, 0.035), vec2(0.975, 0.12)));
	col = mix(col, vec3(0.045, 0.065, 0.09), panel(p, vec2(0.025, 0.15), vec2(0.22, 0.91)));
	for (int i = 0; i < 5; i++) {
		float y = 0.2 + float(i) * 0.12;
		col = mix(col, vec3(0.2, 0.25, 0.3), panel(p, vec2(0.055, y), vec2(0.17, y + 0.017)));
	}
	if (style == 0) { // painel de projetos em três colunas
		for (int c = 0; c < 3; c++) {
			float x = 0.26 + float(c) * 0.235;
			for (int r = 0; r < 3; r++) {
				float y = 0.19 + float(r) * 0.23;
				col = mix(col, accent * (0.4 + float(c) * 0.13), panel(p, vec2(x, y), vec2(x + 0.2, y + 0.18)));
				col = mix(col, vec3(0.42, 0.48, 0.52), panel(p, vec2(x + 0.02, y + 0.03), vec2(x + 0.15, y + 0.045)));
			}
		}
	} else if (style == 1) { // documento com linhas de texto e margem
		col = mix(col, vec3(0.6, 0.63, 0.6), panel(p, vec2(0.35, 0.17), vec2(0.85, 0.9)));
		for (int r = 0; r < 9; r++) {
			float y = 0.24 + float(r) * 0.065;
			float end = r == 8 ? 0.62 : 0.79;
			col = mix(col, vec3(0.19, 0.22, 0.21), panel(p, vec2(0.41, y), vec2(end, y + 0.012)));
		}
	} else { // lista de atendimento com estados e avatar
		for (int r = 0; r < 5; r++) {
			float y = 0.19 + float(r) * 0.14;
			col = mix(col, accent * 0.3, panel(p, vec2(0.26, y), vec2(0.94, y + 0.11)));
			col = mix(col, accent, panel(p, vec2(0.285, y + 0.025), vec2(0.33, y + 0.075)));
			col = mix(col, vec3(0.28, 0.34, 0.4), panel(p, vec2(0.37, y + 0.035), vec2(0.74, y + 0.05)));
			col = mix(col, vec3(0.14, 0.34, 0.24), panel(p, vec2(0.8, y + 0.025), vec2(0.91, y + 0.075)));
		}
	}
	ALBEDO = col * 0.1;
	EMISSION = col * 0.75;
	ROUGHNESS = 0.3;
	SPECULAR = 0.22;
}
