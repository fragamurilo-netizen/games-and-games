shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Celulares e flashes na arquibancada de ginásio escuro. Cada instância é um quadradinho virado para a câmera:
// INSTANCE_CUSTOM = (fase, tipo: abaixo de 0,5 tela de celular, acima flash, ritmo, brilho). Some com luz de dia.
global uniform float crowd_light;
global uniform float crowd_hype;
varying float pw;
varying float flash;
void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	flash = step(0.5, INSTANCE_CUSTOM.y);
	float dark = 1.0 - smoothstep(0.5, 0.8, crowd_light);
	float sz;
	if (flash > 0.5) {
		// dispara de vez em quando, mais na hora da festa; dura uns três quadros
		float rate = 0.10 + 0.25 * INSTANCE_CUSTOM.z + 0.9 * crowd_hype * crowd_hype;
		float t = fract(TIME * rate + ph);
		float slot = floor(TIME * rate + ph);
		float go = step(0.45, fract(sin(slot * 91.7 + ph * 311.0) * 4375.5));
		pw = go * (1.0 - smoothstep(0.0, 0.05 * rate + 0.02, t)) * 9.0;
		sz = 0.34 * step(0.01, pw);
	} else {
		pw = (0.55 + 0.25 * sin(TIME * 0.7 + ph * 40.0)) * INSTANCE_CUSTOM.w;
		sz = 0.085;
	}
	pw *= dark;
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	c.xy += VERTEX.xy * sz * vec2(flash > 0.5 ? 1.0 : 0.6, 1.0) * step(0.001, pw);
	POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
}
void fragment() {
	vec2 d = UV - 0.5;
	float a = flash > 0.5 ? pow(max(0.0, 1.0 - length(d) * 2.0), 2.5) : 1.0;
	ALBEDO = mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.97, 0.9), flash) * pw * a;
}
