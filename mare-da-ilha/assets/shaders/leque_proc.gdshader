shader_type particles;
render_mode disable_velocity;
// Água jogada pela prancha. Nasce na borda enterrada e sai para fora e para cima, em folha.
uniform mat4 tr; uniform vec3 vel; uniform float lado; uniform float forca; uniform float esteira; uniform float rema; uniform float bracada;
uniform float comp = 1.83; uniform bool gota = false; uniform float pulso = 0.0; uniform vec3 pulso_pos;
uniform float vento = 2.0;
float r1(inout uint s) { s ^= s << 13u; s ^= s >> 17u; s ^= s << 5u; return float(s & 0xffffffu) / 16777215.0; }
void start() {
	uint s = NUMBER * 747796405u + RANDOM_SEED * 2891336453u + 77u; r1(s); r1(s);
	float a = r1(s), b = r1(s), c = r1(s), d = r1(s), e = r1(s);
	vec3 X = tr[0].xyz, Y = tr[1].xyz, Z = tr[2].xyz, O = tr[3].xyz;
	vec3 P = O, V = vec3(0.0); float tam = 0.0; bool ok = false; float alto = 0.6;
	float fk = clamp(forca / 7.0, 0.0, 1.6);
	if (d < clamp(pulso, 0.0, 1.0)) {
		float g = a * 6.283; P = pulso_pos + vec3(cos(g), 0.0, sin(g)) * 0.35 * b; V = vec3(cos(g) * (0.6 + 1.6 * c), 1.2 + 4.4 * b * pulso, sin(g) * (0.6 + 1.6 * c)); tam = 0.25 + 0.5 * c; ok = true;
	} else if (e < clamp(fk * 1.1, 0.0, 0.96)) {
		// folha da borda: do meio até a rabeta, mais forte perto dos pés
		float z = mix(0.12, -0.46, pow(a, 0.8)) * comp;
		P = O + X * lado * 0.22 + Z * z + Y * 0.01;
		float sai = (1.4 + 4.2 * b) * (0.45 + 0.75 * fk);
		V = X * lado * sai + vec3(0.0, 1.0, 0.0) * (0.7 + 3.6 * c * c) * (0.35 + 0.85 * fk) + vel * (0.42 + 0.30 * b);
		tam = (0.14 + 0.40 * c) * (0.6 + 0.6 * fk); alto = 0.55 + 0.4 * b; ok = true;
	} else if (e > 0.965 - 0.10 * esteira && esteira > 0.12) {
		float ld = a < 0.5 ? -1.0 : 1.0;
		P = O + X * ld * 0.20 * b - Z * comp * (0.30 + 0.2 * c); V = X * ld * (0.5 + 1.1 * b) + vec3(0.0, 0.4 + 0.9 * c, 0.0) + vel * 0.35; tam = 0.10 + 0.16 * b; ok = esteira > 0.05;
	} else if (rema > 0.1 && b < 0.16) {
		float br = a < 0.5 ? 0.0 : 0.5; float f = fract(bracada + br); float ld = br < 0.25 ? 1.0 : -1.0;
		if (f < 0.10 || (f > 0.48 && f < 0.60)) { P = O + X * ld * 0.33 + Z * (f < 0.2 ? 0.95 : -0.15); V = vec3((c - 0.5) * 0.9, 0.5 + 1.0 * d, (a - 0.5) * 0.9) + vel * 0.5; tam = 0.08 + 0.13 * c; ok = true; }
	}
	if (gota) { float g = r1(s); tam = 0.0022 + 0.0045 * g + 0.010 * pow(g, 9.0); }   // quase tudo miúdo, uma ou outra gota grande
	if (gota) V *= 0.55 + 0.95 * r1(s);
	TRANSFORM = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(P, 1.0));
	VELOCITY = V; ACTIVE = ok;
	CUSTOM = vec4(floor(r1(s) * 15.99), 0.0, ok ? tam : 0.0, r1(s) * 6.283);
	COLOR = vec4(clamp(V / 60.0 + 0.5, 0.0, 1.0), alto);
}
void process() {
	CUSTOM.y += DELTA / LIFETIME;
	VELOCITY.y -= 9.8 * DELTA;
	VELOCITY *= 1.0 - DELTA * (gota ? 0.35 : 1.9);
	VELOCITY.z += vento * DELTA * (gota ? 0.05 : 0.5);
	TRANSFORM[3].xyz += VELOCITY * DELTA;
	COLOR.rgb = clamp(VELOCITY / 60.0 + 0.5, 0.0, 1.0);
	if (CUSTOM.y > 1.0) ACTIVE = false;
}
