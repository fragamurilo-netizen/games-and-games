shader_type spatial;
// Cabelo, sobrancelha e cílios em cartões (MakeHuman, CC0).
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.45;
uniform float proc = 0.25;         // quanto do fio é desenhado aqui (1: a textura é lisa; perto de 0: a textura já traz os fios)
#include "athlete_light.gdshaderinc"
#include "rosto.gdshaderinc"
void vertex() {
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// cabelo claro de verdade não é branco: a cor mais clara fica num creme, e a luz forte não estoura
	float tl = dot(tint, vec3(0.3, 0.5, 0.2));
	tint *= min(1.0, 0.46 / max(tl, 0.001));
	// e nenhum cabelo natural é tinta pura: tira um pouco da saturação
	tint = mix(vec3(dot(tint, vec3(0.3, 0.5, 0.2))), tint, 0.86);
	// cabelo preto também não é preto chapado: tem um fundo castanho que deixa ver os fios
	tint = max(tint, vec3(0.030, 0.025, 0.022));
	// a textura tem o claro e o escuro de cada fio: o meio dela vale a cor do cabelo
	// cada textura foi pintada de um jeito (umas quase brancas, outras com manchas): o fio é o claro e o
	// escuro em relação à vizinhança, e a mancha grande entra só um pouco, como volume
	float lo = max(textureLod(tex, UV, 5.5).r, 0.07);
	float fio = clamp(pow(t.r / lo, 1.5), 0.28, 1.9);
	float bulk = clamp(mix(1.0, lo / 0.60, 0.40), 0.62, 1.18);
	ALBEDO = tint * 1.25 * bulk * mix(1.0, fio, 0.92);
	// fios em três escalas: mecha, fio e fio fino
	float far = clamp(1.0 - fwidth(UV.x) * 400.0, 0.0, 1.0);
	float far2 = clamp(1.0 - fwidth(UV.x) * 1100.0, 0.0, 1.0);
	float strand = fract(sin(floor(UV.x * 620.0) * 12.9898) * 43758.5);
	float fine = fract(sin(floor(UV.x * 1900.0 + strand * 3.0) * 39.3468) * 24634.63);
	// mechas: variação suave de tom de uma para a outra, sem degrau
	float lx = UV.x * 46.0;
	float l0 = fract(sin(floor(lx) * 78.233) * 43758.5);
	float l1 = fract(sin((floor(lx) + 1.0) * 78.233) * 43758.5);
	float lock_ = mix(l0, l1, smoothstep(0.0, 1.0, fract(lx)));
	// pontas e bordas desfiadas: onde o cartão já é ralo, só alguns fios chegam até o fim
	float thin = 1.0 - smoothstep(0.50, 0.985, t.a);
	float keep = mix(1.0, 0.25 + 1.35 * mix(strand, fine, 0.5 * far2), thin * far);
	ALPHA = t.a * keep;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// cada fio pega a luz de um jeito; entre os fios fica a sombra do fundo do cabelo
	float sh = mix(1.0, mix(1.0, 0.62 + 0.58 * strand, far) * mix(1.0, 0.84 + 0.30 * fine, far2), proc) * (0.92 + 0.16 * lock_);
	ALBEDO = max(ALBEDO, vec3(0.010, 0.008, 0.007)) * sh;
	// mechas um tom acima e um abaixo, como em cabelo de verdade
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.32, 1.16, 1.0) + vec3(0.012, 0.008, 0.003), smoothstep(0.62, 0.92, lock_) * 0.45);
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.70, 0.68, 0.68), smoothstep(0.38, 0.10, lock_) * 0.45);
	// a raiz e o miolo do cabelo ficam mais escuros que as pontas soltas
	ALBEDO *= mix(1.0, 0.72, smoothstep(0.75, 1.0, t.a) * (1.0 - strand * 0.5));
	vec3 side = normalize(dFdx(VERTEX) * dFdy(UV.y) - dFdy(VERTEX) * dFdx(UV.y) + vec3(1e-6));
	NORMAL = normalize(NORMAL + side * (((strand - 0.5) * 0.60 * far + (fine - 0.5) * 0.35 * far2) * proc + (lock_ - 0.5) * 0.22));
	// os fios pintados na textura viram relevo: a luz corre por eles e o brilho acompanha o penteado
	vec2 gr = vec2(dFdx(t.r), dFdy(t.r));
	NORMAL = normalize(NORMAL + vec3(clamp(gr * 3.2, vec2(-0.45), vec2(0.45)), 0.0) * (1.0 - proc));
	ROUGHNESS = mix(0.58 + 0.24 * (1.0 - smoothstep(0.8, 1.5, fio)), 0.62 + 0.24 * strand, proc);
	SPECULAR = mix(0.10 + 0.20 * smoothstep(0.9, 1.6, fio), 0.16, proc);
	BACKLIGHT = ALBEDO * 0.35;
	AO = mix(0.50, 1.0, t.a * keep);
	AO_LIGHT_AFFECT = 0.5;
}
