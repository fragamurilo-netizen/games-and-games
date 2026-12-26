// Atletas: corpo e uniforme pintados por pixel a partir da posição de repouso, com relevo de músculo e tecido.
// CUSTOM0 = (x em larguras de ombro, z em metros, "é braço" 0..1, máscara da cabeça)
// CUSTOM1 = (ao longo do braço 0 ombro..1 punho, ao longo da perna 0 quadril..1 tornozelo,
//            altura no tronco 0 virilha..1 base do pescoço, mão/pé: >0.5 mão, <-0.5 pé)
// COLOR   = (lábios, unhas, couro cabeludo, barba)

uniform vec3 skin_col : source_color = vec3(0.7, 0.45, 0.32);
uniform vec3 hair_col : source_color = vec3(0.05, 0.03, 0.02);
uniform float scalp = 0.0;       // 0 careca, 1 raiz fechada
uniform float beard = 0.0;
uniform vec3 lip_col : source_color = vec3(0.55, 0.28, 0.25);
uniform float wet = 0.0;         // suor e água
uniform float limbs_m = 0.8;     // comprimento da perna em metros
uniform float torso_m = 0.55;    // virilha ao pescoço
uniform float arm_m = 0.55;

// peça de cima
uniform float top_on = 1.0;
uniform float top_sleeve = 0.3;  // <0 sem manga; 1 até o punho
uniform float top_hem = -0.2;    // altura da barra no tronco
uniform float top_cut = 0.0;     // peça única cavada (maiô, collant)
uniform vec4 top_neck = vec4(0.03, 0.0, 0.42, 0.62); // fundo na frente, V (0/1), meia largura da gola, alça da cava
uniform vec3 top_col : source_color = vec3(0.1, 0.4, 0.8);
uniform vec3 top_col2 : source_color = vec3(1.0);
uniform vec3 top_col3 : source_color = vec3(1.0);
uniform int top_pattern = 0;
// peça de baixo
uniform float bot_on = 1.0;
uniform float bot_waist = 0.42;
uniform float bot_leg = 0.3;     // 0 sunga .. 1 calça
uniform float bot_cut = 0.0;     // cava da perna (sunga e maiô)
uniform vec3 bot_col : source_color = vec3(0.1, 0.2, 0.5);
uniform vec3 bot_col2 : source_color = vec3(1.0);
uniform int bot_pattern = 0;
uniform float skirt_hem = -0.25;  // barra da saia, na altura do tronco
uniform vec3 trim_col : source_color = vec3(1.0);
uniform float trim_w = 0.012;
uniform float belt = 0.0;        // faixa de luta
uniform vec3 belt_col : source_color = vec3(0.05);
// meia, luva, touca
uniform float sock = 0.0;        // altura da meia (0..1 do tornozelo para cima)
uniform vec3 sock_col : source_color = vec3(1.0);
uniform float glove = 0.0;
uniform vec3 glove_col : source_color = vec3(1.0);
uniform float cap = 0.0;
uniform vec3 cap_col : source_color = vec3(1.0);
uniform float cloth_gloss = 0.3;
// texto: país (3 letras) e número; atlas 8 x 5 (A-Z, 0-9)
uniform sampler2D glyphs : filter_linear_mipmap, repeat_disable;
uniform ivec4 code = ivec4(-1);  // três letras e onde (1 peito, 2 costas, 3 os dois)
uniform ivec4 number = ivec4(-1);// dois dígitos, -, onde
uniform vec3 text_col : source_color = vec3(1.0);
uniform float bib = 0.0;         // papel de número (atletismo, triatlo)

varying vec4 c0;
varying vec4 c1;
varying vec2 suv;
varying float cav;               // curvatura da pele: + sulco, - saliência

float glyph(int g, vec2 p) {
	// p em 0..1 dentro da letra
	if (g < 0 || p.x < 0.0 || p.y < 0.0 || p.x > 1.0 || p.y > 1.0) {
		return 0.0;
	}
	vec2 cell = vec2(float(g % 8), float(g / 8));
	return textureLod(glyphs, (cell + vec2(p.x, 1.0 - p.y)) / vec2(8.0, 5.0), 0.0).r;
}

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// distância com sinal (m) até a borda da peça de cima; positivo = coberto
float cover_top() {
	if (top_on < 0.5 || c0.w > 0.5) {
		return -1.0;
	}
	float ax = abs(c0.x);
	float t = c1.z;
	float front = smoothstep(-0.03, 0.03, c0.y);
	// gola: elipse na frente e atrás
	float w = top_neck.z;
	float k = clamp(ax / w, 0.0, 1.0);
	float shape = mix(1.0 - k * k, 1.0 - k, top_neck.y);
	float depth = mix(0.25 * min(top_neck.x, 0.08), top_neck.x, front);
	float edge = 0.985 - depth * shape;
	float d = (edge - t) * torso_m;
	d += smoothstep(w * 0.92, w * 1.12, ax) * 0.2;
	// do lado do pescoço a gola termina na altura do ombro, sem subir em ponta
	d = min(d, (0.988 + 0.16 * smoothstep(w, w * 1.75, ax) - t) * torso_m);
	float hem = (t - top_hem) * torso_m;
	float arm = c0.z;
	if (top_sleeve < 0.0) {
		// Uma cava contínua até a axila. O debrum não atravessa o
		// deltoide quando o braço sobe acima da linha dos ombros.
		float limit = mix(1.18, top_neck.w, smoothstep(0.622, 0.842, t));
		float armhole = (limit - ax - arm * 0.16) * 0.19;
		float side = (0.50 - arm) * 0.105;
		float join = max(0.0, 1.0 - abs(armhole - side) / 0.028);
		d = min(d, min(armhole, side) - 0.007 * join * join);
	} else if (arm > 0.35) {
		d = min(d + 1.0 * smoothstep(0.35, 0.5, arm), (top_sleeve - c1.x) * arm_m);
	}
	if (arm < 0.5) {
		d = min(d, hem);
		if (top_cut > 0.0) {
			d = min(d, (t - (top_cut * smoothstep(0.12, 0.95, ax) - 0.03)) * torso_m);
		}
	}
	return d;
}

float cover_bot() {
	if (bot_on < 0.5 || c0.w > 0.5 || c0.z > 0.5) {
		return -1.0;
	}
	float d = (bot_waist - c1.z) * torso_m;
	float leg = (bot_leg - c1.y) * limbs_m;
	if (bot_cut > 0.0) {
		// cavada: a borda sobe para fora do quadril
		float line = c1.z - (bot_cut * smoothstep(0.12, 0.95, abs(c0.x)) - 0.03);
		leg = line * torso_m;
	}
	return min(d, leg);
}

vec3 kit_pattern(int id, vec3 a, vec3 b, vec3 c) {
	float ax = abs(c0.x);
	float t = c1.z;
	float aa = max(fwidth(c0.x), 0.002) * 1.2;
	float at = max(fwidth(t), 0.002) * 1.2;
	bool arm = c0.z > 0.5;
	if (id == 1) { // laterais: faixa reta na costura do lado, da cava até a barra, com a mesma largura em qualquer corpo
		float dz = abs(c0.y - 0.012);
		float az = max(fwidth(c0.y), 0.0005) * 1.2;
		float s = arm ? 0.0 : (1.0 - smoothstep(0.042 - az, 0.042 + az, dz)) * smoothstep(0.45, 0.55, ax) * (1.0 - smoothstep(0.80, 0.84, t));
		return mix(a, b, s);
	}
	if (id == 2) { // faixa no peito
		if (arm) { return a; }
		float s = smoothstep(0.60 - at, 0.60 + at, t) * (1.0 - smoothstep(0.74 - at, 0.74 + at, t));
		float s2 = smoothstep(0.575 - at, 0.575 + at, t) * (1.0 - smoothstep(0.59 - at, 0.59 + at, t));
		return mix(mix(a, b, s), c, s2);
	}
	if (id == 3) { // faixa diagonal
		if (arm) { return a; }
		float q = t - 0.55 - c0.x * 0.33 * sign(c0.y + 0.0001);
		float s = smoothstep(-0.09 - at, -0.09 + at, q) * (1.0 - smoothstep(0.09 - at, 0.09 + at, q));
		return mix(a, b, s);
	}
	if (id == 4) { // degradê
		return mix(a, b, arm ? smoothstep(0.0, 0.5, c1.x) * 0.0 : 1.0 - smoothstep(0.0, 0.75, t));
	}
	if (id == 5) { // listras verticais
		if (arm) { return a; }
		float f = abs(fract(c0.x * 2.5 + 0.25) - 0.5);
		return mix(a, b, smoothstep(0.25 - aa * 2.5, 0.25 + aa * 2.5, f));
	}
	if (id == 6) { // listras horizontais
		float v = arm ? c1.x * arm_m / torso_m + 0.03 : t;
		float f = abs(fract(v * 5.0) - 0.5);
		return mix(a, b, smoothstep(0.25 - at * 5.0, 0.25 + at * 5.0, f));
	}
	if (id == 7) { // ombros
		float s = arm ? 1.0 : smoothstep(0.80 - at, 0.80 + at, t + 0.05 * ax);
		float l = arm ? 0.0 : smoothstep(0.775 - at, 0.775 + at, t + 0.05 * ax) - s;
		return mix(mix(a, b, s), c, l);
	}
	if (id == 8) { // cortes diagonais
		float q = t * 1.3 + ax * 0.55;
		float s = smoothstep(0.62 - at, 0.62 + at, q) * (1.0 - smoothstep(0.74 - at, 0.74 + at, q));
		float s2 = 1.0 - smoothstep(0.52 - at, 0.52 + at, q);
		if (arm) { return a; }
		return mix(mix(a, c, s2), b, s);
	}
	if (id == 9) { // metade e metade
		return mix(a, b, smoothstep(-aa, aa, c0.x));
	}
	return a;
}

float text_mask(bool back, vec2 box_c, vec2 box_h, ivec3 g, int n) {
	// caixa em (x em metros virado para quem lê, altura t no tronco)
	float x = c0.x * 0.19 * (back ? -1.0 : 1.0);
	vec2 p = vec2(-x, (c1.z - box_c.y) * torso_m);
	p = vec2(x, p.y);
	p.x = -p.x;
	p.x = -p.x;
	vec2 q = (p - vec2(box_c.x, 0.0)) / box_h; // -1..1
	if (abs(q.x) > 1.0 || abs(q.y) > 1.0) {
		return 0.0;
	}
	float fx = (q.x * 0.5 + 0.5) * float(n);
	int i = int(floor(fx));
	return glyph(g[clamp(i, 0, 2)], vec2(fract(fx), q.y * 0.5 + 0.5));
}

vec3 kit_text(vec3 c, float gate) {
	if (c0.z > 0.5 || gate < 0.0) {
		return c;
	}
	bool back = c0.y < 0.0;
	// letra que cai em cima de uma faixa da mesma cor troca para a cor que contrasta
	float lb = dot(c, vec3(0.3, 0.59, 0.11));
	float lt = dot(text_col, vec3(0.3, 0.59, 0.11));
	vec3 tc = abs(lb - lt) > 0.16 ? text_col : (lt > 0.4 ? vec3(0.01, 0.015, 0.04) : vec3(1.0));
	int side = back ? 2 : 1;
	if (bib > 0.5) {
		// papel branco com número, preso na barriga e nas costas
		float x = abs(c0.x * 0.19);
		float y = (c1.z - 0.52) * torso_m;
		if (x < 0.105 && abs(y) < 0.075) {
			vec3 paper = mix(vec3(0.93), trim_col, step(0.052, y));
			float m = text_mask(back, vec2(0.0, 0.50), vec2(0.075, 0.042), ivec3(number.x, number.y, number.z), 3);
			paper = mix(paper, vec3(0.03, 0.04, 0.08), m);
			return paper;
		}
		if (!back && code.w > 0) {
			float m2 = text_mask(false, vec2(0.0, 0.76), vec2(0.075, 0.026), code.xyz, 3);
			return mix(c, text_col, m2);
		}
		return c;
	}
	if ((code.w & side) != 0) {
		float cy = (back && (number.w & 2) != 0) ? 0.88 : 0.74;
		float m = text_mask(back, vec2(0.0, cy), vec2(0.08, 0.026), code.xyz, 3);
		c = mix(c, tc, m);
	}
	if ((number.w & side) != 0) {
		int n = number.y < 0 ? 1 : 2;
		vec2 h = back ? vec2(0.06 * float(n), 0.10) : vec2(0.026 * float(n), 0.042);
		vec2 cc = back ? vec2(0.0, 0.62) : vec2(0.0, 0.58);
		float m = text_mask(back, cc, h, ivec3(number.x, number.y, -1), n);
		c = mix(c, tc, m);
	}
	return c;
}

// Músculo que incha com a junta dobrada (AthleteBody.flex põe os valores a cada quadro). O mesmo desvio vale na pele e
// no uniforme: um nunca fura o outro.
instance uniform vec4 dobra : instance_index(8) = vec4(0.0);    // cotovelo esquerdo e direito, joelho esquerdo e direito: 0 reto, 1 fechado
instance uniform vec4 forca : instance_index(9) = vec4(0.0);    // pé esticado esquerdo e direito, coxa à frente esquerda e direita
instance uniform vec4 impulso : instance_index(10) = vec4(0.0); // + fecha, − estende (mesma ordem de dobra)
instance uniform vec4 carga : instance_index(11) = vec4(0.0); // elevação dos braços, esforço geral
instance uniform vec4 inercia_corpo : instance_index(12) = vec4(0.0); // tronco xy, bacia xy, em metros
instance uniform vec4 pegada : instance_index(13) = vec4(0.0); // mãos fechadas, impulso dos pés
uniform vec2 apoio_muscular = vec2(0.0);
uniform vec4 volume = vec4(1.0);             // braço, quadríceps, posteriores e panturrilha
uniform vec3 eixo_braco = vec3(0.0);        // z do osso no ombro, cotovelo e punho, a partir do pescoço
uniform vec3 eixo_perna = vec3(0.0);        // no quadril, joelho e tornozelo
uniform float massa = 0.0;                  // metros no ponto mais alto; 0 desliga
varying float tensa;

float gomo(float x, float c, float r) {
	float d = (x - c) / r;
	return exp(-d * d);
}

// x é o relevo. y é o deslizamento longitudinal do ventre muscular.
// O impulso já vem filtrado da velocidade de cada junta, também no replay.
vec2 musculo(vec4 a, vec4 b) {
	if (massa <= 0.0 || a.w > 0.4 || abs(b.w) > 0.3) {
		return vec2(0.0);
	}
	float glide = 0.0;
	bool esq = a.x > 0.0;
	float h = 0.0;
	float shoulder = min(esq ? carga.x : carga.y, 1.0);
	if (a.z > 0.5) {
		float u = b.x;
		float z = a.y - (u < 0.5 ? mix(eixo_braco.x, eixo_braco.y, u * 2.0) : mix(eixo_braco.y, eixo_braco.z, u * 2.0 - 1.0));
		float f = smoothstep(-0.024, 0.034, z);
		float d = esq ? dobra.x : dobra.y;
		float rate = esq ? impulso.x : impulso.y;
		// O ventre do bíceps encurta e se aproxima do ombro na flexão.
		// O tríceps é que sobressai ao empurrar e ao terminar um arremesso.
		float pull = clamp(0.78 * d + 0.39 * max(rate, 0.0) + 0.23 * d * carga.z, 0.0, 1.0);
		float push = 0.16 * d + 0.65 * max(-rate, 0.0) + 0.32 * (1.0 - d) * carga.z;
		float flexor = pull * gomo(u, 0.32 - 0.060 * d, 0.127 - 0.030 * d);
		float extensor = push * gomo(u, 0.25, 0.126);
		h = mix(extensor, flexor, f);
		float grip = esq ? pegada.x : pegada.y;
		h += (0.27 * pull + 0.14 * carga.z) * gomo(u, 0.616, 0.084);
		h += grip * (0.15 + 0.29 * f) * gomo(u, 0.694 - 0.025 * d, 0.103);
		h += (0.54 * shoulder + 0.12 * carga.z) * gomo(u, 0.082, 0.101);
		// Braquiorradial e extensores aparecem em pontos opostos ao fechar a mão.
		h += grip*(1.0-f)*0.21*gomo(u,0.618+0.027*d,0.064);
		h += pull*0.16*gomo(u,0.383-0.041*d,0.074);
		float arm_weight = volume.x * smoothstep(0.43, 0.86, a.z);
		h *= arm_weight;
		// O bíceps acompanha a flexão e o tríceps puxa na volta.
		// A máscara zera antes do cotovelo e do punho.
		float arm_pull = mix(-0.15, 0.24, f) * gomo(u, 0.266, 0.108);
		float forearm = (0.05 + 0.055 * grip) * gomo(u, 0.665, 0.095);
		glide = rate * arm_weight * apoio_muscular.x * (arm_pull + forearm);
	} else if (b.y > 0.0) {
		float v = b.y;
		float z = a.y - (v < 0.5 ? mix(eixo_perna.x, eixo_perna.y, v * 2.0) : mix(eixo_perna.y, eixo_perna.z, v * 2.0 - 1.0));
		float f = smoothstep(-0.040, 0.055, z);
		float d = esq ? dobra.z : dobra.w;
		float pe = esq ? forca.x : forca.y;
		float cx = esq ? forca.z : forca.w;
		float rate = esq ? impulso.z : impulso.w;
		float drive = max(cx, 0.44 * d + 0.66 * max(-rate, 0.0)) + 0.18 * carga.z;
		float curl = 0.72 * d + 0.38 * max(rate, 0.0);
		// Na extensão, o vasto medial fica mais aparente junto ao joelho.
		float quad = gomo(v, 0.25, 0.119) + 0.40 * gomo(v, 0.39, 0.053);
		h = f * drive * volume.y * quad;
		h += (1.0 - f) * curl * volume.z * gomo(v, 0.32 - 0.05 * d, 0.119);
		float support = esq ? pegada.z : pegada.w;
		float calf = max(0.64 * d, pe) + 0.37 * support;
		h += (1.0 - f) * calf * volume.w * gomo(v, 0.663 - 0.028 * pe, 0.091);
		h += (1.0 - f) * 0.28 * support * volume.w * gomo(v, 0.776, 0.086);
		// O apoio desloca o volume proximal. A cabeça lateral do quadríceps
		// sobe durante a extensão e a canela tensiona na fase de balanço.
		h += (1.0-f)*volume.z*(0.39*support+0.24*drive)*gomo(v,0.103+0.035*d,0.104);
		h += f*volume.y*max(-rate,0.0)*0.23*gomo(v,0.34+0.033*d,0.063);
		h += f*0.15*max(0.0,1.0-pe)*d*gomo(v,0.687,0.117);
		h *= smoothstep(0.0, 0.098, v);
		// Na extensão o volume anterior sobe. Na flexão o grupo
		// posterior encurta e a panturrilha responde à saída do pé.
		float thigh_pull = mix(0.21 * volume.z, -0.245 * volume.y, f) * gomo(v, 0.248, 0.11);
		float calf_pull = (0.17 * support + 0.08 * rate) * volume.w * (1.0 - f) * gomo(v, 0.655, 0.09);
		glide = apoio_muscular.y * (rate * thigh_pull + calf_pull);
	} else {
		// A lateral da caixa torácica acompanha o esforço dos braços.
		h = (0.17 * shoulder + 0.12 * carga.z) * gomo(abs(a.x), 0.74, 0.19) * gomo(b.z, 0.68, 0.15);
	}
	return vec2(clamp(h, 0.0, 1.20), clamp(glide, -0.22, 0.22));
}

#ifdef CLOTH
uniform sampler2D cloth_tex : filter_nearest, repeat_disable;
uniform int cloth_rows = 0;
uniform float cloth_on = 0.0;
#endif

void vertex() {
#ifdef ROSTO
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
#endif
#ifdef CLOTH
	if (cloth_on > 0.5) {
		ivec2 vc = ivec2(VERTEX_ID % 128, VERTEX_ID / 128);
		VERTEX = texelFetch(cloth_tex, vc, 0).xyz;
		NORMAL = texelFetch(cloth_tex, vc + ivec2(0, cloth_rows), 0).xyz;
	}
#endif
	vec2 flex = musculo(CUSTOM0, CUSTOM1);
	tensa = flex.x;
	VERTEX += NORMAL * (tensa * massa);
	// Braço acima da cabeça: o deltoide se junta em cima do ombro e o dorsal estica da costela até o braço. Sem isso a
	// pele dobra só no osso e o braço parece um cilindro encostado no tronco. Pele e uniforme se movem juntos.
	float alto = max((CUSTOM0.x > 0.0 ? carga.x : carga.y) - 1.0, 0.0);
	if (alto > 0.0 && CUSTOM0.w < 0.2 && abs(CUSTOM1.w) < 0.3) {
		float ax = abs(CUSTOM0.x);
		float flanco = gomo(ax, 0.86, 0.22) * gomo(CUSTOM1.z, 0.665, 0.125) * (1.0 - smoothstep(0.45, 0.95, CUSTOM0.z)) * (1.0 - 0.9 * smoothstep(0.025, 0.075, CUSTOM0.y));
		float topo = gomo(CUSTOM1.x, 0.06, 0.12) * smoothstep(0.25, 0.7, CUSTOM0.z) + 0.55 * gomo(ax, 0.80, 0.18) * gomo(CUSTOM1.z, 0.93, 0.09) * (1.0 - smoothstep(0.3, 0.7, CUSTOM0.z));
		VERTEX += NORMAL * alto * (0.021 * flanco + 0.010 * topo);
	}
	// Mesma translação nos dois materiais, limitada a dois milímetros.
	VERTEX.y += flex.y * min(massa, 0.009);
	// Deslocamento comum, de poucos milímetros, ancorado à anatomia em
	// repouso. Tecido e pele seguem o mesmo vetor, sem inflar a superfície.
	if (massa > 0.0 && CUSTOM0.w < 0.2 && CUSTOM0.z < 0.6 && abs(CUSTOM1.w) < 0.10) {
		float fade = (1.0 - smoothstep(0.10, 0.60, CUSTOM0.z)) * (1.0 - smoothstep(0.0, 0.20, CUSTOM0.w));
		float upper = gomo(CUSTOM1.z, 0.67, 0.214) * apoio_muscular.x;
		float lower = gomo(CUSTOM1.z, 0.085, 0.197) * apoio_muscular.y;
		// A contração estabiliza o lado ativo. O centro do tronco
		// responde menos que a lateral durante uma mudança de direção.
		float side_mix = smoothstep(-0.26, 0.26, CUSTOM0.x);
		float brace_arm = min(mix(carga.y, carga.x, side_mix), 1.0);
		float brace_leg = mix(pegada.w, pegada.z, side_mix);
		float side_weight = 0.77 + 0.23 * smoothstep(0.06, 0.62, abs(CUSTOM0.x));
		upper *= side_weight * (1.0 - 0.22 * brace_arm);
		lower *= side_weight * (1.0 - 0.18 * brace_leg);
		VERTEX.xy += fade * (inercia_corpo.xy * upper + inercia_corpo.zw * lower);
	}
#ifdef CLOTH
	// A curva dos cotovelos e joelhos ocupa espaço na face externa.
	// O reforço faz parte da roupa mesmo com a simulação distante.
	bool left = CUSTOM0.x > 0.0;
	float spare = 0.0;
	if (UV2.x < 0.5) {
		float lift = min(left ? carga.x : carga.y, 1.0);
		float bend = left ? dobra.x : dobra.y;
		float sleeve = smoothstep(0.29, 0.72, CUSTOM0.z);
		float outer = 1.0 - smoothstep(-0.019, 0.024, CUSTOM0.y - eixo_braco.y);
		spare = 0.0052 * bend * sleeve * outer * gomo(CUSTOM1.x, 0.505, 0.104);
		spare += 0.0047 * lift * gomo(abs(CUSTOM0.x), 0.765, 0.247) * gomo(CUSTOM1.z, 0.827, 0.14);
	} else if (UV2.x < 1.5) {
		float bend = left ? dobra.z : dobra.w;
		float outer = smoothstep(-0.02, 0.046, CUSTOM0.y - eixo_perna.y);
		spare = 0.0075 * bend * outer * gomo(CUSTOM1.y, 0.493, 0.106);
		spare += 0.0034 * (left ? forca.z : forca.w) * outer * gomo(CUSTOM1.y, 0.25, 0.13);
	}
	VERTEX += NORMAL * spare;
	// a barra da camisa e a saia ficam por fora do calção: um tiquinho mais perto da câmera
	float over = UV2.y * (UV2.x > 1.5 ? 1.0 : (UV2.x < 0.5 ? smoothstep(0.30, 0.10, CUSTOM1.z) * step(CUSTOM0.z, 0.5) : 0.0));
	// Pontas e nó da faixa do quimono acompanham o relevo da aba.
	if (UV2.x < -0.5) { over = 1.12; }
	if (over > 0.0) {
		vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vp.xyz *= 1.0 - mix(0.035, 0.030, cloth_on) * over / max(length(vp.xyz), 0.5);
		POSITION = PROJECTION_MATRIX * vp;
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
#endif
	c0 = CUSTOM0;
	c1 = CUSTOM1;
	suv = UV;
	cav = UV2.x;
}
