shader_type spatial;
// Poça de luz no chão embaixo dos postes do mapa inteiro: disco somado à cor do chão, só à
// noite (cv_night). As poucas luzes de verdade (OmniLight3D do GameRoot) ficam perto da câmera;
// isto deixa a rua inteira com as manchas de luz dos postes até onde a vista alcança.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float cv_night;
uniform vec3 tint : source_color = vec3(1.0, 0.76, 0.46);
uniform float strength = 0.2;

void vertex() {
	// puxa um pouco para a câmera: não some embaixo do chão inclinado nem do meio-fio
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz -= normalize(v.xyz) * 0.45;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - r, 0.0), 2.2);
	ALBEDO = tint * a * strength * cv_night;
}
