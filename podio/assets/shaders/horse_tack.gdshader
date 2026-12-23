shader_type spatial;
// Arreio: COLOR.r tipo (0 manta, 0,25 couro, 0,5 caneleira, 0,75 pelo da crina), g oclusão, b detalhe (vivo da manta, tom da mecha).
render_mode cull_disabled;
uniform vec4 pad : source_color = vec4(1.0);
uniform vec4 trim : source_color = vec4(0.1, 0.15, 0.4, 1.0);
uniform vec4 leather : source_color = vec4(0.10, 0.045, 0.022, 1.0);
uniform vec4 boot : source_color = vec4(0.03, 0.03, 0.035, 1.0);
uniform vec4 hair : source_color = vec4(0.02, 0.016, 0.014, 1.0);
uniform int kind = 0;               // 0 arreio, 1 crina e cauda, 2 olho
varying vec3 rp;
void vertex() { rp = CUSTOM0.xyz; }
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float far = clamp(1.0 - fwidth(rp.y) * 90.0, 0.0, 1.0);
	SPECULAR = 0.45;
	if (kind == 2) {
		ALBEDO = vec3(0.018, 0.010, 0.006);
		ROUGHNESS = 0.06;
		SPECULAR = 0.7;
	} else if (kind == 1) {
		ALBEDO = hair.rgb * (0.6 + 0.9 * COLOR.b);
		ROUGHNESS = 0.42;
		AO = COLOR.g;
		AO_LIGHT_AFFECT = 0.6;
	} else {
		float k = COLOR.r * 4.0;
		vec3 c = mix(pad.rgb, trim.rgb, smoothstep(0.4, 0.6, COLOR.b));
		float r = 0.88;
		if (k < 0.5) {
			// matelassê em losangos
			vec2 q = vec2(rp.z + rp.y, rp.z - rp.y) * 22.0;
			vec2 g = abs(fract(q) - 0.5);
			float s = smoothstep(0.40, 0.5, max(g.x, g.y)) * (1.0 - smoothstep(0.4, 0.6, COLOR.b));
			c *= 1.0 - 0.22 * s * clamp(1.0 - fwidth(q.x) * 1.5, 0.0, 1.0);
		} else if (k < 1.5) {
			c = leather.rgb * (0.8 + 0.4 * n3(rp * 30.0));
			r = 0.40 + 0.12 * n3(rp * 90.0) * far;
		} else {
			c = boot.rgb;
			r = 0.45;
		}
		ALBEDO = c;
		ROUGHNESS = r;
		AO = COLOR.g;
		AO_LIGHT_AFFECT = 0.5;
	}
}
