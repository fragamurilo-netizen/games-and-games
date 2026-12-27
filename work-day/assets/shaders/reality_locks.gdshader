shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Mesmos dois primeiros slots da malha de corpo compartilhada.
instance uniform float soak = 0.0;
#include "reality_motion.gdshaderinc"
varying vec4 guide;
varying vec3 finish;

void vertex() {
	guide = CUSTOM0;
	float height = (MODEL_MATRIX*vec4(VERTEX,1.0)).y-NODE_POSITION_WORLD.y;
	float wet = coast.x >= 3.0 ? damp_hair()
		: min(1.0,mod(soak,2.0)) * smoothstep(-0.09,0.06,coast.x-height);
	finish = vec3(CUSTOM1.xy,wet);
	// A água aproxima os fios soltos do volume principal, sem mover a raiz.
	VERTEX -= NORMAL * (0.0016+0.0031*guide.z)*wet*smoothstep(0.0,0.35,guide.y);
}

void fragment() {
	float wet = finish.z;
	float gloss = finish.x;
	float thick = finish.y;
	float seed = guide.w;
	// UV2 em metros. A direção longitudinal se deforma com a pele de ossos.
	vec3 strand = dFdx(VERTEX)*dFdy(UV2.x)-dFdy(VERTEX)*dFdx(UV2.x);
	float weave = 0.54*sin(67.0*UV2.y+seed)+0.29*sin(99.0*UV2.y+8.0*seed);
	// Três escalas de fibra. O filtro derruba apenas a frequência
	// que passa do tamanho do pixel, preservando clumps à distância.
	float grid = guide.x*(10.0-3.0*thick)+weave;
	float split = sin(guide.x*5.3+seed+weave*0.61);
	float breakup = (1.0-smoothstep(0.33,1.4,fwidth(guide.x)))*(1.0-guide.z);
	float filaments = sin(3.1*grid+1.4*split)*(1.0-smoothstep(0.8,2.7,fwidth(grid)));
	float detail = (1.0-smoothstep(2.0,8.2,fwidth(grid)))*(1.0-guide.z);
	float grain = sin(grid+seed)+0.37*sin(2.23*grid+1.3);
	float border = 0.87+0.079*sin(guide.y*17.0+seed)-0.071*wet;
	border += 0.077*split;
	float tip = smoothstep(0.46,0.91,guide.y);
	border -= 0.21*tip*breakup*max(0.0,grain);
	if (guide.z<0.5 && abs(guide.x)>border+detail*0.12*grain) { discard; }
	if (dot(NORMAL,VIEW)<0.0) { NORMAL=-NORMAL; }
	strand -= NORMAL*dot(strand,NORMAL);
	if (dot(strand,strand)>1e-18) {
		vec3 tangent = normalize(strand);
		vec3 across = normalize(cross(NORMAL,tangent));
		NORMAL = normalize(NORMAL+across*(0.095*detail*grain+0.045*weave+0.072*breakup*split)+tangent*0.058);
		TANGENT = normalize(tangent - NORMAL * dot(tangent,NORMAL));
		BINORMAL = normalize(cross(NORMAL,TANGENT));
		ANISOTROPY_FLOW = vec2(0.0,1.0);
		ANISOTROPY = 0.51+0.28*gloss;
	}
	vec3 pigment = pow(max(COLOR.rgb,vec3(0.0)),vec3(2.2));
	pigment *= (1.0+detail*grain*0.26+weave*0.083+0.12*breakup*split+0.16*filaments)*(1.0-0.36*wet);
	pigment *= mix(0.77,1.04,smoothstep(0.05,0.69,guide.y));
	if (OUTPUT_IS_SRGB) { pigment = pow(max(pigment,vec3(0.0)),vec3(0.551))*0.815; }
	ALBEDO = pigment;
	ROUGHNESS = clamp(0.72-0.30*gloss-0.10*wet+weave*0.042,0.32,0.78);
	SPECULAR = 0.07+0.23*gloss+0.08*wet;
}
