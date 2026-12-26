shader_type spatial;
// Pós-processo de "maquete": linha fina e escura nas quinas e silhuetas (profundidade e normal),
// leve vinheta. Fica num quadrado colado na câmera (ver CameraRig). Não lê a cor da tela: só
// desenha a linha por cima (com transparência), para não apagar água, vidro e outros transparentes.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

global uniform float cv_night;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
// RGB em luz linear, W é a fração máxima de névoa.
uniform vec4 haze = vec4(0.0);
uniform vec4 reach = vec4(40.0, 120.0, 0.0, 0.0);
uniform float strength = 0.53;
uniform float depth_k = 0.06;
uniform float normal_k = 0.45;
uniform vec3 line_color = vec3(0.024, 0.031, 0.049);
uniform float vignette = 0.105;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin(vec2 uv, mat4 ip) {
	float d = texture(depth_tex, uv).r;
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

// Folha, ramo e capim saem sempre com a mesma aspereza (70/127). O desenho deles já tem borda;
// riscar cada folha deixaria a copa e o gramado com cara de gibi.
float leafy(vec2 uv) {
	return 1.0 - step(0.0035, abs(texture(normal_tex, uv).w - 70.0 / 127.0));
}

vec3 nrm(vec2 uv) {
	return texture(normal_tex, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float depth = texture(depth_tex, uv).r;
	vec4 local = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, depth, 1.0);
	local /= local.w;
	float d0 = -local.z;
	vec3 n0 = nrm(uv);
	float de = 0.0;
	float ne = 0.0;
	vec2 offs[4] = vec2[](vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y));
	for (int i = 0; i < 4; i++) {
		float d = lin(uv + offs[i], INV_PROJECTION_MATRIX);
		de = max(de, d - d0);
		ne += 1.0 - clamp(dot(n0, nrm(uv + offs[i])), 0.0, 1.0);
	}
	// Desconta a inclinação do próprio piso, também com zoom distante.
	float span = 2.0 * px.y / PROJECTION_MATRIX[1][1];
	float scale = PROJECTION_MATRIX[3][3] > 0.5 ? max(span * 2.5, depth_k) : depth_k * max(d0 * 0.02, 0.5);
	float edge_d = smoothstep(0.65 * scale, 2.1 * scale, de);
	float edge_n = smoothstep(normal_k * 0.6, normal_k * 1.6, ne);
	float edge = clamp(max(edge_d, edge_n), 0.0, 1.0);
	float leaves = leafy(uv);
	for (int i = 0; i < 4; i++) {
		leaves = max(leaves, leafy(uv + offs[i]));
	}
	edge *= 1.0 - 0.92 * leaves;
	vec2 c = uv - 0.5;
	float vig = clamp(vignette * dot(c, c) * 1.6, 0.0, 1.0);
	// À noite a cena inteira fica perto de 0.02 de brilho: a cor fixa da linha (0.06) ficava MAIS
	// clara que o fundo e virava contorno claro (prédios e fios parecendo arame). A linha escurece
	// junto com a noite e fica mais fraca, para continuar sempre abaixo do brilho em volta.
	vec3 lc = line_color * mix(1.0, 0.1, cv_night);
	float a_line = edge * strength * mix(1.0, 0.6, cv_night);
	float a = 1.0 - (1.0 - a_line) * (1.0 - vig);
	// A névoa usa uma só profundidade por pixel. A faixa pintada e a
	// pista sob ela recebem a mesma cor, mesmo se mudarem os triângulos.
	float fog_mix = 0.0;
	if (haze.w > 0.0 && PROJECTION_MATRIX[3][3] > 0.5 && depth > 0.0) {
		float z = smoothstep(reach.x, reach.y, d0);
		fog_mix = z * z * haze.w;
		if (reach.w > 0.0) {
			float height = (INV_VIEW_MATRIX * local).y;
			float low = max(0.0, reach.z - height) * reach.w;
			fog_mix = max(fog_mix, (1.0 - exp(-low)) * 0.68);
		}
	}
	float opacity = mix(a, 1.0, fog_mix);
	ALBEDO = mix(lc * a_line, haze.rgb, fog_mix) / max(opacity, 0.00001);
	ALPHA = opacity;
}
