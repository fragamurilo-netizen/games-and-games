// O GL Compatibility recebe ALBEDO e EMISSION em sRGB e converte para linear sozinho, e nele o
// `source_color` não converte nada. Os outros renderizadores (o do PC) esperam cor linear. Por isso
// os shaders da luta fazem a conta inteira em sRGB, com `source_color, color_conversion_disabled` nos vetores, e terminam com COR_SAIDA.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define COR_SAIDA
#define COR_SAIDA_LUZ
#else
// A mesma aproximação que o GL usa, para as duas imagens saírem iguais.
vec3 cor_linear(vec3 c) {
	c = max(c, vec3(0.));
	return c * (c * (c * .305306011 + .682171111) + .012522878);
}
#define COR_SAIDA ALBEDO = cor_linear(ALBEDO);
#define COR_SAIDA_LUZ ALBEDO = cor_linear(ALBEDO); EMISSION = cor_linear(EMISSION);
#endif
