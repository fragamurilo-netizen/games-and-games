shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Uma caixa por torre. A quadrícula se ancora na fachada e conserva as salas
// acesas ao mover a câmera, de acordo com a mesma luz ambiente do escritório.
global uniform float cv_night;
uniform float street_y = 0.0;
varying vec2 facade;
varying flat float vertical;
varying flat float building;

float rand_room(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void vertex() {
	bool side = abs(NORMAL.x) > 0.5;
	vertical = 1.0 - abs(NORMAL.y);
	building = rand_room(vec2(side ? VERTEX.x : VERTEX.z, COLOR.r * 17.0));
	float pitch = mix(1.55, 2.85, building);
	facade = vec2((side ? VERTEX.z : VERTEX.x) / pitch, (VERTEX.y - street_y) / 3.4);
}

void fragment() {
	vec2 cell = floor(facade);
	vec2 w = max(fwidth(facade), vec2(0.0001));
	vec2 edge = abs(fract(facade) - 0.5);
	vec2 size = building > 0.53 ? vec2(0.452, 0.37) : vec2(0.355, 0.292);
	vec2 pane = 1.0 - smoothstep(size - w * 0.5, size + w * 0.5, edge);
	float fade = 1.0 - smoothstep(0.35, 1.2, max(w.x, w.y));
	float glass = vertical * mix(4.0 * size.x * size.y, pane.x * pane.y, fade);
	float blind = rand_room(cell + building * 82.1);
	float room = rand_room(vec2(floor(cell.x / 2.0), cell.y) + building * 35.5);
	float occupied = smoothstep(0.57, 0.68, room * 0.8 + blind * 0.2);
	float lit = mix(0.32, occupied, fade) * cv_night;
	vec3 wall = COLOR.rgb * mix(vec3(0.30, 0.31, 0.32), vec3(0.095, 0.124, 0.15), building);
	vec3 sky = vec3(0.065, 0.116, 0.167) * (1.0 + (blind - 0.5) * 0.55 * fade);
	float shade = smoothstep(0.77, 0.97, blind) * fade;
	sky = mix(sky, vec3(0.23, 0.22, 0.19), shade);
	ALBEDO = mix(wall, sky, glass);
	ROUGHNESS = mix(0.79, 0.21 + 0.19 * shade, glass);
	METALLIC = glass * 0.32;
	EMISSION = glass * lit * mix(vec3(1.65, 0.94, 0.42), vec3(0.63, 0.88, 1.12), step(0.7, blind));
}
