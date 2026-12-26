shader_type canvas_item;
// Cabeça do ensaio sobre o corpo inteiro. O retrato quadrado já traz o mesmo
// busto: ele some aos poucos abaixo do pescoço e deixa o corpo aparecer.
uniform float chin = 0.68;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float low = 1.0 - smoothstep(0.78, 0.90, UV.y);
	float below = smoothstep(chin - 0.02, chin + 0.10, UV.y);
	float side = 1.0 - smoothstep(0.34, 0.47, abs(UV.x - 0.5));
	c.a *= low * mix(1.0, side, below);
	COLOR = c;
}
