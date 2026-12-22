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
	vcol = COLOR;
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
	bool wall = abs(NORMAL.y) < 0.5;
	vec2 wp = wpos.xz + wpos.y;
	float fine = vnoise(vec2(u, v) * 7.0 + seed * 50.0);
	float mid = vnoise(vec2(u, v) * 0.6 + seed * 13.0);
	vec3 col = base;
	float rough = 0.88;
	float metal = 0.0;
	float h = fine * 0.2;
	vec3 emit = vec3(0.0);

	// ---------------------------------------------------------------- materiais de base
	if (st == 1) { // tijolo baiano
		float row = floor(v / 0.2);
		float bu = u / 0.3 + row * 0.5;
		// distância em metros até a junta mais próxima; a argamassa tem ~1,2 cm e some
		// numa média quando o tijolo fica menor que um pixel (sem serrilhado de longe)
		float dv = min(fract(v / 0.2), 1.0 - fract(v / 0.2)) * 0.2;
		float du = min(fract(bu), 1.0 - fract(bu)) * 0.3;
		float aa = max(fwidth(u), fwidth(v));
		float mortar = 1.0 - smoothstep(0.006 - aa * 0.5, 0.006 + aa * 0.5, min(dv, du));
		mortar = mix(mortar, 0.09, smoothstep(0.015, 0.05, aa));
		vec3 brick = base * (0.74 + 0.32 * hash12(vec2(floor(bu), row) + seed * 9.0)) * (0.92 + 0.12 * mid);
		col = mix(brick, vec3(0.62, 0.6, 0.55), clamp(mortar, 0.0, 1.0) * 0.8);
		// remendos de reboco (chapisco) aqui e ali; a maior parte fica no tijolo
		float plaster = smoothstep(0.66, 0.7, vnoise(vec2(u, v) * 0.35 + seed * 30.0));
		col = mix(col, vec3(0.78, 0.76, 0.7) * (0.85 + 0.2 * fine), plaster * 0.9);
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
		vec3 beam = vec3(0.30, 0.20, 0.13);
		float lv = fract(v / fh);
		float b1 = step(abs(fract(u / 1.25) - 0.5), 0.07);
		float b2 = step(lv, 0.05) + step(abs(lv - 0.5), 0.03);
		float diag = step(abs(fract((u + v) / 2.5) - 0.5) * 2.5, 0.09) * step(0.5, fract(u / 2.5));
		col = mix(col, beam * (0.8 + 0.3 * fine), clamp(b1 + b2 + diag, 0.0, 1.0));
	} else if (st == 7) { // laje
		col = vec3(0.62, 0.61, 0.58) * (0.8 + 0.3 * mid);
		float stain = smoothstep(0.55, 0.75, vnoise(wp * 0.25 + seed * 5.0));
		col = mix(col, vec3(0.28, 0.29, 0.26), stain * 0.5);
		float membrane = step(0.6, seed) * smoothstep(0.4, 0.45, vnoise(wp * 0.05));
		col = mix(col, vec3(0.20, 0.20, 0.22), membrane * 0.6);
	} else if (st == 8) { // telha cerâmica
		float rowt = fract(v / 0.36);
		float bump = sin(u * 3.14159 / 0.22) * 0.5 + 0.5;
		col = base * (0.75 + 0.3 * bump) * (0.85 + 0.2 * smoothstep(0.0, 0.25, rowt));
		col *= 0.85 + 0.25 * hash12(vec2(floor(u / 0.22), floor(v / 0.36)) + seed);
		float moss = smoothstep(0.6, 0.85, vnoise(wp * 0.3));
		col = mix(col, vec3(0.25, 0.25, 0.2), moss * 0.35);
		h = bump * 0.6 + rowt * 0.4;
	} else if (st == 9) { // zinco
		float rib = sin(u * 3.14159 / 0.09) * 0.5 + 0.5;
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
				float shutter = step(hash12(vec2(seed * 91.0, floor(u / 4.0))), 0.25 + 0.5 * (1.0 - cv_night) * 0.0);
				vec3 glass = mix(vec3(0.12, 0.15, 0.18), vec3(0.55, 0.62, 0.66), 0.25 + 0.3 * fine);
				vec3 inside = mix(vec3(0.85, 0.8, 0.7), vec3(0.4, 0.5, 0.6), hash12(vec2(seed, 3.0)));
				glass = mix(glass, inside * 0.6, 0.35);
				vec3 roll = vec3(0.55, 0.56, 0.56) * (0.8 + 0.25 * (sin(v * 40.0) * 0.5 + 0.5));
				col = mix(col, mix(glass, roll, shutter), shop);
				rough = mix(rough, mix(0.08, 0.5, shutter), shop);
				emit += inside * 1.4 * cv_night * shop * (1.0 - shutter);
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
			float wid = hash12(vec2(bi + seed * 37.0, fi + wpos.y * 0.0) + floor(wpos.xz * 0.01));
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
				vec3 sky = mix(vec3(0.20, 0.27, 0.34), vec3(0.62, 0.72, 0.80), clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0));
				vec3 g = mix(base * 0.55, sky, 0.55) * (0.9 + 0.15 * hash12(vec2(floor(u / 1.5), fi) + seed));
				col = mix(g, base * 0.75, mull * 0.85);
				rough = mix(0.06, 0.4, mull);
				metal = mix(0.5, 0.3, mull);
				float lit = step(hash12(vec2(floor(u / 1.5) + seed * 13.0, fi)), 0.45);
				emit += vec3(0.85, 0.9, 1.0) * lit * cv_night * 0.9 * (1.0 - mull);
				win = 0.0;
			}
			if (win > 0.5) {
				vec2 wl = vec2(bu - (bw * 0.5 - ww * 0.5), fv - sill);
				float frame = 1.0 - box2(wl, vec2(0.07), vec2(ww - 0.07, wh - 0.07));
				vec3 sky = mix(vec3(0.16, 0.2, 0.25), vec3(0.55, 0.65, 0.72), clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0) * 0.8 + 0.1);
				vec3 glass = sky * (0.85 + 0.2 * hash12(vec2(bi, fi) + seed));
				float curtain = step(0.55, wid) * step(wl.x, ww * (0.3 + 0.5 * fract(wid * 7.0)));
				vec3 cc = mix(vec3(0.85, 0.8, 0.68), vec3(hash12(vec2(wid, 1.0)), hash12(vec2(wid, 2.0)), hash12(vec2(wid, 3.0))) * 0.8, 0.4);
				glass = mix(glass, cc * 0.7, curtain);
				// grade (comum em casa e térreo)
				float bars = step(0.7, fract(wid * 13.0)) * step(fi, 1.0) * step(0.5, abs(fract(wl.x / 0.12) - 0.5) * 2.0 + 0.4);
				vec3 fc = (st == 5 || st == 6) ? vec3(0.32, 0.22, 0.14) : vec3(0.93, 0.92, 0.9);
				col = mix(glass, fc, max(frame, bars * 0.0));
				col = mix(col, vec3(0.15), bars * (1.0 - frame) * step(0.6, fract(wl.x / 0.12)));
				rough = mix(0.08, 0.7, frame);
				float lit = step(fract(wid * 3.7), 0.5);
				vec3 lamp = mix(vec3(1.0, 0.78, 0.48), vec3(0.85, 0.92, 1.0), step(0.75, fract(wid * 5.3)));
				emit += lamp * lit * cv_night * 1.6 * (1.0 - frame);
				h = 1.0 - frame;
			}
			// ar-condicionado de janela ao lado de parte das janelas (prédio e sobrado)
			if ((st == 0 || st == 12) && !is_ground && inb > 0.5) {
				float acx0 = bw * 0.5 + ww * 0.5 + 0.12;
				float ac = box2(vec2(bu, fv), vec2(acx0, sill + 0.05), vec2(acx0 + 0.72, sill + 0.5)) * step(hash12(vec2(bi * 3.1 + seed * 17.0, fi * 1.7)), 0.22);
				if (ac > 0.5) {
					float grill = step(0.5, fract((bu - acx0) / 0.05));
					col = vec3(0.86, 0.84, 0.78) * (0.85 + 0.1 * grill) * (0.9 + 0.1 * fine);
					rough = 0.6;
					h = grill;
					win = 0.0;
				}
				// mancha de água escorrida embaixo do aparelho
				float drip_ac = box2(vec2(bu, fv), vec2(acx0 + 0.3, sill - 1.6), vec2(acx0 + 0.42, sill + 0.05)) * step(hash12(vec2(bi * 3.1 + seed * 17.0, fi * 1.7)), 0.22);
				col *= 1.0 - drip_ac * 0.15 * smoothstep(sill - 1.6, sill, fv);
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
	// idade do quarteirão (uns 220 m): bairro novo e limpo ou antigo, com tinta gasta, barrado,
	// umidade subindo da base e pichação no térreo
	float age = hash12(floor(wpos.xz / 220.0) + 0.5);
	if (wall && (st == 0 || st == 12 || st == 11 || st == 14) && L >= 2.0) {
		// barrado pintado (comum em casa e muro): faixa de baixo em cor mais escura
		if ((st == 0 || st == 14) && hash12(vec2(seed * 7.0, 2.0)) < 0.45) {
			float bh = 0.9 + 0.3 * hash12(vec2(seed, 4.0));
			vec3 bc = mix(base * 0.62, vec3(0.42, 0.36, 0.3), step(0.6, hash12(vec2(seed, 5.0))));
			col = mix(col, bc * (0.9 + 0.12 * fine), step(v, bh) * (1.0 - step(v, 0.0)));
			col = mix(col, col * 0.85, step(abs(v - bh), 0.03));
		}
		// tinta descascando (mostra o reboco cinza)
		float peel = smoothstep(0.72, 0.76, vnoise(vec2(u, v) * 1.3 + seed * 23.0)) * smoothstep(0.45, 0.9, age);
		col = mix(col, vec3(0.6, 0.58, 0.54) * (0.85 + 0.2 * fine), peel * 0.8);
		// umidade subindo do chão, em onda
		float damp = 1.0 - smoothstep(0.0, 0.25, v - (0.35 + 0.5 * vnoise(vec2(u * 0.7, seed * 9.0))) * age);
		col *= 1.0 - damp * 0.22 * age;
		// pichação no térreo dos quarteirões mais velhos
		if (age > 0.62 && v > 0.5 && v < 2.4) {
			float zone = step(0.55, vnoise(vec2(u * 0.25, seed * 31.0)));
			vec2 gq = vec2(u / 0.55, (v - 0.5) / 0.9);
			vec2 gi = floor(gq);
			vec2 gf = fract(gq);
			float k = hash12(gi + seed * 3.0);
			// traços retos e angulosos de cada letra
			float s1 = abs(gf.x - (0.2 + 0.6 * k)) ;
			float s2 = abs(gf.y - gf.x * (k > 0.5 ? 1.0 : -1.0) - (k > 0.5 ? 0.0 : 1.0));
			float s3 = abs(gf.y - 0.15 - 0.7 * fract(k * 7.0));
			float stroke = min(min(s1, s2 * 0.7), s3 * (fract(k * 13.0) > 0.5 ? 1.0 : 9.0));
			float tag = (1.0 - smoothstep(0.04, 0.07, stroke)) * zone * step(gi.y, 0.5) * step(0.25, k);
			vec3 ink = fract(k * 5.0) > 0.8 ? vec3(0.55, 0.12, 0.1) : vec3(0.06, 0.06, 0.07);
			col = mix(col, ink, tag * 0.85);
		}
	}
	// sujeira de chão e escorridos
	if (wall && st != 2 && st != 15) {
		float grime = (1.0 - smoothstep(0.0, 0.7, v)) * 0.25;
		float streak = smoothstep(0.55, 0.85, vnoise(vec2(u * 1.5, v * 0.12) + seed * 17.0)) * (0.08 + 0.18 * age);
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
	vec3 nb = abs(det) * NORMAL - grad * 0.03;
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
