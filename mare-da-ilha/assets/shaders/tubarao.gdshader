shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Pele e nado do tubarão. UV.x = do focinho (0) à cauda (1); UV.y = da barriga (0) ao dorso (1); UV2.x = 1 nas nadadeiras.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float comp = 4.2;
uniform float nado = 0.0;        // fase da batida
uniform float forca = 1.0;       // amplitude
uniform float curva = 0.0;       // corpo arqueado ao virar
uniform float boca = 0.0;
uniform float tigre = 0.0;
varying float v_u; varying float v_v; varying float v_nad; varying vec3 v_o;
void vertex() {
	v_u = UV.x; v_v = UV.y; v_nad = UV2.x; v_o = VERTEX;
	float u = clamp(0.5 - VERTEX.z / comp, 0.0, 1.0);
	float A = comp * mix(0.010, 0.085, u * u) * forca;
	float ph = u * 5.2 - nado;
	float dx = A * sin(ph) + curva * comp * 0.42 * pow(max(u - 0.25, 0.0), 1.6) - curva * comp * 0.05 * smoothstep(0.3, 0.0, u);
	float dd = A * 5.2 * cos(ph) / comp;
	VERTEX.x += dx;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0, 1.0) * NORMAL.x * dd);
	if (UV2.y > 0.5) VERTEX.y -= boca * 0.050 * comp * smoothstep(0.135, 0.05, UV.x);
}
void fragment() {
	float n = texture(ruido, v_o.zy * 0.35).b, m = texture(ruido, v_o.zy * 1.7 + v_o.x).r, f = texture(ruido, v_o.zy * 9.0).g;
	vec3 dorso = mix(vec3(0.115, 0.135, 0.150), vec3(0.190, 0.205, 0.205), n) * (0.80 + 0.4 * m);
	vec3 barriga = mix(vec3(0.62, 0.62, 0.58), vec3(0.74, 0.74, 0.70), m);
	float lim = 0.44 + (n - 0.5) * 0.16 + (m - 0.5) * 0.12 - 0.10 * smoothstep(0.16, 0.04, v_u);
	float cima = v_nad > 0.5 ? smoothstep(0.35, 0.55, v_v) : smoothstep(lim - 0.025, lim + 0.025, v_v);
	vec3 c = mix(barriga, dorso, cima);
	// listras do tigre, mais fortes no dorso
	float li = smoothstep(0.52, 0.66, texture(ruido, vec2(v_o.z * 1.05, v_o.y * 0.16 + 0.3)).g + 0.10 * (m - 0.5));
	c = mix(c, vec3(0.045, 0.052, 0.055), li * tigre * smoothstep(0.45, 0.75, v_v) * smoothstep(0.12, 0.25, v_u) * 0.8);
	if (v_nad < 0.5) {
		// fendas das guelras
		for (int i = 0; i < 5; i++) { float g = 0.205 + float(i) * 0.0115; float w = abs(v_u - g - (v_v - 0.5) * 0.018); c *= 1.0 - 0.80 * smoothstep(0.0030, 0.0008, w) * smoothstep(0.20, 0.27, v_v) * smoothstep(0.66, 0.56, v_v); }
		// boca e olho
		float bo = abs(v_v - 0.235 - 0.55 * pow(clamp((0.140 - v_u) / 0.09, 0.0, 1.0), 2.0) * -0.35); c *= 1.0 - 0.85 * smoothstep(0.018, 0.004, bo) * step(0.052, v_u) * step(v_u, 0.140);
		vec2 ol = vec2(v_u - 0.073, (v_v - 0.575) * 0.085); float r = length(ol); c = mix(c, vec3(0.006), smoothstep(0.0078, 0.0064, r));
		SPECULAR = mix(0.5, 0.8, smoothstep(0.0078, 0.0064, r)); ROUGHNESS = mix(0.42, 0.06, smoothstep(0.0078, 0.0064, r));
	} else { c = mix(c, vec3(0.05, 0.055, 0.06), smoothstep(0.80, 1.0, v_u) * 0.5); ROUGHNESS = 0.45; }
	// cicatrizes e pele de lixa
	c *= 1.0 + 0.5 * smoothstep(0.76, 0.82, texture(ruido, vec2(v_o.z * 0.9 + v_o.y * 2.0, v_o.y * 5.0)).a) * cima;
	ALBEDO = c * (0.9 + 0.2 * f);
}
