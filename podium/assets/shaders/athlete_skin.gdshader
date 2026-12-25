shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
#define ROSTO
#include "rosto.gdshaderinc"
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"
uniform vec3 beard_col : source_color = vec3(0.05, 0.03, 0.02);
uniform float eye_t = 1.34;        // altura dos olhos, na medida do tronco (c1.z)
uniform float freckles = 0.0;       // sardas nas maçãs e no nariz
uniform float stubble = 0.0;        // barba por fazer
uniform vec4 moles = vec4(9.0);     // duas pintas: (x, y) e (x, y) em metros a partir do meio dos olhos
uniform float shod = 0.0;
// marcas e acessórios pintados na pele (Extras): tatuagens, mangas de compressão, munhequeiras, fitas e faixa de cabeça
uniform ivec4 tattoo = ivec4(0);    // estilo no braço esquerdo, no direito, na panturrilha e no pescoço (0 = sem)
uniform float tattoo_seed = 0.0;
uniform vec3 ink_col : source_color = vec3(0.045, 0.06, 0.085);
uniform vec4 sleeve = vec4(0.0);    // manga de compressão: braço esq., braço dir., perna esq., perna dir.
uniform vec3 sleeve_col : source_color = vec3(0.05);
uniform vec2 wrist = vec2(0.0);     // munhequeira esq. e dir. (largura em metros)
uniform vec3 wrist_col : source_color = vec3(1.0);
uniform vec4 tape = vec4(0.0);      // fita: joelho esq., joelho dir., punhos, faixa abaixo do joelho
uniform vec3 tape_col : source_color = vec3(0.1, 0.5, 0.9);
uniform float headband = 0.0;
uniform vec3 headband_col : source_color = vec3(1.0);           // com tênis, o pé não precisa ser desenhado
uniform sampler2D poros : filter_linear_mipmap_anisotropic, repeat_enable;

// Tinta da tatuagem em p (metros ao longo do membro, metros de frente para trás). k escolhe o desenho.
float ink(int k, vec2 p, float u) {
	p += tattoo_seed * vec2(3.1, 1.7);
	if (k == 1) { // braceletes: duas ou três faixas com ziguezague
		float a = 0.0;
		for (int i = 0; i < 3; i++) {
			float c = 0.30 + 0.075 * float(i);
			float w = i == 1 ? 0.006 : 0.012;
			float z = 0.006 * (abs(fract(p.y * 55.0) - 0.5) - 0.25) * float(i == 1);
			a = max(a, 1.0 - smoothstep(w, w + 0.0015, abs(u - c + z / 0.55)  * 0.55));
		}
		return a;
	}
	if (k == 4) { // linhas de escrita no antebraço
		float row = fract(p.y * 62.0);
		float on = step(0.25, row) * step(row, 0.62) * step(0.58, u) * step(u, 0.88) * step(0.0, p.y);
		float word = step(0.32, noise2(vec2(floor(p.y * 62.0) * 7.0, p.x * 55.0)));
		float stroke = 0.55 + 0.45 * noise2(p * vec2(900.0, 300.0));
		return on * word * stroke * step(abs(p.y - 0.012), 0.03);
	}
	if (k == 5) { // geométrica: malha de triângulos vazados
		vec2 g = p * 52.0;
		g.x += 0.5 * floor(g.y);
		vec2 f = fract(g) - 0.5;
		float tri = max(abs(f.x) * 1.7 + f.y, -f.y * 2.0);
		float line = 1.0 - smoothstep(0.035, 0.06, abs(tri - 0.36));
		float keep = step(0.42, hash2(floor(g) + 11.0));
		return line * keep * smoothstep(0.10, 0.16, u) * (1.0 - smoothstep(0.50, 0.56, u));
	}
	// ornamental: faixas onduladas que se cruzam, com falhas (manga inteira = 2, meia manga = 3)
	vec2 q = p * 34.0 + 5.0 * vec2(noise2(p * 19.0), noise2(p * 19.0 + 4.3));
	float l1 = abs(sin(q.x * 1.9 + sin(q.y * 1.3) * 1.6));
	float l2 = abs(sin(q.y * 2.3 + cos(q.x * 0.9) * 1.9));
	float body = 1.0 - smoothstep(0.16, 0.26, min(l1, l2));
	body = max(body, smoothstep(0.66, 0.72, noise2(p * 46.0)) * 0.9);
	body *= smoothstep(0.30, 0.44, noise2(p * 13.0 + 2.0));
	float lim = k == 3 ? 1.0 - smoothstep(0.44, 0.50, u) : 1.0 - smoothstep(0.90, 0.95, u);
	return body * lim * smoothstep(0.06, 0.12, u);
}

void fragment() {
	float ct = cover_top();
	float cb = cover_bot();
	if (max(ct, cb) > 0.018) {
		discard;
	}
	if (shod > 0.5 && c1.w < -0.55) {
		discard;
	}
	// a cor guardada é a da foto; o albedo é mais fundo e mais quente
	// pele escura não pode afundar no preto: quanto mais escuro o tom, menos a curva aperta
	float slum = dot(skin_col, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(skin_col * 1.16 + vec3(0.022, 0.012, 0.008), mix(pow(skin_col, vec3(1.18)), skin_col * 1.04, 0.55), smoothstep(0.08, 0.42, slum)) * vec3(0.80, 0.735, 0.70);
	float rough = mix(0.68, 0.3, wet);
	float skinny = 1.0;
	vec4 sd = texture(skin_detail, vec3(suv.x, 1.0 - suv.y, skin_layer));
	c *= mix(vec3(1.0), pow(max(sd.rgb * 2.0, vec3(0.0)), vec3(2.2)), mix(0.45, 0.75, smoothstep(0.08, 0.42, slum)));
	// articulações e extremidades um pouco mais quentes
	c = mix(c, c * vec3(1.05, 0.86, 0.82), 0.35 * step(0.5, abs(c1.w)));
	c = mix(c, lip_col, COLOR.r * 0.8);
	float lipm = COLOR.r;
	c = mix(c, mix(c, vec3(0.9, 0.72, 0.66), 0.45), COLOR.g);
	float hs = noise2(suv * 900.0);
	c = mix(c, hair_col * (0.8 + 0.4 * hs), clamp(COLOR.b * scalp * (0.85 + 0.3 * hs), 0.0, 1.0));
	// por baixo dos fios a barba é cheia: de longe lê como barba, não como pontinhos
	float bbase = smoothstep(0.16, 0.80, COLOR.a * beard);
	c = mix(c, beard_col * (0.8 + 0.5 * hs), clamp(max(COLOR.a * beard * (0.75 + 0.5 * hs), bbase * 0.9), 0.0, 0.96));
	if (cap > 0.5 && COLOR.b > 0.35) {
		c = cap_col;
		rough = 0.35;
		skinny = 0.0;
	}
	// meia e luva
	float ds = sock > 0.0 && c0.z < 0.5 ? (c1.y - (1.0 - sock)) * limbs_m : -1.0;
	if (c1.w < -0.5 && sock > 0.0) {
		ds = 1.0;
	}
	if (ds > 0.0) {
		float rib = 0.94 + 0.06 * sin(c1.y * limbs_m * 900.0);
		c = sock_col * rib;
		c = mix(c, trim_col, step(0.018, ds) * step(ds, 0.03));
		rough = 0.9;
		skinny = 0.0;
	}
	// tatuagens: tinta azul-escura que deixa a pele aparecer
	bool lft = c0.x > 0.0;
	if (skinny > 0.5 && c0.z > 0.5 && c1.w < 0.5) {
		int tk = lft ? tattoo.x : tattoo.y;
		if (tk > 0) {
			float am = ink(tk, vec2(c1.x * arm_m, c0.y), c1.x);
			c = mix(c, mix(ink_col, c, 0.22), am * 0.86);
			rough = mix(rough, 0.62, am);
		}
	}
	if (skinny > 0.5 && c0.z < 0.5 && c0.w < 0.5 && tattoo.z > 0 && c1.y > 0.56 && c1.y < 0.9 && lft == (tattoo_seed > 0.5)) {
		float am2 = ink(tattoo.z, vec2(c1.y * limbs_m, c0.y), (c1.y - 0.5) * 2.0) * step(c0.y, 0.02);
		c = mix(c, mix(ink_col, c, 0.22), am2 * 0.86);
	}
	if (skinny > 0.5 && tattoo.w > 0 && c0.w > 0.02 && c0.w < 0.9 && c1.z > 0.99 && c1.z < 1.09 && lft == (tattoo_seed < 0.5) && c0.y < 0.03) {
		// pequeno desenho no lado do pescoço
		vec2 np = vec2(c1.z * torso_m, c0.y) * 1.6;
		float am3 = ink(2, np, 0.5) * smoothstep(0.30, 0.50, abs(c0.x)) * (1.0 - smoothstep(0.2, 0.9, c0.w));
		c = mix(c, mix(ink_col, c, 0.22), am3 * 0.8);
	}
	// manga de compressão no braço e na perna: malha lisa, com a costura e o punho
	float sl = 0.0;
	if (c0.z > 0.5 && c1.w < 0.5) {
		sl = (lft ? sleeve.x : sleeve.y) * step(0.16, c1.x) * step(c1.x, 0.965);
	} else if (c0.z < 0.5 && c0.w < 0.5 && c1.w > -0.5) {
		sl = (lft ? sleeve.z : sleeve.w) * step(0.535, c1.y) * step(c1.y, 0.93);
	}
	if (sl > 0.5) {
		float along = c0.z > 0.5 ? c1.x * arm_m : c1.y * limbs_m;
		float knit = 0.93 + 0.07 * sin(along * 2400.0) * sin((c0.y + c0.x * 0.19) * 2400.0);
		c = sleeve_col * knit;
		float cuff = c0.z > 0.5 ? min(c1.x - 0.16, 0.965 - c1.x) * arm_m : min(c1.y - 0.535, 0.93 - c1.y) * limbs_m;
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.008, 0.011, cuff));
		c = mix(c, trim_col, (1.0 - smoothstep(0.002, 0.0035, abs(c0.y + 0.012))) * 0.5);
		rough = 0.55;
		skinny = 0.0;
	}
	// munhequeira felpuda
	if (c0.z > 0.5 && c1.w < 0.5) {
		float ww = lft ? wrist.x : wrist.y;
		float wd = (0.955 - c1.x) * arm_m;
		if (ww > 0.0 && wd > 0.0 && wd < ww) {
			float terry = 0.86 + 0.14 * noise2(vec2(c1.x * arm_m, c0.y + c1.z) * 1500.0);
			c = wrist_col * terry;
			c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.006, min(wd, ww - wd)));
			rough = 0.95;
			skinny = 0.0;
		}
		// esparadrapo no punho: branco, com as voltas da fita
		if (tape.z > 0.5 && c1.x > 0.88) {
			float turn = 0.5 + 0.5 * sin((c1.x * arm_m + c0.y * 0.25) * 420.0);
			c = vec3(0.90, 0.89, 0.86) * (0.9 + 0.1 * turn);
			rough = 0.85;
			skinny = 0.0;
		}
	}
	if (tape.z > 0.5 && c1.w > 0.5 && c0.z > 0.5 && c1.x < 1.06) {
		c = vec3(0.90, 0.89, 0.86);
		rough = 0.85;
		skinny = 0.0;
	}
	// fita elástica colorida no joelho e faixa abaixo da patela
	if (c0.z < 0.5 && c0.w < 0.5 && c1.w > -0.5 && skinny > 0.5) {
		float kt = lft ? tape.x : tape.y;
		float side = abs(c0.x);
		if (kt > 0.5 && c1.y > 0.30 && c1.y < 0.66 && c0.y > -0.02) {
			float s1 = 1.0 - smoothstep(0.045, 0.052, abs(side - 0.60 - 0.5 * (c1.y - 0.48) * (c1.y - 0.48)));
			float s2 = 1.0 - smoothstep(0.045, 0.052, abs(side - 0.36 + 0.5 * (c1.y - 0.48) * (c1.y - 0.48)));
			float on = max(s1, s2 * step(0.36, c1.y));
			c = mix(c, tape_col * (0.9 + 0.1 * noise2(vec2(c1.y, side) * 900.0)), on);
			rough = mix(rough, 0.8, on);
		}
		if (tape.w > 0.5 && abs(c1.y - 0.555) < 0.018) {
			c = vec3(0.07, 0.07, 0.08);
			rough = 0.8;
			skinny = 0.0;
		}
	}
	// faixa de cabeça
	if (headband > 0.5 && c0.w > 0.6) {
		float hy = (c1.z - eye_t) * torso_m;
		if (hy > 0.046 && hy < 0.082) {
			c = headband_col * (0.88 + 0.12 * noise2(vec2(c0.x, c0.y * 5.0) * 260.0));
			c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.005, min(hy - 0.046, 0.082 - hy)));
			rough = 0.95;
			skinny = 0.0;
		}
	}
	if (glove > 0.0 && c0.z > 0.5 && c1.x > 1.0 - glove * 0.2) {
		c = glove_col;
		rough = 0.6;
		skinny = 0.0;
	}
	// sulcos e volumes do corpo, poros e suor
	float cv = clamp(cav, -1.0, 1.0);
	if (skinny > 0.5) {
		c *= mix(vec3(1.0), vec3(0.55, 0.42, 0.38), max(cv, 0.0) * 0.85);
		c *= 1.0 + 0.18 * max(-cv, 0.0);
		c *= 0.92 + 0.16 * noise2(suv * 38.0);
		vec4 po = texture(poros, suv * 9.0);
		vec4 po2 = texture(poros, suv * 31.0 + 0.37);
		c *= 0.92 + 0.12 * po.a + 0.05 * po2.a;
		NORMAL = relief(NORMAL, VERTEX, suv, po.rgb, 0.22);
		NORMAL = relief(NORMAL, VERTEX, suv * 3.44, po2.rgb, 0.10);
		rough = mix(rough, 0.46, 0.45 * noise2(suv * 90.0) * smoothstep(-0.2, 0.6, -cv + 0.2));
		// rosto: maçãs, nariz e orelhas mais corados, olheira leve, testa e nariz mais lisos e brilhantes
		float hw = smoothstep(0.4, 0.9, c0.w);
		if (hw > 0.0) {
			float hx = abs(c0.x) * 0.19;
			float dy = (c1.z - eye_t) * torso_m;
			float fr = smoothstep(0.0, 0.05, c0.y);
			float blush = exp(-(pow((hx - 0.047) / 0.024, 2.0) + pow((dy + 0.042) / 0.024, 2.0))) * fr;
			float nose = exp(-(pow(hx / 0.017, 2.0) + pow((dy + 0.040) / 0.022, 2.0))) * fr;
			float ear = smoothstep(0.066, 0.080, hx) * (1.0 - smoothstep(0.03, 0.06, abs(dy + 0.012)));
			c = mix(c, c * vec3(1.12, 0.80, 0.77), clamp(0.6 * blush + 0.5 * nose + 0.22 * ear, 0.0, 1.0) * 0.6 * hw);
			// sardas, pintas e barba por fazer
			if (freckles > 0.0) {
				vec2 fp = vec2(c0.x * 0.19, c1.z * torso_m) * 520.0;
				vec2 fi = floor(fp);
				float fd = length(fract(fp) - 0.5 - 0.3 * (vec2(hash2(fi), hash2(fi + 7.3)) - 0.5));
				float fz = max(blush, nose * 0.9) + 0.25 * exp(-pow((dy - 0.04) / 0.03, 2.0));
				float dot_ = (1.0 - smoothstep(0.10, 0.24, fd)) * step(0.45, hash2(fi + 3.1)) * clamp(fz * 1.6, 0.0, 1.0) * fr;
				c = mix(c, c * vec3(0.66, 0.50, 0.42), dot_ * freckles * 0.75);
			}
			float sx = c0.x * 0.19;
			float mo = (1.0 - smoothstep(0.0012, 0.0022, length(vec2(sx - moles.x, dy - moles.y)))) + (1.0 - smoothstep(0.0009, 0.0017, length(vec2(sx - moles.z, dy - moles.w))));
			c = mix(c, c * vec3(0.30, 0.22, 0.18), clamp(mo, 0.0, 1.0) * fr * 0.85);
			if (stubble > 0.0) {
				float sn = 0.55 + 0.45 * noise2(vec2(c0.x * 0.19, c1.z * torso_m) * 2600.0);
				c = mix(c, c * vec3(0.66, 0.68, 0.74), COLOR.a * stubble * sn * 0.8);
				rough = mix(rough, 0.7, COLOR.a * stubble * 0.6);
			}
			float under = exp(-(pow((hx - 0.032) / 0.017, 2.0) + pow((dy + 0.015) / 0.008, 2.0))) * fr;
			c *= 1.0 - 0.15 * under * hw;
			float tz = max(exp(-(pow(hx / 0.034, 2.0) + pow((dy - 0.052) / 0.03, 2.0))) * fr, nose);
			rough = mix(rough, 0.46, 0.5 * tz * hw);
			BACKLIGHT = vec3(0.10, 0.02, 0.012) * ear * hw;
		}
		// lábios: úmidos, com as ruguinhas verticais
		float lv = noise2(vec2(c0.x * 0.19 * 1400.0, c1.z * torso_m * 90.0));
		c *= 1.0 - 0.16 * lipm * lv;
		rough = mix(rough, 0.30, lipm * 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, mix(0.50, 0.36, smoothstep(0.08, 0.42, slum)), skinny);
	SSS_STRENGTH = 0.22 * skinny;
	AO = 1.0 - 0.45 * max(cv, 0.0) * skinny;
	float near = max(max(ct, cb), -1.0);
	float edge = smoothstep(-0.016, 0.0, near) * skinny;
	ALBEDO *= 1.0 - 0.38 * edge * edge;
	AO *= 1.0 - 0.5 * edge;
	AO_LIGHT_AFFECT = 0.35;
}
