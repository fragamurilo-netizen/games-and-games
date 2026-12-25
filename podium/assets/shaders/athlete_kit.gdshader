shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
#define CLOTH
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"
uniform sampler2D dobras : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D malha : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seed = 0.0;
uniform float tela = 0.0;           // painéis de tela nas axilas e nas costas
uniform float brilho = 0.0;         // cristais do collant
uniform float elastico = 0.0;       // cós largo de elástico na peça de baixo
uniform float belt_bot = 0.0;
uniform int sub = 0;                // estampa tom sobre tom da camisa (0 = lisa)
uniform float crest = 0.0;          // escudo no peito esquerdo       // cinto com passadores na calça (beisebol)
// Casca do uniforme: UV2.x = 0 peça de cima, 1 peça de baixo, 2 saia; UV2.y = folga (dobras aparecem mais)

void fragment() {
	bool bottom = UV2.x > 0.5;
	bool skirt = UV2.x > 1.5;
	float d = skirt ? min(bot_waist - c1.z, c1.z - skirt_hem) * torso_m : (bottom ? cover_bot() : cover_top());
	if (d < 0.0) {
		discard;
	}
	if (bottom && top_on > 0.5 && cover_top() > (skirt ? 0.004 : 0.012 + 0.05 * UV2.y) && top_hem < bot_waist - 0.02) {
		discard;
	}
	vec3 c;
	if (bottom) {
		c = kit_pattern(bot_pattern, bot_col, bot_col2, trim_col);
		if (bot_pattern == 20) { // friso lateral na perna: faixa reta na costura de fora, igual em qualquer quadril
			float fz = max(fwidth(c0.y), 0.0005) * 1.2;
			c = mix(bot_col, bot_col2, (1.0 - smoothstep(0.020 - fz, 0.020 + fz, abs(c0.y - 0.008))) * smoothstep(0.50, 0.60, abs(c0.x)));
		}
	} else {
		c = kit_pattern(top_pattern, top_col, top_col2, top_col3);
		// estampa tom sobre tom, como nas camisas sublimadas
		if (sub > 0) {
			vec2 sp = vec2(c0.x * 0.19 + (c0.z > 0.5 ? c1.x * arm_m : 0.0), c1.z * torso_m);
			float sv = 0.5;
			if (sub == 1) {
				sv = smoothstep(0.42, 0.58, abs(fract((sp.x * sign(c0.y + 0.0001) + sp.y) * 38.0) - 0.5) * 2.0);
			} else if (sub == 2) {
				vec2 hx = sp * 44.0;
				hx.x += 0.5 * floor(hx.y);
				sv = smoothstep(0.28, 0.40, length(fract(hx) - 0.5));
			} else if (sub == 3) {
				sv = smoothstep(0.30, 0.70, fract(sp.y * 12.0)) * smoothstep(0.25, 0.80, c1.z) + 0.5 * (1.0 - smoothstep(0.25, 0.80, c1.z));
			} else {
				sv = smoothstep(0.40, 0.60, fract(noise2(sp * 8.0 + seed * 9.0) * 6.0));
			}
			float fa = clamp(1.3 - fwidth(sp.y) * 420.0, 0.0, 1.0);
			c *= 1.0 + (sv - 0.5) * 0.14 * fa;
		}
		// Recorte lateral de tecido respirável, debruado na terceira cor do país.
		// Os grafismos ficam fora da área reservada ao número e ao escudo.
		if (crest > 0.5 && c0.z < 0.5) {
			float height = clamp(c1.z, 0.0, 1.0);
			float edge = 0.60 + 0.13 * sin(height * 4.9 + 0.7) + 0.045 * float(sub % 3);
			float side = abs(c0.x) - edge;
			float pixel = clamp(fwidth(side), 0.002, 0.12);
			float panel = smoothstep(-pixel, pixel, side) * (1.0 - smoothstep(0.75, 0.88, height));
			float piping = (1.0 - smoothstep(0.007, 0.014 + pixel, abs(side + 0.04))) * min(1.0, 0.019 / pixel);
			vec3 accent = mix(top_col, top_col2, 0.78);
			c = mix(c, accent * 0.77, panel * 0.84);
			c = mix(c, top_col3, 0.90 * piping * (1.0 - smoothstep(0.75, 0.88, height)));
		}
		c = kit_text(c, d);
		// escudo no peito esquerdo: contorno claro, duas cores do país e uma estrela
		if (crest > 0.5 && c0.y > 0.0 && c0.z < 0.5) {
			vec2 q = vec2(c0.x * 0.19 - 0.070, (c1.z - 0.835) * torso_m) / 0.026;
			float w = q.y > -0.1 ? 0.80 : 0.80 * sqrt(clamp((q.y + 1.0) / 0.9, 0.0, 1.0));
			float e = min(w - abs(q.x), 0.86 - q.y);
			float ea = max(fwidth(e), 0.01);
			float inside = smoothstep(0.0, ea, e);
			vec3 cc = q.y > 0.28 ? top_col3 : (q.x < 0.0 ? top_col2 : trim_col);
			if (distance(cc, c) < 0.25) {
				cc = mix(cc, vec3(1.0) - cc, 0.55);
			}
			float star = 1.0 - smoothstep(0.16, 0.16 + ea, length(q - vec2(0.0, 0.56)));
			cc = mix(cc, text_col, star);
			cc = mix(text_col, cc, smoothstep(0.10, 0.10 + ea, e));
			c = mix(c, cc, inside);
		}
	}
	c = mix(trim_col, c, smoothstep(trim_w - 0.001, trim_w + 0.001, d));
	// barra canelada: gola, punho e perna
	float inb = 1.0 - smoothstep(trim_w * 0.8, trim_w, d);
	float cane = 0.5 + 0.5 * sin((c0.x * 0.19 + c0.y + c1.y * 0.02) * 1500.0);
	float fc0 = clamp(1.3 - fwidth(c0.x) * 90.0, 0.0, 1.0);
	c *= 1.0 - 0.13 * inb * cane * fc0 * (1.0 - cloth_gloss);
	// cós: elástico franzido e cordão
	if (elastico > 0.0 && bottom && !skirt) {
		float wd = (bot_waist - c1.z) * torso_m;
		// cós largo de outra cor (boxe) quando elastico = 2
		float ew = elastico > 1.5 ? 0.072 : 0.030;
		float el = 1.0 - smoothstep(ew, ew + 0.002, wd);
		c = mix(c, elastico > 1.5 ? trim_col : bot_col * 0.82, el);
		c *= 1.0 - 0.22 * el * (0.5 + 0.5 * sin(c0.x * 0.19 * 900.0)) * fc0;
		float cord = step(0.0, c0.y) * (1.0 - smoothstep(0.0022, 0.0034, abs(abs(c0.x * 0.19) - 0.012 - 0.05 * max(wd - 0.02, 0.0)))) * step(0.018, wd) * step(wd, 0.085);
		c = mix(c, trim_col, cord);
	}
	if (belt_bot > 0.5 && bottom && !skirt) {
		float wd2 = (bot_waist - c1.z) * torso_m;
		float bb = step(0.008, wd2) * step(wd2, 0.040);
		float loop_ = step(abs(fract(c0.x * 2.2 + 0.5) - 0.5), 0.035) * step(0.002, wd2) * step(wd2, 0.046);
		float buckle = step(abs(c0.x), 0.085) * step(0.0, c0.y) * bb;
		c = mix(c, bot_col * 0.9, loop_);
		c = mix(c, belt_col, bb);
		c = mix(c, vec3(0.75, 0.72, 0.62), buckle * step(0.014, wd2) * step(wd2, 0.034));
	}
	float buraco = 0.0;
	if (tela > 0.0 && !bottom) {
		float zone = max(smoothstep(0.70, 0.84, abs(c0.x)) * step(c0.z, 0.5), smoothstep(0.02, 0.05, -c0.y - 0.03) * smoothstep(0.78, 0.84, c1.z) * step(c0.z, 0.5));
		vec2 h = vec2(c0.x * 0.19 + c0.y, c1.z * torso_m) * 260.0;
		h.x += step(1.0, mod(h.y, 2.0)) * 0.5;
		buraco = zone * (1.0 - smoothstep(0.22, 0.32, length(fract(h) - 0.5))) * clamp(1.4 - fwidth(h.x) * 2.0, 0.0, 1.0);
		c *= 1.0 - 0.45 * buraco * tela - 0.06 * zone * tela;
	}
	float cris = 0.0;
	if (brilho > 0.0 && !bottom) {
		vec3 g = vec3(c0.x * 0.19, c0.y, c0.z > 0.5 ? c1.x * arm_m + 0.4 : c1.z * torso_m) * 62.0;
		vec3 ic = floor(g);
		vec3 h3 = fract(ic * vec3(0.1031, 0.1130, 0.0973));
		h3 += dot(h3, h3.yzx + 33.33);
		vec2 id = fract((h3.xx + h3.yz) * h3.zy) * 91.7;
		float den = smoothstep(0.25, 0.95, c1.z) * 0.34 + 0.40 * smoothstep(0.05, 0.0, abs(c1.z - 0.62 + abs(c0.x) * 0.22));
		float on = step(hash2(id), den * brilho);
		vec3 o = vec3(hash2(id + 3.1), hash2(id + 7.7), hash2(id + 5.3)) * 0.3 + 0.35;
		cris = on * (1.0 - smoothstep(0.24, 0.36, length(fract(g) - o)));
		float tw = pow(hash2(id + floor(VIEW.xy * 26.0)), 5.0);
		c = mix(c, vec3(0.93, 0.95, 1.0), cris * 0.8);
		EMISSION = vec3(1.0, 0.98, 0.94) * cris * tw * 1.6;
	}
	// costuras: pesponto junto da barra, lateral, ombro e cava
	float px = max(fwidth(d), 0.0002);
	float st = 0.0;
	float along = (c0.x * 0.19 + c0.y) * 1350.0;
	float dash = 0.70 + 0.30 * sin(along) * (1.0 - smoothstep(1.0, 3.1, fwidth(along)));
	st = max(st, (1.0 - smoothstep(0.0006, 0.0006 + px, abs(d - trim_w - 0.004))) * dash);
	float seam = 1.0;
	if (!bottom && c0.z < 0.4) {
		seam = min(seam, abs(c0.y + 0.012) + step(abs(c0.x), 0.45) * 1.0);
	}
	if (top_sleeve > 0.0 && !bottom) {
		seam = min(seam, abs(c0.z - 0.46) * 0.10);
	}
	if (bottom && !skirt) {
		seam = min(seam, abs(c0.y + 0.012) + step(abs(c0.x), 0.55) * 1.0);
		seam = min(seam, abs(c0.x) * 0.19 + step(0.02, c1.y) * 1.0);
	}
	float sw = max(fwidth(seam), 0.0002);
	st = max(st, (1.0 - smoothstep(0.0009, 0.0009 + sw, seam)) * 0.9);
	float fade = clamp(1.38 - px * 205.0, 0.0, 1.0);
	// O viés faz uma sombra estreita e reflete na borda elevada.
	float welt = exp(-abs(d - trim_w) / max(0.002, px)) * fade;
	c *= 1.0 + 0.22 * welt - 0.43 * st * fade;
	if (belt > 0.5 && !bottom) {
		float b = abs(c1.z - 0.24);
		float knot = step(abs(c0.x), 0.16) * step(0.0, c0.y);
		c = mix(c, belt_col, step(b, 0.034 + 0.02 * knot) * step(c0.z, 0.5));
	}
	// dobras do tecido: largas na peça solta, só junto das articulações na peça justa
	float loose = UV2.y;
	vec2 m = vec2(c0.x * 0.19 + c0.y * 0.35, bottom && !skirt ? c1.y * limbs_m : (c0.z > 0.5 ? c1.x * arm_m + 0.4 : c1.z * torso_m));
	vec2 fu = m * mix(vec2(1.5, 1.1), vec2(1.15, 0.95), loose) + vec2(seed, seed * 0.7 + (bottom ? 0.37 : 0.0));
	float joint = bottom ? exp(-pow((c1.y - 0.03) * 8.0, 2.0)) : max(exp(-pow((c1.z - 0.26) * 5.0, 2.0)), c0.z > 0.5 ? exp(-pow((c1.x - 0.5) * 6.0, 2.0)) : 0.0);
	float amt = mix(0.13 + 0.45 * joint, 1.0, loose);
	vec2 fv = loose > 0.05 ? fu : fu.yx * vec2(2.0, 1.2);
	vec4 fo = texture(dobras, fv);
	vec2 wu = vec2(c0.x * 0.19 + c0.y * 0.2, bottom && !skirt ? c1.y * limbs_m : c1.z * torso_m + c1.x * arm_m) * 13.0;
	vec4 we = texture(malha, wu);
	c *= mix(1.0, 0.59 + 0.74 * fo.a, amt * 0.94);
	// fio a fio a cor nunca é igual: mescla fina e um desbotado leve onde o tecido estica
	float px_m = length(fwidth(m));
	float hea = mix(0.5, noise2(wu * 23.0), clamp(1.5 - px_m * 300.0, 0.0, 1.0)) * 0.6 + mix(0.5, noise2(wu * 61.0 + 3.0), clamp(1.5 - px_m * 800.0, 0.0, 1.0)) * 0.4;
	c *= 0.95 + 0.10 * hea;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.90);
	c *= mix(1.0, 0.85 + 0.24 * we.a, (1.0 - 0.6 * cloth_gloss) * clamp(1.6 - px_m * 1300.0, 0.0, 1.0));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.4;
	}
	NORMAL = relief(NORMAL, VERTEX, fv, fo.rgb, 1.32 * amt);
	// a trama só existe de perto: de longe ela viraria faixas que tremem
	float trama = clamp(1.6 - px_m * 1300.0, 0.0, 1.0);
	NORMAL = relief(NORMAL, VERTEX, wu, we.rgb, 0.46 * trama);
	ALBEDO = c;
	float fiber = (we.a - 0.5) * trama;
	ROUGHNESS = mix(clamp(mix(0.84, 0.42, cloth_gloss) - 0.22 * welt - 0.14 * fiber, 0.28, 0.95), 0.12, cris);
	SPECULAR = mix(0.26 + 0.12 * welt + 0.09 * cloth_gloss, 0.9, cris);
	RIM = 0.25 * (1.0 - cloth_gloss);
	RIM_TINT = 0.7;
	AO = mix(1.0, 0.5 + 0.7 * fo.a, amt);
	AO_LIGHT_AFFECT = 0.3;
}
