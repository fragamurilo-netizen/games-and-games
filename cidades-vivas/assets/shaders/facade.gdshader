shader_type spatial;
// Fachadas dos prédios gerados do mapa: reboco com janelas (com grade, cortina e luz acesa à
// noite), tijolo baiano aparente, pele de vidro, loja com vitrine e letreiro, galpão de metal,
// madeira, enxaimel, concreto com faixas de janela, pedra; telhados de laje, telha cerâmica e
// zinco; contêiner, piscina, gramado e arquibancada.
// COLOR = cor da parede (alfa = largura da face / 100); UV = metros (ao longo, altura);
// UV2 = (estilo [+32 se for a frente, +64 se não some com o prédio montado], altura do andar × 10 + semente).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_night;
global uniform float cv_wet;
global uniform vec3 cv_focus;
global uniform float cv_xray;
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

varying vec3 wpos;
// recortes (raio-x, parede cortada) valem só para a câmera: na passada de sombra o telhado e a
// parede continuam fazendo sombra, senão a sombra ganha um buraco sem sentido
varying vec3 main_fwd;
varying float shadow_pass;
varying vec4 vcol;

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

bool hidden_by(vec4 a, vec4 b) {
	if (b.x <= 0.0 || wpos.y < b.z) return false;
	vec2 v = wpos.xz - a.xy;
	// local = rotação inversa (Basis(UP, rot)): x' = x·cos − z·sen, z' = x·sen + z·cos
	vec2 l = vec2(v.x * a.z - v.y * a.w, v.x * a.w + v.y * a.z);
	return abs(l.x) < b.x && abs(l.y) < b.y;
}

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// GeoBuf guarda a paleta hexadecimal sRGB em COLOR. A iluminação é linear.
	// Converter por vértice preserva no reboco a mesma tinta das peças de interior.
	vec3 c = COLOR.rgb;
	vcol = vec4(c * (c * (c * 0.305306 + 0.682171) + 0.012523), COLOR.a);
}

void fragment() {
	// +64 no estilo: peça de fora (marquise, letreiro, mastro) que fica quando o prédio montado esconde a caixa
	bool keep = int(UV2.x + 0.5) >= 64;
	if (!keep && (hidden_by(cv_hide_a0, cv_hide_b0) || hidden_by(cv_hide_a1, cv_hide_b1) || hidden_by(cv_hide_a2, cv_hide_b2) || hidden_by(cv_hide_a3, cv_hide_b3) || hidden_by(cv_hide_a4, cv_hide_b4) || hidden_by(cv_hide_a5, cv_hide_b5) || hidden_by(cv_hide_a6, cv_hide_b6) || hidden_by(cv_hide_a7, cv_hide_b7))) {
		discard;
	}
	// visão através do prédio que tapa o jogador (só a pé)
	if (cv_xray > 0.0 && shadow_pass < 0.5 && wpos.y > cv_focus.y + 1.6) {
		vec3 fwd = normalize(main_fwd);
		vec3 v = wpos - cv_focus;
		float t = dot(v, fwd);
		// buraco limpo em volta do jogador, com borda suave (pontilhado fino só na borda),
		// em vez da tela de pontos em cima de tudo
		float r = length(v - fwd * t);
		float R = cv_xray * 1.35;
		if (t < -0.4 && r < R) {
			float a = smoothstep(R, R * 0.7, r);
			vec2 px = floor(FRAGCOORD.xy);
			float bayer = fract(dot(px, vec2(0.5, 0.25)) + 0.125 * mod(px.y, 2.0) + 0.0625 * mod(px.x + px.y, 4.0));
			if (a > bayer) {
				discard;
			}
		}
	}
	int sid = int(UV2.x + 0.5);
	bool front = (sid & 32) != 0;
	int st = sid & 31;
	float seed = fract(UV2.y);
	float fh = floor(UV2.y) / 10.0;
	if (fh < 2.0 || fh > 20.0) fh = 3.0;
	vec3 base = vcol.rgb;
	float L = max(vcol.a * 100.0, 1.0);
	float u = UV.x;
	float v = UV.y;
	// NORMAL chega na base da câmera. Identificar a face na vertical do mundo para
	// que portas e janelas continuem no mesmo lugar ao girar ou inclinar a câmera.
	bool wall = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) < 0.5;
	vec2 wp = wpos.xz + wpos.y;
	// o grão do reboco some quando fica menor que o pixel (de longe a parede chiava)
	vec2 pixel = max(fwidth(UV), vec2(0.0001));
	float aa = max(pixel.x, pixel.y);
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
		float mortar = 1.0 - smoothstep(0.006 - aa * 0.5, 0.006 + aa * 0.5, min(dv, du));
		mortar = mix(mortar, 0.09, smoothstep(0.015, 0.05, aa));
		vec3 brick = base * (0.74 + 0.32 * hash12(vec2(floor(bu), row) + seed * 9.0)) * (0.92 + 0.12 * mid);
		col = mix(brick, vec3(0.4, 0.37, 0.31), clamp(mortar, 0.0, 1.0) * 0.8);
		// remendos de reboco (chapisco) aqui e ali; a maior parte fica no tijolo
		float plaster = smoothstep(0.66, 0.7, vnoise(vec2(u, v) * 0.35 + seed * 30.0));
		col = mix(col, vec3(0.55, 0.52, 0.46) * (0.85 + 0.2 * fine), plaster * 0.9);
		h = 1.0 - mortar;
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
	} else if (st == 6) { // enxaimel
		col = base * (0.92 + 0.1 * fine);
		vec3 beam = vec3(0.105, 0.058, 0.029);
		float lv = fract(v / fh);
		float b1 = step(abs(fract(u / 1.25) - 0.5), 0.07);
		float b2 = step(lv, 0.05) + step(abs(lv - 0.5), 0.03);
		float diag = step(abs(fract((u + v) / 2.5) - 0.5) * 2.5, 0.09) * step(0.5, fract(u / 2.5));
		col = mix(col, beam * (0.8 + 0.3 * fine), clamp(b1 + b2 + diag, 0.0, 1.0));
	} else if (st == 7) { // laje
		// Juntas da proteção mecânica. A manta exposta é aplicada em faixas
		// no eixo do prédio. A largura aparente da emenda acompanha o pixel.
		float membrane = step(0.72, seed);
		vec2 span = mix(vec2(2.4, 2.4), vec2(1.0, 8.0), membrane);
		vec2 panel = UV / span + seed;
		vec2 edge = abs(fract(panel + 0.5) - 0.5) * span;
		float visible = 1.0 - smoothstep(0.10, 0.36, aa);
		float seam = (1.0 - smoothstep(0.0, 0.02 + aa, min(edge.x, edge.y))) * visible;
		float slab = hash12(floor(panel) + seed);
		float wear = smoothstep(0.52, 0.87, mid) * (0.11 + 0.18 * seam);
		vec3 concrete = mix(vec3(0.40, 0.38, 0.34), vec3(0.20, 0.20, 0.19), membrane);
		col = concrete * (0.95 + (fine - 0.5) * 0.13 + (slab - 0.5) * 0.13 * visible - wear - seam * 0.27);
		rough = 0.86 - membrane * 0.16 - cv_wet * wear;
		h -= seam * 0.36;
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
				float shutter = step(hash12(vec2(seed * 91.0, floor(u / 4.0))), 0.25);
				float grazing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
				vec3 glass = mix(vec3(0.028, 0.054, 0.076), vec3(0.3, 0.4, 0.46), grazing * grazing);
				vec3 inside = mix(vec3(0.85, 0.8, 0.7), vec3(0.4, 0.5, 0.6), hash12(vec2(seed, 3.0)));
				float post = 1.0 - smoothstep(0.02, 0.02 + pixel.x, abs(fract((u - 0.5) / 2.0 + 0.5) - 0.5) * 2.0);
				post *= 1.0 - smoothstep(0.06, 0.23, pixel.x);
				glass = mix(glass, inside * 0.4, 0.15 + 0.1 * mid);
				glass = mix(glass, vec3(0.04), post);
				vec3 roll = vec3(0.55, 0.56, 0.56) * (0.8 + 0.25 * (sin(v * 40.0) * 0.5 + 0.5));
				col = mix(col, mix(glass, roll, shutter), shop);
				rough = mix(rough, mix(0.08, 0.5, shutter), shop);
				emit += inside * 1.4 * cv_night * shop * (1.0 - shutter) * (1.0 - post);
				float sign_b = box2(vec2(u, v), vec2(0.3, 3.05), vec2(L - 0.3, 3.85));
				vec3 sc = vec3(hash12(vec2(seed, 1.0)), hash12(vec2(seed, 2.0)), hash12(vec2(seed, 5.0)));
				sc = mix(sc, vec3(0.9, 0.2, 0.15), step(0.6, seed));
				col = mix(col, sc * 0.9 + 0.05, sign_b);
				float letters = step(0.5, vnoise(vec2(u * 3.0, v * 6.0) + seed * 40.0)) * box2(vec2(u, v), vec2(1.0, 3.25), vec2(L - 1.0, 3.65));
				col = mix(col, vec3(0.97), letters * sign_b * 0.9);
				emit += sc * 0.8 * cv_night * sign_b;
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
			float off = (L - nb * bw) * 0.5;
			float bi = floor((u - off) / bw);
			float bu = (u - off) - bi * bw;
			float inb = step(0.0, bi) * step(bi, nb - 1.0);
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
					float gar = box2(vec2(u, v), vec2(0.6, 0.0), vec2(3.3, 2.3));
					col = mix(col, vec3(0.42, 0.43, 0.44) * (0.85 + 0.2 * (sin(v * 30.0) * 0.5 + 0.5)), gar);
					if (gar > 0.5) win = 0.0;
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
				float lit = step(hash12(vec2(floor(u / 1.5) + seed * 13.0, fi)), 0.45);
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
				glass *= 0.84 + 0.26 * wid + 0.18 * wl.y / wh;
				float curtain = step(0.45, wid) * step(border.x, ww * (0.11 + 0.42 * fract(wid * 7.0)));
				vec3 fabric = mix(vec3(0.58, 0.45, 0.31), vec3(0.25, 0.35, 0.46), fract(wid * 19.3));
				float folds = 1.0 + 0.2 * sin(wl.x * 39.0) * near7;
				glass = mix(glass, fabric * 0.72 * folds, curtain);
				float bars = 1.0 - smoothstep(0.009 - pixel.x * 0.5, 0.009 + pixel.x * 0.5, abs(fract(wl.x / 0.12) - 0.5) * 0.12);
				bars = mix(bars, 0.15, smoothstep(0.03, 0.085, pixel.x)) * step(0.7, fract(wid * 13.0)) * step(fi, 1.0);
				vec3 fc = (st == 5 || st == 6) ? vec3(0.13, 0.066, 0.037) : mix(vec3(0.69, 0.68, 0.63), vec3(0.095, 0.11, 0.12), step(0.68, seed));
				float rec = (1.0 - smoothstep(0.07, 0.4, wh - wl.y)) * 0.5 + (1.0 - smoothstep(0.07, 0.21, border.x)) * 0.25;
				glass *= 1.0 - min(rec, 0.6);
				col = mix(mix(glass, vec3(0.035), bars), fc, frame);
				float trim = max(frame, bars);
				rough = mix(0.085, 0.59, trim);
				float lit = step(fract(wid * 3.7), 0.5);
				vec3 lamp = mix(vec3(1.0, 0.69, 0.35), vec3(0.83, 0.91, 1.0), step(0.75, fract(wid * 5.3)));
				emit += lamp * lit * cv_night * (1.0 - trim) * (1.3 - 0.84 * curtain) * (0.69 + 0.5 * wl.y / wh);
				h = 0.25 + trim * 0.4;
			}
			// peitoril de concreto embaixo da janela, um pouco mais largo que ela
			if (win < 0.5 && st != 2 && st != 1 && inb > 0.5 && door < 0.5) {
				float sl = box2(vec2(bu, fv), vec2(bw * 0.5 - ww * 0.5 - 0.1, sill - 0.09), vec2(bw * 0.5 + ww * 0.5 + 0.1, sill));
				float under = box2(vec2(bu, fv), vec2(bw * 0.5 - ww * 0.5 - 0.05, sill - 0.24), vec2(bw * 0.5 + ww * 0.5 + 0.05, sill - 0.09));
				if (wid < 0.35 && st == 1) { sl = 0.0; under = 0.0; }
				col = mix(col, col * 0.86, under * 0.6); // sombra do peitoril
				col = mix(col, vec3(0.8, 0.79, 0.75) * (0.9 + 0.15 * fine), sl);
				h = mix(h, 0.9, sl);
			}
			if (door > 0.5) {
				vec3 dc = mix(vec3(0.38, 0.25, 0.16), vec3(0.3, 0.32, 0.34), step(0.5, seed));
				col = dc * (0.85 + 0.2 * fine);
				h = 0.2;
			}
			if (st == 12) {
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
		float streak = smoothstep(0.55, 0.85, vnoise(vec2(u * 1.5, v * 0.12) + seed * 17.0)) * 0.18;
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
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
