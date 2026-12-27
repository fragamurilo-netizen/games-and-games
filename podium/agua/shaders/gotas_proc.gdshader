shader_type particles;
render_mode disable_velocity;
// Coroa de respingo de uma batida na água: anel que abre, jato no meio e gotas miúdas.
uniform float forca = 1.0;
uniform vec3 deriva = vec3(0.0);
uniform float raio = 0.3;
uniform float nivel = 0.0;
float r1(inout uint s) { s ^= s << 13u; s ^= s >> 17u; s ^= s << 5u; return float(s & 0xffffffu) / 16777215.0; }
void start() {
	uint s = NUMBER * 747796405u + RANDOM_SEED * 2891336453u + 77u; r1(s); r1(s);
	float g = r1(s) * 6.283, a = r1(s), b = r1(s), c = r1(s);
	bool jato = c < 0.25, tufo = NUMBER % 7u == 0u;
	float R = raio * (jato ? 0.35 * a : 0.65 + 0.5 * a);
	float v = sqrt(max(forca, 0.05));
	vec3 V = jato ? vec3(cos(g) * 0.35, 2.2 + 2.6 * b, sin(g) * 0.35) * v : vec3(cos(g) * (0.7 + 1.3 * a), 1.0 + 2.6 * b * b, sin(g) * (0.7 + 1.3 * a)) * v;
	TRANSFORM = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(EMISSION_TRANSFORM[3].xyz + vec3(cos(g) * R, 0.0, sin(g) * R), 1.0));
	VELOCITY = V + deriva * (0.65 + a*0.35);
	CUSTOM = vec4(floor(r1(s) * 15.99) + (tufo ? 0.5 : 0.0), 0.0, tufo ? (0.10 + 0.22 * a) * sqrt(v) : 0.004 + 0.013 * a * a, r1(s) * 6.283);
	ACTIVE = true;
}
void process() {
	CUSTOM.y += DELTA / LIFETIME;
	bool tufo = fract(CUSTOM.x) > 0.25;
	VELOCITY.y -= 9.81 * DELTA; VELOCITY -= VELOCITY * DELTA * (tufo ? 1.8 : 0.5);
	TRANSFORM[3].xyz += VELOCITY * DELTA;
	COLOR = vec4(clamp(VELOCITY / 20.0 + 0.5, 0.0, 1.0), 1.0);
	if (CUSTOM.y >= 1.0 || (TRANSFORM[3].y < nivel - 0.03 && VELOCITY.y < 0.0)) ACTIVE = false;
}
