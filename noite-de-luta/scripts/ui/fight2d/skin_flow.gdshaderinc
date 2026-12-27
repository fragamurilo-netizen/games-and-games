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
	float travel = clamp(dot(p, delta) / d2, 0., 1.);
	vec2 offset = p - delta * travel;
	float wobble = .010 * sin(20. * p.y + seed) + .004 * sin(58. * p.y + seed * 5.);
	offset.x -= wobble * smoothstep(.0, .08, travel) + bend;
	float tip = smoothstep(.91, 1., travel);
	float rad = width * (.92 - .46 * travel + .14 * sin(42. * p.y + seed) + .86 * tip);
	return film_edge(length(offset), rad, aa) * smoothstep(.0, .013, d2);
}

void wound_film(vec3 rest, float px, float skin_id, float side, vec4 lesions, vec4 rate,
		float neck, inout float bruise, inout float stain, inout float fresh) {
	vec2 face_p = vec2(atan(rest.z * side, max(.01, rest.x - .36)), rest.y);
	float aa = clamp(.38 * px, .002, .05);
	float noise_k = hn(rest * vec3(22., 10., 23.) + skin_id * 9.);
	for (int i = 0; i < 4; i++) {
		if (lesions[i] < .001) continue;
		vec2 d = face_p - wound_origin(i);
		float size = smoothstep(.0, .52, lesions[i]);
		float live = smoothstep(.0, .45, rate[i]);
		float seed = skin_id * 35. + float(i) * 3.61;
		float slope = i == 0 ? -.19 : (i == 3 ? 1.8 : .31);
		vec2 split = vec2(d.x, d.y - slope * d.x - .004 * sin(120. * d.x + seed));
		float radius = (.006 + .010 * size) * (.62 + .69 * noise_k);
		float seam = film_edge(length(split * vec2(i == 3 ? .49 : .159, 1.)), radius, aa);
		float swollen = spot(split, vec2(.142, .045)) * size;
		bruise += .51 * swollen;
		float drop = -d.y;
		float skirt = smoothstep(.01, .24, drop);
		float chin = 1. - smoothstep(6.28, 6.85, rest.y);
		float bend = (i == 0 ? .165 : (i == 2 ? .048 : .022)) * skirt;
		bend -= chin * (i < 2 ? .265 : .080);
		vec2 scale_track = vec2(-.62, .96);
		vec2 head = trace[i].xy * scale_track;
		vec2 old = trace[i].zw * scale_track;
		float width = (.005 + .011 * live + .004 * size) * (.70 + .64 * noise_k);
		float mobile = runoff(d, head, bend, width, seed, aa);
		float dry = runoff(d, old, bend, width * 1.42, seed, aa);
		// Só a frente mais carregada bifurca, e o ramo secundário perde vazão.
		float fork = smoothstep(.48, .92, rate[i]) * smoothstep(.26, .73, neck);
		if (fork > .0) {
			mobile = max(mobile, fork * runoff(d, head * .76, bend - .12 * skirt, width * .48, seed + 2., aa));
		}
		float smear = spot(vec2(d.x - bend, d.y + .08), vec2(.082, .19))
			* smoothstep(.28, .7, noise_k) * (.14 + .42 * live) * size;
		float rim = max(mobile * (.49 + .49 * live), dry * (.18 + .24 * noise_k));
		float stain_k = max(seam * (.66 + .34 * size), rim + smear * (1. - rim));
		stain = max(stain, stain_k);
		fresh = max(fresh, live * max(.85 * seam, mobile));
	}
}
