shader_type canvas_item;
// Cabeça do ensaio sobre o corpo inteiro. O retrato quadrado já traz pescoço, trapézio e peito da mesma
// pessoa: ele some aos poucos abaixo da clavícula e deixa o corpo aparecer.
uniform float chin = 0.68;
uniform bool whole = false;   // só o retrato na janela: nada some

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (!whole) {
		float across = abs(UV.x - 0.5);
		// A linha de corte desce do trapézio para o esterno, como a gola de uma camisa.
		float line = mix(0.175, 0.055, smoothstep(0.10, 0.30, across));
		float low = 1.0 - smoothstep(chin + line, chin + line + 0.075, UV.y);
		float side = 1.0 - smoothstep(0.27, 0.40, across);
		c.a *= low * mix(1.0, side, smoothstep(chin - 0.02, chin + 0.06, UV.y));
	}
	COLOR = c;
}
