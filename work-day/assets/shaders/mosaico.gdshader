// Censura com mosaico (opção do menu): pixeliza a tela inteira em blocos de `cell` pixels.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float cell = 26.0;

void fragment() {
	vec2 step_uv = SCREEN_PIXEL_SIZE * cell;
	vec2 uv = (floor(SCREEN_UV / step_uv) + 0.5) * step_uv;
	COLOR = vec4(texture(screen_tex, uv).rgb, 1.0);
}
