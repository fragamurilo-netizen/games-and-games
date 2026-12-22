shader_type spatial;
// Folhas inteiras, com os dois lados iluminados pela mesma normal da touceira.
// A silhueta vem da malha, sem transparência nem recortes de copa.
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;

global uniform float cv_wet;
global uniform vec4 cv_breeze;
global uniform float cv_wind;
uniform vec4 leaf_a : source_color;
uniform vec4 leaf_b : source_color;

varying vec3 leaf_normal;
varying float tone;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 offset = VERTEX - root;
	// A câmera ortográfica pode estar a 90 m mesmo no zoom próximo.
	// Fazer a transição pelo tamanho projetado também atende às fotos em perspectiva.
	float depth = PROJECTION_MATRIX[3].w > 0.5 ? 1.0 : max(0.1, -(VIEW_MATRIX * vec4(root, 1.0)).z);
	float pixels = 0.5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1].y) * length(MODEL_MATRIX[0].xyz) / depth;
	float visibility = smoothstep(3.0, 12.0, pixels);
	float seed = fract(dot(fract(root.xz * vec2(0.137, 0.215)), vec2(17.19, 7.61)));
	// A mesma malha assume perfis mais abertos ou mais eretos. Nas
	// encostas, o pé de cada broto segue o plano do terreno da instância.
	float sprout = step(0.25, COLOR.b) * (1.0 - step(0.75, COLOR.b));
	float spread = mix(1.38 - 0.32 * seed, 1.0, sprout);
	offset.xz *= spread;
	offset.y *= mix(0.76 + 0.31 * seed + 0.13 * COLOR.r, 1.0, sprout);
	// A mesma frente de vento atravessa o chão e as folhas altas. O peso
	// quadrático deixa a raiz imóvel e acumula a curvatura perto da ponta.
	float phase = cv_breeze.z * 0.50 - dot(root.xz, cv_breeze.xy) * 0.50;
	float flutter = sin(phase * 2.0 + COLOR.r * TAU + seed * 3.0);
	float gust = 0.70 + 0.25 * sin(phase) + 0.12 * flutter;
	float bend = clamp(cv_wind * 0.035, 0.0, 0.61) * gust * COLOR.a;
	vec2 wind = cv_breeze.xy * bend;
	offset.xz += wind * offset.y;
	offset.y *= 1.0 - 0.5 * bend * bend - 0.07 * cv_wet * COLOR.a;
	float local_detail = mix(1.0, smoothstep(10.0, 26.0, pixels), sprout);
	VERTEX = root + offset * (visibility * local_detail);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 n = normalize(NORMAL + up * (0.62 + 0.2 * COLOR.a) + vec3(wind.x, 0.0, wind.y));
	leaf_normal = mat3(VIEW_MATRIX) * n;
	tone = COLOR.r * 0.28 + seed * 0.23 + COLOR.g * 0.16;
}

void fragment() {
	// Nervura central, base na sombra das vizinhas, pontas secas e espigas.
	float u = abs(UV.x - 0.5) * 2.0;
	float vein = (1.0 - smoothstep(0.0, 0.22, u)) * (1.0 - smoothstep(0.12, 0.7, fwidth(UV.x)));
	float tip = smoothstep(0.02, 0.98, UV.y);
	vec3 leaf = mix(leaf_a.rgb, leaf_b.rgb, clamp(tone + tip * 0.62 - 0.22, 0.0, 1.0));
	float straw = max(step(0.75, COLOR.b) * smoothstep(0.61, 0.79, UV.y), smoothstep(0.81, 1.12, COLOR.g * tip));
	leaf = mix(leaf, vec3(0.74, 0.55, 0.26), straw * 0.82);
	leaf *= (0.44 + 0.67 * smoothstep(0.0, 0.75, UV.y)) * (1.0 + 0.16 * vein - 0.07 * u);
	NORMAL = normalize(leaf_normal);
	ALBEDO = leaf * mix(vec3(1.0), vec3(0.75, 0.86, 0.81), cv_wet);
	// aspereza que o contorno reconhece como folha (ver outline.gdshader)
	ROUGHNESS = 70.0 / 127.0;
	SPECULAR = 0.18 + 0.35 * cv_wet * tip;
	BACKLIGHT = leaf * (0.14 + 0.21 * tip);
}
