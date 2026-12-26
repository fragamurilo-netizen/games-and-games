shader_type spatial;
// Telão de LED: imagem do SubViewport, ou desenho animado quando `imagem_ligada` = 0.
render_mode cull_back, unshaded, fog_disabled;
#include "reality_corte.gdshaderinc"
uniform sampler2D imagem : source_color, filter_linear_mipmap, repeat_disable;
uniform float imagem_ligada = 1.0;
uniform vec3 c1 : source_color = vec3(0.95, 0.35, 0.16);
uniform vec3 c2 : source_color = vec3(0.10, 0.10, 0.30);
uniform vec2 leds = vec2(440.0, 248.0);
uniform float forca = 1.0;

void vertex() {
	CORTE_VERTEX
}

void fragment() {
	if (cortado()) {
		discard;
	}
	vec3 col;
	if (imagem_ligada > 0.5) {
		col = texture(imagem, UV).rgb;
		col += c1 * 0.05 * smoothstep(0.02, 0.0, abs(fract(TIME * 0.11) - UV.x * 0.7 - UV.y * 0.3));
	} else {
		vec2 p = (UV - 0.5) * vec2(leds.x / leds.y, 1.0);
		float r = length(p);
		float a = atan(p.y, p.x);
		float raios = smoothstep(-0.1, 0.1, sin(a * 12.0 + TIME * 0.4));
		col = mix(c2, c1, raios * 0.55 * smoothstep(1.3, 0.2, r));
		col = mix(col, vec3(1.0, 0.82, 0.35), smoothstep(0.03, 0.0, abs(r - 0.30 - 0.02 * sin(TIME * 2.0))));
		col = mix(col, vec3(1.0, 0.95, 0.85), smoothstep(0.13, 0.12, r));
		col = mix(col, c2 * 0.4, smoothstep(0.065, 0.06, r));
	}
	vec2 g = UV * leds;
	float fw = max(fwidth(g.x), fwidth(g.y));
	vec2 f = abs(fract(g) - 0.5);
	float led = mix(1.0 - 0.45 * smoothstep(0.30, 0.48, max(f.x, f.y)), 0.92, smoothstep(0.3, 0.8, fw));
	ALBEDO = col * led * 1.15 * forca;
}
