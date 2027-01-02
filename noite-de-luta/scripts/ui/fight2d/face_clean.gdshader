shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A foto oficial aberta em volta da cabeça (human_likeness.gd) e sem a luz do estúdio. O estúdio é sempre o mesmo, então a
// luz foi medida uma vez para todos: `light_d` é quanto cada ponto do rosto recebe da caixa de frente, `light_g` o brilho
// dos dois contraluzes. O que sobra é a cor da pele. `wide` é a correção larga deste atleta, também medida fora daqui.
// Sai em sRGB, com a confiança no alfa.
uniform sampler2D photo : filter_linear_mipmap, repeat_disable; // com o alfa já multiplicado
uniform sampler2D beard : filter_linear, repeat_disable; // onde o atleta tem barba
uniform sampler2D light_d : filter_linear, repeat_disable;
uniform sampler2D light_g : filter_linear, repeat_disable;
uniform sampler2D marks : filter_linear, repeat_disable; // olho aberto, órbita, bolsa do olho, sobrancelha e pálpebra
uniform sampler2D wide : filter_linear, repeat_disable;
uniform sampler2D locks : filter_linear, repeat_disable; // onde a foto é cabelo
// O traço médio de todos os rostos, para separar o que é só deste atleta: o fino e o largo na foto (r, g), o que o boneco
// precisa no mapa para ter o mesmo traço debaixo da luz da jaula (b) e quanto o traço do atleta cresce para chegar à foto (a).
uniform sampler2D habit : filter_linear, repeat_disable;
uniform vec3 pigment = vec3(.6, .3, .2); // tom da pele, linear
uniform float gloss = 1.;
uniform float fur = 0.; // 1: no lugar da pele, sai o mapa do cabelo
uniform vec2 size = vec2(448., 640.);
// Contornos do rosto deste atleta na régua das pupilas: lábios (20 pontos), os dois olhos (16 cada) e as sobrancelhas (10 cada).
uniform vec2 rings[72];
uniform vec3 fibre_tint = vec3(0.); // matiz da barba e da sobrancelha deste atleta em relação à pele, em logaritmo
uniform vec3 ruler = vec3(256., 215., 66.); // meio das pupilas e distância entre elas, em pontos da foto
// Como a jaula devolve cada claridade (`HumanDress.SEEN_*`) e o ganho que a pele já aplica no mapa inteiro. O lábio, a
// sobrancelha e a pinta saem daqui na cor que, debaixo daquela luz, aparece igual à da foto.
uniform vec3 seen_top = vec3(1.);
uniform vec3 seen_force = vec3(1.);
uniform vec3 seen_curve = vec3(1.);
uniform vec3 seen_rest = vec3(0.);
uniform vec3 seen_gain = vec3(0.);
uniform vec4 teste = vec4(1.); // TESTE
varying vec2 at;
varying float front;

const vec3 EYE_Y = vec3(.2126, .7152, .0722);

void vertex() {
	at = VERTEX / size;
	front = COLOR.r;
}

vec3 to_line(vec3 c) {
	return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c));
}

vec3 to_screen(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1. / 2.4)) - .055, step(.0031308, c));
}

// Cúbica nítida com nove leituras: a foto é ampliada mais de duas vezes no mapa.
vec4 sharp(sampler2D tex, vec2 uv) {
	vec2 n = vec2(textureSize(tex, 0));
	vec2 p = uv * n;
	vec2 c = floor(p - .5) + .5;
	vec2 f = p - c;
	vec2 w0 = f * (-.5 + f * (1. - .5 * f));
	vec2 w1 = 1. + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (.5 + f * (2. - 1.5 * f));
	vec2 w3 = f * f * (-.5 + .5 * f);
	vec2 w12 = w1 + w2;
	vec2 t0 = (c - 1.) / n;
	vec2 t3 = (c + 2.) / n;
	vec2 t12 = (c + w2 / w12) / n;
	vec4 sum = textureLod(tex, vec2(t12.x, t0.y), 0.) * w12.x * w0.y + textureLod(tex, vec2(t0.x, t12.y), 0.) * w0.x * w12.y
		+ textureLod(tex, t12, 0.) * w12.x * w12.y + textureLod(tex, vec2(t3.x, t12.y), 0.) * w3.x * w12.y
		+ textureLod(tex, vec2(t12.x, t3.y), 0.) * w12.x * w3.y + textureLod(tex, vec2(t0.x, t0.y), 0.) * w0.x * w0.y
		+ textureLod(tex, vec2(t3.x, t0.y), 0.) * w3.x * w0.y + textureLod(tex, vec2(t0.x, t3.y), 0.) * w0.x * w3.y
		+ textureLod(tex, vec2(t3.x, t3.y), 0.) * w3.x * w3.y;
	return max(sum, vec4(0.));
}

// Cor da pele num ponto da foto, em relação ao tom do atleta: sem a luz da frente, sem o brilho e sem a correção larga.
vec3 clean(vec3 seen, vec3 skin_light, vec3 shine, float share, vec3 low) {
	vec3 rho = max(seen - shine * .97, seen * .10) / max(skin_light, vec3(1e-4));
	float l = dot(rho, EYE_Y);
	vec3 hue = clamp(rho / max(l, .02), .55, 1.6);
	hue = 1. + (hue - 1.) * smoothstep(.58, .95, share) * smoothstep(.05, .35, l);
	return log(clamp(hue * l, .012, 3.)) - low;
}

// `veil` é quanto do reflexo frio da pele chega a este ponto: no fio quase nada.
vec3 under_arena(vec3 c, float veil) {
	float y = dot(c, vec3(.3, .6, .1));
	vec3 want = mix(vec3(y), c, .95) * .94;
	vec3 left = max(-log(max(1. - want / seen_top, vec3(.02))) - seen_rest * veil, vec3(.002));
	vec3 own = pow(left / seen_force, 1. / seen_curve);
	own.g = max(own.g, own.r * .46);
	own.b = max(own.b, own.r * .27);
	return own / seen_gain;
}

float spot(vec2 p, vec2 size_) {
	p /= size_;
	return exp(-dot(p, p));
}

// Distância até a borda de um dos contornos, negativa dentro dele.
float ring(vec2 p, int from, int n) {
	float d = 1e3;
	float s = 1.;
	for (int i = 0; i < n; i++) {
		vec2 a = rings[from + i];
		vec2 b = rings[from + (i + n - 1) % n];
		vec2 e = b - a;
		vec2 w = p - a;
		vec2 q = w - e * clamp(dot(w, e) / max(dot(e, e), 1e-6), 0., 1.);
		d = min(d, dot(q, q));
		bvec3 c = bvec3(p.y >= a.y, p.y < b.y, e.x * w.y > e.y * w.x);
		if (all(c) || all(not(c))) s = -s;
	}
	return s * sqrt(d);
}

void fragment() {
	vec4 raw = sharp(photo, UV);
	float solid = clamp(raw.a, 0., 1.);
	vec3 seen = to_line(clamp(raw.rgb / max(solid, .02), 0., 1.));
	vec4 dim = textureLod(photo, UV, 3.4);
	vec3 soft = to_line(clamp(dim.rgb / max(dim.a, .02), 0., 1.));
	vec4 near = textureLod(photo, UV, 1.6);
	vec3 mild = to_line(clamp(near.rgb / max(near.a, .02), 0., 1.));
	vec3 d = textureLod(light_d, at, 0.).rgb;
	d = d * d * 2.;
	vec3 g = textureLod(light_g, at, 0.).rgb;
	g = g * g * 2.;
	vec4 mark = textureLod(marks, at, 0.);
	float hair = textureLod(locks, UV, 0.).r;
	vec3 low = textureLod(wide, at, 0.).rgb;
	vec3 skin_light = d * pigment;
	vec3 shine = g * gloss;
	// Quanto da luz deste ponto passou pela pele. Perto do contraluz quase tudo é reflexo.
	float share = dot(skin_light, EYE_Y) / (dot(skin_light + shine, EYE_Y) + 1e-5);
	float side = abs(at.x - .5);
	// Onde estão o lábio, o olho e a sobrancelha deste atleta.
	vec2 q = (UV * 512. - ruler.xy) / ruler.z;
	float mouth = ring(q, 0, 20);
	float lips = smoothstep(.035, -.02, mouth);
	float eye = min(ring(q, 20, 16), ring(q, 36, 16));
	float brow = smoothstep(.07, .0, min(ring(q, 52, 10), ring(q, 62, 10)));
	float facial = smoothstep(.08, .42, textureLod(beard, at, 0.).r);
	float nostril = spot(vec2(side - .028, at.y - .626), vec2(.030, .020));
	// A cor larga da pele, e o que há de fino por cima dela: poro, pinta, ruga, fio.
	float fine_l = dot(clean(seen, skin_light, shine, share, low), EYE_Y);
	vec3 lo_soft = clean(soft, skin_light, shine, share, low);
	vec3 lo_mild = clean(mild, skin_light, shine, share, low);
	float soft_l = dot(lo_soft, EYE_Y);
	// Ao lado do contraluz a média larga já traz o clarão dele: medido contra ela, o ponto limpo parecia uma mancha escura,
	// e sobrava um remendo cinza na beira da bochecha.
	fine_l -= min(soft_l, .05);
	float over = smoothstep(.06, .24, soft_l);
	// O traço deste atleta é o que a foto dele tem de diferente do rosto médio: ruga, sulco, bolsa do olho, marca da
	// bochecha, covinha do queixo, desenho da pálpebra e da narina. Ele vai inteiro para o mapa. O que todo rosto tem entra
	// por `habit`, já descontado do que a malha e a luz da jaula desenham sozinhas.
	float trust = smoothstep(.60, .95, share);
	float bag = mark.b * smoothstep(.0, .06, eye) * (1. - brow);
	// De lado chega menos luz na jaula e a mesma diferença aparece mais.
	float aside = mix(1., .60, smoothstep(.10, .19, side));
	float fibre = clamp(max(brow, facial), 0., 1.);
	vec4 usual = textureLod(habit, at, 0.);
	usual.rgb = (usual.rgb - .5) * 2.4;
	float own_f = (fine_l - usual.r) * mix(mix(.10, 1., trust) * mix(aside, 1., .5) * (1. - .8 * over), mix(.15, 1., trust), max(fibre, lips));
	float own_m = (soft_l - usual.g) * mix(trust * aside, mix(.12, 1., trust), fibre);
	vec4 most = mix(vec4(.90, .36, .42, .20), vec4(1.40, .50, 1.20, .16), fibre);
	most = mix(most, vec4(.55, .26, .36, .12), lips);
	own_f *= mix(1., teste.y, max(facial * (1. - lips), .6 * brow)); // o pelo de verdade vem por cima: aqui fica só a sombra dele
	own_f = own_f < 0. ? -most.x * tanh(-own_f / most.x) : most.y * tanh(own_f / most.y);
	own_m = own_m < 0. ? -most.z * tanh(-own_m / most.z) : most.w * tanh(own_m / most.w);
	float ll = teste.x * usual.b * mix(.25, 1., trust) + (own_f + teste.z * own_m) * usual.a * 2.;
	// Na pele lisa o poro e a mancha saíam uma vez e meia mais fortes que na foto (tools/modelagem/semelhanca/sujeira.py).
	// O desenho do olho, da boca, da sobrancelha e da barba é o que faz reconhecer a pessoa e fica inteiro.
	float drawn = max(fibre, max(smoothstep(.34, .10, eye), smoothstep(.22, .05, mouth)));
	ll = mix(usual.b * mix(.25, 1., trust) + (own_f * teste.w + own_m * teste.z) * usual.a * 2., ll, drawn);
	// Narina e risco da boca: o boneco tem os dois em relevo. Pintados de preto, viravam tinta.
	ll = max(ll, mix(-4., -1.1, smoothstep(.10, .55, nostril) * (1. - .8 * facial)));
	// Da cor fica o corado e o queimado de sol. O roxo e o amarelo são resto da luz do estúdio.
	vec3 tint = mix(lo_soft, lo_mild, max(lips, .6 * fibre));
	tint -= dot(tint, EYE_Y);
	tint *= smoothstep(.60, .92, share) * (1. - over);
	float warm = .5 * (tint.g + tint.b);
	float odd = clamp(.5 * (tint.b - tint.g) * mix(.25, .90, lips), -.06, .09);
	tint = vec3(tint.r, warm - odd, warm + odd) * mix(.62, .90, lips);
	tint *= 1. - .7 * bag;
	// O brilho do estúdio apaga o rosado do lábio; metade dele volta.
	tint = mix(tint, tint * .95 + vec3(.030, -.030, .0), lips);
	// O fio tem a cor dele: na foto pequena o vermelho da pele vazava entre os pelos.
	tint = mix(tint, fibre_tint, fibre * smoothstep(-.20, -.85, ll));
	// Raiz do cabelo na testa: a sombra fica leve, para não desenhar um risco.
	float root = smoothstep(.02, .18, hair) * step(at.y, .38);
	ll = mix(ll, max(ll, -.10), root);
	vec3 rgb = exp(ll + clamp(tint, -.5, .5));
	// Nem a íris nem o branco do olho pintam a pálpebra.
	rgb = mix(rgb, vec3(.56, .44, .42), smoothstep(.012, -.020, eye));
	float sure = smoothstep(.16, .50, front) * smoothstep(.90, .99, solid);
	sure *= 1. - smoothstep(.06, .42, hair) * (1. - smoothstep(.33, .37, at.y) * smoothstep(.20, .16, side));
	sure *= 1. - .65 * smoothstep(.28, .33, side);
	vec3 shown = to_screen(clamp(mix(vec3(1.), rgb, sure) * pigment, 0., 1.));
	if (seen_gain.r > 0.) {
		vec3 plain = to_screen(pigment);
		float whole = max(dot(plain, vec3(.3, .6, .1)), .01);
		float y = max(dot(shown, vec3(.3, .6, .1)), .004);
		float ink = smoothstep(.30, .62, 1. - y / whole);
		vec3 fibre_c = under_arena(shown, mix(.15, .30, facial));
		// Na pele só a claridade passa pela conta. Canal por canal, a parte um pouco mais escura da bochecha saía verde.
		float k = pow(max(-log(max(1. - y * .94 / seen_top.g, .02)) - seen_rest.g, .002) / max(-log(max(1. - whole * .94 / seen_top.g, .02)) - seen_rest.g, .002), 1. / seen_curve.g);
		shown = clamp(mix(shown * min(k * whole / y, 1.5), fibre_c, max(ink, .8 * facial * smoothstep(.10, .34, 1. - y / whole))), 0., 1.);
	}
	COLOR = vec4(shown, sure);
	if (fur > .5) COLOR = vec4(hair * step(.001, front), front, solid, 1.);
}
