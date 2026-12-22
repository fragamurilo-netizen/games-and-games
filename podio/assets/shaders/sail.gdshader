shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Vela: barriga pelo vento, tremida quando perde o vento, bandeira impressa e emendas.
uniform vec3 col : source_color = vec3(0.1, 0.3, 0.8);
uniform sampler2D flag : source_color, filter_linear_mipmap, repeat_disable;
uniform float camber = 0.25;
uniform float luff = 0.0;
uniform float clear_ = 0.0;
uniform float ph = 0.0;
varying vec2 u;
float bel(vec2 q) { return sin(3.14159 * pow(q.x, 0.72)) * (1.0 - q.y * 0.55) * smoothstep(-0.12, 0.25, q.y); }
void vertex() {
	u = UV;
	float f = luff * sin(TIME * 17.0 + ph - UV.x * 7.0 + UV.y * 5.0) * 0.16 * UV.x;
	float b = camber * (1.0 - luff * 0.85) * bel(UV) + f;
	VERTEX.x += b + camber * 0.6 * UV.y * UV.y * UV.x;
	float e = 0.03;
	float dx = (camber * (bel(UV + vec2(e, 0.0)) - bel(UV - vec2(e, 0.0)))) / (2.0 * e * 2.2);
	float dy = (camber * (bel(UV + vec2(0.0, e)) - bel(UV - vec2(0.0, e)))) / (2.0 * e * 5.0);
	NORMAL = normalize(vec3(1.0, -dy, dx));
}
void fragment() {
	vec3 c = vec3(0.94, 0.95, 0.96);
	float a = 1.0;
	if (clear_ > 0.5) {
		c = mix(vec3(0.75, 0.86, 0.92), col, step(u.y, 0.30) + step(0.80, u.y));
		a = mix(0.55, 0.96, step(u.y, 0.30) + step(0.80, u.y));
	}
	vec2 q = vec2(u.x - 0.10, u.y - 0.34) / vec2(0.66, 0.17);
	if (!FRONT_FACING) { q.x = 1.0 - q.x; }
	if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
		c = texture(flag, vec2(FRONT_FACING ? 1.0 - q.x : 1.0 - q.x, 1.0 - q.y)).rgb;
		a = 1.0;
	}
	float batten = 0.0;
	for (int i = 1; i < 5; i++) {
		batten = max(batten, smoothstep(0.006, 0.002, abs(u.y - float(i) * 0.19 - 0.04 * u.x)) * step(clear_ > 0.5 ? 0.0 : 0.55, u.x));
	}
	float seam = smoothstep(0.004, 0.0, abs(fract(u.y * 9.0) - 0.5) * 0.11);
	c *= 1.0 - 0.10 * seam - 0.35 * batten;
	c = mix(c, col, step(u.x, 0.035) + step(0.975, u.x) * 0.7);
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.45;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALPHA = a;
}
