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
	vec3 speed_v = vec3(1.28 + q.z*0.53 + sin(TIME*0.65)*0.36, -speed, -0.38);
	vec3 pos = q*span + speed_v*TIME;
	vec3 ray = mod(pos - CAMERA_POSITION_WORLD + 0.5*span, vec3(span)) - 0.5*span;
	pos = ray + CAMERA_POSITION_WORLD;
	float dist = length(ray);
	float opacity = (1.0-smoothstep(0.29,0.49,dist/span))*smoothstep(0.72,2.8,dist);
	vec3 right = normalize(cross(normalize(ray+vec3(0.0001)),normalize(speed_v))+vec3(0.0001));
	float width = 0.005 + dist*0.00145;
	float exposure = (0.011 + 0.013*q.z)*(calm ? 0.6 : 1.0);
	strength = opacity * (0.15+q.y*0.26) * (calm ? 0.48 : 1.0) * step(0.0,pos.y);
	if (pos.y < 0.12 && pos.y >= 0.0){
		// Rebate e se espalha em contato com o gramado.
		float t = 1.0-pos.y/0.12;
		pos.y = 0.027 + sin(t*PI)*0.042;
		pos.xz += vec2(q.x-0.5,q.z-0.5)*0.14*t;
		strength *= (1.0-t)*1.5;
		speed_v = vec3(q.x-0.5, 1.7, q.y-0.5);
		width *= 2.0;
	}
	VERTEX = pos + right*VERTEX.x*width + speed_v*exposure*VERTEX.y;
}
void fragment(){
	float head = smoothstep(0.0,0.78,UV.y);
	ALBEDO = vec3(0.80,0.89,1.0);
	ALPHA = strength*(0.24+0.76*head)*(1.0-abs(UV.x*2.0-1.0));
}
