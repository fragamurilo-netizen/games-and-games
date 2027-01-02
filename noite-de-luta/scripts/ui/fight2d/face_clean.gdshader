shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A foto oficial aberta em volta da cabeça (human_likeness.gd) e sem a luz do estúdio. O estúdio é sempre o mesmo, então a
// luz foi medida uma vez para todos: `light_d` é quanto cada ponto do rosto recebe da caixa de frente, `light_g` o brilho
// dos dois contraluzes. O que sobra é a cor da pele. `wide` é a correção larga deste atleta, também medida fora daqui.
// Sai em sRGB, com a confiança no alfa.
uniform sampler2D photo : filter_linear, repeat_disable; // com o alfa já multiplicado
uniform sampler2D light_d : filter_linear, repeat_disable;
uniform sampler2D light_g : filter_linear, repeat_disable;
uniform sampler2D marks : filter_linear, repeat_disable; // olho aberto, órbita, bolsa do olho, sobrancelha e pálpebra
uniform sampler2D wide : filter_linear, repeat_disable;
uniform sampler2D locks : filter_linear, repeat_disable; // onde a foto é cabelo
uniform vec3 pigment = vec3(.6, .3, .2); // tom da pele, linear
uniform float gloss = 1.;
uniform float fur = 0.; // 1: no lugar da pele, sai o mapa do cabelo
uniform vec2 size = vec2(448., 640.);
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

void fragment() {
	vec4 raw = sharp(photo, UV);
	float solid = clamp(raw.a, 0., 1.);
	vec3 seen = to_line(clamp(raw.rgb / max(solid, .02), 0., 1.));
	vec3 d = textureLod(light_d, at, 0.).rgb;
	d = d * d * 2.;
	vec3 g = textureLod(light_g, at, 0.).rgb;
	g = g * g * 2.;
	vec4 mark = textureLod(marks, at, 0.);
	float hair = textureLod(locks, UV, 0.).r;
	vec3 skin_light = d * pigment;
	vec3 shine = g * gloss;
	// Quanto da luz deste ponto passou pela pele. Perto do contraluz quase tudo é reflexo.
	float share = dot(skin_light, EYE_Y) / (dot(skin_light + shine, EYE_Y) + 1e-5);
	vec3 rho = max(seen - shine * .97, seen * .10) / max(skin_light, vec3(1e-4));
	float l = dot(rho, EYE_Y);
	vec3 hue = clamp(rho / max(l, .02), .55, 1.6);
	hue = 1. + (hue - 1.) * smoothstep(.58, .95, share) * smoothstep(.05, .35, l);
	vec3 lo = log(clamp(hue * l, .012, 3.)) - textureLod(wide, at, 0.).rgb;
	// Reflexo que sobrou: claro demais e sem cor.
	float ll = dot(lo, EYE_Y);
	float high = max(0., ll - .05);
	lo -= high * .65 * (1. - .6 * mark.a);
	ll = dot(lo, EYE_Y);
	lo -= (lo - ll) * smoothstep(.03, .25, high) * .7;
	// A sombra embaixo do osso da sobrancelha é luz, o fio dela não é.
	ll = dot(lo, EYE_Y);
	lo += max(0., -.2231 - ll) * (.72 * mark.g + .45 * mark.b * (1. - mark.g));
	ll = dot(lo, EYE_Y);
	lo -= (lo - ll) * .55 * max(mark.g, .6 * mark.b);
	// Raiz do cabelo na testa: a sombra fica leve, para não desenhar um risco.
	float root = smoothstep(.02, .18, hair) * step(at.y, .38);
	lo += max(0., -.10 - ll) * .75 * root;
	vec3 rgb = exp(lo);
	// Nem a íris nem o branco do olho pintam a pálpebra.
	rgb = mix(rgb, vec3(.62, .55, .53), mark.r);
	float side = abs(at.x - .5);
	float sure = smoothstep(.22, .45, front) * smoothstep(.90, .99, solid) * max(smoothstep(.40, .72, share), mark.a * smoothstep(.22, .40, share));
	sure *= 1. - smoothstep(.06, .42, hair) * (1. - smoothstep(.33, .37, at.y) * smoothstep(.20, .16, side));
	sure *= 1. - .65 * smoothstep(.28, .33, side);
	COLOR = vec4(to_screen(clamp(mix(vec3(1.), rgb, sure) * pigment, 0., 1.)), sure);
	if (fur > .5) COLOR = vec4(hair * step(.001, front), front, solid, 1.);
}
