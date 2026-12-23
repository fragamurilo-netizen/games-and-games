shader_type spatial;
// Segunda passada dos cartões: só as pontas finas (o que a primeira cortou), misturadas com
// transparência, para o cabelo terminar macio e não em serrilha.
// Cartões de cabelo, sobrancelha e cílios (ativos do MakeHuman, CC0): textura com transparência
// cortada por pixel, cor do personagem no vértice e brilho esticado ao longo do fio.
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.42;
uniform float base_rough = 0.50;
uniform float base_spec = 0.30;
uniform float aniso = 0.55;
instance uniform float soak = 0.0;
uniform float fio_molha = 1.0;
uniform float fio_esc = 1.0;    // cartões com pouca largura de textura por mecha pedem fios mais juntos
uniform float fio_k = 1.0;      // 0 onde o fio da textura não corre na vertical (tranças)

uniform sampler2D solto_tex : filter_nearest, repeat_disable, hint_default_black;
uniform int solto_linhas = 1;
uniform float solto_on = 0.0;
varying vec2 tuv;
float ruido1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(fract(sin(i * 12.9898) * 43758.5453), fract(sin((i + 1.0) * 12.9898) * 43758.5453), f);
}
void vertex() {
	if (solto_on > 0.5) {
		// forma calculada pela física (Vento), já no espaço do corpo
		ivec2 sc = ivec2(VERTEX_ID % 128, VERTEX_ID / 128);
		VERTEX = texelFetch(solto_tex, sc, 0).xyz;
		NORMAL = texelFetch(solto_tex, sc + ivec2(0, solto_linhas), 0).xyz;
	}
	tuv = UV2;
}

void fragment() {
	vec4 t = texture(tex, tuv);
	// a textura é cinza normalizado (média 160): a cor vem do personagem
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// fios: cada um pega a luz num ângulo um pouco diferente, com mechas mais claras de sol
	float fx = tuv.x * fio_esc;
	float fio = ruido1(fx * 620.0);
	float mecha = ruido1(fx * 38.0 + 3.7) * 0.40 + ruido1(fx * 97.0) * 0.35 + ruido1(fx * 230.0) * 0.25;
	float perto = clamp(1.4 - fwidth(fx) * 620.0, 0.0, 1.0) * fio_k;
	mecha = mix(0.5, mecha, fio_k);
	tint = mix(vec3(dot(tint, vec3(0.30, 0.59, 0.11))), tint, 0.84);
	ALBEDO = max(tint, vec3(0.008, 0.006, 0.005)) * mix(vec3(1.0), t.rgb / 0.351, 0.55) * mix(1.0, 0.74 + 0.52 * fio, perto) * mix(0.52, 1.42, smoothstep(0.12, 0.88, mecha));
	if (t.a >= alpha_cut || t.a < 0.03) {
		discard;
	}
	ALPHA = t.a / alpha_cut * 0.85;
	// direção do fio pela derivada da coordenada v da textura
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec2 dux = dFdx(tuv);
	vec2 duy = dFdy(tuv);
	vec3 strand = dpx * duy.x - dpy * dux.x;
	if (dot(strand, strand) > 1e-14) {
		vec3 tg = normalize(strand - NORMAL * dot(strand, NORMAL));
		vec3 lado = cross(NORMAL, tg);
		NORMAL = normalize(NORMAL + lado * ((fio - 0.5) * 0.45 * perto + (mecha - 0.5) * 0.55));
		tg = normalize(tg - NORMAL * dot(tg, NORMAL));
		TANGENT = tg;
		BINORMAL = normalize(cross(NORMAL, tg));
		ANISOTROPY = aniso;
	}
	// encharcado: escurece, gruda em mechas e brilha
	float enx = soak * fio_molha;
	ALBEDO *= mix(1.0, 0.45, enx);
	ROUGHNESS = mix(base_rough, 0.33, enx);
	// a mecha afina na ponta e de longe vira um borrão: ali o brilho some em vez de virar pó branco
	SPECULAR = mix(base_spec, 0.40, enx) * mix(0.25, 1.0, perto) * smoothstep(1.0, 0.55, tuv.y);
	// raiz um pouco mais escura que as pontas (oclusão entre os fios)
	// a luz que atravessa já é multiplicada pelo albedo: com cor aqui o topo do cabelo ficava laranja
	BACKLIGHT = vec3(0.34);
	AO = mix(0.55, 1.0, t.a);
	AO_LIGHT_AFFECT = 0.4;
}
