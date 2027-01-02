shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"
// Desenho projetado na lona: o nome de quem está sendo anunciado, um anel de marcas girando e raios que abrem do centro.
// É luz: soma na lona e some onde a lona acaba. Nada aqui é lido nas laterais da jaula.
uniform sampler2D word : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 word_size = vec2(1., .25); // meia largura e meia altura, em frações da meia lona
uniform float word_at = .672; // na faixa livre entre a marca da frente e a linha de fora
uniform vec4 ink : source_color, color_conversion_disabled = vec4(1.);
uniform float power = 0.;
uniform float clock = 0.;
uniform float open = 1.; // 0 a 1, do centro para fora
uniform float sides = 8.;

void fragment() {
	vec2 p = (UV - .5) * 2.;
	float r = length(p);
	float a = atan(p.y, p.x);
	float wedge = TAU / sides;
	float flat_r = r * cos(mod(a + wedge * .5, wedge) - wedge * .5);
	float aa = fwidth(r) + .001;
	float inside = 1. - smoothstep(.93, .96, flat_r);
	float front = 1. - smoothstep(open - .05, open + .01, r);
	// Anéis e marcas, como a mira de um projetor de palco.
	float ring = 1. - smoothstep(.004, .004 + aa * 1.5, abs(r - .815));
	float ticks = smoothstep(.30, .36, abs(fract((a + clock * .12) * 24. / TAU) - .5)) * (1. - smoothstep(.020, .020 + aa, abs(r - .850)));
	float bars = step(.5, fract((a - clock * .07) * 3. / TAU)) * (1. - smoothstep(.012, .012 + aa, abs(r - .905)));
	float rays = pow(.5 + .5 * cos(a * 16. - clock * .35), 6.) * smoothstep(.12, .9, r) * .20;
	// O nome aparece dos dois lados, lido de cada lado da jaula.
	vec2 at = vec2(p.x * sign(p.y), abs(p.y) - word_at) / word_size;
	float letter = max(abs(at.x), abs(at.y)) < 1. ? texture(word, at * .5 + .5).r : 0.;
	float calm = 1. - .85 * smoothstep(1.5, 1., max(abs(at.x) * .9, abs(at.y) * .8));
	float shape = (.75 * ring + .55 * ticks + .8 * bars + rays) * calm;
	// Borda colorida da projeção: lente de projetor separa um pouco as cores longe do centro.
	vec3 light = ink.rgb * (shape + .055 * (1. - .6 * r)) + mix(ink.rgb, vec3(1.), .62) * letter * .92;
	ALBEDO = light * power * inside * front;
	COR_SAIDA
}
