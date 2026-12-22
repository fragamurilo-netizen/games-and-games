shader_type spatial;
// Mosaico de censura: um cartão virado para a câmera que mostra o que está atrás dele em blocos.
// Lê a tela já renderizada (opacos), então serve para qualquer coisa: corpos, mãos, um monitor.
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
// tamanho do bloco em pixels da tela (cresce um pouco com a resolução no script)
uniform float cell_px = 14.0;
// borda: quanto da beirada do cartão se desfaz (0 a 0,5)
uniform float edge = 0.12;
uniform float alpha = 1.0;

void vertex() {
	// sempre de frente para a câmera, mantendo a escala do nó
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 vp = VIEWPORT_SIZE;
	vec2 cell = vec2(cell_px) / vp;
	vec2 suv = (floor(SCREEN_UV / cell) + 0.5) * cell;
	vec3 c = textureLod(screen_tex, suv, 0.0).rgb;
	// uma leve grade entre os blocos, como o mosaico da TV
	vec2 f = fract(SCREEN_UV / cell);
	float grid = step(0.94, max(f.x, f.y));
	c *= 1.0 - 0.08 * grid;
	// beirada em degraus de bloco (sem borda lisa, que entregaria o recorte)
	vec2 d = abs(UV - 0.5) * 2.0;
	float r = max(d.x, d.y);
	float n = fract(sin(dot(floor(SCREEN_UV / cell), vec2(12.9898, 78.233))) * 43758.5453);
	float keep = step(r, 1.0 - edge * n * 2.0);
	ALBEDO = c;
	ALPHA = keep * alpha;
}
