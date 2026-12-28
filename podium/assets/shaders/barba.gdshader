shader_type spatial;
// Tufos de quatro fios (scripts/athlete/strands.gd). A base e a ponta de cada lâmina
// têm dois vértices cada. A barba tem mais quatro no meio, para a curva dos fios.
// CUSTOM0 = (canto + sorteio, desvio da raiz em alturas do corpo, 0 couro ou 1 a 2
// barba, do lado do rosto até o queixo). COLOR.b = couro, COLOR.a = barba.
// UV na barba mede a posição em torno da boca. Na cabeça mede ângulo e altura.
render_mode blend_mix, depth_draw_opaque, cull_disabled, alpha_to_coverage;
uniform vec3 hair_col : source_color = vec3(0.05, 0.03, 0.02);
uniform vec3 beard_col : source_color = vec3(0.05, 0.03, 0.02);
uniform float dens = 0.9;
uniform vec2 fiber_tone = vec2(0.0);
uniform float crespo = 0.0;
uniform float cap = 0.0;
uniform float headband = 0.0;
uniform float wet = 0.0;
uniform float suor = 0.0;
global uniform float stadium_rain;
varying float saturation;
uniform float comp_barba = 0.0;    // metros
uniform float comp_couro = 0.0;
uniform float chevron = 0.0;
uniform float lados = 0.72;        // comprimento da barba nas bochechas, em partes do queixo
uniform vec3 groom = vec3(0.0);    // fase individual, inclinação do bigode, só a borda do penteado
uniform float altura = 1.75;
uniform float farto = 1.0;         // nos níveis baixos há menos tufos, e cada um é mais largo
#include "rosto.gdshaderinc"
varying vec4 fio;                  // de lado a lado, da raiz à ponta, sorteio, 1 barba
varying vec3 fino;                 // largura de um fio em partes da lâmina, quanto entorta, fileiras de fios
varying vec3 dir;
varying float junto;                // 1 = tão longe que os fios se fundem

float h1(float x) {
	x = fract(x * 0.7071 + 0.137) * 57.31;
	return fract(sin(x * 12.9898) * 4375.5453);
}

void vertex() {
	mat3 giro = rosto_giro(NORMAL, TANGENT, CUSTOM2.xyz);
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
	float q = floor(CUSTOM0.x);
	float r = floor(fract(CUSTOM0.x) * 4096.0 + 0.5) / 4096.0;    // igual nos cantos, bit a bit
	bool barba = CUSTOM0.w > 0.5;
	float mask = barba ? COLOR.a : COLOR.b;
	vec3 t = normalize(TANGENT - NORMAL * dot(TANGENT, NORMAL));
	vec3 b = cross(NORMAL, t);
	vec3 raiz = VERTEX + (t * CUSTOM0.y + b * CUSTOM0.z) * altura - NORMAL * 0.0003;
	float seed = r + groom.x;
	// O bigode retém menos suor do que a raiz na testa.
	saturation = max(max(wet, 0.24 * stadium_rain), suor * (barba ? 0.36 : 0.66));
	float r2 = h1(seed + 0.13), r3 = h1(seed + 0.57), r4 = h1(seed + 0.91);
	float rim = barba ? 0.0 : groom.z;
	float lip = barba ? (1.0 - smoothstep(0.020, 0.035, abs(UV.x))) * smoothstep(-0.006, 0.006, UV.y) : 0.0;
	// Cada região tem um sentido de crescimento. Tufos vizinhos
	// compartilham direção e comprimento sem formar uma borda reta.
	float field = sin(179.0 * UV.x + 83.0 * UV.y + groom.x) * sin(156.0 * UV.y - 0.89 * groom.x);
	float curl = mix(0.25,0.82,crespo) + 0.13 * field;
	float jaw = barba ? smoothstep(0.018,0.055,abs(UV.x)) : 0.0;
	float collar = barba ? smoothstep(0.011,0.061, -UV.y) : 0.0;
	float cheio = barba ? sqrt(dens) * (1.04 + 0.12 * field) : mix(1.0, 0.83, rim);
	// A penugem acompanha os fios presos e vira gradualmente em
	// direção à orelha. O perfil fino evita uma linha de tinta.
	float front = rim * (1.0 - smoothstep(0.89, 1.32, UV.x));
	float comp = barba ? comp_barba * mix(lados, 1.0, clamp(CUSTOM0.w - 1.0, 0.0, 1.0)) : comp_couro;
	// na borda os fios ficam mais curtos e mais raros
	comp *= mix(0.67, 1.15, r2) * mix(barba ? 0.26 : 0.40, 1.0, smoothstep(0.08, 0.88, mask));
	comp *= 1.0 + (barba ? 0.12 : 0.074) * field;
	// Abaixo da costeleta o corte perde comprimento e reencontra
	// a mandíbula. O bigode se divide nos dois lados do filtro.
	comp *= 1.0 - 0.30 * jaw * smoothstep(0.008,0.041,UV.y);
	comp *= 1.0 - 0.24 * lip * (1.0 - smoothstep(0.001,0.006,abs(UV.x)));
	// No chevron os pelos terminam quase na mesma altura sobre o lábio.
	// O comprimento é limitado pela distância à boca enquanto o centro
	// fica curto e a extremidade segue o canto natural do sorriso.
	float lip_length = 0.0063 + 0.0017 * groom.y;
	float guide = clamp(UV.y - 0.0026 + 0.005 * smoothstep(0.012, 0.024, abs(UV.x)), 0.0017, 0.011);
	comp = mix(comp, min(comp, mix(lip_length, guide, chevron)), lip);
	comp *= mix(1.0, 0.69, rim);
	// A barba rareia na bochecha e no pescoço em dois ou três centímetros, sem contorno de pincel.
	float patchy = barba ? 0.13 * field + 0.10 * sin(61.0 * UV.x - 47.0 * UV.y + 2.0 * groom.x) : 0.0;
	bool some = r3 > cheio * smoothstep(barba ? 0.05 : mix(0.16, 0.052, front), barba ? 0.92 : 0.72, mask + patchy * smoothstep(0.04, 0.30, mask) * (1.0 - mask)) || comp < 0.0004 || (!barba && (cap > 0.5 || (headband > 0.5 && UV.y > 0.042 && UV.y < 0.085)));
	// a barba cai com o peso, o cabelo curto fica mais em pé; o crespo enrola
	// Bigode segue o arco até o canto da boca. Na testa os fios nascem para cima.
	vec3 comb = vec3(sign(UV.x) * (0.57 + 0.23 * groom.y), -0.37, 0.06);
	vec3 cut = mix(vec3(0.0, -0.75, -0.65), vec3(sign(CUSTOM2.x) * 0.55, 0.70, -0.90), rim * (1.0 - smoothstep(0.76, 1.3, UV.x)));
	vec3 desce = giro * normalize(barba ? mix(vec3(0.0, -1.0, 0.22), comb, lip) : cut);
	if (barba) {
		vec3 jaw_dir = vec3(-sign(UV.x) * (0.28 * jaw + 0.13 * collar) + 0.075 * field, -1.0, -0.17 * jaw + 0.11);
		vec3 fan = mix(comb,vec3(sign(UV.x) * 0.28,-0.82,0.03), smoothstep(0.009,0.027,abs(UV.x)));
		fan = mix(fan, vec3(sign(UV.x) * 0.38, -0.92, 0.12), chevron);
		desce = giro * normalize(mix(jaw_dir,fan,lip));
	}
	float cai = barba ? mix(1.46, 1.91, smoothstep(0.002, 0.012, comp)) : mix(1.5, 0.65, smoothstep(0.002, 0.008, comp));
	cai += lip * 0.58;
	// A água alinha tufos adjacentes e pesa nas pontas compridas.
	cai *= 1.0 + saturation * (barba ? 0.42 : 0.23);
	float bundle = saturation * smoothstep(0.001, 0.009, comp);
	vec3 lado = normalize(cross(NORMAL, desce) + 1e-5);
	vec3 d = normalize(NORMAL * mix(0.78, 1.21, curl) + desce * cai * mix(1.13, 0.67, curl) + lado * (r4 - 0.5) * mix(0.56, 1.81, curl) * (1.0 - 0.53 * bundle) + desce * (r2 - 0.5) * 0.5);
	// fio de poucos milímetros: a lâmina deita na pele e leva várias fileiras deles, para cobrir sem gastar malha
	float filas = clamp(floor(0.0075 / max(comp, 0.0005)), 1.0, 4.0);
	if (lip + rim > 0.1) { filas = 1.0; }
	if (filas > 1.5) {
		d = normalize(d - NORMAL * (dot(d, NORMAL) - 0.17));
		raiz += NORMAL * 0.0005;
	}
	float fio_m = farto * (barba ? 0.000185 : 0.000208) * mix(0.8, 1.25, r4) * mix(1.0, 1.35, crespo);
	float larg = (barba ? 0.00205 : 0.00305) * farto;
	fio_m *= 1.0 - 0.38 * front;
	larg *= 1.0 - 0.18 * front;
	// a lâmina fica de frente para quem olha
	vec3 olho = normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz - raiz);
	vec3 w = normalize(cross(d, olho) + lado * 0.05) * larg;
	float x = mod(q, 2.0);
	float y = floor(q * 0.5) * (barba ? 0.33333333 : 1.0);
	vec3 curva = (NORMAL * mix(0.091,0.172,curl) - desce * 0.043 + lado * (r4 - 0.5 + 0.27 * field) * mix(0.19,0.44,curl)) * (4.0 * y * (1.0 - y)) * (1.0 - 0.48 * bundle) / filas;
	if (barba) {
		// Dois pontos interiores permitem que o fio saia da pele,
		// dobre na direção do pelo vizinho e solte a ponta. O
		// comprimento limita a curva nos fios curtos e no bigode.
		float bend = smoothstep(0.002, 0.014, comp) * (1.0 - 0.57 * bundle);
		float twist = (2.0 * y - 1.0) * 4.0 * y * (1.0 - y);
		curva += (lado * (0.219 * field + 0.102 * curl) - NORMAL * 0.107) * twist * bend;
		curva += desce * (0.13 * y * y * bend);
	}
	VERTEX = some ? raiz - NORMAL * 0.004 : raiz + w * (x - 0.5) * mix(1.0, 0.88 - 0.27 * bundle, y) + (d * filas * y + curva) * comp;
	fio = vec4(x, y, r, barba ? 1.0 : 0.0);
	fino = vec3(fio_m / larg, mix(0.10, 0.42, crespo) * smoothstep(0.001, 0.008, comp), filas);
	// A luz desliza sobre o arco da fibra em vez de iluminar o
	// pelo todo na mesma intensidade, da pele até a ponta.
	vec3 tangent = normalize(d + (NORMAL * 0.34 + lado * (0.22 * field + 0.12 * r4)) * (1.0 - 2.0 * y));
	dir = (MODELVIEW_MATRIX * vec4(tangent, 0.0)).xyz;
}

void fragment() {
	bool barba = fio.w > 0.5;
	// quatro fios na lâmina, cada um com o seu lugar, comprimento e curva
	float px = fwidth(fio.x);
	float y = fio.y * fino.z;
	float end_width = clamp(0.5 * fwidth(y), 0.003, 0.23);
	float fila = min(floor(y), fino.z - 1.0);
	y -= fila;
	float perto = 9.0;
	float qual = 0.0;
	float vazio = 1.0;                 // parte do pixel que nenhum dos fios cobre
	for (int i = 0; i < 4; i++) {
		float k = fio.z * 37.0 + float(i) * 5.3 + fila * 2.9;
		float c = (float(i) + 0.5 + (h1(k) - 0.5) * 0.9) * 0.25 + (h1(k + 1.7) - 0.5) * 2.0 * fino.y * y * y;
		c += sin(3.3 * y + 7.0 * k) * fino.y * 0.27 * sin(3.141593 * y);
		float ate = mix(0.54, 1.0, h1(k + 3.1));
		// A largura mínima era de quase um pixel por fio. Num rosto menor
		// isso fechava o tufo todo, inclusive na barba de poucos dias.
		float g = max(1e-5, max(fino.x * mix(0.98, 0.26, min(1.0, y / ate)), min(px * 0.39, 0.12)) * 0.5);
		// Cobertura do pixel nas duas direções. A ponta termina
		// gradualmente mesmo quando o tufo gira de perfil.
		float cover = 1.0 - smoothstep(ate - end_width, ate + end_width, y);
		float e = (abs(fio.x - c) - g) / g + 9.0 * (1.0 - cover);
		float larg = max(px, 1e-5);
		vazio *= 1.0 - cover * clamp((min(fio.x + 0.5 * larg, c + g) - max(fio.x - 0.5 * larg, c - g)) / larg, 0.0, 1.0);
		if (e < perto) {
			perto = e;
			qual = float(i);
		}
	}
	if (vazio > 0.96) {
		discard;
	}
	ALPHA = 1.0 - vazio;
	ALPHA_SCISSOR_THRESHOLD = 0.04;
	ALPHA_ANTIALIASING_EDGE = 0.34;
	float sorte = fio.z * 13.0 + qual * 0.37 + fila * 0.61;
	vec3 col = max(barba ? beard_col : hair_col, vec3(0.012, 0.010, 0.009));
	// barba e cabelo claros são cor de palha, não dourado: limita o brilho e a saturação da cor
	float cl = dot(col, vec3(0.3, 0.5, 0.2));
	col *= min(1.0, (barba ? 0.25 : 0.33) / max(cl, 0.001));
	col = mix(vec3(dot(col, vec3(0.3, 0.5, 0.2))), col, 0.78);
	// de longe os tons vizinhos se misturam num só: sorteio por fio ali vira pontilhado
	float perto_ = 1.0 - smoothstep(0.045, 0.21, px);
	junto = 1.0 - perto_;
	float r = mix(0.52, h1(sorte + 0.31), mix(0.09, 1.0, perto_));
	float strand = barba ? 1.0 : 0.0;
	float edge = smoothstep(-0.85, 0.0, min(perto, 0.0));
	col *= (0.77 + 0.39 * smoothstep(0.03,0.96,y)) * (1.0 - 0.18 * edge);
	col += vec3(0.031,0.023,0.017) * strand * smoothstep(0.92,1.0,r);
	// fio a fio o tom muda, e alguns são mais claros e quentes
	// Aproxime o tom de cada fio do conjunto que o cerca.
	// Na barba clara as pontas ao sol conservam o pigmento.
	col *= mix(0.73, 1.30, r) * (1.0 + 0.24 * strand * smoothstep(0.045, 0.25, cl));
	// Os fios curtos junto à testa conservam o cobre mais escuro
	// da raiz, inclusive quando as pontas estão iluminadas.
	float copper = smoothstep(0.062, 0.214, hair_col.r - hair_col.g) * (1.0 - smoothstep(0.15,0.36,hair_col.b));
	col *= mix(vec3(1.0), vec3(0.67,0.47,0.39), barba ? 0.0 : copper);
	col = mix(col, col * vec3(1.5, 1.2, 0.95) + vec3(0.015, 0.009, 0.003), step(0.84, h1(sorte + 0.77)) * 0.6 * perto_);
	float gray = mix(fiber_tone.y, 1.0 - step(fiber_tone.y, h1(sorte + 0.19)), perto_);
	col *= vec3(1.0) + vec3(0.16, 0.02, -0.13) * (r - 0.5) * fiber_tone.x;
	col = mix(col, max(col, vec3(0.26, 0.25, 0.24)), gray * 0.59);
	ALBEDO = max(col, vec3(0.016, 0.013, 0.012)) * mix(barba ? 0.42 : 0.66, 1.26, smoothstep(0.0, 0.85, y)) * mix(1.0, 0.54, saturation);
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	// Reflexo fragmentado pelas lâminas. A barba escura conserva
	// o tom mesmo de frente para um refletor.
	ROUGHNESS = mix(0.65, 0.53, saturation);
	SPECULAR = 0.11;
	AO = mix(barba ? 0.38 : 0.56, 1.0, y);
	AO_LIGHT_AFFECT = 0.55;
}

void light() {
	vec3 T = normalize(dir);
	float nl = dot(NORMAL, LIGHT);
	float tl = dot(T, LIGHT);
	float dif = clamp((nl + 0.30) / 1.30, 0.0, 1.0) * mix(1.0, mix(sqrt(max(1.0 - tl * tl, 0.0)), 0.80, 0.7 * junto), 0.55);
	DIFFUSE_LIGHT += dif * ATTENUATION * LIGHT_COLOR / PI;
	float h = dot(T, normalize(LIGHT + VIEW));
	float sharpness = mix(45.0, 78.0, saturation) * mix(1.0, 0.47, junto);
	SPECULAR_LIGHT += pow(max(1.0 - h * h, 0.0), sharpness * 0.5) * (0.027 + 0.010 * saturation) * mix(1.0, 0.16, junto) * smoothstep(-0.2, 0.3, nl) * ATTENUATION * LIGHT_COLOR / PI;
}
