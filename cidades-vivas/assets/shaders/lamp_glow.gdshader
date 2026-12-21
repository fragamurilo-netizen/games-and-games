shader_type spatial;
// O disco no chão e a lâmpada compartilham um MultiMesh por célula.
// A profundidade continua ativa para a luz desaparecer atrás dos prédios.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float cv_night;
global uniform float cv_lamp_sensor;
global uniform vec4 cv_weather;
global uniform vec3 cv_focus;
varying flat vec3 glow;
varying flat vec2 toward_camera;
varying flat float bulb;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float circuit = mod(floor(center.x / 124.0) + floor(center.z / 124.0) * 3.0, 5.0);
	float start = 0.06 + 0.055 * circuit;
	float on = smoothstep(start, start + 0.60, max(cv_night, cv_lamp_sensor));
	bool led = circuit == 1.0 || circuit == 4.0;
	glow = (led ? vec3(0.75, 0.87, 1.0) : vec3(1.0, 0.55, 0.196)) * on;
	vec2 eye = INV_VIEW_MATRIX[2].xz;
	toward_camera = eye * inversesqrt(max(dot(eye, eye), 0.01));
	bulb = MODEL_MATRIX[0].x < 0.5 ? 1.0 : 0.0;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (bulb > 0.5) {
		// Halo curto na ponta do braço. A umidade alarga o halo.
		v = MODELVIEW_MATRIX[3];
		v.xy += (UV - 0.5) * (1.55 + 0.95 * cv_weather.x);
		v.z += 0.38;
	} else {
		// Perto da câmera, a iluminação direta preserva a textura do piso.
		float far_lamp = smoothstep(36.0, 68.0, distance(center.xz, cv_focus.xz));
		glow *= mix(0.032, 0.115, far_lamp);
		v.z += 0.28;
	}
	POSITION = on > 0.001 ? PROJECTION_MATRIX * v : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d2 = dot(p,p);
	float rim = max(1.0 - d2, 0.0);
	if (bulb > 0.5) {
		float beam = 2.8 * exp2(-45.0 * d2) + 0.41 * rim * rim / (1.0 + 9.0 * d2);
		ALBEDO = glow * beam;
	} else {
		float strength = rim * rim / (1.0 + 3.0 * d2);
		// Nas poças, a imagem do poste alonga na direção do observador.
		float along = dot(p, toward_camera);
		float side = dot(p, vec2(toward_camera.y, -toward_camera.x));
		float streak = smoothstep(-0.12, 0.48, along) * rim / (1.0 + 115.0 * side * side);
		ALBEDO = glow * (strength + streak * cv_weather.y * 0.65);
	}
}
