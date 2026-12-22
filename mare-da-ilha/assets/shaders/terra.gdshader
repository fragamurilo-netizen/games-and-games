shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Terra em volta do pico: areia, capim, mata e rocha escolhidos pela altura, inclinação e lugar.
uniform sampler2D areia : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D chao_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 areia_tinta = vec3(1.4, 1.3, 1.15);
uniform vec3 mata = vec3(0.055, 0.085, 0.022);
uniform vec3 capim = vec3(0.16, 0.17, 0.06);
uniform vec3 pedra = vec3(0.30, 0.26, 0.21);
uniform float verde = 0.8;         // quanto do chão é mata
uniform float praia_alt = 3.4;     // até onde vai a areia
uniform float chuva = 0.0;
uniform float rocha_em = 0.20;     // inclinação em que o mato cede à pedra
uniform sampler2D verde_t : filter_linear, repeat_disable;     // r: grama, g: estrada, b: terreiro (Relevo.plantar)
uniform vec4 verde_a = vec4(0.0);                              // x0, z0, 1/largura, 1/fundura
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
// duas leituras giradas em escalas sem múltiplo comum: a mata não repete desenho
float copas(vec2 p) {
	mat2 g = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)); vec2 q = g * p + (texture(ruido, p * 0.0037).rg - 0.5) * 34.0;
	return texture(ruido, p * 0.043 + (texture(ruido, p * 0.0053).ba - 0.5) * 0.9).r * 0.42 + texture(ruido, q * 0.071).g * 0.33 + texture(ruido, q.yx * 0.203).r * 0.25;
}
vec3 tri(sampler2D s, vec3 p, vec3 w, float e) { return texture(s, p.zy * e).rgb * w.x + texture(s, p.xz * e).rgb * w.y + texture(s, p.xy * e).rgb * w.z; }
void fragment() {
	vec3 n = normalize(wn); vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z;
	float incl = 1.0 - n.y; float dist = length(wp - CAMERA_POSITION_WORLD);
	vec4 r1 = texture(ruido, wp.xz * 0.0021), r2 = texture(ruido, wp.xz * 0.017), r3 = texture(ruido, wp.xz * 0.11);
	float nn = r1.r * 0.5 + r2.g * 0.3 + r3.b * 0.2;
	float ro = smoothstep(rocha_em, rocha_em + 0.22, incl + (nn - 0.5) * 0.35);
	float ar = smoothstep(praia_alt + 1.6, praia_alt - 0.6, wp.y + (nn - 0.5) * 2.6) * (1.0 - ro);
	float ma = smoothstep(0.62, 0.38, r1.g * 0.6 + r2.r * 0.4 + (0.5 - verde)) * (1.0 - ar);
	// mata vista de longe: copas claras em cima, buraco escuro entre elas
	float copa = copas(wp.xz);
	vec3 cm = mata * mix(0.35, 1.9, smoothstep(0.28, 0.75, copa)) * mix(vec3(0.85, 0.95, 0.9), vec3(1.25, 1.08, 0.75), r2.b);
	vec3 ch = texture(chao_t, wp.xz * 0.23).rgb;
	vec3 cc = capim * mix(0.55, 1.5, r3.g) * (0.6 + ch * 1.3);
	vec3 cr = tri(rocha, wp, w, 0.035); cr = cr * 1.4 * tri(rocha, wp, w, 0.21) * 1.9 * pedra * mix(0.7, 1.35, r2.r) * 2.6;
	vec3 ca = texture(areia, wp.xz * 0.35).rgb * mix(1.0, 0.86, r2.g) * areia_tinta;
	vec3 c = mix(cc, cm, ma); c = mix(c, cr, ro); c = mix(c, ca, ar);
	// estrada de terra: dois sulcos batidos, faixa de mato no meio e beira que se desfaz
	if (verde_a.z > 0.0) {
		vec2 uv = (wp.xz - verde_a.xy) * verde_a.zw;
		if (all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) {
			vec4 vd = texture(verde_t, uv);
			float de = (1.0 - vd.g) * 8.0 + (r3.g - 0.5) * 0.9;
			float leito = smoothstep(3.3, 2.5, de), sulco = smoothstep(0.55, 0.15, abs(de - 0.95));
			vec3 ct = ch * mix(vec3(1.15, 0.95, 0.72), vec3(0.95, 0.78, 0.60), sulco) * mix(0.9, 1.15, r2.r);
			c = mix(c, ct, leito * mix(1.0, 0.45, smoothstep(0.45, 0.10, de) * step(0.4, r3.r)));
			c = mix(c, ch * vec3(1.05, 0.90, 0.72), vd.b * 0.6 * (1.0 - ar) * smoothstep(0.35, 0.6, r3.b + 0.2));
			ma *= 1.0 - max(leito, vd.b);
		}
	}
	// linha escura molhada perto d'água
	c *= mix(0.55, 1.0, smoothstep(0.15, 0.9, wp.y + (nn - 0.5) * 0.5));
	vec3 nt = n;
	float perto = smoothstep(900.0, 60.0, dist);
	vec3 rn = texture(rocha_n, (w.y > 0.5 ? wp.xz : (w.x > w.z ? wp.zy : wp.xy)) * 0.09).xyz * 2.0 - 1.0;
	nt += (abs(n.y) > 0.7 ? vec3(rn.x, 0.0, rn.y) : vec3(rn.x * w.z, rn.y, rn.x * w.x)) * ro * 0.9 * max(perto, 0.25);
	float e = 1.4; float h0 = copa, hx = copas(wp.xz + vec2(e, 0.0)), hz = copas(wp.xz + vec2(0.0, e));
	nt += vec3(h0 - hx, 0.0, h0 - hz) * 5.0 * ma * (1.0 - ro);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nt), 0.0)).xyz);
	c *= mix(1.0, 0.62, chuva * (1.0 - ma * 0.5));
	ALBEDO = clamp(c, vec3(0.0), vec3(0.9)); ROUGHNESS = mix(mix(0.92, 0.86, ar), 0.45, chuva * 0.8); SPECULAR = 0.25;
	AO = mix(1.0, smoothstep(0.15, 0.6, copa) * 0.6 + 0.4, ma);
}
