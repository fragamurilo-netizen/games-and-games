shader_type spatial;
// Sobrancelha e cílios (cartões do MakeHuman, CC0): fios finos demais para o recorte duro, então aqui a borda é transparente.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
global uniform float stadium_rain;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cheia = 1.55;           // quanto a sobrancelha é fechada
#include "rosto.gdshaderinc"

varying vec2 brow;

void vertex() {
	brow = CUSTOM0.yz;
	rosto(VERTEX, NORMAL, TANGENT, CUSTOM2);
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// sobrancelha é mais escura e menos viva que o cabelo
	c = mix(vec3(l), c, 0.65) * min(1.0, 0.13 / max(l, 0.001));
	ALBEDO = max(c, vec3(0.011, 0.009, 0.008)) * mix(0.62, 1.55, t.r);
	// O tom segue os pelos da textura. A borda rareia sem virar
	// uma faixa sólida sobre a pálpebra ou a sobrancelha.
	float fibre = mix(0.86, 1.07, smoothstep(0.12, 0.78, t.a));
	// A cauda afina junto à têmpora. Preserve o recorte dos cílios.
	float outer = smoothstep(1.31, 1.84, abs(brow.x));
	float mask = mix(1.0, smoothstep(0.14, 0.40, abs(brow.x)) * (1.0 - 0.12 * outer), brow.y);
	// Os pelos nascem mais verticais junto ao nariz e deitam na cauda.
	float phase = UV.x * 49.0 + UV.y * mix(4.0, 26.0, smoothstep(0.3, 1.5, abs(brow.x)));
	float fine = (1.0 - smoothstep(0.11, 0.53, fwidth(phase))) * sin(TAU * phase);
	// Sob chuva, os fios se juntam e deixam frestas menores na raiz.
	float wet = stadium_rain * (0.43 + 0.36 * brow.y);
	float clump = 0.5 + 0.5 * sin(phase * 1.96 + 0.25 * sin(UV.y * 8.0));
	ALBEDO *= 1.0 - 0.31 * wet;
	fibre *= 1.0 + wet * (clump - 0.53) * 0.79;
	fibre *= 1.0 - 0.22 * brow.y * smoothstep(0.015, 0.15, fwidth(brow.x));
	ALPHA = 0.97 * mask * (1.0 - exp(-t.a * cheia * fibre * (1.95 + mix(0.42, 0.12, brow.y) * fine)));
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
