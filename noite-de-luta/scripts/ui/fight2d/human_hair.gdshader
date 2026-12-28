shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "human_head.gdshaderinc"
// Fios em camadas sobre o couro cabeludo e a barba. CUSTOM0.w é a altura da camada (0 raiz, 1 ponta).
uniform bool beard = false;
uniform bool mane = false;
uniform bool detail_fibers = false;
uniform vec4 root_tone : source_color = vec4(.5, .34, .24, 1.);
uniform vec4 tint : source_color = vec4(.1, .07, .05, 1.);
uniform vec4 tips : source_color = vec4(.1, .07, .05, 0.);
uniform sampler2D hair_photo : source_color, filter_linear_mipmap, repeat_disable; // cor do cabelo no retrato, vista de frente
uniform float dyed = 0.;
uniform vec3 photo_gain = vec3(1.);
uniform float dm = .44;
uniform vec3 up = vec3(0., 1., 0.);
uniform vec3 fwd = vec3(1., 0., 0.);
uniform vec3 sway = vec3(0.);
uniform float damp_k = 0.;
uniform float comb = 0.; // 0 solto, 1 para trás, -1 para a frente
varying vec3 tp;
varying float layer;
varying float len;
varying vec3 strand;
varying vec3 fiber_position;
varying float gloss;
varying float fly;

void vertex() {
	tp = CUSTOM0.xyz;
	layer = abs(CUSTOM0.w);
	fly = step(.01, -CUSTOM0.w);
	len = beard ? beard_length(tp) : hair_length(tp);
	vec3 side = cross(fwd, up);
	vec3 dir = NORMAL;
	float long_k = smoothstep(.12, .5, len);
	if (beard) {
		// A barba afina sob o maxilar. Pente do bigode para as laterais.
		float mustache = smoothstep(6.64, 6.78, tp.y) * smoothstep(1.10, 1.30, tp.x);
		float sideburn = smoothstep(.23, .62, abs(tp.z));
		float fall = (1. - mustache) * long_k;
		// Comprimentos diferentes e pontas que se aproximam do centro.
		float tuft = .84 + .213 * hn(tp * vec3(7.,3.,17.) + beard_growth.z * 17.);
		float fork = beard_cut.w * (1. - smoothstep(.012,.159,abs(tp.z)));
		len *= 1. - (.39 + .37 * beard_growth.w)*fall*sideburn - .32*fall*fork;
		len *= mix(1.,tuft,fall);
		len = mix(len, min(len,.092), mustache);
		dir = normalize(NORMAL * .71 - up * mix(.48, 1.85, fall) + fwd * .097
			+ side * (.71 * mustache * sign(tp.z) - .83 * tp.z * fall));
		float combed = beard_growth.x * .133 + .18 * fork * sign(tp.z);
		float ripple = sin(19. * tp.z + layer * 5.2 + 7.8 * beard_growth.z);
		dir = normalize(dir + side * (combed + (.053 + .121 * beard_cut.z) * ripple) * fall);
	} else {
		float top = smoothstep(7.7, 8.2, tp.y);
		// Ondas próximas têm alturas correlacionadas, evitando a touca
		// redonda mesmo à distância, quando a textura fina desaparece.
		float tuft = hn(tp * vec3(7.3,6.1,8.4) + scalp_growth.z * 19.);
		len *= 1. + (.33+.57*hair_c.x)*(tuft-.5)*long_k*(1. - hair_b.z);
		vec3 lay = mix(-up * .9, -fwd * comb + side * .25 * sign(tp.z), top);
		// O redemoinho orienta os dois lados do corte. Mantém-se
		// na cabeça mesmo quando o esqueleto se inclina.
		vec2 radial = tp.xz - vec2(.13, whorl.w);
		float twist = sin(whorl.x) * (1. - smoothstep(.09,.89,length(radial)));
		float sweep = scalp_growth.x * .64 + whorl.w * 4. + .24 * sin(tp.x * 3.7 + whorl.x);
		float loose = smoothstep(.06,.22,len) * (1. - tie.w) * (1. - step(.5,hair_c.y));
		lay += (side * (sweep + twist * radial.x) - fwd * twist * radial.y) * top * loose;
		if (ultra_groom && loose > .0) {
			// A franja tem alturas diferentes dos dois lados da risca.
			// A coroa segue a raiz. Cortes retos preservam a linha.
			float lift = loose * top * (1. - hair_b.z) * smoothstep(.16,1.12,tp.x);
			float crest = cos(6.7 * tp.z + .72 * whorl.x) * .19 + .09 * tuft;
			len *= 1. + crest * lift;
			lay += side * (.72 * sweep - .33 * tp.z) * lift;
		}
		// Cacho armado cai ao lado do rosto em vez de parar na orelha.
		lay -= up * 2.2 * rimmed * smoothstep(.28, .6, len) * (1. - top);
		lay += up * 1.1 * top;
		lay += up * .8 * hair_a.w * smoothstep(.5, 1.3, tp.x) * top;
		dir = normalize(NORMAL + lay * mix(.35, .8, long_k) * (1. - hair_b.z) * (1. - .7 * step(.5, hair_c.x)));
		if (hair_c.x > .5) {
			float curl = tuft * 10. + layer * 4.5;
			len *= 1. + .41 * (hn(tp * 12. + scalp_growth.y) - .42) * loose;
			dir = normalize(dir + (side * cos(curl) + fwd * sin(curl)) * .22 * loose);
		}
	}
	vec3 bend = dir * layer + sway * layer * layer * long_k;
	if (fly > .5) {
		// Afina até a ponta. A largura some a distância, quando o
		// fio seria menor que um pixel durante o plano aberto.
		float depth = max(.001, -(MODELVIEW_MATRIX * vec4(VERTEX,1.)).z);
		float projected = .5 * VIEWPORT_SIZE.y * dm * PROJECTION_MATRIX[1][1] / depth;
		float visible = smoothstep(25., 78., projected) * smoothstep(.045,.116,len);
		float phase = COLOR.r * 6.283;
		vec3 fan = cos(phase) * side + sin(phase) * fwd;
		vec3 lateral = sin(phase) * side - cos(phase) * fwd;
		bend += layer * layer * (fan * .13 + lateral * .048 * sin(phase + layer * 7.));
		bend *= .74 + .3 * fract(COLOR.r * 8.71);
		if (ultra_groom) {
			// O mesmo folículo dá origem a um feixe. O arco continua
			// junto à raiz e abre na ponta à medida que perde umidade.
			float open_k = (1. - damp_k * .48) * layer * layer;
			bend += open_k * (.079 * fan + .046 * lateral * cos(phase + layer * 5.7));
		}
		float width = .021 * (1.21 - layer) * visible;
		VERTEX += lateral * (COLOR.g - .5) * width * dm;
	}
	VERTEX += bend * len * dm;
	strand = normalize(dir + sway * layer * .5);
	// A coordenada acompanha a curva do fio até a ponta. As fitas e
	// as cascas coincidem mesmo quando vistas de perfil ou de cima.
	fiber_position = tp + len*layer*vec3(dot(dir,fwd),dot(dir,up),dot(dir,side));
	NORMAL = normalize(mix(NORMAL, dir, .25));
}

void fragment() {
	vec3 pigment_c = tint.rgb;
	if (dyed > .5) {
		// De frente vale o fio do retrato; para trás só a cor larga daquela altura e daquele lado.
		vec3 q = fiber_position;
		vec2 uv = vec2(.5 - q.z / 3.8, (9.75 - q.y) / 4.45);
		pigment_c = textureLod(hair_photo, uv, mix(4.2, .6, smoothstep(.2, 1., q.x))).rgb;
		float grey = dot(pigment_c, vec3(.3, .6, .1));
		pigment_c = mix(vec3(grey), pigment_c, mix(.45, .95, smoothstep(.006, .06, grey))) * photo_gain;
	}
	float cover = beard ? beard_cover(tp, COLOR.b) : hair_cover(tp, COLOR.b);
	if (cover < .06 + fly * .57 || len < .0015 + fly * .06) discard;
	float wave = beard ? .17 + .38 * beard_cut.z : hair_c.x;
	vec3 p = tp;
	float phase = hn(tp * 5.) * 6.28 + (beard ? beard_growth.z * 6.28 : whorl.x);
	p += .032 * wave * vec3(sin(layer * 5. + phase), 0., cos(layer * 5. + phase));
	// Mecha larga e fio fino. De longe só a mecha sobrevive, sem cintilar.
	float px = length(fwidth(tp));
	float close_k = 1. - smoothstep(.012, .045, px);
	// O fio corre no sentido do penteado: para trás no alto, para baixo dos lados.
	float crown = beard ? 0. : smoothstep(7.55, 8.05, tp.y);
	float comb_k = beard ? .5 : smoothstep(.05, .14, len) * (1. - wave);
	vec3 run = mix(vec3(52., 9., 52.), vec3(7., 14., 62.), crown);
	p.z += .10 * comb_k * (hn(tp * 3.) - .5) * layer;
	if (beard) {
		// Os feixes descem do maxilar. A diferença de altura entre
		// camadas não interrompe o desenho de uma mesma mecha.
		float lower = 1. - smoothstep(6.46, 6.79, tp.y);
		p.z += .029 * sin(19. * tp.z + tp.y * 6.) * lower * layer;
		p.z = (p.z + .23 * beard_growth.x * (tp.y - 6.44)) / beard_growth.y;
		p.x += .02 * sin(tp.z*23. + layer*9.) * lower;
		p.y -= layer * len * .27 * lower;
		run = mix(vec3(12., 70., 29.), vec3(51., 8., 59.), lower);
		comb_k = .77;
	}
	if (mane) {
		// Continuidade entre os fios do couro e as mechas da nuca.
		float radial = atan(tp.z,tp.x-.537);
		p = vec3(radial*.73 + .075*sin(5.*tp.y+phase*.19),tp.y,0.);
		run = vec3(57.,3.25,1.);
		comb_k = .94;
	}
	float lock = hn(p * mix(mix(vec3(17.), run * .30, comb_k), vec3(10.), wave));
	float fine = hn(p * mix(mix(vec3(64.), run * 1.25, comb_k), vec3(38.), wave));
	if (tie.w > .0 && !beard) {
		vec2 t = pulled(tp);
		lock = mix(lock, hn(vec3(cos(t.x) * 9., sin(t.x) * 9., t.y * 1.2)), tie.w);
		// Fibras menores acompanham a mecha sem formar faixas lisas.
		float flow = t.x + .018 * sin(t.x * 13. + t.y * 5.) + .008 * layer;
		float silk = hn(vec3(cos(flow) * 112., sin(flow) * 112., t.y * 6.));
		fine = mix(fine, mix(lock, silk, .88), tie.w);
	}
	if (detail_fibers && beard) {
		float combed = hn(vec3(35.*p.x + 1.4*p.y, 2.1*p.y, 68.*p.z + 1.07*sin(p.y*11.+p.z*13.)));
		fine = mix(fine, combed, .65 * close_k);
		lock = mix(lock, combed, .36);
	}
	if (detail_fibers && !beard && tie.w < .5) {
		// Separar mechas e fios. O pente gira na coroa e segue a
		// têmpora nas laterais. A umidade agrupa os fios nas pontas.
		float part = mix(p.y,p.x,crown);
		float bend = .027 * sin(9.4*part+4.9*p.z+whorl.x) + .023*(lock-.5);
		bend += crown * (.069 * scalp_growth.x + whorl.w) * (p.x - .59);
		float streak = hn(vec3(p.x*(1.-crown)*64.,part*3.7,(p.z+bend)*91. / whorl.y));
		float clump = hn(vec3(p.x*(1.-crown)*24.,part*1.9,(p.z+bend)*27.));
		float combed = close_k * smoothstep(.02,.14,len) * (1.-.68*wave);
		fine = mix(fine,streak,.81 * combed);
		lock = mix(lock,clump, (.41+.42*damp_k)*combed);
	}
	// Os dois lados da trança alternam o cruzamento. O couro e as
	// pontas usam a mesma coordenada, sem deriva durante a luta.
	if (!beard && hair_c.y > .5 && close_k > 0.) {
		float lane = cornrow(tp);
		float u = fract(lane)-.5;
		float path = atan(tp.x-.49,tp.y-7.25);
		float phase_k = 57.*path + 2.3*floor(lane) + 6.8*abs(u) + 2.71*smoothstep(-.067,.067,u);
		float fold = .53 + .29*cos(phase_k);
		float plait = close_k * smoothstep(7.42,7.93,tp.y);
		if (ultra_groom) {
			float crossover = sin(phase_k * .5 + u * 8.);
			float thread = hn(vec3(8. * path, u * 31. + 3.1 * crossover, floor(lane)));
			fold = clamp(fold + .32 * (thread - .5), .13, .96);
			fine = mix(fine, thread, .51 * plait);
		}
		lock = mix(lock,fold,plait);
		fine = mix(fine,fold+.11*cos(phase_k*3.14),.63*plait);
	}
	// A raiz de cada fibra se prende à pele. Ao subir da raiz à ponta,
	// separar gradualmente os fios vizinhos em vez de prolongar o mesmo
	// bloco de cor através de todas as camadas. O ruído é contínuo em 3D.
	float width = length(fwidth(fiber_position));
	float fibers = 1. - smoothstep(.003,.018,width);
	float silk = .5;
	if (fibers > .0) {
		vec3 f = fiber_position;
		float brow = smoothstep(.15,.90,f.x) * (1. - smoothstep(.42,.79,abs(f.z)));
		float curve = f.z + .028*sin(7.8*f.x+3.9*f.y+f.z*3.) + .016*sin(f.x*13.+7.4*f.z);
		float strand_u = mix(f.x+.069*sin(f.y*5.1),curve,brow);
		float strand_v = mix(f.y, f.x, crown);
		float root = hn(vec3(strand_u*41.,strand_v*5.,f.z*4.));
		silk = hn(vec3(strand_u*148.+.68*root,strand_v*9.,f.z*12.));
		float smooth_k = fibers * ((beard || hair_c.y > .5) ? .22 : .69);
		fine = mix(fine,silk,smooth_k);
		lock = mix(lock,root,smooth_k*.81);
	}
	// Mechas em espiral. O eixo em coordenadas da raiz evita
	// esticar os cachos quando a cabeça vira de perfil.
	if (detail_fibers && !beard && wave > .5 && tie.w < .5) {
		vec2 curl = mix(vec2(tp.x,tp.y), tp.xz, crown) * 16. + scalp_growth.yz;
		vec2 local = fract(curl) - .5;
		float ring = length(local) + .093 * cos(atan(local.y,local.x) + phase - layer * 5.);
		float coil = 1. - smoothstep(.11,.34,abs(ring - .31));
		lock = mix(lock, .21 + coil * .56, .58 * close_k);
		fine = mix(fine, .48 + .32 * cos(ring * 29. + phase), .49 * close_k);
	}
	if (ultra_groom && close_k > .0 && hair_c.y < .5) {
		// Fibras estreitas e assimétricas acompanham a massa da
		// mecha. A câmera distante só enxerga o volume das camadas.
		float split = (.012 + .011 * wave) * sin(phase + layer * 4.3 + p.y * 2.7);
		float travel = mix(p.y, p.x, crown);
		float stripe = p.z + split + .013 * cos(9. * travel + phase);
		float curls = hn(vec3(stripe * 127., travel * 7., p.x * (1. - crown) * 67.));
		fine = mix(fine, curls, close_k * .37);
		lock = mix(lock, curls, close_k * .13);
	}
	// Cabelo na máquina não junta mecha: só o grão do fio aparece.
	if (!beard && hair_a.x < .045) lock = mix(lock, .5, .85);
	float height = mix(lock * .37 + .648, lock * .32 + fine * .52 + .22, close_k);
	float k = height * (.35 + .75 * cover);
	float keep = smoothstep(-.08, .08, k - layer * .92);
	float edge = mix(.5, .35, layer);
	if (fly < .5 && keep < edge) discard;
	// Onde o cabelo rareia (degradê, borda, falha) somem fios inteiros, da raiz à ponta.
	float thin = hn(tp * mix(vec3(60.), beard ? vec3(172., 52., 172.) : mix(vec3(120., 40., 120.), vec3(26., 60., 130.), crown), close_k));
	// De longe o ruído fio a fio vira chuvisco na borda: lá o corte é uma linha limpa, que recua camada a camada.
	thin = mix(.5, thin, max(close_k, .16));
	if (fly < .5 && thin > cover * mix(.25, 1.25, smoothstep(.0, .035, len)) + .10 - .25 * layer) discard;
	// Cabelo raspado é um tapete quase liso; a mecha só aparece quando o fio tem comprimento.
	float body = mix(.30, 1., smoothstep(.05, .22, len));
	// Na borda há menos fio em cima da raiz: menos sombra, e a pele aparece entre eles.
	float rare = 1. - smoothstep(.25, .85, cover);
	vec3 c = pigment_c * (.80 + mix(.37, .77, body) * (mix(fine, lock, .51) - .5)) * mix(mix(.95, mix(.42, .85, rare), smoothstep(.03, .12, len)), 1.1, smoothstep(0., .8, layer + .15 * close_k));
	// Fio escuro não é massa preta: alguns fios pegam a luz e aparecem um a um, mais na ponta.
	float glint = smoothstep(.52,.88,fine) * close_k * mix(.31,1.,layer);
	c += (vec3(.030,.027,.024) + pigment_c * .31) * glint;
	// O corte da mecha sombreia a raiz, especialmente na barba longa.
	c *= .84 + .18*smoothstep(.12,.88,layer) + .13*(lock-.5);
	if (beard) {
		c = mix(c, pigment_c * (.61+.29*lock), .27);
		c += vec3(.021,.014,.011) * smoothstep(.39,.81,fine) * (.43 + .57 * layer);
	}
	float luminous = smoothstep(.58,.89,silk) * fibers * (beard ? .46 : 1.);
	c *= 1. + .59*(silk-.5)*fibers - .175*(1.-layer);
	c += (vec3(.021,.018,.013) + pigment_c*.27) * luminous * (.43+.57*layer);
	float silver = silver_ratio(tp, beard);
	float pigment = mix(.91 * fine + .09 * lock, COLOR.r, fly);
	if (silver > .001 && beard) {
		float u = tp.z + .049 * sin(tp.y * 5.3 + tp.z * 7. + beard_growth.z * 3.);
		float pepper = hn(vec3(59. * tp.x, 3.8 * tp.y, 83. * u / beard_growth.y));
		pigment = mix(pigment, pepper, .78 * close_k);
		silver *= (.58 + .42 * layer) * (.51 + .94 * lock);
	}
	c = silver_tint(c, silver, pigment, close_k * .92) * (1. + .35 * fly);
	c = mix(c, tips.rgb, tips.a * smoothstep(.3, .8, layer));
	// No degradê ou cavanhaque curto, cada fio ocupa uma fração do
	// pixel. Misturar com a raiz evita pontos pretos isolados na pele.
	float skin_k = (1. - smoothstep(.15, .92, cover)) * (1. - smoothstep(.06, .24, len));
	float fuzz = 1. - smoothstep(.079,.181,len);
	vec3 root = mix(pigment_c,root_tone.rgb,beard ? .019 : .05);
	c = mix(c,root,fuzz * (.17 + .24*skin_k));
	c = mix(c, root_tone.rgb, (beard ? .44 : .49) * skin_k * (.88 + .22 * thin));
	// As costas da fita e a casca que a sustenta compartilham
	// a normal da raiz, inclusive em ângulo quase tangente.
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c * (1. - .35 * damp_k);
	gloss = mix(.45,.63*fine + .37*lock,close_k) * mix(.64,1.,layer) * (1.+.91*luminous);
	ROUGHNESS = mix(.62, .34, damp_k);
	SPECULAR = .3;
	AO = mix(mix(1., mix(.45, .9, rare), smoothstep(.03, .12, len)), 1., layer);
	AO_LIGHT_AFFECT = .5;
}

void light() {
	vec3 t = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(strand, 0.)).xyz);
	float tl = dot(t, LIGHT);
	float tv = dot(t, VIEW);
	float sl = sqrt(max(0., 1. - tl * tl));
	float sv = sqrt(max(0., 1. - tv * tv));
	float nl = clamp(dot(NORMAL, LIGHT) * .67 + .33, .045, 1.);
	DIFFUSE_LIGHT += (nl * .75 + .25 * sl * nl) * ATTENUATION * LIGHT_COLOR / PI;
	float s1 = pow(max(0., sl * sv - tl * tv), mix(26., 60., damp_k));
	// O brilho leva a cor do fio: neutro e forte, o contraluz deixava o cabelo preto grisalho.
	// Segundo reflexo deslocado pela orientação da cutícula.
	float secondary = pow(max(0.,sl*sv-tl*tv-.09*abs(tl+tv-.23)),17.);
	float sheen = (.84 * s1 + .24 * secondary) * (.14 + .96*gloss) * (.85 + .91*damp_k);
	SPECULAR_LIGHT += (vec3(.015,.014,.013) + ALBEDO*.135) * (beard ? .74 : 1.) * sheen * nl * ATTENUATION * LIGHT_COLOR;
}
