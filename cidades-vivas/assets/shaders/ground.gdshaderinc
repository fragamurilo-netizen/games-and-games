// Chão realista (grama, terra, areia, rocha e folhiço de mata), usado pelo relevo da cidade, pelo
// chão do mapa inteiro e pelos pisos "grama", "areia" e "terra" do surface. Medidas em metros.
//
// Grama, terra, rocha e folhiço são ladrilhos desenhados folha por folha e pedra por pedra em
// tools/content/texturas_natureza.py. A textura traz o desenho e o relevo; a cor de cada bioma
// entra por cima (a textura é dividida pela própria média). Duas leituras giradas, trocadas por
// uma mancha irregular e pela altura, escondem a repetição. Os ladrilhos são uniforms globais
// (project.godot, "nat_*"): nenhum material precisa ligá-los.
//
// Parallax: o raio da câmera entra no chão em até 8 passos (parallax occlusion mapping, no plano
// xz do mundo) e o ponto onde bate é o que se pinta. Some sozinho quando o pixel fica grande (fw),
// onde não daria para ver e só custaria.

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

// ------------------------------------------------------------------ ladrilhos

global uniform vec4 cv_breeze;
global uniform float cv_wind;
global uniform sampler2D nat_grama_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_grama_relevo : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_folhico_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_folhico_relevo : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_terra_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_terra_relevo : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_rocha_cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D nat_rocha_relevo : repeat_enable, filter_linear_mipmap_anisotropic;

// lado do ladrilho em metros e média linear da cor (MEDIAS no gerador)
const float G_TILE_GRASS = 1.6;
const float G_TILE_LITTER = 2.0;
const float G_TILE_DIRT = 2.0;
const float G_TILE_ROCK = 4.0;
const vec3 G_AVG_GRASS = vec3(0.115, 0.165, 0.050);
const vec3 G_AVG_LITTER = vec3(0.150, 0.098, 0.056);
const vec3 G_AVG_DIRT = vec3(0.250, 0.170, 0.110);
const vec3 G_AVG_ROCK = vec3(0.260, 0.245, 0.220);
// giro e escala da segunda leitura
const vec2 G_TURN = vec2(-0.737, 0.676);
const float G_TURN_K = 0.83;

struct GroundTile {
	vec3 c;   // cor dividida pela média (1 = cor do bioma)
	float h;  // altura 0..1
	vec2 n;   // inclinação no plano xz do mundo
};

vec2 g_turn(vec2 p) {
	return vec2(G_TURN.x * p.x - G_TURN.y * p.y, G_TURN.y * p.x + G_TURN.x * p.y) * G_TURN_K + vec2(0.37, 0.71);
}

vec2 g_unturn(vec2 v) {
	return vec2(G_TURN.x * v.x + G_TURN.y * v.y, -G_TURN.y * v.x + G_TURN.x * v.y);
}

// mancha que escolhe entre as duas leituras
float g_patch(vec2 p) {
	return smoothstep(0.36, 0.64, g_vn(p * 0.43 + 3.7) * 0.75 + g_vn(p * 1.9) * 0.25);
}

// na emenda das manchas a folha ou pedra mais alta aparece por cima
float g_over(float w, float ha, float hb) {
	return clamp((w - 0.5) * 2.2 + (hb - ha) * 1.2 * (1.0 - abs(w * 2.0 - 1.0)) + 0.5, 0.0, 1.0);
}

GroundTile g_read(int kind, vec2 p, vec4 gd, float tile) {
	vec2 ua = p / tile;
	vec2 dx = gd.xy / tile;
	vec2 dy = gd.zw / tile;
	vec2 ub = g_turn(ua);
	vec2 ex = g_turn(dx) - vec2(0.37, 0.71);
	vec2 ey = g_turn(dy) - vec2(0.37, 0.71);
	float w = g_patch(p);
	vec3 ra;
	vec3 rb;
	vec3 ca;
	vec3 cb;
	vec3 avg;
	if (kind == G_GRASS) {
		ra = textureGrad(nat_grama_relevo, ua, dx, dy).rgb;
		rb = textureGrad(nat_grama_relevo, ub, ex, ey).rgb;
		ca = textureGrad(nat_grama_cor, ua, dx, dy).rgb;
		cb = textureGrad(nat_grama_cor, ub, ex, ey).rgb;
		avg = G_AVG_GRASS;
	} else if (kind == G_LITTER) {
		ra = textureGrad(nat_folhico_relevo, ua, dx, dy).rgb;
		rb = textureGrad(nat_folhico_relevo, ub, ex, ey).rgb;
		ca = textureGrad(nat_folhico_cor, ua, dx, dy).rgb;
		cb = textureGrad(nat_folhico_cor, ub, ex, ey).rgb;
		avg = G_AVG_LITTER;
	} else if (kind == G_DIRT) {
		ra = textureGrad(nat_terra_relevo, ua, dx, dy).rgb;
		rb = textureGrad(nat_terra_relevo, ub, ex, ey).rgb;
		ca = textureGrad(nat_terra_cor, ua, dx, dy).rgb;
		cb = textureGrad(nat_terra_cor, ub, ex, ey).rgb;
		avg = G_AVG_DIRT;
	} else {
		ra = textureGrad(nat_rocha_relevo, ua, dx, dy).rgb;
		rb = textureGrad(nat_rocha_relevo, ub, ex, ey).rgb;
		ca = textureGrad(nat_rocha_cor, ua, dx, dy).rgb;
		cb = textureGrad(nat_rocha_cor, ub, ex, ey).rgb;
		avg = G_AVG_ROCK;
	}
	w = g_over(w, ra.b, rb.b);
	GroundTile g;
	g.c = mix(ca, cb, w) / avg;
	g.h = mix(ra.b, rb.b, w);
	g.n = mix(ra.rg * 2.0 - 1.0, g_unturn(rb.rg * 2.0 - 1.0), w);
	return g;
}

// só a altura, para o parallax
float g_read_h(int kind, vec2 p, float lod, float w, float tile) {
	vec2 ua = p / tile;
	vec2 ub = g_turn(ua);
	float a;
	float b;
	if (kind == G_GRASS) {
		a = textureLod(nat_grama_relevo, ua, lod).b;
		b = textureLod(nat_grama_relevo, ub, lod).b;
	} else if (kind == G_LITTER) {
		a = textureLod(nat_folhico_relevo, ua, lod).b;
		b = textureLod(nat_folhico_relevo, ub, lod).b;
	} else if (kind == G_DIRT) {
		a = textureLod(nat_terra_relevo, ua, lod).b;
		b = textureLod(nat_terra_relevo, ub, lod).b;
	} else {
		a = textureLod(nat_rocha_relevo, ua, lod).b;
		b = textureLod(nat_rocha_relevo, ub, lod).b;
	}
	return mix(a, b, g_over(w, a, b));
}

float g_tile(int kind, float len) {
	if (kind == G_GRASS) return G_TILE_GRASS * mix(1.0, len, 0.6);
	if (kind == G_LITTER) return G_TILE_LITTER;
	if (kind == G_DIRT) return G_TILE_DIRT;
	return G_TILE_ROCK;
}

// ------------------------------------------------------------------ grama

// gd: derivadas de p na tela (dFdx em xy, dFdy em zw); slope sai no plano xz do mundo
vec4 g_grass(vec2 p, vec4 gd, float fw, vec3 ca, vec3 cb, float dry, float len, out float rgh, out vec2 slope) {
	GroundTile g = g_read(G_GRASS, p, gd, g_tile(G_GRASS, len));
	float big = g_fbm(p * 0.06);
	float midn = g_fbm(p * 0.45 + 3.0);
	float small = g_vn(p * 2.2 - 1.0);
	// tom em três escalas: manchas grandes, médias e cada touceira
	vec3 tone = mix(ca, cb, smoothstep(0.2, 0.8, big * 0.6 + midn * 0.25 + small * 0.15)) * 0.80;
	tone *= vec3(0.93 + 0.14 * midn, 0.97 + 0.06 * small, 1.05 - 0.10 * midn);
	// O mesmo pulso percorre as pontas das touceiras em grass_blade.gdshader.
	float pulse = sin(cv_breeze.z * 0.50 - dot(p, cv_breeze.xy) * 0.50);
	tone *= 1.0 + 0.05 * min(1.0, cv_wind * 0.07) * pulse;
	// Tufos de palmo e meio: a mesma textura, maior, aparece quando a folha some no pixel.
	vec4 gm = gd / 11.3;
	float tuft = textureGrad(nat_grama_relevo, p / 11.3, gm.xy, gm.zw).b;
	tone *= mix(1.0, 0.62 + 0.76 * tuft, 0.35 + 0.65 * smoothstep(0.004, 0.03, fw));
	vec3 c = tone * g.c;
	// manchas secas: as folhas mais altas viram palha primeiro
	float lum = dot(cb, vec3(0.30, 0.55, 0.15));
	float leaf = dot(g.c, vec3(0.3, 0.5, 0.2));
	float dr = clamp(smoothstep(0.58, 0.82, midn) * 0.45 + dry, 0.0, 1.0);
	c = mix(c, lum * vec3(1.42, 1.12, 0.56) * leaf, dr * smoothstep(0.05, 0.6, g.h + dr * 0.5) * 0.85);
	// falhas de pisoteio: a terra aparece entre as folhas
	float worn = smoothstep(0.60, 0.80, g_fbm(p * 0.22 + 4.0));
	if (worn > 0.01) {
		GroundTile d = g_read(G_DIRT, p, gd, G_TILE_DIRT);
		vec3 soil = mix(vec3(0.255, 0.178, 0.112), ca * vec3(1.5, 0.95, 0.62), 0.35);
		float k = smoothstep(0.0, 0.35, worn * 1.15 - g.h * 0.8);
		c = mix(c, soil * d.c, k);
		g.h = mix(g.h, d.h * 0.4, k);
		g.n = mix(g.n, d.n, k);
	}
	// florzinhas brancas e amarelas
	float fd1 = g_detail(fw, 0.03);
	if (fd1 > 0.0) {
		vec2 fc = floor(p * 3.0);
		vec2 fo = g_hash22(fc) * 0.7 + 0.15;
		vec2 fv = (fract(p * 3.0) - fo) / 3.0;
		float petal = 0.0075 + 0.003 * cos(atan(fv.y, fv.x) * 5.0 + g_hash12(fc) * 6.0);
		float fl = step(0.94, g_hash12(fc + 13.0)) * (1.0 - smoothstep(petal, petal + max(fw, 0.0015), length(fv))) * fd1 * (1.0 - worn);
		vec3 fcol = mix(vec3(0.80, 0.79, 0.72), vec3(0.83, 0.58, 0.05), step(0.55, g_hash12(fc + 5.0)));
		fcol = mix(vec3(0.75, 0.48, 0.04), fcol, smoothstep(0.0015, 0.003, length(fv)));
		c = mix(c, fcol, fl);
	}
	slope = g.n;
	rgh = 0.86 + 0.10 * (1.0 - g.h);
	return vec4(c, g.h);
}

// ------------------------------------------------------------------ terra

vec4 g_dirt(vec2 p, vec4 gd, float fw, vec3 ca, vec3 cb, out float rgh, out vec2 slope) {
	GroundTile g = g_read(G_DIRT, p, gd, G_TILE_DIRT);
	vec3 c = mix(ca, cb, smoothstep(0.3, 0.7, g_fbm(p * 0.35)));
	c *= (0.80 + 0.36 * g_fbm(p * 0.9 + 7.0)) * g.c;
	slope = g.n;
	rgh = 0.95 - 0.10 * smoothstep(0.55, 0.9, g.h);
	return vec4(c, g.h);
}

// ------------------------------------------------------------------ areia

float g_sand_h(vec2 p, float fw) {
	float rip = sin(dot(p, vec2(0.83, 2.6)) + g_fbm(p * 0.21) * 6.0) * 0.5 + 0.5;
	float rip2 = sin(dot(p, vec2(2.9, 0.6)) * 2.1 + g_fbm(p * 0.6) * 4.0) * 0.5 + 0.5;
	float steps = smoothstep(0.66, 0.85, g_vn(p * 1.7));
	return clamp(rip * 0.6 + rip2 * 0.25 - steps * 0.12 + g_hash12(floor(p * 220.0)) * 0.15 * g_detail(fw, 0.01) + 0.1, 0.0, 1.0);
}

// ------------------------------------------------------------------ rocha

vec4 g_rock(vec2 p, float y, vec4 gd, float fw, vec3 ca, vec3 cb, out float rgh, out vec2 slope) {
	GroundTile g = g_read(G_ROCK, p, gd, G_TILE_ROCK);
	// camadas largas da encosta e mancha de água escorrida
	float strata = sin(y * 1.7 + g_fbm(p * 0.11) * 6.0) * 0.5 + 0.5;
	vec3 c = mix(ca, cb, smoothstep(0.25, 0.75, strata * 0.35 + g_fbm(p * 0.21) * 0.65));
	c *= (0.84 + 0.30 * g_fbm(p * 0.7)) * g.c;
	// musgo e capim nas partes fundas
	float moss = smoothstep(0.56, 0.74, g_fbm(p * 0.33 + 3.0)) * (1.0 - smoothstep(0.25, 0.6, g.h));
	c = mix(c, vec3(0.105, 0.135, 0.045) * g.c, moss * 0.7);
	slope = g.n;
	rgh = 0.84 + 0.10 * (1.0 - g.h);
	return vec4(c, g.h);
}

// ------------------------------------------------------------------ folhiço de mata

vec4 g_litter(vec2 p, vec4 gd, float fw, vec3 ca, vec3 cb, out float rgh, out vec2 slope) {
	GroundTile g = g_read(G_LITTER, p, gd, G_TILE_LITTER);
	vec3 c = mix(ca, cb, 0.25 + 0.5 * g_fbm(p * 0.8)) * g.c;
	// musgo por cima do que está mais baixo; manchas úmidas escuras e secas claras
	float moss = smoothstep(0.55, 0.74, g_fbm(p * 0.35 + 11.0)) * (1.0 - smoothstep(0.35, 0.8, g.h));
	c = mix(c, vec3(0.075, 0.115, 0.028) * (0.4 + 0.6 * dot(g.c, vec3(0.333))), moss * 0.8);
	c *= 0.72 + 0.56 * g_fbm(p * 0.12 - 3.0);
	slope = g.n;
	rgh = 0.90;
	return vec4(c, g.h);
}

// ------------------------------------------------------------------ parallax e normal

float g_depth(int kind) {
	// O relevo fino representa só a base da forração. As folhas altas já
	// têm geometria e uma normal própria.
	if (kind == G_GRASS) return 0.030;
	if (kind == G_DIRT) return 0.030;
	if (kind == G_SAND) return 0.025;
	if (kind == G_ROCK) return 0.110;
	if (kind == G_LITTER) return 0.045;
	return 0.0;
}

// quanto o fundo do relevo escurece (sombra entre folhas, pedrinhas, ondas)
float g_ao(int kind, float h) {
	float k = kind == G_GRASS ? 0.45 : (kind == G_SAND ? 0.12 : (kind == G_DIRT ? 0.3 : 0.4));
	return 1.0 - k * (1.0 - smoothstep(0.0, 0.7, h));
}

// quanto parallax cabe neste pixel (some quando o pixel passa de ~4 cm)
float g_pom_amount(float fw) {
	return clamp((0.045 - fw) / 0.03, 0.0, 1.0);
}

// p: ponto no plano de cima; V: direção do ponto para a câmera (mundo). Devolve onde o raio bate.
vec2 g_pom(int kind, vec2 p, vec3 V, float fw, float y, float len, float amount) {
	if (kind == 0 || amount <= 0.001) {
		return p;
	}
	float tile = g_tile(kind, len);
	float lod = max(0.0, log2(fw * 2048.0 / tile));
	float w = kind == G_SAND ? 0.0 : g_patch(p);
	vec2 dir = -V.xz / max(V.y, 0.25) * g_depth(kind) * amount * (kind == G_GRASS ? len : 1.0);
	int n = int(mix(4.0, 8.0, amount));
	float st = 1.0 / float(n);
	float cur = 0.0;
	vec2 q = p;
	float hd = 1.0 - (kind == G_SAND ? g_sand_h(q, fw) : g_read_h(kind, q, lod, w, tile));
	float prev_hd = hd;
	for (int i = 0; i < 8; i++) {
		if (i >= n || cur >= hd) {
			break;
		}
		prev_hd = hd;
		q += dir * st;
		cur += st;
		hd = 1.0 - (kind == G_SAND ? g_sand_h(q, fw) : g_read_h(kind, q, lod, w, tile));
	}
	if (cur <= 0.0) {
		return q;
	}
	float after = hd - cur;
	float before = prev_hd - (cur - st);
	float k = clamp(after / (after - before - 1e-5), 0.0, 1.0);
	return mix(q, q - dir * st, k);
}

// normal da areia (sem ladrilho aqui) por diferença finita, inclinada sobre a normal da malha n
vec3 g_sand_normal(vec2 q, float h, float fw, vec3 n, float strength) {
	float e = max(fw * 0.5, 0.004);
	float dep = g_depth(G_SAND) * strength * clamp(1.2 - fw * 6.0, 0.25, 1.0);
	return normalize(n - vec3(g_sand_h(q + vec2(e, 0.0), fw) - h, 0.0, g_sand_h(q + vec2(0.0, e), fw) - h) / e * dep);
}
