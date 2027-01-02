shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;
#include "cor_saida.gdshaderinc"
// Água arrancada pela pancada: véu de gotas finíssimas que freiam no ar e pairam na contraluz, gotas que voam em arco e
// fios que esticam, criam contas e se partem. Tudo sai da semente e da idade do lance (`burst_time`), sem guardar estado:
// a reprise lenta mostra a mesma nuvem, parada, para a frente ou para trás. Quem preenche é sweat_burst.gd.
// Medidas em U (1 U = 25 cm). O arrasto e a velocidade de queda são os da água de verdade para cada diâmetro.
uniform vec3 burst_core : source_color, color_conversion_disabled = vec3(0.); // centro da cabeça, ou do membro
uniform vec3 burst_touch : source_color, color_conversion_disabled = vec3(0.); // onde a luva encostou
uniform vec3 burst_way : source_color, color_conversion_disabled = vec3(1., 0., 0.); // para onde o golpe empurra
uniform vec3 burst_spin : source_color, color_conversion_disabled = vec3(0.); // giro que o golpe deu na cabeça
uniform vec3 burst_body : source_color, color_conversion_disabled = vec3(.40, .52, .40); // meia medida do volume molhado
uniform vec3 burst_wind : source_color, color_conversion_disabled = vec3(0.); // o ar que o golpe levou junto
uniform float burst_time = 0.;
uniform float burst_shutter = .004; // quanto de luta cabe na exposição do quadro
uniform float burst_luck = 0.;
uniform float burst_speed = 20.; // U/s
uniform float burst_share = 1.; // quanto das gotas sai
uniform float burst_heft = 0.; // 1 na pancada que apaga
uniform float burst_hair = 0.; // cabelo comprido e molhado joga mais fio, e mais tarde
uniform float burst_guard = 0.; // 1: parou no braço, a água abre em coroa
uniform float burst_flat = 0.; // 1: levantou da lona
uniform float burst_red = 0.; // quanto é sangue
uniform float burst_drops = 400.;
uniform float burst_threads = 12.;
uniform float burst_glow = 1.;

const float FALL = 39.24;
const float MILI = .004;
// Caixas de luz da treliça e a força de cada uma, como em arena_render.gd. A água brilha quando a luz está atrás dela.
const vec3 LAMP_A = vec3(0., 30., -15.);
const vec3 LAMP_B = vec3(0., 30., 8.);
const vec3 LAMP_C = vec3(20., 26., -4.);
const vec3 LAMP_D = vec3(-20., 26., -4.);

varying vec2 spot; // lugar no desenho, em raios da gota
varying float reach; // metade do rastro, em raios
varying float sort; // 0 gota, 1 fio, 2 véu
varying vec3 tone;
varying float seen_k;
varying vec2 lean; // para onde o rastro aponta na tela
varying float big; // pontos da tela no raio da gota
varying vec4 knot; // no fio: conta ao longo dele, raios por conta, raio do fio e da conta
varying float torn; // 0 fio inteiro, 1 só contas

vec4 lots(float n, float k) {
	vec4 p = fract(vec4(n + 1.) * vec4(.1031, .1030, .0973, .1099) + vec4(.17, .39, .71, .93) * (burst_luck + k * 7.13));
	p += dot(p, p.wzxy + 33.33);
	return fract((p.xxyz + p.yzzw) * p.zywx);
}

vec3 fly(vec3 from, vec3 v, float k, float t) {
	float go = (1. - exp(-k * t)) / k;
	return from + v * go + (burst_wind - vec3(0., FALL / k, 0.)) * (t - go);
}

// De onde a água sai, com que velocidade e quanto depois do contato.
void launch(vec4 a, vec4 b, vec4 c, out vec3 from, out vec3 v, out float late) {
	vec3 u = normalize(cross(burst_way, abs(burst_way.y) < .9 ? vec3(0., 1., 0.) : vec3(0., 0., 1.)));
	vec3 w = cross(u, burst_way);
	float turn = a.x * 6.2832;
	vec3 ring = u * cos(turn) + w * sin(turn);
	float crown = mix(mix(.30, .18, burst_hair), 1., max(burst_guard, burst_flat));
	if (a.y < crown) {
		// Coroa: a água presa entre a luva e a pele espirra para os lados e um pouco para trás.
		from = burst_touch + ring * burst_body.x * (.22 + .50 * a.z);
		v = ring * (.42 + .50 * b.x) + burst_way * (.10 - .34 * b.y) + vec3(0., .05 + .24 * b.z, 0.);
		v = mix(v, vec3(ring.x + ring.z * .4, .30 + .75 * b.y, ring.y) * (.35 + .5 * b.x), burst_flat);
		late = .010 * b.w;
	} else if (a.y < crown + (1. - crown) * mix(.74, .50, burst_hair)) {
		// Do outro lado a pele para de uma vez e a água segue: sai em leque na direção do golpe.
		float open = sqrt(a.z) * 1.42;
		vec3 n = burst_way * cos(open) + ring * sin(open);
		from = burst_core + n * burst_body;
		v = burst_way * (.58 + .55 * b.x) + n * (.20 + .36 * b.y) + vec3(0., .02 + .22 * b.z, 0.);
		late = .003 + .030 * b.w * b.w;
	} else {
		// Cabelo e alto da cabeça: solta depois, quando ela já freou.
		float tall = .18 + .82 * a.z;
		float wide = sqrt(max(0., 1. - tall * tall));
		vec3 n = vec3(cos(turn) * wide, tall, sin(turn) * wide);
		late = .010 + .085 * b.w;
		from = burst_core + n * burst_body * (1.06 + .30 * burst_hair) + burst_way * burst_speed * .010 * (1. - exp(-22. * late));
		v = burst_way * (.40 + .52 * b.x) + n * (.26 + .40 * b.y) + vec3(0., .16 * b.z, 0.);
	}
	v += (c.xyz - .5) * .30;
	v = v * burst_speed + cross(burst_spin, from - burst_core);
}

float caught(vec3 at, vec3 look, vec3 lamp) {
	float c = dot(look, normalize(lamp - at));
	return pow(1.60 - 1.5 * c, -1.5);
}

void vertex() {
	float id = VERTEX.x;
	sort = UV.x;
	vec4 a = lots(id + sort * 4096., 0.);
	vec4 b = lots(id + sort * 4096., 1.);
	vec4 c = lots(id + sort * 4096., 2.);
	vec3 from;
	vec3 v;
	float late;
	vec3 at = vec3(0.);
	vec3 before = vec3(0.);
	float half_w = 0.;
	float mm = 1.;
	bool gone = false;
	float fade = 1.;
	knot = vec4(0.);
	torn = 0.;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	// O rastro de cada gota é o que ela andou com o obturador aberto.
	if (sort < .5) {
		// Metade do lote é névoa de um a três décimos de milímetro; a outra são gotas que o olho separa.
		// A água não sai espalhada por igual: cada dedo do leque leva um punhado de gotas pelo mesmo caminho, e a mais
		// pesada fica para trás. É o que separa um jato de suor de uma chuva de faíscas.
		bool dust = id >= burst_drops * .46;
		float pack = dust ? 14. : 9.;
		float finger = floor(id / pack);
		a = lots(finger, dust ? 20. : 10.);
		b = lots(finger, dust ? 21. : 11.);
		vec4 own = lots(id, 3.);
		vec4 luck = lots(id, 4.);
		c = lots(finger, dust ? 22. : 12.);
		mm = dust ? mix(.05, .24, own.w * own.w) : mix(.28, 3.2, pow(own.w, 3.6)) * (1. + .30 * burst_heft);
		launch(a, b, c, from, v, late);
		late += .007 * luck.w;
		from += (luck.xyz - .5) * .09;
		float t = burst_time - late;
		// O número da gota decide quem entra: com pouca água cada dedo perde gotas, não some inteiro.
		gone = t <= 0. || luck.x * .999 > burst_share;
		v *= mix(1.20, .68, smoothstep(.3, 3.2, mm)) * (.34 + .86 * own.x) * (.70 + .60 * b.w);
		v += (own.yzw - .5) * vec3(1., 1., -1.) * burst_speed * (dust ? .34 : .13);
		float k = 2.45 * pow(mm, -1.05);
		t = max(t, 0.);
		at = fly(from, v, k, t);
		before = fly(from, v, k, max(0., t - burst_shutter));
		if (dust) {
			// O ar atrás da luva gira: a névoa para em redemoinho, não em linha.
			vec3 eddy = vec3(sin(at.y * 5.1 + a.w * 3. + t * 7.), .5 * sin(at.x * 4.3 + b.w * 3.), cos(at.y * 4.7 + a.x * 3. - t * 6.)) * .16 * smoothstep(.02, .45, t);
			at += eddy;
			before += eddy;
		}
		float life = dust ? mix(.20, .95, luck.z * luck.z) * (.75 + .5 * burst_heft) : mix(.45, 1.15, luck.z);
		fade = (1. - smoothstep(life * .45, life, t)) * smoothstep(0., .005, t) * (dust ? mix(.55, 1.5, luck.y) : mix(.40, 1.20, luck.y));
		gone = gone || t >= life || at.y < .015;
		half_w = mm * MILI * .5 * (dust ? 3. : 1.7);
	} else if (sort < 1.5) {
		// Fio: a ponta sai mais depressa que a raiz, e a direção muda enquanto a cabeça gira. Por isso ele abre em arco.
		a.y = mix(mix(.30, .18, burst_hair) + .02, 1., a.y);
		a.y = max(a.y, step(.5, max(burst_guard, burst_flat)) * a.y);
		launch(a, b, c, from, v, late);
		late *= .6;
		float t = burst_time - late;
		gone = t <= 0. || id >= burst_threads * burst_share;
		t = max(t, 0.);
		float s = VERTEX.y;
		vec4 d = lots(id, 9.);
		vec3 axis = normalize(d.xyz - .5 + vec3(0., .6 * sign(d.w - .5), 0.));
		float sweep = (.05 + .17 * d.z) * (d.w > .5 ? 1. : -1.);
		float slow = mix(.86, .96, d.x);
		vec3 wave = normalize(cross(v, axis) + vec3(1e-4));
		float turns = mix(3., 9., d.y);
		mm = mix(.6, 1.7, d.w * d.w) * (1. + .3 * burst_heft);
		float k = 1.9;
		vec3 pts[2];
		vec3 run = vec3(0.);
		for (int i = 0; i < 2; i++) {
			float q = s + .03 * float(i);
			vec3 vq = v * mix(slow, 1.04, q);
			vq += cross(axis, v) * sweep * sin((q - .4) * (2.2 + 4.5 * d.y));
			pts[i] = fly(from + normalize(v) * q * .13, vq, k, t) + wave * sin(q * turns + a.x * 6.28) * (.006 + .30 * t) * .5;
			if (i == 0) before = fly(from + normalize(v) * q * .13, vq, k, max(0., t - burst_shutter)) + wave * sin(q * turns + a.x * 6.28) * (.006 + .30 * t) * .5;
		}
		at = pts[0];
		run = (pts[1] - pts[0]) / .03; // U por volta inteira do fio
		float long_u = max(length(run), .02);
		float nb = floor(mix(6., 15., fract(d.y * 5.3)));
		float cut = mix(.010, .028, fract(d.z * 3.7));
		torn = smoothstep(.45, 1.25, t / cut);
		// O fio afina enquanto estica; a conta guarda a água do pedaço dela.
		float thin = mm * MILI * .5 * 1.5 * sqrt(clamp(.20 / long_u, .06, 1.));
		float ball = mm * MILI * .5 * 1.9 * (.7 + .5 * sin(s * 31. + a.x * 9.));
		half_w = max(ball, thin);
		knot = vec4(s * nb + 32. * floor(a.w * 61.), long_u / nb / max(half_w, 1e-4), thin, ball);
		float life = mix(.12, .34, b.z) * (1. + .5 * burst_heft);
		fade = (1. - smoothstep(life * .5, life, t)) * smoothstep(0., .008, t) * smoothstep(0., .06, s) * smoothstep(1., .94, s);
		gone = gone || t >= life || at.y < .015;
	} else {
		// Véu: a névoa que não se separa em gotas, um sopro que cresce e para.
		launch(vec4(a.x, mix(.20, .95, a.y), a.zw), b, c, from, v, late);
		float t = max(0., burst_time - late * .5);
		gone = burst_time <= late * .5 || id >= 64. * burst_share;
		float k = 12. + 16. * b.x;
		at = fly(from, v * (.06 + .90 * c.x), k, t) + vec3(0., FALL * .8 * t * t / (1. + 9. * t) * .35, 0.);
		before = at;
		float life = mix(.22, .70, b.y) * (.7 + .5 * burst_heft);
		fade = (1. - smoothstep(life * .25, life, t)) * smoothstep(0., .02, t) / (1. + 5.5 * t);
		gone = gone || t >= life;
		half_w = (.16 + .18 * c.w + (.42 + .40 * burst_heft) * (1. - exp(-7. * t))) * (1. + .75 * burst_flat);
		// O corpo que cai empurra o ar para os lados: o pó corre rente à lona antes de subir.
		at = mix(at, vec3(mix(burst_touch.xz, at.xz, 1.9), .10 + .34 * half_w + .30 * (at.y - burst_touch.y)).xzy, burst_flat);
	}

	vec3 seat = (VIEW_MATRIX * vec4(at, 1.)).xyz;
	vec3 past = (VIEW_MATRIX * vec4(before, 1.)).xyz;
	float dot_size = 2. * -seat.z / (VIEWPORT_SIZE.y * LENTE);
	vec3 ray = normalize(seat);
	vec3 look = normalize(at - eye);
	// Espalhamento para a frente: contra a luz da treliça a gota acende, a favor dela quase some.
	float light_k = caught(at, look, LAMP_A) * 1.25 + caught(at, look, LAMP_B) * .55 + (caught(at, look, LAMP_C) + caught(at, look, LAMP_D)) * .45;
	light_k *= .86;
	tone = vec3(.90, .955, 1.) * clamp(light_k, .35, 2.6) * burst_glow;
	float red_k = step(fract(a.z * 13.7 + c.x), burst_red);
	// Sangue de verdade é escuro: só a borda fina contra a luz fica vermelha viva.
	tone = mix(tone, vec3(.33, .017, .021) * (.50 + .42 * min(light_k, 1.7)), red_k);
	// Da lona sobe pó com a água: mais quente e menos brilhante do que a névoa.
	tone = mix(tone, vec3(.80, .76, .69) * (.55 + .45 * light_k), burst_flat * step(1.5, sort) * (1. - red_k));

	if (gone) {
		VERTEX = vec3(0., 0., 10.);
		seen_k = 0.;
		spot = vec2(0.);
		reach = 0.;
		lean = vec2(0., 1.);
		big = 1.;
	} else if (sort < .5) {
		float girth = max(half_w, .95 * dot_size);
		vec3 trail = seat - past;
		trail -= ray * dot(trail, ray);
		float len = length(trail);
		vec3 along = len > 1e-4 ? trail / len : vec3(0., 1., 0.);
		vec3 across = normalize(cross(along, ray));
		reach = len * .5 / girth;
		spot = vec2(VERTEX.z, VERTEX.y * (1. + reach));
		lean = along.xy;
		big = girth / dot_size;
		// Menor que um ponto, a gota guarda a luz que tem; em rastro, essa luz se divide pelo caminho.
		float part = clamp(half_w / girth, 0., 1.);
		seen_k = fade * pow(part, mm < .28 ? .50 : .62) * pow(1. / (1. + reach), .24) * (1. + .6 * red_k);
		VERTEX = (seat + past) * .5 + along * spot.y * girth + across * spot.x * girth;
	} else if (sort < 1.5) {
		float girth = max(half_w, .95 * dot_size);
		// O fio corre no próprio caminho: a fita fica de lado para a câmera.
		vec3 step_v = (VIEW_MATRIX * vec4(fly(from, v, 1.9, 0.) * 0. + at, 1.)).xyz;
		vec3 along = normalize(seat - past + vec3(1e-5));
		vec3 across = normalize(cross(along, ray));
		lean = along.xy;
		big = girth / dot_size;
		reach = length(seat - past) * .5 / girth;
		spot = vec2(VERTEX.z * 1.1, 0.);
		knot.y *= half_w / girth;
		knot.z /= girth;
		knot.w /= girth;
		seen_k = fade * pow(clamp(half_w / girth, .05, 1.), .7);
		VERTEX = seat + across * VERTEX.z * 1.1 * girth;
	} else {
		spot = vec2(VERTEX.z, VERTEX.y);
		reach = 0.;
		lean = vec2(a.w, b.w) * 40.;
		big = half_w / dot_size;
		float spin = a.w * 6.28;
		vec2 turned = vec2(spot.x * cos(spin) - spot.y * sin(spin), spot.x * sin(spin) + spot.y * cos(spin));
		seen_k = fade * .62;
		VERTEX = seat + vec3(turned * half_w, half_w * .5);
	}
}

float hash_q(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 q) {
	vec2 cell = floor(q);
	vec2 g = fract(q);
	g = g * g * (3. - 2. * g);
	return mix(mix(hash_q(cell), hash_q(cell + vec2(1., 0.)), g.x), mix(hash_q(cell + vec2(0., 1.)), hash_q(cell + vec2(1.)), g.x), g.y);
}

// A gota vista de perto é uma lente: a lâmpada aparece em cima, a lona clara volta embaixo, e a borda junta a luz toda.
vec4 glass(vec2 q, float d) {
	float z = sqrt(max(0., 1. - d * d));
	vec3 n = vec3(vec2(-lean.y, lean.x) * q.x + lean * q.y, z);
	float rim = (1. - z) * (1. - z);
	float top = smoothstep(.74, .94, dot(n, vec3(.10, .86, .50)));
	float low = smoothstep(.50, .96, dot(n, vec3(-.06, -.76, .64)));
	float body = 1. - smoothstep(.80, 1., d);
	return vec4(tone * (.10 + .62 * rim + 1.9 * top + .42 * low) * body, (.10 + .34 * rim) * body);
}

void fragment() {
	vec3 light = vec3(0.);
	float hold = 0.;
	if (sort < .5) {
		vec2 q = vec2(spot.x, max(abs(spot.y) - reach, 0.) * sign(spot.y));
		float d = length(q);
		float soft = exp(-2.6 * d * d) * (1. - smoothstep(.85, 1., d));
		vec4 near = glass(q, min(d, 1.));
		// Em movimento a lente borra junto: o desenho dela só aparece na câmera lenta.
		float clear = smoothstep(1.8, 4.5, big) * (1. - smoothstep(.4, 1.6, reach));
		// O brilho da gota pisca enquanto ela voa: o rastro é mais forte no meio e some nas pontas.
		float tip = spot.y / (1. + reach);
		soft *= 1. - .82 * tip * tip * smoothstep(.3, 1.6, reach);
		light = mix(tone * soft * 1.25, near.rgb, clear);
		hold = mix(.22 * soft, near.a, clear);
	} else if (sort < 1.5) {
		// As contas saem de tamanhos e em distâncias diferentes; algumas a pele ficou com elas.
		float who = hash_q(vec2(floor(knot.x), burst_luck));
		float f = fract(knot.x) - .5 + .34 * (who - .5);
		float pinch = cos(f * 6.2832);
		float ridge = knot.z * max(0., 1. + torn * (1.9 * pinch - 1.5));
		float d1 = abs(spot.x) / max(ridge, 1e-3);
		float line = ridge > .02 ? 1. - smoothstep(.55, 1., d1) : 0.;
		vec2 q = vec2(spot.x, max(abs(f) * knot.y - reach, 0.) * sign(f)) / max(knot.w * (.30 + 1.05 * who * who), 1e-3);
		float d = length(q);
		vec4 near = glass(q, min(d, 1.));
		float soft = exp(-2.4 * d * d) * (1. - smoothstep(.85, 1., d));
		float clear = smoothstep(1.6, 4., big);
		float born = smoothstep(.30, .85, torn);
		light = mix(tone * soft * 1.25, near.rgb, clear) * born + tone * line * (.22 + .42 * smoothstep(-.1, -.7, spot.x)) * (1. - .55 * born);
		hold = mix(.22 * soft, near.a, clear) * born + .16 * line;
	} else {
		float r = dot(spot, spot);
		float puff = max(0., 1. - r);
		float grit = cloud(spot * 2.3 + lean) * .62 + cloud(spot * 6.1 - lean) * .38;
		puff *= puff * smoothstep(.22, .86, grit + .30 * (1. - r));
		light = tone * puff * .19;
		hold = puff * .03;
	}
	ALBEDO = min(light * seen_k, vec3(1.));
	ALPHA = clamp(hold * seen_k, 0., 1.);
	COR_SAIDA
}
