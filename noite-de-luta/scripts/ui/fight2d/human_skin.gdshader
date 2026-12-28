shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "human_head.gdshaderinc"

// Pele da luta 3D. CUSTOM0.xyz é a posição do vértice no molde (antes das formas do atleta e da
// pose), então marca, suor, tatuagem e pelo ficam presos ao mesmo ponto do corpo.
// COLOR: r braço, g perna, b orelha, a fração de céu coberta pelas dobras.
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic;
// R, G, B guardam alturas independentes em torno de 128/255.
uniform sampler2D profiles : filter_linear_mipmap, repeat_disable;
uniform vec3 relief_weights = vec3(0.);
uniform vec4 regional = vec4(1.); // abdome, costas, braços, pernas
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D ink_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D face_map : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable; // pele medida na foto, aberta em volta do rosto
uniform float scanned = 0.;
uniform vec2 neck_pose = vec2(0.); // giro lateral e flexão em relação ao tórax
uniform vec3 scan_gain = vec3(1.);
uniform float fine_map = 0.; // mapa na nitidez da foto: já traz fio e poro
uniform vec4 tone : source_color = vec4(.75, .55, .43, 1.);
uniform vec2 complexion = vec2(1., .72);
uniform vec4 hair_tint : source_color = vec4(.1, .07, .05, 1.);
uniform vec4 beard_tint : source_color = vec4(.1, .07, .05, 1.);
uniform vec4 brow_tint : source_color = vec4(.1, .07, .05, 1.);
uniform vec4 body_look = vec4(.5, .3, 0., 28.); // definição, veias, pelos, idade
uniform float brow_drop = 0.; // altura medida da sobrancelha
uniform vec4 brow_style = vec4(.10, .018, .009, .016);
uniform vec3 brow_trim = vec3(0.);
uniform bool inked = false;
uniform bool fine_skin = true;
uniform bool shoes = false;
uniform vec4 ref_cuff = vec4(0.);
uniform float lash_k = 0.;
uniform float bust_cover = 0.;
uniform float coat = 0.; // camisa por cima: o corpo encolhe e não fura o pano
uniform vec2 trunks = vec2(0.); // cós e barra do calção no molde: a pele recua embaixo do pano
uniform float dm = .44; // unidades da luta por decímetro do molde
uniform float skin_phase = 0.;
uniform float padding = 0.;
uniform vec4 lip_look = vec4(1., 1., 1., 0.); // batom ou lábio da ficha e a força

uniform vec2 press; // avanço do úmero, por lado
uniform vec4 contraction; // flexão dos cotovelos (xy) e joelhos (zw)
uniform vec4 expression; // contração, impacto, boca aberta, cansaço
uniform vec4 face_marks;
uniform vec4 mature;
uniform vec4 swipe;
uniform float swipe_age;
uniform vec4 body_marks; // costela, coxa, panturrilha e antebraço
uniform vec4 sites;
uniform vec4 flow;
uniform vec4 wet; // suor, fase, sangue de contato, inchaço
uniform vec4 pose = vec4(1., 1., 0., 0.); // lado próximo, perna da frente, clarão e peso das lesões
uniform vec4 tissue_stroke; // direção do contato no molde e alongamento da marca
uniform vec4 tissue_wave; // compressão, inverso da largura², amplitude e raio da crista
uniform vec4 pressure_at; // ponto no molde e compressão do golpe
uniform vec4 trace[4];
uniform vec4 welts[12]; // vergões: ponto no molde e força
uniform float welt_age[12]; // 0 acabou de levar, 1 hematoma formado
uniform int welt_count = 0;
uniform int deposit_count = 0;
uniform vec4 deposits[6];
uniform float deposit_age[6];
uniform vec4 deposit_run[6];
uniform vec4 spill = vec4(0.); // sangue no pescoço, no peito, no calção e respingos
uniform float spill_wet = 0.;

#include "contact_light.gdshaderinc"
varying float covered_sky;
varying vec3 tp;
varying float gore;
varying float moisture;
varying float oil_map;
varying float displacement;
varying float pressure_depth;
varying vec3 dermis;

float spot(vec2 q, vec2 radius) {
	vec2 xy = q / radius;
	return exp2(-1.67 * dot(xy, xy));
}

// x é a espessura em decímetros, y a fração de céu coberta. Derivar no
// pixel a posição no molde evita vincos nas arestas ao virar a cabeça.
vec2 neck_planes(vec3 p) {
	float z = abs(p.z);
	if (p.y < 4.77 || p.y > 7.17 || z > 1.21 || p.x < -.48) return vec2(0.);
	float y = p.y;
	float front = smoothstep(.06,.59,p.x);
	// Do manúbrio até atrás da mandíbula, o esternocleidomastoideo
	// corre para fora e para trás. A pressão do tecido suaviza os dois feixes.
	// O músculo do lado oposto ao giro encurta. Sua inserção
	// permanece no manúbrio e os dois feixes convergem no alto.
	float taut = clamp(-sign(p.z)*neck_pose.x + .56*neck_pose.y,-.69,1.);
	float track = z - .164 - .45 * (y-5.355);
	float muscle = spot(vec2(track,y-5.868),vec2(.111+.012*taut,.541));
	float fan = spot(vec2(track-.18+.14*(y-5.54),y-5.70),vec2(.097,.356));
	float hollow = spot(vec2(track-.323,y-5.557),vec2(.193,.241));
	float larynx = spot(vec2(z,y-5.885),vec2(.127,.137));
	float notch = spot(vec2(z,y-5.30),vec2(.164,.157));
	float collar = y - 5.272 - .176*z;
	float bone = spot(vec2(z-.663,collar),vec2(.45,.080));
	float groove_low = spot(vec2(z-.661,collar+.127),vec2(.49,.108));
	float band = smoothstep(.07,.48,p.x) * (1.-smoothstep(.76,1.07,p.x));
	float tone_k = (1.-.57*padding) * (.62 + .38*body_look.x);
	float h = tone_k * (band * ((.049*muscle + .023*fan)*(1.+.66*taut)
		- .039*hollow + .034*larynx*(1.-.72*lash_k))
		+ front * (.023*bone - .012*groove_low - .028*notch));
	// Abaixo da sínfise o plano da mandíbula sobe em direção à orelha.
	float rim_y = 6.136 + .62*z*z;
	float shade = spot(vec2(z,y-rim_y+.128),vec2(.614,.294))
		* smoothstep(.06,.58,p.x) * (1.-smoothstep(.92,1.415,p.x));
	float shelf = spot(vec2(z,y-6.32),vec2(.252,.143));
	float groove = spot(vec2(z,y-6.443),vec2(.192,.055));
	float angle = spot(vec2(z-.477,y-6.568),vec2(.174,.231)) * (1.-smoothstep(1.17,1.43,p.x));
	// O escaneamento já traz o contorno do lábio e do mento.
	h += ((.016*shelf - .009*groove)*smoothstep(1.21,1.45,p.x)
		+ .022*angle*smoothstep(.47,.87,p.x)*tone_k) * (1.-scanned);
	float flex = clamp(neck_pose.y,-.4,.42);
	float cast = spot(vec2(z,y-5.922+.19*flex),vec2(.57,.41)) * band;
	float occlusion = (.205+.134*flex)*shade + (.091+.138*flex)*cast;
	occlusion += (.124*notch + .049*groove_low)*front + .092*hollow*band;
	return vec2(h, occlusion);
}

#include "muscle_load.gdshaderinc"

void vertex() {
	tp = CUSTOM0.xyz;
	// CUSTOM0.w guarda a resposta local em decímetros. O deslocamento
	// acompanha a normal já transformada pelos ossos, inclusive na guarda.
	vec2 flex = tp.z > 0. ? contraction.xz : contraction.yw;
	float reach = tp.z > 0. ? press.x : press.y;
	float load = dot(COLOR.rg,flex) + max(0.,1. - COLOR.r - COLOR.g) * reach * (1. - lash_k);
	float drive = dot(COLOR.rg, regional.zw) + max(0., 1. - COLOR.r - COLOR.g);
	float recruited = CUSTOM0.w * load;
	if (fine_skin && tp.y > -6.88 && tp.y < 5.84) {
		recruited += muscle_load(tp,COLOR.rg,flex);
	}
	displacement = recruited * (.36 + .64 * body_look.x) * (1. - .72 * padding) * drive;
	VERTEX += NORMAL * dm * displacement;
	if (coat > 0. && COLOR.g < .5) {
		float neck = length(vec2((tp.x - .12) * (tp.x > .12 ? 1. : 1.3), tp.z));
		float under = smoothstep(.2, .8, tp.y) * (tp.y > 4.3 && COLOR.r < .5 ? smoothstep(1.0, 1.3, neck) : 1.);
		// No braço vale até a manga curta: ombro em 1,68 e cotovelo em 3,13 para o lado.
		under *= COLOR.r > .02 ? 1. - smoothstep(2.15, 2.45, abs(tp.z)) : 1.;
		// Só até a gola: na cabeça, recuar a pele punha o dente para fora do lábio e o olho no fundo.
		under *= 1. - smoothstep(5.45, 5.85, tp.y);
		VERTEX -= NORMAL * under * coat * dm;
	}
	// Faixa comum aos recortes do top. Comprimir o tecido macio no centro
	// sem apagar a pele junto à cava ou na abertura das costas.
	float top = bust_cover * smoothstep(.29, .82, tp.x) * (1. - COLOR.r)
		* smoothstep(3.02, 3.37, tp.y) * (1. - smoothstep(4.17, 4.49, tp.y));
	VERTEX -= NORMAL * top * .063 * dm;
	if (trunks.x > trunks.y && COLOR.r < .5) {
		float under = (1. - smoothstep(trunks.x - .12, trunks.x + .10, tp.y)) * smoothstep(trunks.y, trunks.y + .35, tp.y);
		float band = 1. - smoothstep(.006, .242, abs(tp.y - trunks.x + .009));
		// Reconduz o volume sob o cós quando o abdome comprime contra a coxa.
		float waist_fit = 1. - smoothstep(.10,.45,abs(tp.y - trunks.x - .11));
		VERTEX -= NORMAL * (under * .075 + band * .045 + (.072 + .092 * padding) * waist_fit) * dm;
	}
	pressure_depth = pressure_profile(tp,COLOR.rg,top);
	VERTEX += NORMAL * dm * pressure_depth;
	if (tp.x > .7 && tp.y > 6.4 && tp.y < 7.9 && (wet.w + face_marks.y + face_marks.z + face_marks.w) > .001) {
		// Olho fechado pelo inchaço, maçã do rosto, nariz e lábio.
		vec2 q = vec2(tp.z * pose.x, tp.y);
		// O piscar já move as bordas. O volume se concentra primeiro na
		// pálpebra superior e desce até a maçã conforme o edema se amplia.
		float arc = (q.x-.35) * (q.x-.35);
		float upper = q.y - 7.374 + 1.09 * arc;
		float orbital = q.y - 7.103 - 1.42 * arc + .032 * wet.w;
		float s = wet.w * (.056 * spot(vec2(q.x-.35,upper), vec2(.208,.079))
			+ .029 * spot(q - vec2(.38,7.47),vec2(.235,.072))
			+ .054 * spot(q - vec2(.34,7.177),vec2(.225,.095)));
		s += wet.w * wet.w * (.085 * spot(vec2(q.x-.36,orbital),vec2(.238,.094))
			- .014 * spot(vec2(q.x-.36,orbital+.113),vec2(.246,.043)));
		s += .083 * face_marks.y * spot(q - vec2(.52, 7.0), vec2(.24, .16));
		s += .05 * face_marks.z * spot(q - vec2(.03, 7.04), vec2(.14, .14));
		s += .07 * face_marks.w * spot(q - vec2(.10, 6.74), vec2(.18, .10));
		VERTEX += NORMAL * s * dm;
	}
	// Contração curta do masseter e dilatação das narinas ao soltar o
	// ar. Mantém intacta a borda da boca articulada e os cílios.
	if (tp.y > 6.24 && tp.y < 7.19 && tp.x > .45 && fine_skin) {
		vec2 side = vec2(abs(tp.z),tp.y);
		float jaw = spot(side-vec2(.548,6.647),vec2(.175,.267))
			* spot(vec2(tp.x-.856,0.),vec2(.33,1.));
		float nostril = spot(side-vec2(.139,6.93),vec2(.087,.063)) * smoothstep(1.28,1.52,tp.x);
		float clench = max(expression.y,expression.x * (1.-.63*expression.z));
		VERTEX += NORMAL * dm * (.024 * jaw * clench
			+ .015 * nostril * max(expression.z,expression.w));
	}
	visibility = contact_visibility((MODEL_MATRIX * vec4(VERTEX,1.)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

#include "skin_flow.gdshaderinc"

// Faixa da tatuagem: tronco, braço ou perna abertos em volta do eixo.
vec3 ink_uv(vec3 p, float arm, float leg) {
	float s = p.z > 0. ? 1. : -1.;
	float half_side = p.z > 0. ? 0. : .5;
	vec3 q = vec3(p.x, p.y, p.z * s);
	if (arm > .5) {
		vec3 a = vec3(.146, 5.244, 1.677);
		vec3 b = vec3(.132, 3.493, 3.129);
		vec3 c = vec3(1.756, 2.451, 4.311);
		vec3 d = b - a;
		float t = dot(q - a, d) / dot(d, d);
		vec3 base = a;
		float row = t * 1.35;
		if (t > 1.) {
			d = c - b;
			t = max(0., dot(q - b, d) / dot(d, d));
			base = b;
			row = 1.35 + t * 1.25;
		}
		vec3 y = normalize(d);
		vec3 f = normalize(vec3(1., 0., 0.) - y * y.x);
		vec3 o = cross(y, f);
		o *= sign(dot(o, vec3(0., .6, 1.)));
		vec3 v = q - base;
		float ang = atan(dot(v, o), dot(v, f));
		return vec3(ang / TAU * .5 + half_side, mix(.51, .77, (row + .1) / 2.76), 1.);
	}
	if (leg > .5) {
		float k = clamp((.486 - p.y) / 4.18, 0., 1.);
		float low = clamp((-3.694 - p.y) / 3.75, 0., 1.);
		vec2 c = mix(vec2(.123, 1.104), vec2(.32, 1.581), k);
		c = mix(c, vec2(-.01, 2.195), low);
		float ang = atan(q.z - c.y, q.x - c.x);
		float row = (.486 - p.y) / 7.93 * 3.62;
		return vec3(ang / TAU * .5 + half_side, mix(.79, .955, (row + .1) / 3.84), 1.);
	}
	float ang = atan(p.z, p.x - .15);
	float row = (p.y - .486) / 5.4 * 2.56;
	return vec3(ang / TAU * .5, mix(.02, .50, (row + .47) / 3.47), step(p.y, 6.55));
}

// A coordenada longitudinal continua presa à pele quando o braço gira.
// As distâncias e a altura do relevo estão em decímetros do molde.
float arm_height(vec3 p, float flex) {
	vec3 a = p - vec3(.146, 5.244, 1.677);
	float t = dot(a.yz, vec2(-.7698,.6383));
	float side = dot(a.yz, vec2(.6383,.7698));
	float x = a.x;
	// A inserção do deltoide desce em V pelo lado externo do braço.
	float ridge = t - .827 + 1.54 * x * x - .48 * x;
	float cap = spot(vec2(x, t - .31), vec2(.60, .486));
	float cut = spot(vec2(x, ridge), vec2(.50, .151));
	float outer = smoothstep(-.05,.31,side);
	float front = smoothstep(.04,.38,x);
	float h = (.067 * cap - .031 * cut) * outer;
	float anterior = spot(vec2(t - .36 - .39 * side,side - .08),vec2(.38,.299));
	float insertion = spot(vec2(t - .712 + .43 * side,side - .103),vec2(.125,.31));
	h += front * (.054 * anterior - .024 * insertion);
	// As porções visíveis do tríceps convergem pouco antes do olécrano.
	float triceps = spot(vec2(t - 1.25,x + .206 - .202 * (t - 1.3)),vec2(.507,.247));
	float gap = spot(vec2(t - 1.478,x + .34 - .308 * (t - 1.36)),vec2(.513,.107));
	h += (.047 * triceps - .031 * gap) * outer;
	float crest = spot(vec2(t - 1.21 + .142 * flex, side - .11), vec2(.55,.34));
	float groove = spot(vec2(t - 1.347, x - .135 + .153 * (t - 1.27)), vec2(.594,.125));
	float back = spot(vec2(t - 1.163, side - .18), vec2(.648,.35));
	h += (.034 + .039 * flex) * crest * smoothstep(-.04,.33,x);
	h += (.069 - .029 * flex) * back * (1. - smoothstep(-.35,.04,x));
	h -= .039 * groove * outer;
	// O braquiorradial cruza a dobra do cotovelo e afina até o punho.
	vec3 e = p - vec3(.132,3.493,3.129);
	float u = dot(e,vec3(.717,-.46,.522));
	float s = dot(e,vec3(-.589,0.,.809));
	float ext = dot(e,vec3(.372,.888,.27));
	float fold = spot(vec2(t - 1.967 + .26 * side,x - .36),vec2(.099,.25));
	h -= .042 * flex * fold;
	float line = spot(vec2(u - .673,ext - .128 + u * .211),vec2(.615,.179));
	float tendon = spot(vec2(u - .94,ext + .039 + u * .195),vec2(.56,.075));
	float border = spot(vec2(u - .79,s - .103 - .12 * u),vec2(.573,.102));
	float ulna = spot(vec2(u - 1.12,s + .128 - .079 * u),vec2(.717,.121));
	float pad = spot(vec2(u - .660,s + .201),vec2(.517,.209));
	float elbow = spot(vec2(t - 2.22,side),vec2(.176,.266)) * (1. - smoothstep(-.23,.0,x));
	h += .031 * elbow;
	h += ((.073 * line - .031 * tendon) * smoothstep(.0,.22,s)
		+ (.037 * pad - .021 * border) * smoothstep(-.18,.217,ext)
		+ .031 * ulna * (1. - smoothstep(-.19,.0,ext))) * smoothstep(-.17,.33,u);
	return h;
}

float leg_height(vec3 p, float flex) {
	float y = p.y;
	float z = p.z - 1.581 + .115 * (y + 3.694);
	float x = p.x - .32 + .047 * (y + 3.694);
	float thigh = smoothstep(-3.85,-3.38,y);
	float front = smoothstep(-.03,.34,x);
	// Vasto lateral e vasto medial em alturas diferentes sobre a patela.
	float outer = spot(vec2(y + 2.28,z - .41 - .112 * (y + 2.45)), vec2(.81,.325));
	float inner = spot(vec2(y + 3.04,z + .27 + .12 * (y + 2.8)), vec2(.46,.24));
	float center = spot(vec2(y + 2.316,z - .032),vec2(.778,.26));
	float line = spot(vec2(y + 2.6,z - .228 - .073 * (y + 2.353)),vec2(.70,.09));
	float inner_line = spot(vec2(y + 2.84,z + .168 + .224 * (y + 2.77)),vec2(.487,.108));
	float h = (.078 * outer + .072 * inner + .052 * center - .038 * line - .025 * inner_line) * (1.04 - .18 * flex) * front;
	float lateral = spot(vec2(y + 2.36,x + .012 + .13 * (y + 2.32)),vec2(.856,.274));
	h += .054 * lateral * smoothstep(.19,.502,z);
	float ham = spot(vec2(y + 2.48,x + .15 + .17 * (y + 2.41)),vec2(.84,.139));
	h = (h - .034 * ham * smoothstep(.02,.39,z)) * thigh;
	// Patela de base larga, borda inferior mais estreita e tendão
	// central visível na continuidade da tuberosidade da tíbia.
	float level = y + 3.69;
	float patella = spot(vec2(level,z + .047),vec2(.271,.208 + .082 * smoothstep(-.214,.18,level)));
	float socket = spot(vec2(level + .146, abs(z + .041) - .26), vec2(.174,.118));
	float cord = spot(vec2(level + .318,z + .036),vec2(.245,.124));
	float bursa = spot(vec2(level - .305,z + .056),vec2(.101,.24));
	h += (.057 * patella + .027 * cord - .028 * socket - .014 * bursa) * front;
	float back = 1. - smoothstep(-.45,-.02,x);
	float tendons = spot(vec2(level - .175,abs(z) - .312),vec2(.526,.124));
	float crease = spot(vec2(level + .043 - .215 * z,z),vec2(.087,.33));
	h += back * (.042 * tendons - (.012 + .028 * flex) * crease);
	// O sóleo acompanha a lateral da perna. A crista da tíbia é mais fina.
	x -= .135 * (y + 3.694);
	z += .049 * (y + 3.694);
	float shin = spot(vec2(y + 5.14,z + .057),vec2(1.13,.113));
	float calf = spot(vec2(y + 4.989,x + .195 + .142 * (y + 4.96)),vec2(.696,.32));
	float gap = spot(vec2(y + 5.054,x - .09 + .121 * (y + 4.96)),vec2(.836,.088));
	float heads = spot(vec2(y + 5.01 - .58 * z,abs(z - .081) - .214),vec2(.704,.206));
	float channel = spot(vec2(y + 5.01,z - .083),vec2(.544,.103));
	float achilles = spot(vec2(y + 6.34,z - .082),vec2(.725,.124));
	float sole = spot(vec2(y + 5.55,x + .226),vec2(.764,.206));
	float tibialis = spot(vec2(y + 5.12,z - .238),vec2(.952,.139));
	float outside = smoothstep(.04,.426,z);
	h += ((.041 * shin + .029 * tibialis) * smoothstep(.0,.254,x)
		+ (.065 * calf - .034 * gap + .043 * sole) * outside
		+ (.062 * heads - .028 * channel + .031 * achilles) * back) * (1. - thigh);
	return h;
}

float trunk_height(vec3 p) {
	float y = p.y;
	float z = p.z;
	// Esterno, clavícula e dobra axilar anterior.
	float sternum = spot(vec2(z,y - 4.47),vec2(.14,.82));
	float clavicle = spot(vec2(z - .869,y - 5.23 - .203 * z),vec2(.72,.125));
	float axilla = spot(vec2(z - 1.413 - .21 * (y - 4.92),y - 4.89),vec2(.125,.427));
	float h = .015 * clavicle - .019 * sternum - .016 * axilla;
	// O peitoral se abre em leque na direção do braço. A borda de
	// baixo descreve um arco, com uma faixa de luz acima do sulco.
	float squeeze = tp.z > .0 ? press.x : press.y;
	// A axila sobe ao estender o braço. Mover a inserção na mesma
	// direção, mantendo a origem no esterno, sem repetir o arco do atlas.
	float lift = smoothstep(.28,1.45,z) * squeeze;
	float pectoral = spot(vec2(z - .816, y - 4.13 - .21*z - .19*lift),vec2(.736,.702));
	float line = y - 3.54 - .35 * (z - .62) * (z - .62) - .21*lift;
	float ledge = .035 * spot(vec2(z - .752,line - .32),vec2(.64,.431))
		- .011 * spot(vec2(z - .78,line + .061),vec2(.64,.179));
	h += ((.083 + .043 * squeeze) * pectoral + ledge) * (1. - lash_k) * (1. - .66 * padding);
	float front = smoothstep(.33,1.,p.x);
	// Linha alba, gomos, oblíquo e feixes oblíquos do serrátil.
	float belly = spot(vec2(z - .381,y - 2.74),vec2(.35,.798));
	float seam = spot(vec2(z,y - 2.8),vec2(.089,.79));
	float oblique = spot(vec2(z - .762 - .165 * (y - 2.6),y - 2.585),vec2(.112,.743));
	float ribs = spot(vec2(p.x - .78,y - 3.27),vec2(.46,.713)) * smoothstep(.831,1.20,z);
	// As interseções tendíneas não formam fileiras idênticas. A
	// variação entre os lados desaparece antes de cruzar a linha alba.
	float offset = skin_phase - .5;
	float shift = sin(57.1 * skin_phase) * .080 * clamp(tp.z * 5.,-1.,1.);
	float spread = .18*offset;
	float top = spot(vec2(z - .391, y - 3.056 - .181 * z + shift - spread),vec2(.397,.363));
	float middle = spot(vec2(z - .371 + .38*spread, y - 2.544 + .075 * z - .6*shift),vec2(.368,.331));
	float bottom = spot(vec2(z - .342, y - 1.948 + .129 * z - shift + spread),vec2(.324,.421));
	float row = (.033 + .028 * offset) * top + .034 * middle + (.016 - .021 * offset) * bottom;
	h += (.027 * belly + row - .015 * seam - .012 * oblique) * regional.x * (1. - .56 * lash_k);
	// A escápula se afasta da coluna e gira para cima ao projetar a
	// guarda. Lado oposto continua livre para recolher o cotovelo.
	float blade = z - .74 - .231*squeeze - .16*(y - 4.51);
	float back = spot(vec2(blade,y - 4.54 - .24 * z - .106*squeeze),vec2(.51,.539));
	float border = spot(vec2(blade+.39,y-4.52-.28*z),vec2(.118,.505));
	float ridge = spot(vec2(blade,y-4.842-.22*z-.154*squeeze),vec2(.51,.164));
	float lat = spot(vec2(z - 1.047,y - 2.746 - .91 * z),vec2(.404,.816));
	return front * h + (.006+.011*squeeze) * ribs * sin(13.8 * (y + .603 * p.x - .096*squeeze))
		+ (.031 * back + .072 * lat + .017 * ridge - .012 * border) * (1. - smoothstep(-.64,.22,p.x));
}

float muscle_height(vec3 rest, vec2 limb) {
	vec3 p = vec3(rest.xy,abs(rest.z));
	vec2 bend = rest.z > 0. ? contraction.xz : contraction.yw;
	float h = .0;
	if (limb.x > .0) h += limb.x * arm_height(p,bend.x);
	if (limb.y > .0) h += limb.y * leg_height(p,bend.y);
	if (limb.x + limb.y < 1.) h += (1. - limb.x - limb.y) * trunk_height(p);
	return h;
}

void fragment() {
	// Pele que o calção sempre cobre: sem ela, o quadril dobrado não atravessa o pano.
	if (trunks.x > trunks.y && COLOR.r < .5 && tp.y < trunks.x - .03 && tp.y > trunks.y + .5) discard;
	vec4 rel = texture(relief, UV);
	vec3 det = texture(detail, UV).rgb * 2.;
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.015, .068, px);
	float face = smoothstep(6.0, 6.35, tp.y) * smoothstep(.55, .95, tp.x);
	float ear = COLOR.b;
	// A foto da pele traz a sombra da órbita e o tom amarelado da barba feita. O rosto fica com a
	// textura e perde esse desenho, porque a luz e a ficha do atleta já fazem os dois.
	// O atlas fotográfico carrega manchas vermelhas fixas na frente das
	// canelas e nas patelas. Aqui entram só seus poros e a luminância local.
	// Lesões são compostas depois e continuam seguindo o histórico da luta.
	float lower = COLOR.g * (1. - smoothstep(-3.21, -2.14, tp.y));
	float local_l = dot(det, vec3(.28,.57,.15));
	det = mix(det, vec3(1. + .74 * (local_l - 1.)), lower);
	float det_l = dot(det, vec3(.33));
	float socket = face * spot(vec2(abs(tp.z) - .31, tp.y - 7.27), vec2(.34, .27));
	det = mix(det, vec3(det_l) * vec3(1.03, .99, .97), face * .78);
	det = mix(det, vec3(1.), clamp(socket * .70 + face * .25 + lash_k * .75 * smoothstep(7.05, 6.75, tp.y) * smoothstep(.45, .75, tp.x) * step(5.9, tp.y), 0., .92));
	// O tom medido na foto já é o da pele: a textura do corpo entra só com o relevo dela.
	det = mix(det, vec3(dot(det, vec3(.3, .55, .15))) * vec3(1.03, .99, .97), scanned * .72 * (1. - ear));
	vec3 base = tone.rgb * det;
	float lum = dot(tone.rgb, vec3(.3, .6, .1));
	// Em Compatibility, source_color já chega em sRGB. A régua de tons
	// é linear nos outros renderizadores. Classificar cada pele uma vez.
	float light_skin = OUTPUT_IS_SRGB ? smoothstep(.235, .652, lum) : smoothstep(.06, .38, lum);

	// Variação larga de cor: sangue nas extremidades e no rosto, mais oliva no tronco.
	// Variação em centímetros presa ao molde, sem contaminar o mapa escaneado.
	float blot = hn(tp * 2.1 + skin_phase * 21.) * .67 + hn(tp * 5.3 + skin_phase * 59.) * .33 - .5;
	float arm_end = COLOR.r * smoothstep(3.58, 4.56, abs(tp.z));
	float foot_end = lower * (1. - smoothstep(-7.78,-6.84,tp.y));
	float tips = max(arm_end, foot_end);
	float exposed = max(face, .51 * COLOR.r + .32 * lower);
	float tint = skin_phase - .5;
	base *= 1. + vec3(.103,.049,.034) * blot + vec3(.013,-.018,-.029) * exposed;
	base *= 1. + tips * vec3(.028,.049,.060) + vec3(.036,.003,-.054) * tint * (1. - scanned);
	float rosy = face * (spot(vec2(abs(tp.z) - .46, tp.y - 7.0), vec2(.26, .2)) * .55 + spot(vec2(tp.z, tp.y - 7.0), vec2(.16, .13)) * .5) + ear * .5;
	base *= mix(vec3(1.), vec3(1.07, .90, .88), rosy * light_skin);
	// Poros e pequenas pintas
	float pore = hn(tp * 46. + skin_phase*51.) * .58 + hn(tp * 93.) * .42 - .5;
	// O mapa fino varia com a região e a semente do atleta. Um poro
	// menor que o pixel perde contraste para não piscar na transmissão.
	float fine_k = near * (1. - smoothstep(.004, .022, px));
	float fibers = (pore * .64 + .36 * (hn(tp * vec3(61.,99.,77.) + skin_phase * 140.) - .5));
	// Manchas discretas de pigmentação continuam visíveis entre o poro
	// e a escala do músculo. Sobre um scan preservamos o tom da foto.
	float pigment = hn(tp * vec3(12., 9., 12.) + skin_phase * 79.) - .5;
	float grain = 1. - smoothstep(.025, .112, px);
	base *= 1. + (.106 * fibers * fine_k + .052 * pigment * grain) * (1. - .65 * scanned * face);
	float sun = face * (1. - socket) * (1. - .79 * smoothstep(7.36,7.88,tp.y));
	float freckle = smoothstep(.68,.86,hn(tp*36. + skin_phase*130.)) * fine_k;
	float sunspots = sun + (.14 + .64*exposed) * (1. - face) * smoothstep(24.,47.,body_look.w);
	base *= 1. - vec3(.081,.14,.152) * sunspots * freckle * (.45 + .55 * light_skin);
	// A pele das orelhas e das maçãs mantém um leve calor à contraluz.
	base *= 1. + vec3(.038,-.023,-.029) * (rosy + ear) * (.6 + blot*.6);
	float mole = hh(floor(tp * 5.) + skin_phase * 91.);
	vec3 mc = (fract(tp * 5.) - .5 - .3 * vec3(fract(mole * 71.), fract(mole * 37.), 0.));
	base *= 1. - .38 * step(.975, mole) * (1. - smoothstep(.03, .10, length(mc))) * light_skin;

	// Lábios: o tom da própria pele puxado para o rosa, mais fechado no canto e na linha da boca.
	vec2 lq = vec2(tp.z / .245, (tp.y - 6.605) / (tp.y > 6.605 ? .094 + .022 * smoothstep(.0, .05, abs(tp.z)) : .125));
	float mouth = face * step(1.15, tp.x) * (1. - smoothstep(.72, 1.08, length(lq)));
	vec3 lip_tone = tone.rgb * mix(vec3(.76, .54, .55), vec3(.92, .55, .57), light_skin) * mix(vec3(1.), lip_look.rgb, lip_look.a);
	base = mix(base, lip_tone * (.92 + .16 * hn(tp * vec3(20., 14., 70.))) * mix(.75, 1.05, det_l), mouth * .8);

	// Pele escaneada: já traz sobrancelha, lábio, barba rala e marcas. O resto do rosto segue o mesmo tom.
	float scan = 0.;
	if (scanned > .0 && tp.y > 5.9 && tp.x > .5) {
		vec4 map = texture(face_map, face_uv(tp));
		scan = map.a * scanned;
		// Junto do cabelo a foto traz pontas de fio e o mapa acaba: a testa logo abaixo continua até a raiz.
		if (tp.y > 7.68 && hair_c.z > .0) {
			float brink = smoothstep(-.135, -.06, hair_edge(tp)) * smoothstep(7.68, 7.84, tp.y);
			vec4 below = textureLod(face_map, face_uv(vec3(tp.x, min(tp.y - .16, 7.86), tp.z)), 3.);
			map.rgb = mix(map.rgb, below.rgb, brink * step(.4, below.a));
			scan = mix(scan, max(scan, smoothstep(.4, .9, below.a) * scanned), brink);
		}
		map.rgb *= scan_gain;
		// A foto traz a sombra da luz do estúdio na órbita. A cor fica, a sombra é a da arena.
		float socket_k = spot(vec2(abs(tp.z) - .31, tp.y - 7.25), vec2(.30, .17)) * smoothstep(7.43, 7.35, tp.y);
		map.rgb *= mix(1., clamp(lum * .66 / max(dot(map.rgb, vec3(.3, .6, .1)), .004), 1., 2.), clamp(socket_k * 1.5, 0., 1.));
		// O mapa traz a mancha; o fio da sobrancelha e da barba curta nasce aqui, na nitidez da tela.
		float ink_k = smoothstep(.30, .75, 1. - dot(map.rgb, vec3(.3, .6, .1)) / max(lum, .01));
		float brow_z = smoothstep(7.34, 7.42, tp.y) * smoothstep(7.78, 7.66, tp.y);
		float hairs = mix(hn(tp * vec3(150., 70., 150.)), hn(vec3(abs(tp.z) * 26. - tp.y * 95., tp.y * 24., 5.)), brow_z);
		float beardy = smoothstep(6.95, 6.85, tp.y) * (1. - mouth);
		base = mix(base, map.rgb * (1. + .10 * pore * near) * (1. + ink_k * max(brow_z, beardy) * near * (hairs - .5) * 1.3 * (1. - .8 * fine_map)), scan);
	}

	// Relevo: músculo e veia do molde, com a força da definição do atleta.
	// A cabeça mantém a normal original. No corpo o recorte muscular
	// desaparece sob a camada de gordura, sem piso de definição.
	float body_mask = 1. - smoothstep(5.84,6.26,tp.y);
	float trunk = mix(regional.y,mix(regional.x,1.,smoothstep(2.92,3.84,tp.y)),smoothstep(-.45,.55,tp.x));
	float local_cut = dot(COLOR.rg,regional.zw) + max(0.,1.-COLOR.r-COLOR.g)*trunk;
	float amount = clamp(local_cut * body_look.x,0.,1.);
	float detail_gain = mix(.70,.93 * amount,body_mask);
	vec2 bump = (rel.rg - .502) * 2. * detail_gain;
	// Os dois lados da textura se encontram sobre a linha alba. Atenua
	// a normal tangente ali para não acender apenas metade do abdome.
	float middle = (1. - smoothstep(.02, .22, abs(tp.z))) * (1. - smoothstep(4.62, 5.46, tp.y));
	bump *= 1. - .76 * middle;
	// Esterno, parte inferior do peito e abdome não têm a mesma
	// espessura de tecido subcutâneo. A textura segue a ficha do atleta.
	float torso = (1. - COLOR.r) * (1. - COLOR.g) * smoothstep(.31,.99,tp.x);
	float core = torso * spot(vec2(tp.z,tp.y - 2.59), vec2(1.32,1.03));
	float pec = torso * spot(vec2(abs(tp.z) - .88,tp.y - 3.84),vec2(.751,.601));
	float diffusion = clamp(.74 * pec + padding * (1.22 * core + .30 * pec) + .27 * core * lash_k,0.,.941);
	// O atlas de normais desenha a mesma clavícula e os mesmos gomos
	// que a altura anatômica. Deixar o relevo móvel dominar no primeiro plano.
	float chest_line = torso * smoothstep(4.8,5.2,tp.y);
	float ribs = (1. - COLOR.r) * spot(vec2(abs(tp.z)-1.26,tp.y-3.73),vec2(.65,1.19));
	float shoulder_blade = (1. - COLOR.r) * (1. - smoothstep(-.47,.03,tp.x))
		* spot(vec2(abs(tp.z)-.98,tp.y-4.66),vec2(.84,.92));
	// As normais e os campos de altura guardam informação comum.
	// Filtrar uma só vez os planos já presentes na malha em repouso.
	float fold = clamp(.61 * pec + .34 * core + .46 * ribs + .52 * shoulder_blade,0.,.88);
	bump *= (1. - diffusion) * (1. - fold) * (1. - .43*chest_line);
	// O alfa mede a altura da veia. Limitar aos tecidos superficiais
	// evita realçar também o preenchimento fora das ilhas de UV.
	float vessel_zone = max(COLOR.r * smoothstep(2.48,3.15,abs(tp.z)), .36*foot_end);
	float vein = rel.a * body_look.y * vessel_zone * (1. - smoothstep(.035,.11,px));
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec2 dux = dFdx(UV);
	vec2 duy = dFdy(UV);
	vec3 n = NORMAL;
	vec3 p2 = cross(dpy, n);
	vec3 p1 = cross(n, dpx);
	vec3 T = p2 * dux.x + p1 * duy.x;
	vec3 B = p2 * dux.y + p1 * duy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	if (UV.x < 1.) {
		n = normalize(n + (T * bump.x + B * bump.y) * inv);
	}
	// O relevo gira junto com a pele. A derivada em espaço da câmera
	// preserva o lado iluminado ao trocar a guarda ou esticar o braço.
	// A altura em dm vem de três geometrias já filtradas em 3D antes
	// da abertura das ilhas de UV. A flexão continua seguindo cada junta.
	vec3 profiles_dm = (texture(profiles,UV).rgb * 255. - 128.) / 1400.;
	float mask = smoothstep(-7.35,-6.78,tp.y) * body_mask;
	float height = mask * dot(profiles_dm,relief_weights) * (.42 + 1.05 * amount * amount) * (1. - fold) * (1. - core * max(.33, padding));
	if (fine_skin && !shoes && tp.y > -7.35 && tp.y < 6.28) {
		float amplitude = 1.63 * amount / (.54 + amount) * (1. + .75 * amount);
		// A inclinação desta superfície também muda quando o volume sobe.
		height += (muscle_height(tp,COLOR.rg) * amplitude + displacement * (1. - .45*padding)) * mask;
	}
	vec2 cervical = neck_planes(tp);
	// O horizonte da pele é medido na malha do próprio atleta.
	// Um sulco no lóbulo ou debaixo da pálpebra bloqueia mais o reflexo
	// do que a luz difusa espalhada pelo tecido logo abaixo da epiderme.
	float cavity = COLOR.a * (1. - .53 * face - .22 * scanned * face) * (1. - .42 * padding * body_mask);
	covered_sky = min(.87, cervical.y + cavity * .69);
	height += cervical.x * .82;
	// A pressão já deslocou a malha. A derivada da mesma depressão
	// inclina as normais para que o reflexo acompanhe a luva ou canela.
	// Aplicar antes do sangue e da tinta, inclusive na qualidade mínima.
	float imprint = pressure_depth;
	if (fine_skin && abs(pressure_at.w) + abs(tissue_wave.z) + abs(deep_wave.x) > .0001) {
		float covered = bust_cover * smoothstep(.29, .82, tp.x) * (1. - COLOR.r)
			* smoothstep(3.02, 3.37, tp.y) * (1. - smoothstep(4.17, 4.49, tp.y));
		imprint = pressure_profile(tp,COLOR.rg,covered);
	}
	height += imprint;
	float pressed = smoothstep(.002,.074,-imprint);
	base = mix(base,vec3(dot(base,vec3(.31,.59,.10))),.23*pressed);
	base *= 1. + .094*pressed;
	float det_pos = dot(dpx,p2);
	vec3 grad = (p2 * dFdx(height) + p1 * dFdy(height)) * dm * sign(det_pos) / max(abs(det_pos),1e-9);
	n = normalize(n - grad * inversesqrt(1. + 4. * dot(grad,grad)));
	// A normal faz o volume. Só as depressões retêm a oclusão.
	base *= 1. + clamp(height * (1.40 + .9 * amount * body_mask),-.20,.034);
	vec3 smooth_n = n;
	// A camada vascular recebe luz através da epiderme e dos poros.
	// Manter os planos do rosto, a flexão e a marca de pressão na
	// normal profunda sem aplicar a textura de superfície duas vezes.
	dermis = normalize(mix(n, NORMAL, (.31 + .40 * fold + .11 * padding) * (1. - pressed)));
	if (fine_skin && near > .01) {
		// A veia do antebraço e do bíceps tem volume: sobe da pele e pega a luz de lado.
		float h = fibers * fine_k * .28 * mix(1., 1.18 - .48 * lash_k, face) + hn(tp * 24.) * .18 + vein * .78;
		vec3 g = (p2 * dFdx(h) + p1 * dFdy(h)) / max(abs(dot(dpx, p2)), 1e-9);
		n = normalize(n - g * mix(.0065, .0036, face) * dm * near * sign(dot(dpx, p2)));
	}
	float ao = rel.b;
	ao = mix(ao, 1., .55 * socket + .25 * face);
	// O sulco entre os músculos fecha mais em quem é definido: é ele que desenha o corpo visto de longe.
	float groove = (1. - pow(ao, 1. + .79 * body_look.x)) * mix(1.,amount,body_mask);
	// A dobra do relevo virada para baixo recebe menos luz do teto: peitoral, costela e gomo do abdome.
	groove = max(groove, amount * .72 * smoothstep(.05, .5, bump.y) * step(UV.x, .999) * (1. - face));
	ao = 1. - groove * (1. - diffusion) * (1. - .68*fold);
	base *= mix(vec3(1.), mix(vec3(.82, .74, .71), vec3(1.), ao), .85);
	// O grande peitoral e o reto do abdome cobrem o sulco logo abaixo.
	// A linha segue a subida do braço e a gordura filtra sua borda.
	if (torso > .0 && tp.y > 1.22 && tp.y < 4.55) {
		float side = abs(tp.z);
		float lift = smoothstep(.28,1.45,side) * (tp.z > .0 ? press.x : press.y);
		float arc = tp.y - 3.493 - .366 * (side - .596) * (side - .596) - .218 * lift;
		float fold_k = spot(vec2(side - .71,arc),vec2(.64,.207 + .107*padding));
		float cleft = spot(vec2(side,tp.y - 3.91),vec2(.14,.376));
		float border = spot(vec2(side-.748-.095*(tp.y-2.63),tp.y-2.68),vec2(.185,.685));
		float muscle = (.18 + .82*amount) * torso * (1. - .85*padding);
		float center = spot(vec2(tp.z,tp.y-2.78),vec2(.103,.719));
		float pocket = ((.27*fold_k + .155*cleft)*(1.-lash_k) + .175*border + .125*center) * muscle * (1. + .45*amount);
		base *= 1. - vec3(.87,1.,1.036) * pocket;
		covered_sky += pocket;
	}
	base *= 1. - vein * vec3(.106, .051, .029) * mix(.57, 1., light_skin);
	// Pele não tem uma cor só. Joelho, cotovelo e nó dos dedos são mais escuros e ásperos; palma e sola, mais claras.
	float knee = COLOR.g * spot(vec2(tp.x - .55, tp.y + 3.65), vec2(.62, .58));
	vec3 el = vec3(tp.x, tp.y, abs(tp.z)) - vec3(-.12, 3.49, 3.13);
	float elbow = COLOR.r * exp2(-3.2 * dot(el, el));
	float worn = clamp(.78 * knee + .9 * elbow, 0., 1.);
	base *= 1. - worn * (.068 + .041 * skin_phase + .033 * blot);
	float sole = lower * (1. - smoothstep(-8.16,-7.97,tp.y));
	base = mix(base, sqrt(max(base,vec3(0.))) * vec3(.98,.87,.82), .29 * sole);
	// Esforço: com o suor e o cansaço o sangue sobe para o rosto, o pescoço, os ombros e o alto do peito.
	float heat = clamp(.55 * wet.x + .6 * expression.w, 0., 1.);
	float flush_zone = smoothstep(4.2, 5.6, tp.y) * (1. - .5 * smoothstep(7.5, 8.2, tp.y)) * (1. - COLOR.g) * mix(1., .55, COLOR.r);
	// Rubor localizado sobre o esterno e nos músculos em esforço.
	// A coloração se desfaz junto com o esforço, antes de sobrepor lesões.
	vec2 working = tp.z > .0 ? contraction.xz : contraction.yw;
	float pump = dot(COLOR.rg,working) + pec * (tp.z > .0 ? press.x : press.y);
	float perfusion = (.36*pec + .21*shoulder_blade + .49*flush_zone + .37*pump)
		* (.37 + .63*heat) * (.64 + .49*blot + .32*pigment*grain);
	base *= 1. + vec3(.097,-.039,-.047) * perfusion * (1. - scanned*face);
	base *= mix(vec3(1.), vec3(1.07, .90, .88), heat * flush_zone * (.25 + .75 * light_skin) * (.6 + .5 * blot));
	// Pele clara não é de cera: o sangue aparece em manchas largas no peito, no pescoço, nos ombros e nas juntas.
	if (!shoes) base *= mix(vec3(1.), vec3(1.0, .885, .855), light_skin * clamp(.26 + .42 * flush_zone * blot + .40 * worn, 0., .8));
	// A proximidade do cós e das bordas do top reduz a luz difusa.
	if (trunks.x > trunks.y && !shoes && COLOR.r < .5) {
		float belt = 1. - smoothstep(.018,.193,abs(tp.y - trunks.x));
		float band = 1. - smoothstep(.014,.135,abs(tp.y - 3.053));
		base *= 1. - (.183 * belt + .127 * band * lash_k) * (1. - COLOR.r);
	}
	// A cor da ficha vem de retrato de estúdio, mais viva que a pele de verdade. Sob a luz quente da
	// arena ela virava laranja na sombra; aqui volta para o tom medido em pele (azul em um terço do vermelho).
	// A luz que atravessa o tecido perde azul mais depressa. Reservar
	// margem nos fototipos claros para reflexo sem descolorir a pele.
	base *= 1. - vec3(.79,.95,1.) * cervical.y;
	base *= 1. - vec3(.267,.335,.362) * cavity;
	// O ponto de branco do estúdio deixa pouca margem no ombro ao
	// receber a luz lateral. Preservar o cromatismo sob o refletor.
	base *= 1. - .071 * light_skin * (1. - .89 * scan);
	base *= 1. - vec3(.054,.093,.108) * light_skin * (1.-scan);
	float skin_l = dot(base, vec3(.30, .59, .11));
	// Segurar o reflexo quente da arena em pele de baixa luminância.
	// A cor original da foto continua com a resposta da calibração.
	float saturation = mix(mix(.71,.92,light_skin), mix(.76,.92,light_skin), scanned);
	base = mix(vec3(skin_l), base, saturation);
	base = max(base, vec3(0., 0., base.r * mix(.24, .30, light_skin)));

	// Tatuagem: o pigmento fica sob a pele, um pouco azulado e nunca preto puro.
	if (inked) {
		vec3 iuv = ink_uv(tp, COLOR.r, COLOR.g);
		if (iuv.z > .5) {
			vec2 gx = dFdx(iuv.xy);
			vec2 gy = dFdy(iuv.xy);
			gx.x -= round(gx.x * 2.) * .5;
			gy.x -= round(gy.x * 2.) * .5;
			vec3 dye = textureGrad(ink_map, iuv.xy, gx, gy).rgb;
			float top = max(dye.r, max(dye.g, dye.b));
			float chroma = top - min(dye.r, min(dye.g, dye.b));
			float k = 1. - dot(dye, vec3(.30, .59, .11));
			// Traço cheio, sombreado que deixa a pele aparecer e o pigmento gasto de alguns anos.
			k *= .90 + .20 * hn(tp * 9.) - .10 * near * abs(pore);
			// Preto e cinza ficam como antes; a tinta colorida guarda a própria cor sob a pele.
			vec3 black = base * vec3(.115, .14, .16) + vec3(.008, .011, .013);
			vec3 tint = pow(dye / max(top, .01), vec3(1.7)) * (.10 + .52 * dot(base, vec3(.30, .59, .11)));
			float vivid = smoothstep(.16, .34, chroma);
			base = mix(base, mix(black, tint, vivid), smoothstep(.05, mix(.92, .52, vivid), k) * .92);
		}
	}

	// Cabelo raspado, raiz do cabelo, barba por fazer e pelo do corpo.
	float hair = hair_cover(tp, ear);
	float beard = beard_cover(tp, ear);
	float grit = hn(tp * vec3(150., 110., 150.));
	float strands = mix(.75, smoothstep(.25, .75, grit), near);
	float comb_line = strands;
	// Folículos curtos na mandíbula. O degradê da linha da barba deve
	// continuar na pele mesmo onde já não há volume de fios.
	float stubble = smoothstep(.54, .85, hn(tp * vec3(122., 53., 127.)));
	float jaw_mask = smoothstep(.48, .84, tp.x) * smoothstep(6.04, 6.32, tp.y)
		* (1. - smoothstep(6.64, 7.02, tp.y + .28 * (.42 - abs(tp.z))));
	float shade = jaw_mask * (1. - mouth) * (1. - lash_k) * (1. - scan) * step(.01, beard_c.x);
	base = mix(base, base * vec3(.68, .79, .83), (.18 + .42 * stubble * near) * shade);
	if (tie.w > .0 && hair > .0) {
		vec2 t = pulled(tp);
		comb_line = mix(strands, .45 + .55 * hn(vec3(cos(t.x) * 34., sin(t.x) * 34., t.y * 2.5)), tie.w);
	}
	vec3 hair_root = silver_tint(hair_tint.rgb, silver_ratio(tp, false), comb_line, near);
	vec3 beard_root = silver_tint(beard_tint.rgb, silver_ratio(tp, true), stubble, near);
	base = mix(base, hair_root * .9, clamp(hair * mix(.80, .94, step(.05, hair_a.x)), 0., 1.) * mix(1., comb_line, .45));
	base = mix(base, beard_root * .9, (1. - .8 * scan) * clamp(beard * mix(.61, .91, smoothstep(.01, .09, beard_b.w)), 0., 1.) * mix(1., strands, .29));
	if (body_look.z > .02 && COLOR.r < .5) {
		float chest = spot(vec2(tp.z, tp.y - 4.35), vec2(1.0, .75)) + .75 * spot(vec2(tp.z, tp.y - 2.6), vec2(.16, 1.3));
		chest *= smoothstep(.4, .9, tp.x) * step(tp.y, 5.7) * body_look.z;
		// Fios curtos inclinados na direção de crescimento. As pontas afinam
		// e a linha subpixel se dissolve em pigmento na câmera aberta.
		float f = hn(tp * vec3(8., 6., 8.) + skin_phase * 70.);
		float coverage = smoothstep(.28, .69, f);
		float strands_k = .18;
		if (near > .0 && chest > .01) {
			vec2 patch = vec2(tp.z * 15., tp.y * 8.) + vec2(f*1.42,skin_phase*42.);
			float id = hh(vec3(floor(patch),skin_phase));
			vec2 uv = fract(patch) - .5;
			float slant = .55*clamp(tp.z*2.6,-1.,1.) + (id-.5)*.88;
			float dist = abs(uv.x - (.37*id-.19) + uv.y*(slant+.57*uv.y));
			float aa = clamp(px*5.,.012,.34);
			float thread = (1.-smoothstep(.017, .017+aa,dist))*min(1.,.041/aa);
			thread *= 1.-smoothstep(.21, .48, abs(uv.y));
			strands_k = mix(.18,.076 + .96*thread, near);
		}
		base = mix(base, hair_tint.rgb, clamp(chest * coverage * strands_k, 0., .83));
	}

	// Pelos e detalhes da pele no mesmo referencial dos marcos de HumanFit.
	vec3 q = (tp - vec3(.7, 7.283, 0.)) * .5;
	vec2 eye = vec2(abs(tp.z) - .31, tp.y - 7.283);
	if (q.x > .2 && abs(q.y - .11 - brow_drop) < .1 && abs(q.z) < .33) {
		float cut = tp.z > 0. ? brow_trim.y : brow_trim.z;
		vec3 arch = brow_strokes(base, tp, brow_style, brow_drop, brow_tint.rgb, cut, near, skin_phase);
		base = mix(arch, base, .85 * scan);
	}
	if (tp.x > 1.13 && tp.y > 6.27 && tp.y < 7.48) {
		vec3 accent = face_accents(tp, eye, lash_k, beard, near);
		float blush = feature(vec2(abs(tp.z)-.43,tp.y-7.033), vec2(.227,.145));
		blush += .64 * feature(vec2(tp.z,tp.y-6.946), vec2(.151,.100));
		accent *= 1. + vec3(.12,-.17,-.13) * blush * (complexion.y - .41) * (1. - beard);
		base *= mix(vec3(1.), accent, (1. - scan) * smoothstep(1.13, 1.26, tp.x));
	}

	// Dobras presas à expressão, à idade e ao lado que recebeu o impacto.
	// Não há relógio do shader. A pausa congela as expressões no replay.
	float wrinkle = 0.;
	if (face > .01 && tp.y > 6.26) {
		float effort = clamp(.6 * expression.x + .85 * expression.y, 0., 1.);
		float maturity = smoothstep(21., 46., body_look.w);
		float temple = abs(tp.z);
		float pinched = abs(temple - .085 - .17 * (tp.y - 7.53));
		float pinch = (1. - smoothstep(.001, .021 + px, pinched))
			* spot(vec2(temple - .09, tp.y - 7.55), vec2(.10, .166));
		float brow_fold = sin(65. * (tp.y - .067 * temple * temple) + blot * .62 + skin_phase * 3.);
		float crease = smoothstep(.56, 1., brow_fold) * spot(vec2(tp.z, tp.y - 7.82), vec2(.54, .136));
		float orbit = spot(vec2(eye.x, eye.y + .097 - .67 * eye.x * eye.x), vec2(.17, .042));
		float lid = spot(vec2(eye.x, eye.y - .101 + 1.67 * eye.x * eye.x), vec2(.17, .023));
		float fold_x = .188 + .39 * (6.95 - tp.y) - .48 * pow(abs(6.80 - tp.y), 2.);
		float fold = spot(vec2(temple - fold_x, tp.y - 6.78), vec2(.022 + px * .4, .186));
		float edge = spot(vec2(temple - fold_x - .043, tp.y - 6.78), vec2(.053, .22));
		float lips = spot(vec2(tp.z, tp.y - 6.607 - .014 * cos(tp.z * 22.)), vec2(.223, .017));
		float dimple = spot(vec2(temple - .235, tp.y - 6.592), vec2(.039, .037));
		float wear = (pinch * .21 + crease * .086) * (.27 * maturity + effort) * near;
		wear += (fold * .14 - edge * .042) * (.33 + maturity + .48 * expression.z + .61 * effort);
		wear += .16 * lid + orbit * (.047 + .11 * maturity + .084 * expression.w);
		wear += .31 * lips * (1. - expression.z) + .22 * dimple;
		// A mesma contração altera também a normal. A sombra da
		// dobra acompanha o giro da cabeça em relação à fonte.
		wrinkle = face * near * (1. - beard) * (1. - .71 * scan) * (
			(.68 * crease + 1.19 * pinch) * (.32 * maturity + effort)
			+ (.87 * fold - .48 * edge) * (.46 + maturity + expression.z + .62 * effort)
			+ .64 * lid + orbit * (.57 + .74 * expression.w));
		base *= 1. - vec3(.87, 1., 1.04) * wear * face * (1. - .83 * scan) * (1. - beard);
	}
	// A projeção da arcada, da maçã e do maxilar modula a luz difusa.
	// As distâncias ficam no espaço do molde. Não deslocam o rosto nem
	// concorrem com a pigmentação de uma fotografia já calibrada.
	if (face > .01 && tp.y > 6.22) {
		float side = abs(tp.z);
		float ridge = spot(vec2(eye.x,eye.y-.192-.09*eye.x), vec2(.24,.080));
		float cheek = spot(vec2(side-.462, tp.y-7.005-.28*eye.x), vec2(.226,.126));
		float hollow = spot(vec2(side-.51, tp.y-6.81-.5*eye.x), vec2(.235,.192));
		float smile = spot(vec2(side-.32,tp.y-6.59), vec2(.062,.067));
		float glabella = spot(vec2(tp.z, tp.y-7.52), vec2(.11,.169));
		float lower_lid = spot(vec2(eye.x,eye.y+.080-1.11*eye.x*eye.x), vec2(.149,.024));
		float nose = spot(vec2(tp.z, tp.y-7.112), vec2(.076,.247));
		float depth = ridge*.071 + cheek*.11 + lower_lid*.123 + nose*.081
			- glabella*.045 - hollow*.096 - smile*.093;
		float strength = face*(1.-.91*scan)*(1.-beard);
		// Leve sulco lacrimal inclinado do canto interno à maçã.
		// Fadiga e idade aumentam o contraste abaixo da pálpebra.
		float trough = spot(vec2(eye.x+.036,eye.y+.142+.22*eye.x-.90*eye.x*eye.x),vec2(.193,.052));
		float lid = spot(vec2(eye.x,eye.y-.102+1.41*eye.x*eye.x),vec2(.205,.051));
		float fatigue = .41 + .36 * smoothstep(22.,44.,body_look.w) + .39 * expression.w;
		base *= 1. - strength * (vec3(.091,.13,.148) * lid + vec3(.101,.164,.126)*trough*fatigue);
		covered_sky = min(.91,covered_sky + .23*lid + .16*trough);
		base *= 1. + strength * (depth + cheek * vec3(.031,-.026,-.014) +
			vec3(.014,-.034,-.032) * socket * (.70 + .3*light_skin));
		// Pigmento no vermelhão. No lábio inferior a luz rebate
		// nos pequenos sulcos verticais, abaixo da fenda da boca.
		float lower_lip = (1. - smoothstep(6.54,6.61,tp.y)) * mouth;
		float lines = hn(vec3(tp.z*88.,tp.y*11., skin_phase*37.))-.5;
		base *= 1. + strength * (mouth * vec3(.012,-.015,.032) +
			lower_lip*(vec3(.13,.076,.095)+.15*lines*near));
	}
	// --- Lesões ---
	float bruise = 0.;
	float swell_tint = 0.;
	float stain = 0.;
	float fresh = 0.;
	float congestion = 0.;
	float lid_ridge = 0.;
	float pool = 0.;
	float crease = 0.;
	vec2 incision = vec2(0.);

	// No retrato e antes do primeiro contato, dispensar toda a leitura
	// da órbita e das marcas do corpo. Os valores já vêm com o filtro de lesões.
	if (wet.z + wet.w + swipe.w + dot(face_marks + sites + body_marks, vec4(1.)) > .0) {
		if (tp.y > 6.05) {
			float front = smoothstep(.02, .2, q.x);
			vec2 f2 = vec2(q.z * pose.x, q.y);
			vec2 e2 = f2 - vec2(.154, 0.);
			e2.y -= 1.2 * e2.x * e2.x;
			float orbital = spot(e2 + vec2(-.013, .049), vec2(.142, .098));
			float fold = spot(e2 + vec2(-.018, .081), vec2(.122, .02));
			float brow = spot(e2 - vec2(.027, .096), vec2(.122, .041));
			float cheek = spot(f2 - vec2(.225, -.12), vec2(.148, .08));
			float nose = spot(f2 - vec2(.014, -.12), vec2(.08, .10));
			float lip = spot(f2 - vec2(.073, -.27), vec2(.126, .069));
			bruise = front * ((.73 * orbital + .64 * brow + .4 * fold) * face_marks.x + (.45 * orbital + .3 * fold) * wet.w
				+ cheek * face_marks.y + nose * face_marks.z + lip * face_marks.w);
			// Fenda sob o edema, faixa distendida e pequenas petéquias.
			// O escurecimento por região continua depois do impacto.
			float lid = f2.y + .09 + .016 * wet.w - 2.84 * (f2.x-.175) * (f2.x-.175);
			float puff = wet.w * front;
			float trough = spot(vec2(f2.x-.18,lid+.042),vec2(.106,.014));
			float roof = f2.y - .05 + 2.18 * (f2.x-.175) * (f2.x-.175);
			float upper_lid = spot(vec2(f2.x-.17,roof),vec2(.113,.043));
			float lower_lid = spot(vec2(f2.x-.18,lid),vec2(.112,.035));
			lid_ridge = puff * (.64 * lower_lid + .55 * upper_lid);
			crease = puff * (trough + .62 * spot(vec2(f2.x-.17,roof-.041),vec2(.095,.012)));
			// O sangue sob a pele primeiro marca o ponto do golpe e se
			// espalha abaixo do olho. Usar a maturação gravada por região.
			pool = front * (.61 * face_marks.x + .39 * wet.w) *
				(.72 * orbital + .55 * lower_lid + .85 * upper_lid + .58 * trough);
			bruise += puff * (.36 * trough + .20 * orbital + .16 * cheek + .65 * upper_lid);
			swell_tint = front * orbital * max(face_marks.x, wet.w);
			congestion = front * dot(mature, vec4(orbital + .81 * brow + .52 * trough, cheek, nose, lip));
			if (fine_skin && bruise > .001 && grain > .01) {
				float dots = smoothstep(.69, .875, hn(tp * vec3(36.,53.,42.) + skin_phase));
				bruise *= 1. + grain * (.60 * dots + .31 * pigment);
			}
			// As costuras da luva deixam arcos na pele, sem abrir um
			// segundo corte. O resíduo perde umidade depois do toque.
			if (swipe.w > .001 && tp.x > .76) {
				vec2 offset = vec2(f2.x * 2. - (.87 - .82 * swipe.x), tp.y - (7.208 + swipe.y));
				offset.y -= swipe.z * offset.x + .53 * offset.x * offset.x;
				float mass = smoothstep(.002,.26,swipe.w);
				vec2 uv = offset / (.58 + .42 * mass);
				float drag = spot(uv,vec2(.21,.102)) + .53 * spot(uv + vec2(.039,.103),vec2(.16,.034));
				float gap = .43 + .57 * smoothstep(.27,.73,hn(tp * vec3(21.,46.,19.)));
				float tint = drag * gap * mass * .72;
				stain = max(stain,tint);
				fresh = max(fresh,tint * (1. - smoothstep(1.,16.,swipe_age)));
			}
			if (tp.x > .76 && dot(sites, vec4(1.)) > .0) {
				wound_film(tp, px, skin_phase, pose.x, sites, flow, spill.x, bruise, stain, fresh, incision);
			}
		} else if (COLOR.g > .5) {
			float lead = step(0., tp.z * pose.y);
			// Chutes baixos atingem o vasto lateral acima da patela. No molde,
			// quadril em +0,49 e joelho em -3,69. A mancha acompanha a coxa.
			float thigh = spot(vec2(tp.x - .55, tp.y + 2.48 + .26 * (tp.x - .55)), vec2(.91, 1.03));
			thigh *= smoothstep(-3.64, -3.12, tp.y);
			float calf = spot(vec2(tp.x + .1, tp.y + 5.3), vec2(.7, .95));
			float outer = smoothstep(-.2, .5, (abs(tp.z) - 1.5));
			bruise = lead * (thigh * body_marks.y + calf * body_marks.z) * (.45 + .55 * outer);
		} else if (COLOR.r > .5) {
			bruise = body_marks.w * .6 * spot(vec2(0., tp.y - 3.0), vec2(1., .6));
		} else {
			float x = tp.z * pose.x;
			bruise = body_marks.x * spot(vec2(x - .95, tp.y - 2.75 + .3 * x), vec2(.75, .62)) * smoothstep(-.4, .5, tp.x);
			if (wet.z > .006 && deposit_count == 0) {
				float drag = tp.y - 4.4 - .37 * x + .03 * sin(x * 14.);
				float smear = spot(vec2(x + .6, drag), vec2(.7, .2)) + .6 * spot(vec2(x + .5, drag + .3), vec2(.45, .1))
					+ .8 * spot(vec2(x - .9, tp.y - 4.6 + .49 * x), vec2(.4, .2));
				stain = smoothstep(.19, .84, smear * (.5 + .7 * hn(tp * vec3(6., 17., 6.)))) * smoothstep(.3, .8, tp.x) * smoothstep(.006, .211, wet.z) * .75;
				fresh = .5 * stain;
			}
		}
	}
	// Vergões: a faixa inclinada do punho ou da canela, vermelha no começo e funda depois.
	float fresh_red = 0.;
	float pale = 0.;
	for (int i = 0; i < welt_count; i++) {
		vec4 w = welts[i];
		vec3 d = tp - w.xyz;
		if (dot(d, d) > 1.1) continue;
		float turn = sin(w.y * 9. + w.z * 5.) * .7;
		vec2 along = vec2(length(d.xz) * sign(d.z * w.x - d.x * w.z), d.y);
		along = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * along;
		float ragged = .82 + .5 * hn(tp * 6.5 + w.y);
		float body = spot(along, vec2(.46, .27) * (.75 + .5 * w.w) * ragged);
		float old = welt_age[i] * smoothstep(.2, .6, w.w);
		bruise += body * w.w * (.30 + .62 * old);
		fresh_red = max(fresh_red, body * smoothstep(.03, .4, w.w) * (1. - .75 * old));
		pale = max(pale, spot(along, vec2(.17, .08)) * (1. - min(1., old * 2.2)) * w.w);
		// Pontos de sangue preso sob a pele castigada mais de uma vez.
		bruise += smoothstep(.70, .86, hn(tp * 17. + 3.)) * body * w.w * .6 * near;
	}
	// Gotas que chegam ao pescoço depois de passar pela mandíbula. A mancha
	// de contato no peito é independente do corte no próprio rosto.
	float thin = 0.;
	if (spill.x + spill.w > .01 && COLOR.g < .5 && COLOR.r < .5 && tp.y > -.2 && tp.y < 6.58) {
		float seed_p = skin_phase * 41.;
		float ahead = smoothstep(.18, .54, tp.x);
		float film = 0.;
		if (spill.x > .14) {
			float level = smoothstep(.36, .98, spill.x);
			float stop = 6.31 - 1.38 * level - 4.42 * smoothstep(.0, 1., spill.y);
			float origin = mix(.075, .305, smoothstep(.0, .18, sites.x + sites.y)) * pose.x;
			float x = mix(origin, origin * .55, smoothstep(0., 1., (6.24 - tp.y) * .75));
			x += .034 * sin(tp.y * 6.3 + seed_p) + .012 * sin(tp.y * 16.3 + seed_p);
			float spread = hn(vec3(seed_p, tp.y * 8.1, 4.));
			float w = (.005 + .007 * level) * (.64 + .7 * spread);
			float aa = clamp(.23 * px, .003, .03);
			float above = 1. - smoothstep(6.18, 6.53, tp.y);
			film = film_edge(abs(tp.z - x), w, aa) * smoothstep(stop - .04, stop + .04, tp.y) * above * level;
			float drag = spot(vec2(tp.z - x, tp.y - 5.87), vec2(.20, .43));
			thin = drag * level * smoothstep(.32, .73, hn(tp * vec3(13., 6., 17.) + seed_p)) * ahead;
		}
		float drops = smoothstep(.76, .93, hn(tp * vec3(24., 18., 32.) + seed_p));
		film = max(film, drops * smoothstep(.02, .46, spill.w) * smoothstep(2.9, 4.7, tp.y));
		stain = max(stain, film * ahead);
		fresh = max(fresh, film * ahead * spill_wet * .61);
	}
	// Pontos no molde, presos ao giro do tronco. O núcleo continua úmido
	// depois de secar a borda fina. O filete cresce apenas com volume suficiente.
	if (deposit_count > 0 && COLOR.r < .5 && COLOR.g < .5 && tp.y > .18 && tp.y < 6.03) {
		vec2 radial = normalize(vec2(tp.x - .12, tp.z * .79) + vec2(.00001));
		for (int i = 0; i < deposit_count; i++) {
			vec4 mark = deposits[i];
			if (dot(radial, mark.xz) < .70) continue;
			float h = tp.y - (3.4 + mark.y * 2.10);
			if (abs(h) > 1.55) continue;
			float age = deposit_age[i];
			float mass = sqrt(mark.w);
			// Duas seções da trajetória na pele. A parte seca fica
			// onde estava quando o atleta muda a inclinação do tronco.
			vec4 run = deposit_run[i];
			float x = 1.34 * asin(clamp(dot(radial, vec2(-mark.z,mark.x)), -.999,.999));
			float phase = mark.y * 41. + mark.z;
			vec2 pos = vec2(x + .023 * sin(h * 12. + phase) * min(1.,abs(h)*8.), h);
			vec2 tail = run.zw - run.xy;
			vec2 a = pos - run.xy * clamp(dot(pos,run.xy)/max(.00001,dot(run.xy,run.xy)),0.,1.);
			vec2 b = pos - run.xy - tail * clamp(dot(pos-run.xy,tail)/max(.00001,dot(tail,tail)),0.,1.);
			float fleck = hn(tp*vec3(15.,23.,15.) + 17.*mark.y);
			float radius = (.026 + .163 * mass) * (.73 + .53*fleck);
			vec2 smudge_uv = vec2(x,h + x * (.26 + .21 * sin(phase))) / radius;
			float patch = length(smudge_uv * vec2(.75,1.17));
			// O contato arrasta o sangue transversalmente. Na borda a
			// película rompe em sulcos, sem criar uma segunda lesão.
			float striae = abs(smudge_uv.y + .07 * sin(smudge_uv.x * 4. + phase));
			float fringe = length(vec2(smudge_uv.x * .46, (striae-.73) * 3.4));
			patch = min(patch,fringe + .39 + .12 * sin(phase));
			float trail = min(length(a),length(b)) / ((.012+.17*radius) * (.72 + .58*fleck));
			float bulb = length(pos-run.zw) / (.015+.29*radius);
			float edge = min(patch,min(trail,bulb));
			float core = (1. - smoothstep(.57,1.31,edge)) * smoothstep(.001,.086,mark.w);
			float wetness = 1. - smoothstep(1.,11.+38.*mass,age * (1. + .8*edge));
			fresh = max(fresh,core * wetness);
			stain = max(stain,core * (.79 + .21*wetness));
			thin = max(thin, (1.-smoothstep(1.,1.76,patch))*mass*fleck);
		}
	}
	// O modo reduzido preserva a posição e o relevo da lesão. A
	// saturação de um hematoma não deve parecer um novo sangramento.
	float bruise_level = tp.y > 6.05 ? mix(.35,1.,smoothstep(.3,1.,pose.w)) : 1.;
	float mottled = clamp(bruise_level * (bruise + .27 * congestion) * (.57 + .60 * hn(tp * 7.) + .33 * hn(tp * 18.)), 0., 1.);
	vec3 flush = base * vec3(1.04, .50, .47) + vec3(.012, .001, .003);
	vec3 plum = base * vec3(.49, .31, .40) + vec3(.023, .006, .021);
	float hurt = clamp(pose.w, 0., 1.);
	// Rubor na periferia do edema, sangue subcutâneo mais escuro
	// onde a pressão se concentra. A origem é a marca da simulação.
	float halo = smoothstep(.028,.35,mottled) * (1.-smoothstep(.22,.68,mottled));
	base *= vec3(1.) + halo * vec3(.035,-.13,-.12);
	float deep = smoothstep(.30, 1.04, mottled + .27 * swell_tint);
	vec3 cyanosis = base * vec3(.29, .20, .37) + vec3(.013,.005,.019);
	plum = mix(plum,cyanosis,smoothstep(.1,.87,congestion));
	base = mix(base, mix(flush, plum, deep), .88 * smoothstep(.0, .79, mottled));
	if (pool > .001) {
		float speck = hn(tp * vec3(11.,23.,15.) + skin_phase * 31.);
		float deep_pool = smoothstep(.08,.96,bruise_level * (pool * (.74 + .56 * speck) + .13 * congestion));
		vec3 underlying = tone.rgb * mix(vec3(.47,.25,.37),vec3(.19,.12,.29),
			smoothstep(.06,.81,congestion + .26 * deep_pool));
		base = mix(base,underlying,.65 * deep_pool);
		base *= 1. - .24 * crease;
	}
	base = mix(base, tone.rgb * vec3(1.01,.87,.86), .14 * lid_ridge + .28 * incision.x);
	base = mix(base, base * vec3(1.10, .60, .56) + vec3(.010, 0., 0.), fresh_red * .80 * hurt);
	base = mix(base, tone.rgb * 1.12, pale * .35 * hurt);
	base *= mix(vec3(1.), vec3(1.08, .80, .76), pose.z * .7);

	// --- Suor ---
	float zone = .55 + .45 * smoothstep(-2., 4., tp.y) + .3 * spot(vec2(tp.z, tp.y - 7.75), vec2(.6, .2));
	float damp_k = clamp(wet.x * zone, 0., 1.) * (1. - max(hair, beard) * .78);
	// Passagem larga entre a pele seca e a molhada: com o corte curto o suor virava mancha recortada.
	float film = damp_k * smoothstep(.10, 1.05, hn(tp * vec3(3., 1.6, 3.) + skin_phase * 41.) + damp_k * .55);
	float bead = 0.;
	if (fine_skin && near > .01 && damp_k > .05) {
		vec3 c = tp * vec3(18., 14., 18.);
		vec3 id = floor(c);
		float r = hh(id + 17. + skin_phase);
		vec3 o = fract(c) - vec3(.3 + .4 * fract(r * 17.), .3 + .4 * fract(r * 53.), .3 + .4 * fract(r * 91.));
		// O nascimento da gota é gradual. Filtrar a calota quando a
		// sua largura se aproxima da de um pixel evita cintilações.
		float seed = smoothstep(.0, .17, r - 1. + .81*damp_k);
		float radius = .104 + .088 * fract(r * 39.) + .021 * seed;
		float falloff = min(.12, 6.1 * px);
		bead = seed * (1. - smoothstep(.027,radius + falloff,length(o))) * near;
		// Fios de suor que escorrem da têmpora, do peito e das costas.
		float lane = tp.z * 7. + tp.x * 3. + .5 * sin(tp.y * 3. + tp.z * 5.);
		float r2 = hh(vec3(floor(lane), 3., floor(skin_phase * 91.)));
		float run = fract(tp.y * .28 + wet.y * .5 + r2);
		// Gota na frente de cada trilha. Afinar a cauda e romper
		// o filme nas extremidades, sem saltar quando a fase dá a volta.
		float lateral = abs(fract(lane)-.5);
		float head = length(vec2(lateral*1.7,(run-.592)*8.));
		// As gotas se unem nas cristas sobre o olho e a clavícula.
		// O contorno arredondado produz uma borda estreita à contraluz.
		float crest_bead = spot(vec2(abs(tp.z)-.433,tp.y-7.55), vec2(.46,.153))
			+ spot(vec2(abs(tp.z)-.772,tp.y-5.167),vec2(.71,.249));
		float size = .174 + .118 * crest_bead;
		bead = max(bead,smoothstep(.38,.79,r2) * damp_k * near * (1. - smoothstep(.008,size,head)));
		// O rastro retém um filme fino. Só a frente da gota tem
		// espessura para distorcer a luz como uma lente.
		float tail = smoothstep(.62,.81,r2) * (1. - smoothstep(.012,.122,lateral))
			* smoothstep(.58,.64,run) * (1.-smoothstep(.64,.91,run)) * near;
		film = mix(film, 1., tail * damp_k);
		bead = max(bead, .14 * tail * damp_k);
	}
	n = normalize(mix(n, smooth_n, film * .5));
	{
		vec3 g = (p2 * dFdx(bead) + p1 * dFdy(bead)) / max(abs(dot(dpx, p2)), 1e-9);
		n = normalize(n - g * .006 * dm * sign(dot(dpx, p2)));
	}
	// Sangue fino é transparente e escurece a pele; só o filete grosso cobre.
	base *= exp(-(stain * 1.16 + thin * .66) * vec3(.45, 1.95, 1.65));
	vec3 fluid = mix(vec3(.107, .014, .011), vec3(.39, .009, .015), fresh);
	fluid *= .77 + .21 * pigment + .31 * (1. - stain);
	base = mix(base, fluid, smoothstep(.22, .87, stain) * .95);
	base *= 1. - incision.y * .52;

	float rough = mix(.554, .496, face * smoothstep(1.2, 1.5, tp.x));
	rough += (.022 + .131 * (1. - complexion.x)) * face * (1. - scan);
	// Oleosidade aos pedaços: testa, nariz, ombro e peito brilham; antebraço, canela e a pele gasta ficam foscos.
	float oil = .82 * spot(vec2(tp.z, tp.y - 7.62), vec2(.42, .26)) * face + .7 * smoothstep(4.4, 5.3, tp.y) * (1. - face) * (1. - COLOR.g);
	rough += .09 * (hn(tp * 3.3 + 2.) - .5) + .05 * (hn(tp * 13.) - .5) - .06 * oil + .12 * worn;
	float crest = face * (spot(vec2(tp.z, tp.y - 7.14),vec2(.139,.29))
		+ .62*spot(vec2(abs(tp.z)-.52,tp.y-7.04),vec2(.202,.157)));
	// O filme se rompe em áreas de maior atrito, sem variar com a câmera.
	float film_edge_noise = (hn(tp * vec3(8.,5.,6.) + skin_phase * 35.) - .5)
		* (1. - smoothstep(.12,.24,px));
	// Película irregular sobre os relevos expostos, sem molhar o
	// tecido. As zonas brilhantes ficam fixas no atleta ao girar.
	float shoulder = spot(vec2(abs(tp.z) - 1.931,tp.y - 5.046),vec2(.72,.6));
	float legs = COLOR.g * smoothstep(-7.20,-5.97,tp.y);
	float gloss = clamp(.78 * shoulder + .54 * pec + .46 * core + .32 * COLOR.r + .31 * legs,0.,1.);
	// Mesmo sem água, a camada córnea reflete o painel grande.
	// Varia a largura do reflexo conforme a oleosidade e a textura.
	oil_map = clamp(.62 * gloss + .46 * oil + .63 * crest + .44 * mouth
		+ .25 * face + .23 * blot - .52 * worn, 0., 1.) * (1. - max(beard,hair));
	rough -= .068 * film_edge_noise + gloss * (.041 + .036 * blot);
	rough -= .08 * max(height,0.);
	rough = clamp(rough + .069 * fibers * fine_k - .061 * crest - .09 * mouth, .37, .8);
	// Só o filme que cobre a superfície acende o lóbulo estreito.
	// A pele seca mantém um reflexo largo e fraco, mesmo no deltoide.
	// O suor chega primeiro à testa e ao peito e só depois se
	// espalha pelo tronco. Pausa e reprise usam a umidade da ficha do lance.
	float sheen = clamp(film * (.79 + .28*gloss + .23*oil) * (1. - .61*worn),0.,1.);
	rough = mix(rough, .386, sheen * .90);
	rough += .073*pressed + .09*cavity;
	rough -= .088 * film_edge_noise * damp_k;
	float liquid = max(bead, max(fresh*stain, .52 * lid_ridge * damp_k));
	rough = mix(rough, .25, liquid);
	moisture = max(sheen,liquid) * (1. - max(hair,beard)*.85);
	// A crosta não devolve o brilho do suor. A película nova
	// ainda reflete a luz do teto nas margens do corte.
	rough = mix(rough, .65 - .28 * fresh, incision.y);
	moisture *= 1. - (.83 - .42 * fresh) * incision.y;
	// Menisco do sangue fresco e brilho da gota. Derivadas fora dos ramos
	// de ferimento evitam emendas nas quádruplas de pixels da GPU.
	float liquid_h = (1.07 * fresh * stain + .89 * incision.x - 1.27 * incision.y + 2.04 * lid_ridge - 1.02 * crease) * near - (fine_skin ? wrinkle * .96 : 0.);
	vec3 slope = (p2 * dFdx(liquid_h) + p1 * dFdy(liquid_h)) / max(abs(dot(dpx, p2)), 1e-9);
	n = normalize(n - slope * .0032 * dm * sign(dot(dpx, p2)));
	// Se a curvatura ocupar menos de um pixel, espalhar o reflexo.
	// Evita pontos acesos e apagados na borda da dobra do cotovelo.
	vec3 dn = fwidth(NORMAL);
	rough = sqrt(min(1., rough * rough + min(.104, .39 * dot(dn,dn))));
	rough = mix(rough, .7, max(hair, beard) * .8);
	gore = 1. - max(max(hair, beard) * .85, stain * .76);
	if (shoes) gore = 1.;
	// Luva de exame do árbitro. Os dedos continuam articulados e o
	// limite do material não se desloca quando o antebraço gira.
	if (ref_cuff.z != 0. && abs(tp.z) > 2.95) {
		float at = dot(ref_cuff, vec4(tp.xy,abs(tp.z),1.));
		float glove = smoothstep(-.022,.022,at);
		base = mix(base,vec3(.015,.019,.024) * (1. + .6 * (1. - smoothstep(.04,.07,at))),glove);
		rough = mix(rough,.51,glove);
	}
	NORMAL = n;
	ALBEDO = clamp(base * visibility * (1. - .052 * damp_k), vec3(.003), vec3(.92));
	ROUGHNESS = rough;
	SPECULAR = .30 + .40 * moisture;
	AO = mix(1., ao, .85);
	AO_LIGHT_AFFECT = .5;
}

// Luz que atravessa a pele: o vermelho avança para a sombra antes do verde e do azul.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float deep = dot(dermis, LIGHT);
	// Com o vermelho avançando demais a sombra virava uma faixa laranja de cera: a diferença entre os canais é pequena.
	// Aproxima o painel largo da arena. A curva quadrática só no
	// terminador evita a linha dura que atravessava o nariz e os bíceps.
	vec3 wrap = vec3(.361,.278,.221) * gore + vec3(.047);
	vec3 transport = mix(vec3(ndl),vec3(deep),vec3(.81,.63,.52) * gore);
	vec3 transition = clamp((transport + wrap) / (2. * wrap), 0., 1.);
	vec3 soft = wrap * transition * transition + max(vec3(0.), transport - wrap);
	DIFFUSE_LIGHT += soft * .845 * ATTENUATION * LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// A lona clara devolve a luz dos refletores para cima: ela enche por baixo o queixo, o braço e a
		// coxa com um tom frio, e a sombra da pele deixa de ser só o vermelho que sobra.
		float down = clamp(.5 - .5 * dot(NORMAL, normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz)), 0., 1.);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(.62, .70, .82) * (.23 + .77 * down * down) * .055;
	}
	float nl = clamp(ndl, 0., 1.);
	if (nl > 0.) {
		vec3 h = normalize(VIEW + LIGHT);
		float nh = clamp(dot(NORMAL, h), 0., 1.);
		float vh = clamp(dot(VIEW, h), 0., 1.);
		float nv = max(dot(NORMAL, VIEW), .06);
		float fr = pow(1. - vh, 5.);
		float f0 = mix(.021 + .014 * oil_map,.037,moisture) + .35 * fr;
		vec3 spec = vec3(0.);
		// Dois lóbulos: o brilho largo da pele e o fino da oleosidade e do suor.
		for (int i = 0; i < 2; i++) {
			float r = i == 0 ? max(.425, ROUGHNESS * 1.06) : max(.285, ROUGHNESS * .75);
			float a = r * r;
			float a2 = a * a;
			float d = nh * nh * (a2 - 1.) + 1.;
			float D = a2 / (PI * d * d);
			float k = a * .5;
			float G = 1. / ((nv * (1. - k) + k) * (nl * (1. - k) + k) * 4.);
			spec += D * G * (i == 0 ? .86 : .113 * oil_map + .34 * moisture);
		}
		// A luz que vem por trás recorta a silhueta só no lado exposto.
		// A oclusão entre os atletas também modula esse reflexo.
		float edge = pow(1. - min(nv,1.), 2.28);
		float away = 1. - smoothstep(-.58,.34,dot(VIEW,LIGHT));
		float rim = edge * away * (.053 + .038 * oil_map + .057 * moisture) * gore;
		// Comprime picos isolados no reflexo em vez de estourar um
		// canal inteiro. Gotas preservam o reflexo mais intenso.
		vec3 shine = spec * f0 * nl;
		shine /= 1. + shine * mix(5.3, 2.7, moisture);
		SPECULAR_LIGHT += visibility * (1. - covered_sky) * (shine + rim * sqrt(nl)) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
