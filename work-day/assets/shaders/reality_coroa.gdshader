shader_type spatial;
// Lâmina levantada pelo golpe da mão na água. A parede abre, perde
// espessura e se desfaz em filamentos antes de as gotículas recaírem.
render_mode cull_disabled, blend_mix, depth_draw_never;
global uniform float cv_night;
varying float crest;
varying float spray;
void vertex() {
	float age = INSTANCE_CUSTOM.x;
	float a = atan(VERTEX.z,VERTEX.x);
	float u = VERTEX.y;
	float phase = INSTANCE_CUSTOM.y;
	float peak = 0.5+0.23*sin(9.0*a+phase)+0.18*cos(17.0*a-phase)+0.09*sin(28.0*a);
	float height = 0.075+0.19*peak;
	float launch = sin(3.14159*age);
	VERTEX.xz *= (0.052+0.215*age+u*u*0.07*launch)*(0.93+0.15*peak);
	VERTEX.y = u*height*launch-0.013;
	crest = u*u;
	spray = launch*(0.29+0.71*peak);
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float rim = pow(1.0-abs(dot(NORMAL,VIEW)),2.5);
	vec3 milk = mix(vec3(0.23,0.79,0.83),vec3(0.96,1.0,1.0),crest);
	ALBEDO = milk;
	SPECULAR = 0.9;
	ROUGHNESS = 0.13;
	EMISSION = milk*(0.07+rim*0.29+crest*0.14)*(1.0-0.66*cv_night);
	ALPHA = clamp((0.56+0.29*crest+0.29*rim)*spray,0.0,0.88);
}
