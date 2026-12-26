// Recorte de parede (cutaway) igual ao de surface.gdshader, para os shaders da casa.
global uniform vec3 cv_focus;
global uniform float cv_cut_building;
global uniform float cv_cut_height;
instance uniform float building_id = -1.0;
instance uniform float base_y = 0.0;
varying vec3 wpos;
varying vec3 main_fwd;
varying float shadow_pass;

// Chame no vertex(): as varyings só podem ser escritas lá.
#define CORTE_VERTEX main_fwd = -MAIN_CAM_INV_VIEW_MATRIX[2].xyz; shadow_pass = distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.01 ? 1.0 : 0.0; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

bool cortado() {
	return shadow_pass < 0.5 && abs(building_id - cv_cut_building) < 0.5 && wpos.y > base_y + cv_cut_height
		&& dot(wpos.xz - cv_focus.xz, normalize(main_fwd.xz + vec2(1e-5))) < 0.6;
}

float h12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}
