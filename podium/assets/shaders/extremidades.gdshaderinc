// O atlas da pele é comum a todos os atletas. Medidas em décimos de
// milésimo de UV, com os dois lados espelhados. Cada unha tem eixos
// próprios para que a meia-lua e o bordo acompanhem a falange.
vec2 nail_coords(vec2 uv, bool foot) {
	vec2 p = uv * 10000.0;
	vec2 center;
	vec2 size;
	vec2 side;
	if (foot) {
		p.x = max(p.x, 3894.0 - p.x);
		if (p.x < 3000.0) {
			center = vec2(2803.0, 214.0); size = vec2(31.0, 28.0); side = vec2(0.91,-0.42);
		} else if (p.x < 3250.0) {
			center = vec2(3127.0, 135.0); size = vec2(15.0, 13.0); side = vec2(1.0,0.03);
		} else if (p.x < 3440.0) {
			center = vec2(3357.0, 219.0); size = vec2(13.0, 12.0); side = vec2(0.93,0.37);
		} else if (p.x < 3590.0) {
			center = vec2(3541.0, 379.0); size = vec2(13.2, 10.5); side = vec2(0.61,0.79);
		} else {
			center = vec2(3637.0, 574.5); size = vec2(12.2, 8.5); side = vec2(0.19,0.98);
		}
	} else {
		p.x = max(p.x, 11250.0 - p.x);
		if (p.x < 6050.0) {
			center = vec2(5875.0, 553.0); size = vec2(34.0, 25.0); side = vec2(0.99,0.10);
		} else if (p.x < 6520.0) {
			center = vec2(6237.0, 161.0); size = vec2(24.0, 27.0); side = vec2(0.98,0.19);
		} else if (p.x < 6975.0) {
			center = vec2(6797.0, 137.0); size = vec2(25.0, 26.0); side = vec2(0.96,0.27);
		} else if (p.y < 630.0) {
			center = vec2(7122.0, 440.0); size = vec2(23.0, 26.0); side = vec2(0.80,0.60);
		} else {
			center = vec2(7172.0, 809.0); size = vec2(21.0, 17.0); side = vec2(0.57,0.82);
		}
	}
	p -= center;
	return vec2(dot(p, side), dot(p, vec2(-side.y,side.x))) / size;
}

// Leito rosado e borda livre curta. Relevo e reflexo do esmalte
// acompanham os dedos dobrados porque a derivada é tirada em vista.
float fingertips(inout vec3 c, inout float rough, float pressure, float pixel, float curvature, float mask) {
	bool foot = c1.w < 0.0;
	vec2 q = nail_coords(suv, foot);
	vec2 sq = q * q;
	float d = sqrt(length(sq));
	float aa = clamp(pixel * (foot ? 222.0 : 165.0), 0.046, 0.30);
	float detail = 1.0 - smoothstep(0.0011, 0.0031, pixel);
	float plate = 1.0 - smoothstep(0.96 - aa, 0.96 + aa, d);
	// A máscara de origem cobre apenas as mãos e varia entre os lados.
	float nail = foot ? plate : max(0.86 * plate, smoothstep(0.28, 0.86, mask));
	float edge = (1.0 - smoothstep(0.02, 0.17 + aa, abs(1.04 - d))) * detail;
	float arc = q.y - 0.28 * sq.x;
	float tip = 1.0 - smoothstep(-0.82 - aa, -0.82 + aa, arc);
	float moon = smoothstep(0.57 - aa, 0.77 + aa, q.y - 0.80 * sq.x);
	float joint = smoothstep(0.02, 0.61, -curvature);
	float stria = sin(39.0 * q.x + 0.39 * sin(5.4 * q.y)) * (1.0 - smoothstep(0.05, 0.49, fwidth(q.x)));
	vec3 bed = c * vec3(1.03, 0.72, 0.81) + vec3(0.076, 0.050, 0.049);
	bed = mix(bed, vec3(0.61, 0.404, 0.335), 0.16 + 0.21 * pressure);
	bed *= 1.0 + detail * (0.021 * stria - 0.13 * min(sq.x, 1.0));
	bed = mix(bed, vec3(0.68,0.59,0.51), max(0.31 * moon, 0.66 * tip) * detail);
	c *= 1.0 - vec3(0.087, 0.13, 0.17) * (joint + 0.89 * edge);
	c += pressure * 0.062 * smoothstep(0.10,0.41,curvature) * vec3(0.29,0.24,0.19);
	c = mix(c, bed, nail);
	rough = mix(rough + 0.052 * joint, 0.335 + 0.034 * stria, nail);
	return detail * (nail * (0.00021 + 0.00029 * max(0.0,1.0 - sq.x)) - 0.00019 * edge);
}

// Distância a partir do punho no molde, em metros. O sulco junto ao
// polegar termina na base da palma. No dorso surgem tendões sob carga.
float palm(inout vec3 c, float pressure, float pixel) {
	float x = c0.y - eixo_braco.z;
	float y = (c1.x - 1.0) * arm_m;
	float side = abs(c0.x) * face_dims.x - arm_axis_x.z;
	float inside = 1.0 - smoothstep(-0.014, 0.004, side);
	float zone = smoothstep(-0.017, 0.009, y) * (1.0 - smoothstep(0.082, 0.125, y));
	float heel = 1.0 - smoothstep(0.032, 0.056, abs(x - 0.003));
	float detail = 1.0 - smoothstep(0.0010, 0.0030, pixel);
	float across = risco(y - 0.076 + 0.26*x + 3.2*x*x, 0.0014) * (1.0 - smoothstep(0.005, 0.031, x));
	across += risco(y - 0.053 - 0.41*x + 5.0*x*x, 0.0016) * smoothstep(-0.034, -0.012, x);
	across += risco(x - 0.012 - 18.0*(y-0.045)*(y-0.045), 0.0017) * (1.0 - smoothstep(0.069, 0.084, y));
	float wrist_line = risco(y + 0.001 + 0.06*x, 0.00135) + 0.48 * risco(y + 0.005, 0.00125);
	float cut = noise2(suv * 216.0);
	float fold = min(1.0, inside * heel * detail * (zone * across + wrist_line)) * (0.47 + 0.68 * cut);
	// Tendões em leque, do punho aos nós dos dedos.
	float step_x = 0.009 + 0.135 * clamp(y,0.0,0.111);
	float tendon = risco((fract((x-0.003)/step_x) - 0.5) * step_x, 0.0031);
	tendon *= (1.0 - inside) * zone * heel * detail * (0.48 + 0.52 * pressure);
	float tint = inside * smoothstep(-0.020, 0.028, y);
	c = mix(c, c * vec3(1.07,1.02,1.03) + vec3(0.025,0.013,0.010), tint);
	c *= 1.0 + 0.034 * tendon - vec3(0.11, 0.18, 0.20) * fold;
	return 0.00038 * tendon - 0.00023 * fold;
}

// Os grãos aderem ao relevo da pele. Em planos abertos a cor média
// substitui o desenho de cada grão, sem depender do ruído da tela.
float beach_contact(inout vec3 c, inout float rough, inout float glow, float water, float pixel) {
	float forearm = smoothstep(0.43, 0.99, c1.x);
	float shin = smoothstep(0.46, 1.01, c1.y);
	float hand = smoothstep(0.38, 0.91, c1.w);
	float foot = smoothstep(0.34, 0.91, -c1.w);
	float knee = 1.0 - smoothstep(0.025, 0.11, abs(c1.y - 0.5));
	float leg = 0.19 * knee + 0.69 * shin + 0.31 * foot;
	float zone = mix(leg, 0.35 * forearm + 0.28 * hand, c0.z);
	// A unha lisa retém menos grãos que as dobras dos dedos.
	if (max(hand,foot) > 0.5) {
		vec2 q = nail_coords(suv, foot > 0.5);
		zone *= 0.43 + 0.57 * smoothstep(0.6, 1.12, length(q));
	}
	if (zone < 0.005) {
		return 0.0;
	}
	vec2 uv = suv * 124.0 + derme.x * vec2(9.7, 4.8);
	float islands = 0.62 * noise2(uv * 0.76) + 0.38 * noise2(uv * 2.31);
	float fill = clamp(zone * sand_amount * (0.66 + 0.53 * islands + 0.29 * water), 0.0, 1.0);
	float cluster = smoothstep(0.69, 1.13, islands + fill * 0.67) * fill;
	// Duas escalas de ruído quebram a regularidade da grade de grãos.
	// Os pontos subpixel viram cobertura média na distância de jogo.
	vec2 cells = uv * 10.5;
	float fine = 1.0 - smoothstep(0.36, 0.88, max(length(dFdx(cells)),length(dFdy(cells))));
	cells += vec2(noise2(uv * 3.0), noise2(uv.yx * 4.35)) * 0.83;
	vec2 seed = floor(cells);
	float limit = hash2(seed + 2.6);
	float show = smoothstep(-0.12, 0.18, 0.72 * fill + 0.39 * cluster - limit);
	vec2 offset = fract(cells) - 0.27 - vec2(hash2(seed),hash2(seed+8.1)) * 0.46;
	float grain = (1.0 - smoothstep(0.18, 0.39, length(offset))) * show;
	float solid = mix(0.182 * fill, grain, fine);
	float coat = clamp(0.49 * cluster + 0.86 * solid, 0.0, 0.92);
	vec3 sand = mix(vec3(0.604,0.448,0.248),vec3(0.275,0.171,0.078),water);
	sand *= 0.79 + 0.39 * islands + 0.45 * fine * (hash2(seed+4.0) - 0.5);
	c = mix(c, sand, coat);
	rough = mix(rough, 0.88 - 0.28 * water, coat);
	glow *= 1.0 - 0.84 * coat;
	return 0.00024 * grain * fine + 0.00017 * cluster;
}
