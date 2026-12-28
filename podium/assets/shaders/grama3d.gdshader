shader_type spatial;
global uniform float stadium_rain;
render_mode cull_disabled;
// Grama 3D em cascas: a malha do piso desenhada várias vezes, cada vez mais alta, e em cada camada só sobra o miolo
// das lâminas que chegam até ali. Perto da câmera viram tufos de verdade; longe, somem e fica a textura do piso.
// Também pinta as linhas: a mesma grama, com tinta (uniform tinta), nasce em cima da malha da linha.
#include "grama.gdshaderinc"
#include "turf_pressure.gdshaderinc"
uniform float camadas = 6.0;
uniform bool flat_patch = false;
uniform float base_dy = 0.0;          // linhas: a malha fica um tico acima do gramado
uniform vec4 tinta : source_color = vec4(0.0);
uniform float vento = 1.0;
uniform float geometry_radius = 0.0;
uniform float longe = 1.0;            // 1 = tufos grossos também à meia distância (qualidade alta)
uniform sampler2D mascara : filter_linear, repeat_disable, hint_default_white;
uniform vec4 masc_r = vec4(0.0, 0.0, 0.0, 0.0);   // origem x, z e 1 / tamanho da máscara
varying vec3 wp;
varying float lay;
void vertex() {
	lay = (float(INSTANCE_ID) + 1.0) / camadas;
	VERTEX += NORMAL * (alt * lay + base_dy);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Em plano horizontal, a área coberta por um pixel é proporcional
	// a altura² / inclinação³. O raio mais vertical limita a menor
	// pegada possível na imagem. Rejeitar a camada inteira antes da
	// rasterização se nem ali uma folha puder chegar até ela.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (flat_patch && PROJECTION_MATRIX[3][3] == 0.0 &&
		abs(MODEL_MATRIX[0].y) + abs(MODEL_MATRIX[2].y) < 0.000001) {
		vec2 span = abs(1.0 / vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]));
		vec2 tilt = abs(vec2(INV_VIEW_MATRIX[0].y, INV_VIEW_MATRIX[1].y));
		float k = abs(INV_VIEW_MATRIX[2].y) + dot(tilt, span * (1.01 + abs(PROJECTION_MATRIX[2].xy)));
		float height = abs(CAMERA_POSITION_WORLD.y - wp.y);
		float area = 4.0 * height * height * span.x * span.y / (VIEWPORT_SIZE.x * VIEWPORT_SIZE.y * k * k * k);
		float bound = 0.90 * sqrt(2.0 * area);
		if (lay > max(turf_vis(bound, cel), longe * turf_vis(bound, 4.0 * cel))) {
			POSITION = vec4(3.0, 3.0, 0.0, 1.0);
		}
	}
}
// Uma lâmina por célula: devolve a altura relativa do ponto dentro dela (0 raiz, 1 ponta) ou -1 se está fora.
// Cada lâmina tem largura própria e é achatada (folha, não fio), virada para um lado sorteado; afina para a ponta e
// se curva cada vez mais perto dela, sem sair da célula.
float blade1(vec2 q, float top, out float tone) {
	vec2 id = floor(q);
	vec2 f = fract(q) - 0.5;
	float r1 = h(id);
	float r2 = h(id + 17.3);
	float r3 = h(id + 41.7);
	float r4 = h(id + 63.1);
	tone = r2;
	float hb = mix(0.4, 1.0, r1) * top;
	if (lay > hb) { return -1.0; }
	float tt = lay / hb;
	vec2 cv = (vec2(h(id + 5.1), h(id + 9.7)) - 0.5) * (0.30 * tt + 0.42 * tt * tt);
	vec2 d = f - (vec2(r2, r3) - 0.5) * 0.36 - cv;
	float ang = r4 * 3.1416;
	vec2 ax = vec2(cos(ang), sin(ang));
	vec2 e = vec2(dot(d, ax), dot(d, vec2(-ax.y, ax.x)));
	float w = mix(0.14, 0.27, h(id + 77.7)) * mix(1.0, 0.18, tt);
	float th = w * mix(0.45, 0.7, r1);
	return (e.x * e.x) / (w * w) + (e.y * e.y) / (th * th) > 1.0 ? -1.0 : tt;
}
// Três grades giradas e de tamanhos diferentes, para o gramado não mostrar fileiras.
float blade(vec2 q, float top, out float tone) {
	float t = blade1(q, top, tone);
	if (t < 0.0) { t = blade1(mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * q * 0.83 + 7.3, top, tone); }
	if (t < 0.0) { t = blade1(mat2(vec2(0.33, 0.94), vec2(-0.94, 0.33)) * q * 1.21 + 3.1, top * 0.9, tone); }
	return t;
}
void fragment() {
	vec2 p = wp.xz;
	float px = length(fwidth(p));
	float st = turf_stripe(p);
	if (p.x > furo.x && p.x < furo.z && p.y > furo.y && p.y < furo.w) { discard; }
	float v1 = turf_vis(px, cel);
	float v2 = turf_vis(px, cel * 4.0) * longe;
	v2 *= 1.0 - 0.5 * v1;
	if (lay > max(v1, v2)) { discard; }
	float wear = turf_wear(p);
	float top = 1.0 - 0.8 * wear;
	vec2 dist_eye = p - CAMERA_POSITION_WORLD.xz;
	if (dot(dist_eye,dist_eye) < 49.0) {
		top *= 1.0 - 0.83 * flattening(p);
		if (geometry_radius > 0.0) { top *= mix(0.30, 1.0, smoothstep(0.37, 0.91, length(wp - CAMERA_POSITION_WORLD) / geometry_radius)); }
	}
	if (masc_r.z > 0.0) { top *= texture(mascara, (p - masc_r.xy) * masc_r.zw).r; }
	if (lay > top * max(v1, v2)) { discard; }
	// vento: rajadas que atravessam o campo e um tremor fino; a ponta anda mais que a raiz
	float gust = 0.5 + 0.5 * sin(dot(p, vec2(0.13, 0.09)) - TIME * 1.2);
	vec2 wd = vec2(0.8, 0.6) * (0.2 + 0.8 * gust * gust) + 0.25 * vec2(sin(TIME * 2.3 + p.x * 1.7), cos(TIME * 1.9 + p.y * 1.3));
	vec2 bend = (wd * vento * 0.55 + dir * (st - 0.5) * 0.5) * alt * lay * lay;
	float tone;
	float tt = -1.0;
	if (lay <= top * v1) { tt = blade((p - bend) / cel, top * v1, tone); }
	float cell = cel;
	if (tt < 0.0 && lay <= top * v2) {
		cell *= 4.0;
		tt = blade((p - bend) / cell + 31.0, top * v2, tone);
	}
	if (tt < 0.0) { discard; }
	// A folha afina perto da ponta. Se ela projeta só uma fração de
	// pixel, integra sua cor com a relva abaixo em vez de acender o
	// pixel inteiro. A inclinação e a resposta à chuva seguem a cobertura.
	float coverage = min(1.0, cell * mix(0.32, 0.085, tt) / max(px, 0.00001));
	vec3 grass = turf_col(p, st, wear, 0.0, resolved_detail(px, 14.0), px) * turf_lean(p, st, CAMERA_POSITION_WORLD.xz);
	vec3 c = grass * (0.50 + 0.85 * tt) * (0.80 + 0.40 * tone);
	// cor por lâmina: umas mais amareladas, outras azuladas; a ponta clareia; uma ou outra seca
	c *= mix(vec3(1.10, 1.04, 0.80), vec3(0.88, 1.0, 1.06), fract(tone * 7.31));
	c = mix(c, c * vec3(1.12, 1.06, 0.78), 0.3 * tt * tone);
	c = mix(c, vec3(0.35, 0.33, 0.11) * (0.7 + 0.3 * tt), step(0.965, fract(tone * 13.7)) * 0.34);
	if (kind == 9) { c *= 1.0 + 0.18 * gust * tt; }
	c = mix(grass, c, coverage);
	if (tinta.a > 0.0) { c = mix(c, tinta.rgb * (0.86 + 0.28 * (tt - 0.5) * coverage), tinta.a * 0.93); }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	// As lâminas inclinam a normal seguindo a direção de corte e a rajada.
	vec2 lean = dir*(st-0.5)*0.27 + wd*0.055 + (vec2(fract(tone*39.8),fract(tone*14.6))-0.5)*0.27;
	vec3 tip_normal = normalize(vec3(lean.x,1.0,lean.y));
	NORMAL = normalize(mix(NORMAL,mat3(VIEW_MATRIX)*tip_normal,(0.24+0.64*tt)*coverage));
	BACKLIGHT = c * (0.11+tt*0.24) * coverage;
	AO = 1.0 - 0.31 * (1.0 - tt) * coverage;
	float sheen = stadium_rain * (0.78 + 0.44 * (tt - 0.5) * coverage);
	ALBEDO = c * (1.0 - 0.19 * sheen);
	ROUGHNESS = 0.82 - 0.55 * sheen;
	SPECULAR = 0.16 + 0.42 * sheen;
}
