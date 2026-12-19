shader_type canvas_item;
render_mode unshaded;
// Serigrafia de duas tintas na borda do cenário. O centro da foto fica livre.
void fragment() {
	vec3 photo = texture(TEXTURE, UV).rgb;
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	float unit = 1080.0 * SCREEN_PIXEL_SIZE.y;
	float x = (px.x - 0.5/SCREEN_PIXEL_SIZE.x)*unit + 960.0;
	float y = SCREEN_UV.y;
	float edge = x + 130.0 * y;
	vec3 ink = mix(vec3(0.035, 0.12, 0.14), vec3(0.07, 0.20, 0.22), (1.0-y)*0.75);
	float grain = fract(52.982 * fract(dot(floor(px), vec2(0.06711056,0.00583715))))-0.5;
	float fade = smoothstep(590.0, 1220.0, edge);
	float stipple = 1.0 - smoothstep(0.12,0.33,length(fract(px*unit/8.0)-0.5));
	float mask = (1.0 - smoothstep(710.0, 940.0, edge)) * smoothstep(595.0, 810.0, edge);
	photo *= vec3(1.08,1.03,0.97) * (1.0 - 0.38 * smoothstep(0.58,1.0,y));
	photo *= 0.78 + 0.22*smoothstep(0.0,0.23,y);
	vec3 col = mix(ink, photo, 0.07 + 0.93*fade);
	col += vec3(0.09,0.12,0.11) * stipple * mask;
	col += grain * (0.036 - 0.025*fade);
	COLOR = vec4(col,1.0);
}
