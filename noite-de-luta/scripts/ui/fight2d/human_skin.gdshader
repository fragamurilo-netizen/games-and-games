shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "cor_saida.gdshaderinc"
#define SEM_CASCA
#include "human_head.gdshaderinc"

// Pele da luta 3D. CUSTOM0.xyz é a posição do vértice no molde (antes das formas do atleta e da
// pose), então marca, suor, tatuagem e pelo ficam presos ao mesmo ponto do corpo.
// COLOR: r braço, g perna, b orelha, a fração de céu coberta pelas dobras.
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic;
// R, G, B guardam alturas independentes em torno de 128/255.
uniform sampler2D profiles : filter_linear_mipmap, repeat_disable;
uniform vec3 relief_weights : source_color, color_conversion_disabled = vec3(0.);
uniform vec4 regional : source_color, color_conversion_disabled = vec4(1.); // abdome, costas, braços, pernas
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic; // R e G inclinação, B sulco, A veia
const float RELIEF = 1.6327; // inclinação de ±0,80 guardada em ±0,49
uniform sampler2D ink_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float scanned = 0.;
uniform vec2 neck_pose = vec2(0.); // giro lateral e flexão em relação ao tórax
uniform vec3 scan_gain : source_color, color_conversion_disabled = vec3(1.);
uniform float fine_map = 0.; // mapa na nitidez da foto: já traz fio e poro
uniform float pure_map = 0.; // mapa já sem a luz do estúdio (human_likeness.gd): os remendos da foto crua não entram
uniform sampler2D face_fine : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable; // poro, sarda, ruga e fio curto da foto, de frente, pela metade
uniform float crisp = 0.;
uniform vec4 tone : source_color, color_conversion_disabled = vec4(.75, .55, .43, 1.);
uniform vec2 complexion = vec2(1., .72);
uniform vec4 hair_tint : source_color, color_conversion_disabled = vec4(.1, .07, .05, 1.);
uniform vec4 beard_tint : source_color, color_conversion_disabled = vec4(.1, .07, .05, 1.);
uniform vec4 brow_tint : source_color, color_conversion_disabled = vec4(.1, .07, .05, 1.);
uniform vec4 body_look : source_color, color_conversion_disabled = vec4(.5, .3, 0., 28.); // definição, veias, pelos, idade
uniform float glam = 0.; // maquiagem de palco: delineado, sombra, blush e batom
uniform float brow_drop = 0.; // altura medida da sobrancelha
uniform vec4 brow_style : source_color, color_conversion_disabled = vec4(.10, .018, .009, .016);
uniform vec3 brow_trim : source_color, color_conversion_disabled = vec3(0.);
uniform bool inked = false;
uniform float ink_fit = 1.; // 2/3 quando a folha da tatuagem tem também cabeça, mãos e pés embaixo
uniform bool fine_skin = true;
uniform bool shoes = false;
uniform vec4 ref_glove : source_color = vec4(.38, .47, .56, 1.);
uniform vec4 ref_cuff : source_color, color_conversion_disabled = vec4(0.);
uniform float lash_k = 0.;
uniform vec4 lock_root : source_color, color_conversion_disabled = vec4(.05, .04, .03, 1.); // raiz das mechas compridas
uniform float ceiling_lit = 1.; // quanto da luz vem do teto: 1 na arena, menos no estúdio, que ilumina de frente
uniform float bust_cover = 0.;
uniform float coat = 0.; // camisa por cima: o corpo encolhe e não fura o pano
uniform vec4 coat_arm = vec4(2.15, 2.45, 1.0, 1.3); // onde a manga acaba e onde a gola começa, no molde
uniform bool shirted = false; // camiseta de pano: tronco e ombro somem por dentro dela, em vez de só recuar
uniform vec3 shirt_at[3]; // meio do peito e os dois ombros, na pose
uniform vec2 trunks = vec2(0.); // cós e barra do calção no molde: a pele recua embaixo do pano
uniform float dm = .44; // unidades da luta por decímetro do molde
uniform float skin_phase = 0.;
uniform float padding = 0.;
uniform float beard_off = 0.; // a barba clara saiu da foto do rosto: a pele pinta o fio
uniform vec4 flesh : source_color, color_conversion_disabled = vec4(0.); // sombra do couro raspado, coroa sem raiz, sardas e pelo de braço e perna
uniform vec4 lip_look : source_color, color_conversion_disabled = vec4(1., 1., 1., 0.); // batom ou lábio da ficha e a força

uniform vec2 press; // avanço do úmero, por lado
uniform vec2 rib_motion = vec2(0.); // expansão e inclinação lateral da caixa torácica
uniform vec4 mien : source_color, color_conversion_disabled = vec4(0.); // reflexo por lado, mordida e tensão da face
uniform vec2 shoulder_load = vec2(0.); // elevação de cada braço na caixa torácica
uniform vec4 contraction : source_color, color_conversion_disabled = vec4(0.); // flexão dos cotovelos (xy) e joelhos (zw)
uniform vec3 face_dir : source_color, color_conversion_disabled = vec3(0.); // para onde o rosto aponta, no espaço da malha
uniform vec2 lids = vec2(0.); // quanto cada olho está fechado: direito e esquerdo
uniform vec4 expression : source_color, color_conversion_disabled = vec4(0.); // contração, impacto, boca aberta, cansaço
uniform vec4 swipe : source_color, color_conversion_disabled = vec4(0.);
uniform float swipe_age;
uniform vec4 body_marks : source_color, color_conversion_disabled = vec4(0.); // costela, coxa, panturrilha e antebraço
uniform vec4 wet : source_color, color_conversion_disabled = vec4(0.); // suor, fase, sangue de contato, inchaço
uniform vec4 pose : source_color, color_conversion_disabled = vec4(1., 1., 0., 0.); // lado próximo, perna da frente, clarão e peso das lesões
uniform vec4 tissue_stroke : source_color, color_conversion_disabled = vec4(0.); // direção do contato no molde e alongamento da marca
uniform vec4 tissue_wave : source_color, color_conversion_disabled = vec4(0.); // compressão, inverso da largura², amplitude e raio da crista
uniform vec4 pressure_at : source_color, color_conversion_disabled = vec4(0.); // ponto no molde e compressão do golpe
uniform vec4 welts[12]; // vergões: ponto no molde e força
uniform float welt_age[12]; // 0 acabou de levar, 1 hematoma formado
uniform int welt_count = 0;
uniform int deposit_count = 0;
uniform vec4 deposits[6];
uniform float deposit_age[6];
uniform vec4 deposit_run[6];
// Tratamento do corner, de 0 a 1 por lesão (sobrancelha, olho e maçã, nariz, boca): gelo, vaselina e cotonete.
uniform vec4 care_cold : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 care_gel : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 care_press : source_color, color_conversion_disabled = vec4(0.);
uniform vec4 spill : source_color, color_conversion_disabled = vec4(0.); // sangue no pescoço, no peito, no calção e respingos
uniform float spill_wet = 0.;

#include "skin_flow.gdshaderinc"
#include "face_harm.gdshaderinc"
#include "sweat_skin.gdshaderinc"
#include "contact_light.gdshaderinc"
const float GRAO = 2.6;
varying float covered_sky;
varying vec3 tp;
varying float gore;
varying float moisture;
varying float gleam; // água com volume: gota e fio, que refletem a lâmpada como um ponto
varying float coat_k; // película contínua do corpo encharcado
varying float oil_map;
varying float translucency;
varying float ear_edge; // orelha inteira, com as dobras de dentro
varying float scatter;
varying float displacement;
varying float response_dm;
varying float pressure_depth;
varying vec3 dermis;
varying float warm_fill; // lábio e base do nariz: carne fina, que não fica preta na sombra

float spot(vec2 q, vec2 radius) {
	vec2 xy = q / radius;
	return exp2(-1.67 * dot(xy, xy));
}

// Quanto de gelo, de vaselina e de pressão existe neste ponto do rosto.
vec3 care_at(vec3 p) {
	if (dot(care_cold + care_gel + care_press, vec4(1.)) < .002 || p.y < 6.2 || p.x < .55) return vec3(0.);
	vec4 z = p.z * site_side;
	vec4 k = vec4(spot(vec2(z.x - .44, p.y - 7.47 - .10 * (z.x - .44)), vec2(.38, .16)),
		spot(vec2(z.y - .46, p.y - 7.11), vec2(.35, .26)),
		spot(vec2(p.z, p.y - 6.99), vec2(.25, .28)),
		spot(vec2(z.w - .14, p.y - 6.59), vec2(.35, .18)));
	k = smoothstep(vec4(.10), vec4(.60), k);
	return clamp(vec3(dot(k, care_cold), dot(k, care_gel), dot(k, care_press)), 0., 1.);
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

// Na guarda o trapézio sustenta a escápula. Estendendo o golpe, o
// serrátil a traz para a lateral e a tensão deixa o meio das costas.
// A derivada de displacement também alimenta a normal do fragmento.
float girdle(vec3 p, float raised, float reach) {
	float z = abs(p.z);
	float back = 1. - smoothstep(-.41,.41,p.x);
	float height = p.y - 5.56 + .39 * (z - 1.09);
	float trap = spot(vec2(z-1.03,height),vec2(.54,.30));
	float hollow = spot(vec2(z-.83,height+.38),vec2(.37,.23));
	float anchor = z - .75 - .18 * (p.y - 4.67);
	float ridge = spot(vec2(anchor - .32*reach,p.y-4.73-.13*raised),vec2(.36,.63));
	float ribs = spot(vec2(z-1.405,p.y-3.68),vec2(.30,.68));
	float serratus = ribs * (.6 + .4*cos(18. * (p.y + .42*p.x)));
	float cut = smoothstep(.18,.60,z) * (1. - smoothstep(1.59,1.96,z));
	return cut * (.073*raised*trap - .037*raised*hollow + .058*reach*serratus
		+ .069*back*ridge*(raised - .63*reach));
}

// A caixa torácica se abre pelos lados. Quando o tronco inclina,
// as últimas costelas se aproximam da bacia no lado encurtado.
// A borda do peitoral sobe com o braço. O esterno fica ancorado.
float rib_cage(vec3 p, float reach, float raised) {
	float z = abs(p.z);
	float air = rib_motion.x;
	float short_side = max(0.,sign(p.z)*rib_motion.y);
	float front = smoothstep(.04,.73,p.x);
	float push = reach * (.38 + .62 * raised);
	float side = z - 1.22 - .215 * (p.y - 3.14);
	float cage = spot(vec2(side,p.y-3.315),vec2(.46,.715));
	float flank = spot(vec2(side,p.y-2.47+.19*side),vec2(.38,.409));
	float fold = spot(vec2(side,p.y-2.754-.29*side),vec2(.46,.165));
	float edge = p.y - 4.012 - .295*z - .145*push;
	float fan = spot(vec2(z-.93,edge),vec2(.637,.433));
	float root = spot(vec2(z-1.389,edge-.26),vec2(.261,.409));
	float ribs = (.061*air - .037*short_side)*cage
		+ short_side*(.048*flank - .032*fold);
	float chest = push*(.069*fan - .051*root) + .023*air*fan;
	float gate = smoothstep(.13,.37,z) * (1.-smoothstep(1.43,1.81,z))
		* smoothstep(1.61,2.22,p.y) * (1.-smoothstep(4.89,5.42,p.y));
	return gate * ((.76 + .24*front)*ribs + front * chest * (1. - lash_k));
}

// O músculo da mandíbula se contrai ao apertar a mordida. A almofada
// malar se ergue sob a órbita. A borda da boca e os cílios pertencem
// apenas às expressões articuladas do rosto.
float cheek_load(vec3 p) {
	float z = abs(p.z);
	float hit = p.z > 0. ? mien.x : mien.y;
	float chew = spot(vec2(z-.548,p.y-6.647),vec2(.175,.267))
		* spot(vec2(p.x-.856,0.),vec2(.33,1.));
	float lift = spot(vec2(z-.449,p.y-7.02-.28*(z-.46)),vec2(.209,.122));
	float hollow = spot(vec2(z-.452,p.y-6.82-.47*(z-.48)),vec2(.152,.147));
	float clench = max(mien.z,expression.x * (1.-.63*expression.z));
	float weight = clamp(.63*mien.w + .75*hit + .23*expression.y,0.,1.);
	float flare = spot(vec2(z-.139,p.y-6.93),vec2(.087,.063)) * smoothstep(1.28,1.52,p.x);
	float cheek = weight * (.029 * lift - .015 * hollow) * smoothstep(.78,1.14,p.x);
	float guard = smoothstep(6.25,6.49,p.y) * (1.-smoothstep(7.115,7.188,p.y));
	return guard * (cheek + (.034*clench + .016*hit)*chew
		+ .020 * flare * max(expression.z,expression.w)) * smoothstep(.42,.64,p.x);
}

// Altura do inchaço, em decímetros. Pálpebra que fecha, galo na sobrancelha, maçã alta, ponte do
// nariz larga e lábio grosso. A mesma conta levanta a malha e inclina a luz no pixel.
float swell_at(vec3 p) {
	bool right = p.z > 0.;
	vec4 side = right ? puffs[0] : puffs[1];
	vec4 mid = puffs[2];
	float e = right ? eye_puff.x : eye_puff.y;
	float y = p.y;
	float x = abs(p.z);
	float arc = (x-.35) * (x-.35);
	float upper = y - 7.374 + 1.09 * arc;
	float orbital = y - 7.103 - 1.42 * arc + .032 * e;
	float s = e * (.060 * spot(vec2(x-.35,upper), vec2(.208,.079))
		+ .034 * spot(vec2(x-.38,y-7.47),vec2(.235,.072))
		+ .060 * spot(vec2(x-.34,y-7.177),vec2(.225,.095)));
	s += e * e * (.100 * spot(vec2(x-.36,orbital),vec2(.238,.094))
		- .016 * spot(vec2(x-.36,orbital+.113),vec2(.246,.043)));
	// A borda da pálpebra não cresce para fora: quem a move é o fechar do olho. Empurrada pela normal, a de
	// cima e a de baixo se afastavam e o olho inchado virava um buraco.
	float closed = right ? lids.x : lids.y;
	s *= 1. - .94 * (1. - closed) * spot(vec2(x-.31,y-7.275), vec2(.215,.066));
	// Fechada, a pálpebra é o ponto mais cheio: vira uma almofada esticada com um risco no meio.
	s += e * closed * closed * .054 * spot(vec2(x-.31,y-7.300), vec2(.205,.105));
	// Galo: o golpe seco no osso sobe em calombo, sem esperar o olho fechar.
	s += .078 * smoothstep(.06,.85,side.x) * spot(vec2(x-.43,y-7.60),vec2(.165,.115));
	s += side.z * (.098 * spot(vec2(x-.50,y-7.03), vec2(.215,.150)) + .032 * spot(vec2(x-.56,y-6.80), vec2(.21,.17)));
	s += .085 * side.w * spot(vec2(x-.57,y-6.64), vec2(.20,.24));
	s *= smoothstep(.0, .09, x);
	s += .092 * smoothstep(.05,.80,mid.x) * spot(vec2(p.z - .10 * sign(nose_now.x + .01),y-7.88), vec2(.215,.145));
	s += mid.y * (.064 * spot(vec2(p.z,y-7.10), vec2(.125,.175)) + .024 * spot(vec2(x-.12,y-7.20), vec2(.10,.09)));
	s += mid.z * (.080 * spot(vec2(p.z-.13*site_side.w,y-6.675), vec2(.150,.066)) + .064 * spot(vec2(p.z-.11*site_side.w,y-6.54), vec2(.150,.062)));
	s += .040 * mid.w * spot(vec2(p.z,y-6.34), vec2(.20,.11));
	// Nariz quebrado: o osso sai do meio. Um lado avança, o outro recua, e a ponte entorta.
	s += nose_now.y * nose_now.x * .125 * clamp(p.z * 9., -1., 1.) * smoothstep(1.18, 1.42, p.x) * spot(vec2(p.z * .8, y - 7.10), vec2(.13, .17));
	return s;
}

// Mesmo campo de esforço na silhueta e no relevo. A luz do refletor
// não pode mudar de direção em cada aresta do braço que encolhe.
float relief_at(vec3 rest_at, vec2 weights, float response) {
	vec2 flex = rest_at.z > 0. ? contraction.xz : contraction.yw;
	float reach = rest_at.z > 0. ? press.x : press.y;
	float load = dot(weights,flex) + max(0.,1. - weights.x - weights.y) * reach * (1. - lash_k);
	float drive = dot(weights, regional.zw) + max(0., 1. - weights.x - weights.y);
	float recruited = response * load;
	if (fine_skin && rest_at.y > -6.88 && rest_at.y < 5.84) {
		recruited += muscle_load(rest_at,weights,flex);
	}
	if (fine_skin && coat == 0. && rest_at.y > 1.61 && rest_at.y < 6.10 && abs(rest_at.z) < 1.96) {
		float raised = rest_at.z > 0. ? shoulder_load.x : shoulder_load.y;
		float exposed = (1. - weights.x) * (1. - bust_cover * (1. - smoothstep(4.86,5.32,rest_at.y))) * (1. - smoothstep(5.76,6.10,rest_at.y));
		if (rest_at.y > 2.33) recruited += exposed * girdle(rest_at, raised, reach);
		if (rest_at.y < 5.42) recruited += exposed * rib_cage(rest_at, reach, raised);
	}
	return recruited * (.36 + .64 * body_look.x) * (1. - .72 * padding) * drive;
}

void vertex() {
	tp = CUSTOM0.xyz;
	// CUSTOM0.w guarda a resposta local em decímetros. O deslocamento
	// acompanha a normal já transformada pelos ossos, inclusive na guarda.
	response_dm = CUSTOM0.w;
	displacement = relief_at(tp, COLOR.rg, response_dm);
	VERTEX += NORMAL * dm * displacement;
	if (coat > 0. && COLOR.g < .5) {
		float neck = length(vec2((tp.x - .12) * (tp.x > .12 ? 1. : 1.3), tp.z));
		// Na frente a gola assenta mais perto do pescoço, e com a cabeça baixa o esterno passava por cima dela.
		if (shirted) neck += .24 * smoothstep(.45, .85, tp.x) * smoothstep(5.35, 5.05, tp.y);
		float under = smoothstep(.2, .8, tp.y) * (tp.y > 4.3 && COLOR.r < .5 ? smoothstep(coat_arm.z, coat_arm.w, neck) : 1.);
		// No braço vale até a manga curta: ombro em 1,68 e cotovelo em 3,13 para o lado.
		under *= COLOR.r > .02 ? 1. - smoothstep(coat_arm.x, coat_arm.y, abs(tp.z)) : 1.;
		// Só até a gola: na cabeça, recuar a pele punha o dente para fora do lábio e o olho no fundo.
		under *= 1. - smoothstep(5.45, 5.85, tp.y);
		// O busto é cheio demais para recuar pela normal: as faces se cruzariam.
		under *= 1. - bust_cover * smoothstep(.2, .6, tp.x) * (1. - COLOR.r) * smoothstep(2.9, 3.3, tp.y) * (1. - smoothstep(4.3, 4.7, tp.y));
		VERTEX -= NORMAL * under * coat * dm;
		// Da barriga para cima ninguém vê a pele embaixo do pano, e um ombro que sobe depressa furava a camiseta. Ela fecha num
		// ponto dentro do corpo; perto da gola e da boca da manga continua inteira.
		if (shirted && tp.y > 3.1 && tp.y < 5.9) {
			if (COLOR.r > .5) {
				if (abs(tp.z) < min(coat_arm.x, 2.72) - .38) VERTEX = tp.z > 0. ? shirt_at[1] : shirt_at[2];
				// Na manga comprida o braço afina por dentro do pano: o cotovelo que dobra não sai pela emenda.
				else if (coat_arm.x > 3.) VERTEX -= NORMAL * .24 * dm * (1. - smoothstep(coat_arm.x - .45, coat_arm.x, abs(tp.z)));
			} else if (tp.y < 4.3 || neck > coat_arm.w - .04) {
				VERTEX = shirt_at[0];
			}
		}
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
		VERTEX -= NORMAL * (under * (shirted ? .215 : .075) + band * .030 + (.030 + .092 * padding) * waist_fit) * dm;
		// O elástico aperta a carne: quando o tronco dobra, a pele que passaria por cima do cós vai para trás dele
		// na linha da câmera. O contorno do corpo na tela não muda, e a borda do cós sai inteira.
		float tuck = smoothstep(trunks.x - .55, trunks.x - .10, tp.y) * (1. - smoothstep(trunks.x + .06, trunks.x + .42, tp.y));
		vec3 eye_at = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.)).xyz;
		VERTEX += normalize(VERTEX - eye_at) * tuck * .19 * dm;
	}
	pressure_depth = pressure_profile(tp,COLOR.rg,top);
	VERTEX += NORMAL * dm * pressure_depth;
	if (tp.x > .62 && tp.y > 6.3 && tp.y < 8.1 && harmed > .001) {
		vec3 way = NORMAL;
		if (dot(face_dir, face_dir) > .5) way = normalize(mix(NORMAL, face_dir, clamp(1.35 * spot(vec2(abs(tp.z) - .31, tp.y - 7.285), vec2(.23, .11)), 0., 1.)));
		VERTEX += way * swell_at(tp) * dm;
	}
	if (fine_skin && tp.y > 6.24 && tp.y < 7.19 && tp.x > .42) {
		VERTEX += NORMAL * dm * cheek_load(tp);
	}
	// A borda interna da pálpebra aponta para dentro da órbita em repouso.
	// Ao descer ela acompanha a curvatura da córnea. Sem a rotação das
	// normais, os triângulos da dobra devolviam um risco de luz branca.
	if (tp.x > .9 && tp.y > 7.08 && tp.y < 7.54) {
		vec2 lid = vec2((abs(tp.z)-.308)/.198, (tp.y-7.309)/.118);
		float fold = 1. - smoothstep(.42, 1.56, dot(lid,lid));
		float closed = smoothstep(.09,.79,tp.z > 0. ? lids.x : lids.y);
		vec3 front = dot(face_dir,face_dir) > .5 ? face_dir : vec3(1.,0.,0.);
		NORMAL = normalize(mix(NORMAL, front, .89 * fold * closed));
	}
	visibility = contact_visibility((MODEL_MATRIX * vec4(VERTEX,1.)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL));
}


// Lugar da tatuagem na folha: tronco, braço ou perna abertos em volta do eixo. Com ink_fit menor que 1 a folha tem
// embaixo a cabeça, a coroa, as mãos e os pés (InkSkin faz as mesmas contas). O z é quanto de tinta aparece.
vec3 ink_uv(vec3 p, float arm, float leg) {
	float s = p.z > 0. ? 1. : -1.;
	float half_side = p.z > 0. ? 0. : .5;
	vec3 q = vec3(p.x, p.y, p.z * s);
	if (ink_fit < 1.) {
		vec3 e = vec3(-1.);
		if (arm > .5) {
			vec3 h = q - vec3(1.756, 2.451, 4.311);
			float along = dot(h, vec3(.7499, -.5860, .3070));
			e = along > 0. ? vec3((along + .05) / 1.9 * .24, .53 + (dot(h, vec3(.6531, .5820, -.4845)) + .65) / 1.4 * .215,
				smoothstep(-.13, -.06, dot(h, vec3(.1052, .5638, .8192)))) : e;
			e.x += .495 + half_side * .51;
		} else if (leg > .5) {
			vec3 h = q - vec3(.42, -7.30, 2.21);
			float along = dot(h, vec3(.871, -.491, 0.));
			e = along > 0. ? vec3((along + .05) / 1.9 * .24, .765 + (h.z + .65) / 1.3 * .215, smoothstep(-.34, -.26, dot(h, vec3(.491, .871, 0.)))) : e;
			e.x += .495 + half_side * .51;
		} else if (p.y > 7.95) {
			vec3 d = normalize(p - vec3(.57, 7.40, 0.));
			e = vec3(vec2(.235, .76) + vec2(d.z, -d.x) / (1. + d.y) * .3485, 1.);
		} else if (p.y > 6.55 || (p.x > .68 && p.y > 5.98) || (p.x < 0. && p.y > 5.5)) {
			e = vec3(atan(p.z * 1.13, p.x - .57) / TAU, .01 + (8.05 - p.y) / 2.6 * .50, 1.);
		}
		if (e.z > -.5) {
			return vec3(e.x, mix(ink_fit, 1., e.y), e.z);
		}
	}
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
		return vec3(ang / TAU * .5 + half_side, mix(.41, .68, (row + .1) / 2.76) * ink_fit, step(row, 2.68));
	}
	if (leg > .5) {
		float k = clamp((.486 - p.y) / 4.18, 0., 1.);
		float low = clamp((-3.694 - p.y) / 3.75, 0., 1.);
		vec2 c = mix(vec2(.123, 1.104), vec2(.32, 1.581), k);
		c = mix(c, vec2(-.01, 2.195), low);
		float ang = atan(q.z - c.y, q.x - c.x);
		float row = (.486 - p.y) / 7.93 * 3.62;
		return vec3(ang / TAU * .5 + half_side, mix(.69, .99, (row + .1) / 3.84) * ink_fit, 1.);
	}
	// Na frente e nas costas a largura é medida em linha reta: pelo ângulo, o peito que avança
	// inclinava o desenho para fora e a âncora virava um rabisco. Nas costelas volta o ângulo.
	float deep = p.x - .15;
	float ang = atan(q.z, deep);
	float even = min(q.z / 1.9, 1.) * .25 * TAU;
	even = deep > 0. ? even : .5 * TAU - even;
	ang = s * mix(ang, even, smoothstep(.12, .55, abs(deep)) * (1. - smoothstep(5.35, 5.6, p.y)));
	// O molde tem o braço aberto; com ele baixo ou em guarda, a pele do peito desce para o lado da axila.
	float sag = .15 * max(0., q.z - .15) * smoothstep(.3, .8, deep) * smoothstep(3.7, 4.2, p.y) * (1. - smoothstep(5.0, 5.3, p.y));
	float row = (p.y - sag - .486) / 5.4 * 2.56;
	return vec3(ang / TAU, mix(.01, .40, (row + .47) / 3.47) * ink_fit, step(p.y, 6.55));
}

// Planos de transição sobre a anatomia do próprio atleta. Altura em
// decímetros no molde aberto. A derivada no espaço da câmera acompanha
// as torções sem costuras, inclusive ao trocar o nível de detalhe.
float landmarks(vec3 p, vec2 mask, float lean, float reach, float close_k) {
	float z = abs(p.z);
	float y = p.y;
	float asym = (skin_phase - .5)*sign(p.z);
	vec4 effort = p.z > 0. ? muscle_l : muscle_r;
	float h = 0.;
	if (mask.x > .001) {
		// A inserção em V do deltoide recua quando o ombro roda.
		// A borda do bíceps encurta com o cotovelo, sem engrossar o osso.
		vec3 d = vec3(p.x-.146,y-5.244,z-1.677);
		float t = dot(d.yz,vec2(-.7698,.6383));
		float s = dot(d.yz,vec2(.6383,.7698));
		float cap = t-.82 + .76*abs(d.x-.08) + .102*reach;
		float end = spot(vec2(cap,d.x),vec2(.122,.51));
		float head = spot(vec2(t-.37,d.x-.145),vec2(.47,.45));
		float side = d.x-.058-.14*(t-1.)-.11*asym;
		float split = spot(vec2(t-1.38+.20*effort.x,side),vec2(.55,.132));
		float belly = spot(vec2(t-1.285+.155*effort.x,side-.33), vec2(.503,.245));
		float loaded = .043*head-.023*end+(.044+.027*effort.x)*belly
			- (.025+.019*max(effort.x,effort.y))*split;
		// O braquiorradial nasce acima do cotovelo e converge para o punho.
		vec3 elbow = vec3(p.x-.132,y-3.493,z-3.129);
		float along = dot(elbow,vec3(.717,-.46,.522));
		float edge = dot(elbow,vec3(.372,.888,.27))+.146*along;
		float radial = spot(vec2(along-.614,edge-.173),vec2(.629,.178));
		float tendon = spot(vec2(along-.98,edge+.048),vec2(.72,.092));
		float grip = p.z > 0. ? distal_load.x : distal_load.y;
		float outer = smoothstep(-.08,.265,dot(elbow,vec3(-.589,0.,.809)));
		h += mask.x * regional.z * ((.036*radial-.019*tendon)*outer*(.54+.54*grip)
			+ loaded*smoothstep(-.05,.35,s)*smoothstep(-.37,-.05,t));
	}
	if (mask.y > .001 && y < -.73) {
		// Os vastos convergem para o tendão acima da patela. O sulco
		// longitudinal termina antes do joelho e reaparece na tíbia.
		float shin = max(0.,-y-3.694);
		float u = z-1.581+.115*(y+3.694)-.049*shin;
		float v = p.x-.32+.047*(y+3.694)+.135*shin;
		float knee = y+3.65;
		float channel = u-.094-.179*knee-.07*asym;
		float quad = spot(vec2(channel+.194,knee-1.288),vec2(.27,.726));
		float ridge = spot(vec2(channel-.161,knee-1.009),vec2(.112,.636));
		float patella = spot(vec2(u,knee),vec2(.256,.282));
		float hollow = spot(vec2(abs(u)-.302,knee+.085),vec2(.108,.339));
		float tibia = spot(vec2(u+.037,knee+1.52),vec2(.126,1.07));
		float shin_edge = spot(vec2(u-.082,knee+1.658),vec2(.076,.904));
		float leg = (.041*quad-.028*ridge)*(.75+.46*effort.z)
			+ .035*patella-.023*hollow+.034*tibia-.014*shin_edge;
		h += mask.y * regional.w * leg*smoothstep(-.032,.33,v);
	}
	float trunk = max(0.,1.-mask.x-mask.y);
	float soft_fold = 0.;
	if (trunk > .001 && coat <= 0. && y > 1.04 && y < 5.72) {
		float front = smoothstep(.23,.91,p.x);
		float brace = p.z > 0. ? core_load.x : core_load.y;
		float center = p.z - .032*sin(2.43*y + skin_phase*5.);
		float row = y-.097*p.z-.116*skin_phase-.071*asym+.079*brace;
		float inset = z-.31-.08*asym;
		float line = spot(vec2(center,y-2.58),vec2(.063,.931));
		float seam = spot(vec2(z-.645-.10*(y-2.51),y-2.66),vec2(.112,.841));
		float rectus = spot(vec2(row-2.34-.08*inset,inset),vec2(.092,.345))
			+ spot(vec2(row-2.98+.19*inset,inset),vec2(.089,.337));
		float abs_wall = spot(vec2(inset,row-2.63),vec2(.333,.825));
		float brace_k = regional.x*(.89+.38*brace);
		h += trunk*front*brace_k*(.032*abs_wall-.027*line-.023*seam-.020*rectus);
		// A borda inferior do peitoral sobe junto com o braço. A linha
		// medial termina na abertura das costelas e não passa sob o top.
		float edge = y-3.71-.191*z*z-.165*reach-.09*asym;
		float shelf = spot(vec2(edge,z-.693),vec2(.132,.623));
		float pec = spot(vec2(edge-.26,z-.759),vec2(.348,.594));
		float sternum = spot(vec2(p.z,y-4.206),vec2(.098,.667));
		h += trunk*front*(1.-bust_cover)*(.038*pec-.026*shelf-.020*sternum);
		// A escápula desliza sobre o grande dorsal na extensão do soco.
		float side = z-1.07-.285*(y-3.61);
		float lat = spot(vec2(side,y-3.45),vec2(.416,1.12));
		float spine = spot(vec2(z,y-3.4),vec2(.126,1.45));
		float back = 1.-smoothstep(-.47,.03,p.x);
		float blade = y-4.56-.44*(z-.94)-.23*reach;
		float pull = spot(vec2(blade,z-.915-.236*reach),vec2(.256,.602));
		float fold = spot(vec2(blade+.345,z-.911-.214*reach),vec2(.172,.445));
		h += trunk*back*regional.y*((.054+.030*reach)*lat-.014*spine+.051*pull-.028*fold);
		// A contração comprime a dobra do flanco. A gordura suaviza o
		// músculo, mas ganha volume na base da caixa torácica.
		float fold_y = y-2.34-.41*(z-1.15)+.16*brace;
		float soft = max(0.,sign(p.z)*rib_motion.y);
		float skin_fold = .049*spot(vec2(fold_y-.232,z-1.127),vec2(.245,.598))
			-.039*spot(vec2(fold_y,z-1.127),vec2(.117,.60));
		soft_fold = trunk*padding*(.24+.62*soft+.35*brace)*skin_fold;
	}
	return (h*lean + soft_fold)*close_k;
}

// Faixa da sobrancelha no mapa do rosto: ele é aberto pelos pontos da face, então ela cai sempre no mesmo lugar.
float brow_band(vec2 uv) {
	float side = abs(uv.x - .5);
	float from = side < .124 ? mix(.380, .373, clamp((side - .039) / .044, 0., 1.)) : mix(.373, .412, clamp((side - .124) / .056, 0., 1.));
	float v = uv.y - from;
	return smoothstep(-.016, -.004, v) * smoothstep(.062, .048, v) * smoothstep(.026, .040, side) * smoothstep(.180, .158, side);
}

void fragment() {
	// Pele que o calção sempre cobre: sem ela, o quadril dobrado não atravessa o pano.
	if (trunks.x > trunks.y && COLOR.r < .5 && tp.y < trunks.x - .03 && tp.y > trunks.y + .5) discard;
	vec4 rel = texture(relief, UV);
	vec3 det = texture(detail, UV).rgb * 2.;
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.015, .068, px);
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 p2 = cross(dpy, NORMAL);
	vec3 p1 = cross(NORMAL, dpx);
	float turn_k = dot(dpx, p2);
	turn_k = abs(turn_k) < 1e-9 ? 1e-9 : turn_k;
	vec3 tp_x = dFdx(tp);
	vec3 tp_y = dFdy(tp);
	float pixel_dm = max(4e-4, sqrt(length(tp_x) * length(tp_y)));
	// Para que lado do molde a pele olha: o plano do triângulo, arredondado pela normal da malha.
	vec3 flat_v = cross(dpx, dpy);
	vec3 mould_n = cross(tp_x, tp_y);
	float facing_k = dot(flat_v, NORMAL) < 0. ? -1. : 1.;
	mould_n *= facing_k * inversesqrt(max(dot(mould_n, mould_n), 1e-20));
	vec3 round_v = NORMAL - flat_v * facing_k * inversesqrt(max(dot(flat_v, flat_v), 1e-20));
	mould_n = normalize(mould_n + (tp_x * dot(round_v, p2) + tp_y * dot(round_v, p1)) / turn_k * dm);
	// O grão da pele: inclinação no molde, altura e mancha. Poro e sulco somem sozinhos com a distância; a casca de
	// laranja e a mancha de um centímetro continuam no plano de luta.
	vec4 hide = vec4(0.);
	float stain = 0.;
	if (fine_skin && px < .16) {
		hide = skin_grain(tp, mould_n, skin_phase, max(0., log2(pixel_dm * float(textureSize(water_map, 0).x) / GRAIN_TILE)), stain);
	}
	// A camada de pigmento e o suor ficam no molde. São maiores
	// que os poros, então continuam legíveis no plano de luta.
	float skin_scale = 1. - smoothstep(.047,.126,px);
	float face = smoothstep(6.0, 6.35, tp.y) * smoothstep(.55, .95, tp.x);
	float ear = COLOR.b;
	// A foto da pele traz a sombra da órbita e o tom amarelado da barba feita. O rosto fica com a
	// textura e perde esse desenho, porque a luz e a ficha do atleta já fazem os dois.
	// O atlas fotográfico carrega manchas vermelhas fixas na frente das
	// canelas e nas patelas. Aqui entram só seus poros e a luminância local.
	// Lesões são compostas depois e continuam seguindo o histórico da luta.
	float lower = COLOR.g * (1. - smoothstep(-3.21, -2.14, tp.y));
	float local_l = dot(det, vec3(.28,.57,.15));
	det = mix(det, vec3(1. + .54 * (local_l - 1.)), lower);
	float det_l = dot(det, vec3(.33));
	float socket = face * spot(vec2(abs(tp.z) - .31, tp.y - 7.27), vec2(.34, .27));
	det = mix(det, vec3(det_l) * vec3(1.03, .99, .97), face * .78);
	// A orelha da textura veio vermelha, quase em carne viva: fica o desenho e um resto do calor.
	det = mix(det, vec3(det_l) * vec3(1.05, .98, .97), ear * .82);
	det = mix(det, vec3(1.), clamp(socket * .70 + face * .25 + lash_k * .75 * smoothstep(7.05, 6.75, tp.y) * smoothstep(.45, .75, tp.x) * step(5.9, tp.y), 0., .92));
	// O tom medido na foto já é o da pele: a textura do corpo entra só com o relevo dela.
	det = mix(det, vec3(dot(det, vec3(.3, .55, .15))) * vec3(1.03, .99, .97), scanned * .72 * (1. - ear));
	vec3 base = tone.rgb * det;
	float lum = dot(tone.rgb, vec3(.3, .6, .1));
	// A cor chega em sRGB nos dois renderizadores (ver cor_saida.gdshaderinc).
	// Classificar cada pele uma vez.
	float light_skin = smoothstep(.235, .652, lum);

	// Variação larga de cor: sangue nas extremidades e no rosto, mais oliva no tronco.
	// Variação em centímetros presa ao molde, sem contaminar o mapa escaneado.
	float blot = hn(tp * 2.1 + skin_phase * 21.) * .67 + hn(tp * 5.3 + skin_phase * 59.) * .33 - .5;
	// Base no corpo todo, como em noite de evento: a pele fica mais lisa e um pouco mais quente.
	blot *= 1. - .70 * glam;
	base *= mix(vec3(1.), vec3(1.07, 1.0, .945), glam);
	float arm_end = COLOR.r * smoothstep(3.58, 4.56, abs(tp.z));
	float foot_end = lower * (1. - smoothstep(-7.78,-6.84,tp.y));
	float tips = max(arm_end, foot_end);
	float exposed = max(face, .51 * COLOR.r + .32 * lower);
	float tint = skin_phase - .5;
	base *= 1. + vec3(.103,.049,.034) * blot + vec3(.013,-.018,-.029) * exposed;
	base *= 1. + tips * vec3(.028,.049,.060) + vec3(.036,.003,-.054) * tint * (1. - scanned);
	float rosy = face * (spot(vec2(abs(tp.z) - .46, tp.y - 7.0), vec2(.26, .2)) * .55 + spot(vec2(tp.z, tp.y - 7.0), vec2(.16, .13)) * .5) + ear * .13;
	base *= mix(vec3(1.), vec3(1.02, .955, .945), rosy * light_skin);
	// Fora do close, os poros saem antes de amostrar os ruídos de
	// frequência alta. O poro mais largo ainda quebra a tinta da tatuagem.
	float pore = 0.;
	float fibers = 0.;
	float freckle = 0.;
	float fine_k = near * (1. - smoothstep(.004, .022, px));
	if (near > 0.) {
		pore = hide.w;
		if (fine_k > 0.) {
			fibers = hide.w;
			freckle = smoothstep(.66,.88,hn(tp*mix(36., 52., flesh.z) + skin_phase*130.) + .16*(hn(tp*7. + skin_phase*19.)-.5)) * fine_k;
		}
	}
	// Manchas discretas de pigmentação continuam visíveis entre o poro
	// e a escala do músculo. Sobre um scan preservamos o tom da foto.
	float grain = 1. - smoothstep(.025, .112, px);
	float pigment = grain > 0. ? hn(tp * vec3(12., 9., 12.) + skin_phase * 79.) - .5 : 0.;
	// A melanina absorve mais o azul. A variação fina não altera
	// o tom médio, inclusive quando a câmera afasta e some o grão.
	float melanin = (pigment * grain * (1. - .6 * glam) + .57 * blot) * (1. - .8 * face * scanned);
	base *= 1. + vec3(.037,.068,.086) * melanin;
	base *= 1. + (.16 * fibers * fine_k + .052 * pigment * grain) * (1. - .65 * scanned * face);
	base *= 1. + vec3(.13, .22, .26) * stain;
	float sun = face * (1. - socket) * (1. - .79 * smoothstep(7.36,7.88,tp.y));
	// Ombro, alto das costas e antebraço pegam sol: é onde o sardento tem mais.
	float tanned = clamp(smoothstep(4.0, 5.2, tp.y) * mix(1., .55, smoothstep(.2, .9, tp.x)) + .8 * COLOR.r, 0., 1.) * (1. - face);
	float sunspots = sun * (1. + 1.6 * flesh.z) + (.14 + .64*exposed) * (1. - face) * smoothstep(24.,47.,body_look.w) + 2.2 * flesh.z * tanned;
	base *= 1. - min(vec3(.081,.14,.152) * sunspots * freckle * (.45 + .55 * light_skin), vec3(.42));
	// A pele das orelhas e das maçãs mantém um leve calor à contraluz.
	base *= 1. + vec3(.010,-.012,-.014) * (rosy + .5 * ear) * (.6 + blot*.6);
	float mole = hh(floor(tp * 5.) + skin_phase * 91.);
	vec3 mc = (fract(tp * 5.) - .5 - .3 * vec3(fract(mole * 71.), fract(mole * 37.), 0.));
	base *= 1. - .38 * step(.975, mole) * (1. - smoothstep(.03, .10, length(mc))) * light_skin;

	vec3 bare = base;
	// Lábios: o tom da própria pele puxado para o rosa, mais fechado no canto e na linha da boca.
	vec2 lq = vec2(tp.z / .245, (tp.y - 6.605) / (tp.y > 6.605 ? .094 + .022 * smoothstep(.0, .05, abs(tp.z)) : .125));
	float mouth = face * step(1.15, tp.x) * (1. - smoothstep(.72, 1.08, length(lq)));
	// Razão entre lábio e pele medida em gente: na pele clara puxa para o rosa, na escura quase só escurece.
	vec3 lip_tone = tone.rgb * mix(vec3(.86, .79, .93), vec3(.79, .62, .71), light_skin) * mix(vec3(1.), lip_look.rgb, lip_look.a);
	if (mouth > 0.) base = mix(base, lip_tone * (.92 + .16 * hn(tp * vec3(20., 14., 70.))) * mix(.75, 1.05, det_l), mouth * .8);

	// Pele escaneada: já traz sobrancelha, lábio, barba rala e marcas. O resto do rosto segue o mesmo tom.
	float scan = 0.;
	float photo_hair = 0.;
	float lid_skin = 0.; // pálpebra que desceu sobre o olho
	float seen_beard = 0.; // barba que a foto mostra, pela sombra dela
	float blurred = 0.; // onde a foto só tem o borrão da barba
	float painted_fur = 0.; // sobrancelha, cílio e barba que já vêm no mapa
	// As derivadas saem de fora do ramo: dentro dele a borda do rosto virava um pontilhado claro no pescoço.
	vec2 fuv = face_uv(tp);
	vec2 fuv_x = dFdx(fuv);
	vec2 fuv_y = dFdy(fuv);
	// O mapa fino é a foto de frente. Cada ponto guarda quanto é mais claro ou escuro que a pele em volta dele.
	vec2 front_uv = vec2(.5 - tp.z / 1.72, (8.26 - tp.y) / 2.24);
	vec2 front_x = dFdx(front_uv);
	vec2 front_y = dFdy(front_uv);
	float tooth_l = 1.;
	float beard = beard_cover(tp, ear);
	if (scanned > .0 && tp.y > 5.9 && tp.x > .3) {
		vec4 map = textureGrad(face_map, fuv, fuv_x, fuv_y);
		scan = map.a * scanned * step(.5, tp.x);
		float seen_l = dot(map.rgb, vec3(.3, .6, .1));
		// Pele vista entre os fios não é fio claro: sem o teto, a raiz virava uma faixa cinza na testa.
		vec3 rooted_c = (map.rgb * min(1., (photo_lit * 1.35 + .03) / max(seen_l, .01)) * root_scale + root_lift) * root_gain;
		vec3 fur = photo_root > .0 ? textureGrad(fur_map, fuv, fuv_x, fuv_y).rgb : vec3(0.);
		if (photo_root > .0) {
			// Raiz, fio e ponta da franja são os da foto.
			photo_hair = photo_reach(tp, fur) * smoothstep(.03, .20, fur.g) * scanned;
		} else if (tp.y > 7.68 && hair_c.z > .0 && flesh.x <= .0) {
			// Junto do cabelo a foto traz pontas de fio e o mapa acaba: a testa logo abaixo continua até a raiz.
			float brink = smoothstep(-.135, -.06, hair_edge(tp)) * smoothstep(7.68, 7.84, tp.y);
			vec4 below = textureLod(face_map, face_uv(vec3(tp.x, min(tp.y - .16, 7.86), tp.z)), 3.);
			map.rgb = mix(map.rgb, below.rgb, brink * step(.4, below.a));
			scan = mix(scan, max(scan, smoothstep(.4, .9, below.a) * scanned), brink);
		}
		// O olho da foto está pintado aberto. Ao fechar, a pálpebra esticava a íris e o branco do olho por cima
		// dela: enquanto desce, ela pega a cor da própria pele logo acima.
		float shut = tp.z > 0. ? lids.x : lids.y;
		float lid_r = length(vec2((abs(tp.z) - .308) / .205, (tp.y - 7.290) / (tp.y > 7.290 ? .098 : .064)));
		lid_skin = max(smoothstep(.06, .42, shut) * (1. - smoothstep(.86, 1.22, lid_r)), 1. - smoothstep(.60, .80, lid_r));
		if (lid_skin > .001) {
			vec3 above = textureLod(face_map, face_uv(vec3(tp.x, 7.415, sign(tp.z) * mix(abs(tp.z), .33, .35))), 4.).rgb;
			vec3 under = textureLod(face_map, face_uv(vec3(tp.x, 7.080, sign(tp.z) * mix(abs(tp.z), .36, .35))), 4.).rgb;
			map.rgb = mix(map.rgb, mix(under * vec3(.93, .87, .86), above, .32), lid_skin);
		}
		if (pure_map > .5) {
			// O mapa diz quanto cada ponto foge do tom do atleta. A mancha, o poro e o calor da pele são os do corpo
			// inteiro: assim o rosto não termina numa borda na têmpora e no pescoço.
			// A foto comprimida troca o matiz em blocos de alguns milímetros, e na arena isso virava risco laranja e mancha
			// cinza na testa. A claridade passa inteira; do desvio de cor fica menos da metade, fora o lábio.
			vec3 apart = map.rgb * scan_gain / max(tone.rgb, vec3(.004));
			float apart_l = dot(apart, vec3(.3, .6, .1));
			// No estúdio a luz vem de frente e de lado e já faz a sombra da órbita e da bochecha. Inteira, a da foto entrava
			// duas vezes: o olho virava um buraco e a pele manchava.
			float twice = (1. - ceiling_lit) * (.24 + .40 * spot(vec2(abs(tp.z) - .31, tp.y - 7.25), vec2(.34, .19))) * (1. - mouth);
			float eased = pow(clamp(apart_l, .02, 1.), 1. - twice);
			apart *= apart_l < 1. ? eased / max(apart_l, .02) : 1.;
			apart_l = dot(apart, vec3(.3, .6, .1));
			// A mecha solta que na foto cai sobre a bochecha dela não é pele: na borda do mapa o escuro volta para o tom do rosto.
			float stray = lash_k * smoothstep(.125, .165, abs(fuv.x - .5)) * (1. - brow_band(fuv) * smoothstep(.185, .165, abs(fuv.x - .5)));
			apart *= mix(1., clamp(.90 / max(apart_l, .02), 1., 8.), stray);
			apart_l = dot(apart, vec3(.3, .6, .1));
			map.rgb = mix(vec3(apart_l), apart, mix(.42, .66, mouth) * (1. - .7 * stray)) * bare;
			// O fio não devolve o reflexo frio da pele: com ele a sobrancelha castanha aparecia azul.
			painted_fur = scan * smoothstep(.30, .62, 1. - dot(map.rgb, vec3(.3, .6, .1)) / max(lum, .01));
		} else {
			// A correção de matiz é da pele. No lábio e no fio ela puxava para o lilás.
			float flat_gain = dot(scan_gain, vec3(.3, .6, .1));
			map.rgb *= mix(scan_gain, flat_gain * vec3(1.02, .97, .94), .85 * mouth);
			// O contraluz do estúdio deixa a maçã e a têmpora cinza na pele negra e morena. A claridade fica, a cor é a do atleta.
			float map_l = dot(map.rgb, vec3(.3, .6, .1));
			vec3 own = tone.rgb * map_l / max(lum, .01);
			// O rosto fotografado sob luz fria não pode ficar mais pálido que o pescoço: um terço do matiz é o do corpo.
			map.rgb = mix(map.rgb, own, .36 * smoothstep(.45, .80, map_l / max(lum, .01)) * (1. - mouth));
			// Lábio na pele escura: a foto com flash o devolvia alaranjado e mais claro que o rosto.
			float lip_dark = mouth * smoothstep(.58, .34, lum);
			map.rgb = mix(map.rgb, tone.rgb * vec3(1.04, .80, .80) * min(map_l / max(lum, .01), .96), .72 * lip_dark);
			float ashy = smoothstep(.01, .15, (own.r - own.b) / max(own.r, .01) - (map.r - map.b) / max(map.r, .01)) * (1. - mouth);
			float lit_skin = smoothstep(.38, .60, map_l / max(lum, .01));
			map.rgb = mix(map.rgb, own, .9 * ashy * lit_skin);
			// O fio preto borrado no mapa vira cinza-azulado: sobrancelha e bigode voltam para o escuro do fio.
			map.rgb = mix(map.rgb, map_l * .62 * vec3(1.06, .98, .90), .8 * ashy * (1. - lit_skin));
			// A foto traz a sombra da luz do estúdio na órbita. A cor fica, a sombra é a da arena.
			float socket_k = spot(vec2(abs(tp.z) - .31, tp.y - 7.25), vec2(.30, .17)) * smoothstep(7.43, 7.35, tp.y);
			map.rgb *= mix(1., clamp(lum * .66 / max(dot(map.rgb, vec3(.3, .6, .1)), .004), 1., 2.), clamp(socket_k * 1.5, 0., 1.));
			// A bochecha magra vinha com a sombra lateral do estúdio pintada, uma mancha escura que não mudava com a
			// luz da arena. O volume já faz essa sombra: aqui ela volta para perto do tom da pele.
			float hollow = spot(vec2(abs(tp.z) - .56, tp.y - 6.72), vec2(.30, .42)) * (1. - smoothstep(.04, .30, beard)) * (1. - mouth);
			map.rgb *= mix(1., clamp(lum * .80 / max(dot(map.rgb, vec3(.3, .6, .1)), .004), 1., 2.4), clamp(hollow * 1.7, 0., .85));
		}
		// Em volta do olho o retrato traz a carne do canto e a sombra da pálpebra dele, que na arena acendiam laranja.
		// Fica a claridade, com teto, na cor da própria pele.
		float rim_k = 1. - smoothstep(1.10, 1.75, lid_r);
		float rim_l = clamp(dot(map.rgb, vec3(.3, .6, .1)) / max(dot(bare, vec3(.3, .6, .1)), .01), .72, 1.05);
		vec3 seen_eye = map.rgb;
		map.rgb = mix(map.rgb, bare * rim_l * vec3(1.01, .98, .975), rim_k * (1. - .42 * lash_k));
		if (lash_k > .0) {
			// Nelas a linha dos cílios e a sobrancelha são o desenho do olhar. O escuro da foto na beira da pálpebra volta,
			// mais forte em cima, e a sobrancelha fica inteira até a ponta, que desce para a têmpora.
			float seen_dark = 1. - seen_l / max(photo_skin, .05);
			float upper = smoothstep(7.262, 7.300, tp.y);
			float rim_line = smoothstep(.66, .84, lid_r) * (1. - smoothstep(1.26, 1.58, lid_r)) * mix(.45, 1., upper);
			float kohl = lash_k * rim_line * smoothstep(.34, .66, seen_dark) * (1. - brow_band(fuv));
			map.rgb = mix(map.rgb, vec3(.052, .036, .031) + .10 * bare, .90 * kohl);
			painted_fur = max(painted_fur, kohl);
		}
		// O mapa traz a mancha; o fio da sobrancelha e da barba curta nasce aqui, na nitidez da tela.
		float ink_k = smoothstep(.30, .75, 1. - dot(map.rgb, vec3(.3, .6, .1)) / max(lum, .01));
		float brow_z = smoothstep(7.34, 7.42, tp.y) * smoothstep(7.78, 7.66, tp.y);
		float hairs = mix(hn(tp * vec3(150., 70., 150.)), hn(vec3(abs(tp.z) * 26. - tp.y * 95., tp.y * 24., 5.)), brow_z);
		float beardy = smoothstep(6.95, 6.85, tp.y) * (1. - mouth);
		map.rgb *= (1. + .10 * pore * near) * (1. + ink_k * max(brow_z, beardy) * near * (hairs - .5) * 1.3 * (1. - .8 * fine_map));
		// Entre os fios a testa continua pele: quem escolhe é a claridade de cada ponto da foto.
		float dark = (photo_skin - seen_l) / max(.06, photo_skin - photo_lit);
		if (photo_hair > .0 && tp.y > 7.68) {
			// Na passagem da testa para o cabelo a foto só tem um borrão cinza. Ali a pele logo abaixo continua,
			// riscada pelos primeiros fios, que ficam mais juntos conforme chegam à raiz.
			vec3 brow_skin = textureLod(face_map, face_uv(vec3(tp.x, clamp(tp.y - .20, 7.66, 7.76), tp.z)), 3.).rgb * scan_gain;
			float strand = hn(vec3(tp.z * 62. + 5. * hn(tp * 7.), tp.y * 9., 4.)) * .7 + hn(vec3(tp.z * 120., tp.y * 15., 8.)) * .3;
			strand = mix(.5, strand, near);
			float grown = smoothstep(.30, .72, fur.g * .92 + (strand - .5) * .85 * (1. - .6 * smoothstep(.8, 1., fur.g)));
			float blur = (1. - smoothstep(.45, .85, dark)) * smoothstep(7.68, 7.76, tp.y);
			map.rgb = mix(map.rgb, brow_skin, blur * smoothstep(.0, .25, photo_hair));
			rooted_c = mix(rooted_c, mix(brow_skin, root_c, grown), blur);
		}
		// Passada a linha da testa o couro já está coberto. No corte de máquina a foto mostra a pele entre
		// os fios, e sem este piso a frente da cabeça saía com buracos.
		float inside = photo_hair > .0 ? smoothstep(.03, .13, hair_edge(tp)) * smoothstep(.10, .35, fur.g) : 0.;
		rooted_c = mix(rooted_c, root_c * (.72 + .45 * hn(tp * vec3(70., 30., 90.))), .75 * inside);
		map.rgb = mix(map.rgb, rooted_c, max(inside, smoothstep(.12, .45, fur.g) * mix(smoothstep(.20, .65, dark), 1., smoothstep(.75, .97, fur.g))) * step(.001, photo_hair));
		// Barba e sobrancelha da foto chegam como mancha, porque o mapa tem um milímetro por ponto. A mancha volta quase toda
		// para a cor da pele, e quem desenha o pelo, fio a fio e no mesmo lugar, é a conta mais embaixo.
		float darker = 1. - dot(map.rgb, vec3(.3, .6, .1)) / max(dot(bare, vec3(.3, .6, .1)), .01);
		if (pure_map > .5) {
			// O recorte do mapa (um milímetro por ponto) virava beira rasgada no pelo. A densidade vem do borrão dele.
			vec3 wide_map = textureLod(face_map, fuv, 2.2).rgb * scan_gain / max(tone.rgb, vec3(.004));
			darker = mix(darker, 1. - dot(wide_map, vec3(.3, .6, .1)), mix(.55, .85, beardy));
		}
		// A zona da barba é larga e lisa: dentro dela o borrão sai inteiro, também nas falhas entre um tufo e outro.
		float fur_zone = furred > .0 ? smoothstep(.02, .14, textureLod(fur_map, fuv, 4.).r) * step(.001, beard_c.x) : 0.;
		float chin_k = (1. - lid_skin) * (1. - mouth) * smoothstep(6.92, 6.82, tp.y) * max(smoothstep(.0, .06, beard + .5 * partial_beard * furred), fur_zone)
			* max(smoothstep(6.20, 6.30, tp.y + .05 * hn(tp * 14.) + .5 * clamp(tp.x - 1.05, -.2, .2)), smoothstep(.30, .70, beard)); // a sombra do queixo na foto não é pelo: ela pintava uma faixa na garganta
		seen_beard = mix(smoothstep(.12, .56, darker), smoothstep(.10, .80, darker), min(pure_map, 1.)) * chin_k;
		blurred = chin_k;
		map.rgb = mix(map.rgb, bare * .97, max(.95 * seen_beard, .88 * chin_k));
		// Na sobrancelha o escuro do retrato fica, com a cor do fio do atleta no lugar do roxo e do verde da compressão.
		float arch_k = brow_z * smoothstep(.66, .58, abs(tp.z)) * (1. - lid_skin) * smoothstep(.08, .34, darker);
		float arch_l = dot(map.rgb, vec3(.3, .6, .1));
		float arch_h = dot(brow_tint.rgb, vec3(.3, .6, .1));
		vec3 arch_c = mix(brow_tint.rgb, vec3(1.14, .97, .84) * arch_h, .4) * min(1., .80 * arch_l / max(arch_h, .01));
		map.rgb = mix(map.rgb, mix(bare, arch_c, mix(.94, .72 + .16 * lash_k, min(pure_map, 1.)) * smoothstep(mix(.03, .10, min(pure_map, 1.)), .80, darker)), arch_k);
		painted_fur = max(painted_fur, max(arch_k * smoothstep(.03, .80, darker), .6 * seen_beard) * scan);
		if (lash_k > .0) {
			float band = lash_k * brow_band(fuv) * smoothstep(.45, .90, map.a);
			float ink = smoothstep(.07, .54, 1. - seen_l / max(photo_skin, .05));
			// A mecha que cai na têmpora da foto não é sobrancelha: o outro lado do rosto confere.
			if (band > .01) {
				float other = dot(textureLod(face_map, vec2(1. - fuv.x, fuv.y), 1.5).rgb, vec3(.3, .6, .1));
				ink = min(ink, smoothstep(.0, .40, 1. - other / max(photo_skin, .05)) + .10);
			}
			// O tom é o do pelo na foto, sem o roxo da compressão, e sobre a pele do rosto dela.
			vec3 hairy = bare * mix(1., .44, ink) * mix(vec3(1.), vec3(1.02, .97, .92), ink);
			map.rgb = mix(map.rgb, hairy, band);
			painted_fur = max(painted_fur, band * ink);
			// O lábio de cima está na sombra do próprio nariz na foto, e na arena ele faria sombra outra vez.
			float lip_l = dot(map.rgb, vec3(.3, .6, .1));
			float want = dot(bare, vec3(.3, .6, .1)) * mix(.66, .74, smoothstep(6.63, 6.57, tp.y));
			map.rgb *= mix(1., clamp(want / max(lip_l, .004), .9, 1.9), .72 * lash_k * mouth * (1. - pure_map));
			map.rgb = mix(map.rgb, vec3(1.10, .80, .80) * dot(map.rgb, vec3(.3, .6, .1)) * mix(vec3(1.), vec3(1.06, .90, .94), glam), .45 * lash_k * mouth * (1. - pure_map));
		}
		scan = max(scan, photo_hair);
		if (crisp > .0) {
			// A foto é de frente: na lateral da bochecha e da mandíbula ela se estica, e poro e fio viravam sujeira.
			float front_k = smoothstep(.34, .78, mould_n.x);
			// Só a claridade, e com teto: a cor da foto virava risco laranja na testa e a sombra forte, arranhão.
			float seen_tooth = dot(textureGrad(face_fine, front_uv, front_x, front_y).rgb * 2.008, vec3(.3, .6, .1));
			tooth_l = 1. + clamp(seen_tooth - 1., -.16, .10) * .72 * front_k * scan * crisp * (1. - lid_skin) * (1. - photo_hair) * (1. - .90 * blurred);
			map.rgb *= tooth_l;
		}
		base = mix(base, map.rgb, scan);
	}
	if (under_locks > .0 && tp.y > 6.9) {
		// Debaixo das mechas compridas o couro está na sombra delas, da cor da raiz: nem têmpora raspada nem risca cinza.
		// Preso, não há mecha por cima: sem isto a orelha e a costeleta saíam pretas.
		float rooty = smoothstep(-.03, .07, hair_edge(tp)) * under_locks * (1. - step(.5, tie.w));
		base = mix(base, lock_root.rgb * (.55 + .5 * hn(tp * vec3(40., 16., 40.))), .92 * rooty);
		painted_fur = max(painted_fur, rooty);
	}

	// Relevo: músculo e veia do molde, com a força da definição do atleta.
	// A cabeça mantém a normal original. No corpo o recorte muscular
	// desaparece sob a camada de gordura, sem piso de definição.
	float body_mask = 1. - smoothstep(5.84,6.26,tp.y);
	float trunk = mix(regional.y,mix(regional.x,1.,smoothstep(2.92,3.84,tp.y)),smoothstep(-.45,.55,tp.x));
	float local_cut = dot(COLOR.rg,regional.zw) + max(0.,1.-COLOR.r-COLOR.g)*trunk;
	float amount = clamp(local_cut * body_look.x,0.,1.);
	// O mapa guarda a inclinação da escultura (docs/CORPO_ESTUDIO.md). Com pouca definição ela aparece
	// abaixo do tamanho real; no atleta seco passa dele. A gordura cobre o corte, não o volume da malha.
	// Preservar o plano largo da musculatura quando os sulcos menores
	// desaparecem na filtragem da câmera de luta.
	float wide = smoothstep(.022,.078,px) * (1. - smoothstep(.16,.35,px));
	float carve = mix(.36, 2.42 + .62*wide, amount) * (1. - .74 * padding);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	// O espalhamento subcutâneo suaviza o relevo largo em Forward+.
	// Devolver o volume no músculo sem realçar as frequências dos poros.
	carve *= 1. + .31*wide * (1. - padding);
#endif
	vec2 bump = (rel.rg - .50196) * RELIEF * mix(.70, carve, body_mask);
	float torso = (1. - COLOR.r) * (1. - COLOR.g) * smoothstep(.31,.99,tp.x);
	// A pele desliza sobre a borda inferior da escápula quando o
	// ombro avança. O molde foi medido com os braços abertos e traz
	// ali uma dobra escura que não acompanha a protração do braço.
	float scapular_reach = tp.z > 0. ? press.x : press.y;
	float scapula = (1. - smoothstep(-.50,.12,tp.x)) * (1. - COLOR.r)
		* spot(vec2(abs(tp.z)-1.09,tp.y-4.25+.08*abs(tp.z)),vec2(.743,.646));
	float flatten = min(1.,1.56*scapula) * (.54 + .46 * smoothstep(.04,.59,scapular_reach));
	bump *= 1. - .83*flatten;
	// A coluna é um vale raso entre os eretores. Molde, relevo e dobra somavam a mesma sombra e riscavam as costas de cima a baixo.
	float midline = (1. - COLOR.r) * (1. - COLOR.g) * spot(vec2(tp.z, tp.y - 3.5), vec2(.36, 2.1)) * mix(1., .45, smoothstep(-.47, .03, tp.x));
	bump *= 1. - .62*midline;
	// Teto na inclinação: o sulco fundo continua sombra, sem virar fio de luz na beira do ombro.
	bump *= inversesqrt(1. + dot(bump,bump) * .62);
	float core = torso * spot(vec2(tp.z,tp.y - 2.59), vec2(1.32,1.03));
	float pec = torso * spot(vec2(abs(tp.z) - .88,tp.y - 3.84),vec2(.751,.601));
	float shoulder_blade = (1. - COLOR.r) * (1. - smoothstep(-.47,.03,tp.x))
		* spot(vec2(abs(tp.z)-.98,tp.y-4.66),vec2(.84,.92));
	// O alfa mede a altura da veia. Limitar aos tecidos superficiais
	// evita realçar também o preenchimento fora das ilhas de UV.
	float vessel_zone = max(COLOR.r * smoothstep(2.48,3.15,abs(tp.z)), .36*foot_end);
	float vein = rel.a * body_look.y * vessel_zone * (1. - smoothstep(.035,.11,px));
	float cephalic = 0.;
	if (fine_skin && body_look.y > .001 && COLOR.r > .001 && px < .096) {
		// A veia cefálica acompanha a borda externa do bíceps, entra
		// no sulco deltopeitoral e muda de altura conforme o esforço.
		// A largura cresce com o pixel enquanto a área visível diminui.
		vec3 arm = vec3(tp.x-.146,tp.y-5.244,abs(tp.z)-1.677);
		float lengthwise = dot(arm.yz,vec2(-.7698,.6383));
		float outside = dot(arm.yz,vec2(.6383,.7698));
		float phase = skin_phase * 17. + 1.7*sign(tp.z);
		float path = outside-.197+.062*(lengthwise-1.2)
			+.065*sin(3.96*lengthwise+phase)+.024*sin(12.2*lengthwise+phase);
		float width = .032 + .48*px;
		float track = spot(vec2(path,lengthwise-1.16),vec2(width,.83));
		float branch = spot(vec2(path+.32*(lengthwise-1.31),lengthwise-1.645),vec2(.64*width,.221));
		vec2 strain = tp.z > .0 ? muscle_l.xy : muscle_r.xy;
		float pressure = max(strain.x,strain.y);
		float zone = smoothstep(.08,.349,arm.x)*smoothstep(.077,.51,lengthwise)
			*(1.-smoothstep(1.98,2.22,lengthwise));
		cephalic = COLOR.r * body_look.y * zone * (.032/width) * max(track,.72*branch)
			* (.64 + .58*pressure) * (1.-smoothstep(.041,.096,px));
		vein = max(vein,cephalic);
	}
	vec2 dux = dFdx(UV);
	vec2 duy = dFdy(UV);
	vec3 n = NORMAL;
	vec3 T = p2 * dux.x + p1 * duy.x;
	vec3 B = p2 * dux.y + p1 * duy.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	if (UV.x < 1.) {
		n = normalize(n + (T * bump.x + B * bump.y) * inv * (dot(dpx, p2) < 0. ? -1. : 1.));
	}
	// Quanto o plano do músculo virou para baixo: é o lado que perde a luz do teto.
	vec3 sky = normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz);
	float tucked = dot(NORMAL - n, sky) * body_mask;
	// A face de cima do lábio de baixo fica na sombra da boca. Sem isto a luz do teto desenhava nela um risco branco.
	float mouth_in = face * step(1.05, tp.x) * (1. - smoothstep(.22, .30, abs(tp.z))) * smoothstep(6.578, 6.600, tp.y)
		* (1. - smoothstep(6.63, 6.66, tp.y)) * smoothstep(.45, .85, dot(NORMAL, sky));
	base *= mix(vec3(1.), vec3(.44, .32, .32), mouth_in);
	warm_fill = clamp(mouth * (1. - mouth_in) + .62 * face * step(1.3, tp.x) * spot(vec2(tp.y - 6.90, tp.z), vec2(.10, .21)), 0., 1.);
	// O relevo gira junto com a pele. A derivada em espaço da câmera
	// preserva o lado iluminado ao trocar a guarda ou esticar o braço.
	// A altura em dm vem de três geometrias já filtradas em 3D antes
	// da abertura das ilhas de UV. A flexão continua seguindo cada junta.
	vec3 profiles_dm = (texture(profiles,UV).rgb * 255. - 128.) / 1400.;
	float mask = smoothstep(-7.35,-6.78,tp.y) * body_mask;
	// Dos três perfis fica a dobra do atleta pesado; o músculo em repouso já veio da escultura.
	float height = mask * dot(profiles_dm,relief_weights * vec3(.12,.18,.85)) * (.42 + 1.05 * amount * amount) * (1. - core * max(.33, padding));
	float slack = 0.; // o quanto o músculo cresceu ou esticou com o gesto
	if (fine_skin && !shoes && tp.y > -7.35 && tp.y < 6.28) {
		// A inclinação desta superfície também muda quando o volume sobe.
		// No close, diferenciar a curva do músculo em vez da superfície
		// plana de cada triângulo. Reutilizar o vértice nos planos abertos.
		float tension = displacement;
		float resolved_load = 1. - smoothstep(.037,.105,px);
		if (resolved_load > .0) {
			float detail_load = relief_at(tp,COLOR.rg,response_dm);
			tension = mix(displacement, detail_load, resolved_load);
		}
		slack = tension * (1. - .45*padding) * mask;
		height += slack;
	}
	height *= 1. - .49 * flatten;
	slack *= 1. - .49 * flatten;
	if (fine_skin && !shoes && body_mask > .0 && px < .29) {
		float lean = (.16+.84*amount)*(1.-padding)*(1.-.52*padding);
		float resolved = (1.-smoothstep(.117,.29,px))*(1.33+.34*wide);
		float marks = landmarks(tp,COLOR.rg,lean,scapular_reach,resolved);
		height += marks + .017*cephalic;
		// Na coxa e no braço a calha entre dois músculos é larga e rasa: muda a luz, não fecha o céu.
		// Contada como dobra, ela virava uma mancha escura de sujeira no lado da coxa.
		slack += min(marks,0.) * .84 * max(COLOR.r,COLOR.g);
	}
	vec2 cervical = neck_planes(tp);
	// O horizonte da pele é medido na malha do próprio atleta.
	// Um sulco no lóbulo ou debaixo da pálpebra bloqueia mais o reflexo
	// do que a luz difusa espalhada pelo tecido logo abaixo da epiderme.
	float cavity = COLOR.a * (1. - .53 * face - .22 * scanned * face) * (1. - .42 * padding * body_mask) * (1. - (.8 - .55 * (tp.z > 0. ? eye_puff.x : eye_puff.y)) * lid_skin);
	cavity *= (1. - .58*flatten) * (1. - .74*midline);
	covered_sky = max(min(.87, .55 * cervical.y + cavity * .69), mouth_in);
	covered_sky = max(covered_sky, .85 * painted_fur);
	// A beirada da pálpebra olha para o teto e recebia o refletor em cheio: um risco laranja embaixo do olho.
	float brim = smoothstep(.1680, .1615, length(vec3(tp.xy, abs(tp.z)) - vec3(1.245, 7.283, .308))) * step(1.2, tp.x);
	base *= 1. - vec3(.50, .56, .55) * brim;
	// A orelha do atleta real tem o tom do rosto na foto; de lado para a luz, ela ia para o ferrugem.
	base *= mix(vec3(1.), vec3(1.06, 1.16, 1.20), ear * min(pure_map, 1.));
	covered_sky = max(covered_sky, .80 * brim);
	// O queixo tapa o refletor do teto: sem esta sombra o pescoço ficava tão claro quanto o rosto, e a cabeça virava um bloco.
	// A linha vai do queixo ao lóbulo; do lado, embaixo dela, também é sombra, e é ela que separa a mandíbula do pescoço.
	float under_jaw = 6.20 + .58 * (1.25 - clamp(tp.x, -.05, 1.25)) - tp.y;
	float throat = smoothstep(.02, .30, under_jaw) * smoothstep(5.30, 6.02, tp.y) * smoothstep(-.40, .15, tp.x) * (1. - ear) * ceiling_lit;
	covered_sky = max(covered_sky, .62 * throat);
	base *= 1. - vec3(.30, .33, .34) * throat;
	height += cervical.x * .82;
	// A cova em cima da clavícula é rasa e larga. Contada como dobra, saía como uma mancha de carvão ao lado da alça do top.
	slack += min(cervical.x, 0.) * .82 * mix(.60, .88, lash_k);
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
	// O inchaço também vira a normal: sem isso o galo cresce e continua com luz de rosto liso.
	float swollen = tp.y > 6.3 && tp.x > .62 && COLOR.r < .5 ? swell_at(tp) : 0.;
	height += swollen;
	// A maçã muda o ângulo do reflexo durante a contração. A silhueta
	// já veio do vértice, aqui entra só a inclinação na luz.
	if (fine_skin && tp.y > 6.24 && tp.y < 7.19 && tp.x > .42) {
		height += .79 * cheek_load(tp);
	}
	// A pálpebra estica como uma bolha cheia: redonda no meio, com pregas finas atravessadas.
	if (lid_skin > .001) {
		vec2 dome = vec2((abs(tp.z) - .305) / .19, (tp.y - 7.285) / .095);
		height += lid_skin * (.034 * max(0., 1. - dot(dome, dome)) + .0035 * hn(vec3(tp.z * 16., tp.y * 95., 3.)) * near);
	}
	float det_pos = dot(dpx,p2);
	vec3 grad = (p2 * dFdx(height) + p1 * dFdy(height)) * dm * sign(det_pos) / max(abs(det_pos),1e-9);
	n = normalize(n - grad * inversesqrt(1. + 4. * dot(grad,grad)));
	height -= swollen;
	// A normal faz o volume. Só as depressões retêm a oclusão. O músculo que esticou ficou mais baixo, mas não é um sulco:
	// contado como sulco, o tríceps em guarda virava uma mancha alaranjada sem céu nenhum.
	float sunk = height - slack;
	base *= 1. + clamp(sunk * (1.40 + .9 * amount * body_mask),-.20,.034);
	vec3 smooth_n = n;
	// A camada vascular recebe luz através da epiderme e dos poros.
	// Manter os planos do rosto, a flexão e a marca de pressão na
	// normal profunda sem aplicar a textura de superfície duas vezes.
	dermis = normalize(mix(n, NORMAL, (.10 + .16 * padding + .22 * face) * (1. - pressed)));
	if (fine_skin && near > .01) {
		// A veia do antebraço e do bíceps tem volume: sobe da pele e pega a luz de lado.
		float h = vein * .78 + .9 * (tooth_l - 1.);
		vec3 g = (p2 * dFdx(h) + p1 * dFdy(h)) / max(abs(dot(dpx, p2)), 1e-9);
		n = normalize(n - g * mix(.0065, .0036, face) * dm * near * sign(dot(dpx, p2)));
	}
	if (hide.w != 0.) {
		// Relevo do grão. Na lente de longe ele aparece maior que o natural, como a câmera de verdade o mostra pela luz.
		vec3 rise = (p2 * dot(tp_x, hide.xyz) + p1 * dot(tp_y, hide.xyz)) / turn_k * dm;
		n = normalize(n - rise * mix(GRAO, GRAO * .72, face) * (1. - .8 * lid_skin) * (1. - .6 * mouth));
	}
	float ao = mix(mix(rel.b, 1., .76 * flatten), 1., .72 * midline);
	ao = mix(ao, 1., .55 * socket + .25 * face);
	// Pescoço e clavícula já recebem a sombra do queixo: o sulco da escultura somava com ela, mais ainda nas mulheres.
	ao = mix(ao, 1., (.30 + .28 * lash_k) * smoothstep(4.85, 5.45, tp.y) * (1. - face));
	// O sulco entre os músculos fecha mais em quem é definido: é ele que desenha o corpo visto de longe.
	float groove = (1. - pow(ao, 1. + 1.55 * amount * body_mask)) * mix(1., mix(.45, 1., amount) * (1. - .55 * padding), body_mask);
	groove = max(groove, .62 * smoothstep(.03, .42, tucked) * mix(.35, 1., amount));
	// Na borda de uma inserção, o horizonte da pele fecha primeiro
	// embaixo. Separar o plano que avança da cavidade, sem desenhar
	// uma sombra fixa quando o braço gira ou o joelho recolhe.
	float fold_shadow = smoothstep(.004,.046,-sunk)*body_mask*(1.-.61*padding)*(1.-.72*midline);
	groove = max(groove,.54*fold_shadow);
	ao = 1. - groove;
	base *= mix(vec3(1.), mix(vec3(.80, .745, .72), vec3(1.), ao), .85);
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
	// A ficha controla quanto o atleta cora. A atividade dos músculos
	// persiste na reprise mesmo com o gesto de ataque já fora do ar.
	float heat = clamp((.55 * wet.x + .6 * expression.w) * (.51+.68*complexion.y), 0., 1.);
	float flush_zone = smoothstep(4.2, 5.6, tp.y) * (1. - .5 * smoothstep(7.5, 8.2, tp.y)) * (1. - COLOR.g) * mix(1., .55, COLOR.r);
	// Rubor localizado sobre o esterno e nos músculos em esforço.
	// A coloração se desfaz junto com o esforço, antes de sobrepor lesões.
	vec2 working = tp.z > .0 ? contraction.xz : contraction.yw;
	vec4 active_load = tp.z > 0. ? muscle_l : muscle_r;
	vec2 active_group = vec2(max(active_load.x,active_load.y),max(active_load.z,active_load.w));
	float pump = dot(COLOR.rg,mix(working,active_group,.72)) + pec*scapular_reach;
	float perfusion = (.32*pec + .28*shoulder_blade + .48*flush_zone + .64*pump)
		* (.37 + .63*heat) * (.64 + .49*blot + .32*pigment*grain);
	base *= 1. + vec3(.060,-.030,-.036) * perfusion * (1. - scanned*face) * (1. - .55 * face);
	base *= mix(vec3(1.), vec3(1.05, .92, .90), heat * flush_zone * (.20 + .60 * light_skin) * (.6 + .5 * blot) * (1. - .45 * face));
	// Pele clara não é de cera: o sangue aparece em manchas largas no peito, no pescoço, nos ombros e nas juntas.
	// A mão e o pé têm mais sangue que o braço; a barriga e o lado de dentro do braço não veem sol e são mais claros.
	{
		float mottle = (hn(tp * vec3(4.6, 3.7, 4.6) + skin_phase * 33.) - .5) * .64 + pigment * grain * .36;
		float shins = lower * smoothstep(.05, .5, tp.x);
		float ruddy = .10 + .34 * flush_zone + .58 * worn + .62 * tips + .12 * shins + .85 * mottle * (.35 + .65 * max(flush_zone, tips));
		base *= mix(vec3(1.), vec3(1.0, .845, .800), light_skin * clamp(ruddy, 0., .85) * (1. - .75 * scan));
		float sunless = (1. - COLOR.g) * (1. - COLOR.r) * smoothstep(3.6, 2.2, tp.y);
		float sunned = COLOR.r * .55 + smoothstep(4.3, 5.3, tp.y) * (1. - .6 * face);
		base *= 1. + (vec3(.018, .030, .046) * sunless - vec3(.030, .046, .078) * sunned * (.6 + mottle)) * (1. - scan) * (.35 + .65 * light_skin);
	}
	// A proximidade do cós e das bordas do top reduz a luz difusa.
	if (trunks.x > trunks.y && !shoes && COLOR.r < .5) {
		float belt = 1. - smoothstep(.018,.193,abs(tp.y - trunks.x));
		float band = 1. - smoothstep(.014,.135,abs(tp.y - 3.053));
		base *= 1. - (.183 * belt + .127 * band * lash_k) * (1. - COLOR.r);
	}
	// A luz que atravessa o tecido perde azul mais depressa. Reservar
	// margem nos fototipos claros para reflexo sem descolorir a pele.
	base *= 1. - vec3(.31,.32,.325) * cervical.y;
	base *= 1. - vec3(.17,.20,.215) * cavity;
	// O ponto de branco do estúdio deixa pouca margem no ombro ao
	// receber a luz lateral. Preservar o cromatismo sob o refletor.
	base *= 1. - .104 * light_skin * (1. - .89 * scan);
	// Com pouco pigmento, a luz direta no deltoide e nas costas
	// apagava a diferença entre a pele e o reflexo do suor. Conter
	// só o topo da faixa e manter a transição do maxilar ao pescoço.
	float pale_high = smoothstep(.51,.78,lum) * (1.-.40*scan);
	base *= 1. - pale_high * vec3(.067,.102,.124);
	// O tom da transmissão é um castanho alaranjado cheio. O rosto vem da foto de estúdio, mais pálido que o corpo dela
	// mesma: aqui ele encontra o pescoço. O fundo do poro é mais escuro e mais vermelho que a pele em volta.
	float skin_l = dot(base, vec3(.30, .59, .11));
	base = max(vec3(0.), mix(vec3(skin_l), base, mix(mix(1.03, 1.10, light_skin), mix(1.07, 1.22, light_skin), scan * (1. - mouth))));
	base *= mix(vec3(1.), vec3(.955, .935, .925), light_skin) * mix(vec3(1.), vec3(.93, .895, .88), scan * (.35 + .65 * light_skin));
	base *= 1. + vec3(.42, .62, .66) * min(0., hide.w + .24) * (1. - .5 * mouth);

	// Tatuagem: o pigmento fica sob a pele, um pouco azulado e nunca preto puro.
	if (inked) {
		vec3 iuv = ink_uv(tp, COLOR.r, COLOR.g);
		if (iuv.z > .01) {
			vec2 gx = dFdx(iuv.xy);
			vec2 gy = dFdy(iuv.xy);
			gx.x -= round(gx.x * 2.) * .5;
			gy.x -= round(gy.x * 2.) * .5;
			// Na divisa de duas partes da folha a derivada salta: ela não anda mais do que a pele anda.
			gx *= min(1., .36 * length(dFdx(tp)) / max(length(gx), .000001));
			gy *= min(1., .36 * length(dFdy(tp)) / max(length(gy), .000001));
			vec3 dye = textureGrad(ink_map, iuv.xy, gx, gy).rgb;
			float top = max(dye.r, max(dye.g, dye.b));
			float chroma = top - min(dye.r, min(dye.g, dye.b));
			float k = 1. - dot(dye, vec3(.30, .59, .11));
			// Traço cheio, sombreado que deixa a pele aparecer e o pigmento gasto de alguns anos.
			k *= (.90 + .20 * hn(tp * 9.) - .10 * near * abs(pore)) * iuv.z * (1. - ear);
			// Preto e cinza ficam como antes; a tinta colorida guarda a própria cor sob a pele.
			// Tinta cicatrizada fica sob a pele: escurece até um cinza azulado, nunca até o preto.
			vec3 black = base * vec3(.19, .23, .26) + vec3(.008, .012, .015);
			vec3 tint = pow(dye / max(top, .01), vec3(1.7)) * (.10 + .52 * dot(base, vec3(.30, .59, .11)));
			float vivid = smoothstep(.16, .34, chroma);
			base = mix(base, mix(black, tint, vivid), clamp((k - .015) * mix(1.04, 1.9, vivid), 0., 1.) * .94);
		}
	}

	// Cabelo raspado, raiz do cabelo, barba por fazer e pelo do corpo. Do pescoço para baixo nada disto existe, e o corpo
	// é quase toda a pele que a câmera vê.
	float hair = 0.;
	float shaven = 0.;
	float hair_shadow = 0.;
	// A raiz tem décimos de milímetro: assim que ela fica menor que o pixel vira tom, senão a cabeça raspada sai pontilhada.
	float dots = 1. - smoothstep(.004, .012, px);
	if (tp.y > 5.9) {
		float hair_in = hair_c.z > .0 || flesh.x > .0 ? hair_edge(tp) : -1.;
		hair = hair_c.z > .0 ? hair_cover_at(tp, ear, hair_in) : 0.;
		float grit = near > 0. ? hn(tp * vec3(150., 110., 150.)) : .5;
		vec4 scalp = hair > .004 ? combed(tp) : vec4(.5);
		// Cabeça raspada não é lisa: a raiz aparece por baixo da pele, azulada na clara, e desenha a linha do cabelo.
		if (flesh.x > .0 && tp.y > 6.3) {
			shaven = smoothstep(-.06, .19, hair_in + .10 * (hn(tp * 7. + skin_phase * 40.) - .5)) * (1. - smoothstep(.35, .7, ear));
			shaven *= 1. - flesh.y * smoothstep(7.74, 8.22, tp.y + .16 * (hn(tp * 4. + skin_phase * 17.) - .5)) * smoothstep(-.75, -.35, tp.x);
			float root_dot = dots * near > 0. ? smoothstep(.52, .74, hn(tp * vec3(128., 112., 128.) + skin_phase * 9.)) : .3;
			float seen = clamp(shaven * flesh.x * mix(1., .50 + 1.45 * root_dot, dots * near), 0., 1.);
			base *= mix(vec3(1.), mix(vec3(.50, .49, .50), vec3(.50, .56, .60), light_skin), seen);
		}
		// Folículos curtos na mandíbula. O degradê da linha da barba deve
		// continuar na pele mesmo onde já não há volume de fios.
		float stubble = near > 0. && tp.x > .3 ? smoothstep(.54, .85, hn(tp * vec3(122., 53., 127.))) : .2;
		float jaw_mask = smoothstep(.48, .84, tp.x) * smoothstep(6.04, 6.32, tp.y)
			* (1. - smoothstep(6.64, 7.02, tp.y + .28 * (.42 - abs(tp.z))));
		float shade = jaw_mask * (1. - mouth) * (1. - lash_k) * (1. - scan) * step(.01, beard_c.x);
		// Sob a pele clara o fio preto fica azulado; o loiro e o ruivo quase não aparecem e puxam para o quente.
		float fair_beard = smoothstep(.16, .40, dot(beard_tint.rgb, vec3(.3, .6, .1)));
		base = mix(base, base * mix(vec3(.68, .79, .83), vec3(.93, .85, .77), fair_beard), mix(.28, .18 + .42 * stubble, dots) * shade);
		vec3 hair_root = silver_tint(hair_tint.rgb, silver_ratio(tp, false), scalp.a, near);
		vec3 beard_root = silver_tint(beard_tint.rgb, silver_ratio(tp, true), stubble, near);
		// A linha do cabelo não é um corte. Da testa para dentro a raiz leva três centímetros para se fechar, e nos primeiros
		// milímetros há mais pele que fio. De perto some fio por fio; de longe a mesma densidade vira um degradê.
		float clipped = 1. - smoothstep(.045, .13, max(hair_a.x, hair_a.y));
		float settle = hair > 0. ? smoothstep(.0, mix(.34, .15, clipped), hair_in + .09 * (hn(tp * 11. + skin_phase * 5.) - .5)) : 0.;
		float fill = hair * mix(mix(.30, .74, hair_c.w), 1.14, settle);
		// No corte de máquina o fio tem milímetros: não há mecha, só o pontilhado das raízes, e a pele entre elas fica na sombra.
		float stroke = mix(mix(grit, scalp.a, .5), scalp.a, smoothstep(.05, .16, hair_a.y));
		float crisp_k = mix(dots, near, smoothstep(.05, .16, hair_a.y));
		float rooted = mix(fill, smoothstep(stroke - .17, stroke + .17, fill), .85 * crisp_k);
		float speck = clipped * dots * hair > 0. ? .62 * hn(tp * vec3(171., 149., 171.)) + .38 * hn(tp * vec3(83., 71., 83.) + 5.) : .5;
		rooted = mix(rooted, clamp(fill * mix(1., .46 + 1.08 * speck, dots), 0., 1.), clipped);
		// Preso, o fio deita no couro: o que se vê entre dois fios é outro fio, não o fundo escuro, e a beira é penugem, sem pontos.
		float laid = step(.5, tie.w) * min(pure_map, 1.);
		rooted = mix(rooted, clamp(hair, 0., 1.), laid);
		// Dentro do cabelo cheio o que se vê entre duas mechas é raiz na sombra, nunca a testa clara.
		rooted = max(rooted, .94 * smoothstep(.66, 1.06, fill) * (1. - step(.5, hair_c.y)));
		// As camadas de fio se fazem sombra e aparecem mais escuras: a raiz pintada acompanha, senão o degradê vira um corte.
		// O couro entre os fios recebe pouca luz e perde o laranja: sem isto ele brilhava por dentro do cabelo escuro.
		base *= mix(vec3(1.), mix(vec3(.42, .36, .34), vec3(.66, .62, .62), clipped), clamp(fill, 0., 1.) * (1. - photo_hair) * (1. - laid));
		base = mix(base, hair_root * mix(mix(.30 + .66 * scalp.r, .52 + .30 * speck, clipped), .54 + .52 * scalp.r, laid), clamp(rooted * mix(mix(.74, .80, clipped), .95, smoothstep(.02, .10, hair_a.x)), 0., 1.) * (1. - photo_hair));
		// A raiz continua sobre a testa até o primeiro fio. Nessa faixa,
		// as mechas bloqueiam a luz do teto e a película que reflete o suor.
		if (tp.y > 7.58 && tp.x > .55 && hair_a.x > .052) {
			float crown = smoothstep(7.58,7.81,tp.y) * smoothstep(.55,.93,tp.x);
			float roots = max(hair,.59 * photo_hair);
			hair_shadow = crown * smoothstep(.0,.83,roots);
			base *= 1. - .17 * hair_shadow;
			covered_sky = max(covered_sky,.66 * hair_shadow);
		}
		// A beira da barba rareia fio a fio; só a barba comprida fecha. Cada risco é um pelo, deitado como ele cresce, e a
		// pele continua aparecendo no meio.
		float thick = mix(mix(.66, .90, min(whole_fur, 1.)), .93, smoothstep(.01, .09, beard_b.w));
		vec4 furry = beard + seen_beard > .004 ? bearded(tp) : vec4(.7, .5, .5, .5);
		// Bigode é ralo perto do nariz e no canto da boca: fechado como a barba, virava uma tarja.
		float lip_hair = smoothstep(6.62, 6.72, tp.y) * smoothstep(1.10, 1.30, tp.x);
		float beard_fill = clamp(max(beard, .84 * seen_beard) * thick * (1. - .30 * lip_hair), 0., 1.);
		// Barba curta é ponto e risco de um milímetro sobre uma sombra macia: com o corte duro da comprida ela virava borrão de tinta.
		float cropped = 1. - smoothstep(.08, .19, beard_b.w);
		float whisker = mix(furry.a, mix(grit, .5 * hn(tp * vec3(96., 52., 96.)) + .5 * hn(tp * vec3(171., 88., 171.) + 3.), cropped), mix(.38, .62, cropped));
		float bite = mix(.15, .30, cropped);
		float grown = mix(beard_fill, smoothstep(whisker - bite, whisker + bite, beard_fill * 1.04), mix(.88, .74, cropped) * near * (1. - smoothstep(.020, .050, px)));
		// Barba clara: cada pelo tem a sua cor.
		if (beard_off * near > 0.) beard_root *= mix(1., .72 + .95 * hn(tp * vec3(70., 30., 70.) + 9.), beard_off * near);
		base = mix(base, beard_root * (mix(.26, .50, cropped) + mix(.86, .62, cropped) * furry.r), (1. - .22 * scan) * grown);
	}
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
	// Antebraço, canela e coxa: fio ralo, deitado ao longo do membro. De longe vira só um tom.
	float limb = max(COLOR.r, COLOR.g);
	if (flesh.w > .02 && !shoes && limb > .5) {
		bool is_arm = COLOR.r > COLOR.g;
		float z = abs(tp.z);
		// Eixos do antebraço no molde, do cotovelo ao punho e para o dorso da mão; o da perna é quase vertical.
		vec3 m = vec3(tp.xy, z) - vec3(.13, 3.49, 3.13);
		vec3 q = is_arm ? vec3(dot(m, vec3(-.690, -.562, .453)), dot(m, vec3(-.085, .686, .722)), dot(m, vec3(.717, -.460, .522))) : vec3(tp.x, z, tp.y);
		float zone;
		if (is_arm) {
			// O lado da palma quase não tem.
			zone = mix(.14, mix(.22, 1., smoothstep(-.20, .16, q.y)), smoothstep(.0, .55, q.z)) * (1. - smoothstep(1.95, 2.35, q.z));
		} else {
			zone = (1. - smoothstep(-3.0, -1.6, tp.y)) * smoothstep(-7.65, -6.9, tp.y) + .5 * smoothstep(-3.0, -1.6, tp.y);
			zone *= 1. - .75 * knee;
		}
		float patchy = smoothstep(.22, .70, hn(tp * vec3(2.6, 2.1, 2.6) + skin_phase * 61.));
		float bend = 1.7 * (hn(tp * 5. + skin_phase * 23.) - .5);
		float across = hn(vec3(q.x * 58. + bend * 4., q.y * 58., q.z * 7. + bend)) * .62 + hn(vec3(q.x * 97., q.y * 97. - bend * 5., q.z * 12.)) * .38;
		float thread = smoothstep(.57, .71, across);
		float thick = clamp(zone * patchy * flesh.w, 0., 1.);
		base = mix(base, hair_tint.rgb * .9, thick * mix(.13, .05 + .60 * thread, near * dots * .8 + near * .2));
	}

	// O rosto lido da foto não passa pela conta de cima: a base chega nele aqui, para não ficar mais pálido que o colo.
	base *= mix(vec3(1.), vec3(1.07, 1.0, .945), glam * scan);
	if (glam > 0. && tp.x > 1.0 && tp.y > 7.28 && tp.y < 7.86) {
		// A borda da sobrancelha do retrato saía laranja: escura, ela guarda só a claridade, num castanho neutro.
		float seen = dot(base, vec3(.3, .6, .1));
		float dark = (1. - smoothstep(.72, 1.10, seen / max(lum, .01))) * smoothstep(7.28, 7.40, tp.y) * (1. - smoothstep(7.74, 7.86, tp.y)) * smoothstep(.07, .14, abs(tp.z)) * (1. - smoothstep(.76, .90, abs(tp.z)));
		// De maquiagem o arco é macio: o preto cheio pesava o olhar, ainda mais na loira.
		seen = mix(seen, lum * .58, .38);
		base = mix(base, seen * vec3(1.20, .95, .80), .80 * dark * scan * glam);
	}
	// Pelos e detalhes da pele no mesmo referencial dos marcos de HumanFit.
	vec3 q = (tp - vec3(.7, 7.283, 0.)) * .5;
	vec2 eye = vec2(abs(tp.z) - .31, tp.y - 7.283);
	if (q.x > .2 && abs(q.y - .11 - brow_drop) < .1 && abs(q.z) < .33) {
		float cut = tp.z > 0. ? brow_trim.y : brow_trim.z;
		vec3 arch = brow_strokes(base, tp, brow_style, brow_drop, brow_tint.rgb, cut, near, skin_phase);
		// Com o retrato no rosto a sobrancelha é a da foto: a desenhada por cima ficava dura e amarela no loiro.
		base = mix(arch, base, mix(.85 * scan, 1., fine_map * smoothstep(.0, .5, scan)));
		if (fine_skin && near > .001 && scan > .01) {
			// O desenho é o do retrato. O fio nasce só sobre os pontos escuros da própria sobrancelha e deita após o arco.
			float ink = 1. - smoothstep(.27,.69,dot(base,vec3(.3,.6,.1)) / max(lum,.01));
			float u = abs(tp.z);
			float tilt = smoothstep(.14,.49,u);
			float row = (tp.y - 7.48) * (31. + 78.*tilt) - u * 72.;
			float strand = hn(vec3(row,tp.y*19.,skin_phase*52.)) - .5;
			base *= 1. + ink * scan * near * (.104 + .91 * strand);
		}
	}
	float expression_fold = 0.;
	if (tp.x > 1.13 && tp.y > 6.27 && tp.y < 7.48) {
		vec3 accent = face_accents(tp, eye, lash_k, beard, near);
		float blush = feature(vec2(abs(tp.z)-.43,tp.y-7.033), vec2(.227,.145));
		blush += .64 * feature(vec2(tp.z,tp.y-6.946), vec2(.151,.100));
		if (glam > 0.) {
			float upper = eye.y - .060 + 1.37 * eye.x * eye.x + .048 * eye.x;
			float liner = feature(vec2(eye.x - .030, upper), vec2(.170, .020));
			float wing = feature(vec2(eye.x - .165, upper - .005 - .5 * (eye.x - .165)), vec2(.052, .017));
			float shadow = feature(vec2(eye.x - .02, upper - .062), vec2(.190, .066));
			accent *= mix(vec3(1.), vec3(.80, .70, .68), glam * .8 * shadow);
			accent *= 1. - glam * .72 * max(liner, wing);
			accent *= mix(vec3(1.), vec3(1.01, .94, .945), glam * feature(vec2(abs(tp.z) - .46, tp.y - 6.99 - .35 * (abs(tp.z) - .46)), vec2(.20, .11)));
		}
		if (glam > 0.) {
			// Com o retrato fica só o delineado, fino, na raiz dos cílios.
			float root = eye.y - .060 + 1.37 * eye.x * eye.x + .048 * eye.x;
			float line = max(feature(vec2(eye.x - .030, root), vec2(.170, .018)), feature(vec2(eye.x - .165, root - .005 - .5 * (eye.x - .165)), vec2(.046, .015)));
			base *= 1. - .55 * glam * scan * line;
		}
		accent *= 1. + vec3(.03,-.055,-.045) * blush * (complexion.y - .41) * (1. - beard);
		base *= mix(vec3(1.), accent, (1. - scan) * smoothstep(1.13, 1.26, tp.x));
		if (fine_skin && near > .001 && (tp.y > 7.04 || (tp.y < 6.87 && abs(tp.z) < .42))) {
			float lid = clamp(tp.z > 0. ? lids.x : lids.y, 0., 1.);
			vec4 folds = expression_folds(base, tone.rgb, tp, eye, expression, lid, beard, scan * (1. - pure_map), fine_k, skin_phase);
			float weight = near * smoothstep(1.13, 1.24, tp.x);
			base = mix(base, folds.rgb, weight);
			expression_fold = folds.a * weight;
			// A pálpebra inferior recebe a sombra dos cílios. O brilho
			// molhado da linha dos olhos já está na córnea.
			float lower = feature(vec2(eye.x,eye.y + .048 - .92*eye.x*eye.x),vec2(.17,.019));
			covered_sky = mix(covered_sky, .97, weight * lower);
			base *= 1. - weight * lower * vec3(.12,.21,.22);
		}
	}

	// Dobras presas à expressão, à idade e ao lado que recebeu o impacto.
	// Não há relógio do shader. A pausa congela as expressões no replay.
	float wrinkle = expression_fold;
	if (face > .01 && tp.y > 6.26) {
		float hit = tp.z > .0 ? mien.x : mien.y;
		float effort = clamp(.32*expression.x + .54*expression.y + .54*mien.w + .34*hit, 0., 1.);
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
		// O orbicular aperta o canto externo do olho no lado atingido.
		// A luz dissolve o vinco quando volta a mirar o adversário.
		float orbit_load = clamp(.41*mien.w + hit,0.,1.);
		float ray = eye.y + .045 + .33*(eye.x-.18);
		float outer_lid = spot(vec2(eye.x-.223,ray),vec2(.077,.017+.28*px));
		float wear = (pinch * .31 + crease * .105) * (.27 * maturity + effort) * near;
		wear += near * orbit_load * (.25*outer_lid + .13*orbit);
		wrinkle += near * face * orbit_load * (.72 * outer_lid + .62 * orbit);
		wear += (fold * .14 - edge * .042) * (.33 + maturity + .48 * expression.z + .61 * effort);
		wear += .09 * lid + orbit * (.030 + .10 * maturity + .084 * expression.w);
		wear += .31 * lips * (1. - expression.z) + (.17 + .17*mien.z)*dimple;
		// A mesma contração altera também a normal. A sombra da
		// dobra acompanha o giro da cabeça em relação à fonte.
		wrinkle += face * near * (1. - beard) * (1. - .71 * scan) * (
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
		base *= 1. - strength * (vec3(.045,.060,.066) * lid + vec3(.075,.110,.090)*trough*fatigue);
		covered_sky = min(.91,covered_sky + .23*lid + .16*trough);
		base *= 1. + strength * (depth + cheek * vec3(.008,-.008,-.006) +
			vec3(.004,-.012,-.012) * socket * (.70 + .3*light_skin));
		// Pigmento no vermelhão. No lábio inferior a luz rebate
		// nos pequenos sulcos verticais, abaixo da fenda da boca.
		float lower_lip = (1. - smoothstep(6.54,6.61,tp.y)) * mouth;
		float lines = hn(vec3(tp.z*88.,tp.y*11., skin_phase*37.))-.5;
		base *= 1. + strength * (mouth * vec3(.012,-.015,.032) +
			lower_lip*(vec3(.13,.076,.095)+.15*lines*near));
	}
	// --- Lesões ---
	float bruise = 0.;
	float ripe = 0.;
	float eye_e = tp.y > 6.3 ? (tp.z > 0. ? eye_puff.x : eye_puff.y) : 0.;
	float lid_ridge = 0.;
	float crease = 0.;
	float blood = 0.;   // espessura do sangue por cima da pele
	float live = 0.;    // 1 ainda corre, 0 já secou
	float gash = 0.;    // fundo da fenda
	float lip_edge = 0.; // borda erguida do corte
	float scraped = 0.;
	float gash_h = 0.;
	// Em Compatibility o pixel do mapa é escolhido pelo tamanho da pele na tela: vale dentro dos ramos.
	float map_lod = clamp(log2(max(px * 165., .001)), 0., 5.);
	float soft = .085 + .075 * map_lod;

	// No retrato e antes do primeiro contato, dispensar toda a leitura.
	if (wet.z + harmed + swipe.w + spill.w + dot(body_marks, vec4(1.)) > .0) {
		if (tp.y > 5.98 && COLOR.r < .5 && COLOR.g < .5) {
			// O mapa abre o rosto de orelha a orelha. Na nuca ele acabaria repetido em riscos: some antes da borda.
			float seen = smoothstep(-.02, .34, tp.x) * (1. - smoothstep(1.50, 1.70, abs(atan(tp.z, tp.x - .45))));
			vec4 zone = face_zone(tp);
			vec4 z4 = tp.z * site_side;
			float ax = abs(tp.z);
			bool rside = tp.z > 0.;
			// Cada atleta torce um pouco o caminho: dois cortes iguais não escorrem iguais.
			vec2 drift = (vec2(hn(tp * 4.3 + skin_phase * 37.), hn(tp * 4.1 + 9. + skin_phase * 53.)) - .5) * vec2(.017, .012);
			vec2 uv_r = face_uv(vec3(tp.xy, tp.z)) + drift;
			vec2 uv_l = vec2(1. - uv_r.x + 2. * drift.x, uv_r.y);
			float lod = max(0., map_lod - .4);
			vec4 cutm = textureLod(blood_maps, vec3(site_side.w > 0. ? uv_r : uv_l, WOUND), lod);
			vec2 scr = textureLod(blood_maps, vec3(uv_r, SCRAPE), lod).rg;

			// Hematoma: a densidade vem do mapa, a força e a idade vêm de cada lado do rosto.
			vec4 m_r = textureLod(blood_maps, vec3(uv_r, BRUISE), map_lod);
			vec4 m_l = textureLod(blood_maps, vec3(uv_l, BRUISE), map_lod);
			vec4 f_r = vec4(max(bruises[0].x, .85 * bruises[0].y) + .62 * eye_puff.x, max(bruises[0].z, .45 * bruises[0].y), bruises[2].y, bruises[2].z);
			vec4 f_l = vec4(max(bruises[1].x, .85 * bruises[1].y) + .62 * eye_puff.y, max(bruises[1].z, .45 * bruises[1].y), 0., 0.);
			vec4 o_r = vec4(max(ripes[0].x, ripes[0].y), ripes[0].z, ripes[2].y, ripes[2].z);
			vec4 o_l = vec4(max(ripes[1].x, ripes[1].y), ripes[1].z, 0., 0.);
			vec4 near_side = rside ? bruises[0] : bruises[1];
			// Mandíbula, testa e queixo não têm mapa: a mancha é do tamanho da luva e falha por dentro.
			vec3 loose = vec3(near_side.w * spot(vec2(ax - .56, tp.y - 6.64), vec2(.20, .25)),
				bruises[2].x * spot(vec2(tp.z, tp.y - 7.88), vec2(.40, .15)), bruises[2].w * spot(vec2(tp.z, tp.y - 6.34), vec2(.19, .10)));
			bruise = (dot(m_r, f_r) + dot(m_l, f_l) + .8 * (loose.x + loose.y + loose.z)) * (.46 + 1.18 * scr.g) * seen;
			ripe = clamp((dot(m_r * f_r, o_r) + dot(m_l * f_l, o_l) + .8 * dot(loose, vec3(rside ? ripes[0].w : ripes[1].w, ripes[2].x, ripes[2].w))) * (.46 + 1.18 * scr.g) / max(.02, bruise), 0., 1.);
			// Esfolado: a luva raspa a camada de cima e deixa pontos vivos.
			// A testa quase não raspa: ali o golpe marca sem arrancar.
			vec4 skinned = rside ? raws[0] : raws[1];
			float raw = dot(zone, vec4(skinned.x, max(skinned.z, skinned.y), raws[2].y, raws[2].z));
			raw = max(raw, skinned.w * spot(vec2(ax - .56, tp.y - 6.64), vec2(.22, .28)));
			raw = max(raw * (1. - smoothstep(7.60, 7.76, tp.y)), raws[2].x * .72 * smoothstep(7.58, 7.74, tp.y) * (1. - smoothstep(.34, .60, ax)));
			scraped = smoothstep(.0, .22, raw * .56 - scr.r) * (.30 + 1.05 * scr.g) * seen;

			// Pálpebra que incha: a crista estica e brilha, a dobra fecha por baixo.
			vec2 f2 = vec2(ax * .5, q.y);
			float lid = f2.y + .09 + .016 * eye_e - 2.84 * (f2.x-.175) * (f2.x-.175);
			float puff = eye_e * smoothstep(.02, .2, q.x);
			float trough = spot(vec2(f2.x-.18,lid+.042),vec2(.106,.014));
			float roof = f2.y - .05 + 2.18 * (f2.x-.175) * (f2.x-.175);
			lid_ridge = puff * (.64 * spot(vec2(f2.x-.18,lid),vec2(.112,.035)) + .55 * spot(vec2(f2.x-.17,roof),vec2(.113,.043)));
			crease = puff * (trough + .62 * spot(vec2(f2.x-.17,roof-.041),vec2(.095,.012)));

			// O lábio partido e a pele da ponte do nariz quebrado têm o desenho assado.
			float open = zone.z * .30 * nose_now.y * smoothstep(.40, .75, abs(nose_now.x)) + zone.w * nose_now.z;
			if (open > .02) {
				float wide_k = mix(.42, 1.30, smoothstep(.02, .85, open));
				float d = cutm.r * 4. / wide_k;
				float blur = .16 + .30 * map_lod;
				gash = 1. - smoothstep(.72 - blur * .5, 1.02 + blur * .5, d);
				lip_edge = smoothstep(.80, 1.12, d) * (1. - smoothstep(1.28, 2.15, d)) * (1. - .16 * map_lod);
				gash_h = 1. - smoothstep(.0, 1.05, d);
				bruise += .50 * open * (1. - smoothstep(1.2, 3.6, d));
			}

			// Cada corte: a fenda no lugar do golpe, a beirada que levantou e o filete que sai dela.
			float torn_a = hn(tp * 23. + 7.) - .5;
			float torn_b = hn(tp * 61. + 3.) - .5;
			float theta = atan(tp.z, tp.x - .45);
			float bend = 1. / max(.50, cos(theta));
			float cm_px = px * 8.;
			for (int i = 0; i < cut_count; i++) {
				vec4 at = cut_at[i];
				vec4 now = cut_now[i];
				float side_k = at.x < 0. ? -1. : 1.;
				vec2 d = vec2((tp.z - at.x) * 8.15 * bend, (tp.y - at.y) * 7.93);
				if (dot(d, d) < 14.) {
					float ca = cos(at.z);
					float sa = sin(at.z);
					float u = d.x * ca + d.y * sa;
					float v = d.y * ca - d.x * sa + .045 * u * u;
					float torn = now.z < .5 ? 1. : .30;
					v += (.34 * torn_a + .13 * torn_b) * torn;
					float t = min(1., abs(u) / at.w);
					float w = now.x * sqrt(1. - t * t) * (1. + .55 * torn_b * torn);
					float blur = .018 + .55 * cm_px;
					float ends = 1. - smoothstep(at.w - blur, at.w + blur, abs(u));
					float g = (1. - smoothstep(-blur, blur, abs(v) - w)) * ends;
					float out_d = length(vec2(max(abs(u) - at.w, 0.), max(abs(v) - w, 0.)));
					if (now.z > 1.5) {
						// Esfolado: a pele saiu em faixas, sem fenda.
						scraped = max(scraped, (1. - smoothstep(.15, .55 + .5 * now.y, out_d)) * smoothstep(.20, .75, .5 + torn_a + .8 * torn_b));
						g *= .22;
					}
					gash = max(gash, g);
					float hole = min(1., abs(v) / max(.02, w));
					gash_h = max(gash_h, g * (1. - hole * hole));
					lip_edge = max(lip_edge, (1. - g) * (1. - smoothstep(.05, .10 + .9 * now.x, out_d)) * (1. - .16 * map_lod) * (now.z > 1.5 ? .3 : 1.));
					bruise += .30 * now.y * (1. - smoothstep(.0, 1.25, out_d)) * (.35 + 1.2 * scr.g);
					// Encharcado em volta: o sangue sobe pelas linhas da pele antes de descer.
					float soak = (1. - smoothstep(-.06, .10 + .40 * now.y, out_d + .55 * torn_a + .25 * torn_b)) * (.16 + .46 * cut_run[i].z) * (.45 + .9 * scr.g) * (1. - .85 * now.w);
					if (soak > blood) {
						blood = soak;
						live = cut_run[i].z;
					}
				}
				vec4 run = cut_run[i];
				if (run.w > .004 && tp.z * side_k > -.42) {
					vec4 warp = cut_warp[i];
					vec2 uv = side_k > 0. ? uv_r : uv_l;
					vec4 ch = channel(warp.w);
					float drop = at.y - tp.y;
					vec2 uv_u = uv + warp.xy * vec2(1. - smoothstep(.25, 1.5, drop), 1. - smoothstep(.0, .85, drop));
					float m = dot(textureLod(blood_maps, vec3(uv_u, BLOOD_RUN), lod), ch);
					float mw = dot(textureLod(blood_maps, vec3(uv_u, BLOOD_RUN), lod + 3.), ch);
					// A pele é irregular: o filete engrossa, afina e falha.
					m += .10 * torn_a;
					float f = film_at(run.x, m, soft);
					// O suor puxa o sangue fino para os lados do filete.
					float veil_k = 1. - smoothstep(run.w * .55 + .22, run.w * .55 + .56, mw);
					float thin = veil_k * (.02 + .08 * run.z + .10 * wet.x) * smoothstep(.18, .95, .9 * scr.g + .5 + torn_a);
					if (run.y > .01) {
						vec2 uv_b = uv + warp.xy * (1. - smoothstep(.15, 1.1, theta * side_k - warp.z));
						f = max(f, film_at(run.y, dot(textureLod(blood_maps, vec3(uv_b, BLOOD_LIE), lod), ch) + .16 * torn_a, soft));
					}
					f = max(f, thin * min(1., run.x * 5.)) * seen;
					// Depois da toalha fica o rosado onde já tinha corrido.
					f = max(f, now.w * .17 * film_at(run.w, m, soft * 2.) * seen);
					live = f > blood ? run.z * (1. - .8 * now.w) : live;
					blood = max(f, blood) + .30 * min(f, blood) * (1. - max(f, blood));
				}
			}
			// Nariz e boca: cada narina corre por si.
			if (nose_run.x + nose_run.y + nose_run.z > .004) {
				vec4 n_r = textureLod(blood_maps, vec3(uv_r, BLOOD_RUN), lod);
				vec4 n_l = textureLod(blood_maps, vec3(uv_l, BLOOD_RUN), lod);
				float f = max(film_at(nose_run.x, n_r.z, soft), film_at(nose_run.y, n_l.z, soft));
				f = max(f, film_at(nose_run.z, site_side.w > 0. ? n_r.w : n_l.w, soft)) * (1. - nose_run.w);
				if (nose_run.w > .02) {
					f = max(f, nose_run.w * max(film_at(nose_run.x * .62, textureLod(blood_maps, vec3(uv_r, BLOOD_LIE), lod).z + .18 * torn_a, soft),
						film_at(nose_run.y * .62, textureLod(blood_maps, vec3(uv_l, BLOOD_LIE), lod).z + .18 * torn_b, soft)));
				}
				// Embaixo do nariz e no lábio o sangue espalha com a respiração.
				float around = max(nose_run.x, nose_run.y) * spot(vec2(tp.z, tp.y - 6.80), vec2(.20, .12)) + max(.6 * nose_run.z, .5 * nose_now.w) * spot(vec2(tp.z, tp.y - 6.60), vec2(.26, .07));
				f = max(f, .46 * smoothstep(.10, .62, around * (.55 + 1.1 * scr.g))) * seen;
				live = f > blood ? nose_live : live;
				blood = max(f, blood) + .30 * min(f, blood) * (1. - max(f, blood));
			}
			float smear = max(film1(rubbed.x, cutm.g, .34), film1(rubbed.y, cutm.b, .34)) * .30;
			if (swipe.w > .001) {
				vec2 offset = vec2(z4.x - (.87 - .82 * swipe.x), tp.y - (7.208 + swipe.y));
				offset.y -= swipe.z * offset.x + .53 * offset.x * offset.x;
				float mass = smoothstep(.002,.26,swipe.w);
				float drag = spot(offset / (.62 + .46 * mass), vec2(.23,.115));
				smear = max(smear, .40 * film1(drag * mass, .62 * min(cutm.g, cutm.b), .30));
			}
			smear *= seen;
			live = mix(live, .30, smear * (1. - blood));
			blood = max(blood, blood + smear * (1. - blood));
			float dots_k = film1(min(.95, spill.w * 1.05), cutm.a + spot(face_uv(vec3(tp.xy, tp.z * (site_side.w > 0. ? 1. : -1.))) - vec2(.354, .41), vec2(.030, .036)), .07 + .06 * map_lod) * .82 * seen;
			if (dots_k > blood) {
				blood = dots_k;
				live = max(live, .45 * spill_wet);
			}
			blood = max(blood, gash * (.55 + .30 * live));
		} else if (COLOR.g > .5) {
			vec4 limb = tp.z > 0. ? limbs[0] : limbs[1];
			// Chutes baixos atingem o vasto lateral acima da patela. No molde,
			// quadril em +0,49 e joelho em -3,69. A mancha acompanha a coxa.
			float thigh = spot(vec2(tp.x - .55, tp.y + 2.48 + .26 * (tp.x - .55)), vec2(.91, 1.03));
			thigh *= smoothstep(-3.64, -3.12, tp.y);
			float calf = spot(vec2(tp.x + .1, tp.y + 5.3), vec2(.7, .95));
			float outer = smoothstep(-.2, .5, (abs(tp.z) - 1.5));
			bruise = (thigh * limb.x + calf * limb.y) * (.45 + .55 * outer);
			// Chute repetido não pinta a perna por igual: o vermelho falha e o meio das manchas fica roxo.
			float patchy = smoothstep(.28, .74, .64 * hn(tp * vec3(2.3, 1.5, 2.3) + skin_phase * 31.) + .36 * hn(tp * 7.3));
			bruise *= .58 + .66 * patchy;
			ripe = .26 + .62 * patchy * smoothstep(.35, .95, max(thigh * limb.x, calf * limb.y));
		} else if (COLOR.r > .5) {
			// Guarda marcada: manchas onde o golpe bateu no osso, nunca o antebraço inteiro de uma cor só.
			float hits = hn(tp * vec3(2.6, 3.4, 2.6) + skin_phase * 23.);
			bruise = (tp.z > 0. ? limbs[0].w : limbs[1].w) * spot(vec2(0., tp.y - 3.0), vec2(1., .6)) * (.10 + .62 * smoothstep(.46, .80, hits + .10 * hn(tp * 11.)));
			ripe = .4;
		} else {
			float x = abs(tp.z);
			bruise = (tp.z > 0. ? limbs[0].z : limbs[1].z) * spot(vec2(x - .95, tp.y - 2.75 + .3 * x), vec2(.75, .62)) * smoothstep(-.4, .5, tp.x);
			float patchy = smoothstep(.28, .74, .64 * hn(tp * vec3(2.4, 2.0, 2.4) + skin_phase * 29.) + .36 * hn(tp * 7.1));
			ripe = .24 + .56 * patchy * smoothstep(.35, .95, bruise);
			bruise *= .60 + .62 * patchy;
		}
	}
	// Vergões: a faixa inclinada do punho ou da canela, vermelha no começo e funda depois.
	float fresh_red = 0.;
	float pale = 0.;
	float weave = .4;
	vec4 torso4 = vec4(1.);
	bool on_torso = COLOR.r < .5 && COLOR.g < .5 && tp.y < 6.58;
	if (welt_count > 0 || spill.x + spill.w > .01 || deposit_count > 0) {
		vec2 body_uv = on_torso ? vec2(.5 - atan(tp.z * site_side.x, tp.x - .12) / 4.6, (6.55 - min(tp.y, 5.66 + .05 * sin(tp.z * 14.))) / 6.4) // o que cai do queixo já chega à garganta correndo
			: (COLOR.r >= .5 ? vec2(tp.z * .19 + .1, tp.x * .21 + tp.y * .13) : vec2(tp.x * .13 + tp.z * .17, tp.y * .15 + .3));
		torso4 = textureLod(body_blood, body_uv + vec2((hn(vec3(tp.z * 2.1, tp.y * 4.7, skin_phase * 31.)) - .5) * .020 * smoothstep(5.2, 5.7, tp.y), 0.), max(0., log2(max(px * 100., .001)) - .3));
		weave = torso4.a;
	}
	for (int i = 0; i < welt_count; i++) {
		vec4 w = welts[i];
		vec3 d = tp - w.xyz;
		if (dot(d, d) > 1.1) continue;
		float turn = sin(w.y * 9. + w.z * 5.) * .7;
		vec2 along = vec2(length(d.xz) * sign(d.z * w.x - d.x * w.z), d.y);
		along = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * along;
		float ragged = .78 + .32 * hn(tp * 6.5 + w.y) + .42 * weave;
		float shape = spot(along, vec2(.46, .27) * (.75 + .5 * w.w) * ragged);
		float old = welt_age[i] * smoothstep(.2, .6, w.w);
		float add = shape * w.w * (.34 + .66 * old) * (.45 + 1.25 * weave);
		ripe = (ripe * bruise + old * add) / max(.001, bruise + add);
		bruise += add;
		fresh_red = max(fresh_red, shape * smoothstep(.03, .4, w.w) * (1. - .75 * old) * (.62 + .85 * weave));
		pale = max(pale, spot(along, vec2(.17, .08)) * (1. - min(1., old * 2.2)) * w.w);
	}
	// O sangue que passou do queixo segue pelo pescoço, contorna o peitoral e chega ao cós.
	if (spill.x + spill.w > .01) {
		// No pescoço a frente é contada pelo lado, porque a garganta fica mais para trás que o peito.
		float throat = smoothstep(5.25, 5.75, tp.y);
		float ahead = on_torso ? mix(smoothstep(.02, .42, tp.x), smoothstep(-.10, .28, tp.x + .30 - .80 * abs(tp.z)) * (1. - smoothstep(6.24, 6.36, tp.y)) * (1. - smoothstep(6.02, 6.12, tp.y) * smoothstep(.95, 1.10, tp.x)), throat) : 1.;
		float body_soft = .06 + .05 * max(0., log2(max(px * 100., .001)));
		float run = on_torso ? film1(.05 + .27 * spill.x + .66 * spill.y - .05 * step(spill.x, .10), torso4.r, body_soft) * step(.06, spill.x) : 0.;
		run *= (.50 + .50 * smoothstep(.0, .45, .05 + .27 * spill.x + .66 * spill.y - torso4.r)) * ahead;
		if (run > blood) {
			blood = run;
			live = spill_wet;
		}
		float reach = on_torso ? 1. : (COLOR.r >= .5 ? .55 * smoothstep(2.0, 3.2, abs(tp.z)) : .34 * smoothstep(-5.5, -1.5, tp.y));
		float drops = film1(min(.95, spill.w * .95 * reach), torso4.g, body_soft) * .86;
		float drag = film1(spill.w * .62 * reach - .06, torso4.b, .30) * .24 * (1. - .7 * smoothstep(5.2, 5.7, tp.y) * step(tp.x, .8));
		live = mix(live, max(live, .40 * spill_wet), step(blood, drops));
		blood = max(blood, max(drops, drag) * ahead);
	}
	// Pontos no molde, presos ao giro do tronco. O núcleo continua úmido
	// depois de secar a borda fina. O filete cresce apenas com volume suficiente.
	if (deposit_count > 0 && on_torso && tp.y > .18 && tp.y < 6.03) {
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
			float radius = (.022 + .118 * mass) * (.62 + .76*fleck);
			// O contato arrasta o sangue numa direção: denso onde encostou, em estrias até sumir.
			float turn = .5 + .9 * sin(phase);
			vec2 smudge = mat2(vec2(cos(turn),-sin(turn)),vec2(sin(turn),cos(turn))) * vec2(x,h) / radius;
			float patch = length(smudge * vec2(.34,.92)) + 1.5 * (torso4.b - .42);
			float trail = min(length(a),length(b)) / ((.008+.10*radius) * (.72 + .58*fleck));
			float bulb = length(pos-run.zw) / (.012+.20*radius);
			float edge = min(trail,bulb);
			float core = (1. - smoothstep(.50,1.31,edge)) * smoothstep(.001,.086,mark.w);
			float thin = (1. - smoothstep(.45,1.55,patch)) * mass * .52;
			float wetness = 1. - smoothstep(1.,11.+38.*mass,age * (1. + .8*min(edge,patch)));
			float add = max(core * .92, thin);
			if (add > blood) {
				blood = add;
				live = wetness;
			}
		}
	}
	// O corner trabalhando: o cotonete e a gaze levam o sangue e deixam o corte apertado, com a borda branca; o gelo
	// fecha os vasos, e a pele fica pálida, rosada na beira e molhada; a vaselina cobre tudo com um brilho grosso.
	vec3 care = care_at(tp);
	if (care.x + care.y + care.z > .001) {
		blood *= 1. - care.z * (.96 - .30 * gash_h);
		gash *= 1. - .48 * care.z;
		live *= 1. - .9 * care.z;
		pale = max(pale, .85 * care.z * lip_edge);
		blood *= 1. - .42 * care.y * (1. - gash);
		bruise *= 1. - .26 * care.x;
		scraped *= 1. - .35 * care.x;
		fresh_red *= 1. - .6 * care.x;
	}
	// O modo reduzido preserva a posição e o relevo da lesão. A
	// saturação de um hematoma não deve parecer um novo sangramento.
	float hurt = clamp(pose.w, 0., 1.);
	float bruise_level = tp.y > 6.05 ? mix(.35,1.,smoothstep(.3,1.,pose.w)) : 1.;
	base = bruise_over(base, bruise * bruise_level, ripe);
	// A pálpebra cheia é mais vermelha que o roxo em volta e recebe menos luz sob a sobrancelha.
	base *= mix(vec3(1.), vec3(.86, .62, .60), lid_skin * smoothstep(.25, .8, eye_e));
	base *= exp(-crease * vec3(.34, .46, .40));
	base *= exp(-scraped * vec3(.03, .40, .36) * hurt);
	base = mix(base, base * vec3(1.06, .60, .57) + vec3(.008, 0., 0.), fresh_red * .78 * hurt);
	base = mix(base, tone.rgb * 1.10, pale * .30 * hurt);
	base *= mix(vec3(1.), vec3(1.08, .80, .76), pose.z * .7);
	// Carne viva no fundo, borda pálida e inchada em volta.
	base = mix(base, base * vec3(1.02, .66, .62) + vec3(.030, .006, .006), .62 * lip_edge);
	base = mix(base, mix(vec3(.31, .040, .034), vec3(.105, .006, .006), gash_h), gash * .96);

	base = mix(base, mix(vec3(dot(base, vec3(.32, .58, .10))), base, .62) * vec3(1.02, 1.05, 1.09) + .012, .72 * care.x);
	base *= 1. + vec3(.05, -.05, -.03) * 4. * care.x * (1. - care.x) * light_skin;

	// --- Suor ---
	float zone = .55 + .45 * smoothstep(-2., 4., tp.y) + .3 * spot(vec2(tp.z, tp.y - 7.75), vec2(.6, .2));
	// Em plano aberto o brilho se concentra nas partes mais altas
	// do músculo, mesmo quando a lente já não distingue uma gota.
	float dry_patches = clamp(.6 + .69*blot - .46*cavity, 0., 1.);
	zone += (.34*pec + .40*shoulder_blade + .24*COLOR.r) * dry_patches;
	float damp_k = clamp(wet.x * zone, 0., 1.) * (1. - max(hair, beard) * .78);
	// O gelo derrete em cima da pele: a área tratada fica molhada mesmo no atleta seco.
	damp_k = max(damp_k, .86 * care.x * (1. - max(hair, beard) * .78));
	// Passagem larga entre a pele seca e a molhada: com o corte curto o suor virava mancha recortada.
	float film = damp_k > 0. ? damp_k * smoothstep(.10, 1.05, hn(tp * vec3(3., 1.6, 3.) + skin_phase * 41.) + damp_k * .55) : 0.;
	film = mix(film, max(film, damp_k * dry_patches), wide);
	// A água com volume: gotas que nascem finas e crescem com o esforço, e as que se soltam e escorrem. O desenho vem
	// pronto de uma folha; a descida segue a gravidade de verdade, então no braço em guarda o suor corre para o cotovelo.
	float bead = 0.;
	float drip = 0.;
	float veil = .5;
	vec3 water_n = vec3(0.);
	if (fine_skin && damp_k > .04 && px < .15) {
		// O mapa do corpo dá mais área ao rosto que às costas: cada região acerta a medida para a gota ter o mesmo tamanho.
		float patch_k = tp.y > 6.12 ? 4.25 : max(COLOR.r, COLOR.g) > .5 ? 9. : tp.x > .1 ? 5.9 : 9.;
		float born = clamp(damp_k * (.90 + .30 * blot), 0., 1.);
		vec4 sheet = beads_seen(UV * patch_k + skin_phase * vec2(5.3, 2.9), born, pixel_dm);
		veil = sheet.w;
		bead = sheet.z;
		water_n = (T * sheet.x + B * sheet.y) * inv * (turn_k < 0. ? -1. : 1.);
		if (damp_k > .30) {
			vec3 across;
			vec3 along;
			vec2 lane = drip_lane(tp, COLOR.r, COLOR.g, across, along);
			vec3 go_u = (p2 * dot(tp_x, across) + p1 * dot(tp_y, across)) / turn_k * dm;
			vec3 go_v = (p2 * dot(tp_x, along) + p1 * dot(tp_y, along)) / turn_k * dm;
			float fall = -dot(go_v, sky);
			float drip_lod = max(0., log2(pixel_dm * float(textureSize(water_map, 0).x) / DRIP_TILE));
			vec4 path = textureLod(water_map, vec3(lane.x / DRIP_TILE + skin_phase * 7.3, lane.y / (2. * DRIP_TILE) + skin_phase * 3.1, 1.), drip_lod);
			// A gota para, junta água e desce de uma vez. Atrás dela o caminho fica molhado e volta a secar.
			float beat = wet.y + .13 * sin(TAU * (wet.y + path.a));
			float since = fract(beat - (fall < 0. ? -1. : 1.) * lane.y * .22 + path.a * 5.);
			float front = smoothstep(0., .005, since) * exp(-since * 52.);
			float behind = exp(-since * 4.6);
			float open_k = mix(1.10, .36, smoothstep(.30, 1., damp_k)) - .34 * front - .20 * behind;
			float soft_k = .05 + .05 * drip_lod;
			drip = smoothstep(open_k - soft_k, open_k + soft_k, path.b * (1. + .55 * max(0., drip_lod - 1.)))
				* smoothstep(.22, .70, abs(fall));
			vec2 lean_k = (path.rg - .498) * 4.016 * (.55 + .45 * front);
			water_n = mix(water_n, (go_u * lean_k.x + go_v * lean_k.y) * (1. + .5 * max(0., drip_lod - 1.)), drip);
			bead = max(bead * (1. - drip), drip);
			film = mix(film, 1., max(drip, .5 * behind * smoothstep(.10, .30, path.b)) * smoothstep(.3, .8, damp_k));
		}
	}
	film *= mix(.62, 1.16, veil);
	n = normalize(mix(n, smooth_n, clamp(film * .5, 0., 1.)));
	if (bead > .001) {
		// A gota é transparente: quem recebe a luz é a pele embaixo dela, e a borda de baixo ainda junta a luz que entrou
		// por cima. Sem desfazer a sombra da inclinação ela parecia uma espinha da cor da pele.
		float flat_lit = .55 + .45 * dot(n, sky);
		n = normalize(n + water_n);
		float drop_lit = .55 + .45 * dot(n, sky);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		base *= mix(1., pow(clamp(flat_lit / max(drop_lit, .15), .45, 2.2), .66), bead);
#else
		base *= mix(1., pow(clamp(flat_lit / max(drop_lit, .15), .45, 1.9), .24), bead);
#endif
	}
	// Sangue fino é transparente e escurece a pele; só o filete grosso cobre.
	// O suor dilui a película que já não corre e devolve um pouco do vermelho.
	float wet_blood = clamp(live + .30 * damp_k * (1. - live), 0., 1.);
	base = blood_over(base, blood * (1. - .22 * damp_k * (1. - live)), wet_blood);

	float rough = mix(.568, .502, face * smoothstep(1.2, 1.5, tp.x));
	rough += (.022 + .131 * (1. - complexion.x)) * face * (1. - scan);
	// Oleosidade aos pedaços: testa, nariz, ombro e peito brilham; antebraço, canela e a pele gasta ficam foscos.
	float oil = .82 * spot(vec2(tp.z, tp.y - 7.62), vec2(.42, .26)) * face + .7 * smoothstep(4.4, 5.3, tp.y) * (1. - face) * (1. - COLOR.g);
	rough += .09 * (hn(tp * 3.3 + 2.) - .5) + .056 * pigment * grain - .06 * oil + .12 * worn;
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
	// O filme de sebo se acumula em ilhas. Os relevos próximos
	// quebram a imagem refletida mesmo antes da primeira gota.
	float sebum = clamp(.50 + 1.45*film_edge_noise + .88*melanin,0.,1.);
	float natural_oil = clamp(complexion.x,.55,1.26);
	oil_map = clamp(oil_map*mix(.59,1.17,sebum)*natural_oil,0.,1.);
	rough += (.5-sebum) * (.092+.048*skin_scale) - gloss*(.022 + .026*blot);
	rough -= .08 * max(height,0.);
	rough = clamp(rough + .069 * fibers * fine_k - .061 * crest - .09 * mouth, .37, .8);
	// O couro liso e oleoso reflete o refletor; onde a raiz aponta a luz se espalha.
	rough += step(.001, flesh.x) * smoothstep(7.5, 8.0, tp.y) * mix(-.075, .05, shaven);
	// Só o filme que cobre a superfície acende o lóbulo estreito.
	// A pele seca mantém um reflexo largo e fraco, mesmo no deltoide.
	// O suor chega primeiro à testa e ao peito e só depois se
	// espalha pelo tronco. Pausa e reprise usam a umidade da ficha do lance.
	float sheen = clamp(film * (.79 + .28*gloss + .23*oil) * (1. - .61*worn),0.,1.);
	// Corpo encharcado: o filme fica contínuo e o refletor aparece inteiro no ombro, no peito e na testa.
	float soaked = smoothstep(.45, 1., wet.x) * sheen;
	rough = mix(rough, mix(.35, .255, soaked), sheen * .92);
	rough += .073*pressed + .09*cavity;
	rough -= .088 * film_edge_noise * damp_k;
	// As concavidades recebem o suor que desce, mas não devolvem
	// o refletor como os planos altos. A película estica ao contrair.
	float high_plane = smoothstep(-.13,.46,dot(n,sky));
	float coated = body_mask*(1.-worn)*(1.-groove);
	rough += coated*(.092*(1.-natural_oil)-.038*high_plane*(.39+.61*pump));
	rough += body_mask * sheen * (.072-.072*sebum);
	// O fundo do sulco não enxerga a treliça: sem isto a prega do ombro virava um fio branco.
	covered_sky = max(covered_sky, max(.48*groove, .88*smoothstep(.0,.030,-sunk))*body_mask);
	// O sangue é espelhado, mas escuro por baixo: o refletor aparece em pontos, não como um véu claro.
	float liquid = max(bead, max(.72 * blood * wet_blood, .52 * lid_ridge * damp_k));
	rough = mix(rough, .25, liquid);
	moisture = max(sheen,liquid) * (1. - max(hair,beard)*.85) * (1. - .45 * blood * wet_blood);
	gleam = bead * (1. - max(hair,beard));
	coat_k = smoothstep(.30, .95, wet.x) * sheen * (1. - max(hair,beard));
	// A vaselina é grossa e guarda o risco do dedo que a passou.
	float salve = care.y > 0. ? care.y * (.74 + .52 * hn(vec3(tp.z * 7., tp.y * 31., tp.x * 7.) + skin_phase * 11.)) : 0.;
	rough = mix(rough, .30, clamp(salve, 0., 1.) * .92);
	moisture = max(moisture, .88 * care.y);
	coat_k = max(coat_k, .80 * care.y);
	base = mix(base, base * .90 + .062, .55 * care.y);
	// A crosta não devolve o brilho do suor. A película nova
	// ainda reflete a luz do teto nas margens do corte.
	rough = mix(rough, .66, blood * (1. - wet_blood));
	moisture *= 1. - .85 * blood * (1. - wet_blood);
	rough = mix(rough, .52, gash);
	moisture *= 1. - .6 * gash;
	// Menisco do sangue fresco e brilho da gota. Derivadas fora dos ramos
	// de ferimento evitam emendas nas quádruplas de pixels da GPU.
	float liquid_h = (2.6 * salve + 1.30 * blood * (.30 + .70 * wet_blood) + .62 * lip_edge - 1.35 * gash_h * gash - .30 * scraped + 1.10 * lid_ridge - 1.02 * crease) * near - (fine_skin ? wrinkle * .96 : 0.);
	vec3 slope = (p2 * dFdx(liquid_h) + p1 * dFdy(liquid_h)) / max(abs(dot(dpx, p2)), 1e-9);
	// Cartilagem fina: de longe a beira da orelha juntava todo o reflexo num risco branco.
	rough = mix(rough, .68, .75 * ear);
	moisture *= 1. - .70 * ear;
	oil_map *= 1. - .70 * ear;
	slope *= .0032 * dm * sign(dot(dpx, p2));
	// Parede do corte e beira do filete: mais em pé que isto o reflexo vira um fio branco de um pixel em volta
	// da ferida. A inclinação para num limite e o degrau perde o brilho, como carne úmida vista de lado.
	float cliff = length(slope);
	slope *= .95 / max(.95, cliff);
	cliff = smoothstep(.42, 1.25, cliff);
	n = normalize(n - slope);
	rough = mix(rough, .66, cliff);
	moisture *= 1. - .82 * cliff;
	oil_map *= 1. - .78 * cliff;
	// Se a curvatura ocupar menos de um pixel, espalhar o reflexo.
	// Evita pontos acesos e apagados na borda da dobra do cotovelo.
	vec3 dn = fwidth(smooth_n);
	rough = sqrt(min(1., rough * rough + min(.104, .39 * dot(dn,dn))));
	rough = mix(rough, .7, max(max(hair, beard),hair_shadow) * .8);
	moisture *= 1. - .92 * hair_shadow;
	oil_map *= 1. - .90 * hair_shadow;
	gore = 1. - max(max(hair, beard) * .85, blood * .80);
	if (shoes) gore = 1.;
	// Luva de exame do árbitro. Os dedos continuam articulados e o
	// limite do material não se desloca quando o antebraço gira.
	if (ref_cuff.z != 0. && abs(tp.z) > 2.95) {
		float at = dot(ref_cuff, vec4(tp.xy,abs(tp.z),1.));
		float glove = smoothstep(-.022,.022,at);
		base = mix(base,ref_glove.rgb * (1. + .6 * (1. - smoothstep(.04,.07,at))),glove);
		rough = mix(rough,.51,glove);
	}
	// Transmissão no pavilhão da orelha e na asa do nariz.
	// Evitar tingir o restante do crânio ou o cabelo a contraluz.
	ear_edge = ear;
	translucency = (.36 * ear + .24 * face * spot(vec2(tp.y-6.95,tp.z),vec2(.14,.165)))
		* (1. - covered_sky) * gore * (.65 + .35*light_skin);
	// O sangue sob a pele espalha mais vermelho que azul. Cavidades,
	// cabelo e tecido escuro recebem menos dessa luz de retorno.
	scatter = clamp((.58 + .20*light_skin + .17*perfusion + .14*rosy)
		* gore * (1.-.65*covered_sky) * (1.-.65*pressed),0.,1.);
	NORMAL = n;
	// A pele molhada fica mais escura e mais viva: a água tira o véu branco da superfície seca.
	base *= mix(vec3(1.), vec3(.915, .890, .875), clamp(film, 0., 1.) * damp_k * (1. - max(hair, beard)));
	// Na dobra o véu branco do reflexo some, e a cor de dentro da pele ficava sozinha: uma mancha laranja na base do pescoço
	// e na virilha. Ali a pele é mais escura e mais cinza, não mais laranja.
	float fold = smoothstep(.18, .75, covered_sky) * body_mask * gore;
	base = mix(base, vec3(dot(base, vec3(.3, .6, .1))) * vec3(1.02, .99, .97), .30 * fold) * (1. - .20 * fold);
	ALBEDO = clamp(base * visibility, vec3(.003), vec3(.92));
	ROUGHNESS = rough;
	SPECULAR = (.23 + (.42 + .16 * smoothstep(.45, 1., wet.x)) * moisture) * (1. - .9 * mouth_in);
	AO = mix(1., ao, .85);
	AO_LIGHT_AFFECT = .5;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	// As caixas de luz compridas são sombreadas pelo motor, fora da light() daqui: é SPECULAR que diz quanto
	// do desenho delas a pele devolve. Seca, um véu largo no ombro; molhada, a faixa da lâmpada inteira.
	// SSS_STRENGTH fica de fora de propósito: com ele, o MSAA e a lente (textura da tela) juntos, o motor
	// perde TODO o brilho da cena. O espalhamento da pele é o da light().
	SPECULAR = (.15 + .11*oil_map + .34*moisture) * (1. - .9*mouth_in) * (1. - .8*max(hair,beard)) * (1. - .55*covered_sky);
	// No contorno a reflexão chega perto de um: sem isto o corpo inteiro ganhava um fio branco em volta.
	SPECULAR *= mix(1., .40, pow(1. - clamp(dot(n, VIEW), 0., 1.), 2.5));
	// As caixas de luz brancas lavam a pele: a cor volta um ponto acima para sair igual à da transmissão (S de .50 a .62).
	ALBEDO = max(mix(vec3(dot(ALBEDO, vec3(.299,.587,.114))), ALBEDO, 1.05), vec3(.003));
#endif
	if (fine_skin && !shoes) {
		// Reflexo dos módulos brancos da treliça na película oleosa.
		// O brilho se move com o olhar da câmera e segue a normal da
		// pele. A abertura angular compensa a distância, sem pontos
		// subpixel. Não precisa de uma textura de reflexão por atleta.
		vec3 rv = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
		vec2 sector = abs(rv.xz);
		float axial = min(sector.x,sector.y);
		float diagonal = .7071*abs(sector.x-sector.y);
		float width = .068 + .082*rough + .38*min(.17,px);
		float panel = 1. - smoothstep(width*.21,width,min(axial,diagonal));
		float softbox = 1. - smoothstep(width*.18,width*1.22,abs(rv.y - .808));
		float lit_film = (.004 + .035*oil_map + .086*moisture) * gore;
		float fresnel = 1. - clamp(dot(VIEW,n),0.,1.);
		float shine = lit_film * softbox * (.17 + .83*panel) * (.76 + fresnel*fresnel);
		// Bancos de iluminação na borda do octógono. A faixa sob
		// o painel percorre o ombro durante o giro, fragmentada pelos
		// poros e pelo suor. Conservar energia ao alargar na distância.
		float spread = .037 + .048*rough + min(.105,px)*.54;
		float bank = 1.-smoothstep(.0,spread,abs(rv.y-.574));
		float coat_glint = (.013 + .030*oil_map + .076*moisture)*(.58+.69*sebum);
		shine += bank * panel * coat_glint * (.067/spread) * gore * (.44 + fresnel);
		// Reflexo largo do anel baixo da arquibancada, interrompido pelos
		// corredores. Só o ângulo rasante o revela no contorno do músculo.
		float stands = 1.-smoothstep(.032,.254,abs(rv.y-.23));
		shine += (.009+.051*oil_map+.091*moisture) * stands * fresnel*fresnel
			* (.47+.53*panel) * gore * coated;
		// Pele seca é fosca: só a parte molhada devolve o desenho das lâmpadas.
		shine *= visibility * (1.-covered_sky) * mix(.10,.78,smoothstep(.12,.75,moisture));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// No GL a emissão entra em sRGB. Aproximar a curva inversa no
		// intervalo escuro e conter o painel para preservar a exposição.
		EMISSION = vec3(.83,.92,1.) * (sqrt(max(0.,shine+.0016))-.04)*.85;
#else
		EMISSION = vec3(.82,.93,1.) * shine;
#endif
	}
	COR_SAIDA
}

// Luz que atravessa a pele: o vermelho avança para a sombra antes do verde e do azul.
void light() {
	float deep = dot(dermis, LIGHT);
	float ndl = mix(dot(NORMAL, LIGHT), deep, gleam);
	// Com o vermelho avançando demais a sombra virava uma faixa laranja de cera: a diferença entre os canais é pequena.
	// Aproxima o painel largo da arena. A curva quadrática só no
	// terminador evita a linha dura que atravessava o nariz e os bíceps.
	vec3 wrap = vec3(.205,.196,.186) * gore + vec3(.131,.067,.042) * scatter + vec3(.042);
	vec3 transport = mix(vec3(ndl),vec3(deep),vec3(.68,.63,.59) * gore);
	vec3 transition = clamp((transport + wrap) / (2. * wrap), 0., 1.);
	vec3 soft = wrap * transition * transition + max(vec3(0.), transport - wrap);
	float through = smoothstep(.16,.91,-deep) * translucency;
	// A pele seca espalha luz de volta para a câmera. O filme de
	// suor reduz essa parcela e concentra o brilho no lóbulo especular.
	float face_light = clamp(dot(NORMAL, VIEW),0.,1.);
	float retro = max(0.,dot(LIGHT, VIEW) - face_light * ndl);
	float diffuse = .823 + .114 * retro * ROUGHNESS * (1. - moisture);
	// Beira da orelha: é a única parte que escapa da sombra da própria cabeça, e virava um risco branco de um pixel.
	// A cartilagem é fina e deixa a luz passar, avermelhada, em vez de devolver tudo.
	// Só vale para a luz de trás e para a beira: aplicada à orelha inteira, ela apagava o refletor e deixava um remendo escuro.
	float thin = max(smoothstep(.10, .30, translucency), smoothstep(.2, .6, ear_edge)) * (1. - smoothstep(-.30, .25, dot(VIEW, LIGHT)))
		* smoothstep(.30, .80, 1. - abs(dot(NORMAL, VIEW)));
	vec3 brim = mix(vec3(1.), vec3(.15, .07, .05), thin);
	DIFFUSE_LIGHT += (soft * diffuse * brim + through * vec3(.20,.060,.036)) * ATTENUATION * LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// A lona clara devolve a luz dos refletores para cima: ela enche por baixo o queixo, o braço e a
		// coxa com o cinza da própria lona, e a sombra da pele deixa de ser só o vermelho que sobra.
		float down = clamp(.5 - .5 * dot(NORMAL, normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz)), 0., 1.);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(.76, .83, .94) * (.16 + .84 * down * down)
			* .190 * (1.-.50*covered_sky) * visibility;
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(1., .74, .70) * .115 * warm_fill * (.35 + .65 * down) * visibility;
		// O ginásio inteiro também se reflete na pele, e na sombra é isso que segura o laranja de dentro dela. Só um fio:
		// mais que isto a pele inteira ganha um leite por cima e vira cera.
		float graze = pow(1. - max(dot(NORMAL, VIEW), 0.), 4.);
		SPECULAR_LIGHT += LIGHT_COLOR * vec3(.90, .94, 1.) * (.0012 + .0026 * graze) * (1. - .6 * down) * (1. - covered_sky) * visibility * gore;
	}
	vec3 lamp = LIGHT;
	vec2 spill_k = vec2(0.);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!LIGHT_IS_DIRECTIONAL) {
		// A caixa de luz da treliça é comprida: o reflexo sai do ponto dela mais perto do espelho da pele, e o suor
		// devolve uma faixa no ombro e na coxa em vez de um ponto. No PC a luz de área do motor faz isso.
		vec3 up = VIEW_MATRIX[1].xyz;
		vec3 mirror = reflect(-VIEW, NORMAL);
		vec2 from = vec2(dot(LIGHT, VIEW_MATRIX[0].xyz), dot(LIGHT, VIEW_MATRIX[2].xyz)) / max(dot(LIGHT, up), .2);
		vec2 seen_at = vec2(dot(mirror, VIEW_MATRIX[0].xyz), dot(mirror, VIEW_MATRIX[2].xyz)) / max(dot(mirror, up), .05);
		from += clamp(seen_at - from, vec2(-.53, -.10), vec2(.53, .10));
		lamp = normalize(VIEW_MATRIX[0].xyz * from.x + up + VIEW_MATRIX[2].xyz * from.y);
		spill_k = vec2(.26, .05);
	}
#endif
	float nl = clamp(dot(NORMAL, lamp), 0., 1.);
	if (nl > 0.) {
		vec3 h = normalize(VIEW + lamp);
		float nh = clamp(dot(NORMAL, h), 0., 1.);
		float vh = clamp(dot(VIEW, h), 0., 1.);
		float nv = max(dot(NORMAL, VIEW), .06);
		float fr = pow(1. - vh, 5.);
		// O lóbulo largo segue a superfície seca. A luz mais estreita
		// está no filme de água e diminui conforme seca o suor.
		float f0 = mix(.023 + .010 * oil_map,.031,moisture);
		f0 += (1. - f0) * .51 * fr;
		vec3 spec = vec3(0.);
		// Dois lóbulos: o brilho largo da pele e o fino da oleosidade e do suor.
		for (int i = 0; i < 2; i++) {
			float r = i == 0 ? max(.51, ROUGHNESS * 1.16) : max(mix(.236, .165, gleam), ROUGHNESS * .686);
			float a = r * r;
			float a2 = a * a;
			float d = nh * nh * (a2 - 1.) + 1.;
			float D = a2 / (PI * d * d);
			float k = a * .5;
			float G = 1. / ((nv * (1. - k) + k) * (nl * (1. - k) + k) * 4.);
			// Lâmpada larga espalha a mesma energia por mais pele.
			D *= a2 / ((a + spill_k.x) * (a + spill_k.y));
			spec += D * G * (i == 0 ? .73 - .16 * moisture : .155 * oil_map + .52 * moisture + .62 * coat_k + .9 * gleam);
		}
		// A luz que vem por trás recorta a silhueta só no lado exposto.
		// A oclusão entre os atletas também modula esse reflexo.
		float edge = pow(1. - min(nv,1.), 2.28);
		float away = 1. - smoothstep(-.58,.34,dot(VIEW,LIGHT));
		float rim = edge * away * (.062 + .046 * oil_map + .088 * moisture) * gore;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		rim *= .55;
#endif
		// Comprime picos isolados no reflexo em vez de estourar um
		// canal inteiro. Gotas preservam o reflexo mais intenso.
		vec3 shine = spec * f0 * nl;
		shine /= 1. + shine * mix(mix(6.7, 4.57, moisture), 2.3, max(gleam, .75 * coat_k));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// No GL as lâmpadas da treliça entram na tela antes do refletor com sombra, sobre a pele ainda escura: o reflexo
		// largo da pele seca virava um leite rosado por cima de tudo. Seca, ela quase não o devolve; molhada, devolve.
		float film = smoothstep(.10, .80, max(moisture, gleam));
		shine *= LIGHT_IS_DIRECTIONAL ? mix(.50, 1., film) : mix(.10, 1., film);
		rim *= mix(.45, 1., film);
		// O brilho da pele seca sai de dentro dela, com a cor dela. Só a água devolve a lâmpada branca.
		shine *= mix(mix(vec3(1.), ALBEDO / max(max(ALBEDO.r, ALBEDO.g), .02), .55), vec3(1.), film);
#else
		float film = smoothstep(.10, .80, max(moisture, gleam));
		shine *= mix(.58, 1., film) * mix(mix(vec3(1.), ALBEDO / max(max(ALBEDO.r, ALBEDO.g), .01), .50), vec3(1.), film);
#endif
		SPECULAR_LIGHT += visibility * (1. - covered_sky) * (shine + rim * sqrt(nl)) * (1. - .94 * thin) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
