shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Pelúcia dos mascotes. A primeira camada é o tecido de base; as seguintes repetem o corpo um pouco mais para fora
// e recortam os fios, que afinam até a ponta. O alfa da cor de cada vértice diz o comprimento: 0 é peça lisa.
uniform float camada = 0.0;           // 0 base, 1 ponta do fio
uniform float comprimento = 0.021;
uniform float vento = 0.0;
varying vec3 molde;
varying vec3 dir;
varying float pelo;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float ruido(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	molde = CUSTOM0.xyz;
	pelo = COLOR.a;
	dir = NORMAL;
	float c = camada * comprimento * pelo;
	// O fio nasce em pé e deita com o peso.
	VERTEX += NORMAL * c + vec3(0.0, -0.45 * camada * c, 0.0);
}

void fragment() {
	vec3 cor = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));      // na borda do triângulo a cor preta interpola abaixo de zero
	float mecha = ruido(molde * 34.0);
	if (camada > 0.01) {
		if (pelo < 0.05) {
			discard;
		}
		// Projeção no eixo dominante do molde: o fio fica do mesmo tamanho em todo o corpo.
		vec3 q = molde * 300.0 + (mecha - 0.5) * 2.2 * camada;
		vec3 id = floor(q);
		// raízes fora da grade: em fileiras o pelo desenharia uma impressão digital
		vec3 f = fract(q) - 0.5 - 0.5 * (vec3(h31(id + 1.7), h31(id + 5.3), h31(id + 9.1)) - 0.5);
		float alto = h31(id) * 0.55 + 0.45 * mecha + 0.16;
		float raio = 0.52 * (1.0 - camada / max(alto, 0.05));
		if (camada > alto || length(f) > 0.18 + raio) {
			discard;
		}
	}
	float liso = 1.0 - smoothstep(0.02, 0.08, pelo);
	// Raiz escura e ponta clara dão a espessura; mechas quebram a cor chapada.
	float sombra = mix(0.60 + 0.52 * camada, 1.0, liso);
	cor *= sombra * mix(0.88 + 0.24 * mecha, 1.0, liso);
	ALBEDO = cor;
	ROUGHNESS = mix(0.94, 0.30, liso);
	SPECULAR = mix(0.18, 0.5, liso);
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	RIM = mix(0.35, 0.0, liso);
	RIM_TINT = 0.7;
	ALBEDO += cor * borda * 0.45 * (1.0 - liso);
	AO = mix(0.72 + 0.28 * camada, 1.0, liso);
}
