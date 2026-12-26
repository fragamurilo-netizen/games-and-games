shader_type spatial;
// Pastilha do fundo da piscina com cáustica animada e faixa mais escura na linha d'água.
render_mode cull_disabled;
global uniform float cv_night;
uniform vec3 a : source_color = vec3(0.10, 0.52, 0.62);
uniform vec3 b : source_color = vec3(0.32, 0.78, 0.80);
uniform vec3 luz : source_color = vec3(0.10, 0.70, 1.0);
varying vec3 w;
varying vec3 nn;
varying float rede;       // luz do sol dobrada pelas ondas: 1 = média

float h12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float caustica(vec2 p) {
	float t = TIME * 0.6;
	mat2 m = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 q = p * 1.7;
	float c = 1.0;
	vec2 i = q;
	for (int k = 0; k < 4; k++) {
		float tt = t * (1.0 - 0.28 / float(k + 1));
		i = q + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(q.x / (sin(i.x + tt) / 0.02), q.y / (cos(i.y + tt) / 0.02)) + 0.0001);
		q = m * q;
	}
	c = 1.17 - pow(c / 4.0, 1.4);
	return clamp(pow(abs(c), 7.0), 0.0, 1.6);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nn = NORMAL;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	vec2 uv = abs(nn.y) > 0.5 ? w.xz : (abs(nn.x) > 0.5 ? w.zy : w.xy);
	vec2 c = uv / 0.10;
	vec2 f = abs(fract(c) - 0.5);
	float fw = max(fwidth(c.x), fwidth(c.y));
	float junta = smoothstep(0.44, 0.47, max(f.x, f.y)) * (1.0 - smoothstep(0.25, 0.9, fw));
	float r = mix(h12(floor(c)), 0.5, smoothstep(0.4, 1.2, fw));
	vec3 col = mix(a, b, r * 0.75 + 0.12);
	col = mix(col, vec3(0.75, 0.86, 0.86), junta * 0.6);
	if (abs(nn.y) < 0.5 && w.y > -0.22) {
		col = mix(col, vec3(0.03, 0.22, 0.34), 0.75);
	}
	ALBEDO = col;
	ROUGHNESS = 0.35;
	SPECULAR = 0.1;                 // debaixo d'água o azulejo quase não espelha
	float cs = min(caustica(uv * 0.55 + 3.0), 1.2);
	rede = 0.62 + cs * 1.5;
	EMISSION = luz * col * (0.55 + cs * 1.1) * cv_night;
	LUZ_DA_CASA
}

// A rede clara é o próprio sol: some na sombra, na nuvem e à noite.
void light() {
	float k = LIGHT_IS_DIRECTIONAL ? rede : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * k;
}
