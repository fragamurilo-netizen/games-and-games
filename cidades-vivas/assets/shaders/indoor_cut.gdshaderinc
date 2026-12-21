// Só o andar ocupado admite recorte. Parede e vidro seguem a mesma curva, sem
// perfurar fachadas, telhados ou o mapa de sombras. Ambas as alturas são globais.
global uniform vec3 cv_focus;
global uniform float cv_cut_building;
global uniform float cv_cut_height;

bool cv_active_floor(float id, float floor_y) {
	return cv_cut_building >= 0.0 && abs(id - cv_cut_building) < 0.5 && abs(floor_y - cv_cut_height) < 0.08;
}

bool cv_cut_wall(vec3 pos, vec3 forward) {
	float side = dot(pos.xz - cv_focus.xz, normalize(forward.xz + vec2(0.00001)));
	float h = mix(0.78, 3.1, smoothstep(-0.3, 1.65, side));
	return pos.y > cv_cut_height + h;
}
