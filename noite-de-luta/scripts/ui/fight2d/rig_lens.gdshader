shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"
// Lente de cada cabeça móvel: um ponto aceso de lado e um clarão quando o facho passa pela câmera.
varying flat vec4 ink;
varying flat float stare;

void vertex() {
	ink = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	vec3 aim = normalize(-MODEL_MATRIX[1].xyz);
	float facing = max(dot(aim, to), 0.);
	stare = pow(facing, 60.);
	float size = (.62 + 5.2 * stare * ink.a) * step(.002, ink.a);
	// Placa virada para a câmera, um palmo à frente da lente para a carcaça não cortar o clarão.
	vec3 eye = (VIEW_MATRIX * vec4(at + aim * .8 + to * .5, 1.)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(eye + vec3((UV - .5) * size * vec2(1., -1.), 0.), 1.);
}

void fragment() {
	vec2 q = (UV - .5) * 2.;
	float d = dot(q, q);
	float core = exp(-d * 26.);
	float halo = exp(-d * 4.2) * .16 * stare;
	float spokes = exp(-abs(q.y) * 34.) * exp(-q.x * q.x * 3.2) * .34 * stare;
	ALBEDO = mix(ink.rgb, vec3(1., .98, .94), .55) * (core * (.55 + 1.1 * stare) + halo + spokes) * min(1., ink.a * 1.6);
	ALBEDO *= 1. - smoothstep(.72, 1., d);
	COR_SAIDA
}
