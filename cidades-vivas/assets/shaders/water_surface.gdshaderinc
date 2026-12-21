// Os dois mares compartilham os rastros que atravessam a janela de Porto Aurora.
uniform vec4 wakes[32];       // x, z, idade em segundos, força
uniform vec2 wake_axis[32];   // sentido no instante da passagem; zero para um impacto circular
uniform vec4 wake_bounds = vec4(0.0);

// A ressaca levanta areia só onde alcança o fundo. A terra trazida da
// margem continua na água enquanto o chão escoa, mesmo que a chuva pare.
float cv_sediment(float depth, float storm, float inland, float flow_speed, float bank, float swirl) {
	float shoal = 1.0 - smoothstep(0.15, 4.5, depth);
	float wash = storm * (0.07 + 0.39 * shoal);
	float runoff = cv_weather.y * mix(0.10 * shoal, 0.16 + 0.30 * min(flow_speed, 1.0) + 0.26 * bank, inland);
	return clamp((wash + runoff) * (0.70 + 0.55 * swirl), 0.0, 0.92);
}

// As faixas se abrem a partir da posição de cada trecho da trajetória.
// Uma curva ou marcha a ré não gira a espuma que já ficou para trás.
float cv_wake_foam(vec2 p) {
	if (wake_count == 0) return 0.0;
	if (wake_bounds.z > wake_bounds.x && (any(lessThan(p, wake_bounds.xy)) || any(greaterThan(p, wake_bounds.zw)))) return 0.0;
	float rings = 0.0;
	float trail = 0.0;
	for (int i = 0; i < wake_count; i++) {
		vec4 wk = wakes[i];
		float age = wk.z;
		if (age >= 9.0 || wk.w <= 0.0) continue;
		vec2 off = p - wk.xy;
		float d2 = dot(off, off);
		float radius = 4.0 + 4.0 * age;
		if (d2 > radius * radius) continue;
		vec2 axis = wake_axis[i];
		if (dot(axis, axis) > 0.5) {
			float along = dot(off, axis);
			float span = 1.0 - smoothstep(0.72, 2.35, abs(along));
			if (span <= 0.0) continue;
			float across = abs(dot(off, vec2(-axis.y, axis.x)));
			float spread = 0.85 + age * (0.65 + 1.65 * wk.w) - along * 0.25;
			float wing = 1.0 - smoothstep(0.08, 0.55 + 0.18 * age, abs(across - spread));
			float prop = 1.0 - smoothstep(0.0, 1.2 + age * 0.4, across);
			float fade = (1.0 - age / 9.0) * (1.0 - age / 9.0);
			trail = max(trail, span * fade * wk.w * (wing + prop * fade * 1.4));
		} else {
			float diff = (sqrt(d2) - (0.7 + age * 1.3)) / (0.5 + age * 0.25);
			float core = exp(-d2 / (1.2 + age)) * 0.8;
			rings += (exp(-diff * diff) + core) * wk.w * exp(-age * 0.45);
		}
	}
	return rings + trail;
}

// A mesma areia e perda de luz na baía e em mar aberto. No rio o tom
// se aproxima do barro carregado pela enxurrada, sem clarear o fundo.
vec3 cv_storm_color(vec3 body, float mud, float storm, float depth_mix, float inland) {
	vec3 silt = mix(vec3(0.245, 0.278, 0.174), vec3(0.225, 0.142, 0.078), inland);
	body = mix(body, silt * (1.0 - depth_mix * 0.63), mud * 0.74);
	return mix(body, body * vec3(0.69, 0.78, 0.85) + vec3(0.022, 0.028, 0.034), storm);
}

// Faixa estreita de contato com pedras, pernas e cascos. A largura
// irregular cresce com as rajadas, mas não cobre a lâmina inteira.
float cv_contact(float depth, float turbulence, float bubbles) {
	float rim = (0.075 + 0.15 * turbulence) * (0.55 + 0.95 * bubbles);
	return (1.0 - smoothstep(0.0, rim, depth)) * (0.46 + 0.36 * turbulence);
}
