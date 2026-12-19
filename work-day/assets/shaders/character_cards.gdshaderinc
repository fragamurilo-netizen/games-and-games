// O cabelo, as sobrancelhas e os cílios usam os mesmos UVs dos cartões
// MakeHuman. As duas passadas precisam coincidir na borda de cada mecha.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D strand_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool is_hair = false;
uniform float alpha_cut = 0.42;
uniform float base_rough = 0.64;
uniform float base_spec = 0.2;
uniform float aniso = 0.46;
varying vec2 tuv;
varying vec2 scalp;
void vertex() {
	tuv = UV2;
	scalp = UV;
}

void fragment() {
	vec4 t = texture(tex, tuv);
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec2 dux = dFdx(tuv);
	vec2 duy = dFdy(tuv);
	vec2 groom = vec2(scalp.x, -scalp.y) / vec2(0.071, 0.13);
	vec2 gx = dFdx(groom);
	vec2 gy = dFdy(groom);
#ifdef SOFT_TIPS
	if (t.a >= alpha_cut || t.a < 0.03) {
		discard;
	}
	ALPHA = t.a / alpha_cut * 0.79;
#else
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = min(0.14, alpha_cut * 0.6);
#endif
	// O gerador já alinha as normais para fora da cabeça. Um cartão
	// invertido no OBJ não deve produzir uma faixa preta no penteado.
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 pigment = tint * clamp(t.rgb / 0.351, vec3(0.18), vec3(2.1));
	float rough = base_rough;
	if (is_hair) {
		vec3 strand = dpx * duy.x - dpy * dux.x;
		strand -= NORMAL * dot(strand, NORMAL);
		float detail = 1.0 - smoothstep(0.044, 0.145, max(length(gx), length(gy)));
		if (dot(strand, strand) > 1e-14) {
			vec3 along = normalize(strand);
			vec3 across = normalize(cross(NORMAL, along));
			if (detail > 0.0) {
				vec4 fibers = textureGrad(strand_map, groom, gx, gy);
				vec2 slope = fibers.rg * 2.0 - 1.0;
				NORMAL = normalize(NORMAL + (across * slope.x + along * slope.y) * detail * 0.38);
				pigment *= 1.0 + (fibers.a - 0.5) * detail * 0.85;
				rough += (0.55 - fibers.b) * detail * 0.13;
			}
			TANGENT = normalize(along - NORMAL * dot(NORMAL, along));
			BINORMAL = normalize(cross(NORMAL, TANGENT));
			ANISOTROPY = aniso;
		}
		float root = smoothstep(0.052, 0.115, scalp.y);
		pigment *= 1.05 - 0.27 * root;
		pigment += vec3(0.006, 0.004, 0.003) * t.r;
		BACKLIGHT = pigment * 0.17;
		rough += 0.065 * (1.0 - t.r);
	}
	ALBEDO = pigment;
	ROUGHNESS = clamp(rough, 0.45, 0.94);
	SPECULAR = base_spec;
	AO = mix(0.6, 1.0, t.a);
	AO_LIGHT_AFFECT = 0.4;
}
