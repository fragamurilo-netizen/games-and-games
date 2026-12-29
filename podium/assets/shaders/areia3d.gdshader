shader_type spatial;
render_mode cull_disabled;
#include "toon.gdshaderinc"
// Areia de verdade: a altura vem de um mapa que o jogo deforma (pegadas, mergulhos, quiques) mais ondulação própria,
// montinhos largos, marolas do vento e, onde ninguém pisou, os sulcos do rastelo. De perto cada grão tem cor e
// relevo, alguns brilham (quartzo); a superfície rastelada ou cavada é mais úmida e escura.
uniform sampler2D marcas : filter_linear, repeat_disable;
uniform sampler2D densidade : filter_linear, repeat_disable;
uniform sampler2D mineral : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool mineral_on = false;
uniform vec4 area = vec4(-7.0, -11.0, 14.0, 22.0);   // canto e tamanho do mapa, em metros
uniform vec2 px = vec2(0.0025, 0.0016);
uniform vec3 seca : source_color = vec3(0.80, 0.70, 0.535);
uniform vec3 umida : source_color = vec3(0.56, 0.45, 0.31);
uniform sampler2D relevo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ondula = 0.022;
uniform float borda = 0.0;           // 1 = pano grande em volta, sem mapa
uniform float montes = 1.0;          // montinhos e covas largas (0 = caixa nivelada)
uniform float marolas = 0.5;         // marolas finas do vento, onde a areia está solta
uniform float rastelo = 0.0;         // sulcos do rastelo (0 a 1), apagados onde alguém pisou
uniform vec2 dir_r = vec2(1.0, 0.0); // direção em que o rastelo foi puxado
uniform float umido = 0.0;           // superfície úmida (caixa molhada antes da prova)
varying vec3 wp;
varying float alt;
varying vec2 slope;
float h(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) * 1.7); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.3); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float mapa(vec2 p) {
	vec2 u = (p - area.xy) / area.zw;
	vec2 e = smoothstep(vec2(0.0), vec2(0.02), u) * smoothstep(vec2(0.0), vec2(0.02), 1.0 - u);
	return textureLod(marcas, u, 0.0).r * e.x * e.y;
}
float base(vec2 p) {
	float b = ((n(p * 0.9) - 0.5) * 1.1 + (n(p * 2.6 + 7.0) - 0.5) * 0.7 + (n(p * 6.3 + 3.0) - 0.5) * 0.3) * ondula * 2.0;
	// montinhos e covas de uns dois metros, como na areia que o vento e o jogo empurram
	b += ((n(p * 0.32 + 19.0) - 0.5) * 0.06 + (n(p * 0.75 + 4.0) - 0.5) * 0.025) * montes;
	return b;
}
float altura(vec2 p) { return base(p) + mapa(p); }
// Detalhe fino só para a normal (a malha não tem vértices para isso): sulcos do rastelo e marolas do vento.
float fino(vec2 p, float m, float near) {
	float calmo = 1.0 - clamp(abs(m) * 120.0, 0.0, 1.0);     // pisado apaga o rastelo e as marolas
	vec2 pr = vec2(-dir_r.y, dir_r.x);
	float u = dot(p, pr) / 0.045 + 0.9 * n(p * 0.8) + 0.25 * n(p * 3.0);
	float sul = (0.5 - 0.5 * cos(u * 6.2832)) * rastelo * 0.006;
	float v = dot(p, vec2(0.83, 0.55)) / 0.085 + 2.2 * n(p * 0.6 + 31.0);
	float mar = sin(v * 6.2832 + 1.3 * sin(v * 3.1)) * 0.004 * marolas * smoothstep(0.35, 0.7, n(p * 0.25 + 9.0));
	return (sul + mar) * calmo * near;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = -NORMAL.xz / max(NORMAL.y, 0.18);
	alt = altura(wp.xz);
	VERTEX.y += alt;
	wp.y += alt;
}
void fragment() {
	vec2 p = wp.xz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float pixel = max(fwidth(p.x), fwidth(p.y));
	float e = 0.028 + dist * 0.0012;
	float m = mapa(p);
	vec2 uv = (p-area.xy) / area.zw;
	vec2 peso = smoothstep(vec2(0.0), vec2(0.02), min(uv,1.0-uv));
	float compacta = textureLod(densidade, uv, 0.0).r * peso.x * peso.y;
	float solidez = 1.0 - 0.38 * compacta;
	float perto = clamp(1.3 - dist * 0.05, 0.25, 1.0);
	float near = clamp(1.6 - dist * 0.09, 0.0, 1.0) * (1.0 - smoothstep(0.014, 0.048, pixel));
	vec2 g = vec2(altura(p + vec2(e, 0.0)) - altura(p - vec2(e, 0.0)), altura(p + vec2(0.0, e)) - altura(p - vec2(0.0, e))) / (2.0 * e);
	g += slope;
	float ef = 0.006;
	float f0 = 0.0;
	if (near > 0.0 && abs(m) < 0.00834) {
		f0 = fino(p, m, near);
		g += vec2(fino(p + vec2(ef, 0.0), m, near) - f0, fino(p + vec2(0.0, ef), m, near) - f0) / ef;
	}
	vec4 t1 = texture(relevo, p / 1.3);
	vec4 t2 = texture(relevo, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 0.37);
	g -= (t1.xy * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.55 * perto * solidez;
	g -= (t2.xy * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.35 * perto * solidez;
	// cada grão um nada inclinado: de perto a superfície fica granulada na luz rasante
	float gr = 1.0 - smoothstep(0.0010, 0.0036, pixel);
	vec2 cel = floor(p * 420.0);
	g += (vec2(h(cel + 3.1), h(cel + 8.7)) - 0.5) * 0.9 * gr * solidez;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 1.0, -g.y)), 0.0)).xyz);
	// cavado mostra areia mais úmida; a borda levantada é solta e clara; o fundo dos sulcos guarda umidade
	float dig = clamp(-m * 16.0, 0.0, 1.0);
	float solta = clamp(m * 22.0, 0.0, 1.0);
	float sulco = rastelo > 0.0 ? clamp(1.0 - f0 / max(0.006 * rastelo * near, 0.0001), 0.0, 1.0) * rastelo * near * (1.0-smoothstep(0.0,0.00834,abs(m))) : 0.0;
	float wet = clamp(umido * (0.55 + 0.45 * n(p * 0.6 + 2.0)) + dig * 0.62 + sulco * 0.25 - solta * 0.4, 0.0, 1.0);
	vec3 c = mix(seca, seca * vec3(0.90, 0.87, 0.82), n(p * 0.45 + 11.0));
	c *= 0.94 + 0.12 * n(p * 0.12 + 40.0);
	c = mix(c, umida, wet);
	c = mix(c, seca * 1.05, solta * 0.5);
	if (mineral_on) {
		// Albedo medido da amostra em espaço linear. Mantém a cor local
		// de cada praia e quebra a repetição por rotação e escala.
		vec3 areia = texture(mineral,p / 2.7).rgb;
		vec3 areia2 = texture(mineral,mat2(vec2(0.6,0.8),vec2(-0.8,0.6))*p / 1.17).rgb;
		vec3 variacao = mix(areia, areia2, 0.18 + 0.63 * n(p * 0.8)) / vec3(0.150,0.118,0.078);
		c *= mix(vec3(1.0), clamp(variacao,vec3(0.46),vec3(1.85)), 0.72 * solidez);
	}
	c *= 1.0 - compacta * (0.055 + 0.09 * wet);
	// grãos: quartzo claro, feldspato rosado, minerais escuros e lasca de concha, em duas escalas
	float grao = h(cel);
	float tipo = h(cel + 17.0);
	vec3 gc = tipo < 0.08 ? vec3(0.34, 0.27, 0.20) : tipo < 0.18 ? vec3(1.05, 0.86, 0.74) : tipo < 0.22 ? vec3(1.18, 1.14, 1.06) : vec3(1.0);
	c *= mix(vec3(1.0), gc * (1.0 + (grao - 0.5) * 0.34), gr);
	float gr2 = clamp(1.2 - pixel * 700.0, 0.0, 1.0);
	c *= 1.0 + (h(floor(p * 1100.0)) - 0.5) * 0.22 * gr2;
	c *= 0.80 + 0.30 * t1.a;
	float brilho = step(0.991, h(cel + 5.0)) * gr;
	// A umidade aparece primeiro no fundo comprimido da pegada.
	// A crista recém-empurrada continua clara e difusa.
	float film = smoothstep(0.34,0.82, wet + 0.24 * compacta) * compacta * (1.0 - solta);
	ALBEDO = c * (1.0 - 0.12 * film);
	ROUGHNESS = mix(mix(0.96, 0.62, wet) - compacta*(0.055 + 0.065*wet) - 0.17*film, 0.35, brilho);
	SPECULAR = 0.22 + 0.15 * wet + 0.13*film + 0.49 * brilho;
	AO = clamp(1.0 - dig * 0.45 - sulco * 0.35, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.3;
}
