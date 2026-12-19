shader_type canvas_item;
render_mode unshaded;

uniform bool monochrome = false;

// As máscaras, o letreiro e as bandeiras usam a própria paleta. Este
// tratamento age só nos pixels das fotografias em resolução de exibição.
void fragment() {
	if (TEXTURE_PIXEL_SIZE.x < 0.01) {
		vec2 step_uv = TEXTURE_PIXEL_SIZE * 0.85;
		vec3 c = COLOR.rgb;
		vec3 blur = texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).rgb;
		blur += texture(TEXTURE, UV - vec2(step_uv.x, 0.0)).rgb;
		blur += texture(TEXTURE, UV + vec2(0.0, step_uv.y)).rgb;
		blur += texture(TEXTURE, UV - vec2(0.0, step_uv.y)).rgb;
		c += clamp(c - blur * 0.25, vec3(-0.055), vec3(0.055)) * 0.38;
		float luma = dot(c, vec3(0.27, 0.62, 0.11));
		vec3 film = mix(vec3(luma), c, monochrome ? 0.0 : 0.84);
		film = mix(film, smoothstep(vec3(0.02), vec3(0.98), film), 0.31);
		float shadow = 1.0 - smoothstep(0.035, 0.46, luma);
		float light = smoothstep(0.57, 1.0, luma);
		film += shadow * vec3(0.003, 0.012, 0.032);
		film += light * vec3(0.007, -0.015, -0.032);
		COLOR.rgb = clamp(film, 0.0, 1.0);
	}
}
