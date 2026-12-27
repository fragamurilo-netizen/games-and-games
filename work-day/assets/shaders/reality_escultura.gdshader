shader_type spatial;
render_mode unshaded, cull_back;
// Estudo gráfico de silhueta no editor. Tinta plana em faixas, sem texturas.
void fragment() {
	vec3 n = normalize(NORMAL);
	float key = dot(n, normalize(vec3(-0.62, 0.84, 0.48)));
	vec3 ink = vec3(0.042, 0.035, 0.21);
	vec3 cyan = vec3(0.19, 0.92, 0.92);
	float cut = smoothstep(-0.08, -0.03, key);
	float band = mix(0.12, 0.61, cut) + 0.24 * smoothstep(0.62, 0.66, key);
	float edge = 1.0 - smoothstep(0.14, 0.23, abs(dot(n, VIEW)));
	ALBEDO = mix(ink, cyan, mix(band, 1.0, edge));
}
