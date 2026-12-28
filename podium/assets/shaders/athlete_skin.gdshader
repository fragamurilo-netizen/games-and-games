shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, sss_mode_skin;
#define ROSTO
#include "rosto.gdshaderinc"
#include "athlete.gdshaderinc"
#include "athlete_light.gdshaderinc"
uniform vec3 beard_col : source_color = vec3(0.05, 0.03, 0.02);
uniform vec3 face_dims = vec3(0.19, 0.032, 0.060); // meio ombro, meia distância ocular e olhos à boca
uniform float eye_t = 1.34;        // altura dos olhos, na medida do tronco (c1.z)
uniform float pigmento = 0.0;       // variação individual da pele e dos folículos do rosto
uniform vec3 upper_detail = vec3(0.0); // ombro, peito, costas
uniform vec3 lower_detail = vec3(0.0); // coxa, panturrilha, abdome
uniform vec3 complexion = vec3(0.0);   // sulco orbital, oleosidade, arco labial
uniform vec4 response_skin = vec4(0.0);   // subtom, relevo dos poros, rubor, transpiração
uniform float body_hair = 0.0;
uniform float freckles = 0.0;       // sardas nas maçãs e no nariz
uniform float stubble = 0.0;        // barba por fazer
uniform vec4 moles = vec4(9.0);     // duas pintas: (x, y) e (x, y) em metros a partir do meio dos olhos
uniform float shod = 0.0;
uniform float sand_amount = 0.0;
// marcas e acessórios pintados na pele (Extras): tatuagens, mangas de compressão, munhequeiras, fitas e faixa de cabeça
uniform ivec4 tattoo = ivec4(0);    // estilo no braço esquerdo, no direito, na panturrilha e no pescoço (0 = sem)
uniform float tattoo_seed = 0.0;
uniform vec3 ink_col : source_color = vec3(0.045, 0.06, 0.085);
uniform vec4 sleeve = vec4(0.0);    // manga de compressão: braço esq., braço dir., perna esq., perna dir.
uniform vec3 sleeve_col : source_color = vec3(0.05);
uniform vec2 wrist = vec2(0.0);     // munhequeira esq. e dir. (largura em metros)
uniform vec3 wrist_col : source_color = vec3(1.0);
uniform vec4 tape = vec4(0.0);      // fita: joelho esq., joelho dir., punhos, faixa abaixo do joelho
uniform vec3 tape_col : source_color = vec3(0.1, 0.5, 0.9);
uniform vec3 joelheira_col : source_color = vec3(0.02);
uniform float headband = 0.0;
uniform vec3 headband_col : source_color = vec3(1.0);           // com tênis, o pé não precisa ser desenhado
uniform sampler2D musculos : filter_linear_mipmap_anisotropic, repeat_disable;      // tools/content/gerar_musculos.py
uniform float definicao = 0.0;      // o mesmo peso do alvo de forma
uniform float veias = 0.0;
uniform sampler2D pele_relevo : filter_linear_mipmap_anisotropic, repeat_disable;   // tools/content/gerar_pele.py
uniform sampler2D pele_zonas : filter_linear_mipmap, repeat_disable;
uniform sampler2D pele_fina : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float suor = 0.0;           // 0 seco .. 1 pingando
uniform vec4 derme = vec4(0.0, 0.3, 0.8, 0.5); // fase, microdepressões, pigmentação e definição
uniform float esforco = 0.0;        // sangue no rosto
uniform float vincos = 0.0;         // rugas que ficam mesmo com o rosto parado (idade)
uniform float cicatriz = 0.0;       // semente da cicatriz no rosto; 0 = sem
// A derme recebe luz numa área maior que a película externa.
// A normal filtrada segue o volume da face e dos músculos.
varying vec3 under_skin;
varying float viva;                 // 1 na pele, 0 no que é pintado por cima dela
varying float brilho;               // película de suor e oleosidade

// Relevo a partir de uma altura em metros, sem tangentes.
vec3 sobe(vec3 n, vec3 v, float h) {
	vec3 a = dFdx(v);
	vec3 b = dFdy(v);
	vec3 r1 = cross(b, n);
	vec3 r2 = cross(n, a);
	float d = dot(a, r1);
	return normalize(max(abs(d), 1e-12) * n - sign(d) * (dFdx(h) * r1 + dFdy(h) * r2));
}

float risco(float d, float w) {
	return exp(-d * d / (w * w));
}

// Vincos da expressão: testa, entre as sobrancelhas, canto do olho. p em metros a partir do meio dos olhos.
float vinco(vec2 p, float hx) {
	float ond = 0.0012 * (noise2(vec2(p.x * 90.0, 3.0)) - 0.5) + hx * hx * -1.1;
	float ergue = clamp(max(expr_b.x, 0.5 * (expr_b.x + expr_b.y)) + vincos * 0.35, 0.0, 1.0);
	float t = (p.y + ond - 0.036) / 0.0085;
	float testa = pow(0.5 + 0.5 * cos(t * TAU), 7.0) * smoothstep(-0.4, 0.1, t) * (1.0 - smoothstep(2.9, 3.4, t)) * (1.0 - smoothstep(0.022, 0.046, hx));
	testa *= 0.6 + 0.8 * noise2(vec2(p.x * 60.0, floor(t + 0.5) * 5.0));
	float bravo = clamp(expr_b.z + vincos * 0.22, 0.0, 1.0);
	float gl = risco(hx - 0.0085 - 0.10 * (p.y - 0.02), 0.0011) * smoothstep(0.006, 0.014, p.y) * (1.0 - smoothstep(0.024, 0.034, p.y));
	float riso = clamp(max(expr_a.w, 0.8 * max(expr_c.x, expr_c.y)) + vincos * 0.30, 0.0, 1.0);
	vec2 q = vec2(hx - 0.044, p.y + 0.001);
	float an = atan(q.y, q.x);
	float pe = pow(0.5 + 0.5 * cos(an * 13.0 + 0.6), 5.0) * smoothstep(0.006, 0.011, length(q)) * (1.0 - smoothstep(0.013, 0.021, length(q))) * (1.0 - smoothstep(0.6, 1.0, abs(an)));
	return testa * ergue + gl * bravo + 0.75 * pe * riso;
}

global uniform float stadium_rain;
instance uniform float surface_time : instance_index(6) = 0.0;

// Um poro recebe água, a gota cresce, cede ao próprio peso e deixa
// uma película mais estreita. A fase é contínua dentro da mesma célula.
// Resultados em metros de relevo, área da gota e trilha residual.
vec3 rivulet(vec2 p, float amount, float slope, float flow, float px) {
	vec2 uv = p * vec2(39.0, 18.0);
	uv.x += 0.052 * sin(uv.y * 5.7 + derme.x * 13.0);
	uv.y += 0.79 * hash2(vec2(floor(uv.x), derme.x));
	vec2 cell = floor(uv);
	float seed = hash2(cell + 3.5);
	float present = smoothstep(0.0, 0.24, amount - 0.89 * seed);
	if (present <= 0.0) {
		return vec3(0.0);
	}
	float radius = mix(0.00055, 0.00125, hash2(cell - 7.85));
	// Aumenta a população de gotas rápidas conforme a pele molha.
	// Trocar a velocidade de uma gota já em movimento daria um salto.
	float t = fract(surface_time * (0.23 + 0.38 * seed) + hash2(cell + 11.5));
	float size = smoothstep(0.0, 0.23, t) * (1.0 - smoothstep(0.74, 1.0, t));
	float path = smoothstep(0.22, 0.82, t) * 0.74;
	float x = fract(uv.x) - 0.18 - 0.64 * hash2(cell + 5.7);
	float y = 0.87 - fract(uv.y);
	// A trilha desvia junto com a gota. A tensão superficial limita
	// a excursão para que nunca se cruze a borda da célula vizinha.
	float drift = 0.0032 * flow;
	vec2 delta = vec2(x / 39.0 + drift * smoothstep(0.0, 0.74, y), (y - path) / 18.0);
	delta.y *= mix(1.0, 0.68, 4.0 * path * (1.0 - path));
	float r = max(radius * size, 0.00015);
	float d = length(delta);
	float a = clamp(px * 0.57, 0.000075, r);
	float bead = 1.0 - smoothstep(r - a, r + a, d);
	float film = (1.0 - smoothstep(radius * 0.21, radius * 0.72 + a, abs(delta.x))) *
			smoothstep(-0.04, 0.06, y) * (1.0 - smoothstep(-0.04, 0.0, y - path));
	// A gota se desfaz primeiro. A trilha umedece a pele por mais tempo.
	float trail = film * smoothstep(0.22, 0.44, t) * (1.0 - smoothstep(0.78, 1.0, t));
	float h = sqrt(max(0.0, r * r - d * d)) * 0.55 * size + 0.000076 * trail;
	return vec3(h, bead * size, trail) * (present * slope);
}

// Microgotas de 0,3 a 1,1 mm, em bandos: a pele poreja mais em uns pontos do que em outros. Uma amostra local basta porque
// o raio é limitado pelo recuo da borda. Filtragem antes de sumir no plano aberto.
vec2 droplets(vec2 p, float amount, float px) {
	amount *= smoothstep(0.20, 0.66, noise2(p * 88.0 + 7.1) * 0.65 + noise2(p * 231.0) * 0.35);
	vec2 uv = p * vec2(318.0, 334.0);
	uv.x += 0.53 * floor(uv.y);
	vec2 cell = floor(uv);
	float seed = hash2(cell + 6.37);
	float show = smoothstep(0.0, 0.25, amount - seed);
	vec2 delta = fract(uv) - 0.23 - 0.54 * vec2(hash2(cell), hash2(cell - 7.3));
	float grande = hash2(cell + 9.7);
	float radius = mix(0.055, 0.205, grande * grande) * show;
	float d = length(delta);
	float a = clamp(px * 170.0, 0.020, 0.105);
	float edge = 1.0 - smoothstep(radius - a, radius + a, d);
	return vec2(0.00150 * sqrt(max(radius * radius - d * d, 0.0)), edge * show);
}

#include "athlete_ink.gdshaderinc"

uniform vec2 folgas = vec2(0.0);    // folga da camisa e do calção

#include "athlete_accessories.gdshaderinc"
#include "extremidades.gdshaderinc"

// Marcas ancoradas à pele de repouso. A celulite produz sombra rasante,
// sem pintar pontos escuros. O filtro retira detalhes menores que um pixel.
float relevo_corpo(inout vec3 cor, float pixel) {
	vec2 p = vec2(c0.x * face_dims.x + c0.y * 0.57, c1.z * torso_m - c0.y * 0.35);
	p += vec2(0.17, 0.27) * derme.x;
	float costas = 1.0 - smoothstep(-0.055, 0.046, c0.y - ink_axis(eixo_perna, min(c1.y, 0.5)));
	float lado = smoothstep(0.46, 0.91, abs(c0.x));
	float thigh = smoothstep(0.02, 0.16, c1.y) * (1.0 - smoothstep(0.30, 0.45, c1.y));
	float zona = mix(thigh * max(0.75 * lado, costas), 0.27 * gomo(c1.x, 0.29, 0.11), c0.z);
	float height = 0.0;
	if (zona > 0.001) {
		float field = noise2(p * 46.0) * 0.67 + noise2(p.yx * 91.0) * 0.33;
		float cells = smoothstep(0.45, 0.83, field);
		height = -0.00065 * cells * derme.y * zona * (1.0 - 0.58 * min(1.0, tensa));
	}
	// Pequenos nevos de diâmetro e intensidade distintos.
	vec2 uv = p * 19.0;
	vec2 tile = floor(uv);
	float r = hash2(tile + 5.9);
	if (r < 0.17 * derme.z) {
		vec2 origin = 0.14 + 0.72 * vec2(hash2(tile + 19.0), hash2(tile + 11.3));
		vec2 delta = (fract(uv) - origin) * vec2(1.0, 1.23);
		float aa = clamp(pixel * 19.0, 0.008, 0.08);
		float radius = 0.017 + 0.022 * hash2(tile);
		float spot = (1.0 - smoothstep(radius - aa, radius + aa, length(delta))) * (1.0 - smoothstep(0.0015, 0.004, pixel));
		cor *= 1.0 - spot * vec3(0.38, 0.46, 0.49);
	}
	return height * (1.0 - smoothstep(0.0030, 0.008, pixel));
}

// Melanina em ilhas. O raio, a elipse e a cor de cada sarda
// pertencem à pessoa e à região da pele, nunca ao pixel da tela.
float speckle(vec2 p, float density, float px, float rate) {
	vec2 uv = p * rate;
	uv.x += 0.47 * floor(uv.y);
	vec2 cell = floor(uv);
	float seed = hash2(cell + 3.23);
	float visible_spot = smoothstep(0.0, 0.12, density - seed);
	vec2 delta = fract(uv) - 0.27 - 0.46 * vec2(hash2(cell),hash2(cell + 11.72));
	float shape = hash2(cell - 5.13);
	delta.x += delta.y * (shape - 0.5) * 0.79;
	delta.y *= 0.79 + 0.48 * hash2(cell + 1.7);
	float radius = mix(0.105, 0.238, shape);
	float aa = clamp(px * rate * 0.53 + 0.047, 0.043, 0.28);
	float dot_ = 1.0 - smoothstep(radius - aa, radius + aa, length(delta));
	float resolvable = 1.0 - smoothstep(0.28, 0.73, px * rate);
	return mix(0.054 * density, visible_spot * dot_ * (0.39 + 0.57 * hash2(cell + 3.9)), resolvable);
}

void fragment() {
	float ct = cover_top();
	float cb = cover_bot();
	// a pele some por baixo da roupa; na boca da manga e da perna largas ela continua um bom pedaço para dentro,
	// senão quem olha por ali vê o avesso da camisa no lugar da coxa
	// debaixo de uma alça a pele fica inteira: pela cava se via através do peito, até o céu do outro lado
	float alca = top_sleeve < 0.0 ? smoothstep(0.50, 0.58, c1.z) : 0.0;
	if (ct > mix(0.018, 0.07, folgas.x * max(step(0.5, c0.z), 0.65 * smoothstep(0.60, 0.80, c1.z))) + 0.12 * alca || (cb > 0.018 && (bot_leg - c1.y) * limbs_m > mix(0.018, 0.11, folgas.y * step(bot_cut, 0.0)))) {
		discard;
	}
	if (shod > 0.5 && c1.w < -0.55) {
		discard;
	}
	// a cor guardada é a da foto; o albedo é mais fundo e mais quente
	// pele escura não pode afundar no preto: quanto mais escuro o tom, menos a curva aperta
	float slum = dot(skin_col, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(skin_col * 1.16 + vec3(0.022, 0.012, 0.008), mix(pow(skin_col, vec3(1.18)), skin_col * 1.04, 0.55), smoothstep(0.08, 0.42, slum)) * vec3(0.80, 0.735, 0.70);
	// A água absorvida aumenta aos poucos durante a prova. O contato
	// direto da chuva molha a superfície antes da saturação completa.
	float water = max(wet, stadium_rain * 0.24);
	float rough = mix(0.68, 0.42, water);
	float skinny = 1.0;
	viva = 1.0;
	under_skin = NORMAL;
	brilho = 0.0;
	vec2 puv = vec2(suv.x, 1.0 - suv.y);
	vec4 zona = texture(pele_zonas, puv);
	vec4 rel = texture(pele_relevo, puv);
	float hw = smoothstep(0.4, 0.9, c0.w);
	float claro = smoothstep(0.08, 0.42, slum);
	// pele clara puxa para o rosado, não para o amarelo
	c = mix(c, dot(c, vec3(0.3, 0.59, 0.11)) * vec3(1.40, 0.94, 0.74), 0.32 * claro) * mix(1.0, 0.80, claro);
	// sangue e melanina: onde a pele é mais corada, mais funda ou mais pálida
	// o rubor do esforço é do rosto inteiro, em manchas de contorno perdido; só na maçã ele viraria maquiagem
	float sangue = (zona.r - 0.5) * 2.0 * mix(1.0, 0.58, hw);
	sangue += esforco * hw * (0.15 + 0.24 * max(sangue, 0.0) + 0.16 * noise2(suv * 41.0));
	c *= mix(vec3(1.0), sangue > 0.0 ? vec3(1.06, 0.62, 0.60) : vec3(0.96, 1.10, 1.12), clamp(abs(sangue), 0.0, 1.0) * mix(0.38, 0.50, claro));
	c *= mix(vec3(1.0), zona.g > 0.5 ? vec3(0.66, 0.54, 0.47) : vec3(1.35, 1.38, 1.40), clamp(abs(zona.g - 0.5) * 2.0, 0.0, 1.0) * mix(0.40, 1.0, hw));
	// manchas largas e miúdas: nenhuma pele tem uma cor só
	vec2 skin_uv = suv + hw * pigmento * vec2(0.124, 0.316);
	float ma = noise2(skin_uv * 38.0) * 0.6 + noise2(skin_uv * 111.0) * 0.4;
	c *= mix(vec3(0.93, 0.88, 0.86), vec3(1.06, 1.08, 1.09), ma);
	// articulações e extremidades um pouco mais quentes
	c = mix(c, c * vec3(1.05, 0.86, 0.82), 0.35 * step(0.5, abs(c1.w)));
	c = mix(c, lip_col * vec3(0.98, 0.75, 0.81), COLOR.r * 0.89);
	float lipm = COLOR.r;
	float goela = COLOR.g * hw;

	float hs = noise2(skin_uv * 900.0);
	// raiz do cabelo: escura e fosca, porque os fios fazem sombra nela
	float raiz = clamp(smoothstep(0.025, mix(0.89, 0.52, smoothstep(0.86, 0.92, scalp)), COLOR.b + (hs - 0.5) * 1.84 * COLOR.b * (1.0 - COLOR.b)) * scalp, 0.0, 1.0);
	c = mix(c, mix(1.0, 0.54, water) * hair_col * (0.3 * hs + (scalp > 0.85 && scalp < 0.95 ? 0.36 : 0.60)), raiz);      // debaixo de cabelo rente ela fica mais clara
	// por baixo dos fios a barba é cheia: de longe lê como barba, não como pontinhos
	float bbase = smoothstep(0.04, 0.78, COLOR.a * beard * (0.77 + 0.46 * hs));
	float density = clamp(max(COLOR.a * beard * (0.75 + 0.5 * hs), bbase * 0.92), 0.0, 0.96);
	// Barba clara também faz sombra. Sob os tufos a pele absorve
	// luz onde há mais raízes, e a transição não salta quando uma
	// lâmina deixa de ser visível no nível seguinte de detalhe.
	vec3 root_tint = min(c * vec3(0.70, 0.64, 0.60), beard_col * (0.54 + 0.51 * hs));
	c = mix(c, root_tint, density);
	accessories(c, rough, skinny, COLOR.b);
	if (sock > 0.0 && c0.z < 0.5 && c0.w < 0.5) {
		float altura = 0.0;
		vec4 trama = vec4(0.5, 0.5, 1.0, 0.0);
		vec2 volta = vec2(0.0);
		meia(c, rough, skinny, VERTEX, altura, trama, volta);
		if (trama.a > 0.0) {
			NORMAL = sewn_normal(NORMAL, VERTEX, altura);
			NORMAL = relief(NORMAL, VERTEX, volta, trama.rgb, trama.a);
		}
	}
	// A tinta está sob o tecido, as fitas e os acessórios.
	bool lft = c0.x > 0.0;
	float ink_aa = clamp(fwidth(c0.y) * 0.55, 0.00062, 0.005);
	if (skinny > 0.5 && c0.z > 0.5 && c1.w < 0.5) {
		int tk = lft ? tattoo.x : tattoo.y;
		if (tk > 0) {
			float angle = ink_angle(arm_axis_x, eixo_braco, c1.x);
			c = ink_tint(c, ink(tk, c1.x, angle, arm_m, ink_aa), hs);
		}
	}
	if (skinny > 0.5 && c0.z < 0.5 && c0.w < 0.5 && tattoo.z > 0 && c1.y > 0.55 && c1.y < 0.93 && lft == (tattoo_seed > 0.5)) {
		float angle = ink_angle(leg_axis_x, eixo_perna, c1.y);
		float v = (c1.y - 0.55) / 0.38;
		c = ink_tint(c, ink(tattoo.z, v, angle, limbs_m * 0.38, ink_aa), hs);
	}
	if (skinny > 0.5 && tattoo.w > 0 && c0.w > 0.02 && c0.w < 0.9 && c1.z > 0.99 && c1.z < 1.09 && lft == (tattoo_seed < 0.5)) {
		vec2 np = vec2((1.04 - c1.z) * torso_m, c0.y + 0.003) / 0.032;
		int motif = tattoo.w == 1 ? 6 : (tattoo.w == 2 ? 9 : 10);
		float am = ink_motif(motif, np, ink_aa / 0.032) * smoothstep(0.20, 0.32, abs(c0.x));
		c = ink_tint(c, am, hs);
	}
	// manga de compressão no braço e na perna: malha lisa, com a costura e o punho
	float sl = 0.0;
	if (c0.z > 0.5 && c1.w < 0.5) {
		sl = (lft ? sleeve.x : sleeve.y) * step(0.16, c1.x) * step(c1.x, 0.965);
	} else if (c0.z < 0.5 && c0.w < 0.5 && c1.w > -0.5) {
		sl = (lft ? sleeve.z : sleeve.w) * step(0.535, c1.y) * step(c1.y, 0.93);
	}
	if (sl > 0.5) {
		float along = c0.z > 0.5 ? c1.x * arm_m : c1.y * limbs_m;
		float knit = 0.93 + 0.07 * sin(along * 2400.0) * sin((c0.y + c0.x * 0.19) * 2400.0);
		c = sleeve_col * knit;
		float cuff = c0.z > 0.5 ? min(c1.x - 0.16, 0.965 - c1.x) * arm_m : min(c1.y - 0.535, 0.93 - c1.y) * limbs_m;
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.008, 0.011, cuff));
		c = mix(c, trim_col, (1.0 - smoothstep(0.002, 0.0035, abs(c0.y + 0.012))) * 0.5);
		rough = 0.55;
		skinny = 0.0;
	}
	// munhequeira felpuda
	if (c0.z > 0.5 && c1.w < 0.5) {
		float ww = lft ? wrist.x : wrist.y;
		float wd = (0.955 - c1.x) * arm_m;
		if (ww > 0.0 && wd > 0.0 && wd < ww) {
			float terry = 0.86 + 0.14 * noise2(vec2(c1.x * arm_m, c0.y + c1.z) * 1500.0);
			c = wrist_col * terry;
			c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.006, min(wd, ww - wd)));
			rough = 0.95;
			skinny = 0.0;
		}
		// esparadrapo no punho: branco, com as voltas da fita
		if (tape.z > 0.5 && c1.x > 0.88) {
			float turn = 0.5 + 0.5 * sin((c1.x * arm_m + c0.y * 0.25) * 420.0);
			c = vec3(0.90, 0.89, 0.86) * (0.9 + 0.1 * turn);
			rough = 0.85;
			skinny = 0.0;
		}
	}
	if (tape.z > 0.5 && c1.w > 0.5 && c0.z > 0.5 && c1.x < 1.06) {
		c = vec3(0.90, 0.89, 0.86);
		rough = 0.85;
		skinny = 0.0;
	}
	// fita elástica colorida no joelho e faixa abaixo da patela
	if (c0.z < 0.5 && c0.w < 0.5 && c1.w > -0.5 && skinny > 0.5) {
		float kt = lft ? tape.x : tape.y;
		float side = abs(c0.x);
		if (kt > 0.5 && c1.y > 0.30 && c1.y < 0.66 && c0.y > -0.02) {
			float s1 = 1.0 - smoothstep(0.045, 0.052, abs(side - 0.60 - 0.5 * (c1.y - 0.48) * (c1.y - 0.48)));
			float s2 = 1.0 - smoothstep(0.045, 0.052, abs(side - 0.36 + 0.5 * (c1.y - 0.48) * (c1.y - 0.48)));
			float on = max(s1, s2 * step(0.36, c1.y));
			c = mix(c, tape_col * (0.9 + 0.1 * noise2(vec2(c1.y, side) * 900.0)), on);
			rough = mix(rough, 0.8, on);
		}
		if (tape.w > 0.5 && abs(c1.y - 0.555) < 0.018) {
			c = vec3(0.07, 0.07, 0.08);
			rough = 0.8;
			skinny = 0.0;
		}
	}
	// joelheira: canelado nas duas bocas, malha no meio e gomos costurados na almofada da frente
	if (joelheira > 0.0 && c0.z < 0.5 && c0.w < 0.5 && c1.w > -0.5 && c1.y > 0.396 && c1.y < 0.584) {
		float along = c1.y * limbs_m;
		float boca = min(c1.y - 0.396, 0.584 - c1.y) * limbs_m;
		float frente_j = smoothstep(0.000, 0.026, c0.y - eixo_perna.y);
		float foco = 1.0 - smoothstep(0.0006, 0.0024, fwidth(along));
		float knit = 0.94 + 0.06 * sin(along * 2300.0) * sin((c0.y + c0.x * 0.19) * 2300.0) * foco;
		float gomo_j = abs(fract(along * 38.0) - 0.5) * 2.0;
		float costura = (1.0 - smoothstep(0.04, 0.16, gomo_j)) * frente_j * gomo(c1.y, 0.487, 0.075);
		c = joelheira_col * knit;
		c *= 1.0 - 0.34 * costura;
		c *= 1.0 - 0.30 * (1.0 - smoothstep(0.009, 0.012, boca)) * (0.6 + 0.4 * sin(along * 1100.0) * foco);
		c = mix(c, vec3(0.75, 0.76, 0.78), 0.8 * frente_j * (1.0 - smoothstep(0.007, 0.009, length(vec2((abs(c0.x) - 0.48) * 0.19, (c1.y - 0.545) * limbs_m)))));
		rough = 0.86;
		skinny = 0.0;
	}
	// faixa de cabeça
	if (headband > 0.5 && c0.w > 0.6) {
		float hy = (c1.z - eye_t) * torso_m;
		if (hy > 0.046 && hy < 0.082) {
			c = headband_col * (0.88 + 0.12 * noise2(vec2(c0.x, c0.y * 5.0) * 260.0));
			c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.005, min(hy - 0.046, 0.082 - hy)));
			rough = 0.95;
			skinny = 0.0;
		}
	}
	glove_material(c, rough, skinny);
	// sulcos e volumes do corpo, poros e suor
	float cv = clamp(cav, -1.0, 1.0);
	if (skinny > 0.5) {
		vec3 fn = NORMAL;
		float lado = sign(dot(dFdx(VERTEX), cross(dFdy(VERTEX), fn)) + 1e-20);
		// peito, abdômen e costas vêm do corpo esculpido; quem é mais seco mostra mais
		float corpo_ = 1.0 - hw;
		NORMAL = relief(NORMAL, VERTEX, suv, vec3(rel.rg, 1.0), (1.0 + 0.9 * tensa + 0.10 * definicao * corpo_) * lado);
		// ventres e sulcos: em repouso já se lê a divisão dos músculos de um atleta; contraído, ela fecha
		// Em repouso a pele e a gordura arredondam a divisão; o ventre contraído a deixa nítida.
		// O mapa anatômico acompanha a própria distribuição do treino.
		// Coordenadas de repouso evitam que o relevo escorregue ao girar.
		float chest_weight = smoothstep(0.49, 0.79, c1.z);
		float front_weight = smoothstep(-0.056,0.049,c0.y);
		float trunk_detail = mix(lower_detail.z, mix(upper_detail.z,upper_detail.y,front_weight), chest_weight);
		float leg_detail = mix(lower_detail.x, lower_detail.y, smoothstep(0.40,0.61,c1.y));
		float local_detail = mix(trunk_detail, leg_detail, smoothstep(0.0,0.12,c1.y));
		local_detail = mix(local_detail, upper_detail.x, c0.z) * corpo_ * (1.0 - abs(c1.w));
		vec4 mus = texture(musculos, puv, (2.2 - 0.65 * local_detail) * (1.0 - tensa));
		float marca = definicao * (0.34 + 0.58 * tensa + 0.12 * esforco + local_detail * (0.15 + 0.09 * tensa)) * corpo_;
		NORMAL = relief(NORMAL, VERTEX, suv, vec3(mus.rg, 1.0), 2.0 * marca * lado);
		// poros e linhas finas: o mesmo tamanho no rosto e no corpo, que ocupam a textura em escalas diferentes
		vec4 fi = mix(texture(pele_fina, suv * 45.0), texture(pele_fina, suv * 23.0), hw);
		float poro = mix(0.59, 1.32, zona.b) * (1.0 + 0.31 * response_skin.y);
		float px = max(length(dFdx(VERTEX)), length(dFdy(VERTEX)));
		float irregular = 0.0;
		if (hw < 0.01 && px < 0.008 && abs(c1.w) < 0.2) {
			irregular = relevo_corpo(c, px);
		}
		// A pele esticada sobre o ventre muscular tem o poro mais
		// raso. Os sulcos adjacentes conservam a textura em repouso.
		float tension = smoothstep(0.04, 0.88, tensa) * corpo_;
		// O suor surge em ritmos diferentes. A umidade externa continua
		// independente de quem está em repouso ou já em esforço máximo.
		float perspiration = clamp(suor * (1.0 + 0.37 * response_skin.w) + 0.10 * response_skin.w * suor * (1.0 - suor), 0.0, 1.0);
		float up = (mat3(INV_VIEW_MATRIX) * fn).y;
		float rain_hit = stadium_rain * smoothstep(-0.24, 0.84, up);
		water = max(water, 0.85 * rain_hit);
		float plane = tension * smoothstep(0.26, 0.74, mus.a);
		// A microestrutura some antes de virar ruído nos planos gerais.
		float unresolved = smoothstep(0.00075, 0.004, px);
		poro *= (1.0 - 0.23 * plane) * (1.0 - 0.86 * unresolved) * (1.0 - 0.36 * water);
		float veia = mus.b * veias * (0.56 + 0.44 * max(esforco, 0.7 * tensa)) * corpo_ * (1.0 + 0.17 * local_detail * tension);
		if (veia > 0.004 && px < 0.006) {
			irregular += 0.0009 * veia * (1.0 - smoothstep(0.0025, 0.006, px));
			c *= mix(vec3(1.0), mix(vec3(0.84, 0.93, 0.97), vec3(0.87, 0.90, 0.92), claro), 0.62 * veia);
		}
		// A malha muda de silhueta. A normal acompanha a inclinação do volume.
		NORMAL = sobe(NORMAL, VERTEX, irregular + tensa * massa * (0.63 + 0.25 * derme.w));
		c *= 1.0 + vec3(0.057, -0.034, -0.058) * tension * max(esforco, 0.5 * carga.z);
		// As microgotas e os poros afetam mais a reflexão superficial.
		// Os sulcos têm um gradiente mais suave no vermelho, que
		// penetra mais fundo que o azul e o verde.
		under_skin = normalize(mix(fn, NORMAL, 0.68 - 0.27 * hw));
		NORMAL = relief(NORMAL, VERTEX, suv, vec3(fi.rg, 1.0), mix(0.95, 1.45, hw) * poro * lado);
		c *= 1.0 + (fi.b - 0.5) * 0.34 * poro;
		// Melanina em pequenas ilhas e vasos mais difusos, em escalas
		// distintas. As amostras acompanham a UV, sem ruído de tela.
		vec4 pigment = texture(pele_fina, suv * mix(7.1, 3.5, hw) + vec2(0.27, 0.61));
		float blood = (pigment.b - 0.5) * (0.22 + 0.14 * hw) * (1.0 + 0.23 * response_skin.z);
		float sunspot = (pigment.a - 0.5) * (0.16 + 0.08 * hw);
		c *= max(vec3(0.65), 1.0 + blood * vec3(0.28, -0.69, -0.91) + sunspot * vec3(0.68, 0.83, 1.02));
		// O subtom altera a relação entre pigmentos quentes e frios
		// mantendo a luminosidade do tom escolhido no editor.
		vec3 tint = vec3(0.094, 0.021, -0.14) * response_skin.x;
		vec3 light_weights = vec3(0.2126, 0.7152, 0.0722);
		c *= 1.0 + tint - dot(c * tint, light_weights) / max(0.004, dot(c, light_weights));
		// dobras guardam sombra quente; as saliências são mais claras
		float curva = clamp((rel.a - 0.5) * (2.0 + 0.4 * definicao * corpo_) + (mus.a - 0.5) * 1.15 * marca, -1.0, 1.0);
		c *= mix(vec3(1.0), vec3(0.62, 0.44, 0.38), clamp(-curva, 0.0, 1.0) * (0.75 - 0.21 * hw));
		c *= 1.0 + 0.16 * clamp(curva, 0.0, 1.0);
		c *= mix(vec3(0.70, 0.52, 0.47), vec3(1.0), mix(smoothstep(0.15, 0.85, rel.b), 1.0, 0.38 * hw));
		rough = mix(0.62, 0.40, zona.a) + (fi.a - 0.5) * mix(0.22, 0.34, hw) + hw * 0.09 * (noise2(suv * 620.0) - 0.5);
		rough += 0.022 * unresolved * (1.0 - water) - 0.036 * plane;
		if (body_hair > 0.01 && px < 0.0019 && hw < 0.01 && abs(c1.w) < 0.2) {
			limb_hair(c, rough, px, water);
		}
		float heat = 0.0;
		float brow_ridge = 0.0;
		float shield = 1.0;
		// Unhas acetinadas e sulcos junto à cutícula. A máscara é a da
		// própria mão ou pé e não atravessa luvas, meias nem o uniforme.
		if (abs(c1.w) > 0.35 && hw < 0.01) {
			vec2 pressure = c1.w > 0.0 ? pegada.xy : pegada.zw;
			pressure = max(pressure, c1.w > 0.0 ? mat_load.xy : mat_load.zw);
			float grip = lft ? pressure.x : pressure.y;
			float height = fingertips(c, rough, grip, px, curva, COLOR.g);
			if (px < 0.0030) {
				float plate = 1.0 - smoothstep(0.91, 1.12, length(nail_coords(suv, c1.w < 0.0)));
				height += skin_ridges(c, rough, grip, px, max(COLOR.g, plate));
			}
			if (c1.w > 0.0) {
				height += palm(c, grip, px);
			}
			NORMAL = sobe(NORMAL, VERTEX, height);
			shield *= 1.0 - 0.73 * COLOR.g;
		}
		if (hw > 0.0) {
			float hx = abs(c0.x) * face_dims.x;
			float dy = (c1.z - eye_t) * torso_m;
			float fr = smoothstep(0.0, 0.05, c0.y);
			vec2 cheek = vec2(hx - face_dims.y - 0.015, dy + 0.042) / 0.024;
			float blush = exp(-dot(cheek, cheek)) * fr;
			// Sombra da arcada e da pálpebra, transição quente na maçã.
			// Larguras em metros, presas à pele mesmo durante as expressões.
			vec2 socket = vec2((hx - face_dims.y) / 0.022, (dy - 0.003) / 0.013);
			float orbit = exp(-dot(socket, socket)) * hw * fr;
			c *= mix(vec3(1.0), vec3(0.935, 0.874, 0.843), orbit);
			c *= mix(vec3(1.0), vec3(1.02, 0.95, 0.945), blush * hw);
			rough = min(0.78, rough + 0.085 * orbit + 0.045 * blush);
			// A bochecha se eleva ao sorrir. A pálpebra inferior bloqueia
			// parte da luz e a região sob o olho recebe o reflexo da maçã.
			float smile = c0.x > 0.0 ? expr_c.x : expr_c.y;
			vec2 pad = vec2((hx - face_dims.y - 0.007) / 0.024, (dy + 0.022 - smile * 0.006) / 0.012);
			float malar = exp(-dot(pad, pad)) * hw * fr;
			float flush = clamp((esforco * 0.45 + suor * 0.59) * (1.0 + 0.43 * response_skin.z), 0.0, 1.20);
			c *= 1.0 + vec3(0.040,-0.046,-0.052) * flush * (malar + 0.57 * blush);
			vec2 lid = vec2((hx - face_dims.y) / 0.016, (dy + 0.008 - smile * 0.002) / 0.0038);
			float lash = exp(-dot(lid, lid)) * hw * fr;
			c *= (1.0 - 0.105 * lash) * (1.0 + (0.04 + 0.06 * smile) * malar);
			rough = mix(rough, 0.45, 0.38 * malar);
			// Reflexo alongado na zona T e pele mais fosca na têmpora.
			float bridge = risco(hx, 0.011) * risco(dy + 0.013, 0.037);
			float temple = smoothstep(0.040, 0.076, hx);
			rough = clamp(rough + hw * fr * (0.055 + 0.05 * temple - 0.031 * bridge + 0.05 * blood), 0.399, 0.78);
			// Sombra quente sob o arco da sobrancelha, bolsa lacrimal e narinas.
			vec2 arch = vec2((hx - face_dims.y) / 0.023, (dy - 0.007) / 0.009);
			vec2 ala = vec2((hx - 0.012) / 0.006, (dy + 0.045) / 0.0035);
			c *= 1.0 - hw * fr * (0.065 * exp(-dot(arch, arch)) + 0.19 * exp(-dot(ala, ala)));
			c *= mix(vec3(1.0), vec3(0.92, 0.86, 0.91), lash);
			vec2 chin = vec2(hx / 0.024, (dy + face_dims.z + 0.024 + 0.006 * expr_c.w) / 0.008);
			c *= 1.0 - 0.12 * exp(-dot(chin, chin)) * fr * hw;
			float nose = risco(hx, 0.017) * risco(dy + 0.040, 0.022) * fr;
			float ear = smoothstep(0.066, 0.080, hx) * (1.0 - smoothstep(0.03, 0.06, abs(dy + 0.012)));
			// A dobra nasolabial acompanha a elevação das maçãs.
			// Uma pequena sombra embaixo e relevo do lado iluminado.
			float bend = smoothstep(0.032, 0.072, -dy + 0.004 * smile);
			float seam = 0.014 + (0.015 + 0.005 * smile) * sqrt(bend);
			float extent = smoothstep(0.034, 0.045, -dy) * (1.0 - smoothstep(0.057, 0.075, -dy));
			float crease = extent * (0.05 + 0.28 * smile + 0.18 * vincos) *
					(risco(hx - seam, 0.0017) - 0.45 * risco(hx - seam - 0.0027, 0.0025));
			// A dobra inferior separa a pálpebra da maçã. A elevação
			// é maior no lado que inicia o sorriso. O esforço profundo
			// torna o sulco mais perceptível ao estreitar a abertura.
			float eye_dx = hx - face_dims.y;
			float lid_curve = dy + 0.0115 - 16.3 * eye_dx * eye_dx;
			float tension = clamp(0.54 * expr_a.w + 0.57 * smile + 0.31 * expr_d.w, 0.0, 1.0);
			float bag = risco(eye_dx + 0.001, 0.015) * (0.14 + 0.41 * vincos + 0.44 * tension + 0.11 * complexion.x);
			float trough = bag * (risco(lid_curve, 0.0012) - 0.52 * risco(lid_curve - 0.0026, 0.0022));
			float dimples = risco(hx - 0.032, 0.005) * risco(dy + face_dims.z - 0.004, 0.006);
			float clear = 1.0 - smoothstep(0.0008, 0.0026, px);
			float vi = (vinco(vec2(c0.x * face_dims.x, dy), hx) + crease + trough + 0.48 * dimples * smile) * fr * hw * clear;
			// A linha úmida da pálpebra é estreita e some no plano aberto.
			// No nariz e na testa o reflexo se fragmenta nos poros da pele.
			float waterline = risco(lid_curve - 0.004, 0.00135) * risco(eye_dx,0.011) * fr * hw * clear;
			float oil_zone = max(nose, max(0.85 * bridge, 0.72 * risco(hx,0.035) * smoothstep(0.016,0.038,dy)));
			float sheen = oil_zone * hw * fr * (0.64 + 0.30 * complexion.y + 0.32 * (fi.a - 0.5));
			rough = clamp(rough - 0.053 * sheen - 0.085 * waterline, 0.34, 0.80);
			c *= vec3(1.0) + vec3(0.032,-0.026,-0.016) * waterline;
			float philtrum = dy + face_dims.z;
			float phil_zone = risco(philtrum - 0.012, 0.006) * (1.0 - COLOR.r);
			vi += clear * hw * fr * phil_zone * (0.17 + 0.11 * complexion.z)
				* (risco(hx, 0.0023) - 0.51 * risco(hx - 0.0048,0.0021));
			// A coloração mais fria junto à órbita faz a transição para
			// as zonas de maior circulação nas maçãs e orelhas.
			c *= 1.0 + vec3(-0.13, -0.15, -0.05) * bag * risco(lid_curve, 0.005) * fr * hw;
			// Sob a pálpebra o rubor e a pigmentação se misturam
			// gradualmente. Quanto mais distinta a circulação,
			// mais quente fica a transição para a têmpora.
			float blush_zone = min(1.0, 0.65 * malar + 0.72 * blush);
			float pore_color = (ma - 0.5) + 0.42 * (hs - 0.5);
			c *= 1.0 + vec3(0.17, 0.27, 0.30) * pore_color * blush_zone;
			c *= 1.0 + vec3(0.044, -0.024, -0.030) * blush_zone * (0.45 + 0.55 * flush);
			c *= 1.0 + vec3(0.045, -0.072, -0.083) * (0.4 + 0.60 * flush) * (ear + nose + malar);
			c *= 1.0 - 0.058 * temple * fr * hw * (1.0 - smoothstep(0.010, 0.055, abs(dy)));
			// Suor mais concentrado na testa, no dorso do nariz e nas
			// têmporas. Sem gotas grandes atravessando pálpebras ou lábios.
			float forehead = smoothstep(0.012, 0.033, dy);
			heat = max(bridge, max(temple * 0.86, forehead)) * hw * fr;
			// As sobrancelhas retêm a transpiração e desviam os filetes
			// para as têmporas. A pele junto aos pelos fica úmida primeiro.
			brow_ridge = risco(dy - 0.023 + 11.0 * eye_dx * eye_dx, 0.008) * risco(eye_dx, 0.024) * hw * fr;
			heat = max(heat, 0.89 * brow_ridge);
			shield *= 1.0 - clamp(1.8 * orbit + lipm + 0.5 * ear + 0.59 * brow_ridge, 0.0, 1.0);
			if (cicatriz > 0.0) {
				// cicatriz: risco claro e liso na sobrancelha, na maçã ou no queixo
				float lx = cicatriz > 0.5 ? 1.0 : -1.0;
				float qual = fract(cicatriz * 7.0) * 3.0;
				vec2 em = qual < 1.0 ? vec2(0.040, 0.020) : (qual < 2.0 ? vec2(0.050, -0.040) : vec2(0.014, -0.098));
				vec2 sp = vec2(c0.x * face_dims.x * lx, dy) - em;
				float g = 0.5 + 1.8 * fract(cicatriz * 31.0);
				sp = mat2(vec2(cos(g), -sin(g)), vec2(sin(g), cos(g))) * sp;
				float cz = risco(sp.y + 0.0012 * sin(sp.x * 300.0), 0.0011) * (1.0 - smoothstep(0.006, 0.010, abs(sp.x))) * fr;
				c = mix(c, c * vec3(1.16, 1.02, 1.0) + 0.025, cz * 0.8);
				vi += cz * 0.5;
			}
			NORMAL = sobe(NORMAL, VERTEX, -0.00055 * vi);
			c *= mix(vec3(1.0), vec3(0.72, 0.56, 0.50), clamp(vi, 0.0, 1.0) * 0.55);
			// sardas, pintas e barba por fazer
			if (freckles > 0.0) {
				// Meça o arco da maçã do rosto, não sua projeção frontal.
				// A pinta mantém a largura mesmo no retrato de perfil.
				float azimuth = atan(c0.x * face_dims.x, max(c0.y,0.004));
				vec2 pt = vec2(azimuth * 0.089, dy);
				vec2 fp = pt + vec2(0.71, 0.89) * derme.x;
				float scatter = noise2(fp * 68.0);
				fp += vec2(noise2(fp * 128.0),noise2(fp.yx * 153.0)) * 0.0016;
				float flank = risco(dy + 0.024 + 1.9 * hx * hx, 0.015);
				float zone = max(0.7 * blush, max(0.89 * flank, bridge));
				zone = (zone + 0.23 * risco(dy - 0.039,0.022)) * fr * (1.0 - orbit);
				float spread = clamp((0.41 + 0.72 * freckles) * zone * (0.54 + 0.96 * scatter), 0.0, 0.88);
				float spots = speckle(fp, spread, px, 184.0);
				spots += 0.83 * speckle(fp.yx + 0.71, 0.77 * spread, px, 317.0);
				float mask = clamp((spots + scatter * 0.071 * zone) * (0.44 + 0.73 * freckles), 0.0, 0.96);
				c *= 1.0 - vec3(0.56,0.73,0.77) * mask * hw;
				rough += 0.043 * mask;
			}
			float sx = c0.x * face_dims.x;
			float mo = (1.0 - smoothstep(0.0012, 0.0022, length(vec2(sx - moles.x, dy - moles.y)))) + (1.0 - smoothstep(0.0009, 0.0017, length(vec2(sx - moles.z, dy - moles.w))));
			c = mix(c, c * vec3(0.30, 0.22, 0.18), clamp(mo, 0.0, 1.0) * fr * 0.85);
			if ((stubble > 0.0 || beard > 0.02) && COLOR.a > 0.01) {
				// Folículos alinhados ao maxilar. O detalhe se funde numa sombra
				// de barba contínua quando há mais de um pelo por pixel.
				vec2 grain = vec2(atan(c0.x * face_dims.x, max(0.001, c0.y)) * 0.088, dy) * vec2(1240.0, 825.0);
				float upper_lip = risco(dy + face_dims.z - 0.010, 0.009) * risco(hx, 0.025);
				grain.x += dy * sign(c0.x) * (250.0 + upper_lip * 370.0);
				grain.y *= mix(1.0, 0.43, smoothstep(0.06, 0.53, beard));
				float sn = noise2(grain);
				float visible = 1.0 - smoothstep(0.48, 1.45, length(fwidth(grain)));
				float shade = mix(0.22, smoothstep(0.51, 0.84, sn) * 0.76, visible);
				c = mix(c, min(c, beard_col * 0.6), COLOR.a * max(stubble, 0.67 * beard) * (0.09 + shade));
				rough = mix(rough, 0.7, COLOR.a * stubble * 0.6);
			}
			// O contraluz atravessa a cartilagem da orelha e a borda da narina.
			BACKLIGHT = vec3(0.42, 0.093, 0.043) * (ear + 0.17 * nose) * hw * mix(0.35, 1.0, claro);
		}
		// lábios: úmidos, com as ruguinhas verticais
		float lv = noise2(vec2(c0.x * face_dims.x * 1400.0, c1.z * torso_m * 90.0));
		// Sulcos curtos mais aparentes nos lábios relaxados. A tensão
		// do sorriso achata o relevo e alarga a região do reflexo.
		float line = smoothstep(0.42, 0.85, lv) * lipm * (1.0 - 0.61 * expr_d.y);
		float lip_detail = 1.0 - smoothstep(0.00023, 0.00086, px);
		c *= 1.0 - 0.14 * lipm * lv - 0.063 * lip_detail * line;
		NORMAL = sobe(NORMAL, VERTEX, -0.000092 * lip_detail * line);
		// A divisão entre os lábios acompanha a pele ao virar o rosto.
		float lip_y = (c1.z - eye_t) * torso_m + face_dims.z;
		float lower = 1.0 - smoothstep(-0.003, 0.002, lip_y);
		// A mucosa do vermelhão tem mais capilares. Nos cantos
		// o lábio de cima sombreia a passagem para a bochecha.
		float lip_side = smoothstep(0.013, 0.028, abs(c0.x) * face_dims.x);
		c *= 1.0 + lipm * (vec3(0.08, -0.15, -0.095) - 0.20 * lip_side);
		c *= 1.0 - 0.16 * lipm * (1.0 - lower);
		rough = mix(rough, mix(0.46, 0.35, lower) + 0.13 * lip_side, lipm * 0.85);
		// A película de água cobre o corpo. O suor se concentra nas
		// zonas oleosas e em áreas mais quentes, inclusive nas têmporas.
		float oil = clamp(0.28 + 0.67 * zona.a + 0.08 * hw + 0.23 * heat, 0.0, 1.0);
		// Mesmo descansada, a pele tem um pouco de óleo: sem ele o rosto parece de gesso sob os refletores.
		// A película chega em manchas e preenche primeiro as depressões.
		// O mapa fica ancorado ao corpo mesmo quando a câmera dá uma volta.
		float pools = smoothstep(0.16, 0.79, pigment.a * 0.58 + (1.0 - rel.a) * 0.42);
		float saturation = clamp(water + water * (1.0 - water) * (pools - 0.5) * 1.18, 0.0, 1.0);
		float film = max(max(saturation * 0.97, perspiration * oil), 0.17 * oil);
		c *= 1.0 - saturation * vec3(0.037, 0.049, 0.061);
		brilho = clamp(film * (0.97 + 0.21 * (pigment.b - 0.5)), 0.0, 1.0);
		// a película escorre dos pontos altos e junta nos poros: o brilho fica picotado, não de plástico
		float picota = smoothstep(0.25, 0.75, noise2(suv * 1450.0) * 0.6 + (1.0 - fi.b) * 0.4);
		picota = mix(picota, 0.5, smoothstep(0.00068, 0.0024, px));
		rough = mix(rough, mix(0.24, 0.31, corpo_), brilho * mix(mix(0.26, 0.60, picota), mix(0.46, 0.86, picota) * mix(0.8, 1.0, heat), hw));
		if (max(perspiration, water) > 0.05 && px < 0.0026) {
			// Coordenadas em metros no corpo em repouso. A gota não
			// desliza quando o quadro congela ou a câmera gira.
			// A projeção cilíndrica evita esticar as gotas nas têmporas,
			// na lateral do pescoço e nos contornos dos membros.
			float neck = smoothstep(0.92, 1.03, c1.z);
			float radius = mix(0.151, 0.073, neck);
			float around = atan(c0.x * face_dims.x, c0.y * mix(1.38, 1.0, neck));
			vec2 p = vec2(around * radius, c1.z * torso_m);
			if (c0.z > 0.46) {
				float angle = ink_angle(arm_axis_x, eixo_braco, c1.x);
				p = vec2(angle * 0.047, -c1.x * arm_m);
			} else if (c1.y > 0.035 && c1.z < 0.13) {
				float angle = ink_angle(leg_axis_x, eixo_perna, c1.y);
				p = vec2(angle * 0.071, -c1.y * limbs_m);
			}
			p += vec2(0.33, 0.82) * derme.x;
			// Retira só as contas deformadas em dobras ou costuras da projeção.
			// A película de água continua sobre toda a pele exposta.
			vec2 du = dFdx(p);
			vec2 dv = dFdy(p);
			float jacobian = du.x * dv.y - du.y * dv.x;
			float area = abs(jacobian);
			float distortion = area / max(1e-12, dot(du,du) + dot(dv,dv));
			float skin = shield * (1.0 - max(raiz, density)) * (1.0 - goela);
			skin *= smoothstep(0.08, 0.31, distortion);
			// A primeira transpiração amacia a pele antes de haver gotas
			// de tamanho suficiente para escorrer até a mandíbula.
			float sweat = smoothstep(0.027, 0.77, perspiration) * min(1.0, 0.15 + 0.92 * oil);
			// buço, testa, têmpora e dorso do nariz porejam primeiro; bochecha e queixo quase não têm gota
			vec2 buco = vec2(c0.x * face_dims.x / 0.020, ((c1.z - eye_t) * torso_m + face_dims.z - 0.011) / 0.006);
			float brota = mix(0.42, clamp(0.13 + 0.80 * heat + 0.75 * exp(-dot(buco, buco)), 0.0, 1.0), hw);
			float amount = max(max(0.93 * saturation, 0.87 * rain_hit), sweat * brota);
			vec2 fine = vec2(0.0);
			if (px < 0.00125) {
				fine = droplets(p, amount * 0.91, px) * (1.0 - smoothstep(0.00049, 0.00125, px));
			}
			// Na horizontal ou de cabeça para baixo, a gota deixa
			// de descer pelo mesmo sulco. A película fina permanece.
			float world_y = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
			// Transforme a gravidade para os dois eixos da pele. Uma projeção
			// só no eixo vertical fazia o escoamento mudar com a câmera.
			vec2 gravity = vec2(dFdx(world_y), dFdy(world_y));
			vec2 slope = vec2(dv.y * gravity.x - du.y * gravity.y, du.x * gravity.y - dv.x * gravity.x);
			slope *= sign(jacobian) / max(1e-12, area);
			float flow = clamp(slope.x - sign(c0.x) * brow_ridge, -1.0, 1.0);
			// Quando o braço sobe, a água percorre o membro no sentido
			// inverso. Na transição horizontal os filetes viram película.
			p.y *= sign(slope.y);
			float runoff = smoothstep(0.20, 0.85, abs(slope.y)) * (1.0 - smoothstep(0.0011, 0.0026, px));
			vec3 large = rivulet(p, max(saturation, smoothstep(0.19,0.89,sweat) * mix(0.58, 0.30 + 0.50 * heat, hw)), runoff, flow, px);
			float bead = max(fine.y, large.y) * skin;
			float track = large.z * skin;
			float drop_h = max(fine.x, large.x) * skin;
			NORMAL = sobe(NORMAL, VERTEX, drop_h);
			rough = mix(rough, 0.115, max(bead, track * 0.62));
			brilho = max(brilho, max(bead, track * 0.68));
			// A gota é água: deixa ver a pele, um pouco mais escura em cima e acesa embaixo, onde a luz se concentra depois
			// de atravessá-la. O brilho vem do reflexo, nunca de tinta branca.
			float cima = (mat3(INV_VIEW_MATRIX) * NORMAL).y - (mat3(INV_VIEW_MATRIX) * fn).y;
			c *= 1.0 - 0.10 * track - bead * (0.10 + 0.55 * clamp(cima, -0.32, 0.5));
		}
		c *= 1.0 - 0.10 * brilho;
		if (sand_amount > 0.001 && hw < 0.01) {
			float sand_h = beach_contact(c, rough, brilho, water, px);
			NORMAL = sobe(NORMAL, VERTEX, sand_h);
		}
	}
	if (goela > 0.0) {
		// por dentro da boca: mucosa escura e úmida
		c = mix(c, vec3(0.10, 0.022, 0.020), goela);
		rough = mix(rough, 0.45, goela);
	}
	rough = mix(rough, 0.95, max(raiz, density));
	viva = skinny * (1.0 - goela) * (1.0 - max(raiz, density));
	// Pele de verdade, medida com espectrômetro, é bem menos saturada que a tinta: o vermelho vem do espalhamento, não da cor.
	float lm = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(c, mix(vec3(lm), c, 0.90) * vec3(1.0, 0.995, 0.99), viva);
	// A pele mais clara medida devolve uns 55% da luz: acima disso o rosto estoura e perde o relevo.
	c *= 1.0 - 0.17 * viva * smoothstep(0.34, 0.62, lm);
	ALBEDO = c;
	// Alarga os reflexos menores que um pixel em vez de deixar pontos
	// brancos piscando quando a câmera se afasta.
	vec3 nx = dFdx(NORMAL);
	vec3 ny = dFdy(NORMAL);
	float variance = min(0.10, 0.18 * (dot(nx, nx) + dot(ny, ny)));
	ROUGHNESS = sqrt(min(1.0, rough * rough + variance));
	SPECULAR = mix(0.4, 0.42, skinny) * (1.0 - 0.8 * goela) * (1.0 - 0.9 * raiz);
	// O espalhamento segue a derme. Não amoleça a boca, as
	// tatuagens de raiz, os pelos ou a borda dos acessórios.
	SSS_STRENGTH = mix(0.105, 0.16, claro) * viva * (1.0 + 0.23 * hw - 0.51 * lipm);
	AO = mix(1.0, smoothstep(0.0, 0.9, rel.b), skinny * (1.0 - 0.24 * hw)) * (1.0 - 0.92 * goela);
	float near = max(max(ct, cb), -1.0);
	float edge = smoothstep(-0.016, 0.0, near) * skinny;
	ALBEDO *= 1.0 - 0.38 * edge * edge;
	AO *= 1.0 - 0.5 * edge;
	AO_LIGHT_AFFECT = mix(0.45, 0.25, viva);
}

// Luz na pele: a sombra começa avermelhada, porque o sangue espalha a luz, e o brilho tem duas camadas (pele e película oleosa).
float ggx(float nh, float a) {
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (PI * d * d);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 w = vec3(0.183, 0.111, 0.085) * viva;
	vec3 lambert = mix(vec3(nl), vec3(dot(under_skin, LIGHT)), vec3(0.72, 0.49, 0.34) * viva);
	vec3 dif = clamp((lambert + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);
	vec3 som = mix(vec3(ATTENUATION), vec3(pow(ATTENUATION, 0.80), ATTENUATION, ATTENUATION), viva);
	DIFFUSE_LIGHT += (dif * som + BACKLIGHT * clamp(-nl, 0.0, 1.0) * ATTENUATION) * LIGHT_COLOR / PI;
	if (nl > 0.0) {
		vec3 h = normalize(VIEW + LIGHT);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float nv = max(dot(NORMAL, VIEW), 0.05);
		float f = 0.028 + 0.972 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
		float a = max(ROUGHNESS * ROUGHNESS, 0.032);
		float k = a * 0.5;
		float vis = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
		float d = mix(ggx(nh, a), ggx(nh, max(0.031, a * 0.48)), 0.095 * viva + 0.23 * brilho);
		SPECULAR_LIGHT += d * vis * f * nl * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
