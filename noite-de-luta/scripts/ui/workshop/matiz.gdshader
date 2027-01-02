shader_type canvas_item;
// O quadro de cor da Oficina. bar = 1 é a régua do matiz; 0 é saturação (para a direita) e brilho (para cima).

uniform float hue = 0.0;
uniform float bar = 0.0;

vec3 spin(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0, 1.0) / 3.0) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec3 flat_ = mix(vec3(1.0), spin(hue), UV.x) * (1.0 - UV.y);
	COLOR = vec4(mix(flat_, spin(UV.x), bar), 1.0);
}
