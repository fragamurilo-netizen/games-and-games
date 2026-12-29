// O atlas da pele é comum a todos os atletas. Medidas em décimos de
// milésimo de UV, com os dois lados espelhados. Cada unha tem eixos
// próprios para que a meia-lua e o bordo acompanhem a falange.
uniform vec4 polish : source_color = vec4(0.0);
uniform sampler2D extremity_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 ridge_offset = vec2(0.0);
uniform float sole_level = 0.8;
uniform vec4 mat_load = vec4(0.0); // palma E/D, sola E/D

// A polpa dos dedos, a palma e a sola têm cristas mais altas que o dorso.
// O molde em repouso fixa os sulcos na pele enquanto a articulação gira.
// O mapa monocanal tem sua própria cadeia de mipmaps, sem textura por atleta.
float skin_ridges(inout vec3 color, inout float roughness, float force, float pixel, float nail) {
	float detail = 1.0 - smoothstep(0.00024, 0.00110, pixel);
	float side = abs(c0.x) * face_dims.x - arm_axis_x.z;
	float inner = 1.0 - smoothstep(-0.009, 0.008, side);
	float sole = 1.0 - smoothstep(0.009, 0.038, c1.z * torso_m + sole_level);
	float pad = c1.w > 0.0 ? inner : sole;
	float skin = smoothstep(0.41, 0.92, abs(c1.w)) * (1.0 - smoothstep(0.01, 0.32, nail));
	vec2 uv = suv * 12.0 + ridge_offset;
	float ridge = texture(extremity_relief, uv).r - 0.5;
	float level = skin * detail * mix(0.16, 1.0, pad);
	float contrast = ridge * level;
	roughness += 0.079 * contrast + 0.041 * pad * skin * detail;
	color *= 1.0 + contrast * vec3(0.080, 0.115, 0.132);
	// A carga clareia a pele da zona de pressão e aplaina o microrelevo.
	color += (1.0 - smoothstep(0.0008, 0.0030, pixel)) * skin * pad * force * vec3(0.031, 0.026, 0.020);
	return 0.000099 * contrast * (1.0 - 0.41 * force);
}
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
	// A camada de verniz termina antes da cutícula. O reflexo segue a
	// convexidade da unha, com uma faixa mais translúcida nas bordas.
	float enamel = polish.a * (1.0 - smoothstep(0.76 - aa, 0.94 + aa, d));
	vec3 lacquer = polish.rgb * (1.06 - 0.18 * min(sq.x, 1.0) + detail * 0.025 * stria);
	bed = mix(bed, lacquer, enamel * 0.982);
	c = mix(c, bed, nail);
	rough = mix(rough + 0.052 * joint, 0.335 + 0.034 * stria - 0.116 * enamel, nail);
	// O bordo da unha é translúcido. Pele mais espessa no apoio
	// dos dedos e linhas finas do lado da cutícula.
	float relief = 0.0;
	if (pixel < 0.0021) {
		float cuticle = risco(d - 1.13,0.096 + aa) * smoothstep(0.0,0.49,q.y);
		float glint = risco(q.x + 0.34 - q.y * 0.07,0.14 + aa) * plate;
		float pad = (1.0 - smoothstep(1.02,1.84,d)) * (1.0 - nail);
		float ridge = risco(q.y - 1.68 + 0.17 * sq.x,0.082 + aa) * (1.0 - smoothstep(0.56,1.13,abs(q.x)));
		c *= 1.0 + detail * (vec3(0.092,0.032,0.016) * pad - vec3(0.09,0.17,0.21) * ridge + glint * 0.043);
		c += vec3(0.043,0.031,0.024) * cuticle * detail;
		rough -= glint * detail * 0.075;
		relief = 0.00016 * cuticle - 0.00015 * ridge + 0.00012 * pad;
	}
	return detail * (relief + nail * (0.00021 + 0.00029 * max(0.0,1.0 - sq.x)) - 0.00019 * edge);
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
	// No pé descalço já há grãos antes de o contato sujar a canela.
	// Os pequenos aglomerados na base dos dedos se leem em plano médio.
	float deposit = mix(sand_amount, sqrt(sand_amount), foot);
	vec2 uv = suv * 124.0 + derme.x * vec2(9.7, 4.8);
	float islands = 0.62 * noise2(uv * 0.76) + 0.38 * noise2(uv * 2.31);
	float fill = clamp(zone * deposit * (0.66 + 0.53 * islands + 0.29 * water), 0.0, 1.0);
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
	float solid = mix((0.22 + 0.18 * foot) * fill, grain, fine);
	float grit = 0.0;
	if (foot > 0.01) {
		float clod = noise2(uv * 4.3 + 5.68);
		grit = smoothstep(0.73, 1.01, clod + islands * 0.29) * foot * fill;
	}
	float coat = clamp(0.62 * cluster + 0.91 * solid + 0.58 * grit, 0.0, 0.96);
	vec3 sand = mix(vec3(0.604,0.448,0.248),vec3(0.275,0.171,0.078),water);
	sand *= 0.79 + 0.39 * islands + 0.45 * fine * (hash2(seed+4.0) - 0.5);
	c = mix(c, sand, coat);
	rough = mix(rough, 0.88 - 0.28 * water, coat);
	glow *= 1.0 - 0.84 * coat;
	return 0.00024 * grain * fine + 0.00024 * cluster + 0.00049 * grit;
}

// Folículos em duas fileiras desencontradas. A distância é medida em
// metros na pose de origem para que o pelo acompanhe o membro dobrado.
float filament(vec2 q, float aa, float tilt, float curl) {
	vec2 id = floor(q);
	float n = hash2(id);
	float len = 0.25 + 0.44 * n;
	vec2 z = fract(q) - vec2(0.22 + 0.56 * hash2(id + 1.7), 0.04 + 0.24 * hash2(id + 8.1));
	float t = clamp(z.y / len, 0.0, 1.0);
	float bend = (tilt + 0.28 * (n - 0.5)) * t + curl * t * (1.0 - t);
	float width = (0.041 - 0.031 * t) * (0.64 + 0.51 * body_hair);
	float d = length(vec2(z.x - bend, (z.y - t * len) * 1.8));
	float shaft = 1.0 - smoothstep(width - aa, width + aa, d);
	float root = 1.0 - smoothstep(0.008,0.079 + aa,length(z));
	return (shaft * min(1.0, 1.88 * width / aa) + 0.18 * root) * smoothstep(n - 0.05,n + 0.17,body_hair);
}

void limb_hair(inout vec3 c, inout float rough, float px, float water) {
	bool arm = c0.z > 0.73;
	float u = arm ? c1.x : c1.y;
	if (u < 0.20 || u > 0.995 || (!arm && c1.z > 0.11)) {
		return;
	}
	float angle = arm ? ink_angle(arm_axis_x,eixo_braco,u) : ink_angle(leg_axis_x,eixo_perna,u);
	float side = 1.0 - smoothstep(1.28,3.02,abs(angle));
	float zone = smoothstep(0.20,0.56,u) * (1.0 - smoothstep(0.89,0.995,u));
	float detail = 1.0 - smoothstep(0.00064,0.0019,px);
	vec2 p = vec2(angle * (arm ? 0.044 : 0.058), u * (arm ? arm_m : limbs_m));
	float wav = noise2(p * 37.0 + derme.x * 19.0) - 0.5;
	vec2 q = (p + vec2(0.0036 * wav,0.0045 * wav)) * vec2(279.0,124.0) + derme.x * 125.0;
	float tilt = clamp(0.164 * sin(angle + 0.73) + 0.21 * wav,-0.22,0.22);
	float aa = max(0.013,px * 161.0);
	float curl = (0.46 - 0.29 * water) * wav;
	float fibre = filament(q,aa,tilt,curl) + filament(q + vec2(5.47,7.56),aa,tilt,-curl);
	float mask = min(0.85,detail * fibre * zone * side * (0.72 + 0.37 * body_hair));
	vec3 dye = mix(min(beard_col,c * 0.89),c * 0.36,0.29);
	c = mix(c, dye, mask);
	rough = mix(rough, 0.66 - 0.28 * water, mask);
}
