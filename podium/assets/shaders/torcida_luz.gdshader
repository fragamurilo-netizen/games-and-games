shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
// Celulares e flashes na arquibancada de ginásio escuro. Cada instância é um quadradinho virado para a câmera:
// INSTANCE_CUSTOM = (fase, tipo: abaixo de 0,5 tela de celular, acima flash, ritmo, brilho). Some com luz de dia.
global uniform float crowd_light;
global uniform float crowd_hype;
global uniform vec4 crowd_event;
uniform vec3 accent : source_color = vec3(0.62, 0.78, 1.0);
uniform bool calm = false;
varying float pw;
varying float flash;
varying float wave;
void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	flash = step(0.5, INSTANCE_CUSTOM.y);
	float dark = 1.0 - smoothstep(0.5, 0.8, crowd_light);
	// O setor mais próximo do lance ergue os celulares primeiro. A
	// chegada e o fim da reação seguem o relógio da partida, até no replay.
	vec2 seat = MODEL_MATRIX[3].xz;
	float delay = 0.10 + min(0.88, length(seat - crowd_event.xz) / 148.0) + ph * 0.37;
	float local_time = crowd_event.y - delay;
	wave = smoothstep(0.10, 0.61, local_time) * (1.0 - smoothstep(0.83, 1.62, local_time)) * crowd_event.w;
	if (calm) { wave = 0.0; }
	float sz;
	if (flash > 0.5) {
		// Frequência constante por câmera. Aumentar o ritmo multiplicando
		// o tempo absoluto fazia todos os flashes trocarem de fase ao mesmo tempo.
		float rate = 0.19 + 0.42 * INSTANCE_CUSTOM.z;
		float t = fract(TIME * rate + ph);
		float slot = floor(TIME * rate + ph);
		float go = step(0.77 - 0.52 * max(crowd_hype, wave), fract(sin(slot * 91.7 + ph * 311.0) * 4375.5));
		pw = calm ? 0.0 : go * (1.0 - smoothstep(0.0, 0.06 * rate + 0.02, t)) * 7.0;
		sz = 0.34 * step(0.01, pw);
	} else {
		pw = (1.5 + 0.5 * sin(TIME * 0.7 + ph * 40.0) + wave) * INSTANCE_CUSTOM.w;
		sz = 0.11;
	}
	pw *= dark;
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	c.y += wave * (0.33 + ph * 0.18);
	c.xy += VERTEX.xy * sz * vec2(flash > 0.5 ? 1.0 : 0.6, 1.0) * step(0.001, pw);
	POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
}
void fragment() {
	vec2 d = UV - 0.5;
	float a = flash > 0.5 ? pow(max(0.0, 1.0 - length(d) * 2.0), 2.5) : 1.0;
	vec3 phone = mix(vec3(0.62, 0.78, 1.0), accent, 0.13 + 0.52 * wave);
	ALBEDO = mix(phone, vec3(1.0, 0.97, 0.9), flash) * pw * a;
}
