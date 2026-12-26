shader_type canvas_item;
// Cinturão em volta da cintura, projetado num cilindro visto de frente.
uniform sampler2D belt : filter_linear_mipmap, repeat_disable;

void fragment() {
	float x = clamp(UV.x * 2.0 - 1.0, -1.0, 1.0);
	float turn = asin(x);
	// As pontas sobem um pouco, como numa fita presa atrás do corpo.
	float rise = 0.13 * (1.0 - cos(turn));
	vec2 uv = vec2(0.5 + mix(x * 0.5, turn / PI, 0.45), (UV.y + rise) * 1.15 - 0.06);
	vec4 c = texture(belt, uv);
	if (uv.y > 1.0 || uv.y < 0.0) {
		c.a = 0.0;
	}
	c.rgb *= mix(0.42, 1.0, pow(max(0.0, 1.0 - x * x), 0.35));
	c.a *= smoothstep(1.0, 0.97, abs(x));
	COLOR = c;
}
