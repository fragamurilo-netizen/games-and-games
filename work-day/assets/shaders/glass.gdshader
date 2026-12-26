shader_type spatial;
// Vidro de janela e vitrine: reflete o céu de leve (fresnel), deixa ver o interior de dia e
// acende em tom quente à noite quando o cômodo tem gente (instance uniform "lit").
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

global uniform float cv_night;
global uniform vec3 cv_focus;
global uniform float cv_cut_building;
global uniform float cv_cut_height;
global uniform float cv_xray;

instance uniform float building_id = -1.0;
instance uniform float base_y = 0.0;
instance uniform vec4 tint_i : source_color = vec4(1.0);
instance uniform float lit = 0.0;
uniform vec4 tint : source_color = vec4(0.55, 0.7, 0.78, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float opacity = 0.38;

varying vec3 wpos;
// recortes (raio-x, parede cortada) valem só para a câmera: na passada de sombra o telhado e a
// parede continuam fazendo sombra, senão a sombra ganha um buraco sem sentido
varying vec3 main_fwd;
varying float shadow_pass;

void vertex() {
	main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
	shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	if (abs(building_id - cv_cut_building) < 0.5) {
		vec3 fwd = normalize(main_fwd);
		float side = dot(wpos.xz - cv_focus.xz, normalize(fwd.xz));
		if (side < 0.6 && wpos.y > base_y + cv_cut_height) {
			discard;
		}
	}
	// Os painéis são caixas fechadas. Uma só interface visível por raio evita
	// acumular opacidade duas vezes e mantém as mesas legíveis entre salas.
	float grazing = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fres = grazing * grazing * grazing * grazing;
	if (cv_luz_liga > 0.5) {
		// duas faces por chapa: a soma dos dois reflexos, com o verde do ferro quando o olhar atravessa mais vidro
		float f1 = 0.04 + 0.96 * fres * grazing;
		fres = 2.0 * f1 / (1.0 + f1);
	}
	float frosted = smoothstep(0.32, 0.55, opacity);
	ALBEDO = tint.rgb * mix(0.52, 0.92, frosted);
	ROUGHNESS = mix(cv_luz_liga > 0.5 ? 0.04 : 0.10, 0.62, frosted);
	if (cv_luz_liga > 0.5) {
		ALBEDO *= mix(vec3(1.0), vec3(0.72, 0.95, 0.86), grazing * (1.0 - frosted));
	}
	METALLIC = 0.0;
	SPECULAR = 0.52;
	float night_glow = cv_night * lit;
	EMISSION = glow.rgb * night_glow * 1.6;
	ALPHA = clamp(opacity + fres * 0.53 + night_glow * 0.45, 0.0, 0.97);
	LUZ_DA_CASA
}
