// Chão realista (grama, terra, areia, rocha e folhiço de mata), usado pelo relevo da cidade, pelo
// chão do mapa inteiro e pelos pisos "grama", "areia" e "terra" do surface. Cada tipo tem uma
// função de altura (barata, para o parallax e a normal) e uma de cor. Medidas em metros.
//
// - grama: touceiras com folhas curvas em camadas, terra
//   aparecendo entre as touceiras, manchas secas, trevo e florzinhas;
// - terra: torrões, pedrinhas soltas e rachaduras de terra seca;
// - areia: ondulação do vento e grão;
// - rocha: camadas, fissuras e líquen;
// - folhiço: três camadas de folhas caídas, gravetos e musgo.
//
// Parallax: o raio da câmera entra no chão em até 12 passos (parallax occlusion mapping, no plano
// xz do mundo) e o ponto onde bate é o que se pinta; a normal sai da altura por diferença finita.
// Some sozinho quando o pixel fica grande (fw), onde não daria para ver e só custaria.

const int G_GRASS = 1;
const int G_DIRT = 2;
const int G_SAND = 3;
const int G_ROCK = 4;
const int G_LITTER = 5;

float g_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 g_hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float g_vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(g_hash12(i), g_hash12(i + vec2(1.0, 0.0)), u.x), mix(g_hash12(i + vec2(0.0, 1.0)), g_hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float g_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * g_vn(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return v;
}

vec2 g_rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Voronoi: x = distância até a borda da célula, y = id (0..1), z = distância ao centro.
vec3 g_vor(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = g_hash22(n + g) * 0.8 + 0.1;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = n + g;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(sqrt(d2) - sqrt(d1), g_hash12(id), sqrt(d1));
}

// quanto do detalhe fino (de tamanho "size" em metros) ainda cabe no pixel
float g_detail(float fw, float size) {
	return clamp(1.0 - (fw - size * 0.35) / (size * 1.2), 0.0, 1.0);
}

// ------------------------------------------------------------------ grama

global uniform vec4 cv_breeze;
global uniform float cv_wind;

// Folhas deitadas no chão. O pé tem sombra de contato e a ponta acompanha a
// rajada. O perfil termina dentro da célula para não cortar a folha na emenda.
float g_blades(vec2 p, float fw, float angle, vec2 sway) {
	vec2 cell = g_rot(p, angle) * vec2(10.0, 4.0);
	vec2 seed = g_hash22(floor(cell));
	vec2 local = fract(cell);
	float t = (local.y - 0.04 - 0.19 * seed.x) / (0.44 + 0.30 * seed.y);
	float bend = (seed.y - 0.5) * 0.34 + dot(sway, vec2(cos(angle), -sin(angle)));
	float center = 0.5 + (seed.x - 0.5) * 0.22 + t * t * bend;
	float w = (0.11 + 0.04 * seed.y) * (1.0 - t * t);
	float edge = abs(local.x - center);
	float aa = max(0.016, fw * 4.0);
	float leaf = (1.0 - smoothstep(w - aa, w + aa, edge)) * min(1.0, 0.14 / aa);
	float profile = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.76, 1.0, t));
	return leaf * profile * (smoothstep(0.15, 0.75, t) - 0.46 + 0.30 * (seed.x - 0.5));
}

// folhas em três escalas, todas alongadas: folha fina (~1,5 cm, só de perto), tufo (~6 cm, que
// ainda se vê no zoom normal) e moita (~20 cm). Cada escala tem dois ângulos fixos misturados por
// um ruído suave, assim a grama "deita" para lados diferentes sem desenhar célula nenhuma.
float g_streak(vec2 q, float ang, vec2 sc, float off) {
	return g_vn(g_rot(q, ang) * sc + off);
}

float g_grass_h(vec2 p, float fw, float len) {
	vec2 q = p / len;
	float df = g_detail(fw, 0.015 * len);
	float dm = g_detail(fw, 0.055 * len);
	// A altura entra em cada passo do parallax. Evitar as estrias já
	// menores que o pixel conserva o mesmo tom médio sem recalcular o ruído.
	float fine = 0.5;
	float tuft = 0.5;
	if (dm > 0.0) {
		float wsel = g_vn(q * 0.7 + 2.0);
		// Curvar o domínio aos poucos quebra a grade sem alternar de
		// repente entre duas direções nas bordas das manchas.
		q += vec2(0.38, -0.29) * (wsel - 0.5);
		if (df > 0.0) {
			fine = mix(g_streak(q, 0.4, vec2(75.0, 6.0), 0.0), g_streak(q, 2.2, vec2(75.0, 6.0), 4.0), wsel);
			fine = max(fine, g_streak(q, 1.3, vec2(110.0, 9.0), 7.0) * 0.9);
		}
		tuft = mix(g_streak(q, 0.16, vec2(15.0, 5.0), 1.0), g_streak(q, 1.84, vec2(15.0, 5.0), 5.0), wsel);
		tuft = tuft * 0.7 + g_vn(q * 26.0 + 3.0) * 0.3;
	}
	float body = g_fbm(q * 2.2);
	float h = body * 0.25 + mix(0.5, tuft, dm) * 0.4 + mix(0.5, fine, df) * 0.35;
	h = clamp((h - 0.5) * 1.42 + 0.5, 0.0, 1.0);
	// pisoteio e falhas: grama baixa
	float worn = smoothstep(0.62, 0.85, g_fbm(p * 0.22 + 4.0));
	return clamp(h - worn * 0.35, 0.0, 1.0);
}

vec4 g_grass(vec2 p, float fw, vec3 ca, vec3 cb, float dry, float len, out float rgh) {
	float h = g_grass_h(p, fw, len);
	float big = g_fbm(p * 0.06);
	float midn = g_fbm(p * 0.45 + 3.0);
	float small = g_fbm(p * 2.2 - 1.0);
	// tom em três escalas: manchas grandes, médias e cada touceira
	vec3 c = mix(ca, cb, smoothstep(0.2, 0.8, big * 0.65 + small * 0.35));
	// O mesmo pulso percorre as pontas das touceiras em grass_blade.gdshader.
	float pulse = sin(cv_breeze.z * 0.50 - dot(p, cv_breeze.xy) * 0.50);
	float breeze = min(1.0, cv_wind * 0.07) * pulse;
	float detail = g_detail(fw, 0.042 * len);
	float blades = 0.0;
	if (detail > 0.0) {
		vec2 q = p / len + vec2(midn * 0.42, small * 0.082);
		vec2 sway = cv_breeze.xy * (breeze * 0.084);
		blades = g_blades(q, fw / len, -0.22, sway) + g_blades(q + 3.7, fw / len, 1.38, sway);
		blades *= detail;
		h = clamp(h + 0.32 * blades, 0.0, 1.0);
	}
	c *= vec3(0.89 + 0.19 * midn, 0.97 + 0.07 * small, 1.11 - 0.21 * midn);
	c *= 1.0 + 0.33 * blades + 0.06 * breeze * h;
	// manchas secas: palha
	float lum = dot(cb, vec3(0.333));
	vec3 straw = vec3(lum) * vec3(1.5, 1.25, 0.55);
	float dr = clamp(smoothstep(0.55, 0.8, midn) * 0.6 + dry, 0.0, 1.0);
	c = mix(c, straw * (0.85 + 0.3 * small), dr * (0.45 + 0.55 * h));
	c *= mix(vec3(1.0), vec3(0.88, 1.0, 0.95), cv_wet * (1.0 - dr));
	// ponta da folha clara, pé mais escuro
	c *= mix(0.5, 1.22, h);
	// terra nas falhas (pisoteio)
	vec3 soil = ca * vec3(1.1, 0.72, 0.45) * 0.8;
	float worn = smoothstep(0.62, 0.85, g_fbm(p * 0.22 + 4.0));
	c = mix(c, soil * (0.85 + 0.3 * small), worn * (1.0 - smoothstep(0.1, 0.35, h)) * 0.8);
	// trevo e mato rasteiro de folha redonda
	float clover_detail = g_detail(fw, 0.04);
	if (clover_detail > 0.0) {
		float clov = smoothstep(0.7, 0.8, g_fbm(p * 0.8 - 7.0));
		vec3 vc = g_vor(p * 26.0);
		vec3 cl = ca * (0.75 + 0.45 * smoothstep(0.0, 0.3, vc.x)) * vec3(0.85, 1.08, 0.9);
		c = mix(c, cl, clov * 0.75 * clover_detail);
		// florzinhas brancas e amarelas
		vec2 fc = floor(p * 3.0);
		vec2 fo = g_hash22(fc) * 0.7 + 0.15;
		float fd = length(fract(p * 3.0) - fo);
		float fl = step(0.955 - clov * 0.08, g_hash12(fc + 13.0)) * (1.0 - smoothstep(0.025, 0.05, fd)) * g_detail(fw, 0.03);
		vec3 fcol = mix(vec3(0.92, 0.9, 0.82), vec3(0.95, 0.75, 0.12), step(0.55, g_hash12(fc + 5.0)));
		c = mix(c, fcol, fl);
		h = max(h, fl * 0.9);
	}
	rgh = 0.8 + 0.12 * (1.0 - h);
	return vec4(c, h);
}

// ------------------------------------------------------------------ terra

float g_dirt_h(vec2 p, float fw) {
	vec3 v = g_vor(p * 13.0);
	float det = g_detail(fw, 0.05);
	float peb = step(0.58, v.y) * smoothstep(0.0, 0.22, v.x) * det;
	float clods = g_fbm(p * 2.6);
	vec3 cr = g_vor(p * 1.4 + 2.0);
	float crack = smoothstep(0.03, 0.0, cr.x) * smoothstep(0.62, 0.75, g_fbm(p * 0.3));
	return clamp(0.15 + clods * 0.5 + peb * 0.4 + g_vn(p * 30.0) * 0.1 * det - crack * 0.45, 0.0, 1.0);
}

vec4 g_dirt(vec2 p, float fw, vec3 ca, vec3 cb, out float rgh) {
	float h = g_dirt_h(p, fw);
	vec3 v = g_vor(p * 13.0);
	float det = g_detail(fw, 0.05);
	vec3 c = mix(ca, cb, smoothstep(0.3, 0.7, g_fbm(p * 0.35)));
	c *= 0.82 + 0.3 * g_fbm(p * 3.1);
	// pedrinhas: cinza, ocre ou quase branca
	float peb = step(0.58, v.y) * smoothstep(0.0, 0.22, v.x) * det;
	vec3 stone = mix(vec3(dot(ca, vec3(0.333))) * 1.5, ca * 1.6, fract(v.y * 9.1));
	stone *= 0.8 + 0.4 * fract(v.y * 3.7);
	c = mix(c, stone, peb * 0.85);
	// rachadura e grão
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.25, h));
	c *= 0.92 + 0.16 * g_hash12(floor(p * 160.0)) * det;
	rgh = 0.93 - peb * 0.15;
	return vec4(c, h);
}

// ------------------------------------------------------------------ areia

float g_sand_h(vec2 p, float fw) {
	float rip = sin(dot(p, vec2(0.83, 2.6)) + g_fbm(p * 0.21) * 6.0) * 0.5 + 0.5;
	float rip2 = sin(dot(p, vec2(2.9, 0.6)) * 2.1 + g_fbm(p * 0.6) * 4.0) * 0.5 + 0.5;
	float steps = smoothstep(0.66, 0.85, g_vn(p * 1.7));
	return clamp(rip * 0.6 + rip2 * 0.25 - steps * 0.12 + g_hash12(floor(p * 220.0)) * 0.15 * g_detail(fw, 0.01) + 0.1, 0.0, 1.0);
}

// ------------------------------------------------------------------ rocha

float g_rock_h(vec2 p, float y, float fw) {
	// rocha inteira com camadas e calombos; fenda só aqui e ali, comprida e torta
	vec2 w = p + vec2(g_fbm(p * 0.25), g_fbm(p * 0.25 + 5.0)) * 2.5;
	float strata = sin(y * 2.2 + w.x * 0.15 + g_fbm(p * 0.3) * 5.0) * 0.5 + 0.5;
	vec3 cr = g_vor(w * 0.3);
	float crack = smoothstep(0.035, 0.0, cr.x) * smoothstep(0.5, 0.65, g_fbm(p * 0.18 + 2.0));
	float lumps = g_fbm(p * 0.9) * 0.45 + g_fbm(p * 3.5 + 1.0) * 0.25 * g_detail(fw, 0.05);
	float pits = smoothstep(0.75, 0.9, g_vn(p * 9.0)) * g_detail(fw, 0.03);
	return clamp(0.2 + lumps + strata * 0.2 - crack * 0.6 - pits * 0.15, 0.0, 1.0);
}

vec4 g_rock(vec2 p, float y, float fw, vec3 ca, vec3 cb, out float rgh) {
	float h = g_rock_h(p, y, fw);
	vec2 w = p + vec2(g_fbm(p * 0.25), g_fbm(p * 0.25 + 5.0)) * 2.5;
	float strata = sin(y * 2.2 + w.x * 0.15 + g_fbm(p * 0.3) * 5.0) * 0.5 + 0.5;
	vec3 c = mix(ca, cb, smoothstep(0.25, 0.75, strata * 0.5 + g_fbm(p * 0.5) * 0.5));
	c *= 0.82 + 0.3 * g_fbm(p * 4.0);
	// manchas escuras de água escorrida e líquen claro/esverdeado
	float streak = smoothstep(0.55, 0.8, g_vn(vec2(p.x * 1.5, p.y * 0.15) + y * 0.2));
	c *= 1.0 - streak * 0.2;
	float lich = smoothstep(0.6, 0.75, g_fbm(p * 1.6 + 3.0)) * smoothstep(0.35, 0.8, h);
	c = mix(c, mix(vec3(0.62, 0.62, 0.5), vec3(0.32, 0.40, 0.2), g_vn(p * 5.0)) * dot(ca, vec3(0.7)), lich * 0.5);
	c *= mix(0.55, 1.05, smoothstep(0.0, 0.4, h));
	rgh = 0.82 + 0.1 * (1.0 - h);
	return vec4(c, h);
}

// ------------------------------------------------------------------ folhiço de mata

// folha da camada k: x = presença (0/1), y = id, z = forma (1 no meio, 0 na borda)
vec3 g_leaf(vec2 p, float k) {
	vec2 q = g_rot(p, k * 2.1) + vec2(k * 3.7, k * 1.3);
	vec2 cell = floor(q / 0.17);
	vec2 o = g_hash22(cell + k * 17.0);
	vec2 lp = q / 0.17 - cell - (o * 0.5 + 0.25);
	lp = g_rot(lp, g_hash12(cell + 3.0 + k) * 6.2831);
	float e = length(lp / vec2(0.5, 0.24));
	float on = step(e, 1.0) * step(0.2, g_hash12(cell + 9.0 + k));
	return vec3(on, g_hash12(cell + 21.0 + k * 5.0), clamp(1.0 - e, 0.0, 1.0));
}

float g_litter_h(vec2 p, float fw) {
	float det = g_detail(fw, 0.09);
	float h = g_fbm(p * 1.5) * 0.25;
	for (int k = 0; k < 3; k++) {
		vec3 l = g_leaf(p, float(k));
		if (l.x > 0.5) {
			h = 0.35 + float(k) * 0.2 + l.z * 0.12;
		}
	}
	return mix(0.45, h, det);
}

vec4 g_litter(vec2 p, float fw, vec3 ca, vec3 cb, out float rgh) {
	float det = g_detail(fw, 0.09);
	float h = g_litter_h(p, fw);
	vec3 soil = ca * 0.5;
	vec3 c = soil * (0.8 + 0.4 * g_fbm(p * 3.0));
	vec3 avg = mix(ca, cb, 0.5);
	for (int k = 0; k < 3; k++) {
		vec3 l = g_leaf(p, float(k));
		if (l.x > 0.5) {
			// folha seca (marrom, ocre, avermelhada) ou ainda meio verde
			vec3 lc = mix(ca, cb, l.y);
			lc = mix(lc, lc * vec3(1.25, 0.8, 0.55), step(0.7, fract(l.y * 5.3)));
			lc = mix(lc, vec3(dot(lc, vec3(0.333))) * vec3(0.8, 1.1, 0.6), step(0.88, fract(l.y * 11.7)) * 0.7);
			lc *= 0.75 + 0.35 * l.z + float(k) * 0.08;
			c = lc;
		}
	}
	c = mix(avg * (0.75 + 0.3 * g_fbm(p * 2.0)), c, det);
	// gravetos
	vec2 tc = floor(p / 0.6);
	vec2 tp = g_rot(p / 0.6 - tc - 0.5, g_hash12(tc) * 6.2831);
	float twig = step(0.8, g_hash12(tc + 31.0)) * smoothstep(0.035, 0.0, abs(tp.y)) * step(abs(tp.x), 0.42) * det;
	c = mix(c, ca * 0.45, twig);
	h = max(h, twig * 0.95);
	// musgo
	float moss = smoothstep(0.58, 0.76, g_fbm(p * 0.35 + 11.0));
	c = mix(c, vec3(dot(c, vec3(0.333))) * vec3(0.5, 1.0, 0.3), moss * 0.6);
	// manchas grandes mais escuras (úmido) e mais claras (seco)
	c *= 0.8 + 0.4 * g_fbm(p * 0.12 - 3.0);
	c *= mix(0.6, 1.05, h);
	rgh = 0.88;
	return vec4(c, h);
}

// ------------------------------------------------------------------ parallax e normal

float g_depth(int kind) {
	// O relevo fino representa só a base da forração. As folhas altas já
	// têm geometria e uma normal própria. Repetir a altura nos dois níveis
	// gerava manchas quase pretas a cada par de pixels.
	if (kind == G_GRASS) return 0.021;
	if (kind == G_DIRT) return 0.035;
	if (kind == G_SAND) return 0.025;
	if (kind == G_ROCK) return 0.07;
	if (kind == G_LITTER) return 0.045;
	return 0.0;
}

float g_height(int kind, vec2 p, float fw, float y, float len) {
	if (kind == G_GRASS) return g_grass_h(p, fw, len);
	if (kind == G_DIRT) return g_dirt_h(p, fw);
	if (kind == G_SAND) return g_sand_h(p, fw);
	if (kind == G_ROCK) return g_rock_h(p, y, fw);
	if (kind == G_LITTER) return g_litter_h(p, fw);
	return 0.5;
}

// quanto o fundo do relevo escurece (sombra entre folhas, pedrinhas, ondas)
float g_ao(int kind, float h) {
	float k = kind == G_GRASS ? 0.4 : (kind == G_SAND ? 0.12 : (kind == G_DIRT ? 0.3 : 0.38));
	return 1.0 - k * (1.0 - smoothstep(0.0, 0.75, h));
}

// quanto parallax cabe neste pixel (some quando o pixel passa de ~10 cm)
float g_pom_amount(float fw) {
	return clamp((0.11 - fw) / 0.07, 0.0, 1.0);
}

// p: ponto no plano de cima; V: direção do ponto para a câmera (mundo). Devolve onde o raio bate.
vec2 g_pom(int kind, vec2 p, vec3 V, float fw, float y, float len, float amount) {
	if (kind == 0 || amount <= 0.001) {
		return p;
	}
	float depth = g_depth(kind) * amount * (kind == G_GRASS ? len : 1.0);
	vec2 dir = -V.xz / max(V.y, 0.3) * depth;
	int n = int(mix(3.0, 5.0, amount));
	float st = 1.0 / float(n);
	float cur = 0.0;
	vec2 q = p;
	float hd = 1.0 - g_height(kind, q, fw, y, len);
	float prev_hd = hd;
	for (int i = 0; i < 5; i++) {
		if (i >= n || cur >= hd) {
			break;
		}
		prev_hd = hd;
		q += dir * st;
		cur += st;
		hd = 1.0 - g_height(kind, q, fw, y, len);
	}
	if (cur <= 0.0) {
		return q;
	}
	float after = hd - cur;
	float before = prev_hd - (cur - st);
	float w = clamp(after / (after - before - 1e-5), 0.0, 1.0);
	return mix(q, q - dir * st, w);
}

// normal no mundo saída da altura (h já calculada em q), inclinada sobre a normal da malha n
vec3 g_normal(int kind, vec2 q, float h, float fw, float y, float len, vec3 n, float strength) {
	float e = max(fw * 0.5, 0.004);
	float hx = g_height(kind, q + vec2(e, 0.0), fw, y, len);
	float hz = g_height(kind, q + vec2(0.0, e), fw, y, len);
	float dep = g_depth(kind) * strength * (kind == G_GRASS ? len : 1.0);
	// em pixel grande a normal fina vira ruído: suaviza
	dep *= clamp(1.2 - fw * 6.0, 0.25, 1.0);
	vec3 gx = vec3(-(hx - h) / e * dep, 0.0, -(hz - h) / e * dep);
	return normalize(n + gx);
}
