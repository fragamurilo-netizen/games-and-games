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

#include "res://assets/shaders/ground.gdshaderinc"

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

// cor (rgb), altura do relevo fino (a) e rugosidade de um bioma
vec4 biome_col(int b, vec2 p, float big, float mid, float fine, float fw, out float rough) {
	rough = 0.92;
	vec3 c;
	float h = fine;
	if (b == 2 || b == 13 || b == 9) { // pasto, parque, quintal urbano
		vec3 g1 = vec3(0.33, 0.47, 0.18);
		vec3 g2 = vec3(0.50, 0.58, 0.24);
		float dry = b == 13 ? 0.0 : smoothstep(0.6, 0.85, mid) * 0.35;
		vec4 g = g_grass(p, fw, mix(g1, g2, smoothstep(0.3, 0.7, big) * 0.4), g2, dry, b == 13 ? 0.75 : (b == 2 ? 1.3 : 1.0), rough);
		c = g.rgb;
		h = g.a;
		if (b == 13) { // grama aparada com faixas de corte
			c = mix(c, c * (0.9 + 0.12 * step(0.5, fract(p.x / 6.0))), 0.6);
		}
		if (b == 9) { // quintal: grama gasta, terra, cimentado
			float bare = smoothstep(0.45, 0.7, fbm(p * 0.09 + 3.0));
			float rd;
			vec4 d = g_dirt(p, fw, vec3(0.52, 0.42, 0.31), vec3(0.45, 0.36, 0.27), rd);
			c = mix(c, d.rgb, bare * 0.7);
			h = mix(h, d.a, bare * 0.7);
			float slab = smoothstep(0.62, 0.68, fbm(p * 0.05 - 7.0));
			c = mix(c, vec3(0.6, 0.59, 0.56) * (0.9 + 0.1 * fine), slab * 0.8);
			h = mix(h, 0.8, slab * 0.8);
		}
	} else if (b == 101) { // favela e palafita: terra batida, cimento rachado, pouco mato
		vec3 dirt = mix(vec3(0.56, 0.39, 0.27), vec3(0.45, 0.32, 0.23), mid);
		float slab = smoothstep(0.48, 0.56, fbm(p * 0.11 + 2.0));
		vec3 cem = vec3(0.60, 0.58, 0.55) * (0.88 + 0.16 * vnoise(p * 1.7));
		float crack = smoothstep(0.03, 0.0, abs(vnoise(p * 0.9) - 0.5)) * slab;
		c = mix(dirt, cem, slab * 0.85) * (0.86 + 0.22 * fine) - crack * 0.12;
		float weed = smoothstep(0.66, 0.8, fbm(p * 0.21 - 4.0)) * (1.0 - slab);
		c = mix(c, vec3(0.36, 0.45, 0.2) * (0.8 + 0.3 * fine), weed * 0.7);
		float stain = smoothstep(0.7, 0.85, vnoise(p * 0.35 + 9.0));
		c *= 1.0 - stain * 0.18;
		h = fine * 0.5 + slab * 0.2;
	} else if (b == 102) { // gramado bem cuidado (casas nobres, campus, eixo, superquadra)
		vec4 g = g_grass(p, fw, vec3(0.30, 0.50, 0.17), vec3(0.40, 0.57, 0.21), 0.0, 0.7, rough);
		c = mix(g.rgb, g.rgb * (0.92 + 0.1 * step(0.5, fract((p.x + p.y) / 5.0))), 0.6);
		h = g.a;
	} else if (b == 103) { // centro: cada quadra (uns 36 m) tem o seu piso, com canteiros e sujeira
		vec2 qd = floor(p / 36.0);
		float pick = hash12(qd + 0.37);
		vec3 avg;
		float joint;
		vec3 piece;
		if (pick < 0.3) { // placas de concreto de 1,5 m, fiadas desencontradas
			vec2 q = p / 1.5;
			q.x += 0.5 * mod(floor(q.y), 2.0);
			vec2 g = fract(q);
			float d = min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)) * 1.5;
			joint = 1.0 - smoothstep(0.008, 0.008 + fw * 1.2, d);
			float tone = hash12(floor(q) + qd);
			piece = mix(vec3(0.56, 0.55, 0.52), vec3(0.47, 0.46, 0.43), tone * 0.8 + mid * 0.2);
			float crack = smoothstep(0.02, 0.0, abs(vnoise(p * 1.3 + tone * 9.0) - 0.5)) * step(0.7, tone);
			piece *= 1.0 - crack * 0.25;
			avg = vec3(0.5, 0.49, 0.46);
		} else if (pick < 0.55) { // bloquete intertravado (20 × 10 cm), com faixa vermelha de vez em quando
			vec2 q = p / vec2(0.2, 0.1);
			q.x += 0.5 * mod(floor(q.y), 2.0);
			vec2 g = fract(q);
			float d = min(min(g.x, 1.0 - g.x) * 0.2, min(g.y, 1.0 - g.y) * 0.1);
			joint = 1.0 - smoothstep(0.004, 0.004 + fw * 0.8, d);
			float tone = hash12(floor(q));
			float red = step(0.5, fract(floor(p.y / 4.0) * 0.37 + pick * 3.0)) * step(abs(fract(p.y / 4.0) - 0.5), 0.12);
			piece = mix(vec3(0.5, 0.49, 0.47), vec3(0.55, 0.32, 0.26), red) * (0.88 + 0.2 * tone);
			avg = mix(vec3(0.46, 0.45, 0.43), piece, 0.5);
		} else if (pick < 0.75) { // paralelepípedo de granito
			vec2 q = p / vec2(0.22, 0.14);
			q.x += hash12(vec2(floor(q.y), qd.x)) ;
			vec2 g = fract(q);
			float d = min(min(g.x, 1.0 - g.x) * 0.22, min(g.y, 1.0 - g.y) * 0.14);
			joint = 1.0 - smoothstep(0.01, 0.01 + fw * 0.8, d);
			float tone = hash12(floor(q) + 4.0);
			piece = mix(vec3(0.44, 0.43, 0.42), vec3(0.58, 0.55, 0.52), tone) * (0.9 + 0.15 * fine);
			avg = vec3(0.42, 0.41, 0.39);
		} else { // pedra portuguesa em ondas
			float wave = sin(p.x * 0.45 + sin(p.y * 0.38) * 2.2 + qd.y);
			vec2 q = p / 0.07;
			vec2 g = fract(q);
			float d = min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)) * 0.07;
			joint = 1.0 - smoothstep(0.004, 0.004 + fw * 0.8, d);
			piece = mix(vec3(0.13, 0.13, 0.13), vec3(0.8, 0.78, 0.73), smoothstep(-0.05, 0.05, wave)) * (0.85 + 0.25 * hash12(floor(q)));
			avg = mix(vec3(0.13), vec3(0.8, 0.78, 0.73), smoothstep(-0.05, 0.05, wave)) * 0.92;
		}
		// longe, a junta some numa média (sem serrilhado)
		float far = smoothstep(pick < 0.3 ? 0.05 : 0.012, pick < 0.3 ? 0.25 : 0.05, fw);
		joint = mix(joint, 0.0, far);
		piece = mix(piece, avg, far * 0.7);
		c = mix(piece, vec3(0.24, 0.23, 0.21), joint * 0.75);
		// mato na junta e sujeira escorrida
		float weed = smoothstep(0.7, 0.85, fbm(p * 0.6 + 7.0)) * joint;
		c = mix(c, vec3(0.3, 0.38, 0.16), weed * 0.8);
		float dirt = smoothstep(0.55, 0.85, fbm(p * 0.12));
		c = mix(c, c * vec3(0.72, 0.68, 0.6), dirt * 0.5);
		float gum = step(0.993, hash12(floor(p * 3.0))) * (1.0 - far);
		c = mix(c, vec3(0.2, 0.2, 0.2), gum * 0.5);
		h = (1.0 - joint) * 0.8 + fine * 0.2;
		rough = 0.82;
		// canteiro de grama com meio-fio de concreto em parte das quadras
		vec2 bc = floor(p / 18.0);
		if (hash12(bc + 3.3) < 0.14) {
			vec2 lp = fract(p / 18.0) * 18.0;
			vec2 sz = vec2(4.0 + 8.0 * hash12(bc + 1.1), 3.0 + 6.0 * hash12(bc + 2.2));
			vec2 dd = abs(lp - 9.0) - sz * 0.5;
			float inside = step(max(dd.x, dd.y), 0.0);
			float rim = step(max(dd.x, dd.y), 0.0) * step(-0.18, max(dd.x, dd.y));
			float gr;
			vec4 g = g_grass(p, fw, vec3(0.30, 0.46, 0.17), vec3(0.42, 0.52, 0.22), 0.2, 0.7, gr);
			c = mix(c, g.rgb, inside * (1.0 - rim));
			c = mix(c, vec3(0.66, 0.65, 0.61) * (0.9 + 0.1 * fine), rim);
			h = mix(h, g.a, inside * (1.0 - rim));
		}
	} else if (b == 104) { // pátio industrial e de porto: concreto gasto, cascalho, mancha de óleo
		vec3 conc = mix(vec3(0.57, 0.56, 0.53), vec3(0.47, 0.46, 0.44), mid);
		float gravel = smoothstep(0.55, 0.7, fbm(p * 0.07 + 11.0));
		c = mix(conc, vec3(0.5, 0.45, 0.39) * (0.8 + 0.4 * vnoise(p * 6.0)), gravel * 0.8);
		float oil = smoothstep(0.75, 0.9, vnoise(p * 0.4 - 3.0));
		c = mix(c, vec3(0.18, 0.17, 0.16), oil * 0.5) * (0.9 + 0.14 * fine);
		h = fine * 0.4 + gravel * 0.3;
		rough = 0.85;
	} else if (b == 3 || b == 11 || b == 16 || b == 17) { // chão de mata e de plantio: folhiço
		vec3 la = b == 16 ? vec3(0.34, 0.27, 0.18) : vec3(0.17, 0.11, 0.055);
		vec3 lb = b == 16 ? vec3(0.52, 0.40, 0.26) : vec3(0.40, 0.23, 0.09);
		vec4 g = g_litter(p, fw, la, lb, rough);
		c = g.rgb;
		h = g.a;
	} else if (b == 4 || b == 14) { // cerrado e campo de altitude: capim ralo sobre terra vermelha
		float rd;
		vec4 soil = g_dirt(p, fw, vec3(0.46, 0.21, 0.11), vec3(0.38, 0.17, 0.09), rd);
		vec4 gr = g_grass(p, fw, b == 4 ? vec3(0.55, 0.52, 0.28) : vec3(0.45, 0.52, 0.26), b == 4 ? vec3(0.70, 0.62, 0.35) : vec3(0.58, 0.60, 0.33), b == 4 ? 0.45 : 0.2, 1.4, rough);
		float g = smoothstep(0.15, 0.5, mid + fine * 0.3) * (b == 4 ? 0.85 : 0.95);
		g *= smoothstep(0.0, 0.2, gr.a);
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
		c = mix(crop, soil, stripe * 0.75) * (0.88 + 0.22 * fine);
		h = stripe;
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
		float wrack = smoothstep(0.16, 0.0, abs(y - tide)) * smoothstep(0.35, 0.75, vnoise(p * 0.9 + 3.1));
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
			c = mix(sand, mix(vec3(0.40, 0.50, 0.24), vec3(0.55, 0.56, 0.30), vnoise(p * 1.3)), scrub * 0.85);
		}
		h = mix(g_sand_h(p, fw), rip * 0.55, wet);
	} else if (b == 7) { // rocha
		vec4 g = g_rock(p, wpos.y, fw, vec3(0.58, 0.55, 0.50), vec3(0.40, 0.38, 0.35), rough);
		c = g.rgb;
		h = g.a;
	} else if (b == 8) { // mangue: lama escura e brilhante
		c = mix(vec3(0.23, 0.20, 0.15), vec3(0.32, 0.30, 0.22), mid) * (0.85 + 0.2 * fine);
		rough = 0.35;
		h = fine * 0.3;
	} else if (b == 15) { // terra batida
		vec4 g = g_dirt(p, fw, vec3(0.60, 0.40, 0.26), vec3(0.50, 0.33, 0.22), rough);
		c = g.rgb;
		h = g.a;
	} else { // leito de rio e lago
		c = mix(vec3(0.36, 0.31, 0.24), vec3(0.47, 0.42, 0.33), mid) * (0.85 + 0.2 * fine);
		rough = 0.6;
		h = fine * 0.4;
	}
	return vec4(c, h);
}

ivec2 texel(vec2 p) {
	vec2 f = (p - world_rect.xy) / world_rect.z;
	return clamp(ivec2(floor(f)), ivec2(0), ivec2(world_size) - 1);
}

int biome_at(ivec2 t) {
	vec4 px = texelFetch(relevo_tex, t, 0);
	int b = int(round(px.b * 255.0)) & 31;
	if (b == 9) {
		int dist = int(round(px.a * 255.0));
		int k = int(round(texelFetch(district_kind_tex, ivec2(dist, 0), 0).r * 255.0));
		if (dist > 0 && k > 0) {
			return 100 + k;
		}
	}
	return b;
}
float via_at(ivec2 t) {
	int v = int(round(texelFetch(relevo_tex, t, 0).b * 255.0));
	return float((v & 32) != 0 ? 1 : 0);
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
	float fw = max(length(fwidth(p0)), 1e-5);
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
	int b00 = biome_at(i00);
	int b10 = biome_at(i00 + ivec2(1, 0));
	int b01 = biome_at(i00 + ivec2(0, 1));
	int b11 = biome_at(i00 + ivec2(1, 1));
	// encosta íngreme vira rocha e terra
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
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
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float under = smoothstep(sea_level - 0.05, sea_level - 0.6, wpos.y);
	float glen = bm == 13 ? 0.75 : (bm == 102 ? 0.7 : ((bm == 2 || bm == 4 || bm == 14) ? 1.3 : 1.0));
	if (kind != G_GRASS) glen = 1.0;
	vec2 p = g_pom(kind, p0, V, fw, wpos.y, glen, g_pom_amount(fw) * (1.0 - under));
	float r00; float r10; float r01; float r11;
	vec4 c00 = biome_col(b00, p, big, mid, fine, fw, r00);
	vec4 c10 = b10 == b00 ? c00 : biome_col(b10, p, big, mid, fine, fw, r10);
	vec4 c01 = b01 == b00 ? c00 : biome_col(b01, p, big, mid, fine, fw, r01);
	vec4 c11 = b11 == b00 ? c00 : biome_col(b11, p, big, mid, fine, fw, r11);
	if (b10 == b00) r10 = r00;
	if (b01 == b00) r01 = r00;
	if (b11 == b00) r11 = r00;
	vec4 c = mix(mix(c00, c10, t.x), mix(c01, c11, t.x), t.y);
	float rough = mix(mix(r00, r10, t.x), mix(r01, r11, t.x), t.y);
	vec3 col = c.rgb;
	float h = c.a;
	// acostamento: terra batida e cascalho perto das rodovias
	float via = mix(mix(via_at(i00), via_at(i00 + ivec2(1, 0)), t.x), mix(via_at(i00 + ivec2(0, 1)), via_at(i00 + ivec2(1, 1)), t.x), t.y);
	col = mix(col, vec3(0.55, 0.48, 0.38) * (0.85 + 0.25 * fine), via * 0.35 * smoothstep(0.3, 0.7, mid));
	if (rk > 0.001) {
		float rr;
		vec4 rock = g_rock(p, wpos.y, fw, vec3(0.55, 0.52, 0.47), vec3(0.38, 0.36, 0.33), rr);
		col = mix(col, rock.rgb, rk);
		h = mix(h, rock.a, rk);
		rough = mix(rough, rr, rk);
	}
	// embaixo d'água: cáusticas e tom esverdeado
	if (under > 0.0) {
		vec2 q = p * 0.55 + vec2(TIME * 0.3, TIME * 0.21);
		float ca = pow(1.0 - abs(vnoise(q) - vnoise(q * 1.7 + 3.1)), 8.0);
		col = mix(col, col * vec3(0.75, 0.92, 0.95) + ca * 0.35, under * clamp(1.0 + (wpos.y - sea_level) * 0.15, 0.0, 1.0));
	}
	rough = mix(rough, 0.3, cv_wet * 0.6);
	col *= 1.0 - cv_wet * 0.25;

	if (kind != 0) {
		vec3 nw = g_normal(kind, p, g_height(kind, p, fw, wpos.y, glen), fw, wpos.y, glen, normalize(wnrm), bump_strength * (0.5 + 0.5 * wm));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhx = dFdx(h);
		float dhy = dFdy(h);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		vec3 nb = abs(det) * NORMAL - grad * 0.08 * bump_strength;
		float l2 = dot(nb, nb);
		if (l2 > 1e-24) {
			vec3 bn = nb * inversesqrt(l2);
			if (dot(bn, NORMAL) > 0.2) {
				NORMAL = bn;
			}
		}
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	AO = kind != 0 ? g_ao(kind, h) : 0.85 + 0.15 * h;
	AO_LIGHT_AFFECT = 0.5;
	if (kind == G_GRASS) {
		BACKLIGHT = col * 0.3 * h;
	}
}
