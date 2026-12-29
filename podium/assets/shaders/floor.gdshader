shader_type spatial;
global uniform float stadium_rain;
render_mode cull_disabled;
#include "toon.gdshaderinc"
// Pisos (a grama, 2 e 9, vem de grama.gdshaderinc): 0 liso, 1 tartan, 2 grama listrada, 3 madeira de quadra, 4 areia, 5 concreto,
// 6 terra, 7 tatame, 8 piso sintético (lona), 9 grama alta, 10 quadra dura (acrílico com areia), 11 asfalto.
// "relevo": R, G normal; A altura ou cor fina; B variação de aspereza (só nos mapas novos mat_*, com rel_r > 0).
#include "grama.gdshaderinc"
#include "salao.gdshaderinc"
uniform sampler2D relevo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rel_m = 1.0;       // metros por repetição
uniform float rel_k = 0.0;       // força
uniform float rel_a = 0.0;       // quanto a altura escurece
uniform bool photo = false;
uniform float rel_r = 0.0;       // quanto o canal B mexe na aspereza (mapas mat_*)
uniform sampler2D cor_foto : filter_linear_mipmap_anisotropic, repeat_enable;     // cor da foto sobre a média dela (pack_cor.py)
uniform float cor_m = 2.0;       // metros por repetição
uniform float cor_k = 0.0;       // força, 0 a 1
uniform float verniz = 0.0;      // madeira (3): assoalho de arena recém-encerado, reflete a cena quase como espelho (0 a 1)
uniform float brilho = 0.0;      // lona (8): manta esportiva nova sob refletor, reflexo largo e baixo (0 a 1)
uniform float rastelo = 0.0;     // areia (4): sulcos de rastelo, 0 a 1
uniform float pisada = 0.0;      // areia (4): faixa pública pisoteada, com covas de pé (0 a 1)
uniform float nivel_mar = -1e9;   // areia (4): altura da água; logo acima dela a areia fica molhada e espelha
uniform int park = 0;
varying vec3 wp;
uniform int num_supports = 0;
uniform vec4 supports[10];
uniform vec2 support_axis[10];
varying float compression;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 4) {
		// Ondulações largas nas faixas costeiras de cenário.
		float dune = 0.031 * sin(wp.x * 0.17 + wp.z * 0.43) + 0.024 * sin(wp.z * 0.32 - wp.x * 0.12);
		wp.y += dune;
		VERTEX.y += dune;
	}
	float h = 0.0;
	vec2 gradient = vec2(0.0);
	for (int i=0;i<num_supports;i++) {
		vec4 pad = supports[i];
		vec2 d = (wp.xz-pad.xy)/pad.z;
		vec2 axis = support_axis[i];
		float across = dot(axis, d);
		float q = max(0.0,1.0-dot(d,d)-across*across);
		float depth = q*q*pad.w;
		if(depth>h){
			h = depth;
			gradient = (d + axis * across)*4.0*q*pad.w/pad.z;
		}
	}
	compression = h;
	VERTEX.y -= h;
	NORMAL = normalize(NORMAL-vec3(gradient.x,0.0,gradient.y));
}
void fragment() {
	vec2 p = wp.xz;
	if (p.x > furo.x && p.x < furo.z && p.y > furo.y && p.y < furo.w) {
		discard;
	}
	float px = length(fwidth(p));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float near = clamp(1.4 - px * 60.0, 0.0, 1.0);
	float mid = clamp(1.4 - px * 6.0, 0.0, 1.0);
	vec3 c = col;
	float r = 0.9;
	float sp = 0.25;
	if (kind == 1) {
		c = mix(col, col2, 0.25 * fb(p * 0.35));
		float gr = (n(p * 110.0) - 0.5) * 0.6 * resolved_detail(px, 110.0);
		gr += (n(p * 230.0) - 0.5) * 0.4 * resolved_detail(px, 230.0);
		c *= 1.0 + gr * 0.45;
		c *= 0.90 + 0.20 * fb(p * vec2(0.9, 0.25));
		// remendos e manchas de umidade, largos e de borda mole
		c *= 1.0 - 0.10 * smoothstep(0.52, 0.72, fb(p * 0.22 + 17.0)) * mid;
		// grânulos de cores um pouco diferentes e faixas gastas (mais claras e lisas) no sentido da corrida
		c *= 1.0 + (h(floor(p * 420.0)) - 0.5) * 0.22 * resolved_detail(px, 420.0);
		vec2 qd = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
		float wr = smoothstep(0.5, 0.85, fb(qd * vec2(0.05, 1.3) + 3.0));
		c = mix(c, c * 1.14 + 0.02, 0.5 * wr * mid);
		r = 0.84 - 0.14 * wr;
		sp = 0.32;
	} else if (kind == 2 || kind == 9) {
		// gramado: de perto as lâminas 3D (cascas) cobrem o piso, que escurece como a terra entre os tufos
		// Parallaxe curta na base dos tufos. A marcação do campo não se desloca.
		vec3 sight = normalize(CAMERA_POSITION_WORLD-wp);
		float root = 0.0;
		if (px < 1.25 / 41.0) {
			root = (n(p * 97.0) - 0.5) * 0.47 * resolved_detail(px, 97.0);
			root += (n(p * 41.0) - 0.5) * 0.53 * resolved_detail(px, 41.0);
		}
		// A paralaxe desloca só os tufos, não o eixo da faixa de corte.
		float stp = turf_stripe(p);
		p -= sight.xz * root * min(0.016, alt) / max(0.4, sight.y);
		float wear = turf_wear(p);
		float blade = resolved_detail(px, kind == 2 ? 140.0 : 70.0);
		c = turf_col(p, stp, wear, blade, resolved_detail(px, 14.0), px) * turf_lean(p, stp, CAMERA_POSITION_WORLD.xz);
		if (alt > 0.0) { c *= mix(1.0, 0.6, turf_vis(px, cel) * (1.0 - 0.7 * wear)); }
		c *= 1.0 + 0.19 * root;
		r = kind == 2 ? 0.86 : 0.9;
		sp = kind == 2 ? 0.18 : 0.25;
		// O rolo inclina a relva também onde só se vê o piso. Marcas
		// paralelas das rodas de borracha seguem a direção do corte.
		if (kind == 2 && corte != 2) {
			float across = dot(wp.xz, dir);
			float stride = 5.25 * scale / 3.0;
			float footprint = max(0.0001, fwidth(across));
			float wheel = seam_coverage(across, stride, 0.075, footprint);
			float track = (wheel - 0.075 / stride) * (1.0 - wear);
			float lean = (stp - 0.5) * (0.13 - 0.05 * wear + 0.09 * track);
			NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(dir.x, 0.0, dir.y) * lean);
			c *= 1.0 - 0.065 * track;
			r -= 0.11 * track;
			sp += 0.08 * track;
		}
	} else if (kind == 3) {
		// taco de ginásio: réguas de 57 mm emendadas de topo, veio por régua, verniz
		vec2 q = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
		float bw = 0.057;
		// A régua pode ocupar uma fração de pixel na TV. O desnível
		// que não se resolve individualmente alarga o reflexo no verniz.
		vec2 footprint = max(fwidth(q), vec2(0.00001));
		float boards = resolved_detail(footprint.y, 1.0 / bw);
		float grain = mid * boards;
		float row = floor(q.y / bw);
		float off = h(vec2(row, 3.0)) * 2.0;
		float lx = (q.x + off) / 1.5;
		float plank = floor(lx);
		float tone = h(vec2(row, plank));
		// Amostragem contínua dentro de cada régua. O deslocamento
		// aleatório não pode participar do cálculo do nível de mip.
		vec2 tile = q * (photo ? vec2(0.48, 0.78) : vec2(1.25, 2.5));
		vec2 coord = tile + vec2(tone * 7.3, h(vec2(plank, row + 9.0)) * 5.0);
		if (photo) {
			float source_row = floor(16.0 * h(vec2(plank + 1.0, row)));
			coord.y = (source_row + 0.16 + 0.68 * fract(q.y / bw)) / 16.0;
		}
		vec4 g = textureGrad(relevo, coord, dFdx(tile), dFdy(tile));
		float bundle = h(vec2(floor(row / 5.0), floor(q.x / 3.0) + 2.0));
		float color_mix = 0.46 + 0.62 * (tone - 0.5) * boards + 0.30 * (bundle - 0.5) * mid;
		c = mix(col, col2, color_mix);
		c *= 1.0 + (g.a - 0.5) * (photo ? 0.66 : 0.42) * grain;
		float seam = seam_coverage(q.y, bw, 0.0020, footprint.y);
		float seamx = seam_coverage(q.x + off, 1.5, 0.0024, footprint.x) * boards;
		float jn = max(seam, seamx);
		c *= 1.0 - 0.42 * jn;
		r = 0.19 + 0.09 * fb(p * 1.1) + 0.04 * (tone - 0.5) * boards + (g.b - 0.5) * 0.07 * grain + 0.25 * jn;
		sp = 0.62;
		// veio no relevo e cada régua um nada torta: o reflexo das luzes quebra de régua em régua
		vec2 gn = (g.xy * 2.0 - 1.0) * 0.10 * near + (vec2(h(vec2(row, plank + 5.0)), h(vec2(row + 7.0, plank))) - 0.5) * 0.016 * grain;
		vec3 wn = gn.x * vec3(dir.x, 0.0, dir.y) + gn.y * vec3(-dir.y, 0.0, dir.x);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		// marcas de uso: riscos escuros de sola, curtos e em qualquer direção, e manchas onde o verniz ficou fosco
		vec2 cl = floor(p / 0.9);
		float ang = h(cl) * 6.283;
		vec2 lp = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * (fract(p / 0.9) - 0.5 - (vec2(h(cl + 3.7), h(cl + 8.1)) - 0.5) * 0.5);
		float risco = stroke_coverage(lp.y + lp.x * lp.x * 0.8, 0.016, max(px / 0.9, 0.008)) * (1.0 - smoothstep(0.10, 0.22, abs(lp.x))) * step(0.45, h(cl + 21.0));
		c *= 1.0 - 0.30 * risco * mid;
		float fosco = smoothstep(0.52, 0.75, fb(p * 0.45 + 17.0));
		r += 0.10 * fosco + 0.2 * risco;
		// Verniz polido pelo tráfego. As áreas sob a cesta e nos giros
		// têm reflexos mais largos do que as faixas externas.
		float traffic = 1.0-smoothstep(1.1,4.8,length(vec2(p.x,abs(p.y)-11.2)));
		float wear = smoothstep(0.28,0.74,fb(p*vec2(0.71,0.34)+2.75));
		r += (0.026+traffic*0.090)*wear;
		c *= 1.0-0.048*wear*traffic;
		// Poliuretano sobre madeira é um dielétrico. A reflexão
		// incolor pertence à película externa e não ao pigmento.
		r = max(0.15, r * (1.0 - 0.30 * verniz)) + 0.028 * (1.0 - boards);
		sp = mix(sp, 0.54, verniz);
		CLEARCOAT = (0.12 + 0.56 * verniz) * (1.0 - jn);
		CLEARCOAT_ROUGHNESS = clamp(r + (g.b - 0.5) * 0.12 * grain + 0.04 * traffic, 0.14, 0.56);
	} else if (kind == 4) {
		c = mix(col, col2, fb(p * 1.3) * 0.6);
		// grãos de tipos diferentes (claros, rosados, escuros) e manchas mais úmidas
		float gt = h(floor(p * 260.0) + 17.0);
		float grains = resolved_detail(px, 260.0);
		c *= mix(vec3(1.0), gt < 0.08 ? vec3(0.45, 0.38, 0.30) : gt < 0.18 ? vec3(1.04, 0.88, 0.78) : vec3(1.0), grains);
		c *= 1.0 + (h(floor(p * 260.0)) - 0.5) * 0.25 * grains;
		c *= 1.0 - 0.14 * smoothstep(0.55, 0.8, fb(p * 0.5 + 23.0));
		float rp = n(p * 5.0) - n(p * 5.0 + vec2(0.12, 0.1));
		c *= 1.0 + rp * 0.5 * mid;
		if (rastelo > 0.0) {
			// areia penteada com rastelo: sulcos paralelos que ondulam um pouco, com sombra de um lado
			float u = dot(p, vec2(dir.y, dir.x)) / 0.055 + 1.6 * n(p * 0.9) + 0.4 * n(p * 4.0);
			float sulco = sin(u * 6.283);
			float rake = rastelo * (1.0 - smoothstep(0.20, 0.65, fwidth(u)));
			c *= 1.0 + 0.16 * sulco * rake;
			c *= 1.0 - 0.08 * (1.0 - smoothstep(-0.8, 0.3, sulco)) * rake;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(dir.y, 0.0, dir.x, 0.0)).xyz * cos(u * 6.283) * 0.35 * rake);
		}
		r = 1.0;
		float fofa = 1.0;
		if (nivel_mar > -1e8) {
			// faixa molhada pela última onda, com a borda recortada, e a areia socada logo acima
			float seco = wp.y - nivel_mar + 0.055 * (fb(vec2(p.x * 0.11, p.y * 0.30)) - 0.5) + 0.02 * sin(p.x * 0.37);
			float molha = 1.0 - smoothstep(0.10, 0.20, seco);
			float soca = 1.0 - smoothstep(0.18, 0.42, seco);
			fofa = 1.0 - soca;
			c *= mix(vec3(1.0), vec3(0.86, 0.83, 0.80), soca);
			c *= mix(vec3(1.0), vec3(0.56, 0.52, 0.50), molha);
			r = mix(1.0, 0.16, molha * molha);
			sp = mix(sp, 0.45, molha);
			// alga e concha deixadas na linha da maré
			float linha = 1.0 - smoothstep(0.008, 0.030, abs(seco - 0.215));
			c *= 1.0 - 0.45 * linha * smoothstep(0.50, 0.72, fb(p * 1.9 + 5.0));
		}
		if (pisada > 0.0) {
			// covas de um palmo que se sobrepõem: relevo pela diferença do ruído em dois tamanhos
			float kp = pisada * fofa * (1.0 - smoothstep(0.10, 0.45, px));
			if (kp > 0.01) {
				vec2 e = vec2(0.05, 0.0);
				float a0 = n(p * 2.7) + 0.55 * n(p * 5.9 + 3.0);
				float ax = n((p + e.xy) * 2.7) + 0.55 * n((p + e.xy) * 5.9 + 3.0);
				float az = n((p + e.yx) * 2.7) + 0.55 * n((p + e.yx) * 5.9 + 3.0);
				vec2 inc = vec2(a0 - ax, a0 - az) / 0.05 * 0.16 * kp;
				NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(inc.x, 0.0, inc.y, 0.0)).xyz);
				c *= 1.0 - 0.16 * kp * smoothstep(0.85, 0.35, a0);
			}
			c *= 0.93 + 0.14 * fb(p * 0.045 + 2.0);
		}
	} else if (kind == 5) {
		c = mix(col, col2, fb(p * 0.8) * 0.6);
		vec2 g = abs(fract(p / (3.0 * scale)) - 0.5);
		float w2 = fwidth(p.x / (3.0 * scale)) + 0.002;
		float jn = max(smoothstep(0.5 - w2 * 2.0, 0.5, g.x), smoothstep(0.5 - w2 * 2.0, 0.5, g.y));
		c *= 1.0 - 0.30 * jn;
		c *= 1.0 + (n(p * 40.0) - 0.5) * 0.18 * near;
		c *= 0.88 + 0.22 * fb(p * 0.23 + 8.0);
		// manchas de água e óleo, escorridos claros junto das juntas
		float man = smoothstep(0.62, 0.85, fb(p * 0.5 + 21.0));
		c *= 1.0 - 0.16 * man;
		r = 0.80 - 0.18 * man + 0.1 * jn;
		if (park != 0) {
			// Pintura esportiva na transição. As faixas seguem a altura
			// do coping e o concreto preserva as marcas duplas das rodas.
			float cap = park==2 ? 2.10 : (park==3 ? 2.50 : (p.y<0.0 ? 2.80 : 1.90));
			float depth = cap - wp.y;
			float worn = 0.60 + 0.39*smoothstep(0.2,0.5,fb(p*14.0)+0.12*man);
			float stripe = 1.0-smoothstep(0.019,0.036,abs(depth-0.32));
			float lip = 1.0-smoothstep(0.18,0.22,depth);
			float along = (abs(p.x)>8.0 && abs(p.y)<11.0 ? p.y : p.x)+0.58*depth;
			vec3 ink = mix(vec3(0.015,0.072,0.16),vec3(0.014,0.50,0.54),step(0.72,fract(along*0.71)));
			c = mix(c,ink,worn*lip);
			c = mix(c,vec3(0.94,0.39,0.065),worn*stripe);
			if (park==1) {
				float stairs = step(abs(p.x),3.08)*step(-4.1,p.y)*step(p.y,-1.12);
				float edge = 1.0-smoothstep(0.065,0.094,abs(abs(p.x)-2.24));
				c = mix(c,ink,worn*edge*stairs);
			}
			vec2 curve = vec2(p.x+0.43*sin(p.y*0.49),p.y+0.62*sin(p.x*0.57));
			float trail = abs(fract(curve.x*0.47+curve.y*0.31)-0.5);
			float marks = (1.0-smoothstep(0.004,0.018,abs(trail-0.032)))*smoothstep(0.48,0.68,fb(p*0.92));
			float buff = smoothstep(0.28,0.75,fb(curve*0.38+2.1));
			c *= 1.0-0.24*marks*mid-0.08*buff;
			r = clamp(r-0.21*buff-0.09*lip,0.34,0.9);
		}
	} else if (kind == 6) {
		c = mix(col, col2, fb(p * 0.7));
		c *= 1.0 + (n(p * 30.0) - 0.5) * 0.35 * resolved_detail(px, 30.0);
		c *= 1.0 + (h(floor(p * 300.0)) - 0.5) * 0.18 * resolved_detail(px, 300.0);
		// riscos da vassoura e marcas de pisada mais escuras (terra úmida)
		vec2 qd = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
		c *= 0.95 + 0.10 * fb(qd * vec2(0.4, 6.0));
		c *= 1.0 - 0.12 * smoothstep(0.6, 0.85, fb(p * 1.3 + 40.0)) * mid;
		r = 1.0;
	} else if (kind == 7) {
		// tatame: placas de vinil com emenda em sulco, cada uma de um tom, esfregado onde mais se luta
		vec2 g = p / (1.0 * scale);
		vec2 f = abs(fract(g) - 0.5);
		float w3 = fwidth(g.x) + 0.004;
		float jn = max(smoothstep(0.5 - w3, 0.5, f.x), smoothstep(0.5 - w3, 0.5, f.y));
		c = mix(col, col2, h(floor(g) + 3.0) * 0.6) * (0.97 + 0.06 * h(floor(g)));
		c *= 1.0 - 0.28 * jn;
		c *= 1.0 + (n(p * vec2(300.0, 90.0)) - 0.5) * 0.10 * resolved_detail(px, 300.0);
		float esf = smoothstep(0.5, 0.8, fb(p * 0.7 + 13.0));
		c = mix(c, c * 1.07 + 0.012, 0.5 * esf * mid);
		r = 0.72 - 0.12 * esf + 0.15 * jn;
		sp = 0.35;
		// a borda de cada placa é um nada arredondada
		vec2 e = smoothstep(0.46, 0.5, f) * sign(fract(g) - 0.5) * near;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(e.x * 0.5, 0.0, e.y * 0.5, 0.0)).xyz);
	} else if (kind == 8) {
		c = mix(col, col2, fb(p * 0.9) * 0.35);
		c *= 0.95 + 0.07 * (0.5 + (n(p * 220.0) - 0.5) * resolved_detail(px, 220.0)) * near;
		c *= 0.93 + 0.10 * fb(p * vec2(2.2, 0.7) + 2.0);
		r = mix(0.44 + 0.16 * fb(p * 0.8), 0.20 + 0.10 * fb(p * 0.8), brilho);
		sp = mix(0.4, 0.55, brilho);
		// emendas soldadas das mantas, a cada 1,5 m
		float mq = dot(p, vec2(-dir.y, dir.x)) / 1.5;
		float mw = fwidth(mq);
		float em = seam_coverage(mq, 1.0, 0.003, mw);
		c *= 1.0 - 0.16 * em;
		r += 0.2 * em;
		// piso sintético: riscos claros de tênis e pó (magnésio, areia fina) nas áreas mais pisadas
		vec2 cl = floor(p / 1.1);
		float ang = h(cl) * 6.283;
		vec2 lp = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * (fract(p / 1.1) - 0.5 - (vec2(h(cl + 3.7), h(cl + 8.1)) - 0.5) * 0.5);
		float risco = (1.0 - smoothstep(0.003, 0.010, abs(lp.y + lp.x * lp.x))) * (1.0 - smoothstep(0.08, 0.2, abs(lp.x))) * step(0.5, h(cl + 21.0));
		c = mix(c, c * 1.25 + 0.04, 0.45 * risco * mid);
		c = mix(c, c * 1.08 + 0.02, 0.35 * smoothstep(0.55, 0.8, fb(p * 0.55 + 31.0)) * mid);
	} else if (kind == 10) {
		// quadra dura: acrílico com areia fina; marcas do rodo, de bola e de sola
		c = mix(col, col2, 0.3 * fb(p * 0.35));
		c *= 0.95 + 0.10 * fb(p * vec2(1.9, 0.28));
		c *= 1.0 + (h(floor(p * 500.0)) - 0.5) * 0.10 * resolved_detail(px, 500.0);
		vec2 cl = floor(p / 1.3);
		vec2 lp = fract(p / 1.3) - 0.5 - (vec2(h(cl + 3.7), h(cl + 8.1)) - 0.5) * 0.6;
		float bola = (1.0 - smoothstep(0.02, 0.05, length(lp * vec2(1.0, 2.2)))) * step(0.55, h(cl + 21.0));
		c = mix(c, c * 1.18 + 0.03, 0.30 * bola * mid);
		float gasto2 = smoothstep(0.55, 0.85, fb(p * 0.4 + 31.0));
		c = mix(c, c * 1.06 + 0.01, 0.4 * gasto2 * mid);
		r = 0.66 - 0.10 * gasto2;
		sp = 0.3;
	} else if (kind == 11) {
		// asfalto: betume com brita, remendos, trincas e manchas de óleo
		c = mix(col, col2, fb(p * 0.5) * 0.7);
		c *= 0.90 + 0.2 * fb(p * vec2(0.15, 1.1) + 5.0);
		c *= 1.0 + (h(floor(p * 180.0)) - 0.5) * 0.30 * resolved_detail(px, 180.0);
		float tr = abs(n(p * 0.45 + 3.0) - 0.5 + 0.08 * n(p * 3.0));
		float trinca = (1.0 - smoothstep(0.0, 0.006 + px * 0.4, tr)) * smoothstep(0.45, 0.7, fb(p * 0.12 + 9.0));
		c *= 1.0 - 0.55 * trinca * mid;
		float oleo = smoothstep(0.72, 0.9, fb(p * 0.6 + 50.0));
		c *= 1.0 - 0.35 * oleo;
		r = 0.88 - 0.35 * oleo;
		sp = 0.3;
	}
	if (cor_k > 0.0) {
		// duas amostras giradas e uma larga: a foto não se repete à vista, e a mancha grande segura o chão visto de longe
		vec3 a1 = texture(cor_foto, p / cor_m).rgb;
		vec3 a2 = texture(cor_foto, mat2(vec2(0.62, 0.785), vec2(-0.785, 0.62)) * p / (cor_m * 1.31) + 0.43).rgb;
		vec3 a3 = texture(cor_foto, mat2(vec2(0.88, -0.475), vec2(0.475, 0.88)) * p / (cor_m * 7.3) + 0.17).rgb;
		vec3 perto_c = 2.5 * pow(mix(a1, a2, smoothstep(0.38, 0.62, n(p / cor_m * 0.8 + 11.0))), vec3(2.2));
		vec3 longe_c = 2.5 * pow(a3, vec3(2.2));
		c *= mix(vec3(1.0), perto_c, cor_k) * mix(vec3(1.0), longe_c, cor_k * 0.55);
	}
	if (rel_k > 0.0 && kind != 3) {
		vec2 u1 = p / rel_m;
		vec2 u2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (rel_m * 1.73) + 0.37;
		vec4 t1 = texture(relevo, u1);
		vec4 t2 = texture(relevo, u2);
		float bl2 = smoothstep(0.35, 0.65, n(p / rel_m * 0.7 + 5.0));
		// Girar também a normal da segunda amostra para o referencial da primeira.
		t2.xy = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * (t2.xy - 0.5) + 0.5;
		vec4 t = mix(t1, t2, bl2);
		if (photo && kind == 5) {
			c *= 1.0 + 0.42 * (t.a - 0.5);
			r = mix(r, t.b, 0.46);
		}
		c *= mix(1.0, 0.55 + 0.9 * t.a, rel_a);
		r = clamp(r + (t.b - 0.5) * 2.0 * rel_r, 0.05, 1.0);
		vec2 q = (t.xy * 2.0 - 1.0) * rel_k;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(q.x, 0.0, -q.y, 0.0)).xyz);
	}
	// Microtextura de borracha, acrílico e verniz. A área de contato
	// da sola deixa uma marca curva interrompida pelas ranhuras do tênis.
	if (kind == 1 || kind == 3 || kind == 5 || kind == 8 || kind == 10) {
		vec2 tile = floor(p/1.9);
		vec2 local = fract(p/1.9)-0.5;
		float angle = h(tile+1.0)*TAU;
		vec2 l = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) * local;
		l += (vec2(h(tile+0.6),h(tile-0.3))-0.5)*0.43;
		float tread = 0.6 + 0.4*smoothstep(0.2,0.6,fract((l.x+abs(l.y)*0.54)*95.0))*near;
		float arc = abs(length(l+vec2(0.0,0.115))-0.115);
		float skid = (1.0-smoothstep(0.004,0.021+px,arc))*(1.0-smoothstep(0.03,0.094,abs(l.x)))*step(-0.13,l.y);
		skid *= mid * tread * smoothstep(0.38,0.83,h(tile));
		c *= 1.0 - skid * 0.21;
		float roughness = n(p*vec2(217.0,179.0))-0.5;
		float micro = resolved_detail(px, 217.0);
		float pits = smoothstep(0.30,0.46,roughness)*micro;
		if (kind == 1) {
			c *= 1.0 - pits * 0.40;
			r += 0.18*pits;
		}
		r += 0.16*skid + 0.10*roughness*micro;
		vec2 relief = vec2(roughness*micro,(n(p.yx*127.0)-0.5)*resolved_detail(px,127.0)) * (kind==3 ? 0.036 : 0.22);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX*vec4(relief.x,0.0,relief.y,0.0)).xyz);
	}
	if (stadium_rain > 0.0 && (kind==2 || kind==8 || kind==9)) {
		float low = smoothstep(0.50,0.76,fb(p*vec2(0.64,0.31)));
		// A água se acumula entre as folhas e nos sulcos de maior
		// tráfego. Alargar o reflexo quando a lâmina se torna subpixel.
		float water = stadium_rain * (0.52 + 0.48*low);
		float diffuse = kind == 2 ? smoothstep(0.012, 0.19, px) : 0.0;
		c *= 1.0 - 0.25*water;
		r = mix(r, 0.13 + diffuse * 0.15,water);
		sp = mix(sp, 0.69,water);
		CLEARCOAT = water*0.55;
		CLEARCOAT_ROUGHNESS = 0.21 + diffuse * 0.15;
		if (near > 0.0 && low>0.0) {
			vec2 local = fract(p*5.8)-0.5;
			float age = fract(TIME*2.4+h(floor(p*5.8)));
			float wave = sin((length(local)-age*0.4)*36.0)*(1.0-smoothstep(0.0,0.13,abs(length(local)-age*0.4)));
			vec2 ripple = wave * local * water * low * near * (1.0-age);
			NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(ripple.x,0.0,ripple.y,0.0)).xyz);
		}
	}
	if (stadium_rain > 0.0 && (kind == 1 || kind == 5 || kind == 11 || kind == 6 || kind == 4 || kind == 10)) {
		// cada piso bebe a água do seu jeito: o asfalto e a borracha espelham, a terra e a areia só escurecem
		float bebe = kind == 4 ? 1.0 : (kind == 6 ? 0.8 : (kind == 5 ? 0.45 : 0.12));
		float baixa = smoothstep(0.50, 0.66, fb(p * vec2(0.36, 0.23) + 9.0) + 0.10 * n(p * 3.1));
		float poca = baixa * smoothstep(0.25, 0.85, stadium_rain) * (1.0 - bebe * 0.85) * smoothstep(0.85, 0.99, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.12);
		float filme = stadium_rain * (0.65 + 0.35 * baixa);
		c *= mix(1.0, kind == 1 ? 0.72 : (kind == 11 ? 0.50 : 0.58), filme);
		r = mix(r, mix(0.24, 0.72, bebe), filme);
		sp = mix(sp, 0.55, filme);
		r = mix(r, 0.045, poca);
		c *= 1.0 - 0.35 * poca;
		vec3 plano_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, plano_v, poca * 0.92));
		if (near > 0.0 && poca + filme * (1.0 - bebe) > 0.05) {
			// anéis dos pingos: duas malhas de gotas fora de passo
			vec2 onda = vec2(0.0);
			for (int i = 0; i < 2; i++) {
				vec2 g = p * (5.3 + 2.9 * float(i)) + float(i) * 7.7;
				vec2 cel_g = floor(g);
				vec2 local = fract(g) - 0.5 - (vec2(h(cel_g), h(cel_g + 5.1)) - 0.5) * 0.5;
				float idade = fract(TIME * (1.5 + 0.7 * h(cel_g + 3.0)) + h(cel_g + 9.0));
				float d = length(local);
				onda += normalize(local + 1e-4) * sin((d - idade * 0.42) * 60.0) * (1.0 - smoothstep(0.0, 0.10, abs(d - idade * 0.42))) * (1.0 - idade);
			}
			onda *= 0.30 * near * stadium_rain * max(poca, 0.35 * filme * (1.0 - bebe));
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(onda.x, 0.0, onda.y, 0.0)).xyz);
		}
	}
	r = clamp(r,0.05,1.0);
	ALBEDO = c * (1.0-min(compression*18.0,0.21)) * salao(wp);
	ROUGHNESS = r;
	SPECULAR = sp;
}
