shader_type spatial;
render_mode unshaded, cull_back;
#include "cor_saida.gdshaderinc"

// Torcida em 3D. Cada pessoa é uma malha de poucas centenas de triângulos com cor das fotos do próprio corpo do jogo.
// O movimento sai de uma tabela de ossos (`montar_plateia.py`): uma coluna por osso, 16 ações, uma linha por quadro.
// A luz é a mesma das figuras de trás (`stands_3d.gdshader`), só que agora ela enxerga o volume.
uniform sampler2D people : filter_linear_mipmap, repeat_disable;
uniform sampler2D moves : filter_linear, repeat_disable;
uniform float frames = 24.;
uniform float bones = 26.;
uniform vec2 reaction; // tempo, intensidade
uniform float still = 0.;
uniform float gap = 0.; // meia largura do corredor aberto na arquibancada
uniform vec4 star : source_color, color_conversion_disabled = vec4(0.); // refletor que segue o atleta: posição e alcance
uniform vec3 star_tint : source_color, color_conversion_disabled = vec3(1.);
uniform float house = 1.;
uniform float spill = 1.;
uniform float boo = 0.;
uniform float sweep_on = 0.;
uniform vec4 sweep[4];
uniform vec4 sweep_ink[4];
uniform vec3 house_tint : source_color, color_conversion_disabled = vec3(1.);
uniform vec3 aim = vec3(0., 3., 0.); // para onde a plateia olha, no mundo: a jaula ou o atleta passando
uniform float soften = 1.; // desfoque de quem está longe
uniform float lift = 3.1; // iguala a luz à das figuras de trás, cuja foto já vinha iluminada
varying vec3 glow;
varying vec3 base;
varying flat vec3 top_dye;
varying flat vec3 low_dye;
varying flat vec4 cut; // estampa, tom da pele, telefone aceso, desfoque
varying float rim;

// Ação, fase, peso.
const float PACE[16] = float[](6.5, 5.5, 1.55, 5.5, 1.5, 1.6, 1.5, 4.5, 2.4, 3.2, 1.3, 2.1, 1.7, 2.3, 1.9, 4.5);

float roll(float a, float b) {
	return fract(sin(a * 91.345 + b * 47.853) * 4373.5453);
}

float calm(float h, float at_rail) {
	if (at_rail > .5) return h < .20 ? 3. : (h < .44 ? 7. : (h < .62 ? 4. : (h < .84 ? 11. : 13.)));
	return h < .42 ? 0. : (h < .78 ? 1. : (h < .88 ? 15. : (h < .95 ? 2. : 0.)));
}

float wild(float h, float angry) {
	if (angry > .5) return h < .58 ? 14. : (h < .86 ? 8. : 9.);
	return h < .24 ? 5. : (h < .44 ? 4. : (h < .55 ? 12. : (h < .68 ? 10. : (h < .80 ? 6. : (h < .89 ? 7. : (h < .95 ? 8. : 9.))))));
}

void vertex() {
	float own = INSTANCE_CUSTOM.x;
	float luck = INSTANCE_CUSTOM.z;
	float rail = step(.5, INSTANCE_CUSTOM.w) * step(INSTANCE_CUSTOM.w, 1.5); // em pé na grade do corredor
	float desk = step(1.5, INSTANCE_CUSTOM.w); // mesa de trabalho: acompanha sentado
	float t = reaction.x * (1. - still);
	float limit = .07 + INSTANCE_CUSTOM.y * .64;
	float rise = smoothstep(limit + .035, limit + .24, reaction.y) * (1. - desk);
	float angry = step(roll(luck, 5.3), boo) * step(.01, boo);
	rise = max(rise, angry);
	// Cada um troca de ação no próprio tempo, passando de uma para a outra sem salto.
	float ct = t / (6. + 7. * luck) + own * 9.;
	float ht = t / (3. + 2.4 * luck) + own * 7.;
	float cf = smoothstep(.90, 1., fract(ct)), hf = smoothstep(.86, 1., fract(ht));
	vec3 act[4];
	act[0] = vec3(calm(roll(own, floor(ct)), rail), 0., (1. - rise) * (1. - cf));
	act[1] = vec3(calm(roll(own, floor(ct) + 1.), rail), 0., (1. - rise) * cf);
	act[2] = vec3(wild(roll(luck, floor(ht)), angry), 0., rise * (1. - hf));
	act[3] = vec3(wild(roll(luck, floor(ht) + 1.), angry), 0., rise * hf);
	float hold = 0.;
	for (int a = 0; a < 4; a++) {
		act[a].y = fract(t * (.90 + .22 * luck) / PACE[int(act[a].x + .5)] + own * 3.7);
		if (act[a].x == 7. || act[a].x == 15.) hold += act[a].z;
	}
	bool prop = UV.x < -.25 && UV.x > -4.;
	bool seat_part = UV.x < -4.;
	ivec2 size = textureSize(moves, 0);
	vec2 px = 1. / vec2(size);
	float who = floor(CUSTOM0.w + .5) * bones;
	vec3 pos = vec3(0.), nrm = vec3(0.);
	vec4 grip = CUSTOM0, hang = CUSTOM1;
	if (seat_part) {
		pos = VERTEX;
		nrm = NORMAL;
		if (rail > .5) pos = vec3(0.);
	} else {
		for (int k = 0; k < 3; k++) {
			float w = hang[k];
			if (w < .004) continue;
			float col = (who + floor(grip[k] + .5)) * 2.;
			vec4 q = vec4(0.);
			vec3 o = vec3(0.);
			for (int a = 0; a < 4; a++) {
				if (act[a].z < .004) continue;
				vec2 at = vec2(col + .5, 1.5 + act[a].x * (frames + 1.) + act[a].y * frames) * px;
				vec4 r = textureLod(moves, at, 0.);
				q += r * (dot(q, r) < 0. ? -act[a].z : act[a].z);
				o += textureLod(moves, at + vec2(px.x, 0.), 0.).xyz * act[a].z;
			}
			q = normalize(q);
			vec3 d = VERTEX - textureLod(moves, vec2(col + .5, .5) * px, 0.).xyz;
			pos += w * (o + d + 2. * cross(q.xyz, cross(q.xyz, d) + q.w * d));
			nrm += w * (NORMAL + 2. * cross(q.xyz, cross(q.xyz, NORMAL) + q.w * NORMAL));
		}
		if (prop && hold < .5) pos = vec3(0.);
	}
	if (!seat_part) {
		// O tronco e a cabeça viram para acompanhar quem passa; os pés ficam.
		vec3 want = transpose(mat3(MODEL_MATRIX)) * (aim - MODEL_MATRIX[3].xyz);
		float a = clamp(atan(-want.z, want.x), -.85, .85) * (.72 + .28 * luck) * smoothstep(1.2, 6.2, pos.y);
		mat2 spin = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
		pos.xz = spin * pos.xz;
		nrm.xz = spin * nrm.xz;
		// De pé, a pessoa sai para a frente da cadeira.
		if (rail < .5) pos.x += 1.15 * rise;
	}
	VERTEX = pos;
	vec3 seat = MODEL_MATRIX[3].xyz;
	if (gap > 0. && seat.x < -17. && abs(seat.z) < gap) VERTEX = vec3(0., -400., 0.);
	vec3 n = normalize(mat3(MODEL_MATRIX) * nrm + vec3(0., 1e-5, 0.));
	vec3 spot = (MODEL_MATRIX * vec4(pos, 1.)).xyz;

	// Luz: casa, mudança de cor das arquibancadas, rebote da lona, refletor do atleta e fachos da treliça.
	float away = length(seat.xz);
	float phase = own * 6.283185;
	float pool = .5 + .5 * sin(seat.x * .17 + seat.z * .09);
	float fall = smoothstep(30., 52., away);
	float delay = t - .048 * away;
	float wave = smoothstep(.34, .94, reaction.y) * (.5 + .5 * sin(2.6 * delay + phase));
	float sector = sin(atan(seat.z, seat.x) * 9. + .41 * seat.y);
	vec3 lamp = mix(vec3(.60, .62, .68), vec3(.95, .84, .72), smoothstep(.18, .99, sector));
	vec3 wash = mix(vec3(.38, .44, .56), vec3(.62, .48, .38), smoothstep(.64, .98, sector));
	vec3 warm = COLOR.a * mix(vec3(1.), house_tint, .25 + .3 * min(1., fall + .3));
	vec3 to_cage = normalize(aim - spot + vec3(0., 4., 0.));
	float over = n.y * .5 + .5;
	float facing = max(0., dot(n, to_cage) * .72 + .28);
	vec3 from_top = warm * house * (1.02 + .17 * pool - .20 * fall) * (vec3(1.) + lamp * (.26 + .49 * wave + .17 * pool)) + warm * wash * (.15 + .27 * pool) * house;
	from_top *= mix(.62, .77, fall) + .087 * wave;
	glow = from_top * (.30 + .74 * over * over + .24 * facing);
	float reach = max(0., away - 24.) / 27.;
	// O peito e o rosto de quem está perto pegam a lona acesa; da cintura para baixo a fila da frente tapa.
	glow += warm * vec3(1., .985, .95) * spill * .62 / (1. + reach * reach) * facing * mix(.22, 1., smoothstep(1.4, 4.6, pos.y));
	if (sweep_on > 0.) {
		for (int i = 0; i < 4; i++) {
			vec3 gap_to = (seat - sweep[i].xyz) / max(sweep[i].w, .1);
			glow += warm * sweep_ink[i].rgb * exp(-dot(gap_to, gap_to) * 1.6) * (.25 + .9 * over);
		}
	}
	if (star.w > 0.) {
		vec3 to_star = normalize(vec3(star.x, seat.y + 9., star.z) - spot);
		glow += warm * star_tint * exp(-pow(distance(seat.xz, star.xz) / star.w, 2.)) * (.35 + .75 * max(0., dot(n, to_star)));
	}
	base = mix(vec3(.040, .039, .040), vec3(.050, .050, .055), fall) * house;
	base += (lamp * (.016 + .019 * wave) + wash * (.066 + .132 * fall + .045 * wave)) * house * (.35 + .65 * over);
	base = base * vec3(.90, .90, .94) * .60;
	// Plano geral: a câmera longe da jaula abre o diafragma e a casa aparece.
	float open_shot = smoothstep(62., 112., length(CAMERA_POSITION_WORLD));
	glow *= lift * mix(vec3(1.), vec3(1.32, 1.16, 1.12), open_shot);
	// Contraluz dos refletores de trás: um fio no alto da cabeça e dos ombros.
	vec3 look = normalize(CAMERA_POSITION_WORLD - spot);
	rim = pow(1. - abs(dot(n, look)), 3.) * smoothstep(-.1, .7, n.y) * (.16 + .34 * house) * COLOR.a;
	NORMAL = n;

	// Roupa: a camisa vem do lugar; a calça e a estampa saem do sorteio dele.
	top_dye = COLOR.rgb;
	float p = roll(own, 2.7);
	low_dye = p < .34 ? vec3(.085, .10, .15) : (p < .58 ? vec3(.055, .055, .062) : (p < .74 ? vec3(.17, .21, .30) : (p < .88 ? vec3(.26, .235, .20) : vec3(.20, .205, .215))));
	cut = vec4(roll(luck, 8.1), .84 + .30 * roll(own, 4.4), step(.45, roll(own, 6.6)), 0.);
	float deep = distance(seat, CAMERA_POSITION_WORLD);
	cut.w = soften * .9 * smoothstep(26., 70., deep) * smoothstep(1.6, 4.5, abs(LENTE));
}

void fragment() {
	vec3 c;
	if (UV.x < -4.) {
		c = vec3(.055, .058, .066) * glow + base * .5;
	} else if (UV.x < -.25) {
		// Telefone: tela acesa virada para o rosto, lanterna virada para a jaula.
		bool lens = UV.x < -2.25;
		vec2 at = vec2((UV.x + (lens ? 3. : 1.)) * 2., UV.y);
		if (lens) {
			c = vec3(.03, .032, .038) + .05 * glow;
			c += vec3(.95, .98, 1.) * 1.35 * cut.z * smoothstep(.26, .04, length((at - vec2(.24, .84)) * vec2(1., 1.9)));
		} else {
			float border = step(.06, at.x) * step(at.x, .94) * step(.05, at.y) * step(at.y, .95);
			c = mix(vec3(.03), vec3(.50, .62, .80) * (.65 + .5 * at.y), border);
		}
	} else {
		vec4 ink = texture(people, UV, cut.w);
		float pants = smoothstep(.32, .13, ink.a), shirt = smoothstep(.95, .78, ink.a) - pants;
		vec3 dye = top_dye;
		// O rosto é o que se reconhece de longe; a roupa fica um passo atrás dele.
		c = ink.rgb;
		if (shirt + pants < .5 && cut.w < .75) {
			// Nas primeiras fileiras olho, sobrancelha e boca sumiam na foto pequena: a diferença de claridade para a média
			// do rosto volta mais forte, e a pele perde o rosa que a lona azul deixava. Só dentro do rosto: perto da gola a
			// média já traz a camisa branca, e a pele virava brasa.
			vec4 mean = textureLod(people, UV, 3.);
			vec2 dot_px = fwidth(UV * vec2(textureSize(people, 0)));
			float far = smoothstep(.25, .9, max(dot_px.x, dot_px.y)) * (1. - cut.w / .75) * smoothstep(.955, .995, mean.a);
			float gap_l = clamp(dot(c - mean.rgb, vec3(.3, .6, .1)), -.16, .07);
			c = c * (1. + 1.3 * far * gap_l / max(dot(mean.rgb, vec3(.3, .6, .1)), .12)) * vec3(.97, .93, .84);
		}
		c *= mix(cut.y * 1.06, 1., max(shirt, pants));
		c = mix(c, ink.rgb * 1.05 * dye, shirt);
		c = mix(c, ink.rgb * 1.38 * low_dye, pants);
		float lum = dot(c, vec3(.24, .66, .10));
		c = mix(c, vec3(lum), .18);
		c = c * glow + base * (.5 + lum) + vec3(.80, .84, .94) * rim * (.25 + lum);
	}
	ALBEDO = c;
	COR_SAIDA
}
