shader_type spatial;
// Poeira e pó de magnésio das partículas: um cartão macio virado para a câmera. Cresce e se desfaz com a idade
// (INSTANCE_CUSTOM.y, que o ParticleProcessMaterial preenche) e some onde encosta em outra superfície.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_burley;

uniform float tamanho = 0.5;
uniform sampler2D fundo : hint_depth_texture, repeat_disable, filter_nearest;
varying flat vec3 dado;      // idade, semente, giro
varying vec3 centro;

float sorte(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sorte(i), sorte(i + vec2(1, 0)), f.x), mix(sorte(i + vec2(0, 1)), sorte(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float s = sorte(vec2(float(INSTANCE_ID) * 0.37, 4.1));
	dado = vec3(INSTANCE_CUSTOM.y, s, (s - 0.5) * 2.4 * INSTANCE_CUSTOM.y + s * 6.28);
	vec3 c = MODEL_MATRIX[3].xyz;
	float lado = length(MODEL_MATRIX[0].xyz) * tamanho * mix(0.30, 1.35, sqrt(INSTANCE_CUSTOM.y));
	float cg = cos(dado.z);
	float sg = sin(dado.z);
	vec2 v = mat2(vec2(cg, sg), vec2(-sg, cg)) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(INV_VIEW_MATRIX[0].xyz * lado, 0.0), vec4(INV_VIEW_MATRIX[1].xyz * lado, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * lado, 0.0), vec4(c, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	VERTEX = vec3(v, 0.0);
	// o tufo inteiro recebe a luz como uma bola, por cima
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(v * 1.2, 0.8));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 anda = vec2(dado.y * 19.0, dado.y * 31.0 - dado.x * 0.7);
	float n = ruido(UV * 2.7 + anda) * 0.60 + ruido(UV * 6.1 + anda * 1.7) * 0.28 + ruido(UV * 13.0 + anda) * 0.12;
	float a = smoothstep(1.0, 0.05, length(q) + (n - 0.5) * 1.0);
	float z = texture(fundo, SCREEN_UV).x;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float folga = -p.z / p.w + VERTEX.z;
	ALBEDO = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * mix(0.82, 1.06, n);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.25);
	ALPHA = clamp(a * COLOR.a * smoothstep(0.0, 0.25, folga) * smoothstep(0.0, 0.08, dado.x) * (1.0 - dado.x * 0.6), 0.0, 1.0);
}
