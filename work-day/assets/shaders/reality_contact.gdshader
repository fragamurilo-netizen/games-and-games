shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Cada segmento é a projeção no chão do tornozelo até a articulação dos dedos.
uniform vec4 left_foot;
uniform vec4 right_foot;
uniform vec2 weight;
varying vec2 floor_pos;

void vertex() {
	floor_pos = VERTEX.xz;
}

float shadow(vec2 p, vec4 foot, float w) {
	vec2 axis = foot.zw - foot.xy;
	float t = clamp(dot(p - foot.xy,axis) / max(dot(axis,axis),0.0001),-0.08,1.24);
	vec2 near = (p - foot.xy) - axis * t;
	float d = dot(near, near);
	return (0.43 * exp2(-d * 185.0) + 0.17 * exp2(-d * 33.0)) * w;
}

void fragment() {
	vec2 center = (left_foot.xy + right_foot.xy) * 0.5;
	vec2 r = (floor_pos - center) * vec2(1.04, 0.88);
	float soft = exp2(-dot(r,r)*9.5) * 0.21;
	float contact = max(shadow(floor_pos, left_foot, weight.x), shadow(floor_pos, right_foot, weight.y));
	float edge = 1.0 - smoothstep(0.73, 0.95, max(abs(floor_pos.x),abs(floor_pos.y)));
	ALBEDO = vec3(0.015, 0.012, 0.022);
	ALPHA = edge * (contact + soft) * (OUTPUT_IS_SRGB ? 0.86 : 1.0);
}
