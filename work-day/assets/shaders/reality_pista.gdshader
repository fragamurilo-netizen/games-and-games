shader_type spatial;
// Pista de dança em placas de LED sob acrílico. `ligada` acende o jogo de luz no compasso.
uniform vec3 cores[4] : source_color;
uniform float ligada = 0.0;
uniform float batida = 0.0;
uniform int estilo = 0;
uniform float ato = 0.0;
global uniform float cv_night;
varying vec3 w;
float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() {
	w = VERTEX;
}
#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	vec2 g = w.xz / 0.5;
	vec2 c = floor(g);
	vec2 f = abs(fract(g) - 0.5);
	float m = max(f.x, f.y);
	float fw = max(fwidth(g.x), fwidth(g.y));
	float junta = smoothstep(0.45 - fw, 0.47 + fw * 0.5, m);
	float b = batida;
	float passo = floor(b * 0.5);
	int k = int(floor(h(c + passo) * 4.0)) % 4;
	int k0 = int(floor(h(c + passo - 1.0) * 4.0)) % 4;
	vec3 col = mix(cores[k0], cores[k], smoothstep(0.0, 0.25, fract(b * 0.5)));
	vec2 p = c + 0.5;
	float forma = length(p);
	if (estilo == 1 || estilo == 5 || estilo == 8) {
		forma = p.y + 2.0*cos(p.x*0.66 + b*0.42);
	} else if (estilo == 3 || estilo == 6) {
		forma = abs(p.x) + abs(p.y);
		col = mix(cores[0],cores[3],mod(c.x+c.y,2.0));
	} else if (estilo == 4 || estilo == 9) {
		forma = max(abs(p.x),abs(p.y));
	} else if (estilo == 2 || estilo == 7) {
		forma += cos(atan(p.y,p.x)*6.0+b*0.6)*3.0;
	}
	float anel = 0.5 + 0.5 * sin(forma * 0.9 - b * (1.57 + 0.35*ato));
	float pulso = 0.35 + 0.65 * exp(-fract(b) * 3.0);
	float e = (0.18 + 0.82 * anel * (0.68 + h(c) * 0.32)) * pulso * (1.0 - smoothstep(0.18, 0.54, m));
	ALBEDO = mix(vec3(0.045, 0.045, 0.055), vec3(0.015), junta);
	ROUGHNESS = mix(0.13, 0.6, junta);
	SPECULAR = 0.6;
	vec3 parado = cores[int(mod(c.x + c.y, 2.0))] * 0.10 * (1.0 - smoothstep(0.2, 0.5, m));
	EMISSION = (col * e * 1.15 * ligada + parado * (1.0 - ligada) * (0.3 + cv_night)) * (1.0 - junta);
	LUZ_DA_CASA
}
