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

// Folha com nervura, borda ondulada e ponta: devolve cobertura (x), posição de lado (y) e ao longo (z).
vec3 folha(vec2 p, float a, vec2 o, float s) {
	p -= o;
	p = vec2(cos(a) * p.x + sin(a) * p.y, -sin(a) * p.x + cos(a) * p.y) / s;
	p.x += 0.10 * (p.y - 0.5) * (p.y - 0.5) - 0.02;
	p.y -= 0.5;
	float w = 0.23 * (1.0 - 4.0 * p.y * p.y) * (1.0 - 0.45 * p.y);
	return (abs(p.y) < 0.5 && abs(p.x) < w) ? vec3(1.0, p.x / max(w, 0.02), p.y + 0.5) : vec3(0.0);
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	if (cortado()) {
		discard;
	}
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	if (cartao) {
		vec3 m = vec3(0.0);
		float id = 0.0;
		float giro = 0.0;
		for (int i = 0; i < 15; i++) {
			float f = float(i);
			float ang = f * 2.399;
			float r = 0.09 + 0.26 * sqrt(f / 15.0);
			float gi = ang - 1.57 + 0.5 * sin(f * 7.0);
			vec3 v = folha(UV - 0.5, gi, vec2(cos(ang), sin(ang)) * (r - 0.09), 0.25);
			if (v.x > 0.0) {
				m = v;
				id = fract(f * 0.618);
				giro = gi;
			}
		}
		if (m.x <= 0.0) {
			discard;
		}
		// cada folha tem tom próprio, nervura clara, base na sombra da de cima e vira para um lado
		float veio = smoothstep(0.10, 0.02, abs(m.y)) + 0.5 * smoothstep(0.16, 0.04, abs(fract(m.z * 6.0 - abs(m.y) * 1.2) - 0.5));
		c *= mix(0.62, 1.20, id) * mix(0.55, 1.05, smoothstep(0.0, 0.55, m.z)) * (1.0 + 0.16 * veio);
		c = mix(c, c * vec3(1.25, 1.10, 0.62), smoothstep(0.72, 1.0, id) * 0.6);
		vec3 tx = normalize(dFdx(VERTEX) + vec3(1e-6));
		vec3 lado = normalize(tx * cos(giro) + cross(NORMAL, tx) * sin(giro));
		NORMAL = normalize(NORMAL + lado * m.y * 0.55 + (id - 0.5) * 0.5 * cross(NORMAL, lado));
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = c;
	ROUGHNESS = 0.52;
	SPECULAR = 0.35;
	BACKLIGHT = c * vec3(0.55, 0.60, 0.25);
	LUZ_DA_CASA
}
