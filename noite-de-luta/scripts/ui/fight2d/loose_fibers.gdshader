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
uniform mat4 own; // encaixe da mecha no espaço da luta (independe da escala do estúdio)
uniform bool rigid = false; // coque: acompanha a cabeça sem curvar
uniform float curly = 0.;
uniform float damp_k = 0.;
uniform vec3 tint : source_color = vec3(.1, .07, .05);
varying float kind;
varying float seed;
varying vec3 strand;

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }

float n1(float x) {
	float i = floor(x);
	float f = x - i;
	return mix(h1(i), h1(i + 1.), f * f * (3. - 2. * f));
}

vec3 clear_ball(vec3 p, vec4 sphere, float weight) {
	vec3 v = p - sphere.xyz;
	float d = max(length(v),.0001);
	return p+v*(max(0.,sphere.w-d)*weight/d);
}

void vertex() {
	kind = UV2.x;
	seed = UV2.y;
	strand = vec3(0., 1., 0.);
	if (!rigid) {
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
		strand = tangent;
		NORMAL = normalize(NORMAL - vec3(0.,dot(NORMAL.xz,tangent.xz),0.)*.79);
		vec3 pos = (own*vec4(VERTEX,1.)).xyz;
		vec3 clear = clear_ball(pos,skull,smoothstep(.0,.35,f));
		clear = clear_ball(clear,collar,smoothstep(.02,.13,f));
		clear = clear_ball(clear,trap,smoothstep(.07,.26,f));
		// A lona intercepta as pontas mesmo com o crânio virado de lado.
		clear.y = max(clear.y,.012);
		VERTEX += transpose(mat3(own))*(clear-pos)/max(.001,scale_ref*scale_ref);
	}
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float px = fwidth(UV.x);
	float near_k = 1. - smoothstep(.03, .14, px);
	float shade = COLOR.r;
	vec3 c;
	if (kind > 1.5) { // elástico
		c = COLOR.rgb;
		ROUGHNESS = .8;
	} else if (kind > .5) { // trança, dread e coque: fios torcidos em volta da mecha
		float turn = UV.x * 9. + UV.y * mix(1.1, .5, float(rigid)) + seed * 7.;
		float thread = mix(.5, n1(turn * 3.), near_k);
		float edge = rigid ? 1. : .72 + .28 * clamp(dot(n, VIEW), 0., 1.);
		c = tint * (.55 + .75 * thread) * shade * edge;
		ROUGHNESS = mix(.66, .36, damp_k);
	} else { // fita: os fios das bordas e da ponta somem, sem recorte reto
		float x = UV.x * 26. + seed * 90. + curly * .8 * sin(UV.y * 22. + seed * 20.);
		float fine = n1(x);
		float lock = n1(UV.x * 6. + seed * 40.);
		float side = 1. - abs(UV.x * 2. - 1.);
		float tip = 1. - smoothstep(.62 + .34 * lock, .74 + .30 * lock, UV.y);
		float keep = smoothstep(0., .34, side) * (.35 + .65 * tip) + (mix(.5, fine, near_k) - .5) * .85;
		float root = smoothstep(.0, .16, UV.y + .10 * (lock - .5));
		if (keep * tip * root < .22) discard;
		c = tint * mix(.92, .55 + .85 * fine, near_k) * (.70 + .5 * lock) * mix(.6, 1.1, shade);
		ROUGHNESS = mix(.62, .34, damp_k);
	}
	ALBEDO = c * (1. - .35 * damp_k);
	SPECULAR = .3;
	// A mecha de baixo fica na sombra da de cima: sem isto a cortina de fitas clareava por igual.
	AO = mix(.45, 1., smoothstep(.1, .9, h1(seed + 3.)));
	AO_LIGHT_AFFECT = .6;
	NORMAL = n;
}

void light() {
	vec3 t = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(strand, 0.)).xyz);
	float tl = dot(t, LIGHT);
	float tv = dot(t, VIEW);
	float sl = sqrt(max(0., 1. - tl * tl));
	float sv = sqrt(max(0., 1. - tv * tv));
	float nl = clamp(dot(NORMAL, LIGHT) * .7 + .3, 0., 1.);
	DIFFUSE_LIGHT += (nl * .75 + .25 * sl * nl) * ATTENUATION * LIGHT_COLOR / PI;
	float s1 = pow(max(0., sl * sv - tl * tv), mix(26., 60., damp_k));
	SPECULAR_LIGHT += (vec3(.0032) + ALBEDO * .20) * s1 * nl * ATTENUATION * LIGHT_COLOR * (1. + 1.6 * damp_k);
}
