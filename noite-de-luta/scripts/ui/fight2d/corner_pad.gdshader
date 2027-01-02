shader_type spatial;
render_mode diffuse_burley;
#include "cor_saida.gdshaderinc"
// Vinil granulado. A emenda e a fita passam ao redor da espuma,
// acompanhando a curvatura do poste ou do tubo da grade.
uniform vec4 dye : source_color, color_conversion_disabled;
uniform float bands = 3.;
uniform float length_ratio = 3.;
uniform bool rail = false;
uniform vec4 piping_ink : source_color, color_conversion_disabled = vec4(0.);
// Espuma da jaula: capa de uma cor só, com a marca por cima. Sem cinta nem vivo, e gasta nas quinas.
uniform float plain = 0.;

float speckle(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * .1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

// O grão do vinil é liso: em quadradinhos ele chiava no reflexo do rolo, de perto.
float leather(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3. - 2. * f);
	return mix(mix(speckle(i), speckle(i + vec2(1., 0.)), f.x), mix(speckle(i + vec2(0., 1.)), speckle(i + 1.), f.x), f.y);
}

void fragment() {
	vec2 v = UV * vec2(1., length_ratio);
	float pixel = max(.0001, length(fwidth(v)));
	float grain = (leather(v * 145.) - .5) * (1. - smoothstep(.0016,.0062,pixel));
	float seam = abs(fract(UV.y * bands + (bands == 2. ? 0. : .5)) - .5);
	float line = abs(fract(UV.x * 4. + .02) - .5);
	float bevel = 1. - smoothstep(.0, .015 + pixel, line);
	float band = (1. - plain) * (1. - smoothstep(.018, .024 + pixel*.35, seam));
	float stitch = 1. - smoothstep(.001, .006 + pixel, abs(line - .036));
	float stitch_phase = abs(fract(v.y*58.)-.5);
	float marks = (1. - plain) * stitch * (1.-smoothstep(.19,.315,stitch_phase)) * (1.-smoothstep(.008, .024, pixel));
	// Pressão de cada ponto no vinil e pequenos vincos em diagonal na emenda.
	float pinch = (1. - plain) * (1.-smoothstep(.0,.074,abs(line-.036))) * (1.-smoothstep(.015,.044,pixel));
	float wrinkles = sin(v.x*174.+v.y*45.+6.*sin(v.y*19.)) * pinch;
	float crease = sin(v.y * 48. + sin(v.x * 21.)) * sin(v.y*6.7 + sin(v.x*14.));
	vec3 base = max(dye.rgb,vec3(.012,.015,.021));
	vec3 vinyl = base * (.97 + .06 * crease + .2 * grain - .32 * bevel + .56 * marks + .085*wrinkles);
	ALBEDO = mix(vinyl, vec3(.008,.01,.014), band*.70);
	// O vinil é comprimido pela cinta e ganha uma dobra de cada lado.
	float fold = exp(-55.*seam);
	if (!rail) {
		float end = min(UV.y,1.-UV.y);
		float tip = 1.-smoothstep(.037,.041+pixel*.25,end);
		float piping = 1.-smoothstep(.002,.005+pixel*.23,abs(end-.058));
		float ribs = .5+.5*sin(v.x*142.+2.*sin(v.y*32.));
		ALBEDO = mix(ALBEDO*(1.-.28*fold*ribs),vec3(.009,.012,.018),tip*.71);
		ALBEDO += piping * (.09+.36*base);
		ALBEDO += .035 * smoothstep(.86,.99,ribs)*fold;
	}
	if (plain > .5) {
		// As quinas da face reta ficam a um oitavo de volta da frente. É nelas que corpo e tela raspam a tinta.
		float corner = abs(abs(fract(UV.x + .5) - .5) - .375);
		float worn = leather(vec2(UV.x * 90., v.y * 17.)) * .55 + leather(vec2(UV.x * 210. + 7., v.y * 61.)) * .45;
		float chip = smoothstep(.62,.76,worn) * (1. - smoothstep(.002,.022,corner)) * (1. - smoothstep(.006,.022,pixel));
		ALBEDO = dye.rgb * (1. + .03*crease + .14*grain);
		ALBEDO = mix(ALBEDO, vec3(.03), .6*chip);
	}
	// Duplo vivo junto às extremidades das capas, sobre faixa de
	// gorgurão. Poupar o centro liso para a impressão do patrocínio.
	float cuff = min(UV.y,1.-UV.y);
	float aa = clamp(.53*fwidth(cuff),.00015,.009);
	float place = rail ? .097 : .104;
	float span = rail ? .009 : .018;
	float tape = 1.-smoothstep(span,span+aa,abs(cuff-place));
	float keyline = 1.-smoothstep(.0018,.0035+aa,abs(cuff-place+span*1.55));
	float ink = max(tape,.45*keyline)*piping_ink.a;
	ALBEDO = mix(ALBEDO,piping_ink.rgb*.78,ink);
	float reflection = smoothstep(.886,.998,abs(dot(normalize(NORMAL), normalize(vec3(.29,.74,.6)))));
	ALBEDO += vec3(.043,.048,.058)*reflection*(1.-band);
	// O vinil preto reflete os painéis do teto: sem isto o poste virava um buraco no quadro.
	float graze = 1. - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0., 1.);
	EMISSION = vec3(.92,.96,1.) * (.006 + .052 * graze * graze * graze) * (rail ? .8 : .45 + .75 * (1.-smoothstep(.1,1.,UV.y)));
	ROUGHNESS = clamp(.55 + grain*.16 - band*.18 + crease*.047 + .062*wrinkles + .18*marks, .26, .81);
	SPECULAR = rail ? .47 : .36;
	NORMAL_MAP = vec3(.5 + grain*.055 + .042*wrinkles, .5 + .02*crease - band*.054 + marks*.063, 1.);
	if (plain > .5) {
		// Vinil fosco: nos quadros o amarelo e o azul aparecem chapados, sem reflexo.
		ROUGHNESS = .80;
		SPECULAR = .22;
		NORMAL_MAP = vec3(.5 + grain*.03, .5 + .006*crease, 1.);
		EMISSION *= .6;
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// No PC as caixas de luz compridas já se refletem no vinil: o véu a mais deixava o preto cinza e o azul lavado.
	ALBEDO *= .72;
	SPECULAR *= .50;
	EMISSION *= .45;
#endif
	COR_SAIDA_LUZ
}
