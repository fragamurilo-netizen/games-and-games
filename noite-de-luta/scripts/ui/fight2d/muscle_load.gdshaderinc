// Contrações calculadas a partir da pose final. Tudo no referencial de
// montagem em decímetros, antes do giro do ombro e da dobra do joelho.
uniform vec4 muscle_l : source_color, color_conversion_disabled = vec4(0.); // flexor e extensor do braço, quadríceps, posterior
uniform vec4 muscle_r : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 distal_load : source_color, color_conversion_disabled = vec4(0.); // antebraços, panturrilhas
uniform vec2 core_load; // oblíquos
uniform vec4 deep_wave : source_color, color_conversion_disabled = vec4(0.); // depressão, retorno lateral, arraste e 1/raio²

// O ventre sobe e encurta. Ao mesmo tempo as duas inserções ficam mais
// aparentes. Deslocamentos de sinais opostos evitam inflar todo o membro.
float arm_load(vec3 p, vec2 effort, float curl, float grip) {
	vec3 a = p - vec3(.146,5.244,1.677);
	float t = dot(a.yz,vec2(-.7698,.6383));
	float side = dot(a.yz,vec2(.6383,.7698));
	float front = smoothstep(-.04,.27,a.x);
	float outer = smoothstep(-.14,.29,side);
	float h = 0.;
	if (t < 2.24) {
		float belly = spot(vec2(t-1.31+.285*curl,side-.08),vec2(.59-.16*curl,.388));
		float valley = spot(vec2(t-1.69+.15*curl,a.x-.36),vec2(.295,.314));
		float biceps = .094*belly - .038*valley;
		float head = spot(vec2(t-1.165-.26*a.x,a.x+.25),vec2(.58,.357));
		float split = spot(vec2(t-1.34,a.x+.335-.21*(t-1.36)),vec2(.415,.086));
		float triceps = .095*head - .034*split;
		h = effort.x * (biceps*front - .025*head) + effort.y * (triceps - .023*belly*front);
		// A porção anterior do deltoide assume a carga do braço estendido.
		h += effort.y*outer*(.048*spot(vec2(t-.34,a.x-.19),vec2(.40,.38))
			- .029*spot(vec2(t-.78+.43*a.x,a.x),vec2(.167,.49)));
		h *= smoothstep(-.22,.18,t)*(1.-smoothstep(1.85,2.21,t));
	}
	if (t > 1.68) {
		vec3 e = p - vec3(.132,3.493,3.129);
		float u = dot(e,vec3(.717,-.46,.522));
		float s = dot(e,vec3(-.589,0.,.809));
		float ext = dot(e,vec3(.372,.888,.27));
		float radial = spot(vec2(u-.614,ext-.133+.21*u),vec2(.526,.235));
		float tendon = spot(vec2(u-1.133,ext+.026+.177*u),vec2(.438,.107));
		h += grip * (.062*radial - .026*tendon) * smoothstep(-.03,.24,s)
			* smoothstep(1.68,1.99,t) * smoothstep(-.07,.23,u) * (1.-smoothstep(1.45,1.77,u));
	}
	return h;
}

float leg_load(vec3 p, vec2 effort, float curl, float calf) {
	float y = p.y;
	float z = p.z - 1.581 + .115 * (y + 3.694);
	float x = p.x - .32 + .047 * (y + 3.694);
	if (y > -3.694) {
		float outer = spot(vec2(y+2.31-.22*curl,z-.41-.11*(y+2.46)),vec2(.76,.357));
		float medial = spot(vec2(y+3.064-.14*curl,z+.27+.12*(y+2.8)),vec2(.44,.268));
		float groove = spot(vec2(y+2.82,z+.13+.17*(y+2.77)),vec2(.55,.123));
		float quad = .081*outer + .092*medial - .037*groove;
		float ham = spot(vec2(y+2.50-.29*curl,z-.21),vec2(.647,.373));
		float tendon = spot(vec2(y+3.11,z-.23),vec2(.32,.248));
		return smoothstep(-3.63,-3.27,y)*(effort.x*quad*smoothstep(-.29,.29,x)
			+ effort.y*(.084*ham-.026*tendon)*(1.-smoothstep(-.43,.012,x)));
	}
	x -= .135 * (y + 3.694);
	z += .049 * (y + 3.694);
	float heads = spot(vec2(y+5.17-.59*z-.20*calf,abs(z-.081)-.214),vec2(.713,.234));
	float channel = spot(vec2(y+5.05,z-.083),vec2(.576,.102));
	float soleus = spot(vec2(y+5.51,x+.219),vec2(.719,.272));
	return calf*smoothstep(-6.88,-6.19,y)*(1.-smoothstep(-4.38,-3.84,y))
		* ((.083*heads-.034*channel)*(1.-smoothstep(-.322,.05,x))
		+ .044*soleus*smoothstep(.05,.28,z));
}

// Laçar a lateral encurtada pela torção entre o tórax e a pelve.
// A linha central é comum aos dois lados, sem salto em Z = 0.
float torso_load(vec3 p, float brace, float push) {
	float z = p.z;
	float y = p.y;
	float oblique = spot(vec2(z-1.057-.143*(y-2.61),y-2.592),vec2(.296,.764));
	float seam = spot(vec2(z-.755-.16*(y-2.6),y-2.64),vec2(.139,.693));
	float rectus = spot(vec2(z-.355,y-2.674),vec2(.31,.78));
	float pec = spot(vec2(z-.872,y-4.11-.27*z),vec2(.581,.591));
	float drag = spot(vec2(z-1.169,y-3.647-.291*z),vec2(.421,.243));
	return smoothstep(.29,.92,p.x)*smoothstep(.0,.203,z)*(1.-smoothstep(5.02,5.47,y))
		* (brace*(.066*oblique-.034*seam+.039*rectus)*regional.x
		+ push*(.049*pec-.023*drag)*(1.-lash_k));
}

float muscle_load(vec3 rest, vec2 weights, vec2 bend) {
	bool left_side = rest.z > 0.;
	vec3 p = vec3(rest.xy,abs(rest.z));
	vec4 effort = left_side ? muscle_l : muscle_r;
	vec2 distal = left_side ? distal_load.xz : distal_load.yw;
	float h = 0.;
	if (weights.x > .001) {
		float sleeve = coat > 0. ? smoothstep(2.33,2.68,p.z) : 1.;
		h += sleeve*weights.x*arm_load(p,effort.xy,bend.x,distal.x);
	}
	if (weights.y > .001) {
		float exposed = trunks.x > trunks.y ? 1.-smoothstep(trunks.y-.28,trunks.y+.04,p.y) : 1.;
		h += exposed*weights.y*leg_load(p,effort.zw,bend.y,distal.y);
	}
	float trunk = max(0.,1.-weights.x-weights.y);
	if (coat <= 0. && trunk > .001 && p.y > .8 && p.y < 5.47) {
		float brace = left_side ? core_load.x : core_load.y;
		h += trunk*torso_load(p,brace,effort.y);
	}
	return h;
}

// A pele comprimida devolve parte do volume à periferia.
// Alargar na direção do golpe sem atravessar de uma perna à outra.
float deep_offset(float q, float along, vec2 weights) {
	float r2 = q*deep_wave.w;
	float field = exp2(-1.59*r2);
	float ring = sqrt(r2)-.95;
	float move = along*sqrt(deep_wave.w);
	float leg = 1.-smoothstep(-.57,.12,pressure_at.y);
	float region = mix(max(0.,1.-weights.x-weights.y),weights.y,leg);
	return region*(exp2(-6.*ring*ring)*deep_wave.y - deep_wave.x*field
		+ deep_wave.z*move*field);
}


// Avaliar a mesma superfície sobre os vértices para a silhueta e por
// fragmento no close para que o gradiente atravesse as arestas da malha.
float pressure_profile(vec3 p, vec2 weights, float top) {
	if (abs(pressure_at.w) + abs(tissue_wave.z) + abs(deep_wave.x) < .0001) {
		return 0.;
	}
	vec3 d = p - pressure_at.xyz;
	// A canela comprime uma faixa. Um raspão distribui menos força
	// na direção do deslocamento e preserva os lados da marca.
	float along = dot(d,tissue_stroke.xyz);
	float q = max(0.,dot(d,d) - tissue_stroke.w*along*along);
	float center = exp2(-1.55 * q * tissue_wave.y);
	float ring = sqrt(q) - tissue_wave.w;
	float bulge = exp2(-5. * ring * ring * tissue_wave.y);
	// O cós e a barra limitam o retorno para fora da pele coberta.
	float cloth = trunks.x > trunks.y ? smoothstep(trunks.y-.12,trunks.y+.22,p.y) *
		(1. - smoothstep(trunks.x-.12,trunks.x+.22,p.y)) : 0.;
	float offset = bulge * tissue_wave.z - center * pressure_at.w;
	if (deep_wave.w > 0. && q*deep_wave.w < 8.) {
		offset += deep_offset(q,along,weights);
	}
	return offset - max(offset,0.) * max(cloth, top);
}
