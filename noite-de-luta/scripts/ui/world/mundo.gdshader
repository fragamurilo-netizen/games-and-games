shader_type canvas_item;
// O mapa-múndi impresso em preto no papel do cartaz: a costa e as fronteiras saem de um campo de distância (R = costa, 0,5 é a
// linha; G = fronteira), por isso ficam nítidas de perto e de longe. Projeção de Miller, a mesma de Atlas.

#include "res://scripts/ui/poster/duas_tintas.gdshaderinc"

uniform sampler2D mapa : repeat_enable, filter_linear_mipmap;
uniform vec2 extent = vec2(600.0);
// Canto de cima do pedaço à mostra e quantas larguras de mundo cabem na tela.
uniform vec2 canto = vec2(0.0);
uniform float vao = 1.0;
uniform vec4 torn = vec4(0.0);
uniform vec3 paper : source_color = vec3(0.878, 0.847, 0.776);
uniform vec3 ink : source_color = vec3(0.071, 0.067, 0.075);
// O quanto o papel já escureceu à noite (a viagem da semana).
uniform float noite = 0.0;
// A popularidade da liga (Publico): o índice do país em cada ponto, quanto cada país tem de tinta e a cor dela.
uniform sampler2D paises : repeat_enable, filter_nearest;
uniform sampler2D tinta : repeat_disable, filter_nearest;
uniform vec3 cor : source_color = vec3(0.7, 0.05, 0.04);
uniform float povo = 0.0;

varying vec2 place;

const float TOPO = 78.0;
const float FUNDO = -58.0;

void vertex() {
	place = UV * extent;
}

float miller(float lat) {
	return 1.25 * log(tan(0.785398 + 0.4 * radians(lat)));
}

// Mancha em duas direções: o produto de dois ruídos de uma linha só desenha um xadrez.
float mancha(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A tinta do país naquele ponto, misturada entre os quatro pixels do índice para a divisa não sair em degraus.
float tinta_em(vec2 uv) {
	vec2 size = vec2(textureSize(paises, 0));
	vec2 at = uv * size - 0.5;
	vec2 f = smoothstep(0.0, 1.0, fract(at));
	at = (floor(at) + 0.5) / size;
	float sum = 0.0;
	float all = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i & 1), float(i >> 1));
		float k = floor(texture(paises, at + o / size).r * 255.0 + 0.5);
		float w = mix(1.0 - f.x, f.x, o.x) * mix(1.0 - f.y, f.y, o.y) * step(0.5, k);
		sum += w * texture(tinta, vec2((k + 0.5) / 256.0, 0.5)).r;
		all += w;
	}
	return all > 0.001 ? sum / all : 0.0;
}

void fragment() {
	vec2 at = place;
	vec2 p = canto + at / extent.x * vao;
	float y = miller(TOPO) - p.y * 6.283185;
	float lat = degrees(2.5 * atan(exp(0.8 * y)) - 1.9634954);
	vec2 uv = vec2(p.x, clamp((TOPO - lat) / (TOPO - FUNDO), 0.001, 0.999));
	vec2 dx = dFdx(vec2(place.x / extent.x * vao, uv.y));
	vec2 dy = dFdy(vec2(place.x / extent.x * vao, uv.y));
	vec4 m = textureGrad(mapa, uv, dx, dy);
	// Distância à costa em px da imagem (positivo em terra) e quanto ela vale na tela.
	float d = (m.r - 0.50196) * 48.19;
	float s = max(extent.x / (vao * 2048.0), 0.0001);
	float px = d * s;

	float stain = mancha(at * 0.011 + 4.0) * (0.45 + 0.55 * mancha(at * 0.037 + 19.0));
	float fiber = hash2(floor(at)) - 0.5;
	vec3 sheet = paper * (1.0 - 0.085 * stain + 0.035 * fiber);
	// A terra leva uma tinta rala, com o grão da pedra litográfica.
	float grain = hash2(floor(at * 0.5) + 7.0);
	float land = clamp(px + 0.5, 0.0, 1.0);
	float wash = 0.155 + 0.05 * mancha(at * 0.021 + 41.0) * mancha(at * 0.09) + 0.05 * (grain - 0.5);
	float tone = land * wash;
	// A costa: traço cheio, um pouco gasto.
	float line = 1.0 - smoothstep(0.55, 1.45, abs(px));
	tone = max(tone, line * (0.80 + 0.12 * grain));
	// As linhas d'água dos atlas antigos, cada vez mais ralas.
	float gap = max(5.0, 9.0 * s);
	float sea = -px;
	float reach = 23.0 * s;
	for (int i = 1; i <= 4; i++) {
		float w = gap * (float(i) + 0.14 * float(i * i));
		if (w < reach) {
			tone = max(tone, (1.0 - smoothstep(0.25, 1.05, abs(sea - w))) * (0.40 - 0.085 * float(i)));
		}
	}
	// A fronteira, pontilhada.
	float border = smoothstep(0.72, 0.96, m.g) * land * step(0.35, fract((at.x + at.y) * 0.13));
	tone = max(tone, border * mix(0.20, 0.42, clamp(s - 0.4, 0.0, 1.0)));
	// Os meridianos e paralelos de dez em dez (trinta de longe) só no mar.
	float grade = s > 1.1 ? 10.0 : 30.0;
	vec2 deg = vec2(p.x * 360.0, lat);
	vec2 g = abs(fract(deg / grade + 0.5) - 0.5) * grade;
	vec2 per = vec2(vao * 360.0 / extent.x, max(0.0001, abs(dFdy(lat))));
	float grid = 1.0 - min(smoothstep(0.2, 0.9, g.x / per.x), smoothstep(0.2, 0.9, g.y / per.y));
	tone = max(tone, grid * 0.085 * (1.0 - land));

	// Acima e abaixo do mapa sobra papel, com o fio da moldura.
	float alto = miller(TOPO) - miller(FUNDO);
	float fora = min(p.y * 6.283185, alto - p.y * 6.283185) * extent.x / (vao * 6.283185);
	tone = fora < 0.0 ? (1.0 - smoothstep(1.0, 2.2, abs(fora + 2.0))) * 0.85 : tone;

	// A segunda tinta entra antes do preto: um fundo ralo e a retícula, que engrossa com a popularidade.
	if (povo > 0.0 && land > 0.0 && fora >= 0.0) {
		float fama = tinta_em(uv) * land;
		vec2 tela = mat2(vec2(0.8660, 0.5), vec2(-0.5, 0.8660)) * at / 5.2;
		float ponto = length(fract(tela) - 0.5);
		float raio = sqrt(fama) * 0.66;
		float cheio = smoothstep(raio + 0.10, raio - 0.10, ponto) * step(0.02, fama);
		float cobre = clamp(cheio * (0.62 + 0.10 * grain) + fama * 0.16, 0.0, 0.86);
		sheet = mix(sheet, sheet * 0.10 + cor * 0.92, cobre * povo);
	}
	vec3 c = mix(sheet, ink * (0.96 + 0.04 * grain), clamp(tone, 0.0, 1.0));
	c *= 1.0 - noite;
	vec2 edge = tear_edges(at, extent, torn);
	c = mix(c, torn_fiber(at, paper * 1.06), edge.y * (1.0 - noite));
	COLOR = vec4(c, edge.x * COLOR.a);
}
