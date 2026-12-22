shader_type spatial;
// Capim denso em volta da câmera (GrassField). A malha traz só o fio de cada folha; a largura é
// aberta aqui, de lado para a câmera e nunca menor que um pixel, para a folha fina não piscar.
// COLOR: r tom da folha, g lado, b direção do lado, a altura ao longo da folha.
// INSTANCE_CUSTOM: rgb tom do chão naquele ponto (linear), a sorteio da touceira.
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;

global uniform float cv_wet;
global uniform vec4 cv_breeze;
global uniform float cv_wind;
uniform vec3 view_center;
uniform float reach = 28.0;
uniform float blade_width = 0.0075;

varying vec3 leaf_normal;
varying flat vec3 tone;
varying float along;
varying flat float edge;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = INSTANCE_CUSTOM.a;
	float t = COLOR.a;
	// Cada touceira some a uma distância um pouco diferente: a borda se desmancha.
	float far = distance(root.xz, view_center.xz) / max(reach, 0.1);
	float grown = 1.0 - smoothstep(0.62 + 0.26 * seed, 0.74 + 0.26 * seed, far);
	vec3 offset = (VERTEX - root) * grown;
	// a mesma frente de vento do chão e do capim alto (grass_blade.gdshader)
	float phase = cv_breeze.z * 0.50 - dot(root.xz, cv_breeze.xy) * 0.50;
	float flutter = sin(phase * 2.0 + COLOR.r * TAU + seed * 5.0);
	float gust = 0.70 + 0.25 * sin(phase) + 0.14 * flutter;
	float bend = clamp(cv_wind * 0.035, 0.0, 0.61) * gust * t * t;
	vec2 wind = cv_breeze.xy * bend;
	offset.xz += wind * offset.y;
	offset.y *= 1.0 - 0.5 * bend * bend - 0.09 * cv_wet * t;
	vec3 p = root + offset;
	// largura: metade virada para a câmera, metade na direção própria da folha
	bool ortho = PROJECTION_MATRIX[3].w > 0.5;
	float depth = ortho ? 1.0 : max(0.1, -(VIEW_MATRIX * vec4(p, 1.0)).z);
	float pixel = 2.0 * depth / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1].y));
	float ang = COLOR.b * TAU + seed * 6.0;
	vec3 own = vec3(cos(ang), 0.0, sin(ang));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	own *= sign(dot(own, right) + 0.0001);
	vec3 across = normalize(own + right * 1.1);
	float wide = max(blade_width * (0.75 + 0.5 * COLOR.r) * (ortho ? 1.7 : mix(1.0, 2.1, smoothstep(5.0, 18.0, depth))), pixel * 0.95) * (1.0 - 0.55 * t * t);
	VERTEX = p + across * (COLOR.g - 0.5) * wide * step(0.001, grown);
	vec3 n = normalize(NORMAL + across * (COLOR.g - 0.5) * 0.7 + vec3(wind.x, 0.0, wind.y));
	leaf_normal = mat3(VIEW_MATRIX) * n;
	along = t;
	edge = smoothstep(0.35, 0.95, far);
	// algumas folhas já viraram palha; as outras variam em volta do tom do chão
	vec3 straw = vec3(0.62, 0.47, 0.22);
	float k = fract(COLOR.r * 7.3 + seed * 3.1);
	tone = INSTANCE_CUSTOM.rgb * (0.80 + 0.45 * COLOR.r) * vec3(0.94 + 0.16 * k, 1.0, 1.06 - 0.22 * k);
	tone = mix(tone, straw * (0.7 + 0.4 * COLOR.r), step(0.93, k) * 0.7);
}

void fragment() {
	// o pé fica na sombra das vizinhas; a ponta pega sol e deixa a luz passar
	vec3 leaf = tone * mix(mix(0.50, 0.75, edge), mix(1.40, 0.95, edge), smoothstep(0.0, 0.85, along)) * vec3(0.94, 1.04, 0.90);
	leaf *= mix(vec3(1.0), vec3(0.75, 0.86, 0.81), cv_wet);
	NORMAL = normalize(leaf_normal);
	ALBEDO = leaf;
	// aspereza que o contorno reconhece como folha (ver outline.gdshader)
	ROUGHNESS = 70.0 / 127.0;
	SPECULAR = 0.14 + 0.35 * cv_wet * along;
	BACKLIGHT = leaf * (0.10 + 0.28 * along);
	AO = mix(0.55, 1.0, smoothstep(0.0, 0.6, along));
	AO_LIGHT_AFFECT = 0.35;
}
