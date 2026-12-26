shader_type canvas_item;
render_mode unshaded, blend_disabled;
// O placar entra depois desta passagem. Ganho local só nas frequências
// intermediárias, sem aumentar os degraus das linhas brancas e arquibancadas.
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_nearest;
uniform int look = 0;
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
	// Curvas após o AgX. Mantém neutros a linha, o branco da bola e a rede.
	float skin = smoothstep(0.005,0.085,c.r-c.g)*smoothstep(-0.02,0.04,c.g-c.b);
	float shadow = smoothstep(0.015,0.16,mid)*(1.-smoothstep(0.20,0.54,mid));
	float light = smoothstep(0.42,0.82,mid)*(1.-smoothstep(0.88,1.0,mid));
	float amount = look==2 ? 1.0 : (look==1 ? 0.40 : 0.27);
	vec3 tint = shadow*vec3(-0.013,0.005,0.028) + light*vec3(0.024,0.008,-0.021);
	c += tint*amount*(1.-0.58*skin);
	float saturation = look==2 ? 0.91 : (look==1 ? 1.10 : 1.015);
	c = mix(vec3(luma(c)),c,mix(saturation,1.0,skin*0.82));
	c += (mid-0.43)*mid*(1.-mid)*(look==1 ? 0.23 : 0.145);
	c += shadow*(look==2 ? 0.012 : 0.003);
	vec2 p = (uv-0.5)*vec2(1.5,1.25);
	float rim = smoothstep(0.18,1.0,dot(p,p));
	c *= 1.0 - (look==2 ? 0.112 : 0.053) * rim;
	if (look==3) { c = textureLod(frame, uv, 0.).rgb; }
	COLOR = vec4(clamp(c,0.,1.),1.);
}
