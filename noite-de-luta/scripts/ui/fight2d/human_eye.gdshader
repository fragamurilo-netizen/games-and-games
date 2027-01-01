shader_type spatial;
render_mode cull_back;
#include "cor_saida.gdshaderinc"
// Globo ocular: esclera com vasos, íris raiada, pupila e o reflexo úmido da córnea.
uniform vec4 iris_l : source_color, color_conversion_disabled = vec4(.22, .12, .06, 1.);
uniform vec4 iris_r : source_color, color_conversion_disabled = vec4(.22, .12, .06, 1.);
uniform vec4 state : source_color, color_conversion_disabled = vec4(0.); // cansaço, inchaço, clarão, lado machucado
varying vec3 tp;
uniform vec2 lids = vec2(0.);

void vertex() {
	tp = CUSTOM0.xyz;
}

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9173.13);
}

void fragment() {
	float s = tp.z > 0. ? 1. : -1.;
	// Centro medido nos dois globos do molde. A abertura da pálpebra
	// vai de 7,238 a 7,330 dm. O centro antigo cortava a pupila embaixo.
	vec3 d = tp - vec3(1.245, 7.283, .308 * s);
	d.y += .009; // olhar logo abaixo do centro óptico
	float r = length(d.yz) / .1465;
	float a = atan(d.y, d.z);
	float hurt = state.y * step(.01, state.w * s);
	// Cantos da esclera sob as pálpebras. O contraste cai nas
	// extremidades sem fechar o olhar com uma borda preta.
	float corner = smoothstep(.077, .149, abs(d.z));
	vec3 white = vec3(.64, .60, .575) * (1. - .22 * smoothstep(.57, 1., r));
	white *= 1. - corner * vec3(.20, .30, .29);
	float vessel = pow(abs(sin(a * 9. + 5. * sin(r * 7. + a * 3.))), 22.) * smoothstep(.55, 1.1, r);
	vessel *= 1. - smoothstep(.003, .021, length(fwidth(d.yz)));
	white = mix(white, vec3(.52, .17, .13), clamp(vessel * .5 + .28 * smoothstep(.7, 1.15, r), 0., 1.) * (.46 + .42 * state.x + .71 * hurt));
	vec3 pigment = s > 0. ? iris_l.rgb : iris_r.rgb;
	// Filamentos radiais e anel límbico. A média substitui os raios
	// quando a câmera já não resolve a largura de um filamento.
	float pixel = length(fwidth(d.yz));
	float fine = 1. - smoothstep(.003, .016, pixel);
	float fiber = sin(a * 38. + 3. * sin(a * 17. + r * 3.));
	float fleck = h2(floor(vec2(a * 27., r * 12.))) - .5;
	float ray = 1. + fine * (.17 * fiber + .20 * fleck);
	vec3 iris = mix(pigment, vec3(dot(pigment, vec3(.3, .58, .12))), .60);
	// A íris recebe luz dispersa na metade inferior do estroma.
	float cup = smoothstep(-.036,.048,-d.y) * (1. - smoothstep(.29,.414,r));
	iris *= (.80 + .76 * smoothstep(.17, .34, r) + .37 * cup) * ray;
	iris += cup * vec3(.034,.024,.016);
	iris *= 1. - .73 * smoothstep(.317, .414, r);
	float aa = clamp(pixel * 3.4, .017, .116);
	vec3 c = mix(iris, white, smoothstep(.402 - aa, .402 + aa, r));
	c = mix(vec3(.003, .004, .007), c, smoothstep(.158 - aa, .158 + aa, r + .016 * state.z));
	// Sombra da pálpebra acompanha a piscada e o lado ferido.
	float closed = clamp(s > 0. ? lids.x : lids.y, 0., 1.);
	float lid_shadow = smoothstep(-.015, .079, d.y + d.z*d.z*1.17 + .074 * closed);
	// O carúnculo aparece só no canto medial. A película lacrimal
	// segue a curva da pálpebra inferior, afinando nos cantos.
	float canthus = smoothstep(.092,.143,-d.z*s);
	c = mix(c, vec3(.42,.153,.122),canthus * .71);
	float lid_y = d.y + .032 - d.z*d.z*1.68;
	float film_width = max(.0047,pixel*.64);
	float film = (1.-smoothstep(.0,film_width,abs(lid_y))) * (.0047/film_width);
	film *= (1.-corner) * (1.-.5*lid_shadow);
	c *= 1. - .30 * lid_shadow;
	c *= 1. - .19 * (1.-smoothstep(.0,.09,abs(d.y+.09))) * corner;
	// A superfície curva da córnea devolve o painel do teto. O reflexo
	// se desloca com a vista e nunca é pintado sobre a pálpebra.
	vec3 axis = reflect(-VIEW, NORMAL);
	vec2 tilt = axis.xy - vec2(-.255, .352);
	float key = 1. - smoothstep(.045, .137, length(tilt * vec2(.92, 1.36)));
	// Reflexo menor da fileira de luzes à frente do atleta.
	vec2 centre = vec2(.018, .020) + VIEW.xy * .031;
	float radius = length((d.zy - centre) * vec2(.91, 1.49));
	float panel = (1. - smoothstep(.004, .015 + pixel*.43, radius)) * min(1.,.019/max(pixel,.001));
	float fill = 1. - smoothstep(.02, .073, length(axis.xy - vec2(.28, .29)));
	// A pálpebra edemaciada intercepta o painel antes de cobrir
	// totalmente a íris. Não deixar um risco luminoso no olho fechado.
	float shade = max(smoothstep(.63,.983,hurt), smoothstep(.43,.98,closed));
	vec3 wet = vec3(.89,.95,1.) * ((.45 * key + .18 * fill) * max(axis.z, .0) + 1.15 * panel) * (1. - .72*lid_shadow)
		+ .18 * c * (1. - corner) + vec3(.073,.082,.09)*film;
	// A arcada tapa o refletor de cima. A esclera devolve o que entra pelos lados, e o olhar continua legível.
	EMISSION = (wet + c * vec3(.046,.048,.051) * smoothstep(.36,.46,r)) * (1.-.97*shade);
	ALBEDO = c*(1.-.63*shade);
	ROUGHNESS = .19 - .073*film + .33*shade;
	SPECULAR = .37*(1.-.92*shade);
	COR_SAIDA_LUZ
}
