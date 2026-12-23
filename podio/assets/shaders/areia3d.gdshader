shader_type spatial;
render_mode cull_disabled;
#include "toon.gdshaderinc"
// Areia de verdade: a altura vem de um mapa que o jogo deforma (pegadas, mergulhos, quiques) mais ondulação própria.
uniform sampler2D marcas : filter_linear, repeat_disable;
uniform vec4 area = vec4(-7.0, -11.0, 14.0, 22.0);   // canto e tamanho do mapa, em metros
uniform vec2 px = vec2(0.0025, 0.0016);
uniform vec3 seca : source_color = vec3(0.90, 0.80, 0.61);
uniform vec3 umida : source_color = vec3(0.63, 0.50, 0.33);
uniform sampler2D relevo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ondula = 0.022;
uniform float borda = 0.0;           // 1 = pano grande em volta, sem mapa
varying vec3 wp;
varying float alt;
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
	return ((n(p * 0.9) - 0.5) * 1.1 + (n(p * 2.6 + 7.0) - 0.5) * 0.7 + (n(p * 6.3 + 3.0) - 0.5) * 0.3) * ondula * 2.0;
}
float altura(vec2 p) { return base(p) + mapa(p); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	alt = altura(wp.xz);
	VERTEX.y += alt;
	wp.y += alt;
}
void fragment() {
	vec2 p = wp.xz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float e = 0.028 + dist * 0.0012;
	float m = mapa(p);
	vec2 g = vec2(altura(p + vec2(e, 0.0)) - altura(p - vec2(e, 0.0)), altura(p + vec2(0.0, e)) - altura(p - vec2(0.0, e))) / (2.0 * e);
	vec4 t1 = texture(relevo, p / 1.3);
	vec4 t2 = texture(relevo, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 0.37);
	float perto = clamp(1.3 - dist * 0.05, 0.25, 1.0);
	g -= (t1.xy * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.55 * perto;
	g -= (t2.xy * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.35 * perto;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x, 1.0, -g.y)), 0.0)).xyz);
	// cavado mostra areia mais úmida; a borda levantada é solta e clara
	float dig = clamp(-m * 16.0, 0.0, 1.0);
	float solta = clamp(m * 22.0, 0.0, 1.0);
	vec3 c = mix(seca, seca * vec3(0.90, 0.87, 0.82), n(p * 0.45 + 11.0));
	c = mix(c, umida, dig * 0.62);
	c = mix(c, seca * 1.05, solta * 0.5);
	float gr = clamp(1.2 - fwidth(p.x) * 190.0, 0.0, 1.0);
	float grao = h(floor(p * 420.0));
	c *= 1.0 + (grao - 0.5) * 0.34 * gr;
	c = mix(c, vec3(0.32, 0.24, 0.17), step(0.985, grao) * 0.55 * gr);
	c *= 0.80 + 0.30 * t1.a;
	ALBEDO = c;
	ROUGHNESS = mix(0.96, 0.80, dig);
	SPECULAR = 0.22 + 0.7 * step(0.991, h(floor(p * 420.0) + 5.0)) * gr;
	AO = clamp(1.0 - dig * 0.45, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.25;
}
