shader_type spatial;
// Papéis de parede e murais da casa: 0 dunas, 1 mata, 2 leque dourado, 3 olhos, 4 mural do muro, 5 arcos.
render_mode cull_disabled, diffuse_burley;
#include "reality_corte.gdshaderinc"
uniform int tipo = 0;
uniform vec3 a : source_color = vec3(0.93, 0.70, 0.50);
uniform vec3 b : source_color = vec3(0.85, 0.42, 0.26);
uniform vec3 c : source_color = vec3(0.98, 0.86, 0.66);
uniform vec3 d : source_color = vec3(0.45, 0.18, 0.14);
varying vec3 nn;

void vertex() {
	CORTE_VERTEX
	nn = NORMAL;
}

float lam(vec2 p, float ang, float s, float larg) {
	p = vec2(cos(ang) * p.x + sin(ang) * p.y, -sin(ang) * p.x + cos(ang) * p.y) / s;
	float w = larg * (1.0 - p.y) * sqrt(max(p.y, 0.0)) * 2.0;
	return (p.y > 0.0 && p.y < 1.0) ? w - abs(p.x) : -1.0;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	if (cortado()) {
		discard;
	}
	vec2 u = vec2(abs(nn.x) > 0.5 ? wpos.z : wpos.x, wpos.y);
	float px = max(fwidth(u.x), fwidth(u.y)) + 0.0005;
	vec3 col = a;
	float rg = 0.82;
	float mt = 0.0;
	if (tipo == 0) {
		col = mix(c, a, smoothstep(0.6, 2.8, u.y));
		vec2 s = vec2(mod(u.x, 10.0) - 6.0, u.y - 1.95);
		col = mix(col, b * 1.1, smoothstep(px, -px, length(s) - 0.55));
		col = mix(col, c, smoothstep(px, -px, abs(length(s) - 0.72) - 0.012) * 0.8);
		for (int i = 0; i < 5; i++) {
			float f = float(i);
			float y = 1.55 - f * 0.27 + 0.20 * sin(u.x * (0.55 + f * 0.13) + f * 2.1) + 0.06 * sin(u.x * 1.7 + f);
			vec3 k = mix(mix(a, b, 0.25 + f * 0.17), d, max(0.0, f - 2.0) * 0.28);
			k *= 1.0 - 0.10 * smoothstep(0.3, 0.0, y - u.y) + 0.05 * sin((y - u.y) * 60.0) * smoothstep(0.02, 0.0, px);
			col = mix(col, k, smoothstep(-px, px, y - u.y));
		}
	} else if (tipo == 1) {
		col = mix(a * 0.75, a * 1.1, smoothstep(0.0, 3.0, u.y));
		for (int q = 0; q < 3; q++) {
			float esc = 0.95 - float(q) * 0.16;
			vec2 g = u / esc + float(q) * vec2(0.37, 0.61);
			vec2 id0 = floor(g);
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 id = id0 + vec2(float(i), float(j));
					vec2 o = id + 0.5 + 0.35 * (vec2(h12(id + float(q)), h12(id + 7.0)) - 0.5);
					float an = (h12(id + 3.0) - 0.5) * 3.4;
					for (int k = -2; k <= 2; k++) {
						float l = lam(g - o, an + float(k) * 0.45, 0.95 - 0.10 * abs(float(k)), 0.13);
						if (l > 0.0) {
							vec3 lc = mix(mix(b, c, h12(id + 11.0)), d, 0.45 - 0.2 * float(q));
							col = lc * (0.82 + 0.22 * smoothstep(0.0, 0.03, l));
						}
					}
				}
			}
		}
	} else if (tipo == 2) {
		vec2 g = vec2(u.x / 0.5, u.y / 0.25);
		float lin = mod(floor(g.y), 2.0);
		float best = 9.0;
		for (int j = 0; j < 3; j++) {
			float ry = floor(g.y) - float(j);
			vec2 ce = vec2((floor(g.x + 0.5 * mod(ry, 2.0)) + 0.5 - 0.5 * mod(ry, 2.0)) * 0.5, ry * 0.25);
			float r = length(u - ce);
			if (r < 0.25) {
				best = r;
				break;
			}
		}
		float an = abs(fract(best / 0.05) - 0.5) * 0.05;
		float fio = smoothstep(0.0045 + px, 0.002, 0.025 - an) * smoothstep(0.03, 0.01, px);
		col = mix(a, a * 0.8, smoothstep(0.0, 0.25, best));
		col = mix(col, c, fio);
		mt = fio * 0.7;
		rg = mix(0.75, 0.35, fio);
	} else if (tipo == 3) {
		vec2 g = vec2(u.x, u.y) / 0.62;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 id = floor(g);
		vec2 q = fract(g) - 0.5;
		float olho = abs(q.y) - 0.24 * (1.0 - 6.5 * q.x * q.x);
		float pp = px / 0.62;
		col = mix(a, c, smoothstep(pp, -pp, olho));
		vec2 pup = q - 0.05 * (vec2(h12(id), h12(id + 5.0)) - 0.5) * 2.0;
		col = mix(col, b, smoothstep(pp, -pp, max(length(pup) - 0.15, olho)));
		col = mix(col, d, smoothstep(pp, -pp, length(pup) - 0.07));
	} else if (tipo == 4) {
		float m = floor(u.x / 4.0);
		vec2 q = vec2(mod(u.x, 4.0) - 2.0, u.y);
		float k = h12(vec2(m, 3.0));
		col = a;
		float o1 = k < 0.5 ? length(q - vec2(0.4, 0.0)) : length(q - vec2(-1.0, 4.0));
		col = mix(col, b, smoothstep(px, -px, o1 - 2.6));
		col = mix(col, c, smoothstep(px, -px, o1 - 1.9));
		col = mix(col, d, smoothstep(px, -px, o1 - 1.2));
		col = mix(col, a, smoothstep(px, -px, o1 - 0.5));
		col *= 0.93 + 0.10 * vn(u * 3.0);
	} else {
		float m = mod(u.x, 1.1) - 0.55;
		float arco = u.y < 1.6 ? abs(m) : length(vec2(m, u.y - 1.6));
		float r = floor(arco / 0.11);
		vec3 k = r < 1.0 ? d : (r < 2.0 ? c : (r < 3.0 ? b : (r < 4.0 ? c : a)));
		col = k;
	}
	ALBEDO = col;
	ROUGHNESS = rg;
	METALLIC = mt;
	SPECULAR = 0.3;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	LUZ_DA_CASA
}
