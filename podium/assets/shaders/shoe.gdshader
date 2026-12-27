shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col : source_color = vec3(1.0);
uniform vec3 col2 : source_color = vec3(1.0);
uniform vec3 sock_tint : source_color = vec3(0.92);
uniform int model = 0;
uniform int edition = 0;
uniform float wet = 0.0;
global uniform float stadium_rain;
#include "kit_sand.gdshaderinc"
uniform vec3 lace_move[8];

const int FIELD = 1;
const int TRACK = 2;
const int COURT = 3;
const int COMBAT = 4;
const int ROAD = 5;
const int SKATE = 6;
const int DISTANCE = 7;
const int HOOPS = 8;
const int RIDING = 9;
// Partes do uniforme de campo em footwear.gd.
const int STUD = 1;
const int TONGUE = 2;
const int EYELET = 3;
const int CORD = 4;
const int STRAP = 5;
const int DIAL = 6;
const int BOW = 7;
const int TIP = 8;
const int EYESTAY = 9;
const int COUNTER = 10;
const int PULL = 11;

// Coordenadas do pé em repouso. O recorte da gáspea continua no mesmo
// ponto quando a planta do pé gira ou dobra sobre a articulação dos dedos.
varying vec4 foot;
void vertex() {
	foot = CUSTOM0;
	// O peso é zero nas duas extremidades das alças e no início
	// da ponteira. Todo o cruzamento por baixo permanece fixo.
	if (CUSTOM0.w > 6.5 && CUSTOM0.w < 8.5) {
		float u = clamp(UV.x, 0.0, 1.0);
		float flex = CUSTOM0.w > 7.5 ? u * u * (2.0 - u) : 4.0 * u * (1.0 - u);
		VERTEX += lace_move[clamp(int(CUSTOM0.y + 0.5), 0, 7)] * flex;
	}
}

float seam(float dist, float radius, float pixel) {
	float aa = max(pixel * 0.55, 0.0003);
	return min(1.0, radius / aa) * (1.0 - smoothstep(max(0.0, radius - aa), radius + aa, abs(dist)));
}

// Pastilhas sob o metatarso e canais que separam o calcanhar do antepé.
// Os desenhos aderem ao molde animado mesmo com os dedos flexionados.
vec3 rubber(vec3 base, vec3 accent, float u, float x, float pixel, inout float groove) {
	float z = u * 0.285;
	float arch = smoothstep(0.24, 0.36, u) * (1.0 - smoothstep(0.41, 0.51, u));
	vec3 dark = vec3(0.015, 0.018, 0.021);
	if (model == COURT || model == HOOPS || model == COMBAT) {
		float forefoot = length(vec2(x + 0.013, z - 0.204));
		float ring = 1.0 - smoothstep(0.033, 0.035, forefoot);
		float zone = mix(z + abs(fract((x - 0.014) * 41.0) - 0.5) * 0.018, forefoot, ring);
		groove = seam((fract(zone * 166.0) - 0.5) / 166.0, 0.0010, pixel);
		groove = max(groove, seam(forefoot - 0.035, 0.002, pixel));
		base = mix(base, accent, max(ring, arch) * 0.87);
	} else if (model == SKATE) {
		vec2 q = vec2(z + x, z - x) * 75.0;
		groove = seam((max(abs(fract(q.x) - 0.5), abs(fract(q.y) - 0.5)) - 0.16) / 75.0, 0.0018, pixel);
		base = vec3(0.37, 0.165, 0.062);
	} else if (model == DISTANCE) {
		float cut = x + 0.014 * sin(26.0 * z);
		float lug = z - 0.76 * abs(cut);
		groove = seam((fract(lug * 94.0) - 0.5) / 94.0, 0.0014, pixel);
		float slot = seam(cut, 0.006, pixel);
		base = mix(base, vec3(0.79, 0.78, 0.76), max(slot, arch));
	} else if (model == ROAD) {
		// Placa rígida e posição dos três parafusos do taco.
		float diagonal = sin((x + z) * 1110.0) * sin((z - x) * 1110.0);
		base = dark * (1.0 + 0.23 * diagonal);
		vec2 b = vec2(abs(x), z - 0.187);
		float bolt = min(length(b - vec2(0.018,-0.017)), length(b - vec2(0.0,0.022)));
		base = mix(base, vec3(0.36), seam(bolt - 0.003, 0.0016, pixel));
		groove = 0.0;
	}
	return mix(base, dark, 0.66 * groove);
}

// Calçado de basquete esculpido: ondas moldadas correm do calcanhar ao antepé por cima de uma malha técnica, a entressola
// de espuma tem sulcos fundos que acompanham a pisada, e uma placa de carbono aparece no arco.
void basquete(inout vec3 c, inout float height, inout float rough, float h, float z, float u, float x, float side, float lombada,
		float upper, float sock, float cord, vec3 corpo, vec3 onda, vec3 vivo, vec3 claro, vec3 escuro, float pixel) {
	float lado = side > 0.0 ? 1.0 : 0.0;
	float flanco = smoothstep(0.014, 0.030, x);
	// linhas de corrente: sobem atrás do calcanhar, descem no arco e abrem na lateral dos dedos
	float psi = h + 0.034 * sin(z * 17.5 + 0.5 + 0.35 * lado) - 0.060 * exp(-pow((z - 0.010) / 0.050, 2.0)) + 0.030 * smoothstep(0.15, 0.26, z);
	float passo = mix(0.0105, 0.0068, smoothstep(0.03, 0.20, z));
	float fase = psi / passo;
	float aa = clamp(pixel / passo, 0.0, 1.0);
	float some = 1.0 - smoothstep(0.28, 0.62, aa);
	float crista = pow(0.5 + 0.5 * cos(6.2831853 * fase), 0.62);
	float zona = flanco * (1.0 - smoothstep(0.066, 0.096, h)) * (0.35 + 0.65 * (1.0 - smoothstep(0.14, 0.25, z)));
	zona *= 1.0 - smoothstep(0.62, 0.97, u) * 0.55;
	float cheio = mix(0.55, crista, some);
	// a malha entre as ondas: pontos em losango que somem antes de virar moiré
	vec2 q = vec2(z - 0.62 * h, h + 0.40 * z + x * 0.8) * 420.0;
	float malha = (0.5 + 0.5 * cos(q.x * 3.1415927) * cos(q.y * 3.1415927)) * (1.0 - smoothstep(0.0006, 0.0018, pixel));
	vec3 pano = corpo * (0.80 + 0.26 * malha);
	// a cor das ondas passa de uma para a outra ao longo do pé
	vec3 tinta = mix(onda, vivo, smoothstep(0.02, 0.24, z + 0.4 * h - 0.02));
	vec3 cab = mix(pano, tinta * (0.72 + 0.34 * cheio), zona * smoothstep(0.30, 0.62, cheio));
	cab *= 1.0 - 0.34 * zona * (1.0 - cheio) * some;
	// biqueira lisa com friso, e o colarinho acolchoado mais escuro
	float bico = smoothstep(0.236, 0.242, z + 0.5 * h);
	cab = mix(cab, mix(corpo, onda, 0.35), bico * 0.85);
	cab *= 1.0 - 0.40 * seam(z + 0.5 * h - 0.238, 0.0010, pixel);
	float gola = smoothstep(0.086, 0.094, h) * (1.0 - smoothstep(0.30, 0.42, u));
	cab = mix(cab, mix(corpo, escuro, 0.55), gola);
	float peito = (1.0 - flanco) * smoothstep(0.030, 0.050, h);
	c = mix(c, cab, upper * (1.0 - sock) * (1.0 - 0.75 * peito) * (1.0 - cord));
	float alto = zona * crista * some * 0.0016 + 0.00022 * malha * (1.0 - zona);

	// entressola: três sulcos que acompanham a borda, gomos no calcanhar e placa no arco
	float baixo = lombada - h;
	float ondas = baixo + 0.0030 * sin(z * 38.0 + 1.4 * lado);
	float sulco = 0.0;
	for (int i = 1; i <= 3; i++) {
		sulco = max(sulco, seam(ondas - 0.0062 * float(i), 0.0011, pixel) * (1.0 - 0.18 * float(i)));
	}
	float calcanhar = 1.0 - smoothstep(0.052, 0.070, z);
	float gomo = pow(0.5 + 0.5 * cos((z + 0.35 * h) * 560.0), 0.5) * calcanhar * smoothstep(0.004, 0.008, baixo) * (1.0 - smoothstep(0.022, 0.027, baixo));
	gomo *= 1.0 - smoothstep(0.0022, 0.0045, pixel);
	vec3 espuma = mix(claro, onda, 0.10 + 0.55 * smoothstep(0.018, 0.030, baixo) * (1.0 - calcanhar));
	espuma = mix(espuma, vivo, calcanhar * 0.55 * smoothstep(0.004, 0.008, baixo));
	espuma *= 1.0 - 0.50 * sulco - 0.24 * calcanhar * (1.0 - gomo) * smoothstep(0.004, 0.008, baixo) * (1.0 - smoothstep(0.022, 0.027, baixo));
	float placa = smoothstep(0.094, 0.100, z) * (1.0 - smoothstep(0.136, 0.142, z)) * smoothstep(0.010, 0.013, baixo) * (1.0 - smoothstep(0.021, 0.024, baixo));
	float trama = step(0.5, fract((z + h) * 420.0)) * (1.0 - smoothstep(0.0010, 0.0024, pixel));
	espuma = mix(espuma, vec3(0.012, 0.013, 0.016) * (1.0 + 1.6 * trama), placa);
	float sola = 1.0 - smoothstep(0.0045 - pixel, 0.0070 + pixel, h);
	c = mix(c, espuma, (1.0 - upper) * (1.0 - sola));
	c = mix(c, mix(vivo, claro, 0.25) * 0.82, (1.0 - upper) * sola * 0.7);
	alto += (1.0 - upper) * (0.0010 * gomo - 0.0016 * sulco);
	height = mix(alto, height, max(max(sock, cord), peito));
	rough = mix(mix(0.58, 0.40, placa), mix(mix(0.82, 0.44, zona * smoothstep(0.4, 0.8, cheio)), rough, max(sock, cord)), upper);
}

void fragment() {
	vec4 t = texture(tex, UV);
	float h = foot.x;
	// A malha da meia termina num anel regular ainda sobre a
	// canela. A borda do molde original varia entre as panturrilhas.
	float sock_end = model == COMBAT ? 0.167 : (model == HOOPS ? 0.143 : 0.132);
	if (foot.w < 0.5 && h > sock_end) {
		discard;
	}
	float side = foot.y;
	float u = foot.z;
	float x = abs(side) * 0.115;
	float z = u * 0.285;
	float pixel = max(max(fwidth(x), fwidth(z)), max(fwidth(h), 0.0003));
	float detail = 1.0 - smoothstep(0.0025, 0.009, pixel);
	bool field = model == FIELD;
	bool track = model == TRACK;
	bool combat = model == COMBAT;
	vec3 graphite = vec3(0.011, 0.016, 0.026);
	vec3 ivory = vec3(0.88, 0.89, 0.91);
	vec3 base = field ? col * (0.94 + 0.06 * t.b) : mix(col, col2, 0.13 * smoothstep(0.45, 0.84, t.b));
	vec3 contrast = dot(col, vec3(0.30, 0.59, 0.11)) > 0.45 ? graphite : ivory;
	vec3 accent = mix(col2, contrast, 0.13);
	vec3 flash = edition == 0 ? vec3(0.92,0.25,0.054) : (edition == 1 ? vec3(0.74,0.98,0.045) : vec3(0.12,0.87,0.84));
	if (track) {
		// Sapatilhas de pista com placa contrastante e reforço leve.
		accent = edition == 1 ? vec3(0.115,0.024,0.31) : mix(col2,graphite,0.54);
	}
	float bumper = (field || track) ? 0.010 : (combat ? 0.012 : 0.017);
	bumper += 0.008 * (1.0 - smoothstep(0.03, 0.19, u));
	bumper += 0.014 * smoothstep(0.82, 1.0, u);
	if (model == HOOPS || model == DISTANCE) {
		bumper += (model == HOOPS ? 0.011 : 0.014) * (1.0 - smoothstep(0.35, 0.91, u));
		bumper += 0.004 * cos(19.0 * u) * smoothstep(0.039, 0.052, x);
	} else if (model == SKATE) {
		bumper = 0.021 + 0.013 * smoothstep(0.73, 0.99, u);
	}
	float upper = smoothstep(bumper - pixel, bumper + pixel, h);
	float plate = 1.0 - smoothstep(0.004 - pixel, 0.009 + pixel + 0.009 * smoothstep(0.72, 0.94, u), h);
	float welt = seam(h - bumper + 0.0022, 0.00095, pixel);

	// Contraforte, biqueira reforçada e painéis do peito do pé.
	float heel_line = z - 0.042 - 0.58 * h;
	float heel = (1.0 - smoothstep(-pixel, pixel, heel_line)) * (1.0 - smoothstep(0.050, 0.074, h));
	float toe_line = z - 0.235 + 0.34 * x;
	if (field) {
		toe_line = z - 0.247 + 3.6 * x * x + 0.016 * side;
	}
	float toe = smoothstep(-pixel, pixel, toe_line);
	float panel = max(heel, toe);
	vec3 c = mix(base, mix(base, accent, field ? 0.12 : 0.19), panel);
	float edge = max(seam(heel_line, 0.0014, pixel) * heel, seam(toe_line, 0.0012, pixel));
	float seam_line = 0.0;
	if (field) {
		// Costura dupla em volta da biqueira e nervuras no lado de chute.
		float inner = 1.0 - smoothstep(-0.25, 0.04, side);
		float grain = (fract((z - 3.2 * x * x) * 93.0) - 0.5) / 93.0;
		float vamp = smoothstep(0.61, 0.70, u) * (1.0 - smoothstep(0.90, 0.97, u));
		float flute = seam(grain, 0.0011, pixel) * vamp * smoothstep(0.010, 0.035, h);
		float stitch = max(seam(toe_line + 0.004, 0.00052, pixel), seam(heel_line - 0.004, 0.00065, pixel) * (1.0 - smoothstep(0.045, 0.072, h)));
		float dash = 1.0 - smoothstep(0.29, 0.46, abs(fract((z + x + h) * 258.0) - 0.5));
		seam_line = (0.00047 * flute + 0.00063 * stitch * dash) * detail;
		c *= 1.0 - (0.16 * flute + 0.31 * stitch * dash) * detail;
		float grip = smoothstep(0.30, 0.40, u) * (1.0 - smoothstep(0.60, 0.69, u)) * inner * smoothstep(0.008, 0.039, h);
		c = mix(c, mix(base, accent, 0.08), grip);
	}
	float flank = smoothstep(0.020, 0.041, x) * (1.0 - smoothstep(0.052, 0.082, h));
	float pip = h - 0.030 - 0.045 * (1.0 - smoothstep(0.13, 0.62, u));
	float strap = seam(pip, field ? 0.006 : 0.008, pixel) * flank * smoothstep(0.12, 0.28, u) * (1.0 - smoothstep(0.55, 0.79, u));
	if (field) {
		float second = seam(pip - 0.012, 0.0012, pixel) * flank * smoothstep(0.17, 0.33, u) * (1.0 - smoothstep(0.52, 0.74, u));
		strap = max(strap, second);
	}
	// Faixas de suporte, painéis de ventilação e costuras orientados
	// pelo eixo do pé. As perfurações somem antes de gerar moiré.
	float oxford = 1.0 - smoothstep(0.0007, 0.0021, pixel);
	float ventilation = 0.0;
	float insert = 0.0;
	float overlay = 0.0;
	float quarter = h + 0.40 * z - 0.094;
	float ridge = h - 0.37 * z + 0.03;
	if (model == HOOPS) {
		float brace = min(abs(quarter), abs(ridge));
		strap = seam(brace, 0.009, pixel) * flank;
		insert = smoothstep(-pixel, pixel, min(quarter, -ridge)) * flank;
		c = mix(c, mix(base, graphite, 0.50), insert);
		overlay = seam(brace - 0.013, 0.0012, pixel) * flank;
		ventilation = max(insert, toe);
	} else if (model == COURT) {
		// Proteção lateral de borracha para as mudanças de direção.
		float guard = z - 0.094 + 0.025 * cos(h * 50.0);
		float brace = max(abs(guard) - 0.032, h - 0.064);
		insert = (1.0 - smoothstep(-pixel,pixel,brace)) * flank;
		c = mix(c, mix(accent,graphite,0.38), insert);
		strap = seam(brace + 0.009,0.0028,pixel) * flank;
		overlay = seam(brace - 0.004,0.0014,pixel) * flank;
		ventilation = 1.0 - max(panel, insert);
	} else if (model == SKATE) {
		strap = 0.0;
		float canvas = smoothstep(-0.002, 0.002, min(heel_line, -toe_line));
		float patch = seam(z - 0.117 - h, 0.025, pixel) * flank;
		c = mix(c, mix(graphite, base, 0.46), 1.0 - canvas);
		c = mix(c, mix(col, accent, 0.12), patch);
		overlay = seam(abs(z - 0.117 - h) - 0.024, 0.00087, pixel) * flank;
	} else if (model == DISTANCE || track) {
		float facet = abs(h - 0.059 + 0.21 * (z - 0.105));
		strap = seam(facet - 0.006, 0.0014, pixel) * flank;
		insert = smoothstep(-0.001, 0.001, min(heel_line, -toe_line));
		ventilation = insert;
		c = mix(c, accent, 0.85 * heel);
		overlay = seam(h - 0.031 + 0.015 * cos(u * 13.0), 0.0013, pixel) * flank;
	} else if (combat) {
		strap = seam(h - 0.120, 0.013, pixel);
		ventilation = 1.0 - panel;
		c = mix(c, accent, 0.75 * heel);
		overlay = seam(abs(h - 0.12) - 0.018, 0.0013, pixel);
	} else if (model == ROAD) {
		strap = 0.0;
		ventilation = max(flank, toe);
		c = mix(c, accent, 0.93 * heel);
	} else if (field) {
		// Três cortes originais de chuteira. Contraforte em concha,
		// escamas termocoladas e canais diagonais de aderência.
		float cup = max(heel, smoothstep(0.0, 0.003, 0.057 - h - z * 0.29));
		c = mix(c, mix(accent, graphite, 0.35), cup * (edition == 0 ? 0.54 : 0.89));
		float slant = z - h * 0.71 - 0.083;
		float louvre = seam((fract(slant * 112.0) - 0.5) / 112.0, 0.0021, pixel);
		float fill = smoothstep(0.14, 0.43, u) * (1.0 - smoothstep(0.57, 0.75, u));
		float rib = louvre * fill * flank;
		seam_line += rib * 0.0013;
		c = mix(c, accent, rib * 0.39);
		ventilation = 0.58 * (1.0 - panel);
		if (edition == 1) {
			strap = max(0.45 * strap, seam(slant - 0.027, 0.010, pixel) * flank);
			overlay = seam(slant - 0.042, 0.0021, pixel) * flank;
		} else if (edition == 2) {
			strap = max(0.24 * strap, seam(quarter, 0.012, pixel) * flank);
			overlay = seam(quarter - 0.017, 0.0017, pixel) * flank;
		}
	} else {
		ventilation = 1.0 - panel;
	}
	// Anular o vazado no punho e nas paredes verticais da biqueira.
	ventilation *= (1.0 - smoothstep(0.064, 0.083, h)) * smoothstep(0.027, 0.039, h);
	vec2 cells = vec2(z - 0.74 * h, x - h * 0.73) * 190.0;
	cells.x += 0.5 * mod(floor(cells.y), 2.0);
	float pits = (1.0 - smoothstep(0.12, 0.29, length(fract(cells) - 0.5))) * ventilation * oxford;
	float dashed = 0.6 + 0.4 * cos((h + z * 0.81) * 1665.0) * oxford;
	c *= 1.0 - 0.65 * pits;
	c = mix(c, accent, strap);
	c = mix(c, mix(contrast, accent, 0.44), overlay * dashed);
	seam_line += 0.00125 * strap + 0.00068 * overlay - 0.00093 * pits;
	c *= 1.0 - 0.34 * edge;

	// Contraforte moldado, envolvente sobre o calcanhar, costurado
	// ao quarto do cabedal. Os filetes seguem as curvas da peça.
	float edge_z = z - 0.064 + 0.38 * h;
	float yoke = h - 0.056 + 0.26 * z + 0.009 * sin(21.0 * z);
	float backing = max(edge_z, yoke);
	float fox = 1.0 - smoothstep(-pixel, pixel, backing);
	float row_seam = seam(backing + 0.005, 0.00082, pixel);
	float edging = seam(backing, 0.0015, pixel);
	float sink = seam(backing + 0.009,0.0027,pixel);
	float stripe = seam(z + h * 0.21 - 0.023, 0.0052, pixel) * fox;
	if (model != SKATE) {
		c = mix(c,mix(accent,graphite,0.59),0.93 * fox);
		c = mix(c,model == HOOPS ? ivory : flash,0.92 * stripe);
		c = mix(c,contrast,0.56 * edging);
		c *= 1.0 - 0.32 * row_seam * dashed - 0.14 * sink;
		seam_line += 0.0008 * fox - 0.00063 * row_seam + 0.0012 * stripe;
	}
	if (field || track || model == DISTANCE) {
		// Painel lateral assimétrico e borda refletiva. Os canais de
		// tração na chuteira ficam mais largos na face interna.
		float plane = 0.065 - 0.19 * z + 0.009 * sin(35.0 * z);
		float shape = h - plane;
		float size = (field ? 0.011 : 0.0065) * (0.73 + 0.27 * sin(u * 10.0));
		float ends = max(0.064 - z, z - 0.19);
		float boundary = length(vec2(max(0.0, ends), shape)) - size;
		float zone = smoothstep(0.017,0.032,x) * (1.0 - smoothstep(0.048,0.071,h));
		float guard = zone * (1.0 - smoothstep(-pixel,pixel,boundary));
		float piping = seam(boundary + 0.0017,0.00061,pixel) * zone;
		float flute = z + 0.85 * h + 0.003 * sin(h * 118.0);
		float pitch = (fract(flute * 71.0) - 0.5) / 71.0;
		float bite = seam(pitch,0.0015,pixel) * guard;
		c = mix(c,mix(accent, graphite, field ? 0.53 : 0.14), guard * 0.92);
		c = mix(c,flash,0.77 * piping);
		c = mix(c,accent,0.78 * bite);
		seam_line += 0.0012 * guard + 0.0008 * bite + 0.00072 * piping;
	} else if (model == HOOPS || combat) {
		// Peça alta presa por costura dupla e gomos de amortecimento.
		float pad = abs(h - 0.077 - 0.012 * sin(z * 29.0)) - 0.019;
		float ankle_cap = length(max(vec2(0.0), vec2(pad+0.014,z - 0.071 + h * 0.056))) - 0.014;
		float foam = 1.0 - smoothstep(-pixel,pixel,ankle_cap);
		float stitch = max(seam(ankle_cap+0.003,0.00071,pixel),seam(ankle_cap+0.006,0.00053,pixel));
		c = mix(c,mix(accent,graphite,0.36),foam);
		c = mix(c,base,stitch * dashed);
		seam_line += 0.0023 * foam - 0.00079 * stitch;
	}

	// Língua e seis pares de ilhoses. Cada diagonal une dois ilhoses.
	float tongue = 1.0 - smoothstep(0.017 - pixel, 0.018 + pixel, x);
	float instep = smoothstep(0.034, 0.050, h) * smoothstep(0.36, 0.41, u) * (1.0 - smoothstep(0.64, 0.69, u));
	float row = (z - 0.116) / 0.014;
	float eye = length(vec2(x - 0.017, (fract(row + 0.5) - 0.5) * 0.014));
	float loop_line = abs(fract(row + 0.5 - side * 3.38) - 0.5);
	float cross_line = abs(fract(row + 0.5 + side * 3.38) - 0.5);
	float cord = seam(min(loop_line, cross_line) * 0.014, 0.0016, pixel) * tongue;
	if (model == ROAD) {
		cord = seam((fract(row * 0.42) - 0.5) * 0.033, 0.009, pixel);
	}
	cord *= instep;
	float ring = model == ROAD ? 0.0 : seam(eye - 0.0026, 0.0010, pixel) * instep;
	// O molde distante dispensa o relevo das amarrações.
	instep *= smoothstep(0.002, 0.006, pixel);
	ring *= instep;
	cord *= instep;
	c = mix(c, mix(graphite, base, 0.62), tongue * instep);
	if (model != ROAD) {
		c = mix(c, graphite, seam(eye, 0.0033, pixel) * instep);
	}
	c = mix(c, vec3(0.47, 0.48, 0.52), ring);
	c = mix(c, mix(base, contrast, field ? 0.74 : 0.34), cord);

	// O cano alto só continua na bota de luta. O tecido da meia aparece
	// logo acima da borda acolchoada nos modelos de quadra, pista e campo.
	float ankle = combat ? 0.160 : ((field || track) ? 0.086 : 0.105);
	if (model == HOOPS) {
		ankle = 0.122;
	} else if (model == SKATE || model == DISTANCE || model == ROAD) {
		ankle = 0.084;
	}
	float lip = h - ankle + 0.011 * smoothstep(0.065, 0.105, z);
	if (field) {
		lip += 0.006 * smoothstep(0.023, 0.045, x) - 0.010 * (1.0 - smoothstep(0.03, 0.15, u));
	}
	float sock = smoothstep(-pixel, pixel, lip) * (1.0 - smoothstep(0.37, 0.48, u));
	float rim = seam(lip + 0.005, 0.0048, pixel) * (1.0 - smoothstep(0.36, 0.46, u));
	// Canelado acompanha a curvatura do tornozelo. A malha
	// sanfonada se comprime sobre o vinco do peito do pé.
	float wale = (z + side * 0.08 + 0.0016 * sin(130.0 * h)) * 1520.0;
	float ribs = (0.70 * sin(wale) + 0.30 * sin(wale * 2.0 + 0.8)) * (1.0 - smoothstep(0.001, 0.003, pixel));
	float elastic = cos((h + 0.003 * sin(36.0 * z)) * 506.0) * (1.0 - smoothstep(0.095, 0.142, h));
	float knit = cos(h * 3190.0 + 1.5 * sin(wale)) * oxford;
	float cuff = (0.079 * ribs + 0.048 * elastic + 0.033 * knit) * sock;
	seam_line += cuff * 0.0016;
	c = mix(c, mix(graphite, accent, 0.34), rim);
	if (field) {
		c = mix(c, graphite, seam(lip + 0.011, 0.0014, pixel) * (1.0 - smoothstep(0.30, 0.44, u)));
	}
	float turnover = seam(sock_end - h - 0.004,0.0012,pixel);
	c = mix(c, sock_tint * (0.93 + cuff - 0.17 * turnover), sock);
	seam_line += 0.00062 * turnover * sock;
	c *= mix(0.56, 1.0, t.g);
	float thread = cos(UV.x * 1120.0) * cos(UV.y * 1120.0) * (1.0 - smoothstep(0.001, 0.003, pixel));
	c *= 1.0 - (field ? 0.078 : 0.12) * thread * (1.0 - panel) * (1.0 - sock);

	// Placa rígida ou espuma injetada com borracha aderente.
	vec3 mid = field ? mix(graphite, accent, 0.58) : mix(ivory, base, 0.22);
	vec3 outsole = mix(graphite, accent, track ? 0.77 : 0.23);
	float tread = seam((fract((z + 0.54 * x) * 93.0) - 0.5) / 93.0, 0.0016, pixel);
	if (model == SKATE) {
		mid = mix(vec3(0.83,0.75,0.60), graphite, seam(h - 0.015, 0.0016, pixel));
	} else if (model == HOOPS || model == DISTANCE) {
		float cut = h - bumper + 0.007 + sin(z * 55.0) * 0.004;
		mid = mix(mid, accent, seam(cut, 0.0024, pixel));
		mid *= 1.0 - 0.08 * cos(h * 1760.0) * oxford;
	}
	if (model == COURT || model == HOOPS || model == DISTANCE) {
		float flex = h - bumper + 0.012 + 0.007 * sin(46.0 * z);
		float air = max(abs(flex) - 0.005, abs(z - 0.043) - 0.032);
		float window = 1.0 - smoothstep(-pixel,pixel,air);
		mid = mix(mid,mix(accent,graphite,0.67),window);
		mid = mix(mid,model == HOOPS ? flash : accent,seam(air + 0.002,0.00093,pixel));
		mid *= 1.0 - 0.31 * seam(air - 0.001,0.0011,pixel);
		float lug = (fract((z - h * 0.74) * 65.0) - 0.5) / 65.0;
		mid *= 1.0 - 0.13 * seam(lug,0.002,pixel) * smoothstep(0.52,0.81,u);
	} else if (track) {
		mid = mix(ivory,accent,seam(h - bumper + 0.004,0.004,pixel));
	}
	outsole = rubber(outsole, accent, u, side * 0.115, pixel, tread);
	mid = mix(mid, outsole, plate);
	if (field) {
		float spine = 1.0 - smoothstep(0.011, 0.014, x - 0.005 * cos(11.0 * u));
		spine *= smoothstep(0.07, 0.20, u) * (1.0 - smoothstep(0.65, 0.87, u));
		float flex = 1.0 - smoothstep(0.002, 0.003, abs(z - 0.17 - x * 0.42));
		mid = mix(mid, mix(graphite, accent, 0.12), max(spine, flex) * plate);
		mid = mix(mid, ivory, seam(h - bumper + 0.0035, 0.0008, pixel) * 0.43);
	}
	c = mix(mid, c, upper) * (1.0 - 0.39 * welt);
	float height = seam_line + 0.0019 * cord + 0.0007 * ring + 0.0008 * rim - 0.0008 * edge - 0.0006 * welt - 0.0009 * tread * plate;
	float rough = mix(field ? 0.39 : 0.72, mix(0.65 - 0.09 * panel, 0.89, max(sock, cord)), upper);
	float metal = 0.0;
	if (model == RIDING) {
		// Bota de montaria: couro liso com vincos no peito do pé, biqueira costurada e solado baixo de couro.
		float dobra = smoothstep(0.050, 0.078, h) * (1.0 - smoothstep(0.112, 0.130, h)) * smoothstep(0.045, 0.085, z);
		float vinco = sin((h * 1.15 + z * 0.55) * 430.0 + 2.2 * sin(side * 2.6)) * dobra;
		float bico = seam(z - 0.206 + 1.5 * x * x, 0.0010, pixel) * smoothstep(0.012, 0.016, h);
		float vira = 1.0 - smoothstep(0.0105 - pixel, 0.0125 + pixel, h);
		c = col * (1.0 - 0.34 * bico - 0.10 * max(vinco, 0.0));
		c = mix(c, vec3(0.060, 0.040, 0.028), vira);
		height = 0.00055 * vinco - 0.0006 * bico;
		rough = mix(0.27 + 0.06 * t.b, 0.62, vira);
		sock = 0.0;
		cord = 0.0;
	}
	int part = int(foot.w + 0.5);
	if (model == HOOPS && part == 0) {
		vec3 corpo = edition == 1 ? col * vec3(1.0, 0.985, 0.95) : col;
		vec3 vivo = mix(flash, accent, 0.35);
		basquete(c, height, rough, h, z, u, x, side, bumper, upper, sock, cord, corpo, accent, vivo, ivory, graphite, pixel);
	}
	if (part == STUD) {
		float tip = 1.0 - smoothstep(0.002, 0.005, h);
		c = track ? vec3(0.45, 0.46, 0.49) : mix(accent * 0.63, graphite, tip);
		if (field) {
			c = mix(c, graphite, 0.39 * seam(h - 0.009, 0.0011, pixel));
		}
		metal = track ? 0.78 : 0.0;
		rough = track ? 0.29 : 0.47;
		height = 0.0;
	} else if (part == COUNTER) {
		float rim = min(1.0 - abs(UV.x), min(UV.y, 1.0 - UV.y));
		float seam_aa = max(fwidth(UV.y), 0.003);
		float stitch = (1.0 - smoothstep(0.007, 0.022 + seam_aa,abs(rim - 0.104))) * smoothstep(0.13, 0.22, abs(fract(UV.x * 30.0 + UV.y * 6.5) - 0.5));
		float band = 1.0 - smoothstep(0.012,0.028 + seam_aa, abs(UV.y - 0.34 - 0.29 * abs(UV.x)));
		float filmstrip = 1.0 - smoothstep(0.040,0.062,abs(UV.x));
		c = mix(base, accent, model == SKATE ? 0.12 : 0.62);
		c = mix(c, graphite, 0.24 + 0.36 * (1.0 - smoothstep(0.0,0.083,rim)));
		c = mix(c, contrast, 0.64 * stitch * detail);
		c = mix(c, model == DISTANCE ? ivory : flash, 0.85 * max(filmstrip, band));
		height = 0.00035 * stitch + 0.00057 * band;
		rough = mix(0.61,0.45,filmstrip);
	} else if (part == PULL) {
		float weave_tab = cos(339.0 * UV.y) * (1.0 - smoothstep(0.005,0.024,fwidth(UV.y)));
		c = mix(accent,graphite,0.52);
		c = mix(c, contrast, 0.74 * smoothstep(0.60,0.76,abs(UV.x)));
		c *= 0.92 + 0.08 * weave_tab;
		height = 0.00009 * weave_tab;
		rough = 0.78;
	} else if (part == TONGUE) {
		c = mix(graphite, col, 0.49 + 0.08 * thread);
		float crossing = abs(fract((UV.y + 0.024) * 7.0) - 0.5);
		c *= 0.70 + 0.30 * smoothstep(0.04, 0.29, abs(crossing - 0.5 * abs(UV.x)));
		c = mix(c, accent, 1.0 - smoothstep(0.02, 0.04, abs(UV.y - 0.06)));
		height = 0.0;
		rough = 0.69;
	} else if (part == EYESTAY) {
		// Duas vistas em material mais denso com pesponto aparente.
		float dis = min(UV.x, 1.0 - UV.x);
		float edge_strip = 1.0 - smoothstep(0.028,0.103,dis);
		float dash = smoothstep(0.12,0.30,abs(fract(UV.y * 23.0) - 0.5));
		float st = 1.0 - smoothstep(0.008,0.038,abs(dis-0.127));
		c = mix(accent, graphite, track ? 0.13 : 0.42);
		c *= 1.0 - 0.51 * edge_strip;
		c = mix(c, model == SKATE ? ivory : col, 0.65 * st * dash);
		height = 0.00039 * st * dash;
		rough = 0.60;
	} else if (part == EYELET) {
		c = mix(mix(col, graphite, 0.52), graphite, smoothstep(0.4, 0.77, UV.x));
		height = 0.0;
		rough = 0.30;
		metal = 0.43;
	} else if (part == CORD || part == BOW || part == TIP) {
		float count = part == BOW ? 558.0 : (part == TIP ? 391.0 : 279.0);
		float res = 1.0 - smoothstep(1.7, 3.35, fwidth(UV.x) * count);
		float braid = cos(UV.x * count + UV.y * 25.133) * cos(UV.x * count - UV.y * 25.133) * res;
		float ferrule = part == TIP ? smoothstep(0.76,0.79,UV.x) : 0.0;
		vec3 lace = (model == SKATE || combat) ? ivory : mix(col, accent, field ? 0.042 : 0.035);
		if (model == HOOPS || model == COURT) {
			lace = mix(contrast, accent, 0.58);
		} else if (track || field) {
			float tracer = 1.0 - smoothstep(0.055,0.14,abs(fract(UV.y * 2.0 + UV.x * 2.0) - 0.5));
			lace = mix(lace,accent,0.47 * tracer * res);
		}
		c = mix(lace, contrast, 0.036) * (0.89 + 0.20 * braid);
		c = mix(c, mix(accent, graphite, 0.12 + 0.78 * smoothstep(0.93,0.95,UV.x)), ferrule);
		height = 0.00010 * braid * (1.0 - ferrule);
		rough = mix(0.86, 0.41, ferrule);
	}
	if (part == STRAP) {
		float piping = 1.0 - smoothstep(0.02, 0.09, min(UV.y, 1.0 - UV.y));
		c = mix(mix(graphite, accent, 0.45), contrast, 0.55 * piping);
		c *= 0.94 + 0.06 * cos(UV.x * 360.0);
		height = 0.00065 * piping;
		rough = 0.51;
	} else if (part == DIAL) {
		float trim = 1.0 - smoothstep(0.025, 0.074, abs(UV.y - 0.72));
		c = mix(graphite * (1.0 + 0.41 * cos(UV.x * 63.0)), ivory, trim);
		c = mix(c, accent, smoothstep(0.81, 0.96, UV.y));
		metal = 0.35;
		height = 0.0;
		rough = 0.30;
	}
	float cloth = part == 0 ? sock : ((part == CORD || part == BOW || part == TIP || part == PULL || part == TONGUE) ? 1.0 : 0.0);
	float film = max(wet, stadium_rain * 0.42);
	if (film > 0.0) {
		// Borda da sola e atacadores retêm mais água. A película
		// superficial reflete a iluminação e acompanha o giro do pé.
		vec2 q = vec2(z + h * 0.37, x + h) * 235.0;
		vec2 id = floor(q);
		float grain = fract(sin(dot(id, vec2(14.37, 97.5))) * 16425.2);
		float water = (1.0 - smoothstep(0.031, 0.14, dot(fract(q)-0.5, fract(q)-0.5))) * smoothstep(0.66, 0.94, grain) * oxford;
		float absorb = mix(mix(0.27, 0.12, upper), 0.44, cloth);
		c *= 1.0 - absorb * film;
		rough = mix(rough, 0.29 + 0.24 * cloth - 0.15 * water, film * 0.86);
		height += water * film * 0.00071;
	}
	float grains = 0.0;
	if (sand_amount > 0.001 && (part <= STUD || part == COUNTER)) {
		float edge_zone = 1.0 - smoothstep(0.017, 0.104, h);
		float dose = part == STUD ? 1.0 : 0.14 + 0.29 * sock + edge_zone * (0.65 + 0.24 * max(toe,plate));
		grains = grit(c, height, vec2(z + h * 0.53, side * 0.115 + h), dose, film, pixel);
		rough = mix(rough, 0.88 - 0.28 * film, grains);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.52;
	}
	vec3 dx = cross(dFdy(VERTEX), NORMAL);
	vec3 dy = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), dx);
	NORMAL = normalize(NORMAL - (dx * dFdx(height) + dy * dFdy(height)) * sign(det) * detail / max(abs(det), 1e-9));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.34 - 0.14 * cloth - 0.09 * grains;
	METALLIC = metal;
}
