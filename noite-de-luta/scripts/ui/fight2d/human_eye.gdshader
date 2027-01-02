shader_type spatial;
render_mode cull_back, specular_disabled;
#include "cor_saida.gdshaderinc"
// Globo ocular: esclera com vasos, íris raiada, pupila e o reflexo úmido da córnea.
uniform vec4 iris_l : source_color, color_conversion_disabled = vec4(.22, .12, .06, 1.);
uniform vec4 iris_r : source_color, color_conversion_disabled = vec4(.22, .12, .06, 1.);
uniform vec4 state : source_color, color_conversion_disabled = vec4(0.); // cansaço, inchaço, clarão, lado machucado
varying vec3 tp;
uniform vec2 lids = vec2(0.);
uniform vec2 hurt_eye = vec2(0.); // inchaço em volta do olho direito e do esquerdo
uniform vec2 blood_eye = vec2(0.); // sangue que entrou em cada olho
uniform vec3 stroma = vec3(1., .5, .5); // raio, direção das fibras e pigmento peripupilar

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
	d.y += .004; // olhar logo abaixo do centro óptico
	float r = length(d.yz) / .1465;
	float a = atan(d.y, d.z);
	float phase = 6.283185 * stroma.y + s*.72;
	float hurt = s > 0. ? hurt_eye.x : hurt_eye.y;
	float gore = s > 0. ? blood_eye.x : blood_eye.y;
	// Cantos da esclera sob as pálpebras. O contraste cai nas
	// extremidades sem fechar o olhar com uma borda preta.
	float corner = smoothstep(.077, .149, abs(d.z));
	vec3 white = vec3(.515, .485, .455) * (1. - .25 * smoothstep(.57, 1., r));
	white *= 1. - corner * vec3(.20, .30, .29);
	float vessel = pow(abs(sin(a * 9. + phase + 5. * sin(r * 7. + a * 3.))), 22.) * smoothstep(.55, 1.1, r);
	vessel *= 1. - smoothstep(.003, .021, length(fwidth(d.yz)));
	white = mix(white, vec3(.52, .17, .13), clamp(vessel * .5 + .28 * smoothstep(.7, 1.15, r), 0., 1.) * (.46 + .42 * state.x + .71 * hurt));
	vec3 pigment = s > 0. ? iris_l.rgb : iris_r.rgb;
	// Filamentos radiais e anel límbico. A média substitui os raios
	// quando a câmera já não resolve a largura de um filamento.
	float pixel = length(fwidth(d.yz));
	float fine = 1. - smoothstep(.003, .016, pixel);
	// A íris recuada acompanha a rotação do globo por baixo da córnea.
	// Os capilares e o reflexo continuam no raio externo do olho.
	r /= stroma.x;
	float fiber = sin(a * 38. + phase + 3. * sin(a * 17. + r * 3. + phase));
	float fleck = h2(floor(vec2(a * 27., r * 12.))) - .5;
	float ray = 1. + fine * (.26 * fiber + .21 * fleck);
	float lightness = dot(pigment, vec3(.3, .58, .12));
	// Com a luz da arena os olhos claros chegavam à mesma luminância
	// da esclera. Comprimir só os tons altos, preservando castanhos.
	vec3 iris = mix(pigment, vec3(lightness), .32);
	iris *= .92 / (1. + 1.36 * max(0.,lightness - .235));
	// O refletor da arena devolve quase o dobro da claridade do material: o olho castanho saía cor de mel.
	iris *= mix(.74, .90, smoothstep(.13, .46, lightness));
	// Colarete irregular em volta da pupila. O estroma é côncavo e
	// concentra a luz na parte oposta à imagem do painel na córnea.
	float pupil = .161 - .024 * clamp(state.z, 0., 1.);
	float ring = r - pupil - .079 - .013 * fine * (fiber + fleck);
	float collarette = 1. - smoothstep(.0, .046, abs(ring));
	float cup = smoothstep(-.042, .044, -d.y) * (1. - smoothstep(.30, .418, r));
	iris *= (.73 + .55 * smoothstep(.15, .32, r) + .39 * cup) * ray;
	iris += (vec3(.020,.014,.010)*cup + vec3(.018,.012,.008)*collarette) * (1.-smoothstep(.19,.54,lightness));
	// Criptas do estroma e um anel quente junto à pupila. A borda
	// externa escurece primeiro sob a pálpebra superior.
	float crest = sin(19.*a + 14.*r + phase + .72*fiber);
	float groove = (1. - smoothstep(.19, .81, abs(crest))) * fine;
	float honey = (1. - smoothstep(.16,.314,r)) * smoothstep(.2,.91,stroma.z);
	iris *= mix(vec3(1.),vec3(1.15, .90, .66), honey);
	iris *= (1. - .29 * groove) * (1. - .74 * smoothstep(.328,.422,r));
	float aa = clamp(pixel * 3.4, .019, .14);
	vec3 c = mix(iris, white, smoothstep(.418 - aa, .418 + aa, r));
	c = mix(vec3(.014, .012, .016), c, smoothstep(pupil - aa, pupil + aa, r));
	// Sangue dentro do olho: tinge a esclera inteira, junta na pálpebra de baixo e fica ralo por cima da íris.
	float pool = smoothstep(.035, -.055, d.y + .05 * (1. - gore) - .6 * d.z * d.z);
	float stain = gore * clamp(.34 + .62 * pool + .30 * corner + .22 * sin(a * 5. + phase), 0., 1.);
	c = mix(c, c * vec3(.92, .16, .12) + vec3(.10, .006, .004), clamp(stain * 1.25, 0., .94));
	// Sombra da pálpebra acompanha a piscada e o lado ferido.
	float closed = clamp(s > 0. ? lids.x : lids.y, 0., 1.);
	float lid_shadow = smoothstep(-.011, .060, d.y + d.z*d.z*1.38 + .083 * closed);
	// O carúnculo aparece só no canto medial. A película lacrimal
	// segue a curva da pálpebra inferior, afinando nos cantos.
	float canthus = smoothstep(.092,.143,-d.z*s);
	c = mix(c, vec3(.42,.153,.122),canthus * .71);
	float lid_y = d.y + .032 - d.z*d.z*1.68;
	float film_width = max(.0047,pixel*.64);
	float film = (1.-smoothstep(.0,film_width,abs(lid_y))) * (.0047/film_width);
	film *= (1.-corner) * (1.-.5*lid_shadow);
	c *= 1. - .40 * lid_shadow;
	c *= 1. - .19 * (1.-smoothstep(.0,.09,abs(d.y+.09))) * corner;
	// A superfície curva da córnea devolve os painéis sobre a arena.
	// A largura angular aumenta com a distância e a energia cai na
	// mesma proporção.
	vec3 axis = reflect(-VIEW, NORMAL);
	vec3 world = mat3(INV_VIEW_MATRIX) * axis;
	float span = clamp(4.9 * pixel,.022,.28);
	vec2 tilt = vec2(axis.x + .206, world.y - .298);
	float key = 1. - smoothstep(.069 - .5 * span, .149 + span, length(tilt * vec2(.78, 1.45)));
	float fill = 1. - smoothstep(.016 - .46 * span, .070 + span, length(vec2(axis.x - .358, world.y - .242)));
	float panel = (key + .43 * fill) * max(axis.z, .0) * (.094 / (.078 + span));
	// A lente transparente tem curvatura maior que o globo. A pequena
	// imagem da luz frontal desloca-se sobre a pupila com o olhar.
	vec2 centre = vec2(.016,.012) - vec2(axis.x,world.y) * .008;
	float radius = length((d.zy - centre) * vec2(.96,1.42));
	float frontal = 1. - smoothstep(.003,.013 + pixel * .5,radius);
	panel = max(panel, frontal * min(1.,.017 / max(pixel,.001)));
	panel *= (1. - .73 * lid_shadow) * (1. - smoothstep(.34,.64,r));
	// A pálpebra edemaciada intercepta o painel antes de cobrir
	// totalmente a íris. Não deixar um risco luminoso no olho fechado.
	float shade = max(smoothstep(.63,.983,hurt), smoothstep(.48,.90,closed));
	vec3 wet = vec3(.89,.95,1.) * 1.26 * panel + vec3(.055,.061,.070)*film;
	// A arcada tapa o refletor de cima. A esclera devolve o que entra pelos lados, e o olhar continua legível.
	EMISSION = (wet + c * mix(.36,.27,smoothstep(.38,.52,r)) * (1. - .58 * corner)) * (1.-.97*shade);
	ALBEDO = c*(1.-.88*shade);
	ROUGHNESS = .46 + .36*shade;
	SPECULAR = 0.;
	COR_SAIDA_LUZ
}
