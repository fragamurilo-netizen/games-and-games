shader_type spatial;
// Morro de rocha com mato nas partes deitadas e faixa escura de maré.
uniform sampler2D rocha : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
vec3 tri(sampler2D s, vec3 w, float e) { return texture(s, wp.zy * e).rgb * w.x + texture(s, wp.xz * e).rgb * w.y + texture(s, wp.xy * e).rgb * w.z; }
void fragment() {
	vec3 n = normalize(wn); vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z;
	float g = texture(ruido, wp.xz * 0.02 + wp.y * 0.013).r, g2 = tri(ruido, w, 0.11).g;
	vec3 c = tri(rocha, w, 0.05) * tri(rocha, w, 0.23) * vec3(0.50, 0.42, 0.34) * 6.5 * mix(0.6, 1.3, g);
	float estria = tri(ruido, w * vec3(1.0, 0.0, 1.0) + 1e-3, 0.06).b; c *= mix(0.75, 1.15, estria);
	float v = smoothstep(0.30, 0.62, n.y + (g2 - 0.5) * 0.9 + (g - 0.5) * 0.5) * smoothstep(5.0, 12.0, wp.y);
	c = mix(c, vec3(0.055, 0.085, 0.022) * mix(0.8, 2.6, g2), v);
	c *= mix(0.32, 1.0, smoothstep(0.4, 2.6, wp.y + g2));
	vec3 rn = texture(rocha_n, (w.y > 0.5 ? wp.xz : (w.x > w.z ? wp.zy : wp.xy)) * 0.11).xyz * 2.0 - 1.0;
	vec3 nt = n + vec3(rn.x * w.z, rn.y, rn.x * w.x) * 0.9 * (1.0 - v);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nt), 0.0)).xyz);
	ALBEDO = c; ROUGHNESS = 0.92; SPECULAR = 0.25;
}
