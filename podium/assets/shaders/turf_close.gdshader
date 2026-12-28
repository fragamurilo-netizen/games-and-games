shader_type spatial;
render_mode cull_disabled;
#include "grama.gdshaderinc"
#include "turf_pressure.gdshaderinc"
global uniform float stadium_rain;
uniform int tiles = 9;
uniform float span = 0.64;
uniform vec2 border;
uniform sampler2D mascara : filter_linear, repeat_disable, hint_default_white;
uniform vec4 masc_r = vec4(0.0);
varying vec2 field;
varying vec3 blade;

void vertex() {
	// Um único MultiMesh cobre o chão próximo. A janela de desenho
	// anda de ladrilho em ladrilho, sempre fora da transição de altura.
	vec2 base = INSTANCE_CUSTOM.xy * span + VERTEX.xz;
	vec3 root = (MODEL_MATRIX * vec4(base.x, 0.0, base.y, 1.0)).xyz;
	float dist = length(CAMERA_POSITION_WORLD - root);
	float end = float(tiles / 2) * span;
	float lod = 1.0 - smoothstep(end * 0.54, end, dist);
	if (any(greaterThan(abs(base), border)) || (root.x > furo.x && root.x < furo.z && root.z > furo.y && root.z < furo.w)) { lod = 0.0; }
	float v = VERTEX.y;
	field = root.xz;
	blade = vec3(0.0);
	if (lod <= 0.0) {
		VERTEX = vec3(base.x, -0.02, base.y);
	} else {
		if (masc_r.z > 0.0) { lod *= textureLod(mascara, (field - masc_r.xy) * masc_r.zw, 0.0).r; }
		float seed = h(floor(field * 1000.0) + 11.0);
		float wear = turf_wear(field);
		float step_force = flattening(field);
		float len = alt * (0.64 + 0.47 * seed) * (1.0 - 0.90 * wear) * lod;
		float gust = sin(dot(field, vec2(1.15, 0.82)) - TIME * 1.75) * 0.17;
		vec2 drift = vec2(0.8, 0.6) * (0.14 + gust + 0.06 * sin(TIME * 3.7 + seed * 6.28));
		vec2 tip = UV2 + drift + dir * step_force * 0.63;
		vec2 xz = base + (UV + tip * len * v * v) * lod;
		VERTEX = vec3(xz.x, len * v * (1.0 - 0.86 * step_force) - 0.001, xz.y);
		NORMAL = normalize(vec3(-tip.x, 0.84 + v * 0.52, -tip.y));
		blade = vec3(v, seed, step_force);
	}
}
void fragment() {
	// Frente e verso da folha recebem o céu. A normal aponta para cima.
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float edge = turf_stripe(field);
	float seed = blade.y;
	vec3 c = match_grass(mix(col, col2, mix(0.5, edge, 0.63)), field, edge) * turf_lean(field, edge, CAMERA_POSITION_WORLD.xz);
	c *= mix(vec3(0.81,0.95,1.03), vec3(1.19,1.05,0.76), fract(seed * 7.3));
	c *= (0.42 + 0.88 * blade.x) * (0.74 + 0.48 * seed);
	ALBEDO = c * (1.0 - 0.26 * blade.z - 0.17 * stadium_rain);
	ROUGHNESS = 0.80 - stadium_rain * 0.46;
	SPECULAR = 0.16 + stadium_rain * 0.27;
	AO = 0.62 + 0.38 * blade.x;
	BACKLIGHT = c * (0.12 + 0.32 * blade.x);
}
