shader_type spatial;
render_mode cull_disabled, fog_disabled;
// Morros ao longe: mata, capim e pedra escolhidos pela inclinação e por ruído, com copas em relevo e bruma própria.
// A névoa da prova começa a 21 m e apagava a encosta inteira; aqui o ar azula com a distância e pesa mais no pé do morro.
uniform vec3 mata : source_color = vec3(0.2, 0.33, 0.16);
uniform vec3 capim : source_color = vec3(0.45, 0.5, 0.25);
uniform vec3 pedra : source_color = vec3(0.45, 0.42, 0.38);
uniform vec3 longe : source_color = vec3(0.62, 0.74, 0.88);
uniform float dist = 1600.0;
uniform float snow_line = 0.0;
uniform sampler2D rocha : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
float h(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) * 1.7); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.3); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return 0.5 * n(p) + 0.27 * n(p * 2.1 + 3.0) + 0.14 * n(p * 4.3 + 9.0) + 0.09 * n(p * 8.9 + 1.0); }
// Copas arredondadas: cada célula é uma árvore. xy = inclinação da copa, z = altura, w = sorteio da árvore.
vec4 copas(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec4 best = vec4(0.0, 0.0, -1.0, 0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			float s = h(i + c);
			vec2 o = c + 0.5 + 0.36 * vec2(s * 2.0 - 1.0, h(i + c + 17.0) * 2.0 - 1.0) - f;
			float alt = 0.55 + 0.45 * h(i + c + 41.0) - dot(o, o) * 0.95;
			if (alt > best.z) { best = vec4(-o, alt, s); }
		}
	}
	return best;
}
void fragment() {
	vec2 p = wp.xz + vec2(wp.y * 0.7, wp.y * 0.4);
	float d = length(wp - CAMERA_POSITION_WORLD);
	// tamanho do pixel na encosta: o detalhe some antes de cintilar
	vec2 px1 = dFdx(p);
	vec2 px2 = dFdy(p);
	float px = max(sqrt(abs(px1.x * px2.y - px1.y * px2.x)), 0.35 * min(length(px1), length(px2)));
	float cover = smoothstep(0.30, 0.44, fb(p * 0.0085) + (fb(p * 0.05 + 7.0) - 0.5) * 0.16);
	float perto = 1.0 - smoothstep(2.6, 8.0, px);
	float medio = 1.0 - smoothstep(9.0, 26.0, px);
	float fino = 1.0 - smoothstep(0.7, 2.4, px);
	// copa de 7 m, torta pelo ruído para não virar escama, e o monte de copas que se destaca do resto da mata
	vec2 torto = p + 5.0 * vec2(n(p * 0.09), n(p * 0.09 + 31.0));
	vec4 a1 = copas(torto * 0.145);
	// tufos de folhas dentro de cada copa
	vec4 a3 = copas(torto * 0.52 + a1.w * 7.0);
	a1.z = mix(a1.z, a1.z * 0.72 + 0.34 * a3.z, fino);
	float moita = n(p * 0.034 + 5.0) * 0.6 + n(p * 0.071 + 8.0) * 0.4;
	float copa = mix(0.62, clamp(a1.z, 0.0, 1.0), perto) * mix(0.9, 0.60 + 0.62 * moita, medio);
	float tom = fb(p * 0.016 + 4.0);
	vec3 m = mata * (0.35 + 1.15 * copa) * mix(vec3(0.74, 0.92, 0.86), vec3(1.28, 1.08, 0.78), smoothstep(0.3, 0.7, tom));
	m *= mix(1.0, 0.62 + 0.72 * a1.w, perto) * mix(1.0, smoothstep(-0.05, 0.55, a1.z) * 1.12, perto);
	m = mix(m, m * vec3(1.35, 1.05, 0.62), step(0.86, a1.w) * perto * 0.7);
	vec3 g = capim * (0.72 + 0.5 * fb(p * 0.07)) * mix(vec3(1.0), vec3(1.14, 1.0, 0.76), smoothstep(0.42, 0.62, fb(p * 0.021 + 11.0)));
	vec3 c = mix(g, m, cover);
	float rk = smoothstep(0.76, 0.56, wn.y + (fb(p * 0.03) - 0.5) * 0.42);
	// pedra de foto, em duas escalas, projetada de lado
	vec2 pu = abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy;
	float ro = texture(rocha, pu * 0.021).a * 0.6 + texture(rocha, pu * 0.0063 + 0.3).a * 0.7;
	c = mix(c, pedra * (0.25 + ro) * (0.7 + 0.6 * fb(vec2(p.x * 0.08, wp.y * 0.22))), rk);
	if (snow_line > 0.0) {
		// O vento descobre as escarpas. A neve permanece nos ombros
		// e nas grotas mesmo abaixo da linha média da cordilheira.
		float height = wp.y + (tom - 0.5) * 91.0 + (ro - 0.5) * 24.0;
		float snow = smoothstep(snow_line - 15.0, snow_line + 18.0, height);
		c = mix(c, vec3(0.64, 0.71, 0.78) * (0.77 + ro * 0.26), snow * smoothstep(0.31, 0.78, wn.y));
	}
	// relevo: grotas do ruído e a curva de cada copa
	float e = 14.0;
	vec2 grota = vec2(fb((p + vec2(e, 0.0)) * 0.011) - fb((p - vec2(e, 0.0)) * 0.011), fb((p + vec2(0.0, e)) * 0.011) - fb((p - vec2(0.0, e)) * 0.011));
	vec2 inc = grota * 2.3;
	inc -= (a1.xy * 0.95 * perto + a3.xy * 0.75 * fino) * cover * (1.0 - rk);
	vec3 nw = normalize(wn - vec3(inc.x, 0.0, inc.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	AO = mix(1.0, 0.55 + 0.45 * copa, cover * (1.0 - rk));
	// Bruma: o azul se espalha primeiro, o vermelho por último; junto ao chão o ar é mais denso.
	float baixo = exp(-max(wp.y - 4.0, 0.0) / 85.0);
	vec3 a = 1.0 - exp(-vec3(0.80, 1.0, 1.28) * d / dist * (1.0 + 0.9 * baixo));
	ALBEDO = c * (1.0 - a);
	EMISSION = longe * a * 0.80;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
