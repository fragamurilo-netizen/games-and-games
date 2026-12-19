shader_type canvas_item;
// Recorte fotográfico por pontos anatômicos. Uma passagem por tamanho
// solicitado. O resultado é armazenado, não há shader de geração na lista.
uniform sampler2D sheet_a : filter_linear, repeat_disable;
uniform sampler2D sheet_b : filter_linear, repeat_disable;
uniform vec4 base;
uniform vec4 crown;
uniform vec4 hair_cut;
uniform vec3 tint_hair;
uniform vec4 orbit;
uniform vec4 alar;
uniform vec4 lips;
uniform vec3 profile;
uniform vec4 bounds;
uniform vec4 landmarks;
uniform vec4 skull;
uniform vec4 build;
uniform vec4 gaze;
uniform vec4 features;
uniform vec4 light;
uniform vec3 tint_base;
uniform vec3 tint_eyes;
uniform vec3 tint_nose;
uniform vec3 tint_lips;
uniform vec3 pigment;
uniform vec3 hair;
uniform vec3 iris;
uniform vec3 healing;
uniform vec4 neck_profile;
uniform float sample_radius;
uniform sampler2D torso_map : filter_linear_mipmap, repeat_disable;
uniform vec4 physique;
uniform vec4 surface;
uniform vec3 garment;
uniform vec3 trim;
uniform vec3 throat_color;
uniform vec4 braids;
uniform float collar_lift;
uniform vec4 sculpt;

vec4 lookup(vec2 xy, float page) {
	vec2 uv = xy / 1254.0;
	return page > 0.5 ? texture(sheet_b, uv) : texture(sheet_a, uv);
}

// O foco é definido antes de reduzir a foto para o cache. Sem esta etapa,
// um único poro ou fio pode ocupar a pupila inteira a 48 px.
vec4 layer(vec2 xy, float page) {
	if (sample_radius <= 0.0) {
		return lookup(xy, page);
	}
	vec2 d1 = vec2(sample_radius);
	vec2 d2 = vec2(sample_radius, -sample_radius);
	return 0.25 * (lookup(xy - d1, page) + lookup(xy + d1, page)
		+ lookup(xy - d2, page) + lookup(xy + d2, page));
}

float ramp(float y, float a, float b) {
	return clamp((y - a) / (b - a), 0.0, 1.0);
}

float oval(vec2 p, vec2 radius, float core) {
	return 1.0 - smoothstep(core, 1.0, length(p / radius));
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Curva de exposição contínua de preto a branco. O pivô é a média
// das maçãs do rosto de cada recorte. Mantém a reflexão no olho e o
// pigmento dos lábios mesmo quando muda a luz da parte central.
vec3 transfer(vec3 c, vec3 reference, vec3 target) {
	float y0 = luma(c);
	float r = luma(reference);
	float t = luma(target);
	float gain = t * (1.0 - r) / max(r * (1.0 - t), 0.001);
	float y1 = y0 * gain / (1.0 + y0 * (gain - 1.0));
	float chroma = clamp(1.0 + 0.74 * (t - r), 0.69, 1.25);
	float weight = y1 * (1.0 - y1) / max(0.05, t * (1.0 - t));
	vec3 neutral = vec3(y1) + (c - y0) * chroma;
	return clamp(neutral + weight * ((target - t) - (reference - r) * chroma), 0.0, 1.0);
}

vec3 match_skin(vec3 c, vec3 ref) {
	return transfer(c, ref, tint_base);
}

// Transição contínua sobre cada ponto medido, sem descontinuidades de
// inclinação no nariz, no maxilar ou na garganta.
float soft_hinge(float d) {
	float t = clamp((d + 0.026) / 0.052, 0.0, 1.0);
	return t * t * 0.026 + max(0.0, d - 0.026);
}

float spot(vec2 p, vec2 extent) {
	vec2 q = p / extent;
	return exp(-dot(q, q));
}

// O quadro termina nas clavículas. O trapézio nasce atrás da mandíbula,
// sobe com a massa do atleta e desce até o início do deltoide.
vec4 shoulders(vec4 head, vec2 p) {
	float chin = landmarks.w;
	float x = abs(p.x);
	float y = p.y;
	float neck = neck_profile.y;
	float fem = neck_profile.z;
	float bulk = physique.x;
	float mass = clamp(0.58 * bulk + 0.22 * physique.y + 0.32 * neck_profile.w, 0.0, 1.0);
	float definition = clamp(0.74 + 0.16 * physique.z + 0.22 * physique.y - 0.93 * physique.w, 0.35, 1.0);
	// A textura de anatomia compartilhada com a galeria termina aqui
	// logo abaixo da clavícula. Diâmetro cervical e deltoides têm escalas
	// independentes para evitar esticar a base do maxilar nos pesados.
	float source_neck = mix(55.0, 49.0, fem);
	float spread = 405.0 - 78.0 * mass - 34.0 * build.y;
	float outside = max(0.0, x - neck);
	float width = min(1.0, x / neck) * source_neck + spread * outside;
	float at_shoulder = smoothstep(0.116, 0.41, x);
	float pitch = 3.9 * build.w * p.x + (mass * 9.0 - build.z * 6.5) * at_shoulder;
	float py = 22.5 + (y - chin) * (345.0 + 12.0 * fem) + pitch;
	// Variação de largura das alças e profundidade do corte frontal.
	// A transformação pára antes da silhueta do ombro.
	float seam_area = fem * smoothstep(36.0, 81.0, py) * (1.0 - smoothstep(82.0, 133.0, width));
	py += (surface.w - 0.52) * 26.0 * seam_area * (1.0 - smoothstep(32.0, 79.0, width));
	width += surface.y * 7.0 * seam_area * smoothstep(38.0, 61.0, width);
	float px = mix(317.0, 316.0, fem) + sign(p.x) * width;
	vec2 uv = vec2(px, clamp(py, 4.0, 145.0) + fem * 627.0) / 1254.0;
	// Mip explícito para a amostra nas bordas, onde a derivada da
	// coordenada muda entre o retrato e a região transparente.
	vec4 sample_body = textureLod(torso_map, uv, max(0.0, log2(max(1.0, sample_radius * 2.94))));
	float cut = chin - 0.031 - collar_lift;
	float aa = 0.0016 + 0.002 * sample_radius;
	float jaw_limit = neck + 0.146 * smoothstep(0.0, 0.217 - 0.63 * collar_lift, cut - y);
	float outline = 1.0 - smoothstep(jaw_limit - aa, jaw_limit + aa, x);
	float overlap = smoothstep(cut - 0.073, cut - 0.017, y);
	float side = smoothstep(neck * 0.52, neck * 1.02, x);
	float fade = smoothstep(chin + 0.012 - 0.068 * side, chin + 0.112 - 0.11 * side, y);
	float head_a = head.a * outline * (1.0 - fade);
	float body_a = sample_body.a * overlap;
	// Um segmento contínuo sob a mandíbula evita que o limite da
	// textura apareça como degrau na lateral do pescoço.
	float neck_edge = neck - 0.003 + 0.009 * smoothstep(chin-0.055, chin, y);
	float throat = (1.0 - smoothstep(neck_edge - aa, neck_edge + aa, x)) * overlap;
	body_a = max(body_a, throat);
	float a = head_a + body_a * (1.0 - head_a);
	if (a < 0.001 || head_a >= 0.999) {
		return vec4(head.rgb, a);
	}
	vec3 reference = mix(vec3(0.753, 0.541, 0.404), vec3(0.769, 0.545, 0.384), fem);
	vec3 throat_sample = transfer(throat_color, tint_base, pigment);
	vec3 tone = throat_sample * clamp(luma(pigment) / max(luma(throat_sample), 0.085), 0.87, 1.62);
	vec3 target = mix(pigment, tone, 0.48);
	// O filete especular da foto de corpo inteiro é mais largo do que
	// um pixel na ficha. Recupera a luz difusa antes de mapear o tom.
	vec3 diffuse = textureLod(torso_map, uv, 2.05).rgb;
	float highlight = smoothstep(0.63, 0.91, luma(sample_body.rgb)) * smoothstep(0.20, 0.34, x);
	vec3 material_skin = mix(sample_body.rgb, diffuse, 0.65 * highlight);
	// O topo da placa já traz o próprio recorte de luz. Trocar apenas
	// essa faixa pela pele adjacente evita uma segunda linha clara
	// embaixo do maxilar quando a largura do pescoço é ajustada.
	float lateral = smoothstep(source_neck - 8.0, source_neck - 1.0, width);
	lateral *= (1.0 - smoothstep(source_neck + 2.0, source_neck + 9.0, width))
		* (1.0 - smoothstep(17.0, 38.0, py));
	vec2 inset = uv - vec2(sign(p.x) * 7.0 / 1254.0, 0.0);
	material_skin = mix(material_skin, textureLod(torso_map, inset, 0.8).rgb, 0.88 * lateral);
	vec3 body = transfer(material_skin, reference, target);
	body = mix(body, 0.83 * body + 0.13 * target, highlight);
	// A luz tangente recorta o esternocleidomastoideo. A sombra sob o
	// queixo acompanha o pescoço em vez de pintar um semicírculo fixo.
	float shadow = spot(vec2(x, y - chin + 0.018), vec2(neck * 0.96, 0.121));
	float falloff = 0.91 - 0.30 * shadow - 0.042 * p.x;
	falloff -= 0.07 * spot(vec2(x - neck * 0.77, y - chin), vec2(0.058, 0.071));
	float relief = 1.0 + (definition - 0.38) * 0.33 * (luma(sample_body.rgb) - 0.50);
	body *= falloff * relief;
	if (fem > 0.5) {
		// Alças, costuras e decote do top de competição usam as cores
		// do equipamento sem tingir a pele nem a trança que passa à frente.
		vec3 cloth = sample_body.rgb;
		float lum = luma(cloth);
		float accent = smoothstep(0.051, 0.143, cloth.r - 2.0 * cloth.g + cloth.b);
		accent *= 1.0 - smoothstep(-0.014, 0.035, cloth.g - cloth.b);
		float fabric = (1.0 - smoothstep(0.018, 0.088, cloth.r - cloth.g))
			* (1.0 - smoothstep(0.21, 0.46, lum));
		float coverage = max(fabric, accent) * smoothstep(28.0, 39.0, py);
		vec3 material = mix(cloth, (garment + vec3(0.047)) * lum * 2.5, 0.73);
		material = mix(material, trim * lum * 2.81, accent * 0.97);
		body = mix(body, material, coverage);
	}
	return vec4((head.rgb * head_a + body * body_a * (1.0 - head_a)) / a, a);
}

void fragment() {
	float y = UV.y;
	float x = UV.x - 0.5;
	float side = x < 0.0 ? -1.0 : 1.0;
	float ax = abs(x);
	float eyes = landmarks.x;
	float nose = landmarks.y;
	float mouth = landmarks.z;
	float chin = landmarks.w;
	// Larguras locais e transição para o pescoço. A orelha se projeta
	// sem alargar a órbita, e o trapézio varia separado da mandíbula.
	float jaw = oval(vec2(0.0, y - mouth - 0.04), vec2(1.0, 0.16), 0.2);
	float zygoma = oval(vec2(0.0, y - nose + 0.03), vec2(1.0, 0.125), 0.1);
	float ear = smoothstep(0.18, 0.285, ax) * zygoma;
	float neck = smoothstep(chin - 0.137, chin - 0.019, y);
	float shoulder = smoothstep(chin + 0.023, 1.015, y);
	float width = 1.0 + 0.076 * skull.x + 0.078 * skull.y * jaw + 0.043 * skull.z * zygoma + 0.089 * skull.w * ear;
	// Suaviza a junção só nos lados. O queixo fica inteiro, mesmo sob
	// uma barba mais larga que o pescoço.
	float outside = smoothstep(0.073, 0.181, ax);
	width = mix(width, neck_profile.x, neck * outside);
	float torso = 1.12 + 0.043 * build.y + neck_profile.w * 0.03;
	width = mix(width, torso, shoulder * mix(0.45, 1.0, outside));
	width *= 1.0 + (physique.x - 0.44) * (0.044 * zygoma + 0.068 * jaw) * (1.0 - neck);
	float dx = x / width;
	dx += build.w * 0.010 * jaw;
	float dy = y + outside * shoulder * (build.z * 0.063 * ax + neck_profile.w * 0.008);
	// Topo do crânio, pupilas, columela, linha dos lábios, queixo e gola.
	float forehead = (base.y - bounds.x) / (eyes - 0.026);
	float bridge_slope = (profile.x - base.y) / (nose - eyes);
	float lips_slope = (profile.y - profile.x) / (mouth - nose);
	float jaw_slope = (profile.z - profile.y) / (chin - mouth);
	float throat_slope = (bounds.y - profile.z) / (1.0 - chin);
	float sy = bounds.x + forehead * max(0.0, dy - 0.026);
	sy += (bridge_slope - forehead) * soft_hinge(dy - eyes);
	sy += (lips_slope - bridge_slope) * soft_hinge(dy - nose);
	sy += (jaw_slope - lips_slope) * soft_hinge(dy - mouth);
	sy += (throat_slope - jaw_slope) * soft_hinge(dy - chin);
	sy = min(sy, bounds.y);
	// A arcada segue a inclinação da pálpebra e a altura do supercílio.
	float ridge = oval(vec2(abs(dx) - 0.10, y - eyes + 0.055), vec2(0.109, 0.054), 0.12);
	sy += (sculpt.y * 5.9 + sculpt.x * (abs(dx) - 0.096) * 57.0) * ridge;
	float sx = base.x + dx * 418.0;
	vec4 original = layer(vec2(clamp(sx, bounds.z, bounds.w), sy), base.w);
	vec3 c = original.rgb;
	float alpha = original.a;
	// Retira manchas finas em planos de pele lisa. A diferença de
	// luminância protege os contornos de barba, gola e tranças.
	if (y > chin && alpha > 0.98 && sample_radius < 0.68) {
		vec2 pos = vec2(sx, sy);
		vec2 delta = vec2(1.62, 0.67);
		vec2 other = vec2(-delta.y, delta.x);
		vec3 mean = 0.25 * (lookup(pos + delta, base.w).rgb + lookup(pos - delta, base.w).rgb
			+ lookup(pos + other, base.w).rgb + lookup(pos - other, base.w).rgb);
		float similar = 1.0 - smoothstep(0.031, 0.086, abs(luma(mean - c)));
		c = mix(c, mean, similar * 0.42 * smoothstep(chin, chin + 0.055, y));
	}
	// Encaixa o corte nas têmporas, acima das sobrancelhas. Manter
	// a espessura original dos fios onde as fontes têm larguras diferentes.
	float top = 1.0 - smoothstep(0.229, 0.301, y);
	float hair_y = sy;
	if (top > 0.0) {
		float ratio = dx < 0.0 ? hair_cut.z : hair_cut.w;
		ratio = mix(1.0, ratio, 0.85 + 0.15 * smoothstep(0.1, 0.22, y));
		float crown_volume = 1.0 - smoothstep(0.066, 0.255, y);
		float hair_x = dx * 418.0 * ratio / (1.0 + surface.y * 0.068 * crown_volume);
		hair_y = mix(hair_cut.x, crown.y - 47.0, ramp(y, 0.026, 0.258));
		hair_y += 47.0 * ramp(y, 0.258, eyes);
		hair_y += surface.y * 6.5 * sin(3.14159 * ramp(y, 0.026, 0.258));
		if (abs(hair_x) < 176.0) {
			vec4 strand = layer(vec2(crown.x + hair_x, hair_y), crown.w);
			c = mix(c, match_skin(strand.rgb, tint_hair), top);
			alpha = mix(alpha, strand.a, top);
		} else {
			alpha *= 1.0 - top;
		}
	}
	alpha *= smoothstep(0.022, 0.033, y);
	// Olhos em par. A distância entre as pupilas e a abertura das
	// pálpebras variam sem duplicar as sobrancelhas.
	vec2 e = vec2(dx - side * (base.z / 418.0 + 0.009 * gaze.z), y - eyes);
	e.y += side * 0.0018 * build.w - gaze.w * 0.11 * side * e.x;
	float eye_mask = oval(e + vec2(0.0, -0.005), vec2(0.099, 0.058), 0.58);
	if (eye_mask > 0.0) {
		vec2 local = e * vec2(418.0 / (1.0 + 0.096 * gaze.x), 418.0 / (1.0 + 0.12 * gaze.y));
		vec2 pupil = orbit.xy + vec2(side * orbit.z, 0.0);
		vec3 brow = match_skin(layer(pupil + local, orbit.w).rgb, tint_eyes);
		float ring = oval(local, vec2(7.7, 6.2), 0.76) * smoothstep(2.0, 4.3, length(local));
		// O anel de íris recebe matiz sem apagar o reflexo do difusor.
		float reflection = luma(brow);
		vec3 color = iris * 0.65 + vec3(reflection * 0.49);
		brow = mix(brow, color, ring * 0.53 * (1.0 - smoothstep(0.35, 0.68, reflection)));
		c = mix(c, brow, eye_mask);
	}
	// Nariz independente da largura do rosto. O recorte termina antes
	// do bigode do doador e suaviza para cima, na ponte nasal.
	vec2 n = vec2(dx, y - nose);
	n.x += 0.006 * build.w * smoothstep(eyes, nose, y);
	float nostril = oval(n + vec2(0.0, 0.027), vec2(0.107, 0.078), 0.65);
	nostril *= 1.0 - smoothstep(0.011, 0.037, n.y);
	if (nostril > 0.0) {
		vec2 local = n * vec2(418.0 / (1.0 + 0.15 * features.x), 418.0 / (1.0 + 0.09 * features.y));
		vec3 bridge = layer(alar.xy + local, alar.w).rgb;
		c = mix(c, match_skin(bridge, tint_nose), nostril);
	}
	vec2 p = vec2(dx, y - mouth + 0.003 * build.w * side * smoothstep(0.0, 0.08, ax));
	float pout = oval(p, vec2(0.136, 0.06), 0.62);
	if (pout > 0.0) {
		vec2 local = p * vec2(418.0 / (1.0 + 0.106 * features.z), 418.0 / (1.0 + 0.143 * features.w));
		vec3 lip = layer(lips.xy + local, lips.w).rgb;
		c = mix(c, match_skin(lip, tint_lips), pout);
	}
	// A mesma pigmentação alcança orelhas, pescoço e ombros. A camisa
	// grafite fica neutra e os fios não recebem a tinta da pele.
	float lum = luma(c);
	float scalp = hair_cut.y > 0.0 ? 1.0 - smoothstep(hair_cut.y - 12.0, hair_cut.y + 12.0, hair_y - ax * 61.0) : 0.0;
	scalp *= 1.0 - smoothstep(0.204, 0.296, y);
	scalp *= 1.0 - smoothstep(0.32, 0.63, lum);
	// A pele na sombra continua com o mesmo subtom da bochecha.
	float skin = smoothstep(-0.004, 0.128, (c.r - c.b) / (0.18 + lum)) * (1.0 - scalp);
	skin *= smoothstep(0.012, 0.129, lum) * (1.0 - 0.63 * smoothstep(0.84, 1.0, lum));
	c = mix(c, transfer(c, tint_base, pigment), skin);
	c = mix(c, hair * (0.24 + lum) + vec3(0.48 * lum), scalp * 0.45);
	c += vec3(0.11) * light.w * scalp;
	c *= 1.0 - surface.x * 0.17 * scalp - ridge * (0.084 * sculpt.x + 0.076 * sculpt.z);
	float temple = spot(vec2(abs(dx) - 0.163, y - eyes - 0.015), vec2(0.048, 0.033));
	float folds = (0.5 + 0.5 * sin(490.0 * y + 17.0 * abs(dx))) * temple;
	c *= 1.0 - light.z * (0.113 * folds + 0.035 * ridge);
	float stubble = smoothstep(mouth - 0.012, chin - 0.038, y) * (1.0 - smoothstep(chin - 0.025, chin + 0.004, y));
	stubble *= 1.0 - neck_profile.z;
	c *= 1.0 - surface.z * 0.14 * stubble;
	c += vec3(0.054) * stubble * light.w * (1.0 - skin);
	c += vec3(0.02, 0.011, 0.006) * sculpt.w * zygoma * outside * skin;
	// Recuperação da lesão registrada na carreira. Mesmo lado e três
	// estágios de cicatrização da versão desenhada.
	if (healing.x > 0.0) {
		float k = (4.0 - healing.y) / 3.0;
		vec2 ep = vec2(dx - healing.z * 0.104, y - eyes);
		if (healing.x == 1.0) {
			ep.y += 0.044 + ep.x * healing.z * 0.35;
			k *= oval(ep, vec2(0.022, 0.006), 0.14);
		} else if (healing.x == 2.0) {
			k *= oval(n + vec2(0.0, 0.025), vec2(0.052, 0.068), 0.0);
		} else {
			k *= oval(ep - vec2(0.0, 0.033), vec2(0.091, 0.053), 0.04);
		}
		c *= vec3(1.0) - k * vec3(0.19, 0.37, 0.27);
	}
	if (y > chin - 0.186) {
		vec4 bust = shoulders(vec4(c, alpha), vec2(x, y));
		float lock = 0.0;
		if (braids.w > 0.0) {
			float origin = x < 0.0 ? braids.x : braids.y;
			float progress = ramp(y, chin, 1.0);
			float center = mix(origin, braids.z, sin(progress * 1.86));
			float radius = braids.w * (1.0 - 0.27 * progress);
			float strand_x = mix(dx, x / (neck_profile.x + 0.078 * progress), smoothstep(chin - 0.094, chin + 0.059, y));
			vec4 braid = layer(vec2(base.x + strand_x * 418.0, sy), base.w);
			lock = (1.0 - smoothstep(radius - 3.0, radius + 4.0, abs(abs(strand_x) * 418.0 - center))) * braid.a;
			c = braid.rgb;
		}
		c = mix(bust.rgb, c, lock);
		alpha = max(bust.a, lock);
	}
	// Um painel frontal amplo, preenchimento abaixo da mandíbula e
	// refletor frio lateral dão leitura aos cabelos contra fundos escuros.
	float rim = smoothstep(0.171, 0.281, abs(dx)) * (1.0 - smoothstep(0.57, chin, y));
	float key = oval(vec2(dx + 0.03, y - 0.39), vec2(0.34, 0.51), 0.10);
	float shade = 1.0 + light.x * x - 0.17 * smoothstep(chin, 1.0, y);
	shade += 0.044 * light.y * key - 0.041 * outside * zygoma;
	c *= shade;
	float level = luma(c);
	float fill = (1.0 - smoothstep(0.23, 0.63, level)) * smoothstep(0.0, 0.175, level);
	c += vec3(0.019, 0.021, 0.025) * fill * (0.55 + 0.45 * key);
	c += vec3(0.032, 0.041, 0.06) * rim * (1.0 - level);
	c += (level - 0.35) * (0.041 + light.z * 0.05);
	c -= 0.28 * max(c - 0.80, vec3(0.0));
	COLOR = vec4(clamp(c, 0.0, 1.0), alpha);
}
