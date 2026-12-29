shader_type spatial;
render_mode cull_back, depth_draw_always, specular_schlick_ggx, diffuse_burley;
// Mar aberto e lago: ondas somadas (as mesmas contas de Sea.h na CPU), a marola do vento por cima
// (mar simulado, gravado em 48 quadros), rajadas que escurecem a água, transparência com absorção por cor,
// carneiros só onde a crista fica íngreme e espuma guardada num mapa circular, levada pela corrente.
global uniform float stadium_rain;
#include "chuva.gdshaderinc"
uniform vec4 ondas[7];             // kx, kz, amplitude, frequência
uniform vec4 rajadas[8];           // x, z, raio, força (+ rajada, - calmaria)
uniform vec3 fundo : source_color = vec3(0.012, 0.085, 0.14);
uniform vec3 raso : source_color = vec3(0.03, 0.30, 0.34);
uniform vec3 cor_espuma : source_color = vec3(0.93, 0.97, 1.0);
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bolhas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marola : filter_linear, repeat_disable;
uniform sampler2D rolo_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 absorve = vec3(0.42, 0.115, 0.080);   // por metro: o vermelho some primeiro
uniform float turva = 0.10;                        // o que a água devolve de luz por metro
uniform sampler2D rastro : filter_nearest, repeat_enable;   // R hora em que a espuma nasceu, G força
uniform float lado = 128.0;
uniform float hora = 0.0;
uniform vec2 vento = vec2(0.0, -6.0);
uniform vec2 corrente = vec2(0.0);
uniform float carneiros = 0.4;
uniform float mexida = 1.0;
uniform float vida = 7.0;
uniform float costa_z = -1e9;      // a água some para z menor que isto (praia em linha reta)
uniform float costa_lado = 1.0;    // para que lado fica o mar: +1 em z crescente, -1 em z decrescente
uniform float arrebenta = 0.0;     // altura das ondas que quebram na praia (0 desliga)
uniform float avanco = 0.0;        // quantos metros a água sobe na areia antes da linha da costa
uniform vec4 caixa = vec4(-1e9, -1e9, 1e9, 1e9);   // lago ou raia: x0, z0, x1, z1
varying vec3 wp;
varying float alt;
varying vec2 base;
varying float celula;

/// Mar de vento em laço de 8 s: inclinação em rg, altura em b. 48 quadros de 256 numa folha só.
vec4 marola_em(vec2 uv, float q) {
	float f = fract(q / 8.0) * 48.0;
	float a = floor(f);
	float k = f - a;
	float b = mod(a + 1.0, 48.0);
	vec2 m = clamp(fract(uv), 0.5 / 256.0, 1.0 - 0.5 / 256.0);
	vec2 ca = vec2(mod(a, 8.0), floor(a / 8.0));
	vec2 cb = vec2(mod(b, 8.0), floor(b / 8.0));
	return mix(textureLod(marola, (ca + m) / vec2(8.0, 6.0), 0.0), textureLod(marola, (cb + m) / vec2(8.0, 6.0), 0.0), k);
}

float altura(vec2 p, float cel, out vec2 g) {
	float h = 0.0;
	g = vec2(0.0);
	for (int i = 0; i < 7; i++) {
		vec4 o = ondas[i];
		float k = length(o.xy);
		float f = clamp(2.2 - k * cel * 0.9, 0.0, 1.0);
		float a = dot(o.xy, p) - o.w * hora;
		float e = exp(sin(a) - 1.0);
		h += o.z * f * 2.0 * (e - 0.4658);
		g += o.xy * (o.z * f * 2.0 * e * cos(a));
	}
	return h;
}

/// Ondas que crescem, quebram e viram espuma até a areia. A frente fica voltada para a praia e cada uma
/// tem força própria ao longo da costa. Devolve a altura; `esp` é a espuma e `lab` o lábio que está caindo.
float praia_em(vec2 p, out float esp, out float lab) {
	esp = 0.0;
	lab = 0.0;
	float d = (p.y - costa_z) * costa_lado;
	if (arrebenta <= 0.0 || d > 125.0) {
		return 0.0;
	}
	float curva = 4.5 * sin(p.x * 0.0131 + 1.0) + 2.2 * sin(p.x * 0.0413 + hora * 0.05) + 0.7 * sin(p.x * 0.131 - hora * 0.11);
	float fase = (max(d, -8.0) + curva) / 19.0 + hora / 6.2;
	float id = floor(fase);
	float u = fase - id;
	float a = clamp(0.62 + 0.30 * sin(p.x * 0.021 + id * 2.4) + 0.24 * sin(p.x * 0.057 + id * 5.1), 0.10, 1.15);
	float frente = smoothstep(0.0, 0.085, u);
	float cresce = smoothstep(105.0, 40.0, d) * (0.34 + 0.66 * smoothstep(2.0, 24.0, d));
	float y = arrebenta * a * cresce * frente * exp(-u * 4.6) * 1.35;
	float onde = 31.0 + 15.0 * (a - 0.6) + 5.0 * sin(p.x * 0.047 + id * 3.7);
	float caiu = smoothstep(onde + 3.5, onde - 5.0, d);
	esp = caiu * smoothstep(0.0, 0.03, u) * (exp(-u * 3.1) * 1.15 + 0.16 * exp(-abs(u - 0.6) * 4.0)) * (0.55 + 0.55 * a);
	lab = (1.0 - caiu) * smoothstep(onde + 14.0, onde + 2.0, d) * a * smoothstep(0.05, 0.085, u) * smoothstep(0.19, 0.10, u);
	esp = max(esp, lab * 0.55);
	// a língua de água sobe e escorre: cada onda empurra a sua
	float vai = sin(hora / 6.2 * 6.2832 + curva * 0.33) * 0.5 + 0.5;
	y += arrebenta * (0.17 * vai * vai + 0.05 * sin(p.x * 0.21 + hora * 0.5)) * exp(-max(d, 0.0) / 9.0);
	return y;
}

// Filtrar a hora de nascimento mistura espuma nova com texels vazios.
// Decair e testar a origem de cada amostra antes da interpolação.
float espuma_em(vec2 cel, vec2 n) {
	vec2 uv = (cel + 0.5) / n;
	vec4 tr = textureLod(rastro, uv, 0.0);
	if (tr.g <= 0.0 || any(notEqual(floor(uv),tr.ba))) {
		return 0.0;
	}
	float idade = max(hora - tr.r, 0.0);
	return tr.g * exp(-idade / vida) * step(idade, vida * 4.0);
}

float rastro_em(vec2 q, float pixel, out vec2 inclina) {
	vec2 n = vec2(textureSize(rastro,0));
	vec2 u = q * n / lado;
	inclina = vec2(0.0);
	if (pixel > 0.5) {
		return espuma_em(floor(u),n) * (1.0-smoothstep(0.5,1.1,pixel));
	}
	vec2 i = floor(u-0.5);
	vec2 f = fract(u-0.5);
	float a = espuma_em(i,n);
	float b = espuma_em(i+vec2(1.0,0.0),n);
	float c = espuma_em(i+vec2(0.0,1.0),n);
	float d = espuma_em(i+vec2(1.0,1.0),n);
	inclina = vec2(mix(b-a,d-c,f.y),mix(c-a,d-b,f.x));
	return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g;
	celula = UV.x;
	base = w.xz;
	alt = altura(w.xz, UV.x, g);
	// ondinha de vento: poucos centímetros, só na malha fina perto da câmera
	float perto = 1.0 - smoothstep(0.30, 1.1, UV.x);
	if (perto > 0.0) {
		alt += (marola_em((w.xz - corrente * hora) / 7.3, hora).b - 0.5) * 0.16 * mexida * perto;
	}
	if (arrebenta > 0.0) {
		// perto da areia a ondulação do largo morre e quem manda é a arrebentação
		float esp;
		float lab;
		alt *= 0.30 + 0.70 * smoothstep(6.0, 60.0, (w.z - costa_z) * costa_lado);
		alt += praia_em(w.xz, esp, lab);
	}
	VERTEX.y += alt;
	wp = vec3(w.x, w.y + alt, w.z);
}

vec2 a2(float n) {
	return fract(sin(vec2(n * 12.9898, n * 78.233) + 1.7) * 43758.5453);
}

/// Espuma que ferve: duas fases da mesma textura que se revezam sem escorregar.
vec4 ferve(vec2 q, float esc, float ritmo) {
	float T = hora * ritmo + esc;
	float k = abs(fract(T) * 2.0 - 1.0);
	vec4 a = texture(rolo_t, q / esc + a2(floor(T)));
	vec4 b = texture(rolo_t, q / esc + a2(floor(T + 0.5) + 37.0));
	return (mix(a, b, k) - 0.5) / sqrt(k * k + (1.0 - k) * (1.0 - k)) + 0.5;
}

/// Renda de espuma com a cobertura pedida (0 a 1): abre em furos quando rareia.
float renda(vec2 uv, float cob) {
	return smoothstep(1.0 - cob - 0.16, 1.0 - cob + 0.10, texture(bolhas, uv).r) * smoothstep(0.0, 0.08, cob);
}

float linear_z(vec2 uv, mat4 inv) {
	vec4 q = inv * vec4(uv * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, textureLod(prof, uv, 0.0).r), 1.0);
	return -q.z / max(q.w, 0.00001);
}

void fragment() {
	vec2 p = base;
	float largo = (p.y - costa_z) * costa_lado;      // metros mar adentro
	if (largo < -avanco || p.x < caixa.x || p.y < caixa.y || p.x > caixa.z || p.y > caixa.w) {
		discard;
	}
	float dist = length(VERTEX);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	vec2 g;
	float h = altura(p, max(celula * 0.35, px), g);
	float quebrada = 0.0;
	float labio = 0.0;
	if (arrebenta > 0.0) {
		float raso_k = 0.30 + 0.70 * smoothstep(6.0, 60.0, largo);
		float e1;
		float l1;
		float ee = max(0.22, px);
		float h0 = praia_em(p, quebrada, labio);
		g = g * raso_k + vec2(praia_em(p + vec2(ee, 0.0), e1, l1) - h0, praia_em(p + vec2(0.0, ee), e1, l1) - h0) / ee;
		h = h * raso_k + h0;
	}
	float raj = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 d = (p - rajadas[i].xy) / max(rajadas[i].z, 0.1);
		raj += rajadas[i].w * exp(-dot(d, d) * 1.4);
	}
	raj *= 0.75 + 0.5 * texture(ruido, p * 0.021 + vento * hora * 0.004).r;
	// ---- marola do vento em quatro tamanhos, cada uma some quando fica menor que o pixel
	vec2 q = p - corrente * hora;
	vec2 wd = normalize(vento + vec2(1e-4));
	mat2 r = mat2(wd, vec2(-wd.y, wd.x));
	vec2 qr = q * r;
	float forca = mexida * (0.62 + 0.75 * max(raj, -0.55));
	// manchas de vento: a água nunca é lisa nem crespa por igual
	float crespo = 0.62 + 0.76 * texture(ruido, p * 0.0061 + wd * hora * 0.003).g;
	forca *= crespo;
	vec4 m1 = marola_em(qr / 31.0, hora * 0.62);
	vec4 m2 = marola_em(qr.yx / 11.3 + 0.37, hora * 0.94);
	vec4 m3 = marola_em(qr / 3.7 + vec2(0.61, 0.13), hora * 1.55);
	vec4 m4 = marola_em(qr.yx / 1.13 + 0.23, hora * 2.3);
	vec2 i1 = (m1.rg - 0.5) * 0.55 * smoothstep(1.6, 0.25, px);
	vec2 i2 = (m2.gr - 0.5) * 0.85 * smoothstep(0.62, 0.09, px);
	vec2 i3 = (m3.rg - 0.5) * 0.80 * smoothstep(0.21, 0.030, px);
	vec2 i4 = (m4.gr - 0.5) * 0.55 * smoothstep(0.065, 0.010, px);
	vec2 det = (i1 + i2 + i3 + i4) * forca;
	// o que ficou menor que o pixel vira aspereza: o brilho do sol se espalha em vez de cintilar
	float perdido = forca * (0.040 * smoothstep(0.09, 0.62, px) + 0.055 * smoothstep(0.03, 0.21, px) + 0.045 * smoothstep(0.01, 0.065, px));
	det = r * det;
	// ---- espuma largada por barco e nadador
	vec2 borda;
	float esp = rastro_em(q, px, borda);
	g += borda * 0.13 + det * (1.0 - 0.45 * clamp(esp, 0.0, 1.0));
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 nw = normalize(vec3(-g.x, 1.0, -g.y));
	// a face que ficaria de costas para a câmera não aparece: dobra a normal para o lado visível
	float cn = dot(nw, V);
	nw = normalize(nw + V * (0.5 * (sqrt(cn * cn + 0.010) - cn)));
	float nv = clamp(dot(nw, V), 0.0, 1.0);
	// ---- carneiros: só na crista íngreme e em tufos espalhados pelo vento
	float ingreme = length(g);
	float bv = texture(ruido, p * 0.017 + wd * hora * 0.012).r * 0.6 + texture(ruido, p * 0.071 + wd * hora * 0.03).b * 0.4;
	float quebra = smoothstep(0.24, 0.62, ingreme + h * 0.42 + raj * 0.12) * smoothstep(0.02, 0.22, h);
	float cob = carneiros * quebra * smoothstep(0.50, 0.66, bv + raj * 0.10) * 1.05;
	// filetes que sobram do carneiro que já passou, esticados pelo vento
	float filete = texture(bolhas, qr * vec2(0.085, 0.020)).r;
	cob = max(cob, carneiros * 0.30 * smoothstep(0.56, 0.74, bv) * smoothstep(0.60, 0.92, filete));
	vec4 t1 = vec4(0.5);
	vec4 t2 = vec4(0.5);
	float F = 0.0;
	float miolo = 0.0;
	float total = clamp(max(cob, esp * (0.62 + 0.42 * smoothstep(0.35, 0.70, texture(ruido, q * 0.23).r))), 0.0, 1.0);
	// praia: língua de água que sobe e desce e deixa um rendado
	float edge = clamp((wp.z - costa_z) * costa_lado * 0.24, 0.0, 1.0);
	if (arrebenta > 0.0) {
		// a areia sobe de verdade: a borda da água é onde a coluna fica rasa
		float coluna = max((linear_z(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z) * abs(V.y) * dist / max(-VERTEX.z, 0.01), 0.0);
		float beira = 1.0 - smoothstep(0.015, 0.11, coluna);
		total = max(total, quebrada);
		total = max(total, beira * (0.30 + 0.30 * texture(ruido, p * 0.13).g) * smoothstep(0.0, 0.012, coluna));
		edge = 1.0;
	} else {
		float lingua = abs(edge - 0.24 - 0.086 * sin(0.72 * wp.x - hora * 0.9) - 0.10 * h);
		total = max(total, (1.0 - smoothstep(0.07, 0.95, edge)) * 0.46 + (1.0 - smoothstep(0.012, 0.16, lingua)) * 0.55);
	}
	if (total > 0.004) {
		vec2 torce = (texture(ruido, q / 6.0 + hora * 0.02).rg - 0.5) * 0.25;
		t1 = ferve(q + torce, 1.9, 0.8);
		t2 = ferve(q + 3.0, 0.62, 1.3);
		float tur = t1.r * 0.6 + t2.r * 0.4;
		float c0 = clamp(total * (0.50 + tur * 0.9), 0.0, 0.95);
		float furo = smoothstep(0.28 - c0 * 0.26, 0.62 - c0 * 0.30, texture(bolhas, q * 1.9 + torce).r);
		F = renda(q / 1.9 + torce, c0) * mix(0.50, 1.0, furo);
		F = max(F, renda(q / 0.55, c0 * 0.70) * 0.50 * smoothstep(0.09, 0.02, px));
		miolo = smoothstep(0.50, 1.0, total * (0.45 + tur * 1.1));
		F = clamp(max(F, miolo), 0.0, 1.0);
		// longe, o rendado vira cobertura média: não cintila nem some
		F = mix(F, total * 0.52, smoothstep(0.10, 0.45, px));
	}
	// ---- o que está embaixo, torto pela onda e comido pela água
	vec3 ruim = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 reto = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec2 suv = SCREEN_UV;
	float atras = max(linear_z(suv, INV_PROJECTION_MATRIX) + VERTEX.z, 0.0);
	vec2 bq = smoothstep(vec2(0.0), vec2(0.06), suv) * smoothstep(vec2(1.0), vec2(0.94), suv);
	vec2 suv2 = clamp(suv + (ruim.xy - reto.xy) * 0.16 * clamp(atras * 0.5, 0.0, 1.0) / max(1.0, dist * 0.12) * bq.x * bq.y, 0.001, 0.999);
	float z1 = linear_z(suv2, INV_PROJECTION_MATRIX);
	if (z1 < -VERTEX.z) {
		suv2 = suv;
		z1 = atras - VERTEX.z;
	}
	float caminho = max(z1 + VERTEX.z, 0.0) * dist / max(-VERTEX.z, 0.01);
	vec3 passa = exp(-(absorve + turva) * caminho * 1.35);
	vec3 baixo = textureLod(tela, suv2, clamp(caminho * 0.5, 0.0, 2.5)).rgb;
	// ---- cor do corpo da água: escura de frente, verde e acesa onde a crista fica fina contra a luz
	float sobe = clamp(h * 0.9 + 0.35, 0.0, 1.0);
	float fino = clamp(ingreme * 0.9, 0.0, 1.0) * smoothstep(0.0, 0.40, h + 0.12);
	vec3 c = mix(fundo, raso, 0.13 + 0.16 * sobe + 0.34 * fino * (0.35 + 0.65 * nv));
	c = mix(c, raso * 1.25, clamp(esp * 0.62 * (0.55 + 0.9 * t1.r), 0.0, 0.72));      // bolha abaixo da superfície
	c *= 1.0 - 0.34 * clamp(raj, 0.0, 1.0) + 0.20 * clamp(-raj, 0.0, 1.0);
	c = mix(c, raso * 1.30, 0.45 * (1.0 - edge));
	if (arrebenta > 0.0) {
		// banco de areia: a água clareia até a arrebentação, e a parede da onda acende contra a luz
		c = mix(c, raso * 1.18, 0.62 * smoothstep(95.0, 12.0, largo));
		fino = max(fino, labio * 0.9);
	}
	float refletida = 0.0204 + 0.9796 * pow(1.0 - nv, 5.0);
	float cheio = 1.0 - dot(passa, vec3(0.2, 0.5, 0.3));
	vec2 ir = (t1.ba - 0.5) * 1.1 + (t2.ba - 0.5) * 1.2;
	vec3 nf = normalize(vec3(-g.x - ir.x, 1.0, -g.y - ir.y));
	float pinga = stadium_rain * (1.0 - smoothstep(0.012, 0.055, px));
	if (pinga > 0.01) {
		vec2 an = chuva_aneis(wp.xz, TIME, 0.25 + 0.65 * stadium_rain, 4.6) * 0.34 * pinga;
		nw = normalize(nw + vec3(an.x, 0.0, an.y));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(nw, nf, F)), 0.0)).xyz);
	float grao = 0.70 + 0.30 * smoothstep(0.25, 0.75, t1.r * 0.5 + t2.r * 0.5);
	ALBEDO = mix(c * cheio * (1.0 - refletida), cor_espuma * 0.86 * grao, F);
	EMISSION = (baixo * passa * (1.0 - refletida) + raso * (0.30 * fino * pow(1.0 - nv, 2.0) + 0.05 * sobe)) * (1.0 - F);
	ROUGHNESS = mix(clamp(0.045 + 0.10 * stadium_rain * smoothstep(0.012, 0.09, px) + perdido * 1.9 + px * 0.004 + 0.06 * max(raj, 0.0), 0.04, 0.36), 0.88, F);
	SPECULAR = mix(0.36, 0.15, F);
	METALLIC = 0.0;
	BACKLIGHT = vec3(0.18) * F;
}
