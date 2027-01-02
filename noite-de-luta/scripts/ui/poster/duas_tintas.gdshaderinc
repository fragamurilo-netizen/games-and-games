// As duas tintas e o papel rasgado, para quem imprime uma foto (InkPhoto) e para a pausa da luta, que imprime a
// própria tela.

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash1(i), hash1(i + 1.0), f);
}

// Recorte (0 a 1) e largura da fibra ao longo da borda.
vec2 rip(float t, float salt) {
	float edge = noise1(t * 0.011 + salt) * 0.56 + noise1(t * 0.052 + salt * 3.1) * 0.28 + noise1(t * 0.24 + salt * 7.7) * 0.16;
	float fiber = 1.2 + 5.2 * noise1(t * 0.085 + salt * 5.3) * noise1(t * 0.41 + salt);
	return vec2(edge, fiber);
}

// A cor da foto em preto e vermelho sobre papel. Tudo que não é vermelho de verdade vira preto e branco.
vec3 print_inks(vec3 c, vec3 paper, vec3 red_ink, float contrast, float middle, float lift, float grain, vec2 frag) {
	float l = dot(c, vec3(0.45, 0.42, 0.13));
	l = clamp((l - middle) * contrast + middle + lift, 0.0, 1.0);
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	float sat = (high - low) / max(high, 0.001);
	// Matiz em volta do vermelho puro. A pele fica sempre mais para o laranja e sai em preto e branco.
	float hue = (c.g - c.b) / max(high - low, 0.001);
	float red = step(c.g, c.r) * step(c.b, c.r) * smoothstep(0.27, 0.13, abs(hue)) * smoothstep(0.40, 0.56, sat) * smoothstep(0.10, 0.26, high);
	vec3 print = paper * l;
	vec3 tinted = red_ink * clamp(0.20 + 1.02 * c.r, 0.0, 1.0);
	tinted = mix(tinted, paper, smoothstep(0.55, 0.95, low) * 0.5);
	print = mix(print, tinted, red);
	float dust = hash2(floor(frag * 0.5)) - 0.5;
	return print + dust * grain * (0.45 + 0.55 * (1.0 - l));
}

// Papel rasgado nos lados pedidos (esquerda, cima, direita, baixo, em px): x = quanto cobre, y = fibra branca.
vec2 tear_edges(vec2 at, vec2 extent, vec4 torn) {
	float cover = 1.0;
	float core = 0.0;
	if (torn.x > 0.0) {
		vec2 r = rip(at.y, 3.0);
		float d = at.x - r.x * torn.x;
		cover *= clamp(d, 0.0, 1.0);
		core = max(core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	if (torn.y > 0.0) {
		vec2 r = rip(at.x, 11.0);
		float d = at.y - r.x * torn.y;
		cover *= clamp(d, 0.0, 1.0);
		core = max(core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	if (torn.z > 0.0) {
		vec2 r = rip(at.y, 23.0);
		float d = extent.x - at.x - r.x * torn.z;
		cover *= clamp(d, 0.0, 1.0);
		core = max(core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	if (torn.w > 0.0) {
		vec2 r = rip(at.x, 41.0);
		float d = extent.y - at.y - r.x * torn.w;
		cover *= clamp(d, 0.0, 1.0);
		core = max(core, 1.0 - clamp(d - r.y, 0.0, 1.0));
	}
	return vec2(cover, core);
}

vec3 torn_fiber(vec2 at, vec3 paper) {
	return paper * (0.80 + 0.14 * hash2(floor(at * 0.7)));
}
