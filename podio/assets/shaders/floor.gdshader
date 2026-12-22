shader_type spatial;
render_mode cull_disabled;
#include "toon.gdshaderinc"
// Pisos: 0 liso, 1 tartan, 2 grama listrada, 3 madeira de quadra, 4 areia, 5 concreto, 6 terra, 7 tatame, 8 lona, 9 grama alta
uniform int kind = 0;
uniform vec3 col : source_color = vec3(0.5);
uniform vec3 col2 : source_color = vec3(0.4);
uniform float scale = 1.0;
uniform vec2 dir = vec2(1.0, 0.0);
uniform sampler2D relevo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rel_m = 1.0;       // metros por repetição
uniform float rel_k = 0.0;       // força
uniform float rel_a = 0.0;       // quanto a altura escurece
uniform vec4 furo = vec4(0.0);        // buraco retangular no piso (caixa de areia): x0, z0, x1, z1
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
	if (p.x > furo.x && p.x < furo.z && p.y > furo.y && p.y < furo.w) {
		discard;
	}
	float px = length(fwidth(p));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float near = clamp(1.4 - px * 60.0, 0.0, 1.0);
	float mid = clamp(1.4 - px * 6.0, 0.0, 1.0);
	vec3 c = col;
	float r = 0.9;
	float sp = 0.25;
	if (kind == 1) {
		c = mix(col, col2, 0.25 * fb(p * 0.35));
		float gr = n(p * 110.0) * 0.6 + n(p * 230.0) * 0.4;
		c *= 1.0 + (gr - 0.5) * 0.45 * near;
		c *= 0.94 + 0.12 * fb(p * vec2(0.9, 0.25));
		r = 0.82;
	} else if (kind == 2) {
		float s = dot(p, dir) / (5.25 * scale);
		float w = fwidth(s);
		float st = smoothstep(0.25 - w, 0.25 + w, abs(fract(s * 0.5) - 0.5));
		c = mix(col, col2, st);
		c *= 0.93 + 0.14 * fb(p * 0.6);
		float bl = n(p * vec2(140.0, 60.0)) * 0.6 + n(p * vec2(60.0, 150.0)) * 0.4;
		c *= 1.0 + (bl - 0.5) * 0.95 * near + (n(p * 14.0) - 0.5) * 0.24 * mid;
		c = mix(c, c * vec3(1.18, 1.08, 0.7), 0.35 * smoothstep(0.55, 0.8, fb(p * 0.9 + 4.0)) * mid);
		r = 0.86;
		sp = 0.18;
	} else if (kind == 3) {
		vec2 q = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
		float row = floor(q.y / 0.075);
		float off = h(vec2(row, 3.0)) * 2.0;
		float plank = floor((q.x + off) / 1.6);
		float tone = h(vec2(row, plank));
		c = mix(col, col2, tone * 0.45 * mid);
		c *= 1.0 + (n(vec2(q.x * 6.0, q.y * 140.0) + tone * 30.0) - 0.5) * 0.16 * near;
		float seam = min(abs(fract(q.y / 0.075) - 0.5) * -1.0 + 0.5, 1.0);
		c *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.05, seam)) * near;
		r = 0.20 + 0.10 * fb(p * 1.1) + 0.05 * tone;
		sp = 0.5;
	} else if (kind == 4) {
		c = mix(col, col2, fb(p * 1.3) * 0.6);
		c *= 1.0 + (h(floor(p * 260.0)) - 0.5) * 0.25 * near;
		float rp = n(p * 5.0) - n(p * 5.0 + vec2(0.12, 0.1));
				c *= 1.0 + rp * 0.5 * mid;
		r = 1.0;
	} else if (kind == 5) {
		c = mix(col, col2, fb(p * 0.8) * 0.6);
		vec2 g = abs(fract(p / (3.0 * scale)) - 0.5);
		float w2 = fwidth(p.x / (3.0 * scale)) + 0.002;
		float jn = max(smoothstep(0.5 - w2 * 2.0, 0.5, g.x), smoothstep(0.5 - w2 * 2.0, 0.5, g.y));
		c *= 1.0 - 0.22 * jn;
		c *= 1.0 + (n(p * 40.0) - 0.5) * 0.18 * near;
		c *= 0.88 + 0.22 * fb(p * 0.23 + 8.0);
		r = 0.78;
	} else if (kind == 6) {
		c = mix(col, col2, fb(p * 0.7));
		c *= 1.0 + (n(p * 30.0) - 0.5) * 0.35 * mid;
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
		c *= 0.95 + 0.07 * n(p * 220.0) * near;
		c *= 0.93 + 0.10 * fb(p * vec2(2.2, 0.7) + 2.0);
		r = 0.44 + 0.16 * fb(p * 0.8);
		sp = 0.4;
	} else if (kind == 9) {
		c = mix(col, col2, fb(p * 0.12));
		c *= 0.85 + 0.3 * fb(p * 1.7);
		c *= 1.0 + (n(p * vec2(70.0, 70.0)) - 0.5) * 0.6 * near;
	}
	if (rel_k > 0.0) {
		vec2 u1 = p / rel_m;
		vec2 u2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (rel_m * 1.73) + 0.37;
		vec4 t1 = texture(relevo, u1);
		vec4 t2 = texture(relevo, u2);
		float bl2 = smoothstep(0.35, 0.65, n(p / rel_m * 0.7 + 5.0));
		vec4 t = mix(t1, t2, bl2);
		c *= mix(1.0, 0.55 + 0.9 * t.a, rel_a);
		vec2 q = (t.xy * 2.0 - 1.0) * rel_k;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(q.x, 0.0, -q.y, 0.0)).xyz);
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = sp;
}
