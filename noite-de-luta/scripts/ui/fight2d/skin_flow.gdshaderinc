// Coordenadas de repouso, em decímetros. O arco em torno da cabeça evita esticar
// o filete perto da orelha quando a bochecha vira de perfil.
vec2 wound_origin(int site) {
	if (site == 0) return vec2(.425, 7.514);
	if (site == 1) return vec2(.485, 7.07);
	if (site == 2) return vec2(.068, 7.013);
	return vec2(.155, 6.62);
}

// Área coberta por uma linha mais estreita que o pixel. Preserva a espessura
// aparente em plano aberto sem engrossar o traço de perto.
float film_edge(float distance_to_axis, float radius, float aa) {
	return (1. - smoothstep(max(0., radius - aa), radius + aa, distance_to_axis))
		* min(1., 1.65 * radius / aa);
}

// Um caminho por corte. Desvia da órbita, contorna a maçã e converge
// para o queixo. A trilha seca acompanha a pele ao inclinar a cabeça.
float runoff(vec2 p, vec2 delta, float bend, float width, float seed, float aa) {
	float d2 = dot(delta, delta);
	if (d2 < .00004) return 0.;
	// Retifica a curva ANTES de projetar. Medir a distância à reta
	// errada interrompia o filete ao contornar a órbita ou girar a cabeça.
	float wobble = .009 * sin(20. * p.y + seed) + .004 * sin(58. * p.y + seed * 5.);
	vec2 q = p - vec2(bend + wobble * smoothstep(.0,.064,abs(p.y)),0.);
	float travel = clamp(dot(q, delta) / d2, 0., 1.);
	vec2 offset = q - delta * travel;
	// Uma gota alongada se acumula na ponta. O miolo é mais espesso
	// que a película translúcida que adere aos dois lados do sulco.
	float tip = smoothstep(.94, 1., travel);
	float rad = width * (.81 - .37 * travel + .13 * sin(42. * p.y + seed) + .68 * tip);
	float dist = length(offset);
	float thread = film_edge(dist,rad,aa);
	float wet_edge = film_edge(dist,rad * 1.58,aa);
	return (.74 * thread + .26 * wet_edge) * smoothstep(.0,.013,d2);
}

void wound_film(vec3 rest, float px, float skin_id, float side, vec4 lesions, vec4 rate,
		float neck, inout float bruise, inout float stain, inout float fresh, inout vec2 lips) {
	vec2 face_p = vec2(atan(rest.z * side, max(.01, rest.x - .36)), rest.y);
	float aa = clamp(.38 * px, .002, .05);
	float noise_k = hn(rest * vec3(22., 10., 23.) + skin_id * 9.);
	for (int i = 0; i < 4; i++) {
		if (lesions[i] < .001) continue;
		vec2 d = face_p - wound_origin(i);
		float size = smoothstep(.0, .52, lesions[i]);
		float live = smoothstep(.0, .45, rate[i]);
		float seed = skin_id * 35. + float(i) * 3.61;
		// As bordas acompanham a direção da pele em cada região.
		float slope = i == 0 ? -.24 : (i == 3 ? 1.38 : .31);
		slope += .13 * sin(seed * 1.81);
		vec2 along = normalize(vec2(1.,slope));
		vec2 split = vec2(dot(d,along),dot(d,vec2(-along.y,along.x)));
		split.y -= .005 * sin(95. * split.x + seed) + .004 * sin(39. * split.x - seed);
		float extent = (.037 + .119 * size) * (i == 2 ? .44 : (i == 3 ? .60 : 1.));
		float tension = 1. + .20 * expression.x + .16 * expression.y;
		// A fenda é mais estreita após estancar a hemorragia.
		float radius = (.007 + .010 * size) * (.70 + .63 * noise_k) * tension * (.83 + .17 * live);
		float s = split.x / extent;
		float band = 1. - smoothstep(.53,1.14,abs(s));
		float cut = length(vec2(radius * s,split.y * (1. + .53 * abs(s))));
		float seam = film_edge(cut, radius, aa);
		float swollen = spot(split, vec2(extent * 1.43, .067)) * size;
		bruise += .76 * swollen;
		// A margem elevada é pálida junto ao centro escuro. Com a
		// coagulação a película perde o brilho e a fenda continua.
		float margin = film_edge(abs(abs(split.y) - radius * 1.53), radius * .58, aa);
		lips.x = max(lips.x, band * margin * size);
		lips.y = max(lips.y, band * seam * (.51 + .49 * size));
		float drop = -d.y;
		float skirt = smoothstep(.01, .24, drop);
		float chin = 1. - smoothstep(6.28, 6.85, rest.y);
		float bend = (i == 0 ? .165 : (i == 2 ? .048 : .022)) * skirt;
		bend -= chin * (i < 2 ? .265 : .080);
		vec2 scale_track = vec2(-.62, .96);
		vec2 head = trace[i].xy * scale_track;
		vec2 old = trace[i].zw * scale_track;
		float width = (.006 + .014 * live + .005 * size) * (.79 + .51 * noise_k);
		float mobile = runoff(d, head, bend, width, seed, aa);
		float dry = runoff(d, old, bend, width * 1.42, seed, aa);
		// Só a frente mais carregada bifurca, e o ramo secundário perde vazão.
		float fork = smoothstep(.19, .62, rate[i]) * smoothstep(.25, .68, length(head) + .18 * neck);
		if (fork > .0) {
			float branch = smoothstep(.065,.38,drop);
			mobile = max(mobile, fork * runoff(d, head * .78, bend - .126 * branch, width * .49, seed + 2., aa));
		}
		float smear = spot(vec2(d.x - bend, d.y + .08), vec2(.082, .19))
			* smoothstep(.28, .7, noise_k) * (.14 + .42 * live) * size;
		// O plasma deixa uma borda difusa. A mancha antiga perde cor
		// sem reaparecer brilhante quando se abre outro corte no rosto.
		float rim = max(mobile * (.54 + .46 * live), dry * (.18 + .32 * noise_k));
		if (fine_skin && live > .01 && abs(d.x) < .38 && abs(d.y) < .33) {
			// O líquido se acumula nos poros sob a margem e é diluído pelo suor.
			vec2 speck = d * vec2(26.,30.);
			float chance = hh(vec3(floor(speck),seed));
			float halo = spot(d + vec2(0.,.051),vec2(.165,.193));
			float bead = film_edge(length(fract(speck) - .50), .18 * live, aa * 26.);
			smear = max(smear, bead * smoothstep(.74,.91,chance) * halo * size);
		}
		float stain_k = max(seam * (.66 + .34 * size), rim + smear * (1. - rim));
		stain = max(stain, stain_k);
		fresh = max(fresh, live * max(.85 * seam, mobile));
	}
}
