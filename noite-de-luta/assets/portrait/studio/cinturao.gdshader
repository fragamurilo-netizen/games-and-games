shader_type canvas_item;
// A foto do cinturão 3D da casa na cintura do atleta; a luz do ensaio cai para os lados do corpo.
uniform sampler2D belt : filter_linear_mipmap, repeat_disable;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	vec4 c = texture(belt, UV);
	c.rgb *= mix(0.5, 1.0, pow(max(0.0, 1.0 - x * x), 0.35));
	COLOR = c;
}
