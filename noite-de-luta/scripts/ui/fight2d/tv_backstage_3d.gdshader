shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, fog_disabled;
#include "cor_saida.gdshaderinc"
// Corredor de serviço da arena: bloco de concreto pintado, piso polido e teto. A malha vem nas medidas do cenário
// (1 unidade = 21,5 cm) e o UV traz comprimento e altura, então a junta do bloco tem o tamanho de verdade.

uniform int part = 0; // 0 parede, 1 piso, 2 teto
uniform vec3 low : source_color, color_conversion_disabled = vec3(0.17, 0.18, 0.20);
uniform vec3 high : source_color, color_conversion_disabled = vec3(0.55, 0.55, 0.53);
uniform vec3 band : source_color, color_conversion_disabled = vec3(0.65, 0.12, 0.12);
// Luminárias do teto: altura, passo entre elas, comprimento e meia largura.
uniform vec4 lamps : source_color, color_conversion_disabled = vec4(12.3, 9.0, 5.6, 0.5);
uniform vec3 lamp_tint : source_color, color_conversion_disabled = vec3(1.0, 0.95, 0.87);
uniform float gloss = 1.0;
varying vec3 at;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
}

void wall(vec2 q, out vec3 color, out float rough, out vec2 bump) {
	vec2 size = vec2(1.86, 0.93);
	vec2 g = q / size;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 f = fract(g) - 0.5;
	vec2 e = (vec2(0.5) - abs(f)) * size;
	// Longe, a junta some antes de virar ruído.
	float keep = 1.0 - smoothstep(0.10, 0.34, max(fwidth(q.x), fwidth(q.y)));
	float joint = smoothstep(0.012, 0.07, min(e.x, e.y));
	bump = -sign(f) * (1.0 - smoothstep(vec2(0.0), vec2(0.10), e)) * 0.55 * keep;
	color = mix(low, high, step(4.65, q.y));
	color = mix(color, band, step(4.65, q.y) * step(q.y, 5.25));
	color *= mix(1.0, mix(0.70, 1.0, joint), keep);
	color *= 0.94 + 0.08 * hash(floor(g));
	float dirt = noise(q * 0.8) * 0.6 + noise(q * 3.1) * 0.4;
	color *= mix(0.62, 1.0, smoothstep(0.0, 2.6, q.y + dirt * 1.6));
	color *= 0.90 + 0.14 * dirt;
	rough = 0.50 + 0.25 * dirt;
}

void fragment() {
	vec3 color;
	float rough = 0.7;
	vec2 bump = vec2(0.0);
	if (part == 0) {
		wall(UV, color, rough, bump);
		SPECULAR = 0.35;
	} else if (part == 1) {
		vec2 q = at.xz;
		float wear = noise(q * 0.55) * 0.55 + noise(q * 2.3) * 0.30 + noise(q * 9.0) * 0.15;
		color = vec3(0.155, 0.157, 0.160) * (0.72 + 0.56 * wear);
		// Faixas pintadas dos dois lados, gastas no meio, e a junta de dilatação.
		float line = smoothstep(0.17, 0.12, abs(abs(q.y) - 4.6));
		color = mix(color, band * 0.85, line * smoothstep(0.25, 0.55, wear + 0.18));
		float cut = min(abs(fract(q.x / 14.0) - 0.5) * 14.0, 1.0);
		color *= mix(0.45, 1.0, smoothstep(0.02, 0.07, cut));
		rough = mix(0.22, 0.52, wear);
		SPECULAR = 0.5;
		// As luminárias no piso polido: o raio espelhado encontra o teto e a mancha abre com a aspereza.
		vec3 ray = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		if (ray.y > 0.02) {
			vec3 hit = at + ray * (lamps.x / ray.y);
			float soft = 0.35 + 2.2 * rough;
			float along = abs(fract(hit.x / lamps.y) - 0.5) * lamps.y - (lamps.y - lamps.z) * 0.5;
			float glow = smoothstep(-soft, soft, along) * (1.0 - smoothstep(lamps.w, lamps.w + soft, abs(hit.z)));
			float fresnel = 0.045 + 0.75 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
			EMISSION = lamp_tint * glow * fresnel * (1.0 - rough) * 1.5 * gloss;
		}
	} else {
		float wear = noise(at.xz * 0.9);
		color = vec3(0.055, 0.057, 0.062) * (0.8 + 0.4 * wear);
		rough = 0.85;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	NORMAL_MAP = vec3(bump * 0.5 + 0.5, 1.0);
	COR_SAIDA_LUZ
}
