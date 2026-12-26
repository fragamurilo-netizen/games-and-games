shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "human_head.gdshaderinc"

// Pele da luta 3D. CUSTOM0.xyz é a posição do vértice no molde (antes das formas do atleta e da
// pose), então marca, suor, tatuagem e pelo ficam presos ao mesmo ponto do corpo.
// COLOR: r braço, g perna, b orelha, a parte interna da boca e do olho.
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D ink_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D face_map : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable; // pele medida na foto, aberta em volta do rosto
uniform float scanned = 0.;
uniform vec3 scan_gain = vec3(1.);
uniform float fine_map = 0.; // mapa na nitidez da foto: já traz fio e poro
uniform vec4 tone : source_color = vec4(.75, .55, .43, 1.);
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
uniform float lash_k = 0.;
uniform float bust_cover = 0.;
uniform float coat = 0.; // camisa por cima: o corpo encolhe e não fura o pano
uniform vec2 trunks = vec2(0.); // cós e barra do calção no molde: a pele recua embaixo do pano
uniform float dm = .44; // unidades da luta por decímetro do molde
uniform float skin_phase = 0.;
uniform vec4 lip_look = vec4(1., 1., 1., 0.); // batom ou lábio da ficha e a força

uniform vec4 expression; // contração, impacto, boca aberta, cansaço
uniform vec4 face_marks;
uniform vec4 body_marks; // costela, coxa, panturrilha e antebraço
uniform vec4 sites;
uniform vec4 flow;
uniform vec4 wet; // suor, fase, sangue de contato, inchaço
uniform vec4 pose = vec4(1., 1., 0., 0.); // lado próximo, perna da frente, clarão e peso das lesões
uniform vec4 pressure_at; // ponto no molde e compressão do golpe
uniform vec4 trace[4];
uniform vec4 welts[12]; // vergões: ponto no molde e força
uniform float welt_age[12]; // 0 acabou de levar, 1 hematoma formado
uniform int welt_count = 0;
uniform vec4 spill = vec4(0.); // sangue no pescoço, no peito, no calção e respingos
uniform float spill_wet = 0.;

varying vec3 tp;
varying float gore;

// Caminho de cada filete no rosto: de onde sai (lado, altura), para que lado termina e quanto desce.
const int RILLS = 8;
const vec4 rill[RILLS] = vec4[RILLS](
	vec4(.34, 7.50, .16, 1.05), vec4(.44, 7.50, .60, 1.30), vec4(.40, 7.50, .40, .95), vec4(.50, 7.52, .70, .90),
	vec4(.07, 7.05, .13, .80), vec4(.00, 7.02, -.10, .85), vec4(.45, 7.06, .52, .85), vec4(.16, 6.74, .20, .55));
// Qual corte alimenta o filete (supercílio, maçã, nariz, boca) e a partir de quanto sangue ele aparece.
const vec2 rill_from[RILLS] = vec2[RILLS](
	vec2(0., .10), vec2(0., .22), vec2(0., .42), vec2(0., .60), vec2(2., .08), vec2(2., .34), vec2(1., .12), vec2(3., .15));

float spot(vec2 q, vec2 radius) {
	vec2 xy = q / radius;
	return exp2(-1.67 * dot(xy, xy));
}

void vertex() {
	tp = CUSTOM0.xyz;
	if (coat > 0. && COLOR.g < .5) {
		float neck = length(vec2((tp.x - .12) * (tp.x > .12 ? 1. : 1.3), tp.z));
		float under = smoothstep(.2, .8, tp.y) * (tp.y > 4.3 && COLOR.r < .5 ? smoothstep(1.0, 1.3, neck) : 1.);
		// No braço vale até a manga curta: ombro em 1,68 e cotovelo em 3,13 para o lado.
		under *= COLOR.r > .02 ? 1. - smoothstep(2.15, 2.45, abs(tp.z)) : 1.;
		// Só até a gola: na cabeça, recuar a pele punha o dente para fora do lábio e o olho no fundo.
		under *= 1. - smoothstep(5.45, 5.85, tp.y);
		VERTEX -= NORMAL * under * coat * dm;
	}
	if (trunks.x > trunks.y && COLOR.r < .5) {
		float under = (1. - smoothstep(trunks.x - .12, trunks.x + .10, tp.y)) * smoothstep(trunks.y, trunks.y + .35, tp.y);
		VERTEX -= NORMAL * under * .075 * dm;
	}
	if (abs(pressure_at.w) > .001) {
		vec3 d = tp - pressure_at.xyz;
		float wave = exp2(-2.4 * dot(d, d)) * pressure_at.w;
		VERTEX -= NORMAL * wave * .085 * dm;
	}
	if (tp.x > .7 && tp.y > 6.4 && tp.y < 7.9 && (wet.w + face_marks.y + face_marks.z + face_marks.w) > .001) {
		// Olho fechado pelo inchaço, maçã do rosto, nariz e lábio.
		vec2 q = vec2(tp.z * pose.x, tp.y);
		float s = wet.w * (.165 * spot(q - vec2(.36, 7.13), vec2(.21, .10)) + .115 * spot(q - vec2(.36, 7.46), vec2(.22, .09)));
		s += .085 * face_marks.y * spot(q - vec2(.52, 7.0), vec2(.24, .16));
		s += .05 * face_marks.z * spot(q - vec2(.03, 7.04), vec2(.14, .14));
		s += .07 * face_marks.w * spot(q - vec2(.10, 6.74), vec2(.18, .10));
		VERTEX += NORMAL * s * dm;
	}
}

float trail(vec2 uv, vec2 line, float width) {
	float d = dot(line, line);
	if (d < .00002) return .2;
	float s = clamp(dot(uv, line) / d, 0., 1.);
	vec2 p = uv - line * s;
	vec2 perp = vec2(line.y, -line.x) * inversesqrt(d);
	float offset = sin(uv.y * 51.) * .0047 + sin(uv.y * 22. - 1.41) * .007;
	p -= perp * offset * s * (1. - s) * 4.;
	float r = width * (.79 - .48 * s + .98 * smoothstep(.948, 1., s) + .15 * cos(uv.y * 91.));
	return length(p) - r;
}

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

void fragment() {
	// Pele que o calção sempre cobre: sem ela, o quadril dobrado não atravessa o pano.
	if (trunks.x > trunks.y && COLOR.r < .5 && tp.y < trunks.x - .03 && tp.y > trunks.y + .5) discard;
	vec4 rel = texture(relief, UV);
	vec3 det = texture(detail, UV).rgb * 2.;
	float px = length(fwidth(tp));
	float near = 1. - smoothstep(.012, .06, px);
	float face = smoothstep(6.0, 6.35, tp.y) * smoothstep(.55, .95, tp.x);
	float ear = COLOR.b;
	// A foto da pele traz a sombra da órbita e o tom amarelado da barba feita. O rosto fica com a
	// textura e perde esse desenho, porque a luz e a ficha do atleta já fazem os dois.
	float det_l = dot(det, vec3(.33));
	float socket = face * spot(vec2(abs(tp.z) - .31, tp.y - 7.27), vec2(.34, .27));
	det = mix(det, vec3(det_l) * vec3(1.03, .99, .97), face * .78);
	det = mix(det, vec3(1.), clamp(socket * .62 + face * .22 + lash_k * .75 * smoothstep(7.05, 6.75, tp.y) * smoothstep(.45, .75, tp.x) * step(5.9, tp.y), 0., .92));
	// O tom medido na foto já é o da pele: a textura do corpo entra só com o relevo dela.
	det = mix(det, vec3(dot(det, vec3(.3, .55, .15))) * vec3(1.03, .99, .97), scanned * .72 * (1. - ear));
	vec3 base = tone.rgb * det;
	float lum = dot(tone.rgb, vec3(.3, .6, .1));
	float light_skin = smoothstep(.06, .38, lum);

	// Variação larga de cor: sangue nas extremidades e no rosto, mais oliva no tronco.
	float blot = hn(tp * 2.1) * .6 + hn(tp * 5.3) * .4 - .5;
	base *= 1. + vec3(.10, .04, .02) * blot;
	float rosy = face * (spot(vec2(abs(tp.z) - .46, tp.y - 7.0), vec2(.26, .2)) * .55 + spot(vec2(tp.z, tp.y - 7.0), vec2(.16, .13)) * .5) + ear * .5;
	base *= mix(vec3(1.), vec3(1.07, .90, .88), rosy * light_skin);
	// Poros e pequenas pintas
	float pore = hn(tp * 46.) * .5 + hn(tp * 93.) * .5 - .5;
	base *= 1. + .10 * pore * near;
	float mole = hh(floor(tp * 5.) + skin_phase * 91.);
	vec3 mc = (fract(tp * 5.) - .5 - .3 * vec3(fract(mole * 71.), fract(mole * 37.), 0.));
	base *= 1. - .38 * step(.975, mole) * (1. - smoothstep(.03, .10, length(mc))) * light_skin;

	// Lábios: o tom da própria pele puxado para o rosa, mais fechado no canto e na linha da boca.
	vec2 lq = vec2(tp.z / .245, (tp.y - 6.605) / (tp.y > 6.605 ? .094 + .022 * smoothstep(.0, .05, abs(tp.z)) : .125));
	float mouth = face * step(1.15, tp.x) * (1. - smoothstep(.72, 1.08, length(lq)));
	vec3 lip_tone = tone.rgb * mix(vec3(.74, .58, .58), vec3(.88, .60, .60), light_skin) * mix(vec3(1.), lip_look.rgb, lip_look.a);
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
	vec2 bump = (rel.rg - .502) * 2. * mix(.60, 1.80, body_look.x);
	float vein = (1. - rel.a) * body_look.y;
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
	vec3 smooth_n = n;
	if (fine_skin && near > .01) {
		// A veia do antebraço e do bíceps tem volume: sobe da pele e pega a luz de lado.
		float h = pore * .55 * mix(1., 1.6 - 1.1 * lash_k, face) + hn(tp * 24.) * .25 + vein * 2.6;
		vec3 g = (p2 * dFdx(h) + p1 * dFdy(h)) / max(abs(dot(dpx, p2)), 1e-9);
		n = normalize(n - g * mix(.0065, .0036, face) * dm * near * sign(dot(dpx, p2)));
	}
	float ao = rel.b;
	ao = mix(ao, 1., .55 * socket + .25 * face);
	// O sulco entre os músculos fecha mais em quem é definido: é ele que desenha o corpo visto de longe.
	float groove = 1. - pow(ao, 1. + 1.5 * body_look.x);
	// A dobra do relevo virada para baixo recebe menos luz do teto: peitoral, costela e gomo do abdome.
	groove = max(groove, body_look.x * .55 * smoothstep(.05, .5, bump.y) * step(UV.x, .999) * (1. - face));
	ao = 1. - groove;
	base *= mix(vec3(1.), mix(vec3(.90, .80, .78), vec3(1.), ao), .9);
	base *= 1. - vein * vec3(.16, .07, .02) * mix(.45, 1., light_skin);
	// Pele não tem uma cor só. Joelho, cotovelo e nó dos dedos são mais escuros e ásperos; palma e sola, mais claras.
	float knee = COLOR.g * spot(vec2(tp.x - .55, tp.y + 3.65), vec2(.62, .58));
	vec3 el = vec3(tp.x, tp.y, abs(tp.z)) - vec3(-.12, 3.49, 3.13);
	float elbow = COLOR.r * exp2(-3.2 * dot(el, el));
	float worn = clamp(knee + elbow, 0., 1.);
	base *= mix(vec3(1.), mix(vec3(.80, .76, .76), vec3(.93, .80, .78), light_skin), worn * .75);
	// Esforço: com o suor e o cansaço o sangue sobe para o rosto, o pescoço, os ombros e o alto do peito.
	float heat = clamp(.55 * wet.x + .6 * expression.w, 0., 1.);
	float flush_zone = smoothstep(4.2, 5.6, tp.y) * (1. - .5 * smoothstep(7.5, 8.2, tp.y)) * (1. - COLOR.g) * mix(1., .55, COLOR.r);
	base *= mix(vec3(1.), vec3(1.07, .90, .88), heat * flush_zone * (.25 + .75 * light_skin) * (.6 + .5 * blot));
	// A cor da ficha vem de retrato de estúdio, mais viva que a pele de verdade. Sob a luz quente da
	// arena ela virava laranja na sombra; aqui volta para o tom medido em pele (azul em um terço do vermelho).
	float skin_l = dot(base, vec3(.30, .59, .11));
	base = mix(vec3(skin_l), base, mix(.74, .82, light_skin));
	base = max(base, vec3(0., 0., base.r * mix(.24, .30, light_skin)));

	// Tatuagem: o pigmento fica sob a pele, um pouco azulado e nunca preto puro.
	if (inked) {
		vec3 iuv = ink_uv(tp, COLOR.r, COLOR.g);
		if (iuv.z > .5) {
			vec2 gx = dFdx(iuv.xy);
			vec2 gy = dFdy(iuv.xy);
			gx.x -= round(gx.x * 2.) * .5;
			gy.x -= round(gy.x * 2.) * .5;
			float k = 1. - textureGrad(ink_map, iuv.xy, gx, gy).r;
			// Traço cheio, sombreado que deixa a pele aparecer e o pigmento gasto de alguns anos.
			k *= .90 + .20 * hn(tp * 9.) - .10 * near * abs(pore);
			base = mix(base, base * vec3(.115, .14, .16) + vec3(.008, .011, .013), smoothstep(.05, .92, k) * .92);
		}
	}

	// Cabelo raspado, raiz do cabelo, barba por fazer e pelo do corpo.
	float hair = hair_cover(tp, ear);
	float beard = beard_cover(tp, ear);
	float grit = hn(tp * vec3(150., 110., 150.));
	float strands = mix(.75, smoothstep(.25, .75, grit), near);
	float comb_line = strands;
	if (tie.w > .0 && hair > .0) {
		vec2 t = pulled(tp);
		comb_line = mix(strands, .45 + .55 * hn(vec3(cos(t.x) * 34., sin(t.x) * 34., t.y * 2.5)), tie.w);
	}
	base = mix(base, hair_tint.rgb * .9, clamp(hair * mix(.80, .94, step(.05, hair_a.x)), 0., 1.) * mix(1., comb_line, .45));
	base = mix(base, beard_tint.rgb * .9, (1. - .8 * scan) * clamp(beard * mix(.52, .86, smoothstep(.01, .05, beard_b.w)), 0., 1.) * mix(1., strands, .5));
	if (body_look.z > .02 && COLOR.r < .5) {
		float chest = spot(vec2(tp.z, tp.y - 4.35), vec2(1.0, .75)) + .75 * spot(vec2(tp.z, tp.y - 2.6), vec2(.16, 1.3));
		chest *= smoothstep(.4, .9, tp.x) * step(tp.y, 5.7) * body_look.z;
		float f = smoothstep(.62, .82, hn(tp * vec3(38., 17., 38.) + vec3(0., 0., sin(tp.y * 9.))));
		base = mix(base, hair_tint.rgb, clamp(chest * f * .75, 0., .8));
	}

	// Sobrancelhas: fios inclinados sobre o arco, que desce com a contração.
	vec3 q = (tp - vec3(.7, 7.283, 0.)) * .5;
	if (q.x > .2 && abs(q.y - .11 - brow_drop) < .1 && abs(q.z) < .33) {
		float u = (abs(q.z) - .154 - .012) / (brow_style.x * 1.12);
		float rise = brow_style.y * (1. - .63 * u * u);
		float d = q.y - (.108 + brow_drop + rise + brow_style.z * u - .020 * smoothstep(.3, 1., u));
		float span = brow_style.w * .92 * (1. - .30 * u) * (1. - .8 * pow(abs(u), 5.));
		// Fio que nasce embaixo e deita para fora; perto da borda só alguns fios passam da linha.
		float fib = hn(vec3(u * 34. - d * 420., d * 40., q.z > 0. ? 3. : 9.));
		float cut = q.z > 0. ? brow_trim.y : brow_trim.z;
		float gap = cut * (1. - smoothstep(.03, .08, abs(u - .45 - 2.7 * d)));
		float across = abs(d) / max(span, .001);
		float k = (1. - smoothstep(.25, 1.25, across)) * mix(.75, smoothstep(.12, .62, fib + .35 - .45 * across), near);
		k *= (1. - smoothstep(.70, 1.08, abs(u))) * (1. - gap);
		base = mix(base, brow_tint.rgb * (.8 + .4 * fib), clamp(k * 1.15, 0., .9) * (1. - .85 * scan));
	}

	// Pálpebra e canto do olho: a linha dos cílios.
	vec2 eye = vec2(abs(tp.z) - .31, tp.y - 7.283);
	float lash = spot(eye - vec2(.01, .07 - .9 * eye.x * eye.x), vec2(.17, .018));
	base *= 1. - mix(.45, .75, lash_k) * lash * step(1.2, tp.x) * (1. - scan);

	// --- Lesões ---
	float bruise = 0.;
	float swell_tint = 0.;
	float stain = 0.;
	float fresh = 0.;
	float grain_v = hh(floor(tp * 58.));
	if (pose.w > .001 || dot(sites, vec4(1.)) > 0. || wet.z > .001) {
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
			swell_tint = front * orbital * max(face_marks.x, wet.w);
			for (int i = 0; i < 4; i++) {
				if (sites[i] < .001 || front <= 0.) continue;
				vec2 anchor = vec2(.20, .118);
				if (i == 1) anchor = vec2(.225, -.10);
				if (i == 2) anchor = vec2(.030, -.105);
				if (i == 3) anchor = vec2(.077, -.262);
				vec2 d = f2 - anchor;
				float size = smoothstep(0., .36, sites[i]);
				float moist = smoothstep(0., .36, flow[i]);
				vec2 w = vec2(d.x, d.y - d.x * (i == 0 ? -.21 : .41) - .0024 * sin(143. * d.x));
				bruise += .51 * size * spot(w, vec2(.089, .033));
				float crisp = clamp(px * .26, .0014, .012);
				float rad = .0038 + .0056 * size;
				float cut = (1. - smoothstep(.31 * rad, rad + crisp, length(w * vec2(.124, 1.)))) * (.58 + .42 * size);
				float width = .0034 + .0062 * moist + .0030 * size;
				vec2 move = vec2(-.32, .47);
				if (i == 0) d.x -= smoothstep(0., .068, -d.y) * (.038 + .49 * (q.x - .335) - .024 * smoothstep(.155, .319, -d.y));
				if (i == 1) d.x += .027 * smoothstep(0., .225, -d.y);
				if (i == 2) d.x -= .011 * smoothstep(0., .14, -d.y);
				float stream = 1. - smoothstep(-.001, crisp + .001, trail(d, trace[i].xy * move, width));
				float wash = 1. - smoothstep(-.002, .008 + crisp, trail(d, trace[i].zw * move, width * .86));
				float smear = size * (.25 + .75 * moist) * .62 * spot(d + vec2(.0, .06), vec2(.075, .11)) * smoothstep(.42, .66, hn(tp * vec3(17., 6., 21.)));
				// Segundo filete, mais fino, que abre caminho ao lado do primeiro.
				vec2 split = d + vec2(.022 + .014 * float(i), .012);
				stain = max(stain, front * size * moist * .85 * (1. - smoothstep(-.001, crisp + .001, trail(split, trace[i].xy * move * vec2(1.35, .72), width * .55))));
				float blood = max(max(cut, smear), max(stream * (.5 + .45 * moist), wash * (.29 + .17 * grain_v)));
				stain = max(stain, blood * front);
				fresh = max(fresh, moist * front * max(.6 * cut, stream));
			}
		} else if (COLOR.g > .5) {
			float lead = step(0., tp.z * pose.y);
			float thigh = spot(vec2(tp.x - .75, tp.y + 1.7), vec2(.95, 1.15));
			float calf = spot(vec2(tp.x + .1, tp.y + 5.3), vec2(.7, .95));
			float outer = smoothstep(-.2, .5, (abs(tp.z) - 1.5));
			bruise = lead * (thigh * body_marks.y + calf * body_marks.z) * (.45 + .55 * outer);
		} else if (COLOR.r > .5) {
			bruise = body_marks.w * .6 * spot(vec2(0., tp.y - 3.0), vec2(1., .6));
		} else {
			float x = tp.z * pose.x;
			bruise = body_marks.x * spot(vec2(x - .95, tp.y - 2.75 + .3 * x), vec2(.75, .62)) * smoothstep(-.4, .5, tp.x);
			if (wet.z > .006) {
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
	// Sangue que desce do rosto: pescoço, sulco do peito e abdome, com filetes presos ao corpo.
	if (spill.x + spill.w > .02 && COLOR.g < .5 && COLOR.r < .5 && tp.y > -.2) {
		float seed_p = skin_phase * 41.;
		float ahead = smoothstep(.15, .55, tp.x);
		float low = mix(5.75, .35, smoothstep(.0, 1., spill.y));
		float film = 0.;
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float gate = smoothstep(.05 + .15 * fi, .30 + .15 * fi, spill.x);
			float lane = (fract(sin(seed_p + fi * 12.9) * 437.5) - .5) * .95;
			// Contorna o peitoral, entra no meio e segue reto até o umbigo.
			lane = mix(lane, lane * .35, smoothstep(5.0, 3.7, tp.y));
			lane += .05 * sin(tp.y * 3.1 + seed_p + fi) + .025 * sin(tp.y * 9. + fi * 3.);
			float stop = low + 1.6 * fract(sin(seed_p * 1.7 + fi * 7.3) * 91.7) * (1. - spill.y);
			float width = (.026 + .034 * spill.x) * (.7 + .5 * hn(vec3(fi, tp.y * 2.2, seed_p)));
			float run = (1. - smoothstep(width * .55, width + px, abs(tp.z - lane))) * smoothstep(stop, stop + .12, tp.y) * smoothstep(6.55, 6.2, tp.y);
			film = max(film, run * gate);
		}
		// A barba, o queixo e o pescoço ficam lavados; no peito sobra a película esfregada pela guarda.
		float smearing = smoothstep(.58, .84, hn(tp * vec3(3.5, 5., 6.5) + seed_p) * (.55 + .75 * spill.x)) * smoothstep(5.0 - 1.6 * spill.y, 6.1, tp.y) * smoothstep(6.75, 6.3, tp.y);
		film = max(film, smearing * .45 * smoothstep(.12, .5, spill.x));
		float dots = smoothstep(.90 - .13 * spill.w, .93, hn(tp * vec3(17., 12., 17.) + seed_p)) * smoothstep(.1, .5, spill.w) * smoothstep(1.4, 3.4, tp.y);
		film = max(film * ahead, dots * .85 * ahead);
		stain = max(stain, film);
		fresh = max(fresh, film * spill_wet * .55);
	}
	// Rosto cortado por muito tempo: filetes que descem de cada corte e contornam olho, nariz e boca, e por
	// baixo a película fina que a luva e o antebraço espalham. A pele continua aparecendo entre eles.
	float thin = 0.;
	if (spill.x > .06 && tp.y > 6.05 && tp.x > .45) {
		vec2 f = vec2(tp.z * pose.x, tp.y);
		float ahead = smoothstep(.45, .8, tp.x);
		float lines = 0.;
		for (int i = 0; i < RILLS; i++) {
			vec4 lane = rill[i];
			float source = sites[int(rill_from[i].x)];
			float gate = smoothstep(rill_from[i].y, rill_from[i].y + .22, spill.x) * smoothstep(.02, .16, source);
			if (gate <= 0.) continue;
			float run = (lane.y - f.y) / lane.w * mix(1.9, 1., gate);
			if (run < 0. || run > 1.) continue;
			float seed_r = float(i) * 5.7 + skin_phase * 23.;
			float cx = lane.x + (lane.z - lane.x) * smoothstep(0., .8, run) + .022 * sin(f.y * 13. + seed_r) + .012 * sin(f.y * 31. + seed_r * 2.3);
			float w = (.012 + .016 * hn(vec3(seed_r, f.y * 5., 2.))) * (1.25 - .5 * run) * (.7 + .5 * spill.x) + .014 * smoothstep(.93, 1., run);
			lines = max(lines, (1. - smoothstep(w * .55, w + px, abs(f.x - cx))) * gate);
		}
		float side_f = mix(.40, 1., smoothstep(-.30, .35, f.x));
		float streak = hn(tp * vec3(5., 2.1, 8.) + 9. + skin_phase * 7.) * .62 + hn(tp * vec3(17., 6., 23.)) * .38;
		float cover = (.02 + .30 * spill.x) * side_f * smoothstep(8.0, 7.5, tp.y);
		thin = smoothstep(1. - cover - .22, 1. - cover + .12, streak) * smoothstep(.15, .6, spill.x) * ahead;
		float sockets = 1. - spot(vec2(abs(tp.z) - .31, tp.y - 7.283), vec2(.17, .075));
		thin *= sockets * (1. - hair);
		stain = max(stain, lines * ahead * sockets * .92);
		fresh = max(fresh, lines * ahead * (.30 + .6 * spill_wet));
	}
	float mottled = clamp(bruise * (.75 + .6 * hn(tp * 7.)), 0., 1.);
	vec3 flush = base * vec3(1.04, .50, .47) + vec3(.012, .001, .003);
	vec3 plum = base * vec3(.40, .20, .33) + vec3(.012, .002, .010);
	float hurt = clamp(pose.w, 0., 1.);
	base = mix(base, mix(flush, plum, smoothstep(.35, 1., mottled + .25 * swell_tint)), .85 * hurt * smoothstep(0., .75, mottled));
	base = mix(base, base * vec3(1.10, .60, .56) + vec3(.010, 0., 0.), fresh_red * .80 * hurt);
	base = mix(base, tone.rgb * 1.12, pale * .35 * hurt);
	base *= mix(vec3(1.), vec3(1.08, .80, .76), pose.z * .7);

	// --- Suor ---
	float zone = .55 + .45 * smoothstep(-2., 4., tp.y) + .3 * spot(vec2(tp.z, tp.y - 7.75), vec2(.6, .2));
	float damp_k = clamp(wet.x * zone, 0., 1.) * (1. - hair * .7);
	// Passagem larga entre a pele seca e a molhada: com o corte curto o suor virava mancha recortada.
	float film = damp_k * smoothstep(.10, 1.05, hn(tp * vec3(3., 1.6, 3.) + vec3(0., wet.y, 0.)) + damp_k * .55);
	float bead = 0.;
	if (fine_skin && near > .01 && damp_k > .05) {
		vec3 c = tp * vec3(15., 11., 15.);
		vec3 id = floor(c);
		float r = hh(id + 17.);
		vec3 o = fract(c) - vec3(.3 + .4 * fract(r * 17.), .3 + .4 * fract(r * 53.), .3 + .4 * fract(r * 91.));
		bead = step(1. - .5 * damp_k, r) * (1. - smoothstep(.10, .26, length(o))) * near;
		// Fios de suor que escorrem da têmpora, do peito e das costas.
		float lane = tp.z * 7. + tp.x * 3. + .5 * sin(tp.y * 3. + tp.z * 5.);
		float r2 = hh(vec3(floor(lane), 3., floor(skin_phase * 91.)));
		float run = fract(tp.y * .28 + wet.y * .5 + r2);
		bead = max(bead, step(.62, r2) * damp_k * (1. - smoothstep(.02, .1, abs(fract(lane) - .5))) * smoothstep(.55, .98, run) * near);
	}
	n = normalize(mix(n, smooth_n, film * .5));
	if (bead > 0.) {
		vec3 g = (p2 * dFdx(bead) + p1 * dFdy(bead)) / max(abs(dot(dpx, p2)), 1e-9);
		n = normalize(n - g * .006 * dm * sign(dot(dpx, p2)));
	}
	// Sangue fino é transparente e escurece a pele; só o filete grosso cobre.
	base *= exp(-(stain * 1.05 + thin * .55) * vec3(.34, 1.70, 1.45));
	vec3 fluid = mix(vec3(.180, .010, .010), vec3(.40, .012, .012), fresh);
	base = mix(base, fluid, smoothstep(.38, .92, stain) * .95);

	float rough = mix(.60, .52, face * smoothstep(1.2, 1.5, tp.x));
	// Oleosidade aos pedaços: testa, nariz, ombro e peito brilham; antebraço, canela e a pele gasta ficam foscos.
	float oil = spot(vec2(tp.z, tp.y - 7.62), vec2(.42, .26)) * face + .7 * smoothstep(4.4, 5.3, tp.y) * (1. - face) * (1. - COLOR.g);
	rough += .09 * (hn(tp * 3.3 + 2.) - .5) + .05 * (hn(tp * 13.) - .5) - .06 * oil + .12 * worn;
	rough = mix(rough, .31, film);
	rough = mix(rough, .16, max(bead, fresh * stain));
	rough = mix(rough, .7, max(hair, beard) * .8);
	gore = 1. - max(max(hair, beard) * .85, stain);
	if (shoes) gore = 1.;
	NORMAL = n;
	ALBEDO = clamp(base * (1. - .14 * damp_k), vec3(.003), vec3(.92));
	ROUGHNESS = rough;
	SPECULAR = .34 + .34 * damp_k;
	AO = mix(1., ao, .85);
	AO_LIGHT_AFFECT = .5;
}

// Luz que atravessa a pele: o vermelho avança para a sombra antes do verde e do azul.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Com o vermelho avançando demais a sombra virava uma faixa laranja de cera: a diferença entre os canais é pequena.
	vec3 wrap = vec3(.25, .18, .15) * gore;
	vec3 soft = clamp((ndl + wrap) / ((1. + wrap) * (1. + wrap)), 0., 1.);
	DIFFUSE_LIGHT += soft * ATTENUATION * LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		// A lona clara devolve a luz dos refletores para cima: ela enche por baixo o queixo, o braço e a
		// coxa com um tom frio, e a sombra da pele deixa de ser só o vermelho que sobra.
		float down = clamp(.5 - .5 * dot(NORMAL, normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz)), 0., 1.);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(.62, .70, .82) * (.25 + .75 * down * down) * .085;
	}
	float nl = clamp(ndl, 0., 1.);
	if (nl > 0.) {
		vec3 h = normalize(VIEW + LIGHT);
		float nh = clamp(dot(NORMAL, h), 0., 1.);
		float vh = clamp(dot(VIEW, h), 0., 1.);
		float nv = max(dot(NORMAL, VIEW), .06);
		float fr = pow(1. - vh, 5.);
		float f0 = .028 + .97 * fr * .55;
		vec3 spec = vec3(0.);
		// Dois lóbulos: o brilho largo da pele e o fino da oleosidade e do suor.
		for (int i = 0; i < 2; i++) {
			float r = i == 0 ? min(1., ROUGHNESS * 1.25) : ROUGHNESS * .62;
			float a = r * r;
			float a2 = a * a;
			float d = nh * nh * (a2 - 1.) + 1.;
			float D = a2 / (PI * d * d);
			float k = a * .5;
			float G = 1. / ((nv * (1. - k) + k) * (nl * (1. - k) + k) * 4.);
			spec += D * G * (i == 0 ? .82 : .18 * gore);
		}
		SPECULAR_LIGHT += spec * f0 * nl * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
