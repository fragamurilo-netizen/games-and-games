shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float stadium_rain;
uniform bool calm = false;
varying float strength;

vec3 sample_drop(float k) {
	vec3 q = fract(vec3(k) * vec3(0.1031,0.11369,0.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.xxy+q.yzz)*q.zyx);
}

void vertex(){
	vec3 q = sample_drop(float(INSTANCE_ID)+6.1);
	bool close_drop = (INSTANCE_ID % 3) == 0;
	float span = close_drop ? 13.0 : 44.0;
	float speed = 6.0 + 3.1*q.x + stadium_rain;
	// Integrar a velocidade da rajada. Multiplicá-la pelo relógio fazia
	// as gotas atravessarem a imagem a centenas de m/s após alguns minutos.
	vec3 drift = vec3(1.28 + q.z*0.53, -speed, -0.38);
	vec3 speed_v = drift + vec3(sin(TIME*0.65)*0.36, 0.0, 0.0);
	vec3 pos = q*span + drift*TIME;
	pos.x -= (0.36 / 0.65) * cos(TIME*0.65);
	vec3 ray = mod(pos - CAMERA_POSITION_WORLD + 0.5*span, vec3(span)) - 0.5*span;
	pos = ray + CAMERA_POSITION_WORLD;
	float dist = length(ray);
	float opacity = (1.0-smoothstep(0.29,0.49,dist/span))*smoothstep(0.72,2.8,dist);
	float width = 0.005 + dist*0.00145;
	float exposure = (0.011 + 0.013*q.z)*(calm ? 0.6 : 1.0);
	strength = opacity * (0.15+q.y*0.26) * (calm ? 0.48 : 1.0) * stadium_rain;
	if (pos.y < 0.027) {
		// Reaproveitar a gota subterrânea como respingo por ~0,18 s.
		// O raio de distribuição depende do impacto, sem outro emissor.
		float elapsed = (0.027 - pos.y) / speed;
		float bounce = 0.61 + 0.48 * q.y;
		float life = (2.0 / 9.81) * bounce;
		float age = min(elapsed / life, 1.0);
		float angle = TAU * q.z;
		vec2 radial = vec2(cos(angle), sin(angle)) * (0.33 + q.x * 0.81);
		pos.xz += (radial - speed_v.xz) * elapsed;
		pos.y = 0.027 + max(0.0, elapsed * (bounce - 4.905 * elapsed));
		strength *= (1.0 - age * age) * 1.42;
		speed_v = vec3(radial.x, bounce - 9.81 * elapsed, radial.y);
		width *= 1.85;
	}
	vec3 right = normalize(cross(ray, speed_v)+vec3(0.0001));
	if (strength < 0.001) { width = 0.0; exposure = 0.0; }
	VERTEX = pos + right*VERTEX.x*width + speed_v*exposure*VERTEX.y;
}
void fragment(){
	float head = smoothstep(0.0,0.78,UV.y);
	ALBEDO = vec3(0.80,0.89,1.0);
	ALPHA = strength*(0.24+0.76*head)*(1.0-abs(UV.x*2.0-1.0));
}
