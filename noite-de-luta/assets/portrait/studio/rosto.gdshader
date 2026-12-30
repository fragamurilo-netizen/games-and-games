shader_type canvas_item;
// Rosto do FaceGen 5. A pessoa inteira, do alto da cabeça aos ombros, é uma foto só: luz, poro, orelha,
// pescoço e trapézio são dela. Cada vértice já está no lugar deste atleta e UV é a posição na cabeça média,
// onde olhos, nariz e boca de todas as pessoas coincidem. Todas foram feitas na mesma luz de estúdio, por
// isso as partes se misturam sem retoque. O que muda aqui é cor, idade, marcas, fios, roupa e tinta.
uniform sampler2D base_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D eyes_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D nose_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D mouth_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D hair_map : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform sampler2D beard_map : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform sampler2D age_map : hint_default_white, filter_linear_mipmap, repeat_disable;   // razão das rugas, 0,5 = pele igual
uniform sampler2D brow_map : hint_default_white, filter_linear_mipmap, repeat_disable;  // razão da expressão, metade de cima
uniform sampler2D smile_map : hint_default_white, filter_linear_mipmap, repeat_disable; // metade de baixo e a boca aberta, no canto
uniform sampler2D ink_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D parts_mask : filter_linear, repeat_disable;   // olhos, nariz, boca, distância do rosto
uniform sampler2D detail_mask : filter_linear, repeat_disable;  // globo, sobrancelha, lábio, couro cabeludo
uniform sampler2D relief_mask : filter_linear, repeat_disable;  // barba, orelha
uniform vec4 sheet = vec4(0.0, 0.0, 1.0, 1.0);   // canto e lado da textura em alturas de cabeça média
uniform vec4 hair_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 beard_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 ink_box = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool has_hair = false;
uniform bool has_beard = false;
uniform bool has_ink = false;
uniform float low_lod = 5.0;
uniform vec3 tint_base = vec3(0.7, 0.5, 0.4);
uniform vec3 tint_eyes = vec3(0.7, 0.5, 0.4);
uniform vec3 tint_nose = vec3(0.7, 0.5, 0.4);
uniform vec3 tint_lips = vec3(0.7, 0.5, 0.4);
uniform vec3 pigment = vec3(0.7, 0.5, 0.4);
uniform vec3 iris = vec3(0.3, 0.2, 0.1);
uniform vec3 iris_from = vec3(0.3, 0.2, 0.1);     // cor média da íris na foto
uniform vec4 iris_spot = vec4(0.3975, 0.3848, 0.6025, 0.3848);
uniform vec3 hair = vec3(0.1);
uniform vec3 hair_mean = vec3(0.1);
uniform vec4 beard = vec4(0.1, 0.1, 0.1, 1.0);     // cor e densidade
uniform vec3 beard_from = vec3(0.1);
uniform float lip_shave = 0.0;                    // 1: barba sem bigode
uniform vec4 brow_tone = vec4(0.1, 0.1, 0.1, 0.0); // cor e quanto troca
uniform vec4 lip_color = vec4(0.0);
uniform vec4 fuzz = vec4(0.0);      // raspado do couro, sombra da barba, grisalho, semente
uniform vec4 marks = vec4(0.0);     // sardas, pinta x, pinta y, marcas de espinha
uniform vec4 scar_track = vec4(0.0);
uniform vec4 lids = vec4(0.0);      // olheira, rubor, oleosidade, densidade do cabelo
uniform vec4 years = vec4(0.0);     // força do mapa de idade, da expressão em cima e embaixo
uniform vec4 key_light = vec4(0.0, 1.0, 0.0, 0.0); // direção, intensidade, contraste e tomada
uniform vec3 healing = vec3(0.0);
uniform vec2 eye_focus = vec2(0.0);
uniform vec3 garment = vec3(0.05);
uniform vec3 project;
uniform vec2 chin_at = vec2(0.5, 0.763);
varying vec2 projected;

void vertex() {
	projected = (VERTEX - project.yz) / project.x + vec2(0.5, 0.0);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

#include "res://assets/portrait/studio/revelacao.gdshaderinc"

// Média larga sem quadriculado: B-spline cúbica sobre um nível baixo do mipmap.
vec3 broad(sampler2D map, vec2 uv, float lod) {
	vec2 size = vec2(textureSize(map, int(lod)));
	vec2 p = uv * size - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 a = (p + w1 / g0 - 0.5) / size;
	vec2 b = (p + w3 / g1 + 1.5) / size;
	return (textureLod(map, vec2(a.x, a.y), lod).rgb * g0.x + textureLod(map, vec2(b.x, a.y), lod).rgb * g1.x) * g0.y
		+ (textureLod(map, vec2(a.x, b.y), lod).rgb * g0.x + textureLod(map, vec2(b.x, b.y), lod).rgb * g1.x) * g1.y;
}

// Troca a cor da pele como se trocasse a melanina: multiplica a luz que ela devolve. O brilho da lâmpada
// não passa pela pele, então continua branco, e um clareamento forte não estoura.
vec3 repaint(vec3 c, vec3 source, vec3 goal, float amount) {
	vec3 gain = clamp(goal / max(source, vec3(0.03)), 0.12, 2.6);
	vec3 painted = c * gain;
	float shine = max(0.0, luma(c) - luma(source) * 1.04);
	painted += shine * max(vec3(0.0), 1.0 - gain) * 0.55;
	vec3 over = max(painted - 0.86, vec3(0.0));
	painted = min(painted, vec3(0.86)) + over / (1.0 + over * 4.0);
	return mix(c, painted, amount);
}

float spot(vec2 d, vec2 r) {
	vec2 q = d / r;
	return exp(-dot(q, q));
}

float cells(vec2 p, float rare) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float best = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float n = grain_at(i + o);
			vec2 c = o + vec2(n, grain_at(i + o + 17.3)) - f;
			best = max(best, step(rare, n) * (1.0 - smoothstep(0.06, 0.17 + 0.22 * n, length(c))) * (0.45 + 0.55 * n));
		}
	}
	return best;
}

// A luz larga continua a da pessoa de base; da outra vêm o desenho, o relevo e o detalhe fino.
vec3 blend_part(vec3 c, sampler2D map, vec2 uv, vec3 tint, float m, float globe, inout vec3 low) {
	if (m <= 0.002) {
		return c;
	}
	vec3 own = broad(map, uv, low_lod);
	vec3 fine = texture(map, uv).rgb;
	vec3 fit = repaint(own, tint, tint_base, 1.0);
	vec3 aim = mix(low, fit, 0.80 * smoothstep(0.25, 0.9, m));
	vec3 gain = aim / max(own, vec3(0.012));
	// O branco do olho não escurece nem clareia com a pele em volta.
	gain = mix(gain, vec3(mix(1.0, luma(gain), 0.35)), globe);
	vec3 moved = clamp(fine * gain, 0.0, 1.0);
	float k = smoothstep(0.10, 0.60, m);
	low = mix(low, aim, k);
	return mix(c, moved, k);
}

// Tinge fio de foto pela claridade: o desenho da mecha vem da foto, a cor é a da ficha. Multiplicar canal a
// canal daria azul e laranja, porque fio preto quase não tem cor própria.
vec3 dye(vec3 fiber, vec3 from, vec3 to) {
	float source = max(luma(from), 0.02);
	float goal = max(luma(to), 0.012);
	float lift = goal / source;
	float rel = luma(fiber) / source;
	// Reflexo de fio preto é forte em relação à média; ao clarear, o contraste volta ao de um cabelo claro.
	float knee = mix(2.6, 0.9, smoothstep(1.3, 4.0, lift));
	rel = rel > 1.0 ? 1.0 + knee * (1.0 - exp(-(rel - 1.0) / knee)) : pow(rel, mix(1.0, 0.42, smoothstep(1.5, 4.0, lift)));
	vec3 c = to * rel;
	// A luz que a cutícula devolve é da lâmpada, não do pigmento.
	float gloss = max(0.0, rel - 1.25) * goal;
	c = mix(c, vec3(luma(c)), clamp(gloss * 1.6, 0.0, 0.45));
	return mix(c, fiber, 0.35 * exp(-3.0 * abs(log(lift))));
}

// Dentes e fundo da boca aberta: um recorte da foto, mais escuro perto dos lábios.
vec4 mouth_inside(vec2 q, vec4 shade) {
	vec3 c = texture(smile_map, clamp(q, vec2(0.015, 0.03), vec2(0.985, 0.97)) * vec2(0.25, 0.125)).rgb;
	vec2 edge = min(q, 1.0 - q);
	c *= mix(0.42, 1.0, smoothstep(0.0, 0.16, edge.y)) * mix(0.35, 1.0, smoothstep(0.0, 0.14, edge.x));
	return vec4(c * shade.rgb * key_light.y, shade.a * smoothstep(0.0, 0.07, edge.y));
}

void fragment() {
	if (UV.x < -0.5) {
		COLOR = mouth_inside(UV + 2.0, COLOR);
	} else {
	vec2 at = UV * sheet.zw + sheet.xy;
	float px = max(fwidth(at.x), fwidth(at.y));
	float fine_fade = 1.0 - smoothstep(0.0019, 0.0052, px);
	vec4 photo = texture(base_map, UV);
	float alpha = min(1.0, photo.a * 2.012);
	float cloth = clamp(photo.a * 2.0 - 1.0, 0.0, 1.0);
	vec4 parts = texture(parts_mask, UV);
	vec4 detail = texture(detail_mask, UV);
	vec4 relief = texture(relief_mask, UV);
	vec3 low = broad(base_map, UV, low_lod);
	vec3 c = photo.rgb;
	float globe = detail.r;
	float lip = detail.b;
	c = blend_part(c, nose_map, UV, tint_nose, parts.g, 0.0, low);
	c = blend_part(c, mouth_map, UV, tint_lips, parts.b, 0.0, low);
	vec2 eye_uv = UV - vec2(eye_focus.x * smoothstep(0.12, 0.72, globe), 0.0) / sheet.zw;
	c = blend_part(c, eyes_map, eye_uv, tint_eyes, parts.r, globe, low);
	float dx = at.x - 0.501;
	float side = dx < 0.0 ? -1.0 : 1.0;
	float skin_area = (1.0 - globe) * (1.0 - cloth);
	// ---- idade e expressão: o relevo que a contração e os anos deixam na pele ----
	vec3 lines = vec3(1.0);
	if (years.x > 0.003) {
		lines *= mix(vec3(1.0), texture(age_map, UV).rgb * 2.0, years.x);
	}
	float half_way = smoothstep(0.41, 0.49, at.y);
	if (years.y > 0.003) {
		lines *= mix(vec3(1.0), texture(brow_map, UV).rgb * 2.0, years.y * (1.0 - half_way));
	}
	if (years.z > 0.003) {
		lines *= mix(vec3(1.0), texture(smile_map, UV).rgb * 2.0, years.z * half_way);
	}
	c *= mix(vec3(1.0), lines, skin_area);
	// ---- tom de pele ----
	float brow = detail.g * smoothstep(0.10, 0.45, 1.0 - luma(c) / max(0.03, luma(low))) * (1.0 - globe);
	float flesh = skin_area * (1.0 - 0.45 * lip) * (1.0 - 0.75 * brow);
	c = repaint(c, tint_base, pigment, flesh);
	low = repaint(low, tint_base, pigment, 1.0 - cloth);
	float tone = luma(pigment);
	// ---- marcas de cada um ----
	float open_skin = skin_area * (1.0 - lip) * (1.0 - brow);
	if (marks.x > 0.0) {
		float where = spot(vec2(abs(dx) - 0.085, at.y - 0.475), vec2(0.105, 0.060)) + 0.8 * spot(vec2(dx, at.y - 0.455), vec2(0.045, 0.05)) + 0.30 * spot(vec2(dx, at.y - 0.27), vec2(0.17, 0.05));
		float f = max(cells(at * 74.0 + fuzz.w * 31.0, 0.52), 0.7 * cells(at * 121.0 + fuzz.w * 57.0, 0.62));
		c *= 1.0 - vec3(0.20, 0.34, 0.44) * f * clamp(where, 0.0, 1.0) * marks.x * open_skin;
	}
	if (marks.w > 0.0) {
		vec2 q = vec2(abs(dx) - 0.135, at.y - 0.56);
		float where = spot(q, vec2(0.055, 0.075)) * open_skin;
		float pit = cells(at * 66.0 + fuzz.w * 13.0, 0.62);
		float rim = cells(at * 66.0 + fuzz.w * 13.0 + vec2(-0.10, -0.13), 0.62);
		c *= 1.0 - marks.w * where * (vec3(0.20, 0.26, 0.26) * pit - vec3(0.10) * rim);
		c *= mix(vec3(1.0), vec3(1.03, 0.95, 0.94), marks.w * where);
	}
	if (marks.z > 0.0) {
		vec2 q = at - marks.yz;
		float m = 1.0 - smoothstep(0.0036, 0.0060 + px, length(q * vec2(1.0, 1.15)));
		c *= 1.0 - vec3(0.52, 0.62, 0.66) * m * skin_area;
	}
	if (scar_track.w > 0.0) {
		// Cicatriz curta, um pouco mais clara e lisa que a pele. Na sobrancelha ela abre uma falha nos fios.
		bool split = abs(scar_track.x) > 0.5;
		vec2 q = split ? vec2(dx - 0.132 * sign(scar_track.x), at.y - 0.337) : vec2(dx - scar_track.y, at.y - 0.44 - scar_track.z);
		float turn = split ? 1.15 * sign(scar_track.x) : 0.65 * side;
		vec2 line = vec2(q.x * cos(turn) + q.y * sin(turn), q.y * cos(turn) - q.x * sin(turn));
		line.y += 0.0011 * sin(line.x * 330.0 + fuzz.w * 9.0);
		vec2 size = vec2(split ? 0.013 : 0.017, 0.0016 + 0.45 * px);
		float body = spot(line, size) * (1.0 - globe);
		float edge = spot(line + vec2(0.0, 0.0026), size) * (1.0 - globe);
		c = mix(c, low * vec3(1.07, 1.02, 1.02), 0.66 * body);
		c *= 1.0 - 0.10 * edge;
	}
	// Olheira, rubor e oleosidade: pouca coisa, sempre em cima do que a foto já tem.
	float under = spot(vec2(abs(dx) - 0.098, at.y - 0.427), vec2(0.046, 0.019)) * open_skin;
	c *= 1.0 - lids.x * under * vec3(0.17, 0.21, 0.15);
	float blush = (spot(vec2(abs(dx) - 0.150, at.y - 0.505), vec2(0.06, 0.055)) + spot(vec2(dx, at.y - 0.535), vec2(0.045, 0.03)) + 0.6 * relief.g) * open_skin;
	c *= 1.0 + lids.y * blush * vec3(0.035, -0.055, -0.045);
	float fleck = luma(c) / max(0.02, luma(low)) - 1.0;
	c += (1.0 - c) * lids.z * open_skin * smoothstep(0.03, 0.22, fleck) * vec3(0.20, 0.19, 0.18) * (1.0 - parts.a);
	c *= 1.0 + min(lids.z, 0.0) * open_skin * smoothstep(0.03, 0.22, fleck) * 0.16;
	// ---- sobrancelha: acompanha a cor do cabelo quando ele é claro, ruivo ou grisalho ----
	if (fuzz.z > 0.3) {
		c = mix(c, vec3(luma(c)) * 0.75 + 0.20 * low, brow * 0.55 * smoothstep(0.3, 1.0, fuzz.z));
	}
	if (brow_tone.a > 0.01) {
		vec3 tinted = mix(vec3(luma(brow_tone.rgb)), brow_tone.rgb, 0.72);
		vec3 strand = min(tinted, low * 0.80) * (0.50 + 0.75 * luma(c) / max(0.05, luma(low)));
		c = mix(c, strand, brow * brow_tone.a);
	}
	// ---- íris ----
	if (globe > 0.02) {
		vec2 eye = eye_uv * sheet.zw + sheet.xy - (dx < 0.0 ? iris_spot.xy : iris_spot.zw);
		float radius = length(eye);
		float soft = clamp(px, 0.0012, 0.005);
		float ring = (1.0 - smoothstep(0.0186 - soft, 0.0186 + soft, radius)) * smoothstep(0.0062 - soft, 0.0062 + soft, radius);
		// O desenho das fibras vem da foto; a cor, da ficha. O reflexo da lâmpada continua branco.
		float glint = smoothstep(0.55, 0.85, luma(c));
		float fibre = luma(c) / max(luma(iris_from), 0.03);
		vec3 tinted = mix(vec3(luma(iris)), iris, 0.82) * (fibre > 1.0 ? 1.0 + 0.8 * (1.0 - exp(1.0 - fibre)) : mix(fibre, sqrt(fibre), 0.35));
		c = mix(c, tinted, ring * (1.0 - glint) * smoothstep(0.2, 0.8, globe));
	}
	if (lip_color.a > 0.0) {
		c = mix(c, lip_color.rgb * (0.30 + luma(c) / max(0.12, luma(low))), lip * lip_color.a * 0.40);
	}
	// ---- tatuagem de pescoço, clavícula e peito ----
	if (has_ink) {
		vec2 q = (projected - chin_at - ink_box.xy) / ink_box.zw;
		if (all(greaterThanEqual(q, vec2(0.0))) && all(lessThanEqual(q, vec2(1.0)))) {
			vec3 ink = texture(ink_map, q).rgb;
			float where = smoothstep(0.10, 0.45, parts.a) * smoothstep(0.62, 0.72, at.y) * (1.0 - cloth);
			// Tinta velha dentro da pele: esverdeada, sem preto puro, e o brilho da pele passa por cima.
			vec3 stain = mix(vec3(luma(ink)), ink, 0.8) * vec3(0.76, 0.75, 0.735) + vec3(0.24, 0.25, 0.265);
			c *= mix(vec3(1.0), stain, where * (1.0 - 0.35 * smoothstep(0.04, 0.25, luma(c) - luma(low))));
		}
	}
	if (cloth > 0.003) {
		vec3 fabric = garment * (0.42 + 5.2 * luma(photo.rgb));
		c = mix(c, clamp(fabric, 0.0, 1.0), cloth);
	}
	// ---- cabelo e barba rentes: o fio curto escurece e esfria a pele, ponto a ponto ----
	float speck = mix(1.0, 0.80 + 0.40 * grain_at(floor(at * vec2(880.0, 760.0)) + fuzz.w * 57.0), fine_fade);
	if (fuzz.x > 0.0) {
		float shaved = detail.a * fuzz.x * speck;
		c = mix(c, mix(low * vec3(0.50, 0.53, 0.58), hair, 0.45), clamp(shaved, 0.0, 0.9) * (1.0 - cloth));
	}
	if (fuzz.y > 0.0) {
		float shadow = relief.r * fuzz.y * (1.0 - lip) * speck;
		c = mix(c, mix(low * vec3(0.56, 0.60, 0.66), beard.rgb, 0.30), clamp(shadow, 0.0, 0.7));
	}
	// ---- barba ----
	float whisker = 0.0;
	if (has_beard) {
		vec2 q = (UV - beard_rect.xy) / beard_rect.zw;
		if (all(greaterThanEqual(q, vec2(0.0))) && all(lessThanEqual(q, vec2(1.0)))) {
			vec4 b = texture(beard_map, q);
			float cover = b.a * (1.0 - lip_shave * (1.0 - smoothstep(0.098, 0.128, abs(dx))) * smoothstep(0.535, 0.553, at.y) * (1.0 - smoothstep(0.606, 0.628, at.y)));
			cover = pow(cover, exp2(1.5 - 1.5 * beard.a));
			vec3 strand = dye(b.rgb, beard_from, beard.rgb);
			// Grisalho entra por fios, primeiro no queixo; todo branco, a barba guarda o volume da foto.
			float gray = smoothstep(0.95 - 1.15 * fuzz.z, 1.25 - 1.0 * fuzz.z, grain_at(floor(vec2(at.x * 300.0, at.y * 130.0))) * 0.75 + 0.35 * spot(vec2(dx, at.y - 0.77), vec2(0.09, 0.06)));
			strand = mix(strand, dye(b.rgb, beard_from, vec3(0.50, 0.49, 0.475)), gray * smoothstep(0.02, 0.25, fuzz.z));
			c = mix(c, strand, cover);
			alpha = max(alpha, cover);
			whisker = cover;
		}
	}
	// ---- recuperação clínica: a mesma marca passa de arroxeada a ocre ----
	if (healing.x > 0.0) {
		float age = clamp((healing.y - 1.0) * 0.5, 0.0, 1.0);
		float amount = 1.0 - age * 0.76;
		vec2 ep = vec2(dx - healing.z * 0.103, at.y - 0.385);
		vec2 center = ep - vec2(0.021 * healing.z, 0.032);
		vec2 spread = vec2(0.075, 0.038);
		if (healing.x == 1.0) {
			center = ep - vec2(0.024 * healing.z, -0.042);
			center.y += center.x * healing.z * 0.23;
			spread = vec2(0.056, 0.030);
		} else if (healing.x == 2.0) {
			center = vec2(dx - healing.z * 0.018, at.y - 0.474);
			spread = vec2(0.046, 0.063);
		}
		float peri = spot(center - vec2(0.0, 0.012 + 0.021 * age), spread * 1.43);
		float weight = clamp(1.0 - globe - 0.85 * lip, 0.0, 1.0) * amount * clamp(0.52 * spot(center, spread) + 0.64 * peri, 0.0, 1.0);
		weight *= 0.86 + 0.28 * pigment_field(at * 61.0);
		c *= mix(vec3(1.0), mix(vec3(0.62, 0.34, 0.52), vec3(0.94, 0.81, 0.52), age), weight);
		c += weight * vec3(0.06, 0.004, 0.010) * (1.0 - age);
		if (healing.x == 1.0) {
			float seam = center.y + 0.003 + 0.0025 * sin(181.0 * center.x + fuzz.w);
			float stroke = spot(vec2(center.x, seam), vec2(0.032, max(0.0036, px * 0.59)));
			c = mix(c, vec3(0.245, 0.031, 0.022), stroke * amount * (1.0 - globe));
			c += vec3(0.16, 0.09, 0.075) * spot(vec2(center.x, seam + 0.006), vec2(0.035, 0.0031)) * amount * (1.0 - globe);
		}
	}
	// ---- cabelo: a camada já traz a sombra que ele faz na testa e na nuca ----
	if (has_hair) {
		vec2 q = (UV - hair_rect.xy) / hair_rect.zw;
		if (all(greaterThanEqual(q, vec2(0.0))) && all(lessThanEqual(q, vec2(1.0)))) {
			vec4 s = texture(hair_map, q);
			float cover = pow(s.a, exp2(-0.9 * lids.w));
			vec3 strand = dye(s.rgb, hair_mean, hair);
			float gray = smoothstep(0.95 - 1.15 * fuzz.z, 1.30 - 1.0 * fuzz.z, grain_at(floor(at * vec2(420.0, 90.0))) * 0.70 + 0.32 * smoothstep(0.13, 0.21, abs(dx)));
			strand = mix(strand, dye(s.rgb, hair_mean, vec3(0.50, 0.49, 0.475)), gray * smoothstep(0.02, 0.25, fuzz.z));
			float total = cover + alpha * (1.0 - cover);
			c = (strand * cover + c * alpha * (1.0 - cover)) / max(0.002, total);
			alpha = total;
		}
	}
	c *= key_light.y;
	if (key_light.w > 0.0) {
		// Capa e coletiva: a mesma foto sob refletores de arena.
		float outline = 1.0 - textureLod(base_map, UV + vec2(side, -0.7) * 0.020, 3.0).a * 2.0;
		c = session_light(c, (projected.x - 0.5) / 0.225, key_light.w, clamp(outline, 0.0, 1.0) * 0.45 * (1.0 - smoothstep(0.55, 0.9, at.y)));
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), alpha);
	}
}
