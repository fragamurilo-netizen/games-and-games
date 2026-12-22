shader_type spatial;
// Chão do mapa inteiro de Costa Verde. O bioma de cada ponto vem da textura relevo (canal B do
// relevo.dat, 20 m por pixel); cada bioma tem seu padrão procedural (pasto com touceiras e partes
// secas, chão de mata com folhas, terra vermelha do cerrado, fileiras de cana e de lavoura, areia
// seca e molhada, mangue, rocha em camadas, quintal urbano). A troca entre biomas é misturada com
// ruído, sem degrau. Embaixo d'água: cáusticas.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;

uniform sampler2D relevo_tex : filter_nearest, repeat_disable;
// chão urbano por bairro (índice = bairro do canal A): 0 quintal, 1 favela, 2 gramado, 3 calçado,
// 4 industrial
uniform sampler2D district_kind_tex : filter_nearest, repeat_disable;
uniform vec4 world_rect = vec4(-18000.0, -41000.0, 20.0, 0.0); // x0, z0, metros por pixel
uniform vec2 world_size = vec2(2001.0, 2451.0);
uniform float sea_level = -0.6;
uniform float bump_strength = 1.0;
// relevo distante (malha grossa do estado inteiro): não desenha onde já há célula carregada
// nem na fatia feita à mão. x0, z0, x1, z1; desligado quando x1 <= x0.
uniform vec4 hole_a = vec4(0.0);
uniform vec4 hole_b = vec4(0.0);
// 1 no relevo distante: a mata é vista por cima das copas, não pelo folhiço do chão
uniform float canopy = 0.0;

#include "res://assets/shaders/ground.gdshaderinc"
#include "res://assets/shaders/coast_sand.gdshaderinc"
#include "res://assets/shaders/rain.gdshaderinc"
#include "res://assets/shaders/regional.gdshaderinc"
#include "res://assets/shaders/paving.gdshaderinc"

varying vec3 wpos;
varying vec3 wnrm;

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
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

// Praças e largos do centro: laje de concreto, bloquete, paralelepípedo ou pedra portuguesa,
// sorteados por trecho de 36 m. As juntas perdem contraste quando ficam menores que o pixel.
vec4 plaza(vec2 p, float fw, float mid, float fine) {
	vec2 block = floor(p / 36.0);
	float pick = hash12(block + 0.37);
	vec2 rim = 18.0 - abs(p - block * 36.0 - 18.0);
	float px = max(fw, 0.002);
	vec2 cell;
	float gap;
	float shift;
	if (min(rim.x, rim.y) < 0.3) {
		pick = 2.0;
		cell = rim.x < rim.y ? vec2(0.6, 1.2) : vec2(1.2, 0.6);
		gap = 0.008;
		shift = 0.0;
	} else if (pick < 0.32) {
		cell = vec2(2.0);
		gap = 0.022;
		shift = 0.0;
	} else if (pick < 0.58) {
		cell = vec2(0.2, 0.1);
		gap = 0.005;
		shift = 0.5;
	} else if (pick < 0.78) {
		cell = vec2(0.22, 0.14);
		gap = 0.016;
		shift = 0.5;
	} else {
		cell = vec2(0.07);
		gap = 0.007;
		shift = 0.0;
	}
	vec2 q = vec2(p.x + mod(floor(p.y / cell.y), 2.0) * cell.x * shift, p.y);
	float joint = max(paving_stripe(q.x + gap * 0.5, gap, cell.x, px), paving_stripe(q.y + gap * 0.5, gap, cell.y, px));
	float seen = 1.0 - smoothstep(0.25, 0.9, fw / cell.y);
	float tone = mix(0.5, hash12(floor(q / cell) + block * 3.0), seen);
	vec3 c;
	if (pick > 1.0) {
		c = vec3(0.21, 0.205, 0.20) * (0.85 + 0.3 * tone);
	} else if (pick < 0.32) {
		c = mix(vec3(0.42, 0.40, 0.37), vec3(0.32, 0.31, 0.29), tone * 0.7 + mid * 0.3);
		float crack = clamp((0.010 + fw * 0.5 - abs(vnoise(p * 1.3 + floor(tone * 9.0)) - 0.5) * 0.7) / max(fw, 0.004), 0.0, 1.0);
		c *= 1.0 - 0.45 * crack * step(0.72, tone) * seen * (1.0 - smoothstep(0.01, 0.05, fw));
	} else if (pick < 0.58) {
		float band = paving_stripe(p.y, 0.6, 4.0, px);
		c = mix(vec3(0.30, 0.29, 0.27), vec3(0.27, 0.115, 0.072), band) * (0.78 + 0.44 * tone);
	} else if (pick < 0.78) {
		c = mix(vec3(0.16, 0.157, 0.153), vec3(0.31, 0.29, 0.26), tone);
	} else {
		float wave = sin(p.x * 0.45 + sin(p.y * 0.38) * 2.2 + block.y);
		c = mix(vec3(0.040, 0.043, 0.047), vec3(0.43, 0.405, 0.345), smoothstep(-0.03 - fw, 0.03 + fw, wave));
		c *= 0.8 + 0.4 * tone;
	}
	c *= 0.9 + 0.2 * fine;
	// mato e terra na junta onde pisam pouco
	float weed = smoothstep(0.52, 0.7, fbm(p * 0.6 + 7.0)) * seen;
	c = mix(c, mix(c * 0.42, vec3(0.085, 0.115, 0.035), weed), joint * 0.85);
	return vec4(c, 0.86 - joint * 0.5 + (tone - 0.5) * 0.12 * seen + fine * 0.05);
}

// cor (rgb), altura do relevo fino (a) e rugosidade de um bioma
vec4 biome_col(int b, vec2 p, vec4 gd, float big, float mid, float fine, float fw, out float rough, out vec2 slope) {
	rough = 0.92;
	slope = vec2(0.0);
	vec3 c;
	float h = fine;
	if (b == 2 || b == 13 || b == 9) { // pasto, parque, quintal urbano
		vec3 g1 = b == 13 ? vec3(0.088, 0.205, 0.052) : vec3(0.128, 0.215, 0.051);
		vec3 g2 = b == 13 ? vec3(0.235, 0.420, 0.097) : vec3(0.335, 0.413, 0.108);
		float dry = b == 13 ? 0.0 : smoothstep(0.6, 0.85, mid) * 0.35;
		vec4 g = g_grass(p, gd, fw, mix(g1, g2, smoothstep(0.3, 0.7, big) * 0.4), g2, dry, b == 13 ? 0.75 : (b == 2 ? 1.3 : 1.0), rough, slope);
		c = g.rgb;
		h = g.a;
		if (b == 13) { // grama aparada com faixas de corte
			c = mix(c, c * (0.9 + 0.12 * step(0.5, fract(p.x / 6.0))), 0.6);
		}
		if (b == 9) { // quintal: grama gasta e terra batida
			float bare = smoothstep(0.45, 0.7, fbm(p * 0.09 + 3.0));
			float rd;
			vec2 sd;
			vec4 d = g_dirt(p, gd, fw, vec3(0.36, 0.27, 0.185), vec3(0.29, 0.215, 0.15), rd, sd);
			bare = smoothstep(0.15, 0.75, bare + (d.a - h) * 0.5);
			c = mix(c, d.rgb, bare);
			h = mix(h, d.a, bare);
			slope = mix(slope, sd, bare);
			rough = mix(rough, rd, bare);
		}
	} else if (b == 101) { // favela e palafita: terra batida, cimento rachado, pouco mato
		vec3 dirt = mix(vec3(0.56, 0.39, 0.27), vec3(0.45, 0.32, 0.23), mid);
		float slab = smoothstep(0.48, 0.56, fbm(p * 0.11 + 2.0));
		vec3 cem = vec3(0.37, 0.35, 0.32) * (0.88 + 0.16 * vnoise(p * 1.7));
		float crack = smoothstep(0.03, 0.0, abs(vnoise(p * 0.9) - 0.5)) * slab;
		float rs;
		vec4 d = g_dirt(p, gd, fw, dirt * 0.74, dirt * 0.62, rs, slope);
		slope *= 1.0 - slab * 0.85;
		c = mix(d.rgb, cem, slab * 0.85) * (0.92 + 0.12 * fine) - crack * 0.12;
		float weed = smoothstep(0.66, 0.8, fbm(p * 0.21 - 4.0)) * (1.0 - slab);
		c = mix(c, vec3(0.36, 0.45, 0.2) * (0.8 + 0.3 * fine), weed * 0.7);
		float stain = smoothstep(0.7, 0.85, vnoise(p * 0.35 + 9.0));
		c *= 1.0 - stain * 0.18;
		h = fine * 0.5 + slab * 0.2;
	} else if (b == 102) { // gramado bem cuidado (casas nobres, campus, eixo, superquadra)
		vec4 g = g_grass(p, gd, fw, vec3(0.15, 0.33, 0.10), vec3(0.29, 0.47, 0.14), 0.0, 0.7, rough, slope);
		c = mix(g.rgb, g.rgb * (0.92 + 0.1 * step(0.5, fract((p.x + p.y) / 5.0))), 0.6);
		h = g.a;
	} else if (b == 103) { // centro: cada quadra com o seu piso, entre faixas de granito
		vec4 floor_col = plaza(p, fw, mid, fine);
		c = floor_col.rgb;
		float dirt = smoothstep(0.56, 0.84, fbm(p * 0.15));
		c = mix(c, c * vec3(0.55, 0.49, 0.40), dirt * 0.7);
		h = floor_col.a;
		rough = 0.8;
	} else if (b == 104) { // pátio industrial e de porto: concreto gasto, cascalho, mancha de óleo
		vec3 conc = mix(vec3(0.39, 0.37, 0.33), vec3(0.26, 0.25, 0.22), mid);
		float gravel = smoothstep(0.55, 0.7, fbm(p * 0.07 + 11.0));
		c = mix(conc, vec3(0.5, 0.45, 0.39) * (0.8 + 0.4 * vnoise(p * 6.0)), gravel * 0.8);
		float oil = smoothstep(0.75, 0.9, vnoise(p * 0.4 - 3.0));
		c = mix(c, vec3(0.18, 0.17, 0.16), oil * 0.5) * (0.9 + 0.14 * fine);
		h = fine * 0.4 + gravel * 0.3;
		rough = 0.85;
	} else if (b == 3 || b == 11 || b == 16 || b == 17) { // chão de mata e de plantio: folhiço
		vec3 la = b == 16 ? vec3(0.34, 0.27, 0.18) : vec3(0.17, 0.11, 0.055);
		vec3 lb = b == 16 ? vec3(0.52, 0.40, 0.26) : vec3(0.40, 0.23, 0.09);
		vec4 g = g_litter(p, gd, fw, la, lb, rough, slope);
		c = g.rgb;
		h = g.a;
	} else if (b == 4 || b == 14) { // cerrado e campo de altitude: capim ralo sobre terra vermelha
		float rd;
		vec2 sd;
		vec4 soil = g_dirt(p, gd, fw, vec3(0.40, 0.19, 0.10), vec3(0.32, 0.145, 0.078), rd, sd);
		vec4 gr = g_grass(p, gd, fw, b == 4 ? vec3(0.26, 0.235, 0.065) : vec3(0.18, 0.25, 0.083), b == 4 ? vec3(0.49, 0.411, 0.153) : vec3(0.36, 0.412, 0.172), b == 4 ? 0.38 : 0.17, 1.3, rough, slope);
		float g = smoothstep(0.15, 0.5, mid + fine * 0.3) * (b == 4 ? 0.85 : 0.95);
		g = smoothstep(0.25, 0.65, g + (gr.a - soil.a) * 0.45);
		slope = mix(sd, slope, g);
		c = mix(soil.rgb, gr.rgb, g);
		h = mix(soil.a * 0.6, gr.a, g);
		rough = mix(rd, rough, g);
	} else if (b == 5 || b == 6) { // cana e lavoura em fileiras (talhões de 240 m)
		vec2 cell = floor(p / 240.0);
		float ang = hash12(cell) * 6.2831;
		vec2 dir = vec2(cos(ang), sin(ang));
		float row = dot(p, vec2(-dir.y, dir.x));
		float stripe = smoothstep(0.35, 0.5, abs(fract(row / (b == 5 ? 1.5 : 0.9)) - 0.5) * 2.0);
		vec3 soil = b == 5 ? vec3(0.45, 0.32, 0.22) : vec3(0.52, 0.40, 0.28);
		vec3 crop = b == 5 ? vec3(0.42, 0.58, 0.22) : vec3(0.40, 0.55, 0.20);
		float stage = hash12(cell + 7.0);
		if (b == 6 && stage < 0.3) crop = soil * 1.12; // arado
		float rs;
		vec4 d = g_dirt(p, gd, fw, soil * 0.72, soil * 0.56, rs, slope);
		// sulco e camalhão do arado; a sombra das plantas fica na linha
		c = d.rgb * (0.74 + 0.34 * stripe);
		c = mix(c, crop * 0.42 * d.rgb / max(soil * 0.64, vec3(0.05)), (1.0 - stripe) * smoothstep(0.03, 0.14, fw) * 0.85);
		h = d.a * 0.6 + 0.4 * stripe;
		rough = rs;
	} else if (b == 1 || b == 12 || b == 0) { // areia, restinga, fundo do mar
		// areia de praia: seca e clara em cima (fofa, cheia de pegadas e pequenas dunas), linha de
		// maré com conchas, alga e gravetos, faixa molhada escura e lisa que brilha, marcas de
		// ondulação perto da água; restinga com moitas por cima
		float y = wpos.y - sea_level;
		float rip = sin(p.y * 1.9 + p.x * 0.35 + mid * 5.0) * 0.5 + 0.5;
		float rip2 = sin(dot(p, vec2(0.83, 2.6)) + fbm(p * 0.21) * 6.0) * 0.5 + 0.5;
		vec3 dry = mix(vec3(0.87, 0.79, 0.63), vec3(0.78, 0.69, 0.53), mid * 0.7 + big * 0.3);
		// pegadas e bolsões de areia revolvida (só na areia seca)
		float steps = smoothstep(0.62, 0.8, vnoise(p * 1.7 + vec2(fine * 3.0)));
		dry *= 1.0 - steps * 0.09;
		dry *= 0.96 + 0.06 * rip2 + 0.05 * (fine - 0.5);
		// linha de maré: onde a onda alcança na maré cheia
		float tide = 1.05 + 0.35 * (vnoise(p * 0.05) - 0.5);
		float wrack = (1.0 - smoothstep(0.0, 0.16, abs(y - tide))) * smoothstep(0.35, 0.75, vnoise(p * 0.9 + 3.1));
		vec3 c_wrack = mix(vec3(0.36, 0.30, 0.20), vec3(0.20, 0.26, 0.14), vnoise(p * 2.3));
		// faixa molhada
		float wet = 1.0 - smoothstep(tide - 0.35, tide - 0.05, y);
		vec3 damp = mix(vec3(0.62, 0.54, 0.41), vec3(0.47, 0.41, 0.31), smoothstep(0.35, 0.9, 1.0 - y / max(tide, 0.1)));
		damp *= 0.94 + 0.08 * rip;
		vec3 sand = mix(dry, damp, wet);
		sand = mix(sand, c_wrack, wrack * 0.7);
		// conchas e pedrinhas espalhadas
		float shell = step(0.985, hash12(floor(p * 6.0))) * (1.0 - wet * 0.6);
		sand = mix(sand, vec3(0.97, 0.95, 0.9), shell * 0.8);
		rough = mix(0.95, 0.22, wet * wet);
		c = sand;
		if (b == 12) {
			float scrub = smoothstep(0.42, 0.62, fbm(p * 0.35));
			float rs;
			vec4 g = g_grass(p, gd, fw, vec3(0.16, 0.21, 0.075), vec3(0.33, 0.35, 0.145), 0.25, 1.2, rs, slope);
			scrub = smoothstep(0.3, 0.7, scrub + (g.a - 0.5) * 0.6);
			slope *= scrub;
			c = mix(sand, g.rgb, scrub * 0.95);
		}
		h = mix(g_sand_h(p, fw), rip * 0.55, wet);
	} else if (b == 7) { // rocha
		vec4 g = g_rock(p, wpos.y, gd, fw, vec3(0.40, 0.375, 0.335), vec3(0.265, 0.25, 0.225), rough, slope);
		c = g.rgb;
		h = g.a;
	} else if (b == 8) { // mangue: lama escura e brilhante
		float rs;
		vec4 d = g_dirt(p, gd, fw, vec3(0.115, 0.098, 0.072), vec3(0.165, 0.15, 0.108), rs, slope);
		c = d.rgb;
		rough = mix(0.30, 0.62, smoothstep(0.3, 0.7, d.a));
		h = d.a;
	} else if (b == 15) { // terra batida
		vec4 g = g_dirt(p, gd, fw, vec3(0.44, 0.285, 0.18), vec3(0.35, 0.225, 0.145), rough, slope);
		c = g.rgb;
		h = g.a;
	} else { // leito de rio e lago
		float rs;
		vec4 d = g_dirt(p, gd, fw, vec3(0.255, 0.215, 0.16), vec3(0.34, 0.295, 0.225), rs, slope);
		c = d.rgb;
		rough = 0.6;
		h = d.a;
	}
	return vec4(c, h);
}

// Tapete de copas: cada célula é uma árvore redonda, com claro em cima e sombra entre elas.
vec4 crowns(vec2 p, int b, float fw, float big, float mid, out vec2 slope) {
	float size = b == 16 ? 4.5 : (b == 8 ? 5.0 : 8.5);
	vec2 q = p / size;
	vec2 n = floor(q);
	vec2 f = fract(q);
	float best = 8.0;
	vec2 to = vec2(0.0);
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = g + 0.15 + 0.7 * vec2(hash12(n + g), hash12(n + g + 31.7)) - f;
			float d = dot(o, o) * (0.75 + 0.5 * hash12(n + g + 7.0));
			if (d < best) {
				best = d;
				to = o;
				id = hash12(n + g + 3.0);
			}
		}
	}
	float seen = 1.0 - smoothstep(0.35, 1.1, fw / size);
	float dome = 1.0 - smoothstep(0.05, 0.55, best);
	vec3 dark = b == 8 ? vec3(0.030, 0.062, 0.022) : (b == 16 ? vec3(0.055, 0.085, 0.045) : vec3(0.022, 0.058, 0.016));
	vec3 pale = b == 8 ? vec3(0.075, 0.125, 0.040) : (b == 16 ? vec3(0.120, 0.165, 0.085) : vec3(0.085, 0.150, 0.035));
	vec3 c = mix(dark, pale, clamp(0.25 + 0.5 * big + 0.35 * (mid - 0.5) + (id - 0.5) * 0.5 * seen, 0.0, 1.0));
	if (b == 3) c = mix(c, vec3(0.42, 0.28, 0.03), step(0.985, id) * seen);
	c *= mix(0.80, 0.42 + 0.68 * dome, seen);
	slope = to * 1.3 * seen;
	return vec4(c, mix(0.6, dome, seen));
}

ivec2 texel(vec2 p) {
	vec2 f = (p - world_rect.xy) / world_rect.z;
	return clamp(ivec2(floor(f)), ivec2(0), ivec2(world_size) - 1);
}

int biome_at(ivec2 t, out float via) {
	vec4 px = texelFetch(relevo_tex, t, 0);
	int bits = int(round(px.b * 255.0));
	via = (bits & 32) != 0 ? 1.0 : 0.0;
	int b = bits & 31;
	if (b == 9) {
		int dist = int(round(px.a * 255.0));
		int k = int(round(texelFetch(district_kind_tex, ivec2(dist, 0), 0).r * 255.0));
		if (dist > 0 && k > 0) {
			return 100 + k;
		}
	}
	return b;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

bool in_hole(vec2 p, vec4 r) {
	return r.z > r.x && p.x > r.x && p.x < r.z && p.y > r.y && p.y < r.w;
}

int ground_kind(int b) {
	if (b == 2 || b == 13 || b == 9 || b == 102 || b == 4 || b == 14) return G_GRASS;
	if (b == 3 || b == 11 || b == 16 || b == 17) return G_LITTER;
	if (b == 1 || b == 12) return G_SAND;
	if (b == 7) return G_ROCK;
	if (b == 15 || b == 101) return G_DIRT;
	return 0;
}

void fragment() {
	vec2 p0 = wpos.xz;
	if (in_hole(p0, hole_a) || in_hole(p0, hole_b)) {
		discard;
	}
	// Em encostas vistas de raspão, as derivadas da posição saltam de uma
	// face à outra. Projetar um pixel no plano da normal interpolada mantém
	// o mesmo nível de detalhe nos dois lados da diagonal da malha.
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float incidence = abs(dot(NORMAL, VIEW));
	float fw = max(max(length(dFdx(p0)), length(dFdy(p0))), 1e-5);
	float grazing = 1.0 - smoothstep(0.37, 0.60, incidence);
	if (grazing > 0.0) {
		float view_depth = PROJECTION_MATRIX[3].w > 0.5 ? 1.0 : max(0.1, -VERTEX.z);
		float pixel = (2.0 * view_depth) / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1].y));
		vec2 slope_ray = V.xz / max(0.19, incidence);
		vec2 along_x = INV_VIEW_MATRIX[0].xz - slope_ray * NORMAL.x;
		vec2 along_y = INV_VIEW_MATRIX[1].xz - slope_ray * NORMAL.y;
		float span = pixel * max(length(along_x), length(along_y));
		fw = mix(fw, span, grazing);
	}
	float big = fbm(p0 * 0.02);
	float mid = fbm(p0 * 0.3);
	float fine = vnoise(p0 * 3.5);
	// borda dos biomas desenhada pelo ruído (nada de quadradinho de 20 m)
	vec2 jit = (vec2(fbm(p0 * 0.035 + 5.0), fbm(p0 * 0.035 - 9.0)) - 0.5) * world_rect.z * 1.4;
	vec2 f = (p0 + jit - world_rect.xy) / world_rect.z - 0.5;
	vec2 base = floor(f);
	vec2 t = fract(f);
	t = smoothstep(0.15, 0.85, t);
	ivec2 i00 = clamp(ivec2(base), ivec2(0), ivec2(world_size) - 2);
	float v00; float v10; float v01; float v11;
	int b00 = biome_at(i00, v00);
	int b10 = biome_at(i00 + ivec2(1, 0), v10);
	int b01 = biome_at(i00 + ivec2(0, 1), v01);
	int b11 = biome_at(i00 + ivec2(1, 1), v11);
	// encosta íngreme vira rocha e terra
	float slope = 1.0 - clamp(normalize(wnrm).y, 0.0, 1.0);
	float rk = smoothstep(0.38, 0.6, slope + (mid - 0.5) * 0.25);
	// o bioma que mais pesa aqui decide o relevo do parallax
	float w00 = (1.0 - t.x) * (1.0 - t.y);
	float w10 = t.x * (1.0 - t.y);
	float w01 = (1.0 - t.x) * t.y;
	float w11 = t.x * t.y;
	int bm = b00;
	float wm = w00;
	if (w10 > wm) { bm = b10; wm = w10; }
	if (w01 > wm) { bm = b01; wm = w01; }
	if (w11 > wm) { bm = b11; wm = w11; }
	int kind = rk > 0.5 ? G_ROCK : ground_kind(bm);
	float under = 1.0 - smoothstep(sea_level - 0.6, sea_level - 0.05, wpos.y);
	float glen = bm == 13 ? 0.75 : (bm == 102 ? 0.7 : ((bm == 2 || bm == 4 || bm == 14) ? 1.3 : 1.0));
	if (kind != G_GRASS) glen = 1.0;
	// O gradiente vem do plano de cima: o desvio do parallax não borra a borda.
	vec4 gd = vec4(dFdx(p0), dFdy(p0));
	vec2 p = g_pom(kind, p0, V, fw, wpos.y, glen, g_pom_amount(fw) * (1.0 - under));
	// Até quatro amostras do mapa por pixel, geralmente todas do mesmo
	// bioma. Somar os pesos antes de calcular o material evita até três
	// repetições do folhiço, da grama ou do cascalho na borda dos bairros.
	float via = dot(vec4(v00, v10, v01, v11), vec4(w00, w10, w01, w11));
	if (b11 == b00) { w00 += w11; w11 = 0.0; }
	else if (b11 == b10) { w10 += w11; w11 = 0.0; }
	else if (b11 == b01) { w01 += w11; w11 = 0.0; }
	if (b01 == b00) { w00 += w01; w01 = 0.0; }
	else if (b01 == b10) { w10 += w01; w01 = 0.0; }
	if (b10 == b00) { w00 += w10; w10 = 0.0; }
	ivec4 biomes = ivec4(b00, b10, b01, b11);
	vec4 weights = vec4(w00, w10, w01, w11);
	vec4 c = vec4(0.0);
	float leafy = 0.0;
	float rough = 0.0;
	float sand_mix = 0.0;
	float paving_mix = 0.0;
	vec2 slope_xz = vec2(0.0);
	for (int j = 0; j < 4; j++) {
		if (weights[j] > 0.0) {
			float r;
			vec2 sl;
			if (canopy > 0.5 && (biomes[j] == 3 || biomes[j] == 11 || biomes[j] == 16 || biomes[j] == 8)) {
				c += weights[j] * crowns(p, biomes[j], fw, big, mid, sl);
				r = 0.95;
				leafy += weights[j];
			} else {
				c += weights[j] * biome_col(biomes[j], p, gd, big, mid, fine, fw, r, sl);
			}
			slope_xz += weights[j] * sl;
			rough += weights[j] * r;
			if (biomes[j] == 1 || biomes[j] == 0) sand_mix += weights[j];
			if (biomes[j] == 12) sand_mix += weights[j] * 0.35;
			if (biomes[j] == 103 || biomes[j] == 104) paving_mix += weights[j];
			if (biomes[j] == 101) paving_mix += weights[j] * 0.56;
		}
	}
	vec3 col = c.rgb;
	float h = c.a;
	// a copa cobre a encosta: sobra pedra só no paredão
	rk *= 1.0 - leafy * (1.0 - smoothstep(0.30, 0.42, slope));
	// acostamento: terra batida e cascalho perto das rodovias
	col = mix(col, vec3(0.55, 0.48, 0.38) * (0.85 + 0.25 * fine), via * 0.35 * smoothstep(0.3, 0.7, mid));
	if (rk > 0.001) {
		float rr;
		vec2 rs;
		// Na parede quase em pé o plano xz esticaria a pedra: projeta de lado.
		vec2 rp = p;
		vec4 rgd = gd;
		vec3 an = abs(wnrm);
		if (an.y < 0.62) {
			rp = an.x > an.z ? wpos.zy : wpos.xy;
			rgd = vec4(dFdx(rp), dFdy(rp));
		}
		vec4 rock = g_rock(rp, wpos.y, rgd, fw, vec3(0.40, 0.375, 0.335), vec3(0.265, 0.25, 0.225), rr, rs);
		slope_xz = mix(slope_xz, rs, rk);
		col = mix(col, rock.rgb, rk);
		h = mix(h, rock.a, rk);
		rough = mix(rough, rr, rk);
	}
	// A textura do concreto termina gradualmente na borda do pátio.
	vec2 paving_relief = vec2(0.0);
	float coverage = paving_mix * (1.0 - rk) * (1.0 - under);
	if (coverage > 0.001) {
		float paving_r;
		vec3 paving = cv_paving(p0, fw, paving_relief, paving_r);
		col *= mix(vec3(1.0), clamp(paving * 4.33, vec3(0.43), vec3(1.32)), coverage);
		rough = mix(rough, paving_r, coverage * 0.62);
	}
	// A mesma terra e o mesmo depósito de umidade continuam do caminho ao acostamento.
	float exposure = (1.0 - sand_mix) * (1.0 - under);
	if (exposure > 0.0) {
		cv_weathering(cv_region(wpos.xz, 0.0), exposure * (0.32 + 0.46 * mid), cv_wet, col, rough);
	}
	// embaixo d'água: cáusticas e tom esverdeado
	if (under > 0.0) {
		vec2 q = p * 0.55 + vec2(TIME * 0.3, TIME * 0.21);
		float ca = pow(1.0 - abs(vnoise(q) - vnoise(q * 1.7 + 3.1)), 8.0);
		col = mix(col, col * vec3(0.75, 0.92, 0.95) + ca * 0.35, under * clamp(1.0 + (wpos.y - sea_level) * 0.15, 0.0, 1.0));
	}
	// A junta da placa e as depressões retêm a água por mais tempo.
	float damp = cv_wet * (1.0 - 0.34 * h);
	rough = mix(rough, 0.24, damp * (bm == 103 || bm == 104 ? 0.85 : 0.57));
	col *= 1.0 - damp * 0.28;

	// Inclinação fina das folhas e pedras, somada à normal da malha. Some onde o
	// pixel já não enxerga a folha, para não virar chiado.
	float relief = mix(bump_strength * (1.0 - smoothstep(0.02, 0.30, fw) * 0.8), 1.0, leafy) * (1.0 - under * 0.6);
	vec3 grain_n = mat3(VIEW_MATRIX) * vec3(slope_xz.x, 0.0, slope_xz.y);
	NORMAL = normalize(NORMAL + (grain_n - NORMAL * dot(grain_n, NORMAL)) * relief);
	if (coverage > 0.001) {
		vec3 grain = mat3(VIEW_MATRIX) * vec3(paving_relief.x, 0.0, -paving_relief.y);
		NORMAL = normalize(NORMAL + coverage * grain * bump_strength);
	}
	float occlusion = kind != 0 ? g_ao(kind, h) : 0.85 + 0.15 * h;
	if (sand_mix > 0.002 && under < 1.0) {
		float tide = 0.80 + 0.26 * (mid - 0.5) + 0.2 * cv_weather.w;
		float wet_sand = max(0.73 * cv_wet, 1.0 - smoothstep(0.08, tide, wpos.y - sea_level));
		cv_sand(p, fw, wet_sand, sand_mix * (1.0 - rk) * (1.0 - under),
			h * 0.7 + mid * 0.3, mat3(VIEW_MATRIX), NORMAL, col, rough, occlusion);
	}
	if (cv_weather.y > 0.001 && under < 0.01 && (bm == 103 || bm == 104 || bm == 101)) {
		cv_puddle(wpos.xz, fw, (0.5 - h) * 0.12, wnrm.y, mat3(VIEW_MATRIX), NORMAL, col, rough);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	AO = occlusion;
	AO_LIGHT_AFFECT = 0.5;
	if (kind == G_GRASS) {
		BACKLIGHT = col * 0.22 * h;
	}
}
