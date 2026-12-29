shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Pintura do jipe: a cor entra onde o vértice é branco, com verniz em cima e barro embaixo.
global uniform float cv_wet;
uniform vec3 cor : source_color = vec3(0.4, 0.5, 0.3);
uniform float barro = 0.5;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 c = COLOR.rgb * mix(vec3(1.0), cor, step(0.95, min(COLOR.r, min(COLOR.g, COLOR.b))));
	vec2 q = abs(ln.x) > 0.5 ? lp.zy : (abs(ln.y) > 0.5 ? lp.xz : lp.xy);
	float r = texture(ruido, q * 0.55).r * 0.6 + texture(ruido, q * 2.3).g * 0.4;
	float roda = min(distance(lp.zy, vec2(1.21, 0.36)), distance(lp.zy, vec2(-1.21, 0.36)));
	float b = barro * (1.0 - cv_wet * 0.7) * clamp(smoothstep(0.95, 0.30, lp.y + (r - 0.5) * 0.6) + smoothstep(0.85, 0.42, roda + (r - 0.5) * 0.4) * 0.7 + 0.10, 0.0, 1.0);
	ALBEDO = mix(c, vec3(0.30, 0.20, 0.12) * (0.7 + 0.6 * r), b * 0.8);
	METALLIC = 0.15 * (1.0 - b); ROUGHNESS = mix(0.32, 0.92, b); SPECULAR = 0.5;
	CLEARCOAT = 0.8 * (1.0 - b); CLEARCOAT_ROUGHNESS = 0.08;
}
