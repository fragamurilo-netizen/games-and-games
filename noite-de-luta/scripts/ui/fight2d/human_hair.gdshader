shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "cor_saida.gdshaderinc"
#include "human_head.gdshaderinc"
// Fios em camadas sobre o couro cabeludo e a barba. CUSTOM0.w é a altura da camada (0 raiz, 1 ponta); negativo é o fio solto.
uniform bool beard = false;
uniform bool detail_fibers = false;
uniform vec4 root_tone : source_color, color_conversion_disabled = vec4(.5, .34, .24, 1.);
uniform vec4 tint : source_color, color_conversion_disabled = vec4(.1, .07, .05, 1.);
uniform vec4 tips : source_color, color_conversion_disabled = vec4(.1, .07, .05, 0.);
uniform sampler2D hair_photo : filter_linear_mipmap, repeat_disable; // cor do cabelo no retrato, vista de frente
uniform float dyed = 0.;
uniform float dm = .44;
uniform vec3 up : source_color, color_conversion_disabled = vec3(0., 1., 0.);
uniform vec3 fwd : source_color, color_conversion_disabled = vec3(1., 0., 0.);
uniform vec3 sway : source_color, color_conversion_disabled = vec3(0.);
uniform float damp_k = 0.;
uniform float comb = 0.; // quanto o fio deita: 0 arrepiado, 1 rente
uniform float under = 0.; // 1: por cima há fios de verdade (human_strands.gdshader) e a camada é só o miolo
varying vec3 tp;
varying float layer;
varying float len;
varying vec3 strand;
varying float gloss;
varying float jitter;
varying float fly;

void vertex() {
	tp = CUSTOM0.xyz;
	layer = abs(CUSTOM0.w);
	fly = step(.01, -CUSTOM0.w);
	len = beard ? beard_length(tp) : hair_length(tp);
	vec3 side = cross(fwd, up);
	float long_k = smoothstep(.07, .30, len);
	vec3 rise;
	vec3 lie;
	if (beard) {
		// A barba afina sob o maxilar. Pente do bigode para as laterais.
		float mustache = smoothstep(6.64, 6.78, tp.y) * smoothstep(1.10, 1.30, tp.x);
		float sideburn = smoothstep(.23, .62, abs(tp.z));
		float fall = (1. - mustache) * smoothstep(.12, .5, len);
		// Comprimentos diferentes e pontas que se aproximam do centro.
		float tuft = .84 + .213 * hn(tp * vec3(7.,3.,17.) + beard_growth.z * 17.);
		float fork = beard_cut.w * (1. - smoothstep(.012,.159,abs(tp.z)));
		len *= 1. - (.39 + .37 * beard_growth.w)*fall*sideburn - .32*fall*fork;
		len *= mix(1.,tuft,fall);
		len = mix(len, min(len,.092), mustache);
		float combed_k = beard_growth.x * .133 + .18 * fork * sign(tp.z);
		float ripple = sin(19. * tp.z + layer * 5.2 + 7.8 * beard_growth.z);
		vec3 dir = normalize(NORMAL * .71 - up * mix(.48, 1.85, fall) + fwd * .097
			+ side * (.71 * mustache * sign(tp.z) - .83 * tp.z * fall));
		dir = normalize(dir + side * (combed_k + (.053 + .121 * beard_cut.z) * ripple) * fall);
		rise = dir;
		lie = vec3(0.);
	} else {
		vec3 way = strand_flow(tp);
		vec3 run = fwd * way.x + up * way.y + side * way.z;
		float top = smoothstep(7.7, 8.2, tp.y);
		// Mechas de um a dois centímetros, compridas no sentido do fio, com alturas diferentes. Sem elas o contorno
		// vira touca mesmo de longe, quando o fio fino some.
		vec3 w = strand_path(tp, strand_from);
		vec3 cell = vec3(cos(w.x) * w.z * 5.2, sin(w.x) * w.z * 5.2, w.y * 2.1);
		float tuft = hn(cell * vec3(1.23,1.23,1.) + scalp_growth.z * 19.) - .5;
		float small = hn(cell * 2.3 + scalp_growth.w * 31.) - .5;
		float loose = long_k * (1. - tie.w) * (1. - step(.5, hair_c.y)) * (1. - hair_b.z);
		len *= 1. + (.40 * tuft + .26 * small) * loose;
		if (hair_c.x > .5) {
			// Cacho e crespo crescem para fora, em tufos redondos.
			run = normalize(run + side * tuft + up * small) * .30;
			len *= 1. + .30 * small * loose;
		}
		float flat_k = clamp(comb, 0., 1.) * (1. - hair_b.z);
		// O topete sobe da testa e só depois deita para trás.
		float quiff = hair_a.w * smoothstep(.5, 1.3, tp.x) * top;
		rise = normalize(mix(NORMAL, up, .55 * max(hair_b.z * top, quiff))) * mix(1., .90, flat_k);
		// A franja nasce na linha da testa e cai por cima dela.
		float bangs = smoothstep(.30, .60, hair_a.z) * smoothstep(.75, 1.05, tp.x) * top;
		lie = run * (mix(.55, 1.15, flat_k) * (1. - .55 * quiff) + 1.1 * bangs) + side * (.30 * tuft + .22 * small) * loose;
	}
	// Na beira ele quase some: a linha da testa é dos fios, não da borda da camada.
	if (under > .5) len *= (1. - .34 * smoothstep(.02, .10, len)) * (beard ? 1. : mix(.35, 1., smoothstep(.03, .34, hair_edge(tp))));
	if (under > .5) lie *= .55;
	// Sobe na raiz e deita na ponta.
	vec3 bend = rise * layer * (beard ? 1. : 1.18 - .18 * layer) + lie * layer * layer + sway * layer * layer * long_k;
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
		VERTEX += lateral * (COLOR.g - .5) * .014 * (1.21 - layer) * visible * dm;
	}
	VERTEX += bend * len * dm;
	strand = normalize(rise * (1. - .5 * layer) + 2. * lie * layer + sway * layer * .5);
	NORMAL = normalize(mix(NORMAL, strand, .18));
}

void fragment() {
	float cover = beard ? beard_cover(tp, COLOR.b) : hair_cover(tp, COLOR.b);
	if (under > .5) cover *= smoothstep(.18, .80, cover);
	if (cover < .06 + fly * .57 || len < .0015 + fly * .06) discard;
	vec3 pigment_c = tint.rgb;
	if (dyed > .5 && photo_root < .5) {
		// Do retrato fica só a cor larga daquela altura e daquele lado: o fio de lá traz a sombra do estúdio.
		vec3 seen = (textureLod(hair_photo, vec2(.5 - tp.z / 3.8, (9.75 - tp.y) / 4.45), 5.).rgb + root_lift) * root_gain;
		float want = dot(tint.rgb, vec3(.3, .6, .1));
		pigment_c = mix(pigment_c, seen * clamp(want / max(dot(seen, vec3(.3, .6, .1)), .02), .3, 1.6), .30);
	}
	float px = length(fwidth(tp));
	float close_k = 1. - smoothstep(.014, .060, px);
	vec4 s = beard ? bearded(tp) : combed(tp);
	// Os dois lados da trança alternam o cruzamento. O couro e as
	// pontas usam a mesma coordenada, sem deriva durante a luta.
	if (!beard && hair_c.y > .5) {
		float lane = cornrow(tp);
		float u = fract(lane)-.5;
		float path = atan(tp.x-.49,tp.y-7.25);
		float phase_k = 57.*path + 2.3*floor(lane) + 6.8*abs(u) + 2.71*smoothstep(-.067,.067,u);
		float fold = .53 + .29*cos(phase_k);
		float plait = close_k * smoothstep(7.42,7.93,tp.y);
		float crossover = sin(phase_k * .5 + u * 8.);
		float thread = hn(vec3(8. * path, u * 31. + 3.1 * crossover, floor(lane)));
		fold = clamp(fold + .32 * (thread - .5), .13, .96);
		s.r = mix(s.r, .25 + .5 * fold + .3 * (thread - .5), .85 * plait);
		s.g = mix(s.g, fold, plait);
	}
	// Cabelo na máquina é um tapete quase liso; a mecha só aparece quando o fio tem comprimento.
	float body = smoothstep(.043, .185, len);
	// O fio que nasce sob as mechas do topo recebe só a luz que
	// passa por elas. O degradê e a barba conservam a cor da raiz.
	float crown = beard ? 0. : smoothstep(.041,.168,len) * smoothstep(7.57,8.05,tp.y);
	float occluded = crown * (1. - smoothstep(.06,.81,layer));
	float height = mix(.86, .46, body) + mix(.16, .58, body) * s.g;
	if (fly < .5) {
		if (layer > height * (.35 + .75 * cover)) discard;
		// A barba curta da foto já está na pele: as camadas só põem fio solto por cima, sem fechar numa placa.
		if (beard && s.a > mix(.72 * (1. - whole_fur), 1.1, smoothstep(.08, .24, beard_b.w)) * smoothstep(.20, .90, cover)) discard;
		// Onde rareia (degradê, borda, falha) some o fio inteiro, da raiz à ponta. No fio curto quem faz o
		// degradê é a raiz pintada na pele: a casca só fecha por cima quando já há cabelo.
		if (s.a > mix(smoothstep(.62, .98, cover) * 1.05, cover * 1.12 + .03, body)) discard;
	}
	// Cada fio com a sua claridade; o que fica por baixo da mecha recebe menos luz.
	float deep = mix(.72 + .40 * s.g, .60 + .50 * smoothstep(.05, .95, mix(s.g, layer, .55)), body);
	float tone_k = 1. + (mix(.90, 1.05, body) * (s.r - .5) + .34 * (s.b - .5)) * mix(.75, 1., close_k);
	if (!beard && hair_c.y < .5) tone_k *= mix(1., locks_far(tp), (1. - close_k) * mix(.35, 1., body));
	// Na borda há menos fio em cima da raiz: menos sombra, e a pele aparece entre eles.
	float rare = 1. - smoothstep(.25, .85, cover);
	if (!beard && photo_root > .0) {
		// De frente a mecha tem a claridade que a foto mostra naquela raiz.
		vec2 uv = face_uv(tp);
		vec3 fur = textureLod(fur_map, uv, 0.).rgb;
		float seen_k = photo_reach(tp, fur) * smoothstep(.35, .70, fur.g);
		float own = dot(texture(face_map, uv).rgb, vec3(.3, .6, .1)) / max(.001,photo_lit);
		tone_k = mix(tone_k, mix(tone_k, 1., .5) * clamp(own, .32, 1.46), .85 * seen_k);
	}
	// O pigmento dourado da ficha já inclui o reflexo quente do
	// estúdio. Na arena a luz incidente colore a cutícula de novo.
	float luminance = dot(pigment_c,vec3(.3,.6,.1));
	float gold = smoothstep(.115,.28,luminance) * smoothstep(.016,.09,pigment_c.g-pigment_c.b);
	pigment_c = mix(pigment_c, vec3(luminance), .26 * gold);
	vec3 c = pigment_c * tone_k * mix(deep, 1., .6 * rare);
	// A ponta gasta pelo sol e pelo suor é um pouco mais clara que a raiz.
	c *= mix(.90, 1.08, layer * body + .5 * (1. - body));
	float silver = silver_ratio(tp, beard);
	c = silver_tint(c, silver, mix(s.a, COLOR.r, fly), close_k * .92) * (1. + .15 * fly);
	c = mix(c, tips.rgb * (.8 + .4 * s.r), tips.a * smoothstep(.3, .8, layer));
	// No degradê ou cavanhaque curto, cada fio ocupa uma fração do
	// pixel. Misturar com a raiz evita pontos pretos isolados na pele.
	float skin_k = (1. - smoothstep(.25, .95, cover)) * (1. - smoothstep(.06, .24, len));
	c = mix(c, root_tone.rgb, (beard ? .46 : .52) * skin_k);
	// Na máquina o couro aparece entre os fios e clareia o tapete.
	if (!beard) c = mix(c, root_tone.rgb, .16 * (1. - body) * (1. - s.g * .6));
	// Sob a luz rasante, a crista de cada mecha recebe o reflexo e
	// a raiz continua em sombra. O relevo usa a amostra já filtrada
	// do fio, sem outra textura e sem ampliar o número de camadas.
	float ridge = close_k * ((s.g - .5)*.84 + (s.b - .5)*.48);
	if (detail_fibers) {
		c *= 1. + ridge * (.45 + .29 * body);
		c = mix(c,root_tone.rgb,(beard ? .034 : .114) * (1. - body) * rare);
	}
	// Na barba escura o pigmento quase preto pode perder todo o
	// relevo debaixo do queixo. Preservar o veio de cada mecha.
	if (beard) {
		float dark = 1. - smoothstep(.056,.14,luminance);
		c += dark * vec3(.036,.025,.022) * (.46 + .71 * s.r + .23 * layer);
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c * (1. - .35 * damp_k) * (1. - .29 * occluded);
	gloss = mix(.55, .30 + .85 * s.r, close_k) * mix(.55, 1., mix(s.g, layer, .5)) * mix(.45, 1., body);
	gloss *= (1. - .63 * occluded) * (1. - .21 * crown);
	jitter = (s.r - .5) * close_k + .63 * ridge;
	ROUGHNESS = mix(.62, .34, damp_k);
	SPECULAR = .3;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// O motor sombreia a caixa de luz como se o cabelo fosse uma bola lisa: o preto virava cinza. O brilho
	// do fio é o da light(), que corre ao longo dele.
	SPECULAR = .06;
#endif
	AO = mix(mix(1., .62, body * (1. - rare)), 1., mix(s.g, layer, .5));
	AO_LIGHT_AFFECT = .4;
	COR_SAIDA
}

void light() {
	vec3 t = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(strand, 0.)).xyz);
	// A cutícula inclina o reflexo: o de cima é branco e puxa para a raiz, o de baixo leva a cor do fio.
	vec3 t1 = normalize(t + NORMAL * (.16 + .17 * jitter));
	vec3 t2 = normalize(t - NORMAL * (.12 - .34 * jitter));
	vec3 h = normalize(LIGHT + VIEW);
	float a1 = dot(t1, h);
	float a2 = dot(t2, h);
	float tl = dot(t, LIGHT);
	// Sob o maxilar a barba recebe a luz que volta da lona, como a pele do pescoço ao lado.
	float wrap = beard ? clamp(dot(NORMAL, LIGHT) * .56 + .44, 0., 1.) : clamp(dot(NORMAL, LIGHT) * .72 + .28, 0., 1.);
	DIFFUSE_LIGHT += wrap * mix(.80, 1.1, sqrt(max(0., 1. - tl * tl))) * .92 * ATTENUATION * LIGHT_COLOR / PI;
	// A própria cabeça oculta o refletor sob o queixo. A faixa de
	// luz difusa da lona continua visível entre os fios escuros.
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += vec3(.69,.79,.88) * (beard ? .20 : .047) * LIGHT_COLOR / PI;
	}
	float shine = pow(max(0., 1. - a1 * a1), mix(60., 110., damp_k));
	float glow = pow(max(0., 1. - a2 * a2), mix(14., 24., damp_k));
	float lit = smoothstep(-.10, .45, dot(NORMAL, LIGHT)) * gloss * (beard ? .55 : 1.) * (.8 + 1.1 * damp_k);
	// No fio preto o brilho é uma faixa: branco no resto da cabeça vira grisalho.
	SPECULAR_LIGHT += ((ALBEDO * .12 + .0045) * shine + ALBEDO * .15 * glow) * lit * ATTENUATION * LIGHT_COLOR;
}
