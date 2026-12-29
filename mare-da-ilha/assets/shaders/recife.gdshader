shader_type spatial;
render_mode cull_disabled;
// Coral, pedra e alga do fundo. COLOR.rgb = tom da peça, COLOR.a = quanto balança; UV.y = altura na peça.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D espuma : filter_linear_mipmap, repeat_enable;
uniform float t = 0.0;
uniform float polipo = 1.0;        // textura de coral (1) ou de pedra (0)
uniform float vaivem = 0.0;        // a onda que passa em cima empurra e puxa
uniform vec3 sol_dir = vec3(0.3, 0.6, -0.5);
varying vec3 w; varying vec3 v_nw;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float b = COLOR.a * UV.y * UV.y;
	vec3 d = vec3(sin(t * 0.9 + o.x * 0.5 + UV.y * 1.7) * 0.25, 0.0, sin(t * 0.62 + o.z * 0.12 + UV.y * 1.3) * 0.5 + vaivem * 0.5) * b;
	d.y = -dot(d.xz, d.xz) * 0.35;
	w += d;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	v_nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float caus(vec2 p) {
	float a = texture(espuma, p * 0.21 + t * vec2(0.021, 0.013)).r, b = texture(espuma, p * 0.27 - t * vec2(0.017, 0.02) + 0.4).r;
	return pow(min(a, b), 3.0) * 3.2;
}
void fragment() {
	vec3 q = abs(v_nw); q /= q.x + q.y + q.z;
	float g = texture(ruido, w.zy * 0.9).r * q.x + texture(ruido, w.xz * 0.9).r * q.y + texture(ruido, w.xy * 0.9).r * q.z;
	float f = texture(ruido, w.zy * 7.0).b * q.x + texture(ruido, w.xz * 7.0).b * q.y + texture(ruido, w.xy * 7.0).b * q.z;
	vec3 tom = pow(COLOR.rgb, vec3(2.0)) * 1.25;
	vec3 c = tom * (0.55 + 0.9 * g);
	c *= mix(0.75 + 0.5 * f, 0.55 + 0.9 * smoothstep(0.35, 0.65, f), polipo);
	c = mix(c * 0.45, c, smoothstep(0.0, 0.55, UV.y));                // pé na sombra
	c = mix(c, vec3(0.10, 0.12, 0.05), smoothstep(0.55, 0.75, g) * 0.45 * (1.0 - COLOR.a));
	ALBEDO = c; ROUGHNESS = 0.9; SPECULAR = 0.12;
	EMISSION = c * caus(w.xz + sol_dir.xz * w.y) * exp(min(w.y, 0.0) * 0.16) * 0.46 * clamp(v_nw.y * 0.7 + 0.35, 0.0, 1.0) * max(sol_dir.y, 0.0);
	BACKLIGHT = tom * 0.5 * COLOR.a;
}
