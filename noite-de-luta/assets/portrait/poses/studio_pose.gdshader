shader_type canvas_item;
render_mode blend_premul_alpha;
// O corpo usa o plano tangente à base da mandíbula como origem. Distâncias
// em px da prancha de 1.254. A cabeça permanece no quadrado original.
uniform vec2 framing;
uniform sampler2D bodies : filter_linear_mipmap, repeat_disable;
uniform sampler2D markings : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform bool has_ink;
uniform vec4 crop;          // largura, altura, topo, escala da cabeça
uniform vec4 collar;        // queixo, meia largura em UV, centro e meia largura na prancha
uniform vec4 stance;        // lado, rotação da cabeça, caimento dos ombros e balanço
uniform vec4 build;         // diâmetros do tórax, cintura e altura do tronco, contraste
uniform vec4 anatomy;       // costelas, abdômen, inclinação e volume superior
uniform vec4 contour;       // massa magra dos braços, tecido, clavículas e pelve
uniform vec4 guard_pose;    // abertura, elevação, lado da guarda e balanço
uniform vec4 shape;         // tórax, braços, punhos, altura da cintura
uniform vec4 arms;           // alcance relativo, proporção, pico do bíceps, cotovelo
uniform vec4 trunk;          // quadril, altura do trapézio, peitoral e dorsais
uniform vec4 dermis;         // definição, tecido adiposo, maturidade, semente
uniform vec4 surface;        // relevo, pelo do tórax, sardas e assimetria
uniform vec4 studio;        // luz principal, preenchimento, refletor, pigmentação da roupa
uniform vec2 quadrant;      // pose e sexo
uniform vec3 pigment;
uniform vec3 reference;
uniform vec3 garment;
uniform float top_style;
uniform bool rashguard = false;
uniform float divider_shift = 0.0;
uniform vec3 piping;
uniform vec4 shorts_cut;
uniform vec3 thread;
uniform sampler2D print_map : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform int plate;
uniform bool drawn;
uniform bool locks;
// Uma só textura para ambas as tranças. A ficha liga aqui a prancha de
// plait_root.w (0 a 6), sem manter as demais na memória da pose.
uniform sampler2D plait_map : filter_linear, repeat_disable;
uniform vec4 braids;
uniform vec4 plait_root;
uniform vec4 plait_trim;
uniform vec3 plait_color;
varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Trabalha em luminância para preservar a cor nos meios-tons e o reflexo
// branco nas clavículas. Escurecer só por multiplicação apagaria o relevo.
vec3 transfer(vec3 c) {
	float y = luma(c);
	float pivot = luma(reference);
	float goal = luma(pigment);
	float ratio = goal * (1.0 - pivot) / max(0.001, pivot * (1.0 - goal));
	float exposure = y * ratio / max(0.001, 1.0 + y * (ratio - 1.0));
	float weight = exposure * (1.0 - exposure) / max(0.01, goal * (1.0 - goal));
	float sat = clamp(0.84 + 0.52 * (goal - pivot), 0.58, 1.0);
	vec3 out_color = vec3(exposure) + (c - y) * sat;
	out_color += weight * (pigment - goal - (reference - pivot) * sat);
	// Um refletor frio nos recortes claros não deve deixar as
	// sombras violetas ao retirar o bronzeado da fonte.
	out_color += vec3(0.011, 0.006, -0.006) * weight;
	// Evitar sombras ciano em peles muito claras. Reconstruir só a
	// crominância perdida na sombra, mantendo a textura do cotovelo.
	float cool = clamp(0.049 - (out_color.r - out_color.g), 0.0, 0.154);
	float correction = cool * smoothstep(0.54, 0.746, goal) * (1.0 - smoothstep(0.59, 0.91, y));
	out_color += vec3(0.754, -0.303, -0.42) * correction;
	out_color.b -= max(0.0, out_color.b - out_color.g + 0.026) * 0.79;
	return clamp(out_color, 0.0, 1.0);
}

float oval(vec2 d, vec2 radius) {
	vec2 q = d / radius;
	return exp(-dot(q, q));
}

// Pequenas variações de pigmentação seguem o atleta, mesmo quando
// muda a fonte de luz. O ruído é contínuo nas bordas dos quadrantes.
float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 develop(vec3 c, vec2 p, vec2 atlas_uv, float detail_scale, float scale_body) {
	float tone = luma(c);
	float y = p.y;
	float x = p.x;
	float ax = abs(x);
	// A pele e a placa compartilham tons quentes. Reservar a região do
	// couro e do ouro antes da curva de cor, incluindo a ponta do cinto.
	float belt_top = smoothstep(55.0, 76.0, x) * (1.0 - smoothstep(208.0, 237.0, x));
	float belt = belt_top * (1.0 - smoothstep(225.0, 285.0, y));
	belt = max(belt, smoothstep(36.0, 52.0, x) * (1.0 - smoothstep(110.0, 141.0, x)) * smoothstep(293.0, 338.0, y));
	belt *= quadrant.x;
	// A placa usa metal amarelo. Os dedos aparecem sobre o couro.
	float yellow = smoothstep(-0.018, 0.045, 1.24 * (c.g - c.b) - (c.r - c.g));
	float gold = belt * max(yellow, smoothstep(0.73, 0.89, tone));
	float skin = smoothstep(0.014, 0.088, c.r - c.g) * smoothstep(-0.012, 0.034, c.g - c.b);
	skin *= (1.0 - gold) * smoothstep(0.045, 0.148, tone);
	float accent = smoothstep(0.022, 0.081, c.g - max(c.r, c.b));
	if (plate == 1) {
		accent = smoothstep(0.054, 0.142, c.r - 2.0 * c.g + c.b) * smoothstep(0.061, 0.15, c.r - c.g);
		// Isolar a fita vermelha nos punhos. Um reflexo forte no
		// ombro ou um dedo rosado não devem virar parte do uniforme.
		vec2 front = vec2(x + 198.0 + 19.0 * quadrant.y, y - 181.0 + 31.0 * quadrant.y);
		vec2 back = vec2(x - 159.0, y - 299.0 + 5.0 * quadrant.y);
		float wraps = quadrant.x * max(oval(front, vec2(49.0, 48.0)), oval(back, vec2(34.0, 48.0)));
		float straps = quadrant.y * (1.0 - smoothstep(119.0, 137.0, ax)) * (1.0 - smoothstep(291.0, 312.0, y));
		float trunks = smoothstep(400.0, 433.0, y) * (1.0 - smoothstep(520.0, 545.0, y) * smoothstep(153.0, 186.0, ax));
		accent *= max(max(trunks, straps), smoothstep(0.062, 0.154, wraps));
		accent *= (1.0 - smoothstep(0.022, 0.064, c.g - c.b)) * (1.0 - smoothstep(0.39, 0.66, c.g));
	} else if (plate >= 2) {
		accent = smoothstep(0.046, 0.148, c.b - c.g);
	}
	float top = 1.0 - smoothstep(104.0, 135.0, ax);
	top *= smoothstep(37.0, 68.0, y) * (1.0 - smoothstep(274.0, 316.0, y)) * quadrant.y;
	// Camisa de compressão de manga curta. A cor original do tecido fica
	// até a costura, sem o painel do top ou tinta de pele sobre a camisa.
	if (rashguard) {
		top = 0.0;
	}
	float shorts = smoothstep(387.0, 419.0, y) * (1.0 - smoothstep(165.0, 205.0, ax));
	float fabric = max(top, shorts) * (1.0 - belt) * (1.0 - skin);
	fabric *= 1.0 - smoothstep(0.17, 0.36, tone);
	if (quadrant.x > 0.5) {
		fabric *= 1.0 - smoothstep(0.14, 0.43, oval(vec2(x - 94.0, y - 280.0), vec2(59.0, 47.0)));
	} else if (plate == 0) {
		// Os punhos se inclinam sobre o top. Distinguir a luva escura
		// e os dedos do uniforme até a costura da bandagem.
		vec2 fist = vec2(ax - 103.0 - 0.21 * (y - 139.0), y - 139.0) / vec2(48.0, 56.0);
		fabric *= smoothstep(0.87, 1.18, dot(fist, fist));
	} else if (plate == 2) {
		vec2 hand = vec2(ax - 96.0, y - 188.0);
		fabric *= 1.0 - smoothstep(0.14, 0.43, oval(hand, vec2(35.0, 43.0)));
	}
	// Tecido opaco, costuras e bandagens herdam a paleta do uniforme.
	// A cor vem do kit do atleta. O tecido fotografado só fornece
	// pregas e brilho. Lateral, barra e cós acompanham a modelagem.
	float base_y = plate == 0 ? mix(430.,426.,quadrant.y) : mix(433.,418.,quadrant.y);
	if (plate == 2) base_y = mix(444.,424.,quadrant.y);
	if (plate == 3) base_y = 435.;
	float waistline = base_y + 1.5*quadrant.x;
	waistline += 2.0 - 9.0 * pow(min(ax/146.0,1.0),2.0);
	float waist = y - waistline;
	float side_panel = ax / (125.0 + 0.186 * max(waist,0.0));
	float dye = clamp(0.266 + tone * 4.62,0.39,1.125);
	vec3 knit = garment;
	if (top > 0.0 && fabric > 0.0) {
		// O mesmo recorte de tecido da foto da ficha. No ombro do
		// cinturão, o tronco acompanha o giro do quadril.
		float offset = quadrant.x * (y - 102.0) * 0.10;
		float panel = smoothstep(0.0, 3.0, abs(x - offset) - 49.0 - 0.125 * (y - 108.0));
		float dark = mix(0.13, 0.79, smoothstep(0.22, 0.70, top_style));
		knit = mix(garment, vec3(0.078, 0.082, 0.098), mix(dark, 1.0 - dark, panel));
	}
	if (shorts > 0.0 && fabric > 0.0) {
		vec2 q = vec2(side_panel, (waist-21.0)/(103.0 + 107.0*shorts_cut.x));
		float ink = textureLod(print_map,q,max(0.0, log2(scale_body))).r;
		float band = smoothstep(-3.,2.,waist)*(1.-smoothstep(15.,20.,waist));
		float stripe = smoothstep(.87,.93,side_panel)*(1.-smoothstep(.96,1.02,side_panel));
		knit = mix(knit,thread,ink*shorts_cut.w*0.93);
		knit = mix(knit,piping,max(shorts_cut.y*band,shorts_cut.z*stripe));
	}
	c = mix(c, knit * dye + vec3(0.036)*smoothstep(0.1,0.24,tone), fabric*0.941);
	c = mix(c, piping * tone * 2.5 + max(0.0, tone - 0.40), accent * 0.95);
	vec3 tone_skin = transfer(c);
	float body = smoothstep(39.0, 77.0, y);
	float front = 1.0 - smoothstep(95.0, 169.0, ax);
	float softness = clamp((0.52 - dermis.x) * 1.04 + 0.46 * dermis.y, -0.34, 0.78);
	softness += quadrant.y * (0.178 - 0.139 * contour.x + 0.076 * contour.y);
	// Uma camada difusa de baixa frequência modera vincos profundos
	// preservando costuras, correias e os limites da silhueta.
	if (abs(softness) > 0.032 && skin > 0.64 && tone > 0.18 && body > 0.0) {
		vec4 diffuse = textureLod(bodies, atlas_uv, 3.25);
		float same = smoothstep(0.961, 0.998, diffuse.a) * smoothstep(0.028, 0.091, diffuse.r - diffuse.g);
		float delta = clamp(luma(transfer(diffuse.rgb) - tone_skin), -0.141, 0.141);
		float relief = softness - 0.127 * surface.x * (1.0 - front);
		tone_skin += vec3(same * delta * relief * body * 0.457);
	}
	// As sombras do abdômen perdem contraste mais depressa que os
	// deltoides. O brilho no topo do ombro diminui com a idade.
	float belly = front * smoothstep(193.0, 326.0, y) * (1.0 - smoothstep(377.0, 447.0, y));
	float padding = clamp(dermis.y + 0.27 * anatomy.y, -0.2, 1.0);
	float diffuse = smoothstep(0.13, 0.91, padding) * belly;
	diffuse = max(diffuse, quadrant.y * (0.29 - 0.163 * contour.x + 0.18 * contour.y) * belly);
	tone_skin = mix(tone_skin, pigment * 0.92, diffuse * 0.57);
	// As fibras laterais recebem luz em função da inclinação do tronco.
	// O volume do abdômen e o relevo respondem à composição corporal.
	float oblique = oval(vec2(ax - 87.0, y - 327.0), vec2(37.0, 78.0));
	tone_skin *= 1.0 + 0.067 * oblique * (padding - 0.6 * dermis.x);
	tone_skin *= 1.0 + 0.049 * anatomy.z * sign(x) * oblique;
	tone_skin *= 1.0 - 0.082 * dermis.z * smoothstep(0.62, 0.88, tone);
	if (!drawn && detail_scale > 0.048 && skin > 0.72) {
		float pattern = grain(floor(1.34 * p + dermis.w * 107.0));
		float pore = (pattern - 0.5) * 0.019;
		float spots = smoothstep(0.967, 1.0, pattern) * (0.037 * surface.z + 0.026 * dermis.z);
		float hair = front * body * surface.y * smoothstep(0.83, 0.96, pattern);
		tone_skin *= 1.0 + (pore - spots - 0.091 * hair) * detail_scale;
	}
	float depth = 1.0 - 0.41 * oval(p, vec2(59.0, 38.0));
	depth += 0.048 * oval(vec2(ax - 145.0, y - 50.0), vec2(84.0, 43.0));
	// A luva fecha a mão sobre a borda do couro. A sombra deve seguir
	// o punho, inclusive no enquadramento invertido para canhotos.
	depth -= quadrant.x * 0.16 * oval(vec2(x - 38.0, y - 302.0), vec2(42.0, 43.0));
	if (plate == 3) {
		depth -= (1.0 - quadrant.x) * 0.092 * oval(vec2(ax - 49.0, y - 377.0), vec2(62.0, 34.0));
	}
	tone_skin *= depth * (1.0 + build.w * (tone - 0.51));
	if (drawn) {
		// Os planos largos de sombra evitam reflexos de fotografia na
		// pele desenhada. A mandíbula mantém a sombra de contato.
		float value = luma(tone_skin) / max(luma(pigment), 0.08);
		float planes = 0.46 + 0.21 * smoothstep(0.48, 0.69, value)
			+ 0.18 * smoothstep(0.72, 0.84, value) + 0.14 * smoothstep(0.93, 1.05, value)
			+ 0.096 * smoothstep(1.16, 1.30, value);
		tone_skin = mix(pigment * planes, tone_skin, 0.21);
		tone_skin = mix(tone_skin, vec3(luma(tone_skin)), 0.086);
	}
	if (has_ink && (!rashguard || (ax > 142.0 && y > 170.0)) && y > 0.0 && y < 510.0 && ax < 255.0) {
		vec2 coord = vec2(x * stance.x + 256.0, y) / 512.0;
		// Filtrar pelo tamanho projetado do corpo, inclusive em miniaturas.
		vec3 ink = vec3(1.0) - textureLod(markings, coord, max(0.0, log2(scale_body) - 0.33)).rgb;
		ink *= (1.0 - max(belt, top)) * (1.0 - shorts) * smoothstep(0.22, 0.72, skin);
		tone_skin *= max(vec3(0.085,0.105,0.131),vec3(1.0) - 1.22 * ink);
	}
	c = mix(c, tone_skin, skin * (1.0 - accent));
	c += gold * vec3(0.076, 0.037, 0.006) * smoothstep(0.3, 0.85, tone);
	return c;
}

// Os acessórios rígidos se deslocam com as articulações. Uma
// correção de diâmetro do braço não deve alongar os dedos nem a placa.
float shield(vec2 p, vec2 radius) {
	vec2 q = abs(p) / radius;
	q *= q;
	return 1.0 - smoothstep(0.34, 2.5, dot(q, q));
}

vec2 protect(vec2 world, vec2 fitted) {
	vec2 anchor;
	vec2 shift;
	vec2 grip;
	float fem = quadrant.y;
	float a = arms.x;
	float lift = trunk.y;
	if (quadrant.x > 0.5) {
		// A fivela e a mão fechada formam uma peça de couro contínua.
		vec2 carry = vec2(113.0 * (build.x - 1.0), lift + 131.0 * (build.z - 1.0));
		vec2 original = world - carry;
		// A correia continua abaixo da luva. A transição para a pele
		// circunda o couro, sem dobrar os brasões menores na cintura.
		float plate_top = shield(original - vec2(126.0, 144.0), vec2(119.0, 156.0));
		float hold = shield(original - vec2(112.0, 285.0), vec2(114.0, 105.0));
		float center = 114.0 - 45.0 * smoothstep(231.0, 551.0, original.y);
		float strap = 1.0 - smoothstep(48.0, 124.0, abs(original.x - center));
		strap *= smoothstep(160.0, 260.0, original.y);
		// Só a placa de metal é rígida. A correia de couro acompanha
		// o quadril no cós. Preservar o eixo cervical atrás da placa.
		float avoid_neck = max(smoothstep(64.0, 101.0, original.x), smoothstep(39.0, 118.0, original.y));
		float armor = max(max(plate_top, hold), strap) * avoid_neck;
		armor *= smoothstep(-31.0, 49.0, original.x);
		original.y = mix(original.y, fitted.y, smoothstep(351.0, 444.0, original.y));
		fitted = mix(fitted, original, armor);
		anchor = vec2(-193.0, 122.0 - 25.0 * fem);
		if (plate == 1) {
			anchor = vec2(-178.0 - 17.0 * fem, 135.0 - 42.0 * fem);
		} else if (plate == 3) {
			anchor = vec2(-180.0, 79.0);
		}
		shift = vec2(-91.0 * (build.x - 1.0) - 5.0 * a, 62.0 * (build.z - 1.0) + lift - 6.0 * a);
		shift += vec2(7.0 * guard_pose.x, 9.5 * guard_pose.y);
		grip = vec2(84.0, 97.0);
	} else if (plate == 3) {
		// As duas luvas se tocam. Deslocar as duas como um par.
		anchor = vec2(0.0, 337.0);
		shift = vec2(0.0, 306.0 * (build.z - 1.0) + 9.0 * a + lift * 0.48);
		shift += vec2(6.2 * guard_pose.x, 10.8 * guard_pose.y);
		grip = vec2(144.0, 68.0);
	} else {
		float side = sign(world.x);
		if (plate == 0) {
			anchor = vec2(side * 100.0, 118.0);
			shift = vec2(anchor.x * (build.x - 1.0), lift + 85.0 * (build.z - 1.0) - 8.0 * a);
			shift += vec2(side * 6.0 * guard_pose.x, 6.7 * guard_pose.y + side * 8.7 * guard_pose.z);
			grip = vec2(63.0, 81.0);
		} else if (plate == 1) {
			anchor = vec2(side * (250.0 - 28.0 * fem), 535.0 - 18.0 * fem);
			shift = vec2(anchor.x * (build.x - 1.0) + side * 5.0 * arms.w, 409.0 * (build.z - 1.0) + 28.0 * a + lift);
			shift += vec2(side * (10.0 * guard_pose.x + 3.0 * guard_pose.w), side * 6.8 * guard_pose.z);
			grip = vec2(73.0, 101.0);
		} else {
			anchor = vec2(side * 76.0, 216.0);
			shift = vec2(0.5 * anchor.x * (build.x - 1.0), lift + 193.0 * (build.z - 1.0) + 6.0 * a);
			shift.y += 7.5 * guard_pose.y;
			grip = vec2(69.0, 62.0);
		}
	}
	vec2 original = world - shift;
	return mix(fitted, original, shield(original - anchor, grip));
}

vec4 body_at(vec2 p) {
	// A base das poses femininas deixa espaço demais sob o queixo.
	// Subir a clavícula junto com o tronco e com a placa de couro.
	p.y += quadrant.y * (6.4 + 2.6 * contour.x);
	p.x *= stance.x;
	float turn = stance.z;
	// Rotação rígida em torno da base da mandíbula. O quadril compensa
	// o restante da inclinação sem mudar a largura do ombro oposto.
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	p.x += (stance.w + turn * 329.0) * smoothstep(65.0, 546.0, p.y);
	p.x += 8.6 * guard_pose.w * oval(vec2(0.0, p.y - 290.0), vec2(1.0, 139.0));
	vec2 world = p;
	float ax = abs(p.x);
	float wing = smoothstep(112.0, 191.0, ax);
	p.y /= build.z;
	// A dobra do antebraço cruzado é horizontal. Reduzir o seu raio
	// em torno do eixo do cotovelo, com queda suave até o cós. O couro
	// é reposicionado pelo protect depois das mudanças anatômicas.
	if (quadrant.y > 0.5 && quadrant.x < 0.5 && plate == 2) {
		float axis = 253.0 + p.x * 0.071;
		float folded = (p.y - axis) / 107.0;
		float fold = exp(-folded * folded * 0.79);
		p.y += (p.y - axis) * fold * (0.286 - 0.16 * contour.x - 0.064 * contour.y);
	}
	float lift = trunk.y * smoothstep(38.0, 128.0, ax);
	p.y -= lift * (1.0 - smoothstep(108.0, 375.0, p.y));
	p.y += (1.0 - wing) * shape.w * oval(vec2(0.0, p.y - 417.0), vec2(1.0, 136.0));
	p.y += trunk.z * 11.6 * oval(vec2(ax - 73.0, p.y - 181.0), vec2(67.0, 68.0));
	// A inclinação da pelve termina antes dos punhos. Altura do tórax
	// e implantação das fibras abdominais variam sem mover o colar.
	float hip = smoothstep(208.0, 423.0, p.y) * (1.0 - wing);
	p.y += 0.046 * anatomy.z * p.x * hip;
	float sternum = oval(vec2(ax, p.y - 213.0), vec2(103.0, 88.0));
	p.y -= (11.5 * anatomy.x + 4.1 * anatomy.w) * sternum;
	float abdomen = oval(vec2(ax, p.y - 331.0), vec2(124.0, 76.0));
	p.y += abdomen * (5.7 * anatomy.y + 6.0 * guard_pose.z * smoothstep(-19.0, 19.0, p.x));
	float waist = mix(build.y, trunk.x, smoothstep(384.0, 551.0, p.y));
	float width = mix(build.x, waist, smoothstep(161.0, 370.0, p.y));
	width += shape.x * oval(vec2(0.0, p.y - 191.0), vec2(1.0, 131.0));
	// Raio do braço em torno de seu próprio eixo. A envergadura
	// desloca o cotovelo e o punho sem inflar a caixa torácica.
	float arm_center = (plate == 2 ? 193.0 : 164.0) * build.x;
	if (plate == 1) {
		arm_center = mix(166.0, 245.0 - quadrant.y * 20.0, smoothstep(102.0, 411.0, p.y)) * build.x;
	}
	float elbow = 281.0 - 18.0 * arms.y + 15.0 * arms.x;
	float extended = plate == 1 && quadrant.x < 0.5 ? 1.0 : 0.0;
	float length_adjust = (arms.x * 19.0 - arms.y * 6.0) * smoothstep(71.0, elbow, p.y);
	length_adjust += 10.0 * arms.x * smoothstep(elbow, 466.0, p.y) * extended;
	p.y -= wing * length_adjust * mix(0.58, 1.0, extended);
	float peak = 201.0 - 25.0 * arms.z;
	float biceps = oval(vec2(0.0, p.y - peak), vec2(1.0, 64.0));
	float forearm = oval(vec2(0.0, p.y - elbow - 49.0), vec2(1.0, 100.0));
	float delt = oval(vec2(0.0, p.y - 109.0), vec2(1.0, 58.0));
	float girth = shape.y * biceps + shape.z * forearm + arms.w * 0.118 * delt;
	girth += anatomy.w * (0.063 * biceps + 0.072 * delt);
	width += 0.057 * anatomy.y * abdomen + 0.053 * anatomy.x * sternum;
	float extend = wing * smoothstep(32.0, 106.0, p.y);
	if (quadrant.y > 0.5) {
		// A projeção do braço deixa de coincidir com o quadril abaixo
		// do cotovelo. A pelve segue sua própria largura até o calção.
		float low = smoothstep(310.0, 485.0, p.y);
		float hip_edge = (158.0 + 8.0 * contour.w) * trunk.x;
		extend *= 1.0 - low * (1.0 - smoothstep(hip_edge - 19.0, hip_edge + 55.0, ax));
		float cap = oval(vec2(ax - 197.0 * build.x, p.y - 118.0), vec2(57.0, 83.0));
		width += cap * (0.013 * contour.z - 0.014);
	}
	// Braços próximos do corpo na guarda e na pose com cinturão
	// admitem menos abertura que os antebraços relaxados.
	float travel = mix(0.64, 1.0, extended);
	extend *= 1.0 - 0.19 * quadrant.x;
	width = mix(width, build.x, extend);
	width += trunk.w * 0.048 * oval(vec2(ax - 126.0, p.y - 232.0), vec2(40.0, 69.0));
	float radius = ax - arm_center;
	float flex = 0.784 * radius * inversesqrt(1.0 + radius * radius * 0.00031) * girth;
	if (quadrant.y > 0.5) {
		// Preservar a articulação, suavizar o volume do bíceps e a
		// borda do deltoide sem diminuir mão, cotovelo ou placa.
		flex += (0.085 * contour.x - 0.134) * radius * inversesqrt(1.0 + radius * radius * 0.00059)
			* (0.76 * delt + biceps + 0.56 * forearm);
	}
	flex += (arms.w * 6.6 + arms.x * 3.1 + surface.w * sign(p.x) * 4.0) * forearm;
	flex += (guard_pose.x * 7.8 + guard_pose.w * sign(p.x) * 4.8) * forearm;
	if (plate == 0 && quadrant.x < 0.5) {
		// De frente, o antebraço recobre o bíceps na guarda alta.
		flex *= 1.0 - 0.38 * quadrant.y;
	}
	p.x -= sign(p.x) * extend * travel * flex;
	// A largura do pescoço converge à do retrato apenas nos primeiros
	// centímetros. O cabelo, a mandíbula e a placa de ouro não deformam.
	float join = (1.0 - smoothstep(0.0, 53.0, p.y)) * (1.0 - smoothstep(59.0, 103.0, abs(p.x)));
	// Entrar sob o maxilar com a gola contínua. Ampliar a borda
	// na horizontal evita criar um degrau na pele junto ao queixo.
	float neck_ratio = clamp(collar.y * crop.w / collar.w, 0.64, 1.18);
	neck_ratio *= mix(0.81, 1.0, smoothstep(-9.0, 16.0, p.y));
	width = mix(width, neck_ratio, join);
	vec2 local = protect(world, vec2(p.x / width, p.y));
	vec2 pixel = local + vec2(collar.z, 0.0);
	float scale_body = max(1.0, fwidth(p.y));
	float detail_scale = 1.0 - smoothstep(0.63, 1.91, fwidth(p.y));
	// Limite arredondado sobre o couro do punho erguido, sem
	// interpolação dos pixels da fileira de cima da prancha.
	float edge = 3.0;
	if (plate == 3 && quadrant.x > 0.5 && pixel.x < 205.0) {
		float u = (pixel.x - 132.0) / 36.0;
		edge += min(u * u, 2.0) * 4.1;
	}
	vec2 sample_uv = (pixel / 627.0 + quadrant) * 0.5;
	vec4 body = texture(bodies, sample_uv);
	if (drawn) {
		// O modo 2D usa as massas de sombra do desenho. Suprimir
		// textura de pele e reflexos fotográficos antes de aplicar a tinta.
		vec4 softened = textureLod(bodies, sample_uv, max(1.8, log2(scale_body)));
		body.rgb = mix(body.rgb, softened.rgb, 0.82 * smoothstep(0.86, 0.98, softened.a));
	}
	// O cotovelo da segunda base de braços cruzados passa alguns pixels
	// para a metade esquerda da prancha. Deslocar só o limite entre as poses.
	float left_edge = 1.5 + quadrant.x * divider_shift;
	float right_edge = 625.0 + (1.0 - quadrant.x) * divider_shift;
	if (body.a <= 0.03 || pixel.x < left_edge || pixel.x > right_edge || pixel.y < edge || pixel.y > 619.0) {
		body = vec4(0.0);
	} else {
		body.rgb = develop(body.rgb, local, sample_uv, detail_scale, scale_body);
		body.a = smoothstep(0.05, 0.92, body.a) * smoothstep(edge, edge + 2.25, pixel.y);
		body.rgb *= body.a;
	}
	return body;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * crop.x, UV.y * crop.y - crop.z);
	float s = sin(stance.y);
	float c = cos(stance.y);
	vec2 uv = mat2(vec2(c, s), vec2(-s, c)) * p / crop.w + vec2(0.5, collar.x - 0.043);
	vec4 head = vec4(0.0);
	// As máscaras da mandíbula usam medidas da cabeça. A textura
	// do retrato também inclui o tórax, exceto na ilustração 2D.
	vec2 photo = drawn ? uv : (uv - vec2(0.5, 0.0)) * framing.x + vec2(0.5, framing.y);
	vec2 footprint = fwidth(photo);
	if (uv.y > 0.0 && uv.y < 1.0 && abs(uv.x - 0.5) < 0.5) {
		vec2 pixel = TEXTURE_PIXEL_SIZE;
		vec2 radius = 0.25 * sqrt(max(vec2(0.0), footprint * footprint - pixel * pixel));
		vec2 normal = vec2(-radius.x, radius.y);
		vec4 center = 0.25 * (texture(TEXTURE, photo - radius) + texture(TEXTURE, photo + radius)
			+ texture(TEXTURE, photo - normal) + texture(TEXTURE, photo + normal));
		vec2 dx = vec2(max(footprint.x, pixel.x), 0.0);
		vec2 dy = vec2(0.0, max(footprint.y, pixel.y));
		vec4 mean = 0.25 * (texture(TEXTURE, photo - dx) + texture(TEXTURE, photo + dx)
			+ texture(TEXTURE, photo - dy) + texture(TEXTURE, photo + dy));
		float detail = luma(center.rgb - mean.rgb);
		center.rgb += 0.36 * clamp(detail, -0.085, 0.085) * smoothstep(0.77, 0.99, min(center.a, mean.a));
		head = clamp(center, vec4(0.0), vec4(center.a));
		float x = abs(uv.x - 0.5);
		// A miniatura também inclui o começo dos trapézios. Cortá-los
		// antes da clavícula com o mesmo eixo do pescoço da foto.
		float slope = drawn ? 0.142 : mix(0.151, 0.117, quadrant.y);
		float limit = collar.y * 0.952 + slope * smoothstep(drawn ? 0.046 : 0.068, 0.197, collar.x - uv.y);
		float side_alpha = smoothstep(limit - 0.008, limit, abs(p.x) / crop.w) * smoothstep(collar.x - 0.182, collar.x - 0.118, uv.y);
		float sides = smoothstep(collar.y * 0.66, collar.y, x);
		float depth = uv.y - collar.x;
		float mask = (1.0 - side_alpha) * (1.0 - smoothstep(0.016 - sides * 0.052, 0.110 - sides * 0.117, depth));
		if (locks) {
			// Chanel, tranças e cachos desenhados podem ultrapassar a
			// mandíbula. Manter as mechas até junto do trapézio.
			float ends = -0.058 + 0.034 * smoothstep(0.131, 0.241, x) + 0.008 * sin(uv.x * 127.0);
			float hair = smoothstep(0.090, 0.152, x) * (1.0 - smoothstep(ends - 0.026, ends, depth));
			mask = max(mask, hair);
			// A extremidade curta do desenho é substituída pela trança
			// contínua na mesma posição. Evitar dois comprimentos visíveis.
			if (braids.w > 0.0) {
				mask *= 1.0 - smoothstep(0.226, 0.258, x) * smoothstep(0.417, 0.57, uv.y);
			}
		}
		head *= mask;
	}
	vec4 body = body_at(p);
	vec4 result = head + body * (1.0 - head.a);
	// Os feixes saem de trás da orelha e passam sobre a clavícula.
	// A extremidade se afina. Do lado do cinturão ela fica sob o couro.
	if (braids.w > 0.0 && uv.y > 0.527) {
		float x = uv.x - 0.5;
		float side = sign(x);
		float extent = 0.355 + 0.296 * plait_trim.w;
		float u = clamp((uv.y - 0.481) / extent, 0.0, 1.0);
		float sw = mix(drawn ? 0.224 : 0.239, 0.296, smoothstep(0.13, 1.0, u));
		float radius = braids.w / 418.0 * (1.0 - 0.68 * smoothstep(0.68, 1.0, u));
		float d = (abs(x) - sw) / radius;
		if (abs(d) < 1.13 && u < 1.0) {
			float center = mix(x < 0.0 ? braids.x : braids.y, braids.z, u);
			vec2 sample_point = vec2(plait_root.x + side * (center + d * braids.w),
				mix(plait_root.y - 72.0, plait_root.z, u));
			vec4 braid = texture(plait_map, sample_point / 1254.0);
			float lock = (1.0 - smoothstep(0.63, 1.09, abs(d))) * braid.a;
			lock *= smoothstep(0.527, 0.58, uv.y) * (1.0 - smoothstep(0.931, 1.0, u));
			if (quadrant.x > 0.5 && side * stance.x > 0.0) {
				lock *= 1.0 - smoothstep(0.766, 0.861, uv.y);
			}
			if (quadrant.x < 0.5 && plate == 0) {
				lock *= 1.0 - smoothstep(0.922, 1.02, uv.y);
			}
			float tone = luma(braid.rgb);
			vec3 dyed = mix(braid.rgb, plait_color * (0.38 + tone) + vec3(0.42 * tone), 0.47);
			float copper = smoothstep(0.08, 0.30, tone) * max(0.0, sin(42.0 * u + 4.2 * d));
			if (drawn) {
				dyed = mix(dyed, plait_color * (0.72 + 1.6 * tone), 0.53);
			}
			dyed += plait_trim.rgb * copper * 0.51;
			result = mix(result, vec4(dyed, 1.0), lock);
		}
	}
	float key = studio.x * p.x / 303.0;
	float rim = studio.z * smoothstep(170.0, 286.0, abs(p.x));
	result.rgb *= studio.y + key + rim - 0.145 * smoothstep(221.0, 607.0, p.y);
	// A luz principal vem do alto à esquerda. O recorte frio segue
	// o relevo dos ombros sem atingir o rosto, as luvas ou a placa.
	if (!drawn && p.y > -18.0 && p.y < 345.0 && result.a > 0.001) {
		float skin = smoothstep(0.01, 0.065, (body.r - body.g) / max(0.01, body.a));
		float wash = (1.0 - head.a) * skin * smoothstep(-18.0, 39.0, p.y) * (1.0 - smoothstep(201.0, 345.0, p.y));
		float key_soft = oval(p - vec2(-82.0, 96.0), vec2(166.0, 165.0));
		float edge = smoothstep(107.0, 216.0, abs(p.x)) * smoothstep(0.31, 0.72, luma(body.rgb));
		result.rgb *= 1.0 + wash * (0.132 * key_soft - 0.078);
		result.rgb += (vec3(result.a) - result.rgb) * vec3(0.109, 0.153, 0.204) * edge * wash;
	}
	float fade = smoothstep(0.877, 1.0, UV.y);
	result *= 1.0 - fade;
	COLOR = result * vec4(modulation.rgb * modulation.a, modulation.a);
}
