shader_type spatial;
// Trânsito em uma única malha instanciada: cada carro anda sozinho pela sua rua, sem script.
// INSTANCE_CUSTOM = (velocidade, fase, comprimento da via, -). Cor da instância = lataria.
global uniform float cv_night;
varying float part;     // cor do vértice: r = lataria, g = vidro, b = farol, a = lanterna

void vertex() {
	float run = INSTANCE_CUSTOM.z;
	VERTEX.z += mod(TIME * INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y * run, run) - run * 0.5;
	part = UV.x;
}

void fragment() {
	vec3 body = COLOR.rgb;
	ALBEDO = body;
	ROUGHNESS = 0.28;
	METALLIC = 0.1;
	if (part > 2.5) {
		ALBEDO = vec3(0.6, 0.03, 0.02);
		EMISSION = vec3(2.4, 0.05, 0.02) * (0.25 + cv_night);
	} else if (part > 1.5) {
		ALBEDO = vec3(0.95);
		EMISSION = vec3(2.6, 2.3, 1.7) * (0.12 + cv_night * 1.6);
	} else if (part > 0.5) {
		ALBEDO = vec3(0.03, 0.045, 0.06);
		ROUGHNESS = 0.06;
	}
}
