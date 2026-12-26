shader_type spatial;
// Folhagem: lâminas (alfa cheio) e cartões com ramos recortados. COLOR.a = quanto o vento mexe.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "reality_corte.gdshaderinc"
uniform bool cartao = false;
uniform float vento = 1.0;
varying float mexe;

void vertex() {
	mexe = COLOR.a;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + dot(wp.xz, vec2(0.35, 0.27));
	vec3 bal = vec3(sin(t) + 0.4 * sin(t * 2.7 + wp.y), 0.25 * sin(t * 1.9), cos(t * 0.8 + wp.x));
	VERTEX += bal * mexe * 0.045 * vento;
	CORTE_VERTEX
}

float folha(vec2 p, float a, vec2 o, float s) {
	p -= o;
	p = vec2(cos(a) * p.x + sin(a) * p.y, -sin(a) * p.x + cos(a) * p.y) / s;
	p.y -= 0.5;
	float w = 0.21 * (1.0 - 4.0 * p.y * p.y);
	return (abs(p.y) < 0.5 && abs(p.x) < w) ? 1.0 - 0.55 * smoothstep(0.03, 0.0, abs(p.x)) : 0.0;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	if (cortado()) {
		discard;
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	if (cartao) {
		float m = 0.0;
		float id = 0.0;
		for (int i = 0; i < 15; i++) {
			float f = float(i);
			float ang = f * 2.399;
			float r = 0.09 + 0.26 * sqrt(f / 15.0);
			float v = folha(UV - 0.5, ang - 1.57 + 0.5 * sin(f * 7.0), vec2(cos(ang), sin(ang)) * (r - 0.09), 0.24);
			if (v > 0.0) {
				m = v;
				id = fract(f * 0.618);
			}
		}
		if (m <= 0.0) {
			discard;
		}
		c *= mix(0.72, 1.22, id) * (0.6 + 0.4 * m);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.45;
	LUZ_DA_CASA
}
