shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec3 iris_col : source_color = vec3(0.25, 0.14, 0.08);
#include "athlete_light.gdshaderinc"
#include "rosto.gdshaderinc"

float eh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float en(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(eh(i), eh(i + vec2(1, 0)), f.x), mix(eh(i + vec2(0, 1)), eh(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 repouso;
uniform float jaw = 0.49;            // giro da mandíbula com a boca toda aberta

void vertex() {
	repouso = CUSTOM2.xyz * 0.02;
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
	if (UV2.x > 9.0) {
		if (UV2.y > 0.5 && UV2.y < 1.5) {
			// dentes de baixo: giram com a mandíbula
			float a = jaw * expr_c.w;
			vec3 p = vec3(0.0, UV);
			vec3 q = vec3(0.0, cos(a) * p.y - sin(a) * p.z, sin(a) * p.y + cos(a) * p.z);
			mat3 g = rosto_giro(NORMAL, TANGENT, CUSTOM2.xyz);
			VERTEX += g * (q - p);
			vec3 n = CUSTOM2.xyz;
			NORMAL = g * vec3(n.x, cos(a) * n.y - sin(a) * n.z, sin(a) * n.y + cos(a) * n.z);
		}
	} else {
		// com a pálpebra fechada, a saliência da córnea não atravessa a pele
		float w = clamp(dot(UV, expr_a.xy), 0.0, 1.0);
		vec3 f = rosto_giro(NORMAL, TANGENT, CUSTOM2.xyz) * vec3(0.0, 0.0, 1.0);
		VERTEX -= f * 0.0034 * w * expr_k.y;
	}
}

void fragment() {
	if (UV2.x > 9.0) {
		float fundura = fract(UV2.x);
		bool lingua = UV2.y > 1.5;
		bool gengiva = !lingua && COLOR.g > 0.5;
		vec3 c;
		if (lingua) {
			c = vec3(0.40, 0.135, 0.125) * (0.85 + 0.3 * en(repouso.xz * 900.0));
			ROUGHNESS = 0.42;
		} else if (gengiva) {
			c = vec3(0.46, 0.17, 0.155);
			ROUGHNESS = 0.30;
		} else {
			// esmalte: marfim, mais quente perto da gengiva e quase transparente na ponta
			c = mix(vec3(0.70, 0.67, 0.59), vec3(0.62, 0.53, 0.40), smoothstep(0.35, 0.85, COLOR.r));
			c = mix(c, vec3(0.62, 0.64, 0.64), 1.0 - smoothstep(0.0, 0.16, COLOR.r));
			c *= 0.94 + 0.10 * COLOR.b;
			ROUGHNESS = 0.24;
		}
		// a boca é uma caverna: a luz some depressa para dentro
		float luz = mix(1.0, 0.10, smoothstep(0.06, 0.62, fundura)) * mix(0.55, 1.0, smoothstep(0.0, 0.5, expr_c.w + 0.5 * max(expr_c.x, expr_c.y)));
		ALBEDO = c * luz;
		SPECULAR = 0.45 * luz;
		AO = luz * 0.55;
		AO_LIGHT_AFFECT = 0.6;
	} else {
		float r = length(UV2);
		float ang = atan(UV2.y, UV2.x);
		// esclera: branco quebrado, rosada para os cantos, com veias finas
		vec3 c = mix(vec3(0.56, 0.545, 0.52), vec3(0.50, 0.36, 0.33), smoothstep(0.7, 1.6, r));
		float veins = smoothstep(0.55, 0.8, en(vec2(ang * 5.0, r * 1.6) + 7.0)) * smoothstep(0.5, 0.75, en(UV2 * 9.0 + 3.0));
		c = mix(c, vec3(0.72, 0.30, 0.27), veins * 0.30 * smoothstep(0.6, 1.2, r));
		// a íris ocupa um pouco mais do olho aberto: menos branco em volta, olhar menos arregalado
		r *= 0.88;
		// íris: fibras radiais, anel claro junto da pupila e anel escuro na borda
		float fib = en(vec2(ang * 9.0, r * 2.0)) * 0.55 + en(vec2(ang * 26.0, r * 6.0)) * 0.45;
		vec3 ic = iris_col * mix(1.75, 0.85, smoothstep(0.16, 0.5, r));
		ic *= 0.70 + 0.65 * fib;
		ic = mix(ic, iris_col * 2.1 + vec3(0.07, 0.05, 0.01), (1.0 - smoothstep(0.19, 0.30, r)) * 0.5);
		ic *= 1.0 - 0.78 * smoothstep(0.39, 0.52, r);
		c = mix(c, ic, 1.0 - smoothstep(0.49, 0.56, r));
		// Pupila e limbo continuam contínuos mesmo em planos médios.
		float aa = clamp(fwidth(r) * 0.47, 0.015, 0.12);
		c = mix(c, vec3(0.004, 0.004, 0.006), 1.0 - smoothstep(0.212 - aa, 0.212 + aa, r));
		c *= 0.96 - 0.10 * smoothstep(0.47, 0.93, r);
		// sombra da pálpebra de cima
		c *= 1.0 - 0.72 * smoothstep(-0.05, 0.62, UV2.y);
		c *= 1.0 - 0.45 * smoothstep(0.55, 1.25, abs(UV2.x));
		c *= 1.0 - 0.22 * smoothstep(-0.3, -0.9, UV2.y);
		ALBEDO = c;
		ROUGHNESS = 0.14;
		SPECULAR = 0.54;
		// brilho da córnea: o reflexo do céu que dá vida ao olhar
		// O reflexo se desloca sobre a córnea com a câmera.
		vec2 shift = clamp(NORMAL.xy, vec2(-0.55), vec2(0.55)) * 0.14;
		vec2 glint = UV2 + shift - vec2(-0.16, 0.155);
		float hl = 1.0 - smoothstep(0.048 - aa, 0.090 + aa, length(glint * vec2(0.86, 1.22)));
		hl += 0.45 * (1.0 - smoothstep(0.02, 0.05, length(UV2 - vec2(0.19, -0.15))));
		EMISSION = vec3(0.95, 0.97, 1.0) * hl * 1.55 * (1.0 - smoothstep(0.055, 0.12, aa)) * (1.0 - smoothstep(0.5, 0.8, r));
	}
}
