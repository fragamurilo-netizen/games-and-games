shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// A presilha e a linha do couro ficam presas. Cada segmento da curva
// recebe a direção da mola correspondente, nunca uma fase do relógio.
uniform vec4 fiber_info; // início, comprimento de repouso, tamanho, grau de liberdade
uniform vec4 start_dir;
uniform vec4 center_dir;
uniform vec4 end_dir;
uniform vec4 skull;
uniform vec4 collar;
uniform vec4 trap;
uniform float scale_ref = 1.0;

vec3 clear_ball(vec3 p, vec4 sphere, float weight) {
	vec3 v = p - sphere.xyz;
	float d = max(length(v),.0001);
	return p+v*(max(0.,sphere.w-d)*weight/d);
}

void vertex() {
	float f = clamp((fiber_info.x-VERTEX.y)/fiber_info.y,0.,1.);
	float u = f*3.;
	float a = max(0.,u-.5);
	float b = max(0.,u-1.5);
	float c = max(0.,u-2.5);
	float s = .5*(a*a-b*b);
	float t = .5*(b*b-c*c);
	vec3 travel = (u-s)*start_dir.xyz + (s-t)*center_dir.xyz + t*end_dir.xyz;
	vec3 bend = travel*(fiber_info.z/3.) + vec3(0.,f*fiber_info.y,0.);
	float lane = clamp(VERTEX.z*3.1,-1.,1.);
	float fly = (lane*end_dir.w+start_dir.w*VERTEX.x)*f*f;
	bend += vec3(.19*fly,abs(fly)*.154,fly*.41);
	VERTEX += bend;
	vec3 tangent = mix(start_dir.xyz,center_dir.xyz,smoothstep(.07,.5,f));
	tangent = mix(tangent,end_dir.xyz,smoothstep(.50,.97,f));
	NORMAL = normalize(NORMAL - vec3(0.,dot(NORMAL.xz,tangent.xz),0.)*.79);
	vec3 pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 clear = clear_ball(pos,skull,smoothstep(.0,.35,f));
	clear = clear_ball(clear,collar,smoothstep(.02,.13,f));
	clear = clear_ball(clear,trap,smoothstep(.07,.26,f));
	// A lona intercepta as pontas mesmo com o crânio virado de lado.
	clear.y = max(clear.y,.012);
	VERTEX += transpose(mat3(MODEL_MATRIX))*(clear-pos)/max(.001,scale_ref*scale_ref);
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float glint = pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	ALBEDO = COLOR.rgb*(.91+.12*COLOR.r);
	ROUGHNESS = .73-.26*center_dir.w;
	SPECULAR = .27;
	EMISSION = vec3(.031,.034,.046)*glint;
	NORMAL = n;
}
