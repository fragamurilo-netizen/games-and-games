shader_type spatial;
// Segunda passada dos cartões: só as pontas finas (o que a primeira cortou), misturadas com
// transparência, para o cabelo terminar macio e não em serrilha.
// Cartões de cabelo, sobrancelha e cílios (ativos do MakeHuman, CC0): textura com transparência
// cortada por pixel, cor do personagem no vértice e brilho esticado ao longo do fio.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.42;
uniform float base_rough = 0.48;
uniform float base_spec = 0.38;
uniform float aniso = 0.55;

varying vec2 tuv;
void vertex() {
	tuv = UV2;
}

void fragment() {
	vec4 t = texture(tex, tuv);
	// a textura é cinza normalizado (média 160): a cor vem do personagem
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = tint * t.rgb / 0.351;
	if (t.a >= alpha_cut || t.a < 0.03) {
		discard;
	}
	ALPHA = t.a / alpha_cut * 0.85;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// direção do fio pela derivada da coordenada v da textura
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec2 dux = dFdx(tuv);
	vec2 duy = dFdy(tuv);
	vec3 strand = dpx * duy.x - dpy * dux.x;
	if (dot(strand, strand) > 1e-14) {
		vec3 tg = normalize(strand - NORMAL * dot(strand, NORMAL));
		TANGENT = tg;
		BINORMAL = normalize(cross(NORMAL, tg));
		ANISOTROPY = aniso;
	}
	ROUGHNESS = base_rough;
	SPECULAR = base_spec;
	// raiz um pouco mais escura que as pontas (oclusão entre os fios)
	AO = mix(0.55, 1.0, t.a);
	AO_LIGHT_AFFECT = 0.4;
}
