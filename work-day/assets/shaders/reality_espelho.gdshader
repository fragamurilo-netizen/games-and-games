shader_type spatial;
// Espelho. Com `ativo` usa a imagem do SubViewport planar; sem ela, desenha o volume do cômodo (piso, paredes e
// forro na luz calculada da casa) no ponto onde o olhar refletido bate: de longe parece a sala, não um céu cinza.
render_mode cull_back;
#include "reality_corte.gdshaderinc"
uniform sampler2D imagem : filter_linear, repeat_disable;
uniform float ativo = 0.0;
uniform vec3 tom : source_color = vec3(0.94, 0.97, 0.96);
uniform vec3 sala_min = vec3(0.0);
uniform vec3 sala_max = vec3(0.0);
uniform vec3 cor_piso : source_color = vec3(0.5);
uniform vec3 cor_parede : source_color = vec3(0.7);

void vertex() {
	CORTE_VERTEX
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	if (cortado()) {
		discard;
	}
	vec2 b = min(UV, 1.0 - UV);
	float bis = smoothstep(0.0, 0.012, min(b.x, b.y));
	vec3 img = vec3(0.0);
	float tem = 0.0;
	if (ativo > 0.5) {
		img = texture(imagem, UV).rgb;
		tem = 1.0;
	} else if (sala_max.x > sala_min.x) {
		vec3 o = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
		o = clamp(o, sala_min + 0.01, sala_max - 0.01);
		vec3 q = max((sala_min - o) / (r + 1e-5), (sala_max - o) / (r + 1e-5));
		float t = min(q.x, min(q.y, q.z));
		vec3 h = o + r * t;
		vec3 n = t == q.y ? vec3(0.0, -sign(r.y), 0.0) : (t == q.x ? vec3(-sign(r.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(r.z)));
		vec3 cor = n.y > 0.5 ? cor_piso : (n.y < -0.5 ? vec3(0.62) : cor_parede);
		// quina de parede escurece, rodapé claro, e uma faixa de móveis em sombra rente ao chão
		vec3 d = min(h - sala_min, sala_max - h);
		float quina = t == q.y ? min(d.x, d.z) : min(d.y, t == q.x ? d.z : d.x);
		cor *= 0.62 + 0.38 * smoothstep(0.0, 0.7, quina);
		if (abs(n.y) < 0.5) {
			float u = t == q.x ? h.z : h.x;
			float bloco = vn(vec2(floor(u * 0.9), 3.0 + n.x));
			float movel = step(0.42, bloco) * (1.0 - smoothstep(0.55 + bloco * 0.7, 0.60 + bloco * 0.7, h.y)) * smoothstep(0.03, 0.10, abs(fract(u * 0.9) - 0.5) > 0.46 ? 0.0 : 0.2);
			cor = mix(cor, cor * (0.45 + 0.25 * bloco), movel * 0.7);
			cor = mix(cor, vec3(0.70), step(h.y, 0.09) * (1.0 - movel));
		}
		vec3 dif; vec3 bri; float lp; float ct; float dn;
		float w = luz_casa(h + n * 0.12, n, r, 0.9, dif, bri, lp, ct, dn);
		img = cor * mix(vec3(0.25), dif * 1.7, w);
		tem = 1.0;
	}
	ALBEDO = mix(tom * 0.80, vec3(0.0), tem);
	METALLIC = 1.0 - tem;
	ROUGHNESS = 0.03;
	SPECULAR = 0.2;
	EMISSION = img * tom * tem * mix(1.25, 0.93, bis);
}
