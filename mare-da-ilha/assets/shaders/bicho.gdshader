shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Tartaruga e raia. UV2.x = quanto a parte bate (nadadeira, asa); UV2.y = atraso da batida; COLOR = cor de base.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D espuma : filter_linear_mipmap, repeat_enable;
uniform float t = 0.0;
uniform float fase = 0.0;
uniform float amp = 0.3;
uniform int tipo = 0;        // 0 tartaruga, 1 raia
uniform vec3 sol_dir = vec3(0.3, 0.6, -0.5);
varying vec3 v_o; varying vec3 w;
void vertex() {
	v_o = VERTEX;
	float b = sin(fase - UV2.y);
	VERTEX.y += b * amp * UV2.x;
	if (tipo == 0) VERTEX.z += cos(fase - UV2.y) * amp * 0.45 * UV2.x;
	NORMAL = normalize(NORMAL + vec3(-sign(VERTEX.x) * b * amp * step(0.01, UV2.x) * 1.6, 0.0, 0.0) * NORMAL.y);
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float caus(vec2 p) {
	float a = texture(espuma, p * 0.21 + t * vec2(0.021, 0.013)).r, b = texture(espuma, p * 0.27 - t * vec2(0.017, 0.02) + 0.4).r;
	return pow(min(a, b), 3.0) * 3.2;
}
// placas do casco e escamas da pele: distância à divisa de um mosaico
float placa(vec2 p) {
	vec2 i = floor(p), f = fract(p); float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 h = fract(sin(vec2(dot(i + g, vec2(127.1, 311.7)), dot(i + g, vec2(269.5, 183.3)))) * 43758.5) * 0.5 + 0.25;
		float d = length(g + h - f); if (d < a) { b = a; a = d; } else if (d < b) b = d;
	}
	return b - a;
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(1.7)); float n = texture(ruido, v_o.xz * 1.3).r;
	if (tipo == 0) {
		float casco = COLOR.a;
		float e = placa(casco > 0.5 ? v_o.xz * 5.2 : v_o.xz * 16.0);
		float lin = smoothstep(0.02, 0.09, e);
		if (casco > 0.5) { c *= 0.7 + 0.7 * texture(ruido, v_o.xz * vec2(5.0, 2.0)).b; c = mix(vec3(0.05, 0.045, 0.03), c, lin); }
		else c = mix(vec3(0.50, 0.46, 0.33), c * (0.8 + 0.4 * n), smoothstep(0.03, 0.12, e));
	} else {
		c *= 0.75 + 0.5 * n;
		float m = smoothstep(0.62, 0.70, texture(ruido, v_o.xz * 2.6 + 0.3).b) * step(0.5, COLOR.a);
		c = mix(c, vec3(0.70, 0.72, 0.70), m * 0.8);
	}
	ALBEDO = c; ROUGHNESS = tipo == 0 ? 0.55 : 0.42; SPECULAR = 0.4;
	vec3 nw = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	EMISSION = c * caus(w.xz + sol_dir.xz * w.y) * exp(min(w.y, 0.0) * 0.16) * 0.42 * clamp(nw.y * 0.8 + 0.2, 0.0, 1.0) * max(sol_dir.y, 0.0);
}
