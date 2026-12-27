shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, skip_vertex_transform, fog_disabled;
// Fita do caminho da bola no replay. VERTEX: ponto do caminho; NORMAL: rumo; UV.x: instante gravado; UV.y: lado (0 ou 1).
uniform vec3 cor : source_color = vec3(1.0, 0.78, 0.18);
uniform vec3 cor2 : source_color = vec3(1.0, 0.42, 0.30);
uniform float largura = 0.045;
uniform float agora = 0.0;       // instante mostrado
uniform float inicio = 0.0;
uniform float fim = 1.0;
uniform float chao = 0.0;        // 1: sombra do caminho no piso
uniform float some = 1.0;
varying float tq;
varying float ld;
void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 s = cross(t, p);
	if (chao > 0.5) s = cross(t, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	s = length(s) > 1e-5 ? normalize(s) : vec3(1.0, 0.0, 0.0);
	tq = UV.x;
	ld = UV.y * 2.0 - 1.0;
	// de longe a fita não fica mais fina que dois pontos da tela
	float w = max(largura, -p.z * 0.0022 / PROJECTION_MATRIX[1][1] * 1.7);
	VERTEX = p + s * ld * w;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	if (tq > agora) discard;
	float u = clamp((tq - inicio) / max(fim - inicio, 1e-3), 0.0, 1.0);
	float miolo = 1.0 - smoothstep(0.55, 1.0, abs(ld));
	float nasce = smoothstep(0.0, 0.10, u);
	vec3 c = mix(cor2, cor, u);
	float ponta = smoothstep(0.09, 0.0, agora - tq);
	ALBEDO = chao > 0.5 ? vec3(0.02) : mix(c, vec3(1.0), 0.35 * (1.0 - smoothstep(0.0, 0.5, abs(ld))) + 0.4 * ponta) * 1.25;
	ALPHA = some * miolo * (chao > 0.5 ? 0.34 * nasce : (0.30 + 0.60 * u) * nasce + 0.1 * ponta);
}
