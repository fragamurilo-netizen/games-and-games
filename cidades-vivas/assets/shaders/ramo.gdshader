shader_type spatial;
// Ramos com folhas (copas, palmeiras, samambaias, bananeiras, flores). Cada carta mostra um ramo do
// atlas nat_folhas, desenhado folha por folha em tools/content/texturas_natureza.py; a cor vem da
// espécie. A luz usa a normal do volume da copa (vértice) com a inclinação de cada folha por cima.
// COLOR: r = variação de tom, g = luz dentro da copa, b = folha seca, a = quanto balança.
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap;

global uniform float cv_wet;
global uniform vec4 cv_breeze;
global uniform float cv_wind; // vento do clima em m/s (Weather), 0 a ~17
global uniform sampler2D nat_folhas : repeat_disable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_folhas_relevo : repeat_disable, filter_linear_mipmap;

uniform vec4 leaf_a : source_color = vec4(0.17, 0.31, 0.12, 1.0);
uniform vec4 leaf_b : source_color = vec4(0.43, 0.54, 0.18, 1.0);
uniform vec4 wood : source_color = vec4(0.36, 0.28, 0.21, 1.0);

// A linha de contorno (outline.gdshader) reconhece a folhagem por esta aspereza e não a risca.
const float LEAF_ROUGH = 70.0 / 127.0;

varying vec3 soft_normal;
varying float plant;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	plant = fract(dot(fract(root.xz * vec2(0.1371, 0.2153)), vec2(17.19, 7.61)));
	float wk = clamp(cv_wind / 6.0, 0.25, 3.2);
	// A fase é a integral da velocidade: a folha não salta quando a rajada muda.
	float t = TIME + cv_breeze.z * 0.1 - dot(wp.xz, cv_breeze.xy) * 0.18;
	float gust = 0.78 + 0.22 * sin(TIME * 0.7 - dot(wp.xz, cv_breeze.xy) * 0.09);
	vec3 lean = vec3(cv_breeze.x, 0.0, cv_breeze.y) * max(wk - 0.8, 0.0) * 0.12 * gust;
	// cada ramo treme no próprio tempo, por cima do balanço da árvore
	float ph = COLOR.r * 43.0 + plant * 9.0;
	vec3 shake = vec3(sin(t * 3.1 + ph), 0.7 * sin(t * 3.9 + ph * 1.7), cos(t * 2.7 + ph)) * 0.022;
	vec3 off = (vec3(sin(t) * 0.06, 0.0, cos(t * 0.8) * 0.05) * wk + lean + shake * wk) * COLOR.a;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	// O verso de uma folha não vira a luz da copa ao contrário.
	soft_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// Um mipmap abaixo do pedido conserva o vão entre as folhas; o TAA limpa a cintilação.
	vec4 leaf = texture(nat_folhas, UV, -1.2);
	vec2 q = fwidth(UV) * 2048.0;
	float lod = clamp(log2(max(q.x, q.y)), 0.0, 6.0);
	// O recorte afrouxa um pouco ao longe para a copa não ralear.
	if (leaf.a < 0.50 - 0.035 * lod) {
		discard;
	}
	vec3 rel = texture(nat_folhas_relevo, UV).rgb;
	vec2 tilt = (rel.rg * 2.0 - 1.0) * (1.0 - smoothstep(1.5, 4.0, lod));
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	float det = ux.x * uy.y - ux.y * uy.x;
	vec3 T = (dx * uy.y - dy * ux.y) * sign(det);
	vec3 B = (dy * ux.x - dx * uy.x) * sign(det);
	vec3 n = normalize(soft_normal);
	n = normalize(n + (T / max(length(T), 1e-7) * tilt.x + B / max(length(B), 1e-7) * tilt.y) * 0.75);

	float tone = leaf.r + (COLOR.r - 0.5) * 0.38 + (plant - 0.5) * 0.22;
	vec3 col = mix(leaf_a.rgb, leaf_b.rgb, clamp(tone, 0.0, 1.0));
	col *= mix(vec3(0.92, 1.0, 1.03), vec3(1.10, 1.0, 0.84), plant);
	col = mix(col, dot(leaf_b.rgb, vec3(0.45)) * vec3(1.25, 0.82, 0.40), COLOR.b);
	float is_leaf = smoothstep(0.35, 0.65, leaf.b);
	col = mix(wood.rgb, col, is_leaf);
	float light = leaf.g * 1.18 * COLOR.g;
	col *= light;
	NORMAL = n;
	ALBEDO = col * (1.0 - cv_wet * 0.12);
	ROUGHNESS = LEAF_ROUGH;
	SPECULAR = 0.10 + 0.30 * cv_wet;
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = col * vec3(0.62, 0.66, 0.30) * rel.b * is_leaf;
}
