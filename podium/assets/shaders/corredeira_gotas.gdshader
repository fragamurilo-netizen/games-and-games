shader_type particles;
render_mode disable_velocity;
// Rolo de corredeira: a água bate na onda parada e solta respingo o tempo todo, em golfadas.
uniform vec3 abre = vec3(2.2, 0.15, 0.7);   // metade da caixa onde nasce: de lado, para cima, ao longo
uniform vec3 corrente = vec3(0.0, 0.0, 3.0);
uniform float forca = 1.0;
uniform float nivel = -0.6;                 // abaixo disto a gota já caiu
float r1(inout uint s) { s ^= s << 13u; s ^= s >> 17u; s ^= s << 5u; return float(s & 0xffffffu) / 16777215.0; }
void start() {
	uint s = NUMBER * 747796405u + RANDOM_SEED * 2891336453u;
	r1(s); r1(s);
	float a = r1(s);
	float b = r1(s);
	float c = r1(s);
	float d = r1(s);
	bool tufo = NUMBER % 4u == 0u;
	// golfadas: o rolo respira
	float golpe = 0.45 + 0.75 * pow(0.5 + 0.5 * sin(TIME * 2.3 + (a - 0.5) * 3.0), 2.0);
	vec3 p = vec3((a + b - 1.0) * abre.x, d * abre.y, (c - 0.5) * 2.0 * abre.z);
	mat3 m = mat3(EMISSION_TRANSFORM);
	TRANSFORM = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(EMISSION_TRANSFORM[3].xyz + m * p, 1.0));
	vec3 v = vec3((r1(s) - 0.5) * 1.5, (0.7 + 2.5 * b * b) * golpe, (r1(s) - 0.35) * 1.5);
	VELOCITY = m * (v * sqrt(forca)) + m * corrente * (tufo ? 0.40 : 0.55);
	CUSTOM = vec4(floor(r1(s) * 15.99) + (tufo ? 0.5 : 0.0), 0.0, tufo ? (0.22 + 0.38 * a) * sqrt(forca) : 0.004 + 0.012 * a * a, r1(s) * 6.283);
	ACTIVE = true;
}
void process() {
	CUSTOM.y += DELTA / LIFETIME;
	bool tufo = fract(CUSTOM.x) > 0.25;
	VELOCITY.y -= 9.81 * DELTA;
	VELOCITY -= VELOCITY * DELTA * (tufo ? 1.6 : 0.4);
	TRANSFORM[3].xyz += VELOCITY * DELTA;
	COLOR = vec4(clamp(VELOCITY / 20.0 + 0.5, 0.0, 1.0), 1.0);
	if (CUSTOM.y >= 1.0 || (TRANSFORM[3].y < EMISSION_TRANSFORM[3].y + nivel && VELOCITY.y < 0.0)) {
		ACTIVE = false;
	}
}
