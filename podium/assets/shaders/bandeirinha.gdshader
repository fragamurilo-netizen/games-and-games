shader_type spatial;
render_mode cull_disabled;
// Bandeira de mão na torcida: haste que balança de um lado para o outro e pano que tremula.
// UV.x ao longo do pano; UV.x vale zero em toda a haste. INSTANCE_CUSTOM.x = fase.
global uniform float crowd_hype;
global uniform float crowd_light;
global uniform vec4 crowd_event;
uniform bool calm = false;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float k = UV.x;
	VERTEX.z += sin(TIME * 6.0 - k * 5.0 + ph) * 0.10 * k;
	VERTEX.y += sin(TIME * 4.0 - k * 4.0 + ph) * 0.04 * k;
	// O aplauso chega por setor. O evento modula a amplitude de duas
	// oscilações contínuas para evitar um salto na mudança de intensidade.
	float lag = 0.09 + min(0.9, length(MODEL_MATRIX[3].xz - crowd_event.xz) / 150.0);
	float t = crowd_event.y - lag - 0.21 * INSTANCE_CUSTOM.x;
	float goal = smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(0.92, 1.86, t)) * crowd_event.w;
	float wave = calm ? 0.0 : max(goal, crowd_hype);
	float sw = sin(TIME * 1.6 + ph) * (0.16 - 0.08 * wave) + sin(TIME * 4.8 + ph) * 0.55 * wave;
	VERTEX.y += 0.18 * goal * wave;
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
