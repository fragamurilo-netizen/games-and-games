shader_type spatial;
// Poeira baixa de um tombo ou de uma freada: um cartão virado para a câmera, com borda desfeita por ruído, que
// some onde encosta no chão e nos corpos.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 cor : source_color = vec3(0.7, 0.6, 0.45);
uniform sampler2D fundo : hint_depth_texture, repeat_disable, filter_nearest;
varying flat vec4 dado;      // idade 0 a 1, opacidade, semente

float sorte(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sorte(i), sorte(i + vec2(1, 0)), f.x), mix(sorte(i + vec2(0, 1)), sorte(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	dado = INSTANCE_CUSTOM;
	vec3 c = MODEL_MATRIX[3].xyz;
	float lx = length(MODEL_MATRIX[0].xyz);
	float ly = length(MODEL_MATRIX[1].xyz);
	vec3 d = INV_VIEW_MATRIX[0].xyz;
	vec3 w = c + d * VERTEX.x * lx + vec3(0, 1, 0) * (VERTEX.y + 0.28) * ly;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 anda = vec2(dado.z * 19.0, dado.z * 7.0 - dado.x * 0.9);
	float n = ruido(UV * 3.1 + anda) * 0.62 + ruido(UV * 7.3 + anda * 1.7) * 0.38;
	float a = smoothstep(1.0, 0.18, length(q) + (n - 0.5) * 0.85);
	float z = texture(fundo, SCREEN_UV).x;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float longe = -p.z / p.w;
	float eu = -VERTEX.z;
	a *= smoothstep(0.0, 0.22, longe - eu);
	ALBEDO = cor * mix(0.86, 1.08, n);
	ALPHA = a * dado.y * (1.0 - dado.x) * smoothstep(0.0, 0.10, dado.x);
}
