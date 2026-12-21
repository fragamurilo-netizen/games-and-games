shader_type spatial;
// Vidro de janela e vitrine. Reflete o céu de leve (fresnel) e
// acende em tom quente à noite quando o cômodo tem gente (instance uniform "lit").
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

global uniform float cv_night;

#include "res://assets/shaders/indoor_cut.gdshaderinc"

instance uniform float building_id = -1.0;
instance uniform float base_y = 0.0;
instance uniform vec4 tint_i : source_color = vec4(1.0);
instance uniform float lit = 0.0;
instance uniform float blinds = 0.0;
uniform vec4 tint : source_color = vec4(0.55, 0.7, 0.78, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float opacity = 0.38;

varying vec3 wpos;
varying vec3 main_fwd;
varying float shadow_pass;

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	bool active_floor = cv_active_floor(building_id, MODEL_MATRIX[3].y + base_y);
	if (active_floor && shadow_pass < 0.5 && cv_cut_wall(wpos, main_fwd)) {
		discard;
	}
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float band = smoothstep(0.45, 0.55, fract((wpos.x + wpos.z) * 0.35 + wpos.y * 0.6));
	ALBEDO = tint.rgb * (0.7 + 0.2 * band);
	ROUGHNESS = 0.05;
	METALLIC = 0.2;
	SPECULAR = 0.8;
	float night_glow = cv_night * lit;
	EMISSION = glow.rgb * night_glow * 1.6;
	ALPHA = clamp(opacity + fres * 0.45 + night_glow * 0.45, 0.0, 0.97);
	// Persianas nas residências. Vitrines e janelas de comércio mantêm o vidro.
	if (blinds > 0.5 && !active_floor) {
		float shade = 0.91 + 0.09 * cos(wpos.y * 49.0) * (1.0 - smoothstep(0.02, 0.08, fwidth(wpos.y)));
		ALBEDO *= shade * (0.56 + fres * 0.38);
		EMISSION *= shade * 0.58;
		ALPHA = 1.0;
	}
}
