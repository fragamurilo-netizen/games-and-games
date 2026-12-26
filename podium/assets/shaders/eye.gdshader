shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec2 iris_shape = vec2(0.0); // diâmetro e contraste do contorno
uniform float iris_seed = 0.0;
global uniform float stadium_rain;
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
varying vec3 eye_forward;
varying vec3 eye_side;
uniform float jaw = 0.49;            // giro da mandíbula com a boca toda aberta

void vertex() {
	repouso = CUSTOM2.xyz * 0.02;
	eye_forward = vec3(0.0, 0.0, 1.0);
	eye_side = vec3(1.0, 0.0, 0.0);
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
	if (UV2.x > 9.0) {
		// Ao apertar a boca o lábio recua. Compensa a compressão na
		// arcada junto à superfície, sem iluminar o esmalte pela pele.
		mat3 g = rosto_giro(NORMAL, TANGENT, CUSTOM2.xyz);
		float press = expr_d.x * (1.0 - expr_c.w);
		VERTEX -= g[2] * (0.0025 * press * expr_k.y);
		if (UV2.y > 0.5 && UV2.y < 1.5) {
			// dentes de baixo: giram com a mandíbula
			float a = jaw * expr_c.w;
			vec3 p = vec3(0.0, UV);
			vec3 q = vec3(0.0, cos(a) * p.y - sin(a) * p.z, sin(a) * p.y + cos(a) * p.z);
			VERTEX += g * (q - p);
			vec3 n = CUSTOM2.xyz;
			NORMAL = g * vec3(n.x, cos(a) * n.y - sin(a) * n.z, sin(a) * n.y + cos(a) * n.z);
		}
	} else {
		// com a pálpebra fechada, a saliência da córnea não atravessa a pele
		float w = clamp(dot(UV, expr_a.xy), 0.0, 1.0);
		mat3 frame = rosto_giro(NORMAL, TANGENT, CUSTOM2.xyz);
		vec3 f = frame[2];
		eye_side = MODELVIEW_NORMAL_MATRIX * frame[0];
		eye_forward = MODELVIEW_NORMAL_MATRIX * f;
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
		luz *= mix(0.32, 1.0, smoothstep(0.0, 0.22, expr_c.w + 0.42 * max(expr_c.x, expr_c.y)));
		ALBEDO = c * luz;
		SPECULAR = 0.45 * luz;
		AO = luz * 0.55;
		AO_LIGHT_AFFECT = 0.6;
	} else {
		float r = length(UV2);
		float ang = atan(UV2.y, UV2.x);
		// esclera: branco quebrado, rosada para os cantos, com veias finas
		vec3 c = mix(vec3(0.47, 0.451, 0.43), vec3(0.42, 0.31, 0.29), smoothstep(0.7, 1.6, r));
		float veins = smoothstep(0.55, 0.8, en(vec2(ang * 5.0, r * 1.6) + 7.0)) * smoothstep(0.5, 0.75, en(UV2 * 9.0 + 3.0));
		c = mix(c, vec3(0.72, 0.30, 0.27), veins * 0.30 * smoothstep(0.6, 1.2, r));
		// a íris ocupa um pouco mais do olho aberto: menos branco em volta, olhar menos arregalado
		// A íris fica atrás da superfície da córnea. O deslocamento depende
		// da incidência do olhar e some junto ao limbo.
		vec3 axis = normalize(eye_forward);
		vec3 side = normalize(eye_side);
		vec2 sight = vec2(dot(VIEW, side), dot(VIEW, cross(axis, side)));
		vec2 iris = UV2 - sight * (0.105 * (1.0 - smoothstep(0.22, 0.59, r)));
		r = length(iris) * (0.89 - 0.075 * iris_shape.x);
		ang = atan(iris.y, iris.x);
		// íris: fibras radiais, anel claro junto da pupila e anel escuro na borda
		// Padrão estável por pessoa, com pequenas diferenças entre os olhos.
		float phase = iris_seed + UV.x * 3.17;
		float fib = en(vec2(ang * 9.0 + phase, r * 2.0)) * 0.55 + en(vec2(ang * 26.0, r * 6.0 + phase)) * 0.45;
		vec3 pigment = mix(iris_col, vec3(dot(iris_col, vec3(0.25, 0.63, 0.12))), 0.20);
		vec3 ic = pigment * mix(1.55, 0.74, smoothstep(0.16, 0.5, r));
		ic *= 0.70 + 0.65 * fib;
		ic = mix(ic, pigment * 1.62 + vec3(0.07, 0.05, 0.01), (1.0 - smoothstep(0.19, 0.30, r)) * 0.5);
		// Linha irregular junto à pupila, com fibras mais claras entre
		// as criptas. Desaparece progressivamente nos planos abertos.
		float detail = 1.0 - smoothstep(0.025, 0.089, fwidth(r));
		float ring = 0.31 + 0.053 * (fib - 0.5);
		float crypt = 1.0 - smoothstep(0.003, 0.036, abs(r - ring));
		ic *= 1.0 + detail * crypt * (fib * 1.26 - 0.37);
		ic *= 1.0 - (0.66 + 0.22 * iris_shape.y) * smoothstep(0.395 + 0.033 * fib, 0.52, r);
		// A luz que atravessa a córnea se concentra na parte inferior da íris.
		float crescent = smoothstep(0.01, 0.38, -UV2.y) * (1.0 - smoothstep(0.37, 0.53, r));
		ic += (ic * 0.38 + vec3(0.018, 0.012, 0.006)) * crescent;
		float rim = clamp(fwidth(r) * 0.40, 0.026, 0.14);
		c = mix(c, ic, 1.0 - smoothstep(0.52 - rim, 0.52 + rim, r));
		// Pupila e limbo continuam contínuos mesmo em planos médios.
		float aa = clamp(fwidth(r) * 0.47, 0.015, 0.12);
		// A pupila contrai quando a pálpebra se aperta. A mudança
		// acompanha a duração da expressão guardada na reprodução.
		float pupil = 0.208 + 0.020 * sin(iris_seed) + 0.026 * expr_a.z - 0.021 * expr_a.w;
		c = mix(c, vec3(0.004, 0.004, 0.006), 1.0 - smoothstep(pupil - aa, pupil + aa, r));
		c *= 0.96 - 0.10 * smoothstep(0.47, 0.93, r);
		// sombra da pálpebra de cima
		float blink = clamp(dot(UV, expr_a.xy), 0.0, 1.0);
		float shift_lid = 0.33 * blink + 0.084 * expr_a.w - 0.085 * expr_a.z;
		float lid = smoothstep(-0.15, 0.44, UV2.y + shift_lid);
		c *= 1.0 - 0.69 * lid;
		c *= 1.0 - 0.45 * smoothstep(0.55, 1.25, abs(UV2.x));
		c *= 1.0 - 0.22 * (1.0 - smoothstep(-0.9, -0.3, UV2.y));
		ALBEDO = c;
		ROUGHNESS = 0.18 + 0.15 * smoothstep(0.45, 0.80, r);
		SPECULAR = 0.37 * (1.0 - 0.64 * lid);
		AO = 1.0 - 0.55 * lid;
		AO_LIGHT_AFFECT = 0.62;
		// brilho da córnea: o reflexo do céu que dá vida ao olhar
		// O reflexo se desloca sobre a córnea com a câmera.
		vec2 shift = clamp(NORMAL.xy, vec2(-0.55), vec2(0.55)) * 0.14 - sight * 0.21;
		vec2 glint = UV2 + shift - vec2(-0.16, 0.155);
		float hl = 1.0 - smoothstep(0.048 - aa, 0.090 + aa, length(glint * vec2(0.86, 1.22)));
		hl += 0.45 * (1.0 - smoothstep(0.02, 0.05, length(UV2 - vec2(0.19, -0.15))));
		// Uma fonte ampla e uma estreita na superfície curva da córnea.
		// O menisco lacrimal acompanha a borda da pálpebra inferior.
		vec2 soft = (UV2 + shift - vec2(-0.05, 0.12)) * vec2(1.22, 3.6);
		float panel = (1.0 - smoothstep(0.20, 0.43, length(soft))) * (1.0 - lid);
		float rim_y = UV2.y + 0.395 - 0.28 * UV2.x * UV2.x - 0.11 * expr_a.w;
		float tear = (1.0 - smoothstep(0.003, 0.032 + aa, abs(rim_y))) * smoothstep(0.10, 0.24, -UV2.y);
		float reflectance = 1.14 * hl + 0.15 * panel + tear * (0.072 + 0.09 * stadium_rain);
		EMISSION = vec3(0.85, 0.91, 1.0) * reflectance * (1.0 - blink) *
				(1.0 - smoothstep(0.055, 0.12, aa)) * (1.0 - smoothstep(0.50, 0.84, r));
	}
}
