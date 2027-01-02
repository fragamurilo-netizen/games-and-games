shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "cor_saida.gdshaderinc"
// Estrela do filtro da lente em cada refletor da treliça. No plano geral da transmissão é ela que marca onde fica a jaula:
// quatro raios longos em X, quatro curtos em cruz e o miolo branco. O tamanho é da tela, porque nasce no vidro da câmera.
// Na câmera da luta os refletores estão fora do quadro e perto demais: a estrela não existe.
uniform float gain = 1.;
varying flat vec3 ink;
varying flat float force;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float luck = fract(sin(float(INSTANCE_ID) * 12.9898 + 4.1) * 43758.5453);
	ink = COLOR.rgb;
	force = gain * COLOR.a * smoothstep(36., 84., distance(at, CAMERA_POSITION_WORLD));
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.);
	float tall = mix(.20, .36, luck * luck) * step(.004, force);
	float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	clip.xy += (UV - .5) * 2. * vec2(tall / aspect, tall) * clip.w;
	POSITION = clip;
}

void fragment() {
	vec2 q = (UV - .5) * 2.;
	float d = length(q);
	vec2 x = vec2(q.x + q.y, q.x - q.y) * .7071;
	// Raio fino que não some no celular: nunca menos de um ponto de largura, e vai sumindo para a ponta.
	float fine = max(length(fwidth(q)) * .62, .0075);
	vec2 ray = exp(-pow(abs(x) / fine, vec2(1.25)));
	vec2 cross_ray = exp(-pow(abs(q) / fine, vec2(1.25)));
	float star = (ray.x + ray.y) * (exp(-d * 2.6) * .78 + exp(-d * 9.) * .60) + (cross_ray.x + cross_ray.y) * exp(-d * 6.4) * .62;
	float core = exp(-d * d * 420.) * 2.2;
	float halo = exp(-d * 9.) * .62 + exp(-d * 3.4) * .070;
	vec3 c = ink * (star + halo) + mix(ink, vec3(1.), .78) * core;
	ALBEDO = c * force * (1. - smoothstep(.72, 1., d));
	COR_SAIDA
}
