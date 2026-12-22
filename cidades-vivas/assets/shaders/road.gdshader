shader_type spatial;
// Vias do mapa: asfalto com desgaste, remendos e trincas; faixas por tipo de via (rodovia com
// eixo amarelo e bordas brancas, avenida com faixas tracejadas, rua com eixo tracejado e faixa de vaga), estrada de terra
// com trilhas de pneu, ferrovia (brita e dormentes), pista de pouso, calçada (cimento, ladrilho
// hidráulico ou pedra portuguesa em ondas) e meio-fio.
// UV = (metros para o lado do eixo, metros ao longo); UV2 = (classe, cruzamento).
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;
#include "res://assets/shaders/asphalt.gdshaderinc"
#include "res://assets/shaders/paving.gdshaderinc"
#include "res://assets/shaders/ground.gdshaderinc"
uniform sampler2D gravel_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_rough : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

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
#include "res://assets/shaders/road_wear.gdshaderinc"

// Cobertura do pixel em metros. A tinta subpixel vai perdendo contraste sem engrossar.
float line(float x, float c, float w) {
	float fw = max(fwidth(x), 0.008);
	return clamp((0.5 * (w + fw) - abs(x - c)) / fw, 0.0, min(w / fw, 1.0));
}

// Integral de um tracejado periódico. Filtra também quando várias listras caem num pixel.
float dash(float s, float on, float period) {
	float fw = max(fwidth(s), 0.008);
	vec2 ends = (mod(s, period) + vec2(-0.5, 0.5) * fw) / period;
	vec2 coverage = floor(ends) * on + min(fract(ends) * period, vec2(on));
	return clamp((coverage.y - coverage.x) / fw, 0.0, 1.0);
}

// As juntas e a tinta usam metros no plano XZ. Os cantos das quadras,
// rampas e pedaços de células vizinhas recortam o mesmo tapete de pedra.
// A largura do pixel vem de fora das bifurcações por bairro.
float paving_joint(vec2 p, vec2 cell, float width, float px) {
	return max(paving_stripe(p.x, width, cell.x, px), paving_stripe(p.y, width, cell.y, px));
}

// Juntas do calçamento de cada bairro, sem as cores: é o relevo que o parallax percorre.
// Mesmas medidas de sidewalk_at.
float walk_groove(vec2 p, int style, float px) {
	if (style == 1) return paving_joint(p, vec2(0.125), 0.010, px);
	if (style == 2) return paving_joint(p, vec2(0.3), 0.007, px);
	if (style == 3) return paving_joint(vec2(p.x + p.y, p.y - p.x) * 0.70710678, vec2(0.55, 1.1), 0.012, px);
	if (style == 4 || style == 5) {
		vec2 size = style == 4 ? vec2(0.48, 0.32) : vec2(0.36, 0.18);
		return paving_joint(vec2(p.x + mod(floor(p.y / size.y), 2.0) * size.x * 0.5, p.y), size, 0.016, px);
	}
	if (style == 6) return paving_joint(p, vec2(0.4), 0.01, px);
	if (style == 9) return paving_joint(vec2(p.x, p.y + abs(mod(p.x, 1.8) - 0.9)), vec2(0.45, 0.225), 0.013, px);
	return paving_joint(p, vec2(1.2), 0.018, px);
}

// O raio da câmera desce até a face da pedra ou o fundo da junta. sunk = quanto está no fundo.
vec2 walk_pom(vec2 p, vec3 view, float px, out float sunk) {
	sunk = 0.0;
	float amount = clamp((0.016 - px) / 0.010, 0.0, 1.0);
	if (amount <= 0.0 || view.y < 0.02) {
		return p;
	}
	int style = int(round(cv_region(p, 1.0).a * 255.0));
	vec2 dir = -view.xz / max(view.y, 0.22) * 0.015 * amount;
	float soft = max(px, 0.003);
	vec2 q = p;
	float cur = 0.0;
	float hd = walk_groove(q, style, soft);
	for (int i = 0; i < 6; i++) {
		if (cur >= hd) {
			break;
		}
		q += dir / 6.0;
		cur += 1.0 / 6.0;
		hd = walk_groove(q, style, soft);
	}
	sunk = hd * amount;
	return q;
}

vec3 sidewalk_at(vec2 p, float px, float mid, float fine, out float joint, out vec2 relief, out float rough) {
	vec4 district = cv_region(p, 1.0);
	float fade;
	vec3 glaze = cv_enamel(district, fade);
	int style = int(round(district.a * 255.0));
	vec3 cement = cv_paving(p, px * 0.7, relief, rough);
	float grain = clamp(dot(cement, vec3(1.2, 2.45, 0.74)), 0.51, 1.38);
	float aa = max(px * 0.76, 0.008);
	float detail = 1.0 - smoothstep(0.085, 0.38, px);
	float base_joint = paving_joint(p, vec2(1.2), 0.018, aa);
	float repair = hash12(floor(p / 1.2));
	cement *= 0.92 + 0.16 * repair;
	vec3 stone = cement;
	vec3 ivory = vec3(0.35, 0.327, 0.27);
	vec3 ink = vec3(0.038, 0.044, 0.049);
	vec2 diag = vec2(p.x + p.y, p.y - p.x) * 0.70710678;
	float seams = base_joint;
	float polish = 0.0;
	if (style == 1) { // Orla: calcário e basalto em ondas, com um fio de esmalte
		float wave = cv_wave(p);
		stone = mix(ivory, ink, paving_stripe(wave, 0.56, 1.86, aa * 1.3));
		stone = mix(stone, glaze, paving_stripe(wave - 0.7, 0.13, 1.86, aa * 1.3));
		float cobble = hash12(floor(p * 8.0));
		stone *= grain * (1.0 + (cobble - 0.5) * 0.35 * (1.0 - smoothstep(0.03, 0.11, px)));
		seams = paving_joint(p, vec2(0.125), 0.008, aa);
		polish = 0.12;
	} else if (style == 2) { // Centro histórico: ladrilho hidráulico de quatro pétalas
		vec2 q = abs(mod(p, 1.2) - 0.6);
		float petal = length(vec2(min(q.x, q.y), max(q.x, q.y) - 0.24));
		float border = abs(q.x + q.y - 0.63);
		stone = mix(ivory, glaze, 1.0 - smoothstep(0.158 - aa, 0.158 + aa, petal));
		stone = mix(stone, ink, 1.0 - smoothstep(0.052 - aa, 0.052 + aa, border));
		stone = mix(stone, vec3(0.39, 0.18, 0.054), 1.0 - smoothstep(0.117 - aa, 0.117 + aa, length(q)));
		stone = mix(ivory * 0.61, stone, detail) * grain;
		seams = paving_joint(p, vec2(0.3), 0.007, aa);
		polish = 0.21;
	} else if (style == 3) { // Nova Paulânia: granito cinza serrado em faixas oblíquas
		stone = mix(cement * 1.12, mix(ink, glaze, 0.28) * grain, paving_stripe(diag.x, 0.44, 2.2, aa));
		stone = mix(stone, ivory * grain, paving_stripe(diag.x - 0.55, 0.22, 2.2, aa));
		seams = paving_joint(diag, vec2(0.55, 1.1), 0.012, aa);
		polish = 0.14;
	} else if (style == 4 || style == 5) { // Serra: pedra aparelhada. Planalto: tijoleira
		vec2 size = style == 4 ? vec2(0.48, 0.32) : vec2(0.36, 0.18);
		vec2 block = vec2(p.x + mod(floor(p.y / size.y), 2.0) * size.x * 0.5, p.y);
		float variation = (hash12(floor(block / size)) - 0.5) * (1.0 - smoothstep(0.05, size.y, px));
		vec3 clay = mix(vec3(0.285, 0.115, 0.063), vec3(0.34, 0.21, 0.093), mid);
		stone = (style == 4 ? vec3(0.13, 0.135, 0.14) : clay) * (1.0 + variation * 0.75) * grain;
		seams = paving_joint(block, size, 0.016, aa);
	} else if (style == 6) { // Eixo cívico: pórticos de azulejo espelhados
		vec2 q = abs(mod(p, 3.2) - 1.6) - 0.8;
		float arch = length(vec2(q.x, max(q.y, 0.0)));
		stone = mix(ivory, glaze, 1.0 - smoothstep(0.17 - aa, 0.17 + aa, abs(arch - 0.47)));
		stone *= grain;
		seams = paving_joint(p, vec2(0.4), 0.01, aa);
		polish = 0.16;
	} else if (style == 7) { // Oficina: laje de concreto frisado com pintura gasta
		stone = mix(cement * 0.76, vec3(0.46, 0.26, 0.045) * grain,
				paving_stripe(p.x, 0.13, 3.6, aa) * smoothstep(0.37, 0.7, fine * 0.6 + mid * 0.4));
		seams = paving_joint(p, vec2(1.8), 0.026, aa) + 0.19 * paving_stripe(p.y, 0.025, 0.15, aa);
	} else if (style == 8) { // Reparos de argamassa de diferentes idades
		stone = cement * mix(vec3(0.53, 0.58, 0.6), vec3(1.13, 0.93, 0.73), repair);
		stone = mix(stone, stone * 0.65, smoothstep(0.54, 0.61, mid * 0.82 + fine * 0.18));
	} else if (style == 9) { // Ribeira: trama de barro e faixas em espinha
		float braid = p.y + abs(mod(p.x, 1.8) - 0.9);
		stone = mix(vec3(0.27, 0.14, 0.08), glaze, paving_stripe(braid, 0.45, 1.8, aa * 1.4));
		stone = mix(stone, ivory, paving_stripe(braid - 0.45, 0.225, 1.8, aa * 1.4)) * grain;
		seams = paving_joint(vec2(p.x, braid), vec2(0.45, 0.225), 0.013, aa);
	}
	joint = mix(base_joint, seams, fade);
	rough = clamp(rough - polish * fade, 0.35, 0.96);
	relief *= 1.0 - polish * fade * 2.6;
	vec3 col = mix(cement, stone, fade) * (0.79 + 0.15 * fine + 0.24 * mid) * (1.0 - 0.49 * joint);
	cv_weathering(cv_region(p, 0.0), 0.41 + 0.61 * mid + 0.35 * joint, cv_wet, col, rough);
	return col;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	int cls = int(UV2.x + 0.5);
	float x = UV.x;
	float s = UV.y;
	float junction = clamp(UV2.y, 0.0, 1.0);
	vec2 p = wpos.xz;
	// tamanho do pixel no chão: detalhe menor que o pixel some aos poucos (sem chiado de longe)
	float px = length(fwidth(p));
	float near6 = 1.0 - smoothstep(0.05, 0.16, px);
	float near22 = 1.0 - smoothstep(0.015, 0.05, px);
	float fine = 0.5;
	if (near6 > 0.0) {
		fine = mix(0.5, vnoise(p * 6.0), near6);
	}
	float mid = vnoise(p * 0.25) * 0.72 + vnoise(p * 0.65 + 7.2) * 0.28;
	// Beirada: a terra avança em dentes sobre o leito e o asfalto esfarela. Na ponte ela é reta.
	float verge = 10.0;
	if (cls == 3 || cls == 4 || cls == 5 || cls == 8) {
		float half_w = cls == 3 ? 6.0 : (cls == 4 ? 11.0 : (cls == 5 ? 3.6 : 2.8));
		bool soft = cls == 5 || cls == 8;
		float bite = soft ? 0.75 * rw_fbm(p * 0.8) + 0.16 * vnoise(p * 9.0) : 0.13 * vnoise(p * 2.3) + 0.08 * vnoise(p * 11.0);
		verge = half_w - abs(x) - bite * COLOR.g;
		if (verge < 0.0) {
			discard;
		}
	}
	vec3 col;
	float rough = 0.85;
	vec2 relief = vec2(0.0);
	float h = fine * 0.3;
	float basin = 0.0;
	float metal = 0.0;
	float paint_mask = 1.0 - smoothstep(0.1, 0.6, junction);

	if (cls == 20) {
		float joint;
		float sunk;
		p = walk_pom(p, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), px, sunk);
		col = sidewalk_at(p, px, mid, fine, joint, relief, rough);
		h = fine * 0.28 - joint * 0.35;
		// nas avenidas, a faixa tátil corre a 1,5 m do meio-fio; na esquina o x recomeça e ela para
		if (abs(x) > 9.0) {
			walk_tactile(abs(x) - 10.0, s, px, col, rough, h);
		}
		walk_wear(p, px, joint, col, rough, h);
		col *= 1.0 - 0.19 * cv_wet;
		col *= 1.0 - 0.35 * sunk;
		basin = -0.068 + joint * 0.11;
		rough = mix(rough, 0.46, cv_wet);
	} else if (cls == 21) { // espelho do meio-fio, com junta e marcas de respingo
		float joint = dash(x, 0.025, 1.2);
		col = vec3(0.23, 0.226, 0.211) * (0.71 + 0.19 * fine + 0.18 * smoothstep(0.0, 0.18, s));
		col *= (0.82 + 0.34 * mid) * (1.0 - 0.48 * joint);
		// caiação gasta em parte dos quarteirões: sai primeiro na quina e perto do chão
		float lime = smoothstep(0.52, 0.6, vnoise(p / 95.0 + 21.0));
		float left = smoothstep(0.30, 0.52, vnoise(p * 7.0 + s * 9.0) * 0.6 + vnoise(p * 23.0) * 0.4 + 0.25 * smoothstep(0.02, 0.09, s) - 0.12);
		col = mix(col, vec3(0.62, 0.61, 0.56) * (0.72 + 0.3 * mid), lime * left * 0.85);
		col = mix(col, vec3(0.15, 0.115, 0.075), (1.0 - smoothstep(0.0, 0.05, s)) * 0.55); // respingo de terra
		cv_weathering(cv_region(p, 0.0), 1.0 + mid * 0.29, cv_wet, col, rough);
		h = fine * 0.4 - joint * 0.35;
	} else if (cls == 5 || cls == 8) { // terra
		// Terra pisada com o mesmo relevo do chão em volta; o cascalho solto fica fora das trilhas.
		vec4 gd = vec4(dFdx(p), dFdy(p));
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		p = g_pom(G_DIRT, p, view, px, wpos.y, 1.0, g_pom_amount(px));
		float loose = 1.0 - min(1.0, line(x, -1.15, 0.9) + line(x, 1.15, 0.9));
		vec2 slope;
		vec4 soil = g_dirt(p, gd, px, vec3(0.44, 0.30, 0.20), vec3(0.35, 0.235, 0.155), rough, slope);
		vec2 st = p * 0.5;
		vec3 gravel = textureGrad(gravel_base, st, gd.xy * 0.5, gd.zw * 0.5).rgb;
		vec2 stones = textureGrad(gravel_normal, st, gd.xy * 0.5, gd.zw * 0.5).rg * 2.0 - 1.0;
		float cover = (0.18 + 0.34 * loose) * smoothstep(0.35, 0.65, mid + (soil.a - 0.5) * 0.4);
		relief = mix(vec2(slope.x, -slope.y), stones * 0.52, cover);
		rough = mix(rough, textureGrad(gravel_rough, st, gd.xy * 0.5, gd.zw * 0.5).r, cover);
		col = mix(soil.rgb, gravel * vec3(1.32, 1.27, 1.28), cover) * (0.84 + 0.32 * mid);
		h = soil.a;
		cv_weathering(cv_region(p, 0.0), 0.71 + mid * 0.47, cv_wet, col, rough);
		float rut = line(x, -1.15, 0.7) + line(x, 1.15, 0.7);
		col = mix(col, col * 0.82, rut * 0.6);
		// capim entre as rodas (só na vicinal) e entrando pela beirada
		float clump = rw_fbm(p * 1.7 + 4.0) + 0.35 * (vnoise(p * 9.0) - 0.5);
		float turf = cls == 8 ? smoothstep(0.0, 0.16, 0.62 - abs(x) + (clump - 0.5) * 1.5 - 0.22) : 0.0;
		turf = max(turf, 1.0 - smoothstep(0.0, 0.30, verge + (clump - 0.5) * 0.9));
		if (turf > 0.0) {
			float gr;
			vec2 gs;
			vec4 grass = g_grass(p, gd, px, vec3(0.105, 0.150, 0.040), vec3(0.185, 0.205, 0.070), 0.25, 0.4, gr, gs);
			turf = smoothstep(0.25, 0.75, turf * 1.25 + grass.a * 0.35 - 0.2);
			col = mix(col, grass.rgb, turf);
			relief = mix(relief, vec2(gs.x, -gs.y), turf);
			rough = mix(rough, gr, turf);
			h = mix(h, grass.a + 0.3, turf);
		}
		basin = rut * 0.17 - 0.035;
		col *= 1.0 - cv_wet * 0.3;
		rough = mix(rough, 0.38, cv_wet);
		h = h * 0.4 + rut * 0.3;
	} else if (cls == 6) { // ferrovia: brita e dormentes
		float gravel = mix(0.5, vnoise(p * 18.0), near22);
		col = vec3(0.48, 0.46, 0.43) * (0.75 + 0.4 * gravel);
		float sleeper = dash(s, 0.22, 0.62) * line(x, 0.0, 2.7);
		col = mix(col, vec3(0.30, 0.24, 0.18) * (0.8 + 0.3 * fine), sleeper);
		h = gravel * 0.6 + sleeper * 0.4;
	} else if (cls == 2 || cls == 9) { // viela cimentada e passarela de madeira
		if (cls == 9) {
			float plank = dash(s, 0.018, 0.25);
			col = vec3(0.46, 0.35, 0.24) * (0.8 + 0.3 * fine) * (1.0 - 0.4 * plank);
		} else {
			col = cv_paving(p, px * 0.7, relief, rough) * (0.84 + 0.32 * mid);
			rough = mix(rough, 0.39, cv_wet);
			relief *= 0.69;
		}
		cv_weathering(cv_region(p, 0.0), 0.57 + mid * 0.6, cv_wet, col, rough);
		h = fine;
	} else { // asfalto
		// O asfalto e a base da faixa usam as mesmas coordenadas mundiais nas emendas.
		float age = smoothstep(0.18, 0.83, vnoise(p / 170.0 + 3.7));
		col = asphalt_at(p, age, relief, rough);
		float agg = clamp(dot(col, vec3(1.75, 3.7, 0.85)), 0.0, 1.0);
		// Remendos pouco contrastados de borda irregular. Trincas vêm do material escaneado.
		float patch = smoothstep(0.70, 0.82, vnoise(p * 0.19 + 13.0) + (mid - 0.5) * 0.24);
		col *= 0.91 + 0.18 * mid - 0.15 * patch;
		relief *= 0.6 - 0.35 * cv_wet;
		float ax = abs(x);
		float track = 0.0;
		float wear_h = 0.0;
		if (cls != 22) {
			float lane = cls == 0 ? 3.0 : (cls == 1 ? 4.0 : 3.8);
			float wheel = abs(mod(ax, lane) - 0.5 * lane);
			float edge = cls == 0 || cls == 3 ? lane : 2.0 * lane;
			track = (1.0 - smoothstep(0.0, 0.52, abs(wheel - 0.8))) * paint_mask * step(ax, edge);
			col *= 1.0 - 0.16 * track;
			bool town = cls == 0 || cls == 1;
			float curb = cls == 0 ? 5.2 : (cls == 1 ? 8.5 : (cls == 3 ? 3.85 : 7.8));
			if (cls != 7) {
				road_wear(p, x, s, lane, curb - (town ? 0.32 : 0.0), track, age, px, col, rough, wear_h);
			}
			if (town) {
				road_lid(p, x, s, lane, px, col, rough, wear_h, metal);
				float gutter = line(ax, curb - 0.16, 0.32) * paint_mask;
				vec3 cement = vec3(0.18, 0.17, 0.15) * (0.78 + 0.32 * fine - 0.36 * dash(s, 0.02, 1.2));
				cement = road_gutter(p, x, s, curb - ax, px, cement, rough, wear_h);
				col = mix(col, cement, gutter);
				basin += 0.29 * gutter;
				if (paint_mask > 0.9) {
					road_drain(p, x, s, curb - ax, px, col, rough, wear_h, metal);
				}
			}
		}
		float worn = 0.72 + 0.2 * mid + (agg - 0.5) * 0.42;
		// a tinta sai em lascas, mais onde os pneus passam, e as trincas aparecem por ela
		vec3 bare = col;
		float chip = vnoise(p * 5.0) * 0.45 + vnoise(p * 19.0) * 0.35 + vnoise(p * 61.0) * 0.2 * near22 + 0.10 * (1.0 - near22);
		float bald = 0.27 + 0.17 * age + 0.14 * track + 0.10 * (vnoise(p * 0.08 + 5.0) - 0.5);
		float hold = smoothstep(bald - 0.05, bald + 0.07, chip) * (1.0 - 0.75 * clamp(-wear_h * 3.0, 0.0, 1.0)) * (1.0 - metal);
		hold = mix(0.92, hold, near6);
		vec3 white = vec3(0.82, 0.81, 0.74) * worn;
		vec3 yellow = vec3(0.96, 0.57, 0.052) * worn;
		if (cls == 22) { // as listras acompanham o tráfego e se repetem na largura da rua
			float stripe = dash(x + 0.2, 0.4, 0.8);
			col = mix(col, white, stripe);
		} else if (cls == 0) {
			col = mix(col, yellow, line(x, 0.0, 0.12) * dash(s, 3.0, 8.0) * paint_mask);
			col = mix(col, white, line(ax, 3.0, 0.1) * paint_mask * 0.85);
			float tick = dash(s, 0.1, 6.5) * line(ax, 3.95, 1.9);
			col = mix(col, white, tick * paint_mask * 0.7);
		} else if (cls == 1) { // avenida: eixo amarelo duplo, faixas brancas tracejadas
			float yl = line(x, -0.12, 0.12) + line(x, 0.12, 0.12);
			col = mix(col, yellow, yl * paint_mask);
			float wl = (line(x, 4.0, 0.12) + line(x, -4.0, 0.12)) * dash(s, 3.0, 9.0);
			col = mix(col, white, wl * paint_mask);
		} else if (cls == 3) { // rodovia simples
			float yl = (line(x, -0.12, 0.12) + line(x, 0.12, 0.12)) * mix(1.0, dash(s, 4.0, 12.0), step(0.5, hash12(floor(vec2(s / 300.0, 1.0)))));
			col = mix(col, yellow, yl * paint_mask);
			col = mix(col, white, (line(x, 3.7, 0.15) + line(x, -3.7, 0.15)) * paint_mask);
			col = mix(col, col * 1.25, step(3.85, abs(x)) * 0.5); // acostamento mais claro
		} else if (cls == 4) { // pista dupla
			col = mix(col, yellow, (line(x, -0.25, 0.15) + line(x, 0.25, 0.15)) * paint_mask);
			col = mix(col, white, (line(x, 3.9, 0.15) + line(x, -3.9, 0.15)) * dash(s, 4.0, 12.0) * paint_mask);
			col = mix(col, white, (line(x, 7.6, 0.18) + line(x, -7.6, 0.18)) * paint_mask);
			col = mix(col, col * 1.25, step(7.8, abs(x)) * 0.5);
		} else if (cls == 7) { // pista de pouso
			col = mix(vec3(0.42, 0.42, 0.41), vec3(0.36, 0.36, 0.35), agg) * (0.9 + 0.15 * mid);
			col = mix(col, white, line(x, 0.0, 0.9) * dash(s, 30.0, 50.0));
			col = mix(col, white, line(abs(x), 27.0, 0.9));
			col = mix(col, vec3(0.12), smoothstep(0.6, 0.9, vnoise(vec2(x * 0.5, s * 0.05))) * step(abs(x), 6.0) * 0.4); // borracha
		}
		if (cls != 7) {
			float paint = clamp(distance(col, bare) * 12.0, 0.0, 1.0);
			col = mix(bare, col, hold);
			rough = mix(rough, 0.6, paint * hold);
			wear_h += 0.22 * paint * hold * near22;
			if (cls == 3) { // tachas no eixo e na borda da rodovia
				road_studs(ax - 3.92, s, 16.0, vec3(0.80, 0.80, 0.74), px, col, rough, wear_h);
				road_studs(x, s + 4.0, 16.0, vec3(0.90, 0.46, 0.03), px, col, rough, wear_h);
			} else if (cls == 4) {
				road_studs(ax - 3.9, s, 12.0, vec3(0.80, 0.80, 0.74), px, col, rough, wear_h);
				// sonorizador fresado no acostamento
				float mill = dash(s, 0.16, 0.34) * line(ax, 8.2, 0.38);
				col *= 1.0 - 0.42 * mill;
				wear_h -= 0.5 * mill * near6;
			}
			// terra trazida da beirada
			float dust = (1.0 - smoothstep(0.0, 0.9, verge + 0.6 * (fine - 0.5))) * smoothstep(0.3, 0.6, mid);
			col = mix(col, vec3(0.20, 0.145, 0.095), dust * 0.55);
		}
		rough = mix(rough - track * 0.11 - patch * 0.065, 0.36 - 0.21 * smoothstep(0.5, 0.78, mid), cv_wet);
		col *= 1.0 - cv_wet * 0.2;
		h = (agg * 0.08 - patch * 0.035) * near6 + wear_h * 0.55;
	}
	float up = dot(NORMAL, VIEW_MATRIX[1].xyz);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	vec3 nb = abs(det) * NORMAL - grad * 0.008;
	float l2 = dot(nb, nb);
	if (l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.2) {
			NORMAL = bn;
		}
	}
	NORMAL = road_normal(NORMAL, relief, mat3(VIEW_MATRIX));
	if (cv_weather.y > 0.001 && cls != 21 && cls != 9 && cls != 6) {
		cv_puddle(p, px, basin, up, mat3(VIEW_MATRIX), NORMAL, col, rough);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
}
