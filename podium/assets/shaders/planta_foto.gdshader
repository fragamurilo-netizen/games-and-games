shader_type spatial;
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage;
// Árvore escaneada vista de 8 lados e 2 alturas (tools/impostor_bake.gd). O quadro gira para a câmera; a vista mais próxima
// aparece, com passagem curta para a vizinha, a luz usa a normal da foto e a sombra é a silhueta vista do sol.
#include "vento.gdshaderinc"
uniform sampler2D cor : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nor : filter_linear_mipmap, repeat_disable;
uniform float quadro = 6.0;            // lado do quadro, em metros da malha original
uniform float alt = 4.5;               // altura da árvore na mesma medida
uniform vec3 tinta = vec3(1.0);
uniform float lado = 512.0;            // pixels de uma vista
const float E0 = 0.10472;              // 6 graus
const float E1 = 0.66323;              // 38 graus
varying vec2 q;                        // posição no quadro, de -0,5 a 0,5
varying float setor;
varying float elev;
varying float tom;
varying float fuga;
uniform vec3 sol_dir = vec3(0.0, 1.0, 0.0);       // para onde fica o sol da cena
varying vec3 dir;
varying vec3 lad;
varying vec3 cim;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	bool sol = PROJECTION_MATRIX[3][3] > 0.5;
	vec3 meio = o + vec3(0.0, 0.5 * alt * sy, 0.0);
	dir = sol ? INV_VIEW_MATRIX[2].xyz : normalize(INV_VIEW_MATRIX[3].xyz - meio);
	lad = normalize(cross(vec3(0.0, 1.0, 0.0), dir) + vec3(1e-5, 0.0, 0.0));
	elev = clamp(asin(clamp(dir.y, -1.0, 1.0)), 0.0, 1.05);
	vec3 plano = normalize(cross(lad, vec3(0.0, 1.0, 0.0)));       // para a câmera, na horizontal
	if (dot(plano, dir) < 0.0) { plano = -plano; }
	vec3 de = plano * cos(elev) + vec3(0.0, sin(elev), 0.0);
	cim = cross(de, lad);
	if (cim.y < 0.0) { cim = -cim; }
	vec3 local = vec3(dot(plano, MODEL_MATRIX[0].xyz) / sx, 0.0, dot(plano, MODEL_MATRIX[2].xyz) / length(MODEL_MATRIX[2].xyz));
	setor = mod(atan(local.x, local.z) / TAU * 8.0 + 8.0, 8.0);
	q = vec2(UV.x - 0.5, 0.5 - UV.y);
	vec3 p = o + vec3(0.0, 0.5 * quadro * sy, 0.0) + lad * q.x * quadro * sx + cim * q.y * quadro * sy;
	float h = max(p.y - o.y, 0.0);
	p.xz += balanco(vec3(0.0, h, 0.0), o);
	fuga = 0.62 * quadro * sx;
	VERTEX = p;
	NORMAL = de;
	dir = de;
	tom = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5);
}
vec2 casa(vec2 u, float col, float lin) {
	return (vec2(col, lin) + clamp(u, vec2(0.004), vec2(0.996))) / vec2(8.0, 2.0);
}
vec4 vista(float col, float lin, out vec3 nn) {
	float ce = cos(lin < 0.5 ? E0 : E1) / cos(elev);
	vec2 c = casa(vec2(0.5 + q.x, 0.5 - q.y * ce), col, lin);
	nn = textureLod(nor, c, 0.0).rgb * 2.0 - 1.0;
	vec4 t = textureGrad(cor, c, dFdx(q) * vec2(0.075, -0.30), dFdy(q) * vec2(0.075, -0.30));
	t.rgb *= t.a;
	return t;
}
void fragment() {
	float c0 = floor(setor);
	float f = setor - c0;
	float c1 = mod(c0 + 1.0, 8.0);
	float w = smoothstep(0.40, 0.60, f);       // passagem curta: duas vistas sobrepostas dobram o tronco
	float ve = smoothstep(0.30, 0.70, (elev - E0) / (E1 - E0));
	vec3 n0; vec3 n1; vec3 n2; vec3 n3;
	vec4 t = vec4(0.0);
	vec3 n = vec3(0.0);
	if (ve < 0.999) {
		t += (vista(c0, 0.0, n0) * (1.0 - w) + vista(c1, 0.0, n1) * w) * (1.0 - ve);
		n += mix(n0, n1, w) * (1.0 - ve);
	}
	if (ve > 0.001) {
		t += (vista(c0, 1.0, n2) * (1.0 - w) + vista(c1, 1.0, n3) * w) * ve;
		n += mix(n2, n3, w) * ve;
	}
	vec2 px = vec2(length(vec2(dFdx(q.x), dFdy(q.x))), length(vec2(dFdx(q.y), dFdy(q.y)))) * lado;
	float nivel = max(0.0, log2(max(max(px.x, px.y), 1e-4)));
	ALPHA = clamp(t.a * (1.0 + nivel * 0.35), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.36;
	ALPHA_ANTIALIASING_EDGE = 0.5;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	vec3 c = t.rgb / max(t.a, 0.02) * tinta;
	float brilho = dot(c, vec3(0.25, 0.65, 0.10));
	float folha = smoothstep(0.02, 0.14, (c.g - c.r) / max(c.g, 0.001));
	c *= pow(clamp(brilho / 0.055, 0.15, 3.0), 0.45);                     // o vão entre as folhas é fundo; a foto o clareava
	c = mix(vec3(brilho) * vec3(1.02, 0.96, 0.88), c, mix(0.45, 1.0, folha));      // casca acinzentada
	c *= mix(vec3(0.86, 0.95, 0.88), vec3(1.08, 1.02, 0.94), tom);
	// normal da foto, amansada pela forma redonda da copa: a folha solta não vira ruído de luz
	vec3 bola = normalize(vec3(q.x * 2.1, (q.y - 0.12) * 1.9, 0.62));
	n = normalize(mix(normalize(n + vec3(0.0, 0.0, 0.001)), bola, 0.38));
	// milhares de folhas em todas as direções: a copa recebe o sol de lado quase como de frente
	vec3 nw = normalize(lad * n.x + cim * n.y + dir * n.z) + sol_dir * 0.32 + vec3(0.0, 0.22, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = c;
	// o quadro da câmera cruza o quadro visto do sol: a consulta da sombra sai da copa, e só os vizinhos escurecem a árvore
	LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(sol_dir, 0.0)).xyz * fuga;
	ROUGHNESS = 0.72;
	SPECULAR = 0.22;
	BACKLIGHT = c * vec3(0.34, 0.46, 0.16) * folha;
}
