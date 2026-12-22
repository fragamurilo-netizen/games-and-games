shader_type spatial;
render_mode cull_back, shadows_disabled;
// Público: INSTANCE_CUSTOM = (fase, animação, tom de pele, cabelo). COLOR do vértice: r = parte (0 roupa, 0.5 pele, 1 cabelo, 0.25 calça)
global uniform float crowd_hype;
varying vec3 cc;
varying float up;
uniform vec3 pal[12] : source_color;
void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.283;
	float act = clamp(crowd_hype * 1.25 - INSTANCE_CUSTOM.y * 0.9, 0.0, 1.0);
	float hop = abs(sin(TIME * (5.0 + 2.0 * INSTANCE_CUSTOM.y) + ph)) * 0.14 * act;
	float sway = sin(TIME * (0.8 + INSTANCE_CUSTOM.y) + ph) * 0.02;
	if (COLOR.g > 0.5) { // braço
		VERTEX.y = mix(VERTEX.y, 1.0 + (0.62 - VERTEX.y) * 1.15, act);
		VERTEX.z = mix(VERTEX.z, 0.05 + 0.06 * sin(TIME * 8.0 + ph), act);
	}
	VERTEX.y += hop + act * 0.28 * step(0.35, VERTEX.y);
	VERTEX.x += sway * VERTEX.y;
	vec3 skin = mix(vec3(0.95, 0.72, 0.56), vec3(0.22, 0.12, 0.08), INSTANCE_CUSTOM.z);
	vec3 hair = mix(vec3(0.03, 0.02, 0.015), vec3(0.45, 0.28, 0.12), INSTANCE_CUSTOM.w * INSTANCE_CUSTOM.w);
	vec3 crowd_col = pal[int(floor(fract(INSTANCE_CUSTOM.x * 7.13 + INSTANCE_CUSTOM.y * 3.7) * 11.99))];
	cc = COLOR.r < 0.1 ? crowd_col : (COLOR.r < 0.3 ? vec3(0.12, 0.14, 0.22) : (COLOR.r < 0.7 ? skin * skin : hair));
	up = VERTEX.y;
}
void fragment() {
	ALBEDO = cc;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	AO = mix(0.45, 1.0, clamp(up, 0.0, 1.0));
	AO_LIGHT_AFFECT = 0.7;
}
