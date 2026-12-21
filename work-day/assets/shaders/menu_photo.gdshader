shader_type canvas_item;
render_mode unshaded;

// Painel serigrafado. Na troca de empresa, a foto aparece como uma persiana abrindo.
uniform sampler2D previous : source_color, filter_linear;
uniform float reveal : hint_range(0.0,1.0) = 1.0;
void fragment() {
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	float unit = max(1920.0 * SCREEN_PIXEL_SIZE.x, 1080.0 * SCREEN_PIXEL_SIZE.y);
	vec2 p = (px - 0.5 / SCREEN_PIXEL_SIZE) * unit + vec2(960.0,540.0);
	float grain = fract(52.982 * fract(dot(floor(px), vec2(0.06711056,0.00583715)))) - 0.5;
	float edge = p.x + p.y * 0.133 + grain * 1.1;
	vec3 photo = texture(TEXTURE, UV).rgb;
	if (reveal < 1.0) {
		float band = fract(p.y / 76.0);
		float angle = clamp(reveal * 1.3 - 0.295 * SCREEN_UV.x, 0.0, 1.0);
		float mask = smoothstep(band - 0.015, band + 0.015, angle);
		photo = mix(texture(previous, UV).rgb, photo, mask);
		photo *= 1.0 - 0.28 * (1.0 - smoothstep(0.0, 0.16, abs(band - angle)));
	}
	photo *= vec3(1.06,1.02,0.96);
	photo += grain * 0.016;
	// Bordas de impressão deslocadas na diagonal. A área da luz do dia permanece livre.
	float dots = length(fract(p / 8.0) - 0.5);
	float halftone = 1.0 - smoothstep(0.18, 0.31, dots);
	vec3 ink = vec3(0.048, 0.152, 0.169);
	ink += vec3(0.035,0.066,0.063) * halftone * step(748.0, edge);
	ink += grain * 0.039;
	float boundary = edge - 848.0;
	vec3 color = mix(ink, photo, smoothstep(-1.0, 0.5, boundary));
	if (boundary > 0.0 && boundary < 8.0) {
		color = vec3(1.0,0.745,0.255) + grain * 0.03;
	} else if (boundary >= 8.0 && boundary < 13.0) {
		color = vec3(0.94,0.277,0.157);
	} else if (boundary >= 13.0 && boundary < 72.0) {
		color = mix(color, ink, 0.66 * step(dots,0.44*(72.0-boundary)/59.0));
	}
	COLOR = vec4(color, 1.0);
}
