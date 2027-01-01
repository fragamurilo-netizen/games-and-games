// Os materiais do cinturão: metal espelhado, esmalte, couro batido e pedra lapidada. Tudo é reflexo de
// um estúdio próprio (`amb`, já borrado por aspereza nos mipmaps), então o ouro brilha igual no menu
// e na grade, sem mexer na luz de ninguém. As camadas do atlas são as de tools/cinturoes/assar.py:
// 0 e 1 = inclinação, 2 = sombra de contato, 3 = segundo metal, 4 = esmalte (ou couro), 5 = jateado (ou linha).
uniform sampler2DArray atlas : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D gravura : filter_linear, repeat_disable; // marca da casa, nomes e bandeiras, no lugar do atlas
uniform sampler2D amb : filter_linear_mipmap, repeat_enable;
uniform sampler2D couro : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D riscos : filter_linear_mipmap_anisotropic, repeat_enable;

// Cores em luz linear. W guarda a aspereza do metal polido.
uniform vec4 metal_a = vec4(1., .605, .185, .16);
uniform vec4 metal_b = vec4(.93, .92, .90, .15);
uniform vec3 esmalte = vec3(.012, .012, .014);
uniform vec3 pele = vec3(.0085, .008, .0085);      // couro
uniform vec3 linha = vec3(.045, .042, .038);      // pesponto
uniform vec3 patina = vec3(.10, .055, .02);      // sujeira velha no fundo do relevo
uniform vec3 pedra = vec3(.95, .97, 1.);
uniform vec3 pedra_b = vec3(.80, .02, .05);
uniform float conquistas = 0.;                   // quantas pedras da placa do nome já trocaram de cor
uniform float tem_gravura = 0.;
uniform vec4 gravura_mm = vec4(.000293, .000244, 2.4, 2.); // tamanho de 1 mm no atlas (x, y), altura e boleado da marca
uniform vec3 luz = vec3(1.);
uniform mat3 amb_giro = mat3(1.);

const vec2 ANEL[8] = vec2[8](vec2(1., 0.), vec2(.7071, .7071), vec2(0., 1.), vec2(-.7071, .7071), vec2(-1., 0.), vec2(-.7071, -.7071), vec2(0., -1.), vec2(.7071, -.7071));

vec3 reflete(vec3 d, float asp) {
	d = amb_giro * d;
	vec2 p = vec2(atan(d.x, d.z) * .15915494 + .5, .5 - asin(clamp(d.y, -1., 1.)) * .31830989);
	return textureLod(amb, p, clamp(asp, 0., 1.) * 6.).rgb;
}

vec3 filme(vec3 c) {
	c = max(c, vec3(0.)) * .82;
	c = clamp((c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14), 0., 1.);
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1. / 2.4)) - .055, step(vec3(.0031308), c));
}

// Sombra do reflexo dentro do relevo (Lagarde).
float oculta(float nv, float ao, float asp) {
	return clamp(pow(nv + ao, exp2(-16. * asp - 1.)) - 1. + ao, 0., 1.);
}

vec3 metal(vec3 n, vec3 v, vec3 f0, float asp, float ao) {
	float nv = clamp(dot(n, v), 0., 1.);
	vec3 r = reflect(-v, n);
	float q = 1. - nv;
	vec3 f = f0 + (1. - f0) * q * q * q * q * q;
	float so = oculta(nv, ao, asp);
	// No fundo a luz bate várias vezes no próprio metal e sai mais quente.
	return reflete(r, asp) * f * pow(vec3(so), vec3(1.) + .9 * (1. - f0));
}

// Facetas de uma lapidação brilhante, desenhadas por dentro da calota.
vec3 gema(vec2 p, vec3 t, vec3 b, vec3 n, vec3 v, vec3 cor, float semente) {
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + .5;
	float k8 = floor(a * 8.); float k16 = floor(a * 16. + .5);
	float mesa = step(r, .5);
	float vies = mix(k16 * .0625, (k8 + .5) * .125, step(r, .74));
	float ang = (vies - .5) * 6.2831853;
	vec2 dir = vec2(cos(ang), sin(ang));
	float incl = mix(mix(.62, .42, step(r, .74)), 0., mesa);
	vec3 m = normalize(t * dir.x * incl + b * dir.y * incl + n);
	float nv = clamp(dot(m, v), 0., 1.);
	float q = 1. - nv;
	float fr = .17 + .83 * q * q * q * q * q;
	vec3 fora = reflete(reflect(-v, m), .05) * fr;
	// O que volta do fundo: a luz bate em duas facetas opostas do pavilhão e sai inclinada para o lado da
	// faceta. Cada setor olha para um canto do estúdio, e daí vêm as setas claras e escuras da lapidação.
	float anel = floor(r * 3.4);
	float setor = floor(a * 16. + .5 * mod(anel, 2.));
	float g = setor + anel * 17. + semente * 7.3;
	float h = fract(sin(g * 12.9898) * 43758.5453);
	float i = fract(sin(g * 78.233 + 1.7) * 24634.6345);
	float ao_redor = (setor + .5 - .5 * mod(anel, 2.)) * .39269908 + 3.1415927 + (i - .5) * .5;
	float abre = mix(.52, 1.05, fract(anel * .5 + .25)) + (h - .5) * .45;
	vec3 lado = t * (cos(ao_redor) - dot(v, t) * 2.1) + b * (sin(ao_redor) - dot(v, b) * 2.1);
	vec3 d = normalize(n * cos(abre) + lado * sin(abre));
	vec3 dentro = vec3(reflete(d, .02).r, reflete(normalize(d + t * .035), .02).g, reflete(normalize(d + t * .07), .02).b);
	float cinta = smoothstep(1., .82, r);
	vec3 corpo = cor * mix(vec3(1.), cor, .45);
	return fora + dentro * corpo * (1. - fr) * (.75 + .8 * h) * (.35 + .65 * cinta) + cor * .03;
}
