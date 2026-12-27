shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Desgaste de rocha em encostas íngremes e neve acumulada em faces planas.
varying vec3 position;
varying vec3 normal;

float roughness_at(vec2 v) {
	vec2 f = fract(v);
	vec2 xy = floor(v);
	f = f*f*(3.0-2.0*f);
	vec4 p = vec4(xy.x,xy.x+1.0,xy.x,xy.x+1.0) + 127.0 * vec4(xy.yy,xy.yy+1.0);
	vec4 q = fract(p * 0.0731);
	q *= q * 39.37 + 8.63;
	q = fract((q+1.2)*q*0.712);
	return mix(mix(q.x,q.y,f.x),mix(q.z,q.w,f.x),f.y);
}

void vertex() {
	position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	normal = (MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = vec2(position.x + 0.29 * position.z, position.y - 0.38 * position.z);
	float crag = roughness_at(uv * vec2(0.092,0.05));
	float stone = roughness_at(uv * vec2(0.28,0.61));
	float frost = roughness_at(uv * 0.033);
	float cover = normal.y + crag * 0.26 + frost * 0.28 + stone * 0.15;
	cover = smoothstep(0.98, 1.25, cover + 0.22 * smoothstep(40.0,210.0,position.y));
	vec3 rock = mix(vec3(0.115,0.181,0.225), vec3(0.32,0.40,0.46),stone);
	vec3 snow = mix(vec3(0.61,0.74,0.84),vec3(0.76,0.84,0.89),crag);
	float distance_fade = smoothstep(140.0, 935.0, length(VERTEX));
	ALBEDO = mix(mix(rock,snow,cover),vec3(0.45,0.62,0.78),distance_fade*0.35);
	EMISSION = vec3(0.11,0.15,0.19) * distance_fade;
	ROUGHNESS = 0.94;
}
