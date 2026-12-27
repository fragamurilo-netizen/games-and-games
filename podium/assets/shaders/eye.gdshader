shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec2 iris_shape = vec2(0.0); // diâmetro e contraste do contorno
uniform float iris_seed = 0.0;
instance uniform vec4 eye_axis : instance_index(7) = vec4(0.0);
global uniform float stadium_rain;
uniform vec3 iris_col : source_color = vec3(0.25, 0.14, 0.08);
#include "athlete_light.gdshaderinc"
#include "salao.gdshaderinc"
#include "rosto.gdshaderinc"

float eh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float en(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(eh(i), eh(i + vec2(1, 0)), f.x), mix(eh(i + vec2(0, 1)), eh(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 eye_forward;
varying vec3 eye_side;
uniform float jaw = 0.49;            // giro da mandíbula com a boca toda aberta

void vertex() {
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
		// UV2 reserva uma unidade de profundidade até o fundo. O último
		// milímetro nunca volta à mesma luz dos incisivos.
		float fundura = clamp(UV2.x - 10.0, 0.0, 1.0);
		bool lingua = UV2.y > 1.5;
		bool gengiva = !lingua && COLOR.g > 0.5;
		vec3 c;
		float expose = clamp(expr_c.w + 0.39 * max(expr_c.x, expr_c.y), 0.0, 1.0);
		float enamel = 1.0;
		if (lingua) {
			float groove = exp(-pow(abs(UV.x) / 0.0015, 2.0));
			float papilla = en(UV * vec2(1650.0,1150.0));
			c = vec3(0.42, 0.105, 0.096) * (0.77 + 0.48 * papilla) * (1.0 - groove * 0.17);
			ROUGHNESS = 0.31 + 0.19 * papilla;
		} else if (gengiva) {
			float tip = smoothstep(0.14,0.86,abs(2.0 * COLOR.r - 1.0));
			c = mix(vec3(0.38,0.093,0.080),vec3(0.54,0.194,0.154),tip);
			ROUGHNESS = 0.39;
		} else {
			// COLOR.a mede a posição através de um único dente. A dentina
			// é quente na raiz, a borda de esmalte transmite luz fria.
			float side = 2.0 * COLOR.a - 1.0;
			float contact = smoothstep(0.68,0.99,abs(side));
			float height = COLOR.r;
			float edge = 1.0 - smoothstep(0.01,0.18,height);
			float variation = 0.55 * COLOR.b + 0.45 * fract(iris_seed * 0.73);
			c = mix(vec3(0.58,0.515,0.445),vec3(0.435,0.32,0.215),smoothstep(0.30,0.86,height));
			c = mix(c, vec3(0.47,0.47,0.455), edge * 0.66);
			c *= (0.91 + 0.15 * variation) * (1.0 - 0.34 * contact);
			float lobe = cos(side * 9.5 + height * 1.2);
			c *= 1.0 + 0.037 * lobe * (1.0 - contact);
			ROUGHNESS = 0.34 + 0.064 * contact + 0.019 * lobe;
			enamel = (1.0 - 0.7 * contact) * (1.0 - 0.42 * smoothstep(0.28,0.73,height));
		}
		// A borda dos lábios projeta sombra no esmalte. Os dentes de
		// baixo recebem menos luz e aparecem atrás dos incisivos de cima.
		float deep = smoothstep(0.06, 0.59, fundura);
		// A abertura da boca deixa passar mais luz no sorriso.
		// Ao respirar com os lábios entreabertos só a borda a recebe.
		float smiling = min(expr_c.x, expr_c.y);
		float light_in = (1.0 - 0.95 * deep) * mix(0.21, 0.80, smoothstep(0.06, 0.68, expose));
		light_in *= mix(0.16, 1.0, smoothstep(0.0, 0.22, expose));
		// O lábio encobre a raiz. A borda da coroa recebe rebote
		// do lábio de baixo na abertura discreta de um sorriso.
		float opening = smoothstep(0.06, 0.30, expose);
		float tooth_tip = 1.0 - smoothstep(0.06, 0.68, COLOR.r);
		if (!lingua && !gengiva && UV2.y < 0.5) {
			light_in += (0.16 + 0.25 * smiling) * opening * tooth_tip * (1.0 - deep);
			c += vec3(0.015, 0.009, 0.005) * tooth_tip * opening;
		}
		if (UV2.y > 0.5 && !lingua) {
			light_in *= 0.75;
		}
		ALBEDO = c * light_in;
		SPECULAR = 0.34 * light_in * enamel;
		AO = light_in * enamel;
		AO_LIGHT_AFFECT = 0.68;
	} else {
		float r = length(UV2);
		float ang = atan(UV2.y, UV2.x);
		// esclera: branco quebrado, rosada para os cantos, com veias finas
		vec3 c = mix(vec3(0.342, 0.332, 0.324), vec3(0.267, 0.194, 0.173), smoothstep(0.7, 1.6, r));
		float vessel = ang * 6.6 + en(UV2 * 7.4 + iris_seed) * 0.52;
		float veins = 1.0 - smoothstep(0.006, 0.075, abs(fract(vessel) - 0.5));
		veins *= 1.0 - smoothstep(0.03, 0.19, fwidth(UV2.x));
		c = mix(c, vec3(0.56, 0.19, 0.13), veins * 0.36 * smoothstep(0.51, 1.12, r));
		// O canto interno e a película lacrimal estão na órbita,
		// enquanto a íris e os vasos giram com o globo.
		vec2 spin = mix(eye_axis.zw, eye_axis.xy, UV.x);
		vec2 orbit = UV2 + spin * sqrt(max(0.0, 1.0 - dot(UV2, UV2)));
		float corner = smoothstep(0.46, 1.06, -orbit.x * (UV.x - UV.y));
		c *= mix(vec3(0.89, 0.92, 0.95),vec3(0.89,0.53,0.48),corner);
		// a íris ocupa um pouco mais do olho aberto: menos branco em volta, olhar menos arregalado
		// A íris fica atrás da superfície da córnea. O deslocamento depende
		// da incidência do olhar e some junto ao limbo.
		vec3 axis = normalize(eye_forward);
		vec3 side = normalize(eye_side);
		vec2 sight = vec2(dot(VIEW, side), dot(VIEW, cross(axis, side)));
		// A imagem virtual da íris fica pouco abaixo da córnea.
		// Raios oblíquos a deslocam para o observador. Evite
		// deslocar a pupila sem deslocar a borda correspondente.
		vec2 pupil_axis = UV2 - vec2(0.0, expr_k.w);
		vec2 iris = pupil_axis - sight * (0.119 * (1.0 - smoothstep(0.52, 0.89, length(pupil_axis))));
		r = length(iris) * (0.942 - 0.067 * iris_shape.x);
		ang = atan(iris.y, iris.x);
		// íris: fibras radiais, anel claro junto da pupila e anel escuro na borda
		// Padrão estável por pessoa, com pequenas diferenças entre os olhos.
		float phase = iris_seed + UV.x * 3.17;
		// O passo angular é maior junto à pupila. Filtrar pela projeção
		// da íris inteira evita cintilação e a emenda em -PI.
		vec2 span = fwidth(iris);
		float angular_step = length(span) / max(r, 0.12);
		float coarse = mix(0.5, en(vec2(ang * 9.0 + phase, r * 2.0)), 1.0 - smoothstep(0.035, 0.15, angular_step));
		float fine = mix(0.5, en(vec2(ang * 26.0, r * 6.0 + phase)), 1.0 - smoothstep(0.011, 0.064, angular_step));
		float fib = 0.55 * coarse + 0.45 * fine;
		// olho claro não tem pigmento azul: é luz espalhada, cinzenta e mais escura do que se imagina, com um halo cor de palha
		float azul = smoothstep(0.02, 0.14, iris_col.b - iris_col.r);
		vec3 pigment = mix(iris_col, vec3(dot(iris_col, vec3(0.25, 0.63, 0.12))), mix(0.20, 0.52, azul)) * mix(1.0, 0.74, azul);
		vec3 ic = pigment * mix(1.05, 0.52, smoothstep(0.16, 0.5, r));
		float spoke = sin(ang * 93.0 + phase + 2.8 * fib + 1.34 * sin(ang * 16.0 + 6.3 * r));
		float crisp = 1.0 - smoothstep(0.014, 0.040, angular_step);
		ic *= 0.61 + 0.82 * fib + 0.13 * crisp * spoke;
		ic = mix(ic, vec3(0.105, 0.082, 0.047), 0.34 * azul * (1.0 - smoothstep(0.24, 0.37, r + 0.05 * fib)));
		ic += vec3(0.011,0.009,0.005) * ((1.0 - r) * 0.6 + 0.58 * fib);
		ic = mix(ic, pigment * 1.62 + vec3(0.07, 0.05, 0.01), (1.0 - smoothstep(0.19, 0.30, r)) * 0.5);
		// Linha irregular junto à pupila, com fibras mais claras entre
		// as criptas. Desaparece progressivamente nos planos abertos.
		float detail = 1.0 - smoothstep(0.025, 0.089, fwidth(r));
		float ring = 0.31 + 0.053 * (fib - 0.5);
		float crypt = 1.0 - smoothstep(0.003, 0.036, abs(r - ring));
		ic *= 1.0 + detail * crypt * (fib * 1.26 - 0.37);
		ic *= 1.0 - (0.66 + 0.22 * iris_shape.y) * smoothstep(0.395 + 0.033 * fib, 0.52, r);
		// A luz que atravessa a córnea se concentra na parte inferior da íris.
		float crescent = smoothstep(0.01, 0.38, -pupil_axis.y) * (1.0 - smoothstep(0.37, 0.53, r));
		ic += (ic * 0.57 + vec3(0.024, 0.016, 0.009)) * crescent;
		float rim = clamp(fwidth(r) * 0.40, 0.026, 0.14);
		c = mix(c, ic, 1.0 - smoothstep(0.52 - rim, 0.52 + rim, r));
		// Pupila e limbo continuam contínuos mesmo em planos médios.
		float aa = clamp(fwidth(r) * 0.47, 0.015, 0.12);
		// A pupila contrai quando a pálpebra se aperta. A mudança
		// acompanha a duração da expressão guardada na reprodução.
		// Abertura em função do ambiente e do afastamento da quadra.
		// As mesmas coordenadas do salão iluminado controlam o reflexo.
		float indoor = step(0.001, quadra_luz.z);
		float hall = salao((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float pupil = 0.188 + 0.018 * sin(iris_seed) + 0.021 * expr_a.z - 0.018 * expr_a.w;
		pupil += 0.034 * indoor + 0.042 * (1.0 - hall) + 0.013 * stadium_rain;
		pupil += 0.016 * expr_b.x - 0.012 * expr_b.z;
		c = mix(c, vec3(0.004, 0.004, 0.006), 1.0 - smoothstep(pupil - aa, pupil + aa, r));
		c *= 0.96 - 0.10 * smoothstep(0.47, 0.93, r);
		// sombra da pálpebra de cima
		float blink = clamp(dot(UV, expr_a.xy), 0.0, 1.0);
		float shift_lid = 0.33 * blink + 0.076 * expr_a.w - 0.085 * expr_a.z + 0.38 * expr_k.z;
		float lid_height = orbit.y + shift_lid + 0.18 * orbit.x * orbit.x;
		float lid = smoothstep(-0.15, 0.44, lid_height);
		float contact = smoothstep(0.16 - aa, 0.33 + aa, lid_height);
		c *= (1.0 - 0.43 * lid) * (1.0 - 0.24 * contact);
		c *= 1.0 - 0.44 * smoothstep(0.52, 1.19, abs(orbit.x));
		c *= 1.0 - 0.29 * (1.0 - smoothstep(-0.67, -0.25, orbit.y));
		ALBEDO = c;
		// A frente da córnea é mais convexa que a esclera. A normal
		// muda sem projetar o globo para fora das pálpebras.
		float cornea = 1.0 - smoothstep(0.36, 0.58, r);
		NORMAL = normalize(NORMAL + (NORMAL - axis) * (0.31 * cornea));
		ROUGHNESS = 0.115 + 0.19 * smoothstep(0.45, 0.80, r);
		SPECULAR = 0.37 * (1.0 - 0.64 * lid);
		AO = 1.0 - 0.44 * lid;
		AO_LIGHT_AFFECT = 0.62;
		// brilho da córnea: o reflexo do céu que dá vida ao olhar
		// O reflexo se desloca sobre a córnea com a câmera.
		vec2 shift = clamp(NORMAL.xy, vec2(-0.55), vec2(0.55)) * 0.14 - sight * 0.21;
		vec2 glint = pupil_axis + shift - vec2(-0.145, 0.092);
		// Integra o reflexo pela área do pixel. Quando o ponto de
		// luz ocupa menos de um pixel, alarga a mancha e reduz
		// sua intensidade, conservando o fluxo em planos médios.
		vec2 screen_step = fwidth(UV2);
		float width_sq = 0.12 * dot(screen_step, screen_step);
		vec2 streak = glint * mix(vec2(0.87, 1.15), vec2(0.57, 1.75), indoor);
		float spread = 0.0054 + width_sq;
		float hl = 0.0054 / spread * exp(-dot(streak, streak) / spread);
		vec2 source2 = glint - vec2(0.22, 0.029);
		float secondary = 0.0014 + width_sq;
		hl += 0.00065 / secondary * exp(-dot(source2, source2) / secondary);
		// Uma fonte ampla e uma estreita na superfície curva da córnea.
		// O menisco lacrimal acompanha a borda da pálpebra inferior.
		vec2 soft = (pupil_axis + shift - vec2(-0.05, 0.12)) * vec2(1.22, 3.6);
		float panel = (1.0 - smoothstep(0.20, 0.43, length(soft))) * (1.0 - lid);
		float rim_y = orbit.y + 0.343 - 0.27 * orbit.x * orbit.x - 0.10 * expr_a.w;
		float tear = (1.0 - smoothstep(0.003, 0.026 + aa, abs(rim_y))) * smoothstep(0.08, 0.19, -orbit.y);
		// A lágrima se acumula junto ao canto interno. A faixa é
		// mais estreita que o reflexo da arquibancada na córnea.
		float wet_edge = tear * (0.093 + 0.098 * stadium_rain + 0.062 * expr_b.x);
		// Reflexo amplo do hemisfério em cima e faixa d'água na
		// pálpebra de baixo. O piso fica escuro na metade inferior.
		vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float sky = smoothstep(-0.05, 0.33, reflected.y) * (1.0 - lid);
		float reflectance = (0.84 * hl * (1.0 - 0.64 * contact) + (0.038 + 0.022 * indoor) * panel
				+ 0.034 * sky * (1.0 - 0.82 * indoor)) * cornea * hall;
		reflectance += wet_edge * (0.61 + 0.28 * reflected.x + 0.32 * corner) * (1.0 - 0.43 * lid);
		EMISSION = vec3(0.85, 0.91, 1.0) * reflectance * (1.0 - blink) *
				(1.0 - smoothstep(0.084, 0.31, width_sq)) * (1.0 - smoothstep(0.53, 0.95, abs(orbit.x)));
	}
}
