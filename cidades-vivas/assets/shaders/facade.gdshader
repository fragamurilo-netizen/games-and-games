shader_type spatial;
// Fachadas dos prédios gerados do mapa: reboco com janelas (com grade, cortina e luz acesa à
// noite), tijolo baiano aparente, pele de vidro, loja com vitrine e letreiro, galpão de metal,
// madeira, enxaimel, concreto com faixas de janela, pedra; telhados de laje, telha cerâmica e
// zinco; contêiner, piscina, gramado e arquibancada.
// COLOR = cor da parede (alfa = largura da face / 100); UV = metros (ao longo, altura);
// UV2 = (estilo [+32 se for a frente, +64 se não some com o prédio montado], altura do andar × 10 + semente).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_night;
global uniform float cv_lamp_sensor;
global uniform vec3 cv_window_lights;
global uniform float cv_wet;
// prédios do mapa trocados pela versão com interior (InteriorStreamer): até 8 caixas por vez,
// a = (centro x, centro z, cos rot, sen rot), b = (meia largura, meia fundura, chão, 0)
global uniform vec4 cv_hide_a0;
global uniform vec4 cv_hide_b0;
global uniform vec4 cv_hide_a1;
global uniform vec4 cv_hide_b1;
global uniform vec4 cv_hide_a2;
global uniform vec4 cv_hide_b2;
global uniform vec4 cv_hide_a3;
global uniform vec4 cv_hide_b3;
global uniform vec4 cv_hide_a4;
global uniform vec4 cv_hide_b4;
global uniform vec4 cv_hide_a5;
global uniform vec4 cv_hide_b5;
global uniform vec4 cv_hide_a6;
global uniform vec4 cv_hide_b6;
global uniform vec4 cv_hide_a7;
global uniform vec4 cv_hide_b7;

#include "res://assets/shaders/masonry.gdshaderinc"
#include "res://assets/shaders/regional.gdshaderinc"

varying vec3 wpos;
varying vec4 vcol;
// Estilo e semente iguais na face inteira. Interpolada em perspectiva, a semente tremia na
// última casa e o sorteio da cortina mudava a cada pixel: a vidraça chiava.
varying flat vec2 face;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
float box2(vec2 p, vec2 lo, vec2 hi) {
	vec2 a = step(lo, p) * step(p, hi);
	return a.x * a.y;
}

// Distância ao eixo de uma peça em metros. Suaviza quinas e conserva
// a área da peça quando ela ocupa uma fração de pixel.
float stripe(float d, float radius, float px) {
	return clamp((radius + 0.5 * px - abs(d)) / px, 0.0, min(1.0, 2.0 * radius / px));
}

// O vão é a unidade do enxaimel. Cada mão-francesa parte de um esteio
// e chega ao centro do peitoril. A entrada ocupa o vão térreo inteiro.
void timber(vec2 bay, vec2 span, float sill, float top, bool entry, float aa,
		float fine, inout vec3 color, inout float ao, inout float height) {
	float x = min(bay.x, span.x - bay.x);
	float y = min(bay.y, span.y - bay.y);
	float rail = sill - 0.08;
	float frame = min(min(x, y), abs(bay.y - top));
	float brace = 0.0;
	if (!entry) {
		frame = min(frame, abs(bay.y - rail));
		float slope = 2.0 * rail / span.x;
		float d = (x * slope - bay.y) * inversesqrt(1.0 + slope * slope);
		brace = stripe(d, 0.064, aa) * step(bay.y, rail);
	}
	float beam = max(stripe(frame, 0.088, aa), brace);
	float shade = 1.0 - smoothstep(0.04, 0.19 + aa, frame);
	vec3 wood = vec3(0.125, 0.064, 0.033) * (0.87 + 0.25 * fine);
	color = mix(color * (1.0 - 0.24 * shade), wood, beam);
	ao *= 1.0 - 0.41 * shade * (1.0 - beam);
	height += beam * 0.8;
}

// Tinta que solta em placas no quarteirão velho e mostra o reboco, com a borda levantada.
void peel(vec2 uv, float seed, float age, float aa, float fine, inout vec3 color, inout float height) {
	float near = 1.0 - smoothstep(0.05, 0.2, aa);
	float n = vnoise(uv * 1.1 + seed * 23.0) * 0.62 + vnoise(uv * 4.3 + seed * 41.0) * 0.26 + mix(0.5, vnoise(uv * 17.0), near) * 0.12;
	float edge = 0.80 - 0.17 * age - 0.05 * (1.0 - smoothstep(0.3, 1.6, uv.y));
	float soft = 0.006 + aa * 0.5;
	float bare = smoothstep(edge - soft, edge + soft, n) * smoothstep(0.35, 0.6, age);
	float lip = (1.0 - smoothstep(0.0, 0.02 + aa * 0.4, abs(n - edge))) * step(0.01, bare) * near;
	color = mix(color, vec3(0.265, 0.245, 0.21) * (0.8 + 0.4 * fine), bare * 0.9);
	color *= 1.0 - 0.35 * lip;
	height -= bare * 0.22 * near;
}

// Pichação: palavras de letras altas e retas, uma a cada trecho de 7 m sorteado.
void tag(vec2 uv, float len, float seed, float age, float aa, inout vec3 color) {
	float cell = floor(uv.x / 7.0);
	float pick = hash12(vec2(cell + seed * 53.0, 6.1));
	if (aa > 0.12 || pick > 0.42 * smoothstep(0.5, 0.8, age)) {
		return;
	}
	float low = 0.55 + 0.5 * fract(pick * 31.0);
	float tall = 0.75 + 0.45 * fract(pick * 57.0);
	float n = 4.0 + floor(fract(pick * 97.0) * 6.0);
	vec2 q = vec2((uv.x - cell * 7.0 - 0.7) / 0.42, (uv.y - low) / tall);
	q.x -= q.y * 0.12;
	float i = floor(q.x);
	if (i < 0.0 || i >= n || (cell + 1.0) * 7.0 > len || q.y < -0.1 || q.y > 1.1) {
		return;
	}
	vec2 f = vec2(fract(q.x), q.y);
	float k = hash12(vec2(i, cell) + seed * 71.0);
	float k2 = fract(k * 17.0);
	// cada letra junta duas hastes e uma ou duas travessas
	float d = abs(f.x - 0.2) * 0.42;
	d = min(d, k > 0.35 ? abs(f.x - 0.8) * 0.42 : abs(f.y - f.x) * 0.36);
	float cross_y = k2 > 0.5 ? 0.92 : 0.5;
	d = min(d, max(abs(f.y - cross_y) * tall, (abs(f.x - 0.5) - 0.34) * 0.42));
	if (k2 < 0.6) d = min(d, max(abs(f.y - 0.08 - 0.3 * k) * tall, (abs(f.x - 0.5) - 0.34) * 0.42));
	d = max(d, (abs(f.y - 0.5) - 0.5) * tall);
	float ink = 1.0 - smoothstep(0.020 - aa * 0.5, 0.026 + aa * 0.5, d);
	ink *= (0.75 + 0.25 * vnoise(uv * 30.0)) * (1.0 - smoothstep(0.05, 0.12, aa));
	color = mix(color, fract(pick * 7.0) > 0.8 ? vec3(0.23, 0.018, 0.014) : vec3(0.012, 0.012, 0.015), ink * 0.88);
}

// Condensadora na mão-francesa, ao lado da janela: grade redonda, sombra e a água que escorre.
void condenser(vec2 at, float aa, float fine, inout vec3 color, inout float ao, inout float rough, inout float height) {
	float drip = stripe(at.x - 0.12, 0.05, aa) * step(at.y, -0.27) * smoothstep(-1.5, -0.27, at.y);
	color = mix(color, color * vec3(0.52, 0.50, 0.43), drip * 0.75);
	float under = (1.0 - smoothstep(0.0, 0.30, -0.27 - at.y)) * step(at.y, -0.27) * (1.0 - smoothstep(0.33, 0.45, abs(at.x)));
	color *= 1.0 - 0.45 * under;
	ao *= 1.0 - 0.4 * under;
	vec2 e = vec2(0.39, 0.27) - abs(at);
	float body = clamp(0.5 + min(e.x, e.y) / aa, 0.0, 1.0);
	float r = length(at + vec2(0.10, 0.0));
	float near = 1.0 - smoothstep(0.012, 0.05, aa);
	float fan = 1.0 - smoothstep(0.205 - aa * 0.5, 0.205 + aa * 0.5, r);
	float rings = mix(0.45, 0.5 + 0.5 * cos(r * 210.0), near);
	vec3 shell = vec3(0.50, 0.485, 0.43) * (0.86 + 0.18 * fine);
	shell *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.02 + aa, min(e.x, e.y)));
	shell = mix(shell, mix(vec3(0.02), vec3(0.30, 0.29, 0.26), rings), fan);
	color = mix(color, shell, body);
	rough = mix(rough, 0.55, body);
	height = mix(height, 1.4 - 0.5 * fan + 0.3 * rings * fan, body);
}

bool hidden_by(vec4 a, vec4 b) {
	if (b.x <= 0.0 || wpos.y < b.z) return false;
	vec2 v = wpos.xz - a.xy;
	// local = rotação inversa (Basis(UP, rot)): x' = x·cos − z·sen, z' = x·sen + z·cos
	vec2 l = vec2(v.x * a.z - v.y * a.w, v.x * a.w + v.y * a.z);
	return abs(l.x) < b.x && abs(l.y) < b.y;
}

void vertex() {
	face = UV2;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// GeoBuf guarda a paleta hexadecimal sRGB em COLOR. A iluminação é linear.
	// Converter por vértice preserva no reboco a mesma tinta das peças de interior.
	vec3 c = COLOR.rgb;
	vcol = vec4(c * (c * (c * 0.305306 + 0.682171) + 0.012523), COLOR.a);
	// A largura vem de um canal de oito bits. Referenciar o vértice final
	// ao mesmo valor mantém o esteio da direita exatamente na quina.
	if ((int(UV2.x + 0.5) & 31) == 6 && UV.x > 0.0) {
		UV.x = COLOR.a * 100.0;
	}
}

void fragment() {
	// +64 no estilo: peça de fora (marquise, letreiro, mastro) que fica quando o prédio montado esconde a caixa
	bool keep = int(face.x + 0.5) >= 64;
	if (!keep && (hidden_by(cv_hide_a0, cv_hide_b0) || hidden_by(cv_hide_a1, cv_hide_b1) || hidden_by(cv_hide_a2, cv_hide_b2) || hidden_by(cv_hide_a3, cv_hide_b3) || hidden_by(cv_hide_a4, cv_hide_b4) || hidden_by(cv_hide_a5, cv_hide_b5) || hidden_by(cv_hide_a6, cv_hide_b6) || hidden_by(cv_hide_a7, cv_hide_b7))) {
		discard;
	}
	int sid = int(face.x + 0.5);
	bool front = (sid & 32) != 0;
	int st = sid & 31;
	float seed = fract(face.y);
	float fh = floor(face.y) / 10.0;
	if (fh < 2.0 || fh > 20.0) fh = 3.0;
	vec3 base = vcol.rgb;
	float L = max(vcol.a * 100.0, 1.0);
	float u = UV.x;
	float v = UV.y;
	// NORMAL chega na base da câmera. Identificar a face na vertical do mundo para
	// que portas e janelas continuem no mesmo lugar ao girar ou inclinar a câmera.
	float vertical_axis = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	bool wall = vertical_axis < 0.5;
	vec2 wp = wpos.xz + wpos.y;
	// o grão do reboco some quando fica menor que o pixel (de longe a parede chiava)
	vec2 pixel = max(fwidth(UV), vec2(0.0001));
	float aa = max(pixel.x, pixel.y);
	vec2 uvx = dFdx(UV);
	vec2 uvy = dFdy(UV);
	vec2 relief = vec2(0.0);
	float ao = 1.0;
	float near7 = 1.0 - smoothstep(0.04, 0.12, aa);
	float fine = 0.5;
	if (near7 > 0.0) fine = mix(fine, vnoise(UV * 7.0 + seed * 50.0), near7);
	float mid = vnoise(vec2(u, v) * 0.6 + seed * 13.0);
	vec3 col = base;
	float rough = 0.88;
	float metal = 0.0;
	float h = fine * 0.08; // reboco liso; o grão mais forte deixava a parede empelotada de perto
	vec3 emit = vec3(0.0);

	// ---------------------------------------------------------------- materiais de base
	if (st == 1) { // tijolo baiano
		float row = floor(v / 0.2);
		float bu = u / 0.3 + row * 0.5;
		// distância em metros até a junta mais próxima; a argamassa tem ~1,2 cm e some
		// numa média quando o tijolo fica menor que um pixel (sem serrilhado de longe)
		float dv = min(fract(v / 0.2), 1.0 - fract(v / 0.2)) * 0.2;
		float du = min(fract(bu), 1.0 - fract(bu)) * 0.3;
		float mortar = cv_joint(vec2(du, dv), vec2(0.3, 0.2), 0.012, pixel);
		ao = 1.0 - mortar * 0.32;
		vec3 brick = base * (0.9 + 0.32 * (hash12(vec2(floor(bu), row) + seed * 9.0) - 0.5) * near7) * (0.92 + 0.12 * mid);
		col = mix(brick, vec3(0.4, 0.37, 0.31), clamp(mortar, 0.0, 1.0) * 0.8);
		// remendos de reboco (chapisco) aqui e ali; a maior parte fica no tijolo
		float plaster = smoothstep(0.66, 0.7, vnoise(vec2(u, v) * 0.35 + seed * 30.0));
		col = mix(col, vec3(0.55, 0.52, 0.46) * (0.85 + 0.2 * fine), plaster * 0.9);
		h = 1.0 - mortar;
	} else if (st == 10 && vertical_axis > 0.92 && vertical_axis < 0.995) {
		// Toldo inclinado. As costuras acompanham a queda da lona.
		float fold = abs(fract(u / 0.68 + 0.5) - 0.5) * 0.68;
		float seam = stripe(fold, 0.014, pixel.x);
		float piping = stripe(abs(v) - 0.70, 0.025, pixel.y);
		float scallop = 1.0 - smoothstep(0.12, 0.34, fold);
		col = base * (0.81 + 0.23 * scallop + 0.12 * fine - 0.29 * seam);
		col = mix(col, vec3(0.77, 0.69, 0.51), 0.78 * piping);
		h = 0.52 * scallop - 0.22 * seam;
		rough = 0.86;
	} else if (st == 4 || st == 10) { // metal ondulado
		float rib = sin(u * 3.14159 * (st == 4 ? 4.0 : 6.0)) * 0.5 + 0.5;
		col = base * (0.82 + 0.25 * rib);
		float rust = smoothstep(0.62, 0.8, vnoise(vec2(u, v) * 0.5 + seed * 20.0));
		col = mix(col, vec3(0.45, 0.27, 0.17), rust * 0.45);
		rough = 0.55;
		metal = 0.35;
		h = rib;
	} else if (st == 5) { // tábuas de madeira
		float plank = fract(v / 0.22);
		float gap = smoothstep(0.0, 0.1, plank) * smoothstep(1.0, 0.9, plank);
		col = base * (0.75 + 0.3 * vnoise(vec2(u * 0.4, floor(v / 0.22) * 3.0 + seed * 10.0))) * (0.75 + 0.25 * gap);
		h = gap;
	} else if (st == 7) { // laje
		// Juntas da proteção mecânica. A manta exposta é aplicada em faixas
		// no eixo do prédio. A largura aparente da emenda acompanha o pixel.
		float membrane = step(0.72, seed);
		vec2 span = mix(vec2(2.4, 2.4), vec2(1.0, 8.0), membrane);
		vec2 panel = UV / span + seed;
		vec2 edge = abs(fract(panel + 0.5) - 0.5) * span;
		float visible = 1.0 - smoothstep(0.10, 0.36, aa);
		float seam = cv_joint(edge, span, mix(0.022, 0.037, membrane), pixel);
		float slab = hash12(floor(panel) + seed);
		float wear = smoothstep(0.52, 0.87, mid) * (0.11 + 0.18 * seam);
		vec3 concrete = mix(vec3(0.40, 0.38, 0.34), vec3(0.20, 0.20, 0.19), membrane);
		col = concrete * (0.95 + (fine - 0.5) * 0.13 + (slab - 0.5) * 0.13 * visible - wear - seam * 0.27);
		rough = 0.86 - membrane * 0.16 - cv_wet * wear;
		h -= seam * 0.36;
		vec2 concrete_uv = UV + vec2(seed * 8.0, seed * 17.0);
		relief = cv_masonry(true, concrete_uv, aa, 0.96 - 0.3 * membrane, col, rough, ao);
	} else if (st == 8) { // telha cerâmica
		// Capa, canal e sombra da fiada de cima. A onda e a variação de
		// queima viram o tom médio da telha antes de gerar moiré.
		float detail = 1.0 - smoothstep(0.07, 0.23, aa);
		vec2 tile = UV / vec2(0.22, 0.36);
		float joint = 1.0 - smoothstep(0.0, 0.22, fract(tile.y));
		float ridge = cos(tile.x * TAU) * 0.5 + 0.5;
		float fire = hash12(floor(tile) + seed);
		col = base * (0.98 + detail * (0.21 * (ridge - 0.5) - joint * 0.3 + 0.23 * (fire - 0.5)));
		float moss = smoothstep(0.6, 0.85, vnoise(wp * 0.3));
		col = mix(col, vec3(0.115, 0.125, 0.072), moss * 0.42);
		h = 0.5 + detail * (0.6 * (ridge - 0.5) - 0.29 * joint);
		rough = 0.76 + moss * 0.14;
	} else if (st == 9) { // zinco
		float rib = sin(u * PI / 0.09) * 0.5 * (1.0 - smoothstep(0.045, 0.14, pixel.x)) + 0.5;
		col = base * (0.8 + 0.25 * rib);
		float rust = smoothstep(0.55, 0.8, vnoise(vec2(u, v) * 0.4 + seed * 7.0));
		col = mix(col, vec3(0.5, 0.3, 0.18), rust * 0.6);
		rough = 0.5;
		metal = 0.4;
		h = rib;
	} else if (st == 11) { // pedra / reboco liso de igreja e palácio
		float bl = step(fract(v / 0.6), 0.04) + step(fract(u / 1.2 + floor(v / 0.6) * 0.5), 0.02);
		col = base * (0.88 + 0.15 * fine) * (1.0 - clamp(bl, 0.0, 1.0) * 0.1);
	} else if (st == 15) { // piscina
		vec2 q = wpos.xz * 0.9 + vec2(TIME * 0.25, TIME * 0.18);
		float ca = pow(1.0 - abs(vnoise(q) - vnoise(q * 1.6 + 2.0)), 6.0);
		col = vec3(0.16, 0.6, 0.72) + ca * 0.25;
		rough = 0.05;
	} else if (st == 16) { // gramado do campo
		col = vec3(0.24, 0.48, 0.2) * (0.92 + 0.12 * step(0.5, fract(u / 5.0)));
		float ln = step(abs(u), 0.08) + step(abs(abs(u) - 50.0), 0.08) + step(abs(abs(v) - 33.0), 0.08) + step(abs(length(vec2(u, v)) - 9.15), 0.08);
		col = mix(col, vec3(0.95), clamp(ln, 0.0, 1.0));
	} else if (st == 17) { // arquibancada com torcida
		float rowa = fract(v / 0.8);
		col = base * (0.7 + 0.3 * step(0.5, rowa));
		float crowd = step(0.55, hash12(floor(vec2(u * 2.0 + wpos.x, v / 0.8) * vec2(1.0, 1.0)) + seed));
		vec3 shirt = vec3(hash12(floor(wpos.xz * 2.0)), hash12(floor(wpos.xz * 2.0) + 3.0), hash12(floor(wpos.xz * 2.0) + 7.0));
		col = mix(col, shirt * 0.8 + 0.1, crowd * 0.7 * step(rowa, 0.6));
	} else if (st == 18) { // luz própria (neon, lâmpada, letreiro): brilha de noite
		col = base * 0.75;
		emit = base * (0.15 + 2.4 * cv_night);
		rough = 0.3;
	} else if (st == 19) { // palha (sapê) em camadas
		float layer = fract(v / 0.32);
		float straw = vnoise(vec2(u * 9.0, floor(v / 0.32) * 5.0 + seed * 11.0));
		col = base * (0.72 + 0.34 * straw) * (0.8 + 0.25 * smoothstep(0.0, 0.35, layer));
		h = layer * 0.7 + straw * 0.3;
		rough = 1.0;
	} else { // reboco
		col = base * (0.9 + 0.12 * mid + 0.06 * fine);
		h = fine * 0.3;
	}

	// Textura no reboco da célula com a mesma escala do prédio montado.
	// Rodapé de alvenaria e friso rente à laje fazem o volume do andar
	// continuar legível ao abrir o zoom. A calha sombreia a faixa abaixo.
	if (wall && (st == 0 || st == 3 || st == 12 || st == 14)) {
		relief = cv_masonry(false, UV + vec2(seed * 33.0, seed * 9.0), aa, 1.0, col, rough, ao);
		if (st != 14 && L > 2.0) {
			float z = v - (st == 3 ? 4.2 : fh);
			float above = mod(z, fh);
			float dist = min(above, fh - above);
			float size_px = max(pixel.y, 0.002);
			float band = 1.0 - smoothstep(0.085 - 0.5 * size_px, 0.085 + 0.5 * size_px, dist);
			float shadow = smoothstep(fh - 0.38, fh - 0.08, above);
			float strength = (1.0 - smoothstep(0.18, 0.5, size_px)) * step(-0.4, z);
			strength *= smoothstep(0.20, 0.45, seed);
			float plinth = 1.0 - smoothstep(0.38 - size_px, 0.38 + size_px, v);
			vec3 trim = mix(base * 0.66, vec3(0.48, 0.45, 0.405), 0.45);
			float painted;
			vec3 enamel = cv_enamel(cv_region(wpos.xz, 1.0), painted);
			trim = mix(trim, enamel, painted * smoothstep(0.3, 0.75, seed) * 0.64);
			col = mix(col, trim * (0.86 + 0.20 * mid), 0.8 * band * strength);
			col = mix(col, trim * 0.44, plinth * 0.74);
			ao *= 1.0 - 0.48 * strength * shadow * (1.0 - band);
			h += band * 0.69 * strength + plinth * 0.25;
		}
	}

	// idade do quarteirão: varia aos poucos pela cidade, sem cortar um prédio ao meio
	float age = smoothstep(0.28, 0.78, vnoise(wpos.xz / 190.0 + 8.3) + (seed - 0.5) * 0.3);
	if (wall && L >= 2.0 && (st == 0 || st == 3 || st == 12 || st == 14)) {
		peel(vec2(u, v), seed, age, aa, fine, col, h);
	}
	if (wall && L >= 2.0 && (st == 0 || st == 1 || st == 4 || st == 14)) {
		tag(vec2(u, v), L, seed, age, aa, col);
	}
	if (wall && st != 2 && st != 13 && st < 15 && L >= 2.0) {
		cv_wall_weather(wpos.xz, v, mid, fine, cv_wet, col, rough, ao);
	} else if (!wall && (st == 7 || st == 8 || st == 9)) {
		cv_weathering(cv_region(wpos.xz, 0.0), 0.31 + 0.64 * mid, cv_wet, col, rough);
	}

	// ---------------------------------------------------------------- aberturas nas paredes
	if (wall && L >= 2.0 && (st == 0 || st == 1 || st == 2 || st == 3 || st == 5 || st == 6 || st == 11 || st == 12)) {
		float gfh = (st == 3) ? 4.2 : fh;
		bool is_ground = v < gfh;
		float fv = is_ground ? v : mod(v - gfh, fh);
		float fi = is_ground ? 0.0 : floor((v - gfh) / fh) + 1.0;
		if (st == 3 && is_ground) {
			// loja: vitrine, letreiro e porta de enrolar
			if (front) {
				float shop = box2(vec2(u, v), vec2(0.5, 0.15), vec2(L - 0.5, 2.9));
				float x = abs(u - L * 0.5);
				float half_door = min(0.82, L * 0.5 - 0.53);
				float bay_width = max(0.18, L * 0.5 - half_door - 0.5);
				float pane_width = bay_width / max(1.0, round(bay_width / 1.72));
				float bay = (x - half_door) / pane_width;
				float shutter = step(hash12(vec2(seed * 91.0, floor(bay) + step(u, L * 0.5) * 41.0)), 0.18) * step(0.0, bay);
				float grazing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
				vec3 glass = mix(vec3(0.026, 0.064, 0.099), vec3(0.30, 0.42, 0.51), grazing * grazing);
				vec3 inside = mix(vec3(1.0, 0.49, 0.196), vec3(0.64, 0.85, 1.0), smoothstep(0.32, 0.86, seed));
				float shop_light = smoothstep(0.12, 0.78, max(cv_night, cv_lamp_sensor)) * cv_window_lights.z;
				// Reflexos e faixa fosca no vidro opaco. A porta central
				// continua acessível mesmo nas lojas com veneziana lateral.
				float reflection = abs(fract((u - v * 0.58) / 5.0 + seed) - 0.46);
				float gleam = 1.0 - smoothstep(0.033, 0.05 + aa * 0.22, reflection);
				gleam += 0.45 * stripe(reflection - 0.077, 0.009, aa * 0.22);
				float frosted = stripe(v - 1.32, 0.071, pixel.y);
				glass *= 0.80 + 0.57 * smoothstep(0.22, 2.35, v);
				glass += vec3(0.058, 0.086, 0.095) * (gleam + 1.7 * frosted);
				float divider = abs(fract(max(0.0, bay) + 0.5) - 0.5) * pane_width;
				float vertical = bay < 0.0 ? min(x, -bay * pane_width) : divider;
				float horizontal = min(abs(v - 2.36), min(v - 0.15, 2.9 - v));
				float post = max(stripe(vertical, 0.042, pixel.x), stripe(horizontal, 0.05, pixel.y));
				float handle = stripe(x - 0.135, 0.028, pixel.x) * stripe(v - 1.15, 0.29, pixel.y);
				float shadow = 1.0 - smoothstep(0.04, 0.41, 2.9 - v);
				vec3 roll = vec3(0.44, 0.48, 0.48) * (0.88 + near7 * 0.12 * cos(v * 40.0));
				vec3 panel = mix(glass, roll, shutter);
				panel = mix(panel, vec3(0.025, 0.035, 0.041), post);
				panel = mix(panel, vec3(0.90, 0.76, 0.51), handle);
				col = mix(col, panel * (1.0 - shadow * 0.47), shop);
				ao *= 1.0 - shadow * shop * 0.45;
				relief *= 1.0 - shop;
				h = mix(h, post * 0.65 + 0.15 + handle, shop);
				rough = mix(rough, mix(0.115, 0.52, max(shutter, post)), shop);
				// Facho de cada refletor sobre a vitrine fosca. Vidro sempre opaco.
				float axis = (fract(bay) - 0.5) * pane_width;
				float aperture = 0.13 + 0.28 * max(2.36 - v, 0.0);
				float spot = (1.0 - smoothstep(0.0, aperture, abs(axis))) * smoothstep(0.45, 2.1, v);
				float lamp = 0.11 + 0.36 * smoothstep(0.35, 2.6, v) + 0.38 * spot;
				emit += inside * lamp * shop_light * shop * (1.0 - shutter) * (1.0 - post) * (1.0 - handle);
				float sign_b = box2(vec2(u, v), vec2(0.3, 3.05), vec2(L - 0.3, 3.85));
				vec3 sc = vec3(hash12(vec2(seed, 1.0)), hash12(vec2(seed, 2.0)), hash12(vec2(seed, 5.0)));
				sc = mix(sc, vec3(0.9, 0.2, 0.15), step(0.6, seed));
				// Friso e medalhão nas lojas comuns. As placas dos estabelecimentos
				// de serviço já trazem o nome desenhado em uma peça independente.
				float y = abs(v - 3.51);
				float radius = mix(x + y, length(vec2(x, y)), step(0.5, seed));
				float ornament = max(stripe(radius - 0.21, 0.034, aa), stripe(radius, 0.068, aa));
				ornament = max(ornament, stripe(y - 0.066, 0.024, pixel.y) * step(0.37, x) * step(x, L * 0.5 - 0.56));
				vec3 enamel = mix(sc * 0.63 + 0.018, vec3(0.97, 0.83, 0.54), ornament);
				col = mix(col, enamel, sign_b);
				relief *= 1.0 - sign_b;
				h = mix(h, 0.48 + ornament * 0.19, sign_b);
				emit += enamel * (0.26 + ornament) * shop_light * sign_b;
			}
		} else {
			float bw = mix(2.6, 3.6, hash12(vec2(seed, 9.0)));
			float ww = mix(1.0, 1.6, hash12(vec2(seed, 11.0)));
			float wh = mix(1.1, 1.5, hash12(vec2(seed, 13.0)));
			float sill = 0.95;
			if (st == 12) { ww = bw - 0.25; wh = 1.45; sill = 0.9; }
			if (st == 2) { ww = 1.42; wh = fh - 0.55; sill = 0.15; bw = 1.5; }
			if (st == 1) { ww = 0.9; wh = 1.0; sill = 1.1; }
			if (st == 11) { ww = 1.0; wh = fh * 0.62; sill = 1.0; bw = 3.2; }
			float nb = max(1.0, floor((L - 0.8) / bw));
			if (st == 6) {
				// A frente tem um número ímpar de vãos para a porta central.
				nb = front ? 1.0 + 2.0 * floor(0.5 * L / bw) : max(1.0, round(L / bw));
				bw = L / nb;
				ww = min(ww, bw - 0.42);
			}
			float off = (L - nb * bw) * 0.5;
			float bi = floor((u - off) / bw);
			float bu = (u - off) - bi * bw;
			float inb = step(0.0, bi) * step(bi, nb - 1.0);
			bool entry = front && is_ground && abs((bi + 0.5) * bw + off - L * 0.5) < ww * 0.5 + (st == 11 ? 1.2 : 0.6);
			if (st == 6) {
				timber(vec2(bu, fv), vec2(bw, fh), sill, entry ? 2.22 : sill + wh + 0.08, entry, aa, fine, col, ao, h);
			}
			if (entry) inb = 0.0;
			float win = inb * box2(vec2(bu, fv), vec2(bw * 0.5 - ww * 0.5, sill), vec2(bw * 0.5 + ww * 0.5, sill + wh));
			// Identidade por abertura. Dividir em quadrículas mundiais cortava cortinas
			// e luzes ao meio nas janelas que cruzavam a fronteira de 100 m.
			float wid = hash12(vec2(bi + seed * 37.0, fi + seed * 11.0));
			if (st == 1 && wid < 0.35) win = 0.0; // barraco: nem toda parede tem janela
			// porta da frente
			float door = 0.0;
			if (front && is_ground) {
				float dw = (st == 11) ? 2.2 : 1.0;
				float dh = (st == 11) ? 3.6 : 2.15;
				door = box2(vec2(u, v), vec2(L * 0.5 - dw * 0.5, 0.0), vec2(L * 0.5 + dw * 0.5, dh));
				if (door > 0.5) win = 0.0;
				if (st == 0 && L > 9.0 && fh < 3.3) { // garagem com portão
					if (bi * bw + off + (bw - ww) * 0.5 < 3.4) {
						inb = 0.0;
						win = 0.0;
					}
					float gar = box2(vec2(u, v), vec2(0.6, 0.0), vec2(3.3, 2.3));
					col = mix(col, vec3(0.42, 0.43, 0.44) * (0.85 + 0.2 * (sin(v * 30.0) * 0.5 + 0.5)), gar);
					if (gar > 0.5) { win = 0.0; relief = vec2(0.0); }
				}
			}
			if (st == 2) {
				// pele de vidro: montantes e faixa da laje
				float mull = 1.0 - box2(vec2(fract(u / 1.5) * 1.5, fv), vec2(0.05, 0.2), vec2(1.45, fh - 0.25));
				vec3 sky = mix(vec3(0.065, 0.125, 0.18), vec3(0.44, 0.56, 0.64), clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0));
				vec3 g = mix(base * 0.35, sky, 0.72) * (0.85 + 0.25 * hash12(vec2(floor(u / 1.5), fi) + seed));
				col = mix(g, base * 0.75, mull * 0.85);
				rough = mix(0.06, 0.4, mull);
				metal = mix(0.5, 0.3, mull);
				float threshold = hash12(vec2(floor(u / 1.5) + seed * 13.0, fi));
				float lit = smoothstep(threshold - 0.01, threshold + 0.01, cv_window_lights.y);
				emit += vec3(0.85, 0.9, 1.0) * lit * cv_night * 0.9 * (1.0 - mull);
				win = 0.0;
			}
			if (win > 0.5) {
				vec2 wl = vec2(bu - (bw * 0.5 - ww * 0.5), fv - sill);
				// Esquadria, folha de correr e grade. Filtrar pela largura de um pixel
				// mantém os montantes contínuos e evita cintilação nos andares distantes.
				vec2 border = min(wl, vec2(ww, wh) - wl);
				vec2 edge = 1.0 - smoothstep(vec2(0.07) - pixel * 0.5, vec2(0.07) + pixel * 0.5, border);
				float frame = max(edge.x, edge.y);
				float pane = 1.0 - smoothstep(0.018 - pixel.x * 0.5, 0.018 + pixel.x * 0.5, abs(wl.x - ww * 0.5));
				frame = max(frame, pane * (1.0 - smoothstep(0.06, 0.22, pixel.x)));
				float grazing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
				vec3 glass = mix(vec3(0.036, 0.066, 0.09), vec3(0.34, 0.42, 0.49), grazing * grazing);
				float skyline = smoothstep(0.31, 0.40, wl.y / wh - (wl.x / ww - 0.5) * 0.35);
				glass *= 0.78 + 0.26 * wid + 0.53 * skyline;
				relief = vec2(0.0);
				float curtain = step(0.45, wid) * step(border.x, ww * (0.11 + 0.42 * fract(wid * 7.0)));
				vec3 fabric = mix(vec3(0.58, 0.45, 0.31), vec3(0.25, 0.35, 0.46), fract(wid * 19.3));
				float folds = 1.0 + 0.2 * sin(wl.x * 39.0) * near7;
				// Persianas baixadas em alturas diferentes por janela. A
				// luz nos vãos é sempre sintética e independe dos moradores.
				float drop = mix(0.16, 0.88, fract(wid * 27.3));
				float blind = step(0.64, fract(wid * 17.1)) * smoothstep(drop * wh - pixel.y, drop * wh + pixel.y, wl.y);
				float slat = 0.91 + 0.09 * near7 * cos(wl.y * 54.0);
				glass = mix(glass, fabric * 0.72 * folds, curtain);
				glass = mix(glass, mix(vec3(0.31, 0.30, 0.28), fabric, 0.38) * slat, blind);
				curtain = max(curtain, blind);
				glass += vec3(0.054, 0.075, 0.098) * stripe(wl.x - 0.62 * wl.y - ww * 0.29, 0.068, aa)
						* (1.0 - 0.68 * curtain) * (1.0 - cv_night);
				float bars = 1.0 - smoothstep(0.009 - pixel.x * 0.5, 0.009 + pixel.x * 0.5, abs(fract(wl.x / 0.12) - 0.5) * 0.12);
				bars = mix(bars, 0.15, smoothstep(0.03, 0.085, pixel.x)) * step(0.7, fract(wid * 13.0)) * step(fi, 1.0);
				vec3 fc = (st == 5 || st == 6) ? vec3(0.13, 0.066, 0.037) : mix(vec3(0.69, 0.68, 0.63), vec3(0.095, 0.11, 0.12), step(0.68, seed));
				if (st == 6) frame = max(frame, stripe(wl.y - wh * 0.67, 0.031, pixel.y));
				float rec = (1.0 - smoothstep(0.07, 0.4, wh - wl.y)) * 0.5 + (1.0 - smoothstep(0.07, 0.21, border.x)) * 0.25;
				glass *= 1.0 - min(rec, 0.6);
				ao *= 1.0 - 0.60 * rec * (1.0 - frame);
				col = mix(mix(glass, vec3(0.035), bars), fc, frame);
				float trim = max(frame, bars);
				rough = mix(0.085, 0.59, trim);
				float threshold = fract(wid * 3.7);
				float lit = smoothstep(threshold - 0.01, threshold + 0.01, cv_window_lights.x);
				vec3 lamp = mix(vec3(1.0, 0.69, 0.35), vec3(0.83, 0.91, 1.0), step(0.75, fract(wid * 5.3)));
				emit += lamp * lit * cv_night * (1.0 - trim) * (1.3 - 0.84 * curtain) * (0.69 + 0.5 * wl.y / wh);
				h = 0.25 + trim * 0.4;
			}
			// peitoril de concreto embaixo da janela, um pouco mais largo que ela
			if (win < 0.5 && st != 2 && st != 1 && st != 6 && inb > 0.5 && door < 0.5) {
				float reach = abs(bu - bw * 0.5) - ww * 0.5;
				float sl = stripe(fv - sill + 0.045, 0.045, pixel.y) * step(reach, 0.10);
				float under = (1.0 - smoothstep(0.08, 0.27, sill - fv)) * step(fv, sill - 0.07)
						* (1.0 - smoothstep(0.03, 0.14, reach));
				ao *= 1.0 - 0.47 * under;
				col *= 1.0 - 0.25 * under;
				relief *= 1.0 - sl;
				col = mix(col, vec3(0.8, 0.79, 0.75) * (0.9 + 0.15 * fine), sl);
				h = mix(h, 0.9, sl);
			}
			// ar-condicionado em parte das janelas de cima, onde a parede tem espaço
			float side = 0.5 * (bw - ww);
			if ((st == 0 || st == 3) && !is_ground && inb > 0.5 && side > 0.80 && fract(wid * 41.0) < 0.34) {
				condenser(vec2(bu - bw + side * 0.5, fv - 0.62), aa, fine, col, ao, rough, h);
			}
			if (door > 0.5) {
				vec2 dsize = st == 11 ? vec2(2.2, 3.6) : vec2(1.0, 2.15);
				vec2 local = vec2(u - L * 0.5, v);
				float steel = (st == 5 || st == 6 || st == 11) ? 0.0 : step(0.55, seed);
				vec3 wood = mix(vec3(0.23, 0.092, 0.036), vec3(0.39, 0.185, 0.075), fract(seed * 8.0)) * (0.84 + 0.32 * fine);
				vec3 dc = mix(wood, vec3(0.19, 0.255, 0.28), steel);
				vec2 border = vec2(0.5 * dsize.x - abs(local.x), dsize.y - local.y);
				float frame = 1.0 - smoothstep(0.08 - 0.5 * aa, 0.08 + 0.5 * aa, min(border.x, border.y));
				// Almofadas em duas folhas nas portas largas. A travessa
				// de cima e o batente sombreiam o plano recuado da porta.
				float leaf = st == 11 ? abs(local.x) - 0.55 : local.x;
				float panel = max(abs(leaf) - 0.32, abs(abs(v - 0.5 * dsize.y) - 0.23 * dsize.y) - 0.17 * dsize.y);
				float inset = 1.0 - smoothstep(-aa * 0.5, 0.012 + aa * 0.5, panel);
				float lip = stripe(panel, 0.026, aa);
				float rib = sin(mix(leaf, v, steel) * 25.0) * near7;
				float handle = stripe(leaf - (st == 11 ? -0.36 : 0.32), 0.038, pixel.x) * stripe(v - 1.02, 0.104, pixel.y);
				float shade = 0.46 * (1.0 - smoothstep(0.08, 0.33, border.y)) + 0.24 * (1.0 - smoothstep(0.08, 0.22, border.x));
				dc *= 0.98 + rib * 0.065 - 0.22 * inset + 0.35 * lip;
				col = mix(dc * (1.0 - shade), dc * 0.44, frame);
				col = mix(col, vec3(0.88, 0.66, 0.27), handle);
				metal = 0.44 * steel + 0.45 * handle;
				rough = mix(0.66, 0.37, steel);
				ao *= 0.78 + 0.22 * smoothstep(0.07, 0.19, min(border.x, border.y));
				h = 0.22 + 0.63 * frame + rib * 0.08 - 0.17 * inset + 0.29 * lip + handle;
				relief = vec2(0.0);
			}
			if (st == 12 && door < 0.5) {
				// faixas de concreto entre os andares
				float band = step(fv, sill - 0.05) + step(sill + wh + 0.05, fv);
				col = mix(col, base * (0.9 + 0.1 * fine), clamp(band, 0.0, 1.0) * (1.0 - win));
			}
		}
	}
	if (wall && st == 4 && front && v < 5.0) { // portão do galpão
		float gate = box2(vec2(u, v), vec2(L * 0.5 - 2.5, 0.0), vec2(L * 0.5 + 2.5, 5.0));
		col = mix(col, vec3(0.45, 0.47, 0.48) * (0.85 + 0.2 * (sin(v * 25.0) * 0.5 + 0.5)), gate);
	}
	if (wall && st == 14 && front) { // portão no muro
		float gate = box2(vec2(u, v), vec2(L * 0.5 - 1.6, 0.0), vec2(L * 0.5 + 1.6, 1.9));
		float bars = step(0.5, fract(u / 0.14));
		col = mix(col, vec3(0.18, 0.18, 0.19), gate * bars);
	}
	// sujeira de chão e escorridos
	if (wall && st != 2 && st != 15) {
		float grime = (1.0 - smoothstep(0.0, 0.7, v)) * 0.25;
		float streak = smoothstep(0.55, 0.85, vnoise(vec2(u * 1.5, v * 0.12) + seed * 17.0)) * (0.08 + 0.2 * age);
		ao *= 1.0 - (1.0 - smoothstep(0.0, 0.34, v)) * 0.4;
		col *= 1.0 - grime - streak * (1.0 - step(0.5, float(st == 4 || st == 10)));
	}
	rough = mix(rough, rough * 0.4, cv_wet * 0.6);
	col *= 1.0 - cv_wet * 0.15;

	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	// Relevo em metros. O ressalto das esquadrias e juntas é menor que
	// o de uma telha, evitando reflexos quebrados nas quinas das paredes.
	float depth = mix(0.025, 0.011, float(wall)) * (1.0 - smoothstep(0.1, 0.3, aa));
	vec3 nb = abs(det) * NORMAL - grad * depth;
	float l2 = dot(nb, nb);
	if (l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.2) {
			NORMAL = bn;
		}
	}
	// Eixos da própria face, já com giro e inclinação. Não guarda um
	// conjunto de tangentes extra para os prédios do mapa inteiro.
	if (dot(relief, relief) > 0.000001) {
		vec3 t = r1 * uvx.x + r2 * uvy.x;
		vec3 b = r1 * uvx.y + r2 * uvy.y;
		float m = max(dot(t, t), dot(b, b));
		if (m > 1e-22) NORMAL = normalize(NORMAL + (t * relief.x + b * relief.y) * (sign(det) * inversesqrt(m)));
	}
	AO = ao;
	AO_LIGHT_AFFECT = 0.44;
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
