shader_type spatial;
// Pós-processo de "maquete": linha fina e escura nas quinas e silhuetas (profundidade e normal),
// leve vinheta. Fica num quadrado colado na câmera (ver CameraRig). Não lê a cor da tela: só
// desenha a linha por cima (com transparência), para não apagar água, vidro e outros transparentes.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

global uniform float cv_night;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform float strength = 0.45;
uniform float depth_k = 0.06;
uniform float normal_k = 0.45;
uniform vec3 line_color = vec3(0.06, 0.05, 0.08);
uniform float vignette = 0.22;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin(vec2 uv, mat4 ip) {
	float d = texture(depth_tex, uv).r;
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 nrm(vec2 uv) {
	return texture(normal_tex, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float d0 = lin(uv, INV_PROJECTION_MATRIX);
	vec3 n0 = nrm(uv);
	float de = 0.0;
	float ne = 0.0;
	vec2 offs[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
	for (int i = 0; i < 4; i++) {
		float d = lin(uv + offs[i], INV_PROJECTION_MATRIX);
		de += max(d - d0, 0.0);
		ne += 1.0 - clamp(dot(n0, nrm(uv + offs[i])), 0.0, 1.0);
	}
	float edge_d = smoothstep(depth_k * 0.5, depth_k * 2.0, de / max(d0 * 0.02, 0.5));
	float edge_n = smoothstep(normal_k * 0.6, normal_k * 1.6, ne);
	float edge = clamp(max(edge_d, edge_n), 0.0, 1.0);
	vec2 c = uv - 0.5;
	float vig = clamp(vignette * dot(c, c) * 1.6, 0.0, 1.0);
	// À noite a cena inteira fica perto de 0.02 de brilho: a cor fixa da linha (0.06) ficava MAIS
	// clara que o fundo e virava contorno claro (prédios e fios parecendo arame). A linha escurece
	// junto com a noite e fica mais fraca, para continuar sempre abaixo do brilho em volta.
	vec3 lc = line_color * mix(1.0, 0.1, cv_night);
	float a_line = edge * strength * mix(1.0, 0.6, cv_night);
	float a = 1.0 - (1.0 - a_line) * (1.0 - vig);
	ALBEDO = mix(vec3(0.0), lc, a_line / max(a, 0.001));
	ALPHA = a;
}
