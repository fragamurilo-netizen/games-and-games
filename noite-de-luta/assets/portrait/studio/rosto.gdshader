shader_type canvas_item;
// Rosto da 3.86. Cada vértice da malha já está no lugar deste atleta; UV é a
// posição na cabeça média, onde olhos, nariz e boca de todos os doadores
// coincidem. Por isso as partes se misturam sem recorte: a luz larga vem da
// base e só o detalhe fino (poros, cílios, contorno) vem de cada doador.
uniform sampler2D base_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D eyes_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D nose_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D mouth_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D hair_map : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform sampler2D beard_map : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform sampler2D parts_mask : filter_linear, repeat_disable;   // olhos, nariz, boca
uniform sampler2D detail_mask : filter_linear, repeat_disable;  // globo, sobrancelha, lábio, couro cabeludo
uniform sampler2D relief_mask : filter_linear, repeat_disable;  // normal xy, barba, orelha
uniform sampler2D age_map : filter_linear_mipmap, repeat_disable;
uniform vec4 hair_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 beard_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool has_hair = false;
uniform bool has_beard = false;
uniform float low_lod = 5.0;
uniform vec3 tint_base = vec3(0.7, 0.5, 0.4);
uniform vec3 tint_eyes = vec3(0.7, 0.5, 0.4);
uniform vec3 tint_nose = vec3(0.7, 0.5, 0.4);
uniform vec3 tint_lips = vec3(0.7, 0.5, 0.4);
uniform vec3 pigment = vec3(0.7, 0.5, 0.4);
uniform vec3 iris = vec3(0.3, 0.2, 0.1);
uniform vec4 corneas; // centros na projeção do estúdio após o giro
uniform vec2 iris_radius;
uniform vec4 iris_spot = vec4(0.3975, 0.3848, 0.6025, 0.3848);
uniform vec3 hair = vec3(0.1);
uniform vec3 hair_mean = vec3(0.1);
uniform vec4 beard = vec4(0.1, 0.1, 0.1, 1.0);     // cor e densidade
uniform float lip_shave = 0.0;     // 1: barba sem bigode
uniform float beard_mean = 0.22;    // claridade média dos fios na foto do doador
uniform vec4 brow_tone = vec4(0.1, 0.1, 0.1, 0.7);  // cor e densidade
uniform vec4 lip_color = vec4(0.0);
uniform vec4 fuzz = vec4(0.0);      // sombra do couro, sombra da barba, grisalho, semente
uniform vec4 marks = vec4(0.0);     // sardas, pinta x, pinta y, envelhecimento
uniform vec4 scar_track = vec4(0.0);
uniform vec4 optics = vec4(1.0, 0.72, 0.51, 0.81); // brilho, rubor, aspereza, transmissão
uniform vec4 key_light = vec4(0.0, 1.0, 0.0, 0.0); // direção, intensidade, contraste e tomada
uniform vec3 healing = vec3(0.0);
uniform vec2 eye_focus = vec2(0.0); // desvio do olhar no atlas, luz do estúdio fictício
uniform vec4 mentum = vec4(0.0); // largura, avanço do mento, covinha e plano da mandíbula
uniform vec4 planes = vec4(0.0); // órbita, ponte, ângulo do zigoma, tecido da bochecha
uniform vec4 orientation = vec4(0.0); // giro, inclinação, sorriso, contração das pálpebras
uniform vec4 lids = vec4(0.0);      // olheira, órbita, orelha de luta, fundo do olho

uniform vec3 project;
uniform vec4 left_line;
uniform vec4 right_line;
uniform vec4 low_line;
uniform vec2 chin_at = vec2(0.5, 0.763);   // ponta do queixo no plano da foto
uniform float neck_half = 0.20;              // meia largura do pescoço no mesmo plano
varying vec2 projected;

void vertex() {
	projected = (VERTEX - project.yz) / project.x + vec2(0.5, 0.0);
}

// Curva de Hermite em coordenadas da câmera. As duas metades
// compartilham a tangente onde o ramo encontra o corpo mandibular.
float jaw_edge(vec2 a, vec2 b, vec2 d, float y) {
	vec2 gaps = max(vec2(0.020), vec2(b.y - a.y, d.y - b.y));
	vec2 sec = vec2(b.x - a.x, d.x - b.x) / gaps;
	float bend = 0.65 * sec.x + 0.35 * sec.y;
	bool upper = y < b.y;
	vec2 p = upper ? a : b;
	vec2 q = upper ? b : d;
	float span = upper ? gaps.x : gaps.y;
	vec2 m = (upper ? vec2(0.56 * sec.x, bend) : vec2(bend, 1.37 * sec.y)) * span;
	float t = clamp((y - p.y) / span, 0.0, 1.0);
	return mix(p.x, q.x, t * t * (3.0 - 2.0 * t)) + t * (1.0 - t) * (m.x * (1.0 - t) - m.y * t);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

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

// Leva a pele de `source` para `goal` sem perder brilho nem sombra: preto e
// branco ficam no lugar, e o tom médio cai exatamente no pedido.
vec3 repaint(vec3 c, vec3 source, vec3 goal, float amount) {
	source = clamp(source, 0.02, 0.96);
	vec3 k = clamp(log(clamp(goal, 0.02, 0.96)) / log(source), 0.62, 1.55);
	vec3 painted = clamp(pow(clamp(c, 0.002, 1.0), k) * goal / pow(source, k), 0.0, 1.0);
	return mix(c, painted, amount);
}

#include "res://assets/portrait/studio/revelacao.gdshaderinc"

float cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	float best = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float n = grain_at(i + o);
			vec2 c = o + vec2(n, grain_at(i + o + 17.3)) - f;
			best = max(best, step(0.42, n) * (1.0 - smoothstep(0.08, 0.16 + 0.2 * n, length(c))) * (0.45 + 0.55 * n));
		}
	}
	return best;
}

float spot(vec2 d, vec2 r) {
	vec2 q = d / r;
	return exp(-dot(q, q));
}

// Inclinação de uma elevação elíptica no atlas canônico. A direção da
// normal acompanha o relevo local sem gravar outro mapa para cada rosto.
vec2 slope(vec2 uv, vec2 center, vec2 radii) {
	vec2 r = (uv - center) / radii;
	return r * exp(-dot(r, r));
}

vec3 blend_part(vec3 c, vec3 low, sampler2D map, vec2 uv, vec3 tint, float m, inout vec3 low_out) {
	if (m <= 0.002) {
		return c;
	}
	vec3 own = broad(map, uv, low_lod);
	vec3 fine = texture(map, uv).rgb;
	vec3 fit = repaint(own, tint, tint_base, 1.0);
	vec3 aim = mix(low, fit, 0.62 * smoothstep(0.35, 1.0, m));
	vec3 out_color = clamp(fine * aim / max(own, vec3(0.012)), 0.0, 1.0);
	float k = smoothstep(0.12, 0.62, m);
	low_out = mix(low_out, aim, k);
	return mix(c, out_color, k);
}

void fragment() {
	vec2 uv = UV;
	vec2 footprint = fwidth(uv);
	float px = max(footprint.x, footprint.y);
	float grain_fade = 1.0 - smoothstep(0.0021, 0.0062, px);
	float texture_grain = pores(uv + fuzz.w, px);
	vec4 skin_px = texture(base_map, uv);
	// Um triângulo quase de perfil entre o nariz e a boca pode pedir um
	// mipmap que inclui o fundo transparente. Limite a leitura ao nível
	// da luz larga nesse caso, preservando o recorte externo da cabeça.
	if (px > 0.08 && skin_px.a < 0.99 && abs(uv.x - 0.5) < 0.13 && uv.y > 0.43 && uv.y < 0.69) {
		skin_px = textureLod(base_map, uv, low_lod);
	}
	vec3 low = broad(base_map, uv, low_lod);
	vec3 c = skin_px.rgb;
	float alpha = skin_px.a;
	vec4 parts = texture(parts_mask, uv);
	vec4 detail = texture(detail_mask, uv);
	vec4 relief = texture(relief_mask, uv);
	vec3 field = low;
	c = blend_part(c, low, nose_map, uv, tint_nose, parts.g, field);
	c = blend_part(c, low, mouth_map, uv, tint_lips, parts.b, field);
	// Deslocar a íris no branco do olho, preservando a pálpebra e a sobrancelha.
	vec2 eye_uv = uv - vec2(eye_focus.x * smoothstep(0.12, 0.72, detail.r), 0.0);
	c = blend_part(c, low, eyes_map, eye_uv, tint_eyes, parts.r, field);
	float dx = uv.x - 0.501;
	float side = dx < 0.0 ? -1.0 : 1.0;
	float globe = detail.r;
	float lip = detail.b;
	// ---- marcas do tempo: só o relevo fino de uma pele madura ----
	if (marks.w > 0.01) {
		vec3 old = texture(age_map, uv).rgb / max(broad(age_map, uv, low_lod - 0.6), vec3(0.03));
		float keep = (1.0 - globe) * (1.0 - 0.7 * lip) * (1.0 - 0.8 * detail.g);
		c *= mix(1.0, clamp(luma(old), 0.55, 1.35), marks.w * keep);
	}
	// ---- sobrancelhas ----
	float ink = clamp(1.0 - luma(c) / max(0.03, luma(field) * 1.02), 0.0, 1.0);
	float fiber = detail.g * smoothstep(0.10, 0.52, ink) * (1.0 - globe);
	// ---- pigmento ----
	float flesh = 1.0 - 0.93 * globe;
	vec3 skin = repaint(c, tint_base, pigment, flesh * (1.0 - 0.28 * lip));
	field = repaint(field, tint_base, pigment, 1.0);
	// Mancha larga de luz colorida na foto do doador: o matiz volta ao do atleta,
	// e a sombra larga perde um pouco de força. Poros e contorno ficam.
	float wide = max(0.02, luma(field));
	float tone = max(0.02, luma(pigment));
	vec3 even = wide < tone ? pigment * wide / tone : mix(pigment, vec3(1.0, 0.955, 0.915), (wide - tone) / max(0.02, 0.96 - tone));
	even *= pow(tone / wide, 0.16);
	vec3 settle = mix(vec3(1.0), clamp(even / max(field, vec3(0.012)), 0.6, 1.6), 0.62 * flesh * (1.0 - 0.9 * lip));
	skin = clamp(skin * settle, 0.0, 1.0);
	field *= settle;
	// Manchas pequenas de cor (rosa, amarelo) da foto do doador perdem força.
	float sy = luma(skin);
	vec3 plain = sy < tone ? pigment * sy / tone : mix(pigment, vec3(1.0, 0.955, 0.915), (sy - tone) / max(0.02, 0.96 - tone));
	skin = mix(skin, plain, 0.34 * (1.0 - globe) * (1.0 - lip) * (1.0 - relief.a));
	// Contraste de foto comum: a do banco tem relevo e brilho exagerados.
	// Separa o brilho branco da luz doadora do detalhe de pigmentação.
	// O limite local preserva os poros e a ponta do nariz em tons escuros.
	float excess = max(0.0, luma(skin) - 0.59 * luma(field) - 0.44 * tone - 0.049);
	float reflected = excess * excess / (0.112 + excess);
	float over = smoothstep(0.076, 0.34, excess);
	skin = mix(skin, plain, 0.30 * over * flesh * (1.0 - lip));
	skin -= 0.35 * reflected * vec3(0.61, 0.79, 0.84) * flesh * (1.0 - 0.82 * lip);
	float grain = max(0.004, luma(skin)) / max(0.02, luma(field));
	skin *= mix(1.0, pow(grain, -0.06), (1.0 - 0.6 * globe) * (1.0 - 0.8 * detail.g) * (1.0 - 0.5 * lip));
	c = skin;
	if (fiber > 0.0) {
		// A sobrancelha segue a direção de crescimento, curvando nas pontas.
		vec2 stroke = vec2(abs(dx), uv.y + 0.41 * abs(dx) - 1.82 * dx * dx);
		float bristle = grain_at(floor(stroke * vec2(97.0, 544.0)) + fuzz.w);
		vec3 strand = brow_tone.rgb * (0.76 + 1.6 * luma(c));
		strand += field * (0.049 + grain_fade * 0.22 * bristle * bristle);
		c = mix(c, strand, clamp(fiber * (0.19 + 0.56 * brow_tone.a), 0.0, 0.73));
		c = mix(c, field, detail.g * (1.0 - fiber) * 0.5 * clamp(0.62 - brow_tone.a, 0.0, 0.6));
	}
	// ---- íris ----
	if (globe > 0.02) {
		vec2 at = eye_uv - (dx < 0.0 ? iris_spot.xy : iris_spot.zw);
		// A máscara do globo está no atlas. Íris, pupila e reflexos
		// estão no plano óptico e não dobram com a malha da pálpebra.
		float pixel = px;
		if (eye_focus.y > 0.0) {
			vec2 center = dx < 0.0 ? corneas.xy : corneas.zw;
			float scale = 0.020 / max(0.015, dx < 0.0 ? iris_radius.x : iris_radius.y);
			at = (projected - center - vec2(eye_focus.x, 0.0011)) * scale;
			pixel = scale / max(1.0, project.x);
		}
		float radius = length(at);
		float soften = clamp(pixel * 0.64, 0.00125, 0.006);
		float ring = 1.0 - smoothstep(0.020 - soften, 0.020 + soften, radius);
		float y = luma(c);
		float pupil = 1.0 - smoothstep(0.0076 - soften, 0.0076 + soften, radius);
		float polar = atan(at.y, at.x + 0.00001);
		float radial = grain_at(floor(vec2(21.0 * polar, radius * 84.0)) + fuzz.w) - 0.5;
		float arch = at.y - 0.004 * orientation.w - 1.94 * at.x * at.x;
		float shade = 1.0 - smoothstep(-0.014, 0.008, arch);
		// O branco recebe a sombra da pálpebra superior e do canto interno.
		vec3 sclera = mix(c, vec3(y) * vec3(1.009, 0.996, 0.978), 0.72);
		float corner = smoothstep(0.023, 0.048, radius);
		// Freia o branco gravado pelo doador junto ao canto lacrimal.
		float tearduct = smoothstep(0.022, 0.042, -at.x * side);
		sclera = mix(sclera, vec3(0.647, 0.624, 0.599), 0.31);
		sclera = mix(sclera, pigment * vec3(1.18, 0.77, 0.68), 0.46 * tearduct);
		sclera *= 1.0 - 0.24 * smoothstep(0.60, 0.94, y);
		sclera *= 0.967 - 0.33 * shade - 0.25 * corner;
		sclera += vec3(0.043, 0.003, 0.0) * corner;
		// Íris escura na orla e mais clara na parte baixa, oposta à luz.
		float limbus = smoothstep(0.0158, 0.020, radius);
		vec3 iris_color = iris * (0.46 + 0.78 * y + 0.28 * radial * grain_fade);
		float collarette = spot(vec2(radius - 0.0106, 0.0), vec2(0.0022, 1.0));
		iris_color += vec3(0.056, 0.034, 0.009) * collarette * (1.0 + radial * grain_fade);
		iris_color *= (1.0 - 0.62 * limbus) * (1.11 - 0.50 * shade);
		iris_color += vec3(0.059, 0.048, 0.038) * spot(at - vec2(0.003, 0.010), vec2(0.012, 0.007));
		// A foto do doador já traz o olho encarando a lente, com a sombra
		// da pálpebra. A íris recebe a cor do atleta sem perder esse desenho.
		vec3 photo = iris * (0.34 + 1.05 * y) * (1.0 - 0.42 * limbus) * (1.0 + 0.20 * radial * grain_fade);
		vec3 eye = mix(iris_color, photo, 0.62);
		eye = mix(eye, vec3(0.012, 0.011, 0.012) + 0.05 * y, pupil);
		// Caixa de luz frontal: um reflexo só, alto e perto da pupila.
		float blur = max(0.0, min(pixel, 0.012) - 0.003);
		vec2 lamp = at + vec2(0.0035 - key_light.x * 0.006, 0.0062);
		float flash = spot(lamp, vec2(0.0036, 0.0027) + blur * 0.28);
		eye += (1.0 - eye) * vec3(0.97, 0.98, 1.0) * 0.92 * flash / (1.0 + 79.0 * blur);
		vec3 visible = mix(mix(c, sclera, 0.42), eye, ring);
		c = mix(c, visible, smoothstep(0.06, 0.62, globe));
	}
	// ---- lábio ----
	if (lip_color.a > 0.0) {
		vec3 tint = lip_color.rgb * (0.30 + luma(c) / max(0.12, luma(field)));
		c = mix(c, tint, lip * lip_color.a * 0.40);
	}
	// Boca de quem luta, sem cara de batom: o lábio volta para perto do tom da pele, mais escuro e pouco rosado.
	vec3 bare = pigment * vec3(0.96, 0.68, 0.67) * luma(c) / max(0.02, luma(pigment * vec3(0.96, 0.68, 0.67)));
	c = mix(c, mix(vec3(luma(bare)), bare, 0.72) * 0.90, lip * mix(0.92, 0.78, smoothstep(0.22, 0.55, tone)) * (1.0 - 0.25 * lip_color.a));
	float open_skin = (1.0 - globe) * (1.0 - lip) * (1.0 - fiber);
	// Poro e linha fina: o detalhe pequeno da foto ganha força só na pele aberta.
	float pore = luma(skin_px.rgb) / max(0.02, luma(textureLod(base_map, uv, 2.6).rgb));
	// Evita duplicar na pele o nariz e os cílios da pessoa de base.
	float borrowed = max(parts.r, max(parts.g, parts.b));
	float surface = open_skin * (1.0 - detail.a) * (1.0 - relief.b * 0.5) * skin_px.a;
	c *= mix(1.0, clamp(pore, 0.85, 1.16), 0.49 * surface * (1.0 - borrowed) * grain_fade);
	// Substitui a faixa de luz horizontal da testa dos doadores
	// por um plano contínuo. Restitui o poro da própria foto depois
	// da separação de frequências, poupando entradas e sobrancelhas.
	if (uv.y < 0.325 && uv.y > 0.088) {
		float temple = abs(dx) + 0.50 * max(0.0, 0.206 - uv.y);
		float band = smoothstep(0.094, 0.166, uv.y) * (1.0 - smoothstep(0.269, 0.324, uv.y));
		float clear = surface * (1.0 - smoothstep(0.12, 0.201, temple)) * (1.0 - borrowed);
		float lift = 1.024 - 1.31 * dx * dx + 0.14 * (0.25 - uv.y);
		vec3 forehead = mix(field, pigment * lift, 0.86) * clamp(pore, 0.88, 1.12);
		c = mix(c, forehead, (0.60 - 0.16 * marks.w) * band * clear);
	}
	c += texture_grain * 0.031 * surface;
	// Duas frequências de variação de cor subcutânea, estáveis em
	// cada atleta e em cada enquadramento. Não tintam olhos ou barba.
	float warmth = capillaries(uv + fuzz.w, px);
	c += surface * warmth * vec3(0.026, -0.009, -0.013);
	// ---- rubor, olheiras e sardas ----
	float cheek = spot(vec2(abs(dx) - 0.135, uv.y - 0.50), vec2(0.085, 0.060));
	float tip = spot(vec2(dx, uv.y - 0.508), vec2(0.050, 0.040));
	float ear = relief.a;
	float blood = (0.105 + 0.43 * (optics.y - 0.72)) * (cheek + 0.7 * tip) + 0.5 * (optics.w - 0.81) * ear + 0.10 * ear;
	c *= 1.0 + open_skin * blood * vec3(0.24, -0.17, -0.13);
	// Órbita profunda sobre pele clara: reduz o contraste já presente
	// na fotografia antes de projetar a sombra da própria arcada.
	float socket_mask = spot(vec2(abs(dx) - 0.104, uv.y - 0.381), vec2(0.079, 0.047));
	float hollows = 1.0 - smoothstep(0.19, 0.78, luma(c) / max(0.06, tone));
	c += pigment * vec3(0.118, 0.096, 0.091) * hollows * socket_mask * open_skin;
	float under = spot(vec2(abs(dx) - 0.098, uv.y - 0.432 - 0.10 * abs(abs(dx) - 0.098)), vec2(0.050, 0.014));
	c *= 1.0 - open_skin * under * lids.x * vec3(0.20, 0.25, 0.20);
	c *= 1.0 - open_skin * lids.y * 0.16 * spot(vec2(abs(dx) - 0.090, uv.y - 0.352), vec2(0.070, 0.022));
	if (marks.x > 0.0) {
		float zone = clamp(cheek + spot(vec2(dx, uv.y - 0.47), vec2(0.09, 0.05)) + 0.35 * spot(vec2(dx, uv.y - 0.29), vec2(0.15, 0.06)), 0.0, 1.0);
		float dots = cells(uv * 92.0 + fuzz.w * 31.0) * 0.8 + cells(uv * 57.0 + fuzz.w * 11.0) * 0.6;
		c *= 1.0 - open_skin * zone * marks.x * clamp(dots, 0.0, 1.0) * vec3(0.15, 0.27, 0.32);
	}
	if (marks.z > 0.0) {
		vec2 d = uv - marks.yz;
		c *= 1.0 - open_skin * 0.62 * (1.0 - smoothstep(0.0024, 0.0054, length(d))) * vec3(0.72, 0.92, 1.0);
	}
	// ---- cicatriz antiga ----
	if (scar_track.w > 0.5) {
		vec2 center = vec2(0.501 + scar_track.y, 0.47 + scar_track.z);
		vec2 axis = normalize(vec2(1.0, 0.53));
		float half_len = 0.024;
		if (abs(scar_track.x) > 0.5) {
			center = vec2(0.501 + scar_track.x * 0.125, 0.338);
			axis = normalize(vec2(-scar_track.x * 0.42, 1.0));
			half_len = 0.030;
		}
		vec2 rel = uv - center;
		float t = dot(rel, axis) / half_len;
		float d = dot(rel, vec2(-axis.y, axis.x)) + 0.0016 * t * t + 0.0006 * sin(t * 8.0 + fuzz.w * 6.0);
		float tip2 = 1.0 - smoothstep(0.5, 1.0, abs(t));
		float line = tip2 * (1.0 - smoothstep(0.0010, 0.0036, abs(d)));
		vec3 healed = field * vec3(1.06, 1.0, 0.99) + vec3(0.045);
		c = mix(c, healed, 0.72 * line);
		c *= 1.0 - 0.13 * tip2 * (1.0 - smoothstep(0.001, 0.0032, abs(d - 0.0040)));
	}
	// ---- orelha de luta: a concha enche e perde o desenho ----
	if (lids.z > 0.0 && ear > 0.05) {
		float swell = 0.5 + 0.5 * sin(uv.y * 150.0 + 2.2 * sin(uv.x * 190.0) + fuzz.w * 9.0);
		vec3 lump = field * (0.86 + 0.20 * swell) * vec3(1.07, 0.93, 0.91);
		c = mix(c, lump, smoothstep(0.1, 0.8, ear) * lids.z * 0.72 * skin_px.a);
	}
	// Trago e raiz da hélice. O recorte original pode deixar fundo
	// entre a orelha e a têmpora, sobretudo com giro e cabelo curto.
	// Só a faixa de transição recebe pigmento; o miolo continua da foto.
	if (eye_focus.y > 0.0 && abs(dx) > 0.191 && uv.y > 0.365 && uv.y < 0.579) {
		float h = uv.y - 0.451;
		float local_x = abs(dx) - 0.242 + 0.18 * h;
		float fold_side = spot(vec2(local_x, h + 0.007), vec2(0.024, 0.046));
		float attach = length(vec2(local_x / 0.043, (h - 0.009) / 0.073));
		float seal = 1.0 - smoothstep(0.77, 1.05, attach);
		float total = alpha + seal * (1.0 - alpha);
		vec3 cartilage = pigment * vec3(0.89, 0.75, 0.68) * (1.0 - 0.29 * fold_side + 0.045 * texture_grain);
		c = mix(cartilage, c, alpha / max(0.001, total));
		alpha = total;
		float radius = length(vec2((local_x - 0.012) / 0.041, (h - 0.001) / 0.075));
		float top = smoothstep(0.219, 0.247, abs(dx)) * smoothstep(0.392, 0.418, uv.y) * (1.0 - smoothstep(0.408, 0.451, uv.y));
		alpha *= 1.0 - top * smoothstep(0.83, 0.98, radius);
		float helix = 1.0 - smoothstep(0.019, 0.13, abs(radius - 0.822));
		c += vec3(0.086, 0.058, 0.036) * helix * top;
	}
	// ---- fios curtos: sombra do couro e da barba feita ----
	float scalp = detail.a * fuzz.x;
	if (scalp > 0.0) {
		// Na máquina curta há uma linha de implantação e folículos
		// separados. A transição junto à orelha é mais rala.
		float dense = smoothstep(0.63, 0.95, fuzz.x);
		float slick = has_hair ? dense : 0.0;
		vec2 root = vec2(dx * (1.0 + 0.8 * uv.y), uv.y);
		float tuft = grain_at(floor(root * vec2(282.0, 238.0)) + fuzz.w * 91.0) - 0.5;
		float stubble = (grain_at(floor(root * vec2(571.0, 450.0))) - 0.5) * grain_fade;
		float strand = grain_at(floor(vec2(atan(dx, uv.y - 0.05) * 170.0, 3.0))) - 0.5;
		float grainy = mix(0.28 * tuft + 0.43 * stubble, 0.24 * strand, slick);
		float growth = smoothstep(0.29, 0.79, detail.a + 0.24 * grainy);
		float taper = smoothstep(0.18, 0.235, abs(dx)) * smoothstep(0.22, 0.412, uv.y);
		scalp = mix(detail.a, growth, dense) * fuzz.x * (1.0 - 0.52 * taper);
		vec3 stubbly = mix(field * 0.62, hair * mix(1.0, 0.70, dense), mix(0.55, 0.94, dense));
		// Fio escuro rente esfria a pele por baixo. Só escurecer deixava o raspado cor de ferrugem.
		float dark_hair = 1.0 - smoothstep(0.10, 0.30, luma(hair));
		stubbly = mix(stubbly, vec3(luma(stubbly)) * vec3(1.05, 1.0, 0.97), 0.72 * dark_hair);
		stubbly *= 0.52 + 0.66 * luma(c) / max(0.05, luma(field));
		stubbly += vec3(0.040, 0.041, 0.043) * max(0.0, 0.24 - grainy);
		c = mix(c, stubbly, clamp(scalp * (1.0 + grainy), 0.0, 0.98));
	}
	float shadow = relief.b * fuzz.y * (1.0 - lip) * (1.0 - smoothstep(0.76, 0.80, uv.y));
	if (shadow > 0.0) {
		float grainy = 0.78 + 0.44 * grain_at(floor(uv * 640.0) + fuzz.w * 57.0);
		c = mix(c, mix(field * vec3(0.60, 0.63, 0.68), beard.rgb, 0.35), clamp(shadow * grainy, 0.0, 0.6));
	}
	// ---- barba ----
	float whisker = 0.0;
	if (has_beard) {
		vec2 q = (uv - beard_rect.xy) / beard_rect.zw;
		if (all(greaterThanEqual(q, vec2(0.0))) && all(lessThanEqual(q, vec2(1.0)))) {
			vec4 b = texture(beard_map, q);
			// A borda falha antes do miolo. O ruído segue a queda dos fios.
			vec2 flow = uv + vec2(dx * (uv.y - 0.71) * 1.35, 0.0);
			float bristle = (grain_at(floor(flow * vec2(583.0, 153.0)) + fuzz.w) - 0.5) * grain_fade;
			float roots = b.a * (1.0 - b.a);
			float cover = clamp((b.a + 1.22 * roots * bristle) * beard.a, 0.0, 1.0);
			vec2 lip_at = vec2(abs(uv.x - 0.501), uv.y);
			cover *= 1.0 - lip_shave * (1.0 - smoothstep(0.098, 0.128, lip_at.x)) * smoothstep(0.515, 0.535, lip_at.y) * (1.0 - smoothstep(0.612, 0.634, lip_at.y));
			// Barba clara ou grisalha do doador não pode embranquecer a do atleta.
			float y = min(0.62, luma(b.rgb) * 0.22 / max(0.075, beard_mean));
			float black = 1.0 - smoothstep(0.10, 0.34, luma(beard.rgb));
			vec3 dye = mix(beard.rgb, vec3(luma(beard.rgb)) * vec3(1.06, 1.0, 0.95), 0.50 * black) * (1.0 - 0.30 * black);
			vec3 strand = dye * (0.50 + 2.3 * y) + vec3(0.18 * y * y);
			float gray = fuzz.z * smoothstep(0.35, 0.75, grain_at(floor(uv * vec2(420.0, 90.0))) + 0.25 * spot(vec2(dx, uv.y - 0.77), vec2(0.09, 0.05)));
			strand = mix(strand, vec3(0.42 + 0.9 * y), gray);
			strand *= 1.0 + 0.52 * bristle;
			strand += vec3(0.12, 0.118, 0.115) * y * smoothstep(0.12, 0.20, abs(dx));
			c = mix(c, strand, cover);
			whisker = cover * smoothstep(0.02, 0.35, cover);
		}
	}
	// Recuperação clínica. O prontuário dá o tipo e a semana. A mesma
	// marca passa de arroxeada a ocre e perde volume durante a recuperação.
	vec2 injury_slope = vec2(0.0);
	if (healing.x > 0.0) {
		float age = clamp((healing.y - 1.0) * 0.5, 0.0, 1.0);
		float amount = 1.0 - age * 0.76;
		vec2 ep = vec2(dx - healing.z * 0.103, uv.y - 0.385);
		vec2 center = ep - vec2(0.021 * healing.z, 0.032);
		vec2 spread = vec2(0.075, 0.038);
		if (healing.x == 1.0) {
			center = ep - vec2(0.024 * healing.z, -0.042);
			center.y += center.x * healing.z * 0.23;
			spread = vec2(0.056, 0.030);
		} else if (healing.x == 2.0) {
			center = vec2(dx - healing.z * 0.018, uv.y - 0.474);
			spread = vec2(0.046, 0.063);
		}
		float puff = spot(center, spread);
		float peri = spot(center - vec2(0.0, 0.012 + 0.021 * age), spread * 1.43);
		float tissue = clamp(1.0 - globe - 0.85 * lip, 0.0, 1.0);
		float weight = tissue * amount * clamp(0.52 * puff + 0.64 * peri, 0.0, 1.0);
		vec3 bruise = mix(vec3(0.62, 0.32, 0.56), vec3(0.94, 0.81, 0.52), age);
		c *= mix(vec3(1.0), bruise, weight * (0.83 + 0.16 * texture_grain));
		c += weight * vec3(0.084, 0.006, 0.013) * (1.0 - age);
		injury_slope = center / spread * (0.49 * puff * tissue * amount);
		if (healing.x == 1.0) {
			// Borda irregular na arcada, com largura mínima na miniatura.
			float seam = center.y + 0.003 + 0.0025 * sin(181.0 * center.x + fuzz.w);
			float stroke = spot(vec2(center.x, seam), vec2(0.032, max(0.0043, px * 0.59)));
			float lip_edge = spot(vec2(center.x, seam + 0.006), vec2(0.035, 0.0031));
			c = mix(c, vec3(0.245, 0.031, 0.022), stroke * amount * tissue);
			c += vec3(0.19, 0.111, 0.09) * lip_edge * amount * tissue;
		}
	}
	// ---- luz de estúdio: uma direção só para todos os doadores ----
	vec3 n = vec3(relief.rg * 2.0 - 1.0 + injury_slope, 0.0);
	// O mapa médio troca a profundidade medida pela interpolação do
	// crânio em y=230. A normal de uma calota elimina a linha de luz
	// nesse encontro, inclusive nas cabeças raspadas.
	if (uv.y < 0.322) {
		float dome = 1.0 - smoothstep(0.243, 0.322, uv.y);
		dome *= 1.0 - smoothstep(0.152, 0.231, abs(dx));
		n.xy = mix(n.xy, vec2(dx * 3.73, (uv.y - 0.342) * 2.62), 0.93 * dome);
	}
	// Os planos do rosto são independentes dos doadores. Ao sorrir,
	// o zigoma ganha projeção e forma-se o sulco ao lado da comissura.
	float smile = max(0.0, orientation.z);
	float bone = 0.12 * planes.z - 0.091 * planes.w + 0.093 * smile;
	if (uv.y > 0.192 && uv.y < 0.70) {
		vec2 half_face = vec2(abs(dx), uv.y);
		vec2 socket = slope(half_face, vec2(0.101, 0.385), vec2(0.074, 0.037));
		vec2 brow = slope(half_face, vec2(0.087, 0.315), vec2(0.082, 0.039));
		vec2 zygoma = slope(half_face, vec2(0.143, 0.47), vec2(0.076, 0.060));
		vec2 bridge = slope(half_face, vec2(0.0, 0.452), vec2(0.032, 0.082));
		vec2 slope_xy = (0.33 + 0.14 * planes.x) * (brow - socket);
		slope_xy += (0.34 + bone) * zygoma + (0.19 + 0.14 * planes.y) * bridge;
		n.xy += vec2(side, 1.0) * slope_xy * (1.0 - globe) * (1.0 - whisker);
		if (smile > 0.0) {
			float crease = abs(dx) - 0.079 - (uv.y - 0.537) * 0.48;
			float groove = spot(vec2(crease, uv.y - 0.572), vec2(0.009, 0.048));
			c *= 1.0 - 0.14 * smile * groove * open_skin;
		}
	}
	// No atlas comum, o lábio inferior termina em v=0,643 e o mento
	// passa por v=0,763. A inclinação do osso e a almofada do queixo
	// acompanham os pontos da malha, mesmo com a cabeça inclinada.
	float jaw_turn = 0.0;
	float fold = 0.0;
	float dimple = 0.0;
	if (uv.y > 0.58) {
		float bare_chin = (1.0 - whisker) * (1.0 - lip);
		vec2 pad = vec2((dx - 0.002) / (0.081 + 0.014 * mentum.x), (uv.y - 0.707) / 0.046);
		float volume = exp(-dot(pad, pad)) * (0.61 + 0.18 * mentum.y);
		float a = abs(dx - 0.002);
		// Curva da mandíbula entre o mento e o masseter. A linha de
		// mudança de plano varia com a largura e projeção do queixo.
		float slope = uv.y - .758 - .004*mentum.y
			+ a*a*(1.95 - .27*mentum.x + 11.*a*a);
		jaw_turn = smoothstep(-0.046, 0.025, slope) * (1.0 - smoothstep(0.19, 0.227, a)) * bare_chin;
		fold = spot(vec2(dx, uv.y - 0.662 + 1.5 * dx * dx), vec2(0.061, 0.011)) * bare_chin;
		dimple = mentum.z * spot(vec2(dx - 0.003, uv.y - 0.722), vec2(0.011, 0.015)) * bare_chin;
		float rim = spot(vec2(a-.123,slope+.047), vec2(.064,.031)) * bare_chin;
		n.xy += pad * volume * bare_chin + jaw_turn * vec2(dx*1.46, .416 + .057*mentum.w);
		n.xy += vec2(.126*sign(dx),-.076)*rim;
	}
	n.z = sqrt(max(0.05, 1.0 - dot(n.xy, n.xy)));
	// O vetor gira com a cabeça, mas a luz fica fixa no estúdio.
	// Até 0,282 radianos, sen(a) difere de a por menos de 0,004.
	n.xz += orientation.x * vec2(n.z, -n.x);
	n.xy += orientation.y * vec2(-n.y, n.x);
	n = normalize(n);
	// Luz das fotos de credenciamento do UFC: uma fonte grande de frente,
	// um palmo acima da lente, e duas tiras de luz atrás do atleta, uma de
	// cada lado. O miolo do rosto fica claro, as bochechas caem e a borda
	// volta a acender. Em 10 fotos oficiais a lateral mede 0,75 do centro.
	vec3 l = normalize(vec3(key_light.x * 0.30, -0.46, 1.0));
	float axis = dx + 0.20 * orientation.x;
	float side_light = smoothstep(-0.16, 0.16, axis);
	float form = 1.0 + (0.40 + key_light.z) * (clamp(0.30 + 0.70 * dot(n, l), 0.0, 1.0) - 0.86);
	float front = spot(vec2(axis, uv.y - 0.43), vec2(0.215, 0.37));
	float hollow = spot(vec2(abs(dx) - 0.158, uv.y - 0.585 + 0.49 * (abs(dx) - 0.158)), vec2(0.060, 0.060));
	float malar = spot(vec2(abs(dx) - 0.128, uv.y - 0.462), vec2(0.066, 0.036));
	float diffuse = form * (0.755 + 0.345 * front) * (1.0 + (0.045 + 0.12 * bone) * malar - (0.085 + 0.26 * bone) * hollow);
	diffuse *= 1.0 - 0.070 * fold - 0.10 * dimple;
	float below = projected.y - chin_at.y;
	float throat = smoothstep(0.560, 0.700, uv.y) * smoothstep(0.30, 0.72, parts.a);
	c *= mix(diffuse, 1.0, 0.80 * globe) * key_light.y;
	float flesh_mask = open_skin * (1.0 - whisker) * (1.0 - scalp);
	float dark = 1.0 - smoothstep(0.25, 0.55, tone);
	float y = luma(c);
	c += vec3(0.060, 0.016, 0.004) * ear * (1.0 - c) * smoothstep(0.08, 0.37, y);
	// Brilho da pele sob a caixa de luz, quebrado pelo poro da própria foto.
	float breakup = clamp(0.80 + 4.6 * (pore - 1.0) + 0.60 * texture_grain, 0.1, 1.6);
	float brow_light = spot(vec2(axis, uv.y - 0.272), vec2(0.105, 0.050));
	float bridge_glint = spot(vec2(axis, uv.y - 0.455), vec2(0.013, 0.070));
	float chin_glint = spot(vec2(axis, uv.y - 0.708), vec2(0.036, 0.020)) * (1.0 - whisker);
	float shine = 0.075 * brow_light + 0.10 * bridge_glint + 0.085 * malar + 0.09 * tip + 0.05 * chin_glint;
	c += (1.0 - c) * vec3(1.0, 0.965, 0.92) * shine * breakup * (0.80 + 0.35 * dark) * (0.55 + 0.45 * optics.x) * flesh_mask;
	float moist_lip = spot(vec2(axis, uv.y - 0.623), vec2(0.050, 0.010));
	c += (1.0 - c) * vec3(0.95, 0.92, 0.90) * 0.11 * moist_lip * lip * breakup;
	// Tira de luz: estreita, neutra e só na borda. Na mandíbula segue o
	// contorno medido; na têmpora, a linha à frente da orelha.
	if (below < 0.03) {
		vec4 line = dx < 0.0 ? left_line : right_line;
		vec2 lower = dx < 0.0 ? low_line.xy : low_line.zw;
		float limit = jaw_edge(line.xy, line.zw, lower, max(projected.y, line.y));
		float gap = (limit - projected.x) * side;
		float strip = exp(-pow((gap - 0.014) / 0.024, 2.0)) * smoothstep(0.42, 0.53, uv.y) * (1.0 - smoothstep(0.665, 0.735, uv.y));
		float temple = exp(-pow((abs(dx) - 0.203) / 0.020, 2.0)) * smoothstep(0.235, 0.33, uv.y) * (1.0 - smoothstep(0.42, 0.54, uv.y));
		float facing = 1.0 + 1.6 * orientation.x * side;
		c += (1.0 - c) * vec3(0.98, 0.95, 0.92) * (0.27 * strip + 0.17 * temple) * facing * (1.0 - 0.72 * whisker) * (1.0 - 0.7 * scalp) * (0.72 + 0.28 * breakup) * (0.55 + 0.75 * tone) * (1.0 - throat);
	}
	// ---- cabelo ----
	// Abaixo do maxilar aparece o pescoço do corpo.
	// O pescoço continua o da própria foto até a base da garganta: é ele
	// que dá a passagem natural do queixo. Dali em diante é o do corpo.
	float rear = parts.a * smoothstep(0.50, 0.594, uv.y);
	float collar = abs(projected.x - chin_at.x) / max(0.10, neck_half);
	if (throat > 0.0) {
		c = mix(c, neck_light(c, vec2(projected.x - chin_at.x, below), neck_half, tone), throat * (1.0 - whisker));
	}
	float kept = (1.0 - smoothstep(0.020, 0.115, below)) * (1.0 - smoothstep(0.70, 0.97, collar)) * smoothstep(0.60, 0.68, uv.y);
	alpha *= mix(1.0 - smoothstep(0.028, 0.26, rear), 1.0, kept);
	// Retira sobras de pescoço nas laterais da barba e preserva o
	// comprimento abaixo do queixo.
	float loose = smoothstep(0.12, 0.20, abs(dx)) * smoothstep(0.13, 0.64, parts.a);
	alpha = max(alpha, whisker * (1.0 - loose));
	// O perfil acompanha os pontos 132, 172, 149 e seus pares do
	// outro lado mesmo quando a cabeça gira. A largura do antialiasing
	// vem da escala da câmera, independente da distorção da malha.
	if (uv.y > 0.53 && uv.y < 0.755 && abs(dx) > 0.070) {
		vec4 line = dx < 0.0 ? left_line : right_line;
		vec2 lower = dx < 0.0 ? low_line.xy : low_line.zw;
		float limit = jaw_edge(line.xy, line.zw, lower, projected.y);
		float inside = (limit - projected.x) * side - 0.004;
		float extent = smoothstep(0.542, 0.584, uv.y) * (1.0 - smoothstep(0.698, 0.741, uv.y));
		float fade = max(0.0037, 0.91 / project.x);
		float edge_alpha = smoothstep(-fade, fade, inside);
		// Fora do osso só existe fio: nada da pele clara do doador vaza ali.
		if (has_beard) {
			c = mix(c, beard.rgb * (0.55 + 0.5 * luma(c)), (1.0 - edge_alpha) * extent);
		}
		alpha *= mix(1.0, edge_alpha, extent * (1.0 - whisker) * (1.0 - kept));
	}
	// A luz de recorte se apoia na transparência real do cabelo,
	// da orelha e do crânio. Duas distâncias separam a faixa fina
	// do reflexo e a penumbra larga, inclusive em cabelo cacheado.
	vec2 outward = vec2(side, -0.71);
	float outline = 0.0;
	float backlight = 0.0;
	if (uv.y < 0.62 && (abs(dx) > 0.145 || uv.y < 0.20)) {
		outline = 1.0 - textureLod(base_map, uv + outward * 0.009, 1.7).a;
		backlight = 1.0 - textureLod(base_map, uv + outward * 0.024, 3.4).a;
	}
	if (has_hair) {
		vec2 q = (uv - hair_rect.xy) / hair_rect.zw;
		if (all(greaterThanEqual(q, vec2(0.0))) && all(lessThanEqual(q, vec2(1.0)))) {
			vec4 s = texture(hair_map, q);
			vec2 step_out = outward / hair_rect.zw;
			float layer = textureLod(hair_map, q + step_out * 0.009, 1.6).a;
			float halo = textureLod(hair_map, q + step_out * 0.024, 3.4).a;
			outline *= 1.0 - layer;
			backlight *= 1.0 - halo;
			s.a = pow(max(s.a, 0.0), exp2(-0.9 * lids.w)) * smoothstep(0.0, 0.012, uv.y);
			// A cor medida inclui o reflexo do estúdio: cabelo escuro volta a ser escuro e neutro.
			float black = 1.0 - smoothstep(0.10, 0.34, luma(hair));
			vec3 tint = mix(hair, vec3(luma(hair)) * vec3(1.05, 1.0, 0.96), 0.55 * black) * (1.0 - 0.36 * black);
			// Loiro de foto é mais areia que amarelo.
			tint = mix(tint, vec3(luma(tint)), 0.24 * smoothstep(0.34, 0.55, luma(hair)));
			float y = luma(s.rgb) / max(0.02, luma(hair_mean));
			// Na raiz e nas pontas ralas a cor do fio vem misturada com a pele e a luz de trás.
			y = mix(min(y, 1.0) * 0.82, y, smoothstep(0.35, 0.95, s.a));
			// Fio claro em pele escura: a pele do doador na raiz viraria um contorno aceso.
			float clash = smoothstep(0.10, 0.35, luma(hair) - luma(pigment)) * smoothstep(0.02, 0.10, uv.y);
			s.a = mix(s.a, smoothstep(0.30, 1.0, s.a), clash);
			y = mix(y, min(y, 0.55 + 0.45 * smoothstep(0.55, 1.0, s.a)), clash);
			// Pele clara que sobrou entre os fios não pode virar brilho.
			y = y > 1.4 ? 1.4 + (y - 1.4) * mix(0.7, 0.2, smoothstep(0.15, 0.45, luma(hair))) : y;
			y = y > 1.35 ? 1.35 + (y - 1.35) * mix(1.0, 0.42, smoothstep(0.12, 0.4, luma(hair))) : y;
			// Fio escuro reflete a luz; fio claro a deixa passar. A curva
			// guarda o brilho do original nos dois casos.
			vec3 strand = tint * pow(max(y, 0.0), mix(1.12, 0.86, smoothstep(0.10, 0.40, luma(hair)))) + vec3(0.050, 0.048, 0.046) * max(0.0, y - 1.25);
			strand = mix(strand, s.rgb * luma(tint) / max(0.02, luma(hair_mean)), 0.18);
			float gray = fuzz.z * smoothstep(0.30, 0.80, grain_at(floor(uv * vec2(520.0, 130.0))) + 0.35 * smoothstep(0.13, 0.21, abs(dx)));
			strand = mix(strand, vec3(0.30 + 0.30 * y), gray);
			// Contraluz nas pontas e reflexo largo no volume do penteado.
			float sweep = smoothstep(0.111, 0.24, dx - 0.31 * (uv.y - 0.22));
			float panel = spot(vec2(dx, uv.y - 0.120), vec2(0.15, 0.060));
			float shine = smoothstep(0.32, 1.89, y) * smoothstep(0.12, 0.8, s.a);
			strand = mix(strand, vec3(luma(strand)), 0.16);
			// A raiz absorve mais luz que as pontas. Usa a própria textura
			// como direção de mecha, sem riscar uma segunda cabeleira.
			vec4 lock = textureLod(hair_map, q, 2.7);
			float local = luma(s.rgb) / max(0.045, luma(lock.rgb));
			float roots = smoothstep(0.10, 0.20, uv.y) * (1.0 - smoothstep(0.12, 0.208, abs(dx)));
			strand *= 0.94 + 0.06 * panel - 0.13 * roots;
			strand *= 1.0 + 0.22 * grain_fade * clamp(local - 1.0, -0.50, 0.45);
			strand += (1.0 - strand) * vec3(0.086, 0.078, 0.073) * panel * smoothstep(0.88, 1.64, local);
			strand += (1.0 - strand) * (vec3(0.10, 0.10, 0.105) * sweep + vec3(0.10) * panel) * shine;
			// A fita de luz acompanha a curvatura da cabeça. O sinal
			// da foto separa tufos e mechas, sem pintar riscos na pele.
			float ribbon = uv.y - 0.093 - 1.49 * dx * dx - orientation.y * dx;
			float back = exp(-ribbon * ribbon * 422.0);
			float fiber_glint = smoothstep(0.62, 1.90, y + 0.16 * texture_grain);
			strand += (1.0 - strand) * vec3(0.13, 0.13, 0.135) * back * fiber_glint;
			float total = s.a + alpha * (1.0 - s.a);
			c = (strand * s.a + c * alpha * (1.0 - s.a)) / max(0.002, total);
			alpha = total;
		}
	}
	float podium = (projected.x - 0.50) / 0.225;
	float falloff = 1.0 - smoothstep(0.31, 0.61, uv.y);
	float edge_light = (outline * 0.48 + backlight * 0.43) * falloff;
	edge_light *= clamp(0.81 + 0.20 * texture_grain, 0.45, 1.0);
	if (key_light.w == 0.0) {
		c += (1.0 - c) * vec3(0.50, 0.49, 0.48) * edge_light * (0.20 + 0.80 * open_skin * float(!has_hair));
	} else {
		c = session_light(c, podium, key_light.w, edge_light);
	}
	COLOR = vec4(develop(c), alpha);
}
