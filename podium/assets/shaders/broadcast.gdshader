shader_type canvas_item;
render_mode unshaded, blend_disabled;
// O placar entra depois desta passagem. Ganho local só nas frequências
// intermediárias, sem aumentar os degraus das linhas brancas e arquibancadas.
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_nearest;
uniform float detail : hint_range(0.,1.) = 0.32;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dx = vec2(SCREEN_PIXEL_SIZE.x, 0.);
	vec2 dy = vec2(0., SCREEN_PIXEL_SIZE.y);
	vec3 c = textureLod(frame, uv, 0.).rgb;
	float mid = luma(c);
	float north = luma(textureLod(frame, uv-dy, 0.).rgb);
	float south = luma(textureLod(frame, uv+dy, 0.).rgb);
	float west = luma(textureLod(frame, uv-dx, 0.).rgb);
	float east = luma(textureLod(frame, uv+dx, 0.).rgb);
	float hi = max(max(north,south),max(west,east));
	float lo = min(min(north,south),min(west,east));
	float weight = (1.0 - smoothstep(0.095,0.32,hi-lo)) * smoothstep(0.03,0.18,mid);
	float signal = clamp(mid-(north+south+west+east)*0.25,-0.04,0.04);
	c += signal * weight * detail;
	// Curva suave no contraste dos meios-tons e queda discreta nas bordas da lente.
	c += (mid-0.46)*mid*(1.-mid)*0.135;
	vec2 p = (uv-0.5)*vec2(1.5,1.25);
	float rim = smoothstep(0.18,1.0,dot(p,p));
	c *= 1.0 - 0.096 * rim;
	COLOR = vec4(clamp(c,0.,1.),1.);
}
