// Tudo em metros de repouso, origem nos olhos. A trama não "nada" quando
// a câmera gira. As menores frequências sobrevivem ao afastamento da lente.
void body_marks(vec3 p, float px, inout vec3 c, inout float rough, inout float h) {
	if (px > 0.016 || p.y > -0.10) {return;}
	vec4 marks = unpack_six(coast.y);
	float H = bh();
	vec3 q = p/H;
	float ax = abs(q.x);
	float near = 1.0-smoothstep(0.004,0.016,px);
	float fine = 1.0-smoothstep(0.0009,0.0045,px);
	float limbs = smoothstep(0.021,0.081,ax);
	float side = 1.0-smoothstep(0.110,0.143,ax);
	float thigh = smoothstep(-0.657,-0.559,q.y)*(1.0-smoothstep(-0.432,-0.362,q.y))*side;
	float hip = exp(-sq((q.y+0.398)*13.4))*limbs*side;
	float upper = smoothstep(-0.247,-0.136,q.y);
	vec2 u = vec2(p.x+0.66*p.z,p.y-0.22*p.z);
	float mottling = vnoise(u*33.0);
	c *= 1.0 + (mottling-0.5)*vec3(0.047,0.081,0.093)*near;
	if (thigh+hip > 0.002) {
		// Depressões rasas de diâmetros diferentes, espalhadas sob a pele.
		float area = thigh*(0.43+0.57*limbs)*(1.0-0.52*smoothstep(-0.018,0.032,p.z));
		vec2 t = u+0.005*vec2(mottling,vnoise(u*52.0));
		float lobes = vnoise(t*83.0)*0.68 + vnoise(t*145.0)*0.32;
		float valleys = smoothstep(0.54,0.84,lobes)*near*area*marks.x;
		h -= 0.20*valleys;
		rough += 0.054*valleys;
		c *= 1.0-0.085*valleys;
		vec2 trail = vec2(u.x+0.21*p.z+0.003*mottling,p.y);
		float threads = smoothstep(0.68,0.9,vnoise(trail*vec2(370.0,25.0)));
		float marks_k = threads*fine*marks.y*hip;
		c = mix(c, sqrt(max(vec3(0.0),c))*vec3(1.0,0.81,0.73), 0.38*marks_k);
		h -= 0.038*marks_k;
		rough -= 0.09*marks_k;
	}
	if (fine > 0.0) {
		float follicles = smoothstep(0.63,0.91,vnoise(u*648.0))*marks.w*fine;
		c *= 1.0-0.16*follicles;
		h -= 0.034*follicles;
		vec2 cell = u*91.0;
		vec2 seed = floor(cell);
		vec2 center = vec2(hash12(seed+3.78),hash12(seed+5.2))*0.64+0.18;
		float spot = 1.0-smoothstep(0.035,0.16,length(fract(cell)-center));
		float amount = step(1.0-marks.z*(0.11+0.37*upper),hash12(seed+7.4));
		c *= 1.0-vec3(0.27,0.50,0.58)*amount*spot*fine;
	}
}

float perspiration(vec3 p, float px, float wet, float clock, inout vec3 c, inout float h) {
	float fatigue = mod(alive.z,2.0);
	float thermal = clamp(alive.x,0.0,1.0);
	float brow = smoothstep(0.004,0.016,p.y)*(1.0-smoothstep(0.055,0.082,p.y));
	float zone = exp(-sq((p.y+0.24)/0.18));
	float cheek = exp(-sq((abs(p.x)-0.042)/0.027)-sq((p.y+0.027)/0.022));
	float blood = thermal*(0.71*zone+0.54*cheek+0.22*brow);
	c *= vec3(1.0+0.075*blood,1.0-0.17*blood,1.0-0.13*blood);
	float film = clamp(wet*0.74+fatigue*(0.26+0.6*brow+0.34*zone),0.0,1.0);
	if (px >= 0.006 || film<0.02) {return film;}
	// Cada célula retém uma gota ou deixa um filete curto. A fase da queda
	// é contínua dentro da célula, inclusive quando a pessoa troca de pose.
	vec2 q = vec2(p.x+p.z*0.68,p.y)*vec2(89.0,34.0);
	vec2 cell = floor(q);
	float pick = hash12(cell+41.7);
	float t = fract(clock*(0.115+0.07*pick)+hash12(cell+31.2));
	float stream = step(0.71,hash12(cell+11.8));
	float phase = mix(0.5,smoothstep(0.1,0.95,t),stream);
	vec2 center = vec2(0.22+0.56*hash12(cell),0.77-0.56*phase);
	vec2 d = (fract(q)-center)*vec2(1.0,2.62);
	float r = (0.074+0.106*hash12(cell-7.1))*(1.0+0.34*wet);
	float k = smoothstep(1.0-film,1.18-film,pick)*(1.0-smoothstep(0.002,0.006,px));
	k *= 1.0-stream*(1.0-smoothstep(0.0,0.12,t)+smoothstep(0.84,1.0,t));
	float dome = (1.0-smoothstep(0.30*r,r,length(d)))*k;
	float tail = stream*k*(1.0-smoothstep(0.0,0.062,abs(d.x)))*smoothstep(0.0,r,d.y)*(1.0-smoothstep(0.17,0.44,d.y));
	h += 0.16*dome+0.034*tail;
	c *= 1.0-0.16*dome-0.055*tail;
	return clamp(0.63*film+0.75*dome+0.25*tail,0.0,1.0);
}
