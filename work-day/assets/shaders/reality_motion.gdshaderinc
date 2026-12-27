// Compartilhado por pele e malha de banho. Os pesos são medidos no corpo em
// repouso. Só o deslocamento se aplica à posição já animada pelo esqueleto.
instance uniform vec4 coast = vec4(3.0,0.0,0.0,0.0);
vec2 cloth_pull(float value) {
	vec2 code = mod(floor(value / vec2(32.0,1024.0)),32.0);
	return (code-32.0*step(vec2(16.0),code))/15.0;
}
float waterline() {
	return 3.0 + mod(max(0.0,coast.x - 3.0),4.0);
}
float damp_hair() {
	return mod(floor(max(0.0,coast.x-3.0)*0.25),64.0)/63.0;
}
vec4 unpack_six(float code) {
	return mod(floor(code/vec4(1.0,64.0,4096.0,262144.0)),64.0)/63.0;
}
float soft_mask(vec3 p) {
	return exp(-dot(p,p));
}
vec3 settle(vec3 rest, vec3 n, float H) {
	if (coast.w < 0.5 || rest.y > -0.058 || rest.y < -0.91*H) {return vec3(0.0);}
	vec4 forces = unpack_six(coast.w)*2.0-1.0;
	vec3 p = rest/H;
	float ax = abs(p.x);
	float torso = 1.0-smoothstep(0.073,0.115,ax);
	float front = smoothstep(-0.045,0.009,p.z);
	float rib = torso*soft_mask(vec3(0.0,(p.y+0.239)*8.4,0.0));
	float upper = front*soft_mask(vec3((ax-0.046)*26.0,(p.y+0.198)*20.0,0.0));
	float rear = (1.0-front)*soft_mask(vec3((ax-0.048)*20.0,(p.y+0.426)*16.4,0.0));
	float leg = soft_mask(vec3((ax-0.058)*24.0,(p.y+0.558)*13.0,0.0));
	float calf = soft_mask(vec3((ax-0.058)*29.0,(p.y+0.742)*19.0,0.0));
	float pulse = sign(p.x)*forces.z;
	float tissue = upper*forces.y+rear*forces.w;
	vec3 shift = n*(0.0044*rib*forces.x + 0.0024*(leg-calf)*pulse + 0.0018*tissue);
	shift.y += 0.008*tissue;
	shift.x += 0.0035*(upper+rear)*forces.z;
	return shift;
}
