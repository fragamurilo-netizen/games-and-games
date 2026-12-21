shader_type spatial;
// Segunda passada só na malha animada do jogador. Nunca mexe na profundidade
// da cena nem precisa conhecer as pessoas e os objetos atrás da fachada.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform vec3 cv_focus;
varying float center_z;

void vertex() {
	center_z = (VIEW_MATRIX * vec4(cv_focus + vec3(0.0, 0.91, 0.0), 1.0)).z;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 front = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	// Exclui a própria roupa, braços cruzados e o chão em torno dos pés.
	float gap = front.z / front.w - max(VERTEX.z + 0.13, center_z + 0.92);
	if (gap <= 0.0) {
		discard;
	}
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.65, 0.38, 0.12), vec3(1.0, 0.87, 0.51), edge);
	ALPHA = mix(0.48, 0.93, edge) * smoothstep(0.0, 0.22, gap);
}
