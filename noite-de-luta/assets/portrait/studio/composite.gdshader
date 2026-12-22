shader_type canvas_item;
#include "res://assets/portrait/luz_estudio.gdshaderinc"
// Recorte fotográfico por pontos anatômicos. Uma passagem por tamanho
// solicitado. O resultado é armazenado, não há shader de geração na lista.
uniform sampler2D sheet_a : filter_linear, repeat_disable;
uniform sampler2D sheet_b : filter_linear, repeat_disable;
uniform sampler2D sheet_c : filter_linear, repeat_disable;
uniform sampler2D sheet_d : filter_linear, repeat_disable;
uniform sampler2D sheet_e : filter_linear, repeat_disable;
uniform sampler2D sheet_f : filter_linear, repeat_disable;
uniform sampler2D sheet_g : filter_linear, repeat_disable;
uniform vec4 base;
uniform vec4 crown;
uniform sampler2D shaved_map : filter_linear, repeat_disable;
uniform bool shaved;
uniform bool clear_fringe;
uniform float helix; // ponto de encontro da têmpora com a orelha
uniform vec4 beard;
uniform vec4 roots;
uniform vec4 expression; // sorriso, assimetria, pálpebras e sobrancelhas
uniform vec4 hair_cut;
uniform vec3 tint_hair;
uniform vec4 orbit;
uniform vec4 alar;
uniform vec4 lips;
uniform vec3 profile;
uniform vec4 bounds;
uniform vec4 landmarks;
uniform vec4 socket;      // abertura dos olhos, distância pupilar e inclinação
uniform vec4 canthus;     // canto lateral, diferença de pálpebra, profundidade e assimetria
uniform vec4 arches;      // arco, espessura, altura e rotação das sobrancelhas
uniform vec4 brow_tone;
uniform vec4 septum;      // ponte, largura das asas, ponta e inclinação
uniform vec4 nasal_root;  // raiz, projeção, largura e profundidade da maxila
uniform vec4 vermilion;   // largura, lábios superior e inferior, arco
uniform vec4 lip_form;
uniform vec4 mandible;    // largura e altura do ângulo, largura e forma do queixo
uniform vec4 jaw_plane;
uniform vec4 temples;
uniform vec4 cheekbone;
uniform vec4 skin_optics;
uniform vec4 hues;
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
uniform vec4 scar_track;
uniform vec4 ear_detail;
uniform vec4 under_lid;
uniform vec4 nasal_axis;
uniform vec4 neck_profile;
uniform float sample_radius;
uniform vec2 framing;
uniform vec4 structure;
uniform bool has_ink;
uniform sampler2D body_ink : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D torso_map : filter_linear_mipmap, repeat_disable;
uniform vec4 physique;
uniform vec4 surface;
uniform vec3 garment;
uniform vec3 trim;
uniform vec3 throat_color;
uniform vec4 braids;
uniform vec4 plait_root;
uniform vec4 plait_trim;
uniform vec4 lip_color;
uniform float collar_lift;
uniform vec4 sculpt;
uniform vec4 tissue;      // masseter, volume lateral, maçãs e descida dos tecidos
uniform vec4 complexion;  // semente, sardas, posição da pinta
uniform vec4 frame;       // medidas do uniforme e corpo usadas também no ensaio

// Sardas em coordenadas da pele. A grade acompanha as formas do nariz
// e das bochechas. Evitar salpicar de ruído a miniatura distante.
float pigment_spots(vec2 uv) {
	vec2 cell = floor(uv);
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	vec3 rand = fract((p.xxy + p.yzz) * p.zyx);
	vec2 offset = fract(uv) - mix(vec2(0.16), vec2(0.84), rand.xy);
	return (1.0 - smoothstep(0.019, 0.146, length(offset))) * smoothstep(0.65, 1.0, rand.z);
}

vec4 lookup(vec2 xy, float page) {
	vec2 uv = xy / 1254.0;
	// A página é uniforme na chamada. Divisão em árvore mantém no
	// máximo três decisões e só uma amostra por ponto.
	if (page > 3.5) {
		if (page > 5.5) return texture(sheet_g, uv);
		return page > 4.5 ? texture(sheet_f, uv) : texture(sheet_e, uv);
	}
	if (page > 1.5) {
		return page > 2.5 ? texture(sheet_d, uv) : texture(sheet_c, uv);
	}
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

// O quadro inclui o alto do peito. O trapézio nasce atrás da mandíbula,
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
	// O diâmetro do pescoço segue a cabeça. O alcance do ombro segue
	// a largura biacromial do atleta, com folga para os deltoides.
	float strength = physique.y - mix(0.69, 0.56, fem);
	float breadth = 0.125 * build.y + 0.064 * structure.y + 0.111 * strength - 0.052 * structure.x;
	float spread = mix(312.0, 335.0, fem) - mix(58.0, 50.0, fem) * mass;
	spread *= 1.0 - clamp(breadth, -0.115, 0.113);
	float outside = max(0.0, x - neck);
	float width = min(1.0, x / neck) * source_neck + spread * outside;
	float at_shoulder = smoothstep(0.116, 0.41, x);
	float pitch = 8.5 * build.w * p.x + (mass * 9.0 - build.z * 12.0 - 7.0 * fem) * at_shoulder;
	float turn = 0.12 * (surface.w - 0.5) + 0.057 * build.w;
	width *= 1.0 + sign(p.x) * turn * smoothstep(neck, 0.55, x);
	float py = 24.0 + 6.0 * fem + (y - chin) * (235.0 + 8.0 * fem - 17.0 * mass) + pitch;
	float chest = smoothstep(61.0, 146.0, py);
	float arm = smoothstep(110.0, 202.0, width) * smoothstep(64.0, 149.0, py);
	width *= 1.0 + arm * (0.065 * fem - 0.117 * strength - 0.046 * structure.w);
	py += chest * (18.0 * structure.z - 14.0 * strength - 21.0 * (frame.z - 0.5) * fem);
	py += 12.0 * (frame.x - 0.5) * chest * (1.0 - arm);
	py += 22.0 * turn * p.x;
	// Variação de largura das alças e profundidade do corte frontal.
	// A transformação pára antes da silhueta do ombro.
	float seam_area = fem * smoothstep(36.0, 81.0, py) * (1.0 - smoothstep(82.0, 133.0, width));
	py += ((surface.w - 0.52) * 26.0 + (frame.z - 0.5) * 8.0) * seam_area * (1.0 - smoothstep(32.0, 79.0, width));
	width += surface.y * 7.0 * seam_area * smoothstep(38.0, 61.0, width);
	float px = mix(317.0, 316.0, fem) + sign(p.x) * width;
	vec2 uv = vec2(px, clamp(py, 4.0, 284.0) + fem * 627.0) / 1254.0;
	// Mip explícito para a amostra nas bordas, onde a derivada da
	// coordenada muda entre o retrato e a região transparente.
	vec4 sample_body = textureLod(torso_map, uv, max(0.0, log2(max(1.0, sample_radius * 2.94))));
	float cut = chin - 0.031 - collar_lift;
	float aa = 0.0016 + 0.002 * sample_radius;
	float jaw_limit = neck + 0.101 * smoothstep(0.0, 0.236 - 0.52 * collar_lift, cut - y);
	// Abrir o limite no começo da composição dos ombros para que a
	// borda inferior da orelha termine na pele sem um corte horizontal.
	jaw_limit += 0.096 * smoothstep(0.081, 0.217, chin - y);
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
	float highlight = smoothstep(0.59, 0.86, luma(sample_body.rgb)) * smoothstep(0.18, 0.285, x);
	// Neutraliza o reflexo branco da prancha, mantendo os contornos da clavícula.
	highlight = max(highlight, smoothstep(0.18, 0.31, x) * smoothstep(0.51, 0.74, sample_body.b));
	vec3 material_skin = mix(sample_body.rgb, diffuse, 0.65 * highlight);
	// O topo da placa já traz o próprio recorte de luz. Trocar apenas
	// essa faixa pela pele adjacente evita uma segunda linha clara
	// embaixo do maxilar quando a largura do pescoço é ajustada.
	float lateral = smoothstep(source_neck - 8.0, source_neck - 1.0, width);
	lateral *= (1.0 - smoothstep(source_neck + 2.0, source_neck + 9.0, width))
		* (1.0 - smoothstep(17.0, 38.0, py));
	vec2 inset = uv - vec2(sign(p.x) * 7.0 / 1254.0, 0.0);
	material_skin = mix(material_skin, textureLod(torso_map, inset, 0.8).rgb, 0.88 * lateral);
	material_skin = mix(material_skin, reference * (0.95 + 0.16 * luma(diffuse)), highlight * 0.78);
	vec3 body = transfer(material_skin, reference, target);
	// Com o busto ampliado, comprimir o reflexo branco dos ombros sem
	// apagar a textura da pele nem alterar a cor de referência.
	body = mix(body, target * 1.025 + 0.23 * (body - target), highlight);
	// A luz tangente recorta o esternocleidomastoideo. A sombra sob o
	// queixo acompanha o pescoço em vez de pintar um semicírculo fixo.
	float shadow = spot(vec2(x, y - chin + 0.018), vec2(neck * 0.96, 0.121));
	float falloff = 0.901 - 0.39 * shadow - 0.089 * p.x;
	float softbox = spot(vec2(p.x + 0.297, y - chin - 0.32), vec2(0.67, 0.45));
	falloff += 0.080 * softbox - 0.053 * smoothstep(0.37, 0.74, x);
	falloff -= 0.07 * spot(vec2(x - neck * 0.77, y - chin), vec2(0.058, 0.071));
	float relief = 1.0 + (definition - 0.38) * 0.33 * (luma(sample_body.rgb) - 0.50);
	body *= falloff * relief * (1.0 - 0.086 * smoothstep(0.54, 0.81, luma(pigment)));
	// A região pilosa acompanha o esterno e a parte interna dos peitorais.
	// Abaixo da resolução dos fios fica apenas o tom médio.
	if (frame.w > 0.0 && fem < 0.5 && py > 98.0) {
		float sternum = spot(vec2(width, py - 225.0), vec2(35.0, 103.0));
		float front = spot(vec2(width - 61.0, py - 160.0), vec2(65.0, 38.0));
		float density = frame.w * min(1.0, sternum + 0.68 * front) * smoothstep(98.0, 143.0, py);
		float strands = pigment_spots(vec2(px * 0.74, py * 0.44) + 17.0 * complexion.x);
		body *= 1.0 - density * (0.142 + 0.47 * strands * (1.0 - smoothstep(0.55, 1.31, sample_radius)));
	}
	// O reflexo da faixa lateral nasce no relevo da clavícula e
	// contorna o ombro. Usa a luminância local da foto de anatomia.
	float glint = smoothstep(0.584, 0.83, luma(material_skin));
	float strip = smoothstep(0.30, 0.67, x) * (1.0 - smoothstep(142.0, 260.0, py));
	body += (1.0 - body) * glint * (vec3(0.174, 0.154, 0.141) * softbox
		+ vec3(0.164, 0.231, 0.302) * strip);
	body += vec3(0.032, 0.050, 0.070) * strip * smoothstep(0.21, 0.58, luma(material_skin));
	// A mesma tinta do corpo inteiro acompanha a curvatura do peito
	// antes de sobrepor o tecido. Os motivos vêm da ficha do atleta.
	if (has_ink && width < 251.0 && py > 0.0) {
		vec2 q = vec2(256.0 + sign(p.x) * width, py) / vec2(512.0, 288.0);
		vec3 ink = 1.0 - textureLod(body_ink, q, max(0.0, log2(max(1.0, sample_radius * 1.3)))).rgb;
		body *= max(vec3(0.117, 0.138, 0.16), vec3(1.0) - ink * 1.24);
	}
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
		float tone = clamp(0.14 + 4.4 * lum, 0.28, 0.99);
		float panel = smoothstep(0.0, 3.0, width - 49.0 - 0.125 * (py - 108.0));
		float dark = mix(0.13, 0.79, smoothstep(0.22, 0.70, surface.w));
		vec3 weave = mix(garment, vec3(0.078, 0.082, 0.098), mix(dark, 1.0 - dark, panel));
		vec3 material = mix(cloth, weave * tone + vec3(0.028) * lum, 0.91);
		material = mix(material, trim * lum * 2.81, accent * 0.97);
		body = mix(body, material, coverage);
	}
	return vec4((head.rgb * head_a + body * body_a * (1.0 - head_a)) / a, a);
}

void fragment() {
	float y = (UV.y - framing.y) / framing.x;
	float x = (UV.x - 0.5) / framing.x;
	float side = x < 0.0 ? -1.0 : 1.0;
	float ax = abs(x);
	float eyes = landmarks.x;
	float nose = landmarks.y;
	float mouth = landmarks.z;
	float chin = landmarks.w;
	// Larguras locais e transição para o pescoço. A orelha se projeta
	// sem alargar a órbita, e o trapézio varia separado da mandíbula.
	float jaw = oval(vec2(0.0, y - mouth - 0.04 - 0.024 * mandible.y), vec2(1.0, 0.16), 0.2);
	float zygoma = oval(vec2(0.0, y - nose + 0.03), vec2(1.0, 0.125), 0.1);
	float ear = smoothstep(0.18, 0.285, ax) * zygoma;
	// A borda anterior do masseter perde largura gradualmente depois
	// da orelha. Um único recorte reto formava quinas sob os lóbulos.
	float neck = smoothstep(chin - 0.221, chin - 0.002, y);
	float shoulder = smoothstep(chin + 0.023, 1.015, y);
	float width = 1.0 + 0.076 * skull.x + 0.078 * skull.y * jaw + 0.043 * skull.z * zygoma + 0.042 * skull.w * ear;
	// Suaviza a junção só nos lados. O queixo fica inteiro, mesmo sob
	// uma barba mais larga que o pescoço.
	float outside = smoothstep(0.073, 0.181, ax);
	float cheek_y = nose - 0.02 + tissue.w * 0.4 + cheekbone.z * side + 0.023 * cheekbone.x;
	float cheek = spot(vec2(ax - 0.157 - 0.02 * cheekbone.y, y - cheek_y), vec2(0.118, 0.068));
	float lower_face = spot(vec2(ax - 0.167, y - mouth), vec2(0.118, 0.096));
	width += outside * (jaw * 0.088 * tissue.x + lower_face * 0.071 * tissue.y + 0.06 * tissue.z * cheek);
	// O diâmetro da mandíbula não determina o do mento. Mudar a
	// implantação do ângulo e o plano inferior por campos separados.
	float temple_band = spot(vec2(0.0, y - eyes + 0.042), vec2(1.0, 0.207));
	float maxilla = spot(vec2(ax - 0.126, y - nose - 0.035), vec2(0.104, 0.069));
	float chin_pad = spot(vec2(ax - 0.091, y - chin + 0.053), vec2(0.102, 0.074));
	width += (0.043 * temples.x + side * 0.38 * temples.y) * temple_band;
	width += ear * (0.025 * temples.w + 0.017 * temples.z);
	width += 0.051 * cheekbone.y * cheek + 0.057 * maxilla * nasal_root.z;
	width += outside * jaw * (0.057 * mandible.x + 0.030 * jaw_plane.y);
	width += chin_pad * (0.083 * mandible.z + 0.043 * mandible.w);
	float pinna = spot(vec2(ax - .269, y - eyes - .046), vec2(.049, .076));
	float cartilage = ear_detail.x * (.81 + .19 * side * ear_detail.y);
	width += pinna * (.044 * cartilage + .021 * ear_detail.z);
	// O lóbulo já está na foto. Comprimir só as extremidades do
	// recorte impede somar a largura do zigoma à orelha por inteiro.
	width = clamp(width * 0.951, 0.805, 1.084);
	float edge_ear = smoothstep(0.19, 0.293, ax) * smoothstep(eyes - 0.082, eyes + 0.014, y)
		* (1.0 - smoothstep(mouth, chin, y));
	width = mix(width, clamp(width * 0.944, 0.814, 0.932), edge_ear);
	float taper = smoothstep(0.127, 0.221, ax) * smoothstep(0.034, 0.129, y - nose);
	width -= taper * (0.029 + 0.036 * smoothstep(1.008, 1.181, width));
	width = mix(width, neck_profile.x, neck * outside);
	float torso = 1.12 + 0.043 * build.y + neck_profile.w * 0.03;
	width = mix(width, torso, shoulder * mix(0.45, 1.0, outside));
	width *= 1.0 + (physique.x - 0.44) * (0.044 * zygoma + 0.068 * jaw) * (1.0 - neck);
	float dx = x / width;
	dx += (build.w * 0.009 + jaw_plane.x * 0.56) * jaw;
	float dy = y - 0.23 * tissue.w * cheek + outside * shoulder * (build.z * 0.063 * ax + neck_profile.w * 0.008);
	dy += 0.012 * cheekbone.w * cheek * (ax - 0.14) / 0.119;
	dy += (0.014 * mandible.y - 0.008 * mandible.w) * lower_face;
	dy -= chin_pad * (0.006 * jaw_plane.z + 0.007 * mandible.w);
	dy += ear * 0.092 * temples.z * (0.454 - y);
	dy += pinna * (.063 * cartilage - .04 * ear_detail.w) * (y - eyes - .042);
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
	float brow_shift = expression.w * 4.7 + sculpt.y * 4.9 + sculpt.x * (abs(dx) - 0.096) * 48.0;
	float arch_x = clamp((abs(dx) - 0.101) / 0.084, -1.0, 1.0);
	float arch_shape = 1.0 - 1.47 * arch_x * arch_x;
	float thickness = 0.128 * arches.y * (y - eyes + 0.056);
	brow_shift += 418.0 * (0.0061 * (arches.x * arch_shape + arches.w * arch_x)
		+ 0.0083 * arches.z + side * canthus.w * 0.55 - thickness);
	sy += ridge * clamp(brow_shift, -6.4, 6.7);
	float sx = base.x + dx * 418.0;
	vec4 original = layer(vec2(clamp(sx, bounds.z, bounds.w), sy), base.w);
	vec3 c = original.rgb;
	float alpha = original.a * (1.0 - smoothstep(0.385, 0.415, ax));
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
	float temple_edge = (shaved ? 0.132 : 0.0) * smoothstep(0.14, 0.226, abs(dx));
	float top = 1.0 - smoothstep(0.229 + temple_edge, 0.301 + temple_edge, y);
	if (shaved) {
		// Limpar o cabelo da base na altura da raiz da orelha sem
		// estender pixels do fundo até a região transparente.
		top = mix(top, 1.0 - smoothstep(helix - 0.024, helix + 0.013, y), smoothstep(0.188, 0.226, abs(dx)));
	}
	if (braids.w > 0.0) {
		// O cabelo preso reduz o volume nas laterais, deixando
		// as orelhas e a região central da face em primeiro plano.
		float swept = smoothstep(0.142, 0.208, abs(dx));
		top = max(top, swept * (1.0 - smoothstep(0.332, 0.392, y)));
		alpha *= 1.0 - smoothstep(0.249, 0.284, abs(dx)) * (1.0 - smoothstep(0.407, 0.502, y));
	}
	if (clear_fringe) {
		// A franja do recorte de origem às vezes alcança a sobrancelha.
		// Repor a testa até a borda da pálpebra, mantendo os olhos.
		top = max(top, 1.0 - smoothstep(eyes - 0.037, eyes - 0.012, y));
	}
	float hair_y = sy;
	if (top > 0.0) {
		float ratio = dx < 0.0 ? hair_cut.z : hair_cut.w;
		ratio = mix(1.0, ratio, 0.85 + 0.15 * smoothstep(0.1, 0.22, y));
		if (shaved) {
			// O cabelo da base pode se estender bem além do osso.
			// Restringir a largura acima das orelhas e arredondar o alto.
			ratio = max(ratio, 0.956);
		}
		if (braids.w > 0.0) {
			ratio = clamp(ratio, 0.991, 1.04);
		}
		float crown_volume = 1.0 - smoothstep(0.066, 0.255, y);
		float hair_x = dx * 418.0 * ratio / (1.0 + surface.y * 0.068 * crown_volume);
		if (!shaved) {
			hair_x += roots.x * 10.2 * crown_volume;
		}
		hair_y = mix(hair_cut.x, crown.y - 47.0, ramp(y, 0.026, 0.258));
		hair_y += 47.0 * ramp(y, 0.258, eyes);
		// Nunca carregar uma segunda orelha do recorte superior.
		hair_y = min(hair_y, crown.y - (shaved ? 5.0 : 0.0));
		hair_y += (shaved ? 2.0 : surface.y * 6.5) * sin(3.14159 * ramp(y, 0.026, 0.258));
		if (abs(hair_x) < 176.0) {
			vec2 sample_xy = vec2(crown.x + hair_x, hair_y);
			vec4 strand = shaved && neck_profile.z > 0.5
				? texture(shaved_map, sample_xy / 1254.0) : layer(sample_xy, crown.w);
			c = mix(c, match_skin(strand.rgb, tint_hair), top);
			alpha = mix(alpha, strand.a, top);
		} else {
			alpha *= 1.0 - top;
		}
	}
	alpha *= smoothstep(0.022, 0.033, y);
	if (shaved && hair_cut.y < 1.0 && y > 0.214 && y < 0.454) {
		// A luz de recorte de um couro cabeludo raspado não deve
		// prosseguir na orelha do rosto que recebe a nova calota.
		float edge = smoothstep(0.183, 0.237, abs(dx)) * smoothstep(0.214, 0.353, y);
		edge *= (1.0 - smoothstep(helix - 0.01, helix + 0.04, y)) * (1.0 - smoothstep(0.253, 0.281, abs(dx)));
		vec3 temple_light = tint_base * (0.90 - 0.16 * smoothstep(0.216, 0.261, abs(dx)));
		c = mix(c, temple_light, 0.82 * edge);
	}
	// Olhos em par. A distância entre as pupilas e a abertura das
	// pálpebras variam sem duplicar as sobrancelhas.
	float ipd = clamp(base.z / 418.0 + 0.011 * gaze.z + 0.012 * socket.z, 0.082, 0.128);
	vec2 e = vec2(dx - side * ipd, y - eyes);
	e.y *= 1.0 + expression.z * 0.23;
	float outer_lid = smoothstep(-0.018, 0.061, side * e.x);
	e.y += side * 0.0021 * build.w - (gaze.w * 0.095 + socket.w * 0.107) * side * e.x;
	e.y -= 0.0076 * canthus.x * outer_lid;
	e.y *= 1.0 + 1.43 * canthus.y * side;
	// Canto nasal e prega superior independentes. O centro da
	// pupila permanece onde o contorno da órbita se encontra.
	float fold_inner = smoothstep(.016,.056,-side*e.x);
	e.x *= 1. + .125 * under_lid.y * fold_inner;
	e.y += smoothstep(.004,.023,-e.y) * (.003 * under_lid.x + .006 * under_lid.z);
	float socket_shade = spot(e + vec2(0.0, 0.014), vec2(0.095, 0.055));
	float eye_mask = oval(e + vec2(0.0, -0.005), vec2(0.098, 0.054), 0.58);
	if (eye_mask > 0.0) {
		// Agir mais nos cantos do que no globo. A pupila fica circular
		// mesmo com uma abertura de pálpebra alongada ou estreita.
		float corners = smoothstep(0.007, 0.043, abs(e.x));
		float lid_edge = smoothstep(0.004, 0.021, abs(e.y));
		float span = clamp(0.11 * gaze.x + 0.113 * socket.x, -0.17, 0.18);
		float aperture = clamp(0.129 * gaze.y + 0.132 * socket.y, -0.214, 0.21);
		vec2 local = e * 418.0 / (vec2(1.0) + vec2(span, aperture) * mix(vec2(0.35), vec2(1.0), vec2(corners, lid_edge)));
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
	float tip_weight = smoothstep(eyes + 0.013, nose - 0.013, y);
	n.x += 0.006 * build.w * tip_weight + 0.17 * nasal_root.x * (1.0 - tip_weight);
	float bridge_bump = spot(vec2(n.x,n.y+.073), vec2(.029,.027)) * nasal_axis.y;
	n.x -= nasal_axis.x * (.191 * tip_weight + .074 * bridge_bump);
	float alar_wing = smoothstep(0.017, 0.062, abs(n.x));
	n.x *= 1. - .134 * alar_wing * nasal_axis.z * tip_weight;
	n.y += alar_wing * septum.w * 0.71 * tip_weight;
	float nostril = oval(n + vec2(0.0, 0.027), vec2(0.107, 0.078), 0.65);
	nostril *= 1.0 - smoothstep(0.011, 0.037, n.y);
	if (nostril > 0.0) {
		float bridge_span = mix(0.134 * septum.x, 0.126 * septum.y, tip_weight);
		float span = clamp(0.146 * features.x + bridge_span, -0.217, 0.232);
		float tip = (0.113 * features.y + 0.126 * septum.z) * (1.0 - 0.45 * alar_wing);
		vec2 local = n * 418.0 / (vec2(1.0) + vec2(span, tip));
		vec3 bridge = layer(alar.xy + local, alar.w).rgb;
		c = mix(c, match_skin(bridge, tint_nose), nostril);
		c *= 1. + .083 * bridge_bump - .035 * nasal_axis.w * (1.-tip_weight) * nostril;
	}
	vec2 p = vec2(dx, y - mouth + 0.003 * build.w * side * smoothstep(0.0, 0.08, ax));
	// Mesmo gesto do avatar. O zigomático ergue os cantos dos lábios,
	// com assimetria de cada lado e menor abertura das pálpebras.
	float smile = clamp(expression.x + side * expression.y * 0.48, -0.52, 1.08);
	float corner = smoothstep(0.015, 0.103, abs(dx));
	p.y += clamp(0.0175 * smile + side * 0.51 * lip_form.x, -0.012, 0.021) * corner;
	float bow = spot(vec2(abs(p.x) - 0.025 - 0.008 * vermilion.w, p.y + 0.017), vec2(0.019, 0.014));
	p.y += 0.0046 * lip_form.z * bow;
	p.x /= 1.0 + 0.105 * smile;
	float pout = oval(p, vec2(0.136, 0.06), 0.62);
	if (pout > 0.0) {
		float span = clamp(0.115 * features.z + 0.124 * vermilion.x, -0.168, 0.193);
		float fullness = mix(vermilion.y, vermilion.z, smoothstep(-0.005, 0.007, p.y));
		float depth = clamp(0.137 * features.w + 0.143 * fullness + 0.035 * lip_form.y, -0.239, 0.246);
		vec2 local = p * 418.0 / (vec2(1.0) + vec2(span, depth));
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
	c = mix(c, hair * (0.30 + lum) + vec3(0.45 * lum), scalp * 0.77);
	// A penugem, o bigode e a barba seguem a mesma cor da pesagem.
	// Respeitar a borda natural dos fios e preservar a linha dos lábios.
	if (beard.w > 0.5 && y > nose && y < chin + 0.016) {
		float upper = mix(mouth + 0.069, mouth - 0.088, smoothstep(0.05, 0.23, abs(dx)));
		float beard_mask = smoothstep(upper - 0.032, upper + 0.036, y);
		if (beard.w < 3.5) {
			beard_mask *= beard.w == 2.0 ? 0.0 : 1.0 - smoothstep(0.091, 0.158, abs(dx));
		}
		float moustache = oval(p + vec2(0.0, 0.038), vec2(0.124, 0.049), 0.61);
		float strand_mask = max(beard_mask, moustache) * (1.0 - oval(p, vec2(0.10, 0.033), 0.68));
		strand_mask *= (1.0 - smoothstep(chin - 0.009, chin + 0.015, y));
		strand_mask *= 1.0 - smoothstep(0.42, 0.92, lum / max(luma(tint_base), 0.08));
		vec3 dyed = beard.rgb * (0.20 + lum * 1.9) + vec3(lum * 0.66);
		c = mix(c, dyed, strand_mask * 0.79);
	}
	c += vec3(0.11) * light.w * scalp;
	c *= 1.0 - surface.x * 0.17 * scalp - ridge * (0.084 * sculpt.x + 0.076 * sculpt.z);
	// Restituir a cor do lábio após a curva de exposição da pele.
	// Manter o vinco central, as comissuras e o reflexo natural.
	if (neck_profile.z > 0.5 && pout > 0.0) {
		float h = 1.0 + 0.13 * features.w;
		float border = oval(p / vec2(1.0 + 0.096 * features.z, h), vec2(0.112, 0.039), 0.56);
		float natural = luma(c);
		vec3 warm = vec3(1.28, 0.85, 0.84) * natural;
		vec3 tint = lip_color.rgb * (0.19 + natural * 0.81 / max(0.19, luma(lip_color.rgb)));
		vec3 lip = mix(warm, tint, lip_color.w * 0.74);
		c = mix(c, lip, border * (0.61 + 0.23 * lip_color.w));
	}
	// Profundidade das órbitas e do dorso nasal. As luzes pertencem
	// aos planos da face e seguem a distância entre os olhos.
	float brow_fibers = ridge * (1.0 - smoothstep(0.23, 0.69, lum / max(luma(tint_base), 0.08)));
	// Conservar também o arco claro quando os pelos da fonte têm
	// contraste baixo. Fazer a correção em torno das fibras existentes.
	float pale = smoothstep(0.43, 0.71, lum) * (1.0 - smoothstep(0.48, 0.72, luma(brow_tone.rgb)));
	float strand_y = y - eyes + 0.055 + 0.009 * arch_shape - 0.005 * expression.w;
	float arch = spot(vec2(abs(dx) - 0.108, strand_y), vec2(0.077, 0.010 + 0.002 * arches.y));
	brow_fibers = max(brow_fibers, 0.71 * pale * arch * (1.0 - eye_mask));
	c = mix(c, brow_tone.rgb * (0.26 + lum) + vec3(lum * 0.61), brow_fibers * 0.44);
	c *= 1.0 - 0.062 * socket_shade * canthus.z - 0.21 * brow_fibers * (brow_tone.w - 0.73);
	// A dobra inferior da pálpebra e as laterais da órbita recebem
	// luz de preenchimento. Excluir totalmente a íris e os cílios.
	float fold_light = spot(vec2(e.x, e.y - 0.027), vec2(0.08, 0.031)) * smoothstep(0.012, 0.028, e.y);
	float shadow = 1.0 - smoothstep(0.42, 0.88, luma(c) / max(0.11, luma(pigment)));
	c = mix(c, pigment, shadow * fold_light * 0.22);
	float trough = spot(vec2(e.x,e.y-.035-.14*abs(e.x)), vec2(.052,.008));
	c *= 1. - trough * (.04 * under_lid.w + .055 * light.z);
	float dorsum = spot(vec2(abs(n.x) - 0.038, n.y + 0.066), vec2(0.018, 0.062));
	float glint = spot(vec2(n.x, n.y + 0.04), vec2(0.024, 0.062));
	c *= 1.0 + skin * ((0.061 * glint - 0.083 * dorsum) * nasal_root.y + 0.046 * maxilla * nasal_root.w);
	if (y > mouth && y < chin && skin > 0.02) {
		float cleft = spot(vec2(dx, y - chin + 0.045), vec2(0.009, 0.017));
		float dimple = spot(vec2(abs(dx) - 0.131, y - mouth - 0.014), vec2(0.011, 0.019));
		c *= 1.0 + skin * (0.043 * chin_pad * jaw_plane.z - 0.139 * cleft * jaw_plane.w - 0.172 * dimple * lip_form.w);
	}
	// As altas luzes são especulares. Subtom dos tecidos nas orelhas
	// e maçãs atua só sobre a parcela difusa, sem tingir olhos ou barba.
	float spec = smoothstep(0.13, 0.35, lum - luma(tint_base)) * (1.0 - scalp);
	float warmth = skin * (0.072 * (skin_optics.y - 0.72) * cheek + 0.075 * (skin_optics.w - 0.81) * ear);
	c += vec3(1.0, -0.36, -0.22) * warmth;
	float cast = smoothstep(0.054, 0.17, c.g - c.b) * (1.0 - smoothstep(0.067, 0.154, c.r - c.g));
	c += vec3(0.050, -0.041, 0.054) * cast * (1.0 - scalp) * (1.0 - eye_mask);
	float high_key = smoothstep(0.643, 0.852, luma(pigment)) * skin * (1.0 - eye_mask);
	c -= vec3(0.011, 0.038, 0.039) * high_key * (1.0 - smoothstep(0.79, 0.98, lum));
	c += vec3(0.157 * spec * (skin_optics.x - 1.0 - (skin_optics.z - 0.51) * 1.85));
	float temple = spot(vec2(abs(dx) - 0.163, y - eyes - 0.015), vec2(0.048, 0.033));
	float folds = (0.5 + 0.5 * sin(490.0 * y + 17.0 * abs(dx))) * temple;
	// A luz se espalha sobre a maçã do rosto e perde força sob ela.
	c *= 1.0 + skin * ((0.040 + 0.051 * tissue.z) * cheek - lower_face * (0.032 - 0.067 * tissue.y));
	if (sample_radius < 0.77 && y > eyes + 0.022 && y < mouth + 0.02 && skin > 0.07) {
		float cheek_bone = spot(vec2(abs(dx) - 0.095, y - 0.457), vec2(0.088, 0.033));
		float spots = 0.0;
		if (complexion.y > 0.5) {
			spots = pigment_spots(vec2(dx, y) * 58.0 + vec2(complexion.x, 1.0 - complexion.x) * 47.0);
		}
		float mark = spot(vec2(dx, y) - complexion.zw, vec2(0.0039, 0.0045));
		c *= 1.0 - (0.36 * mark + 0.26 * spots * cheek_bone) * skin * (1.0 - sample_radius);
		// O sulco do sorriso acompanha o arco da boca, sem atravessar o lábio.
		float fold = abs(dx) - 0.068 - 0.037 * smoothstep(nose, mouth + 0.042, y);
		float groove = spot(vec2(fold, y - mouth + 0.029), vec2(0.008, 0.041));
		c *= 1.0 - groove * smoothstep(nose, mouth, y) * (light.z + 0.62 * max(0.0, smile)) * skin * 0.13;
	}
	c *= 1.0 - light.z * (0.113 * folds + 0.035 * ridge);
	float stubble = smoothstep(mouth - 0.012, chin - 0.038, y) * (1.0 - smoothstep(chin - 0.025, chin + 0.004, y));
	stubble *= 1.0 - neck_profile.z;
	c *= 1.0 - surface.z * 0.14 * stubble;
	// Uma sombra de barba clara conserva o subtom da bochecha.
	float green = smoothstep(-0.048, 0.012, c.g - c.r) * smoothstep(0.27, 0.56, lum);
	c += vec3(0.048, -0.019, 0.012) * green * smoothstep(mouth + 0.04, chin, y);
	c += vec3(0.054) * stubble * light.w * (1.0 - skin);
	c += vec3(0.02, 0.011, 0.006) * sculpt.w * zygoma * outside * skin;
	// Tecido antigo tem centro despigmentado e relevo lateral,
	// fixo ao arco da sobrancelha ou à pele sobre o zigomático.
	if (scar_track.w > .5 && sample_radius < 1.38) {
		float brow_side = scar_track.x;
		vec2 center = vec2(scar_track.y, .47 + scar_track.z);
		vec2 axis = normalize(vec2(1.,.53));
		float half_len = .023;
		if (abs(brow_side) > .5) {
			center = vec2(brow_side * (ipd + .012),eyes-.058-.0019*brow_shift);
			axis = normalize(vec2(-brow_side*(.38+.18*roots.x),1.));
			half_len = .033;
		}
		vec2 rel = vec2(dx,y)-center;
		float t = dot(rel,axis) / half_len;
		float d = dot(rel,vec2(-axis.y,axis.x))+.0014*t*t+.00056*sin(t*8.+roots.x*2.);
		float tip = 1.-smoothstep(.46,1.,abs(t));
		float line = tip * (1.-smoothstep(.00085,.0034,abs(d)));
		float edge = tip * (1.-smoothstep(.001,.003,abs(d-.0037)));
		vec3 healed = pigment*vec3(1.018,.946,.932)+vec3(.08);
		c = mix(c,healed,.66*line);
		c *= 1.-.124*edge;
	}
	if (cartilage > 0. && pinna > .025) {
		// O volume cobre parte da sombra da concha sem criar
		// pixels fora da silhueta nem alterar o cabelo.
		float whorl = sin(119.*(y-eyes)+1.6*sin(174.*ax));
		vec3 relief = pigment * (.81+.094*whorl) * vec3(1.09,.915,.89);
		c = mix(c,relief,.56*pinna*cartilage*skin);
	}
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
	if (y > chin - 0.209) {
		vec4 bust = shoulders(vec4(c, alpha), vec2(x, y));
		c = bust.rgb;
		alpha = bust.a;
	}
	if (braids.w > 0.0 && y > 0.481 && abs(x) > 0.154) {
		float u = ramp(y, 0.481, (1.0 - framing.y) / framing.x);
		float sw = mix(0.239, 0.298, smoothstep(0.13, 1.0, u));
		float radius = braids.w / 418.0;
		float d = (abs(x) - sw) / radius;
		float source_center = mix(x < 0.0 ? braids.x : braids.y, braids.z, u);
		float sx_lock = plait_root.x + side * (source_center + d * braids.w);
		float sy_lock = mix(plait_root.y - 72.0, plait_root.z, u);
		if (abs(d) < 1.13) {
			vec4 braid = layer(vec2(sx_lock, sy_lock), plait_root.w);
			float lock = (1.0 - smoothstep(0.63, 1.09, abs(d))) * braid.a;
			lock *= smoothstep(0.481, 0.562, y);
			float tone = luma(braid.rgb);
			vec3 dyed = mix(braid.rgb, hair * (0.38 + tone) + vec3(0.42 * tone), 0.47);
			float copper = smoothstep(0.08, 0.30, tone) * max(0.0, sin(42.0 * u + 4.2 * d));
			dyed += plait_trim.rgb * copper * 0.40;
			c = mix(c, dyed, lock);
			alpha = max(alpha, lock);
		}
	}
	// A luz principal fica ligeiramente acima e à esquerda da câmera.
	// O plano da testa e as maçãs recebem luz direta. A arcada protege
	// os olhos e a face oposta recebe o rebatedor frio do estúdio.
	float head = 1.0 - smoothstep(chin - 0.04, chin + 0.105, y);
	float soft = spot(vec2(dx + 0.057, y - eyes + 0.103), vec2(0.306, 0.422));
	float front = spot(vec2(dx + 0.034, y - eyes + 0.125), vec2(0.159, 0.077));
	float malar = spot(vec2(abs(dx) - 0.139, y - eyes - 0.074 - 0.009 * cheekbone.x), vec2(0.084, 0.048));
	float nose_glow = spot(vec2(n.x + 0.009, n.y + 0.044), vec2(0.028, 0.077));
	float wrap = smoothstep(0.111, 0.258, abs(dx));
	float level = luma(c);
	float sheen = (0.88 + 0.23 * skin_optics.x) * (1.08 - 0.32 * skin_optics.z);
	float reflectance = smoothstep(0.48, 1.05, level / max(0.12, luma(pigment)));
	float diffuse = 0.946 + soft * 0.099 - 0.15 * wrap + (0.39 * light.x - 0.205) * dx;
	diffuse += 0.072 * malar - 0.185 * socket_shade - 0.048 * lower_face;
	c *= mix(1.0, diffuse, head);
	float flash = (0.147 * front + 0.133 * malar + 0.185 * nose_glow) * (0.9 + 0.1 * light.y);
	c += (1.0 - c) * vec3(1.0, 0.943, 0.907) * flash * sheen * reflectance * head * (1.0 - scalp);
	float rim = smoothstep(0.183, 0.254, abs(dx)) * (1.0 - smoothstep(0.56, chin, y));
	float strip = spot(vec2(abs(dx) - 0.212, y - eyes - 0.069), vec2(0.029, 0.212));
	float cool = (0.117 * rim + 0.138 * strip) * (1.0 + 0.27 * side);
	c += (1.0 - c) * vec3(0.73, 0.85, 1.0) * cool * (0.36 + 0.64 * reflectance);
	// Contraste dos meios-tons com compressão das altas luzes.
	float exposure = luma(c);
	float lift = smoothstep(0.035, 0.165, exposure) * (1.0 - smoothstep(0.165, 0.43, exposure));
	c += vec3(0.022, 0.024, 0.032) * lift;
	c += 0.134 * (exposure - 0.36) * smoothstep(0.03, 0.18, exposure);
	c -= 0.57 * max(c - vec3(0.799, 0.798, 0.804), vec3(0.0));
	COLOR = vec4(studio_lighting(c, UV, framing.y + eyes * framing.x, framing.y + chin * framing.x), alpha);
}
