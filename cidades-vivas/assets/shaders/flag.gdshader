shader_type spatial;
// Pano de bandeira (posto de salva-vidas, retorno). A malha é um plano no eixo Z (preso no mastro
// em z = 0) e a onda corre do mastro para a ponta, maior quanto mais longe do mastro e mais forte
// quanto mais vento. Tecido de náilon: trama fina, leve brilho, as duas faces.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 cloth_color : source_color = vec4(0.82, 0.23, 0.18, 1.0);
uniform float length_m = 0.95;
instance uniform float flag_wind = 6.0;      // m/s
instance uniform float flag_phase = 0.0;

global uniform vec4 cv_breeze;
global uniform float cv_wind;
varying vec2 cuv;

float disp(float z, float y, float t) {
	float u = clamp(z / length_m, 0.0, 1.0);
	float w = clamp(mix(flag_wind, cv_wind, cv_breeze.w) / 10.0, 0.15, 2.1);
	float k = 7.5;
	float phase = mix(t * (4.0 + 5.0 * w), t * 4.0 + cv_breeze.z * 0.5, cv_breeze.w);
	return (sin(z * k - phase + flag_phase) * 0.07 + sin(z * k * 1.9 - phase * 1.4 + y * 4.0 + flag_phase) * 0.025)
		* u * (0.35 + 0.65 * w);
}

void vertex() {
	float t = TIME;
	float z = VERTEX.z + length_m * 0.5;
	float y = VERTEX.y;
	float d = disp(z, y, t);
	float e = 0.03;
	float dz = (disp(z + e, y, t) - d) / e;
	float dy = (disp(z, y + e, t) - d) / e;
	VERTEX.x += d;
	// a ponta cai um pouco com vento fraco
	VERTEX.y -= pow(clamp(z / length_m, 0.0, 1.0), 2.0) * 0.12 * (1.0 - clamp(flag_wind / 8.0, 0.0, 1.0));
	NORMAL = normalize(vec3(1.0, -dy, -dz));
	cuv = vec2(z, y);
}

void fragment() {
	vec3 c = cloth_color.rgb;
	float weave = sin(cuv.x * 900.0) * sin(cuv.y * 900.0);
	c *= 0.95 + 0.04 * weave;
	// costura da bainha perto do mastro
	c *= 1.0 - 0.18 * (1.0 - smoothstep(0.03, 0.05, cuv.x));
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
