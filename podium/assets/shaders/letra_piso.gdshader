shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Letreiro pintado no piso: um tico mais perto da câmera para não brigar com ele, gasto em manchas.
uniform vec4 col : source_color = vec4(1.0);
uniform float plano = 1.0;          // 1: deitado no piso; 0: usa a normal da própria letra (rampa, parede)
varying vec3 wp;
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v.xyz *= 0.9985;
	POSITION = PROJECTION_MATRIX * v;
}
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = wp.xz;
	if (plano > 0.5) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	float g = 0.20 * smoothstep(0.45, 0.85, n(p * 2.3) * 0.6 + n(p * 9.0) * 0.4);
	ALBEDO = col.rgb * (0.95 + 0.05 * n(p * 90.0));
	ALPHA = col.a * (1.0 - g);
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
}
