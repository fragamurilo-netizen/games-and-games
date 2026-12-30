shader_type canvas_item;
// Cabeça do ensaio sobre o corpo inteiro. O retrato quadrado já traz o mesmo
// busto: ele some aos poucos abaixo do pescoço e deixa o corpo aparecer.
uniform float chin = 0.68;
// Foto inteira de uma pessoa: os ombros dela ficam de fora e só o pescoço
// desce até o do corpo. Meia largura dele no quadro; 0 no retrato montado.
uniform float neck = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float low = 1.0 - smoothstep(0.78, 0.90, UV.y);
	float below = smoothstep(chin - 0.02, chin + 0.10, UV.y);
	float side = 1.0 - smoothstep(0.34, 0.47, abs(UV.x - 0.5));
	if (neck > 0.0) {
		float across = abs(UV.x - 0.5);
		float throat = 1.0 - smoothstep(neck * 0.80, neck * 1.04, across);
		low = 1.0 - smoothstep(chin + 0.035, chin + 0.125, UV.y);
		below = smoothstep(chin - 0.045, chin + 0.015, UV.y) * smoothstep(neck * 0.7, neck, across);
		side = throat;
	}
	c.a *= low * mix(1.0, side, below);
	COLOR = c;
}
