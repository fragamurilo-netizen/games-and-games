shader_type spatial;
render_mode cull_disabled;
// Bandeira de mão na torcida: haste que balança de um lado para o outro e pano que tremula.
// UV.x ao longo do pano; UV.x vale zero em toda a haste. INSTANCE_CUSTOM.x = fase.
global uniform float crowd_hype;
global uniform float crowd_light;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float k = UV.x;
	VERTEX.z += sin(TIME * 6.0 - k * 5.0 + ph) * 0.10 * k;
	VERTEX.y += sin(TIME * 4.0 - k * 4.0 + ph) * 0.04 * k;
	float sw = sin(TIME * (1.6 + 3.2 * crowd_hype) + ph) * (0.16 + 0.5 * crowd_hype);
	VERTEX.xy = vec2(cos(sw) * VERTEX.x - sin(sw) * VERTEX.y, sin(sw) * VERTEX.x + cos(sw) * VERTEX.y);
	NORMAL = vec3(0.0, 0.3, 1.0);
}
void fragment() {
	// No MultiMesh em OpenGL o alfa do vértice pode vir zerado.
	// A haste tem U constante. Apenas o tecido percorre a textura.
	ALBEDO = mix(vec3(0.75), texture(tex, UV).rgb, step(0.00001, UV.x)) * crowd_light;
	ROUGHNESS = 0.9;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
