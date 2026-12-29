shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Pano ao vento com a marca do circuito desenhada: três ondas e faixas.
uniform sampler2D marca : source_color, filter_linear_mipmap, repeat_enable, hint_default_transparent;
varying vec2 u2;
void vertex() { u2 = UV; vec3 o = MODEL_MATRIX[3].xyz; float a = UV.x * 0.6; VERTEX += NORMAL * (sin(TIME * 5.0 + UV.x * 5.0 + UV.y * 3.0 + o.x) * 0.05 + sin(TIME * 8.3 + UV.x * 9.0) * 0.02) * a; }
void fragment() {
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec4 m = texture(marca, vec2(FRONT_FACING ? 1.0 - u2.x : u2.x, u2.y));
	c = mix(c, vec3(0.92, 0.9, 0.85), m.a);
	ALBEDO = c; ROUGHNESS = 0.8; BACKLIGHT = c * 0.4;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
