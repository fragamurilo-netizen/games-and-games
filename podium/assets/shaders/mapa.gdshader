shader_type canvas_item;
// Mapa da escolha do país: as bordas da direita e de baixo se desmancham no cenário do estúdio.

void fragment() {
	COLOR.a *= 1.0 - smoothstep(0.50, 0.70, SCREEN_UV.x);
	COLOR.a *= 1.0 - smoothstep(0.55, 0.67, SCREEN_UV.y);
}
