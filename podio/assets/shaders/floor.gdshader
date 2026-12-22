shader_type spatial;
render_mode cull_disabled;
#include "toon.gdshaderinc"
// Pisos: 0 liso, 1 tartan, 2 grama listrada, 3 madeira de quadra, 4 areia, 5 concreto, 6 terra, 7 tatame, 8 lona, 9 grama alta
uniform int kind = 0;
uniform vec3 col : source_color = vec3(0.5);
uniform vec3 col2 : source_color = vec3(0.4);
uniform float scale = 1.0;
uniform vec2 dir = vec2(1.0, 0.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) * 1.7); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.3); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return 0.55 * n(p) + 0.3 * n(p * 2.1 + 3.0) + 0.15 * n(p * 4.3 + 9.0); }
void fragment() {
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float near = clamp(1.4 - px * 60.0, 0.0, 1.0);
	float mid = clamp(1.4 - px * 6.0, 0.0, 1.0);
	vec3 c = col;
	float r = 0.9;
	float sp = 0.25;
	if (kind == 1) {
		c = mix(col, col2, 0.25 * fb(p * 0.35));
		c *= 1.0 + (n(p * 110.0) - 0.5) * 0.35 * near;
	} else if (kind == 2) {
		float s = dot(p, dir) / (5.25 * scale);
		float w = fwidth(s);
		float st = smoothstep(0.25 - w, 0.25 + w, abs(fract(s * 0.5) - 0.5));
		c = mix(col, col2, st);
		c *= 0.93 + 0.14 * fb(p * 0.6);
		float bl = n(p * vec2(140.0, 60.0)) * 0.6 + n(p * vec2(60.0, 150.0)) * 0.4;
		c *= 1.0 + (bl - 0.5) * 0.7 * near + (n(p * 14.0) - 0.5) * 0.22 * mid;
	} else if (kind == 3) {
		vec2 q = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
		float row = floor(q.y / 0.075);
		float off = h(vec2(row, 3.0)) * 2.0;
		float plank = floor((q.x + off) / 1.6);
		float tone = h(vec2(row, plank));
		c = mix(col, col2, tone * 0.45 * mid);
		c *= 1.0 + (n(vec2(q.x * 6.0, q.y * 140.0) + tone * 30.0) - 0.5) * 0.16 * near;
		float seam = min(abs(fract(q.y / 0.075) - 0.5) * -1.0 + 0.5, 1.0);
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.05, seam)) * near;
		r = 0.32;
		sp = 0.5;
	} else if (kind == 4) {
		c = mix(col, col2, fb(p * 1.3) * 0.6);
		c *= 1.0 + (h(floor(p * 260.0)) - 0.5) * 0.25 * near;
		float rp = n(p * 5.0) - n(p * 5.0 + vec2(0.12, 0.1));
		c *= 1.0 + rp * 1.4 * mid;
		r = 1.0;
	} else if (kind == 5) {
		c = mix(col, col2, fb(p * 0.8) * 0.6);
		vec2 g = abs(fract(p / (3.0 * scale)) - 0.5);
		float w2 = fwidth(p.x / (3.0 * scale)) + 0.002;
		float jn = max(smoothstep(0.5 - w2 * 2.0, 0.5, g.x), smoothstep(0.5 - w2 * 2.0, 0.5, g.y));
		c *= 1.0 - 0.22 * jn;
		c *= 1.0 + (n(p * 40.0) - 0.5) * 0.12 * near;
		r = 0.8;
	} else if (kind == 6) {
		c = mix(col, col2, fb(p * 0.7));
		c *= 1.0 + (n(p * 30.0) - 0.5) * 0.35 * mid;
		c *= 1.0 + (n(p * 4.0) - n(p * 4.0 + 0.15)) * 0.9 * mid;
		r = 1.0;
	} else if (kind == 7) {
		vec2 g = p / (1.0 * scale);
		vec2 f = abs(fract(g) - 0.5);
		float w3 = fwidth(g.x) + 0.004;
		float jn = max(smoothstep(0.5 - w3, 0.5, f.x), smoothstep(0.5 - w3, 0.5, f.y));
		c = col * (1.0 - 0.2 * jn);
		c *= 1.0 + (n(p * vec2(300.0, 90.0)) - 0.5) * 0.12 * near;
		r = 0.85;
	} else if (kind == 8) {
		c = mix(col, col2, fb(p * 0.9) * 0.35);
		r = 0.7;
	} else if (kind == 9) {
		c = mix(col, col2, fb(p * 0.12));
		c *= 0.85 + 0.3 * fb(p * 1.7);
		c *= 1.0 + (n(p * vec2(70.0, 70.0)) - 0.5) * 0.4 * near;
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = sp;
}
