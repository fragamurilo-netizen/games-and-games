shader_type spatial;
// Filete orientado pelo vetor da queda em espaço da câmera. Há menos rastro
// olhando de cima, mais rastro de lado e uma ponta tênue na direção do vento.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;

global uniform vec4 cv_weather;
global uniform vec4 cv_breeze;
global uniform float cv_wind;
global uniform float cv_night;
varying float strength;

void vertex() {
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	float tilt = min(cv_wind * 0.032, 0.66);
	vec3 fall = mat3(VIEW_MATRIX) * normalize(vec3(cv_breeze.x * tilt, -1.0, cv_breeze.y * tilt));
	vec2 dir = normalize(fall.xy + vec2(0.0001));
	vec2 side = vec2(-dir.y, dir.x);
	float life = INSTANCE_CUSTOM.y;
	float spread = fract(INSTANCE_CUSTOM.w * 41.73 + float(INSTANCE_ID) * 0.618);
	float size = mix(0.62, 1.15, spread) * mix(0.57, 1.04, cv_weather.x);
	float trail = max(length(fall.xy), 0.08);
	vec2 offset = side * VERTEX.x - dir * VERTEX.y * trail;
	VERTEX = center + vec3(offset * size, 0.0);
	strength = (0.22 + 0.33 * spread) * smoothstep(0.0, 0.09, life) * (1.0 - smoothstep(0.89, 1.0, life));
	strength *= smoothstep(0.5, 4.0, -center.z) * (1.0 - 0.62 * cv_night);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.18, 0.52, abs(UV.x - 0.5));
	float tail = smoothstep(0.0, 0.74, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	ALBEDO = vec3(0.60, 0.75, 0.88);
	ALPHA = edge * tail * strength;
}
