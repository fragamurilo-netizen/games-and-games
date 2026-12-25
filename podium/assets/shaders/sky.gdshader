shader_type sky;
render_mode use_half_res_pass;
uniform vec3 top_col : source_color = vec3(0.16, 0.42, 0.85);
uniform vec3 mid_col : source_color = vec3(0.45, 0.7, 0.95);
uniform vec3 hor_col : source_color = vec3(0.86, 0.92, 0.97);
uniform vec3 ground_col : source_color = vec3(0.45, 0.47, 0.42);
uniform vec3 cloud_col : source_color = vec3(1.0);
uniform vec3 shade_col : source_color = vec3(0.68, 0.76, 0.88);
uniform float cloud_amt = 0.5;
uniform float stars = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 5; i++) { s += a * n(p); p = p * 2.03 + 7.1; a *= 0.5; }
	return s;
}
void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(hor_col, mid_col, smoothstep(0.0, 0.22, y));
	c = mix(c, top_col, smoothstep(0.15, 0.8, y));
	if (d.y > 0.01) {
		vec2 uv = d.xz / (d.y + 0.12) * 1.3 + TIME * 0.004;
		float f = fbm(uv);
		float f2 = fbm(uv + LIGHT0_DIRECTION.xz * 0.18);
		float k = smoothstep(1.0 - cloud_amt, 1.12 - cloud_amt * 0.6, f + 0.12) * smoothstep(0.01, 0.16, d.y);
		vec3 cc = mix(shade_col, cloud_col, clamp(0.5 + (f - f2) * 4.0, 0.0, 1.0));
		c = mix(c, cc, k * 0.92);
		if (stars > 0.0) {
			vec2 sp = d.xz / (d.y + 0.3) * 90.0;
			c += stars * step(0.992, h(floor(sp))) * smoothstep(0.5, 0.0, length(fract(sp) - 0.5)) * (1.0 - k);
		}
	}
	float sun = max(dot(d, LIGHT0_DIRECTION), 0.0);
	if (LIGHT0_ENABLED) {
		c += LIGHT0_COLOR * (pow(sun, 900.0) * 6.0 + pow(sun, 24.0) * 0.16);
	}
	c = mix(c, ground_col, smoothstep(0.0, -0.06, d.y));
	COLOR = c;
}
