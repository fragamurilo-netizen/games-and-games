#[compute]
#version 450
// Desfoque de movimento da lente, em três passagens (constante `modo`):
//   0  maior velocidade de cada bloco de pixels
//   1  maior velocidade entre os blocos vizinhos (o rastro sai da silhueta de quem se mexe)
//   2  soma as amostras ao longo do rastro, separando quem está na frente de quem está atrás
//   3  devolve o resultado para a imagem
// A velocidade vem do próprio Godot (posição na tela agora e no quadro anterior). O céu não a escreve: ali ela sai
// do giro da câmera.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D cor;
layout(set = 0, binding = 1) uniform sampler2D prof;
layout(set = 0, binding = 2) uniform sampler2D vel;
layout(set = 0, binding = 3) uniform sampler2D bloco;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image2D saida;
layout(push_constant, std430) uniform Params {
	mat4 volta;          // tela de agora -> tela do quadro anterior
	ivec2 tam;           // tamanho da imagem de saída desta passagem
	vec2 inv;            // 1 / tamanho da imagem do jogo
	int modo;
	int amostras;
	float obturador;     // fração do quadro em que a lente fica aberta
	float maximo;        // rastro máximo, em pixels
} p;

const int BLOCO = 20;

// Rastro em pixels. Devolve o deslocamento do quadro inteiro já limitado.
vec2 rastro(ivec2 q) {
	vec2 v = texelFetch(vel, q, 0).xy;
	if (v.x <= -0.99 && v.y <= -0.99) {
		vec2 uv = (vec2(q) + 0.5) * p.inv;
		float d = texelFetch(prof, q, 0).r;
		vec4 a = p.volta * vec4(uv * 2.0 - 1.0, max(d, 0.0000001), 1.0);
		v = (a.xy / a.w) * 0.5 + 0.5 - uv;
	}
	v *= p.obturador / p.inv;
	float l = length(v);
	return l > p.maximo ? v * (p.maximo / l) : v;
}

float ruido(vec2 q) {
	return fract(52.9829189 * fract(dot(q, vec2(0.06711056, 0.00583715))));
}

float cone(float dist, float v) {
	return clamp(1.0 - dist / max(v, 0.0001), 0.0, 1.0);
}

float cilindro(float dist, float v) {
	return 1.0 - smoothstep(0.95 * v, 1.05 * v + 0.0001, dist);
}

// 1 quando `a` está na frente de `b`. O Godot guarda a profundidade invertida: perto é maior.
float frente(float a, float b) {
	return clamp(1.0 + (a - b) / max(0.03 * max(a, b), 0.0000001), 0.0, 1.0);
}

// Cor que não existe: sem número, infinita ou negativa. Uma só delas, borrada pela lente, vira uma mancha preta.
bool ruim(vec3 v) {
	return any(isnan(v)) || any(isinf(v)) || min(v.r, min(v.g, v.b)) < -0.0005;
}

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= p.tam.x || q.y >= p.tam.y) {
		return;
	}
	if (p.modo == 0) {
		ivec2 lim = textureSize(vel, 0) - 1;
		vec2 m = vec2(0.0);
		float ml = 0.0;
		for (int y = 0; y < BLOCO; y += 2) {
			for (int x = 0; x < BLOCO; x += 2) {
				vec2 v = rastro(min(q * BLOCO + ivec2(x, y), lim));
				float l = dot(v, v);
				if (l > ml) {
					ml = l;
					m = v;
				}
			}
		}
		imageStore(saida, q, vec4(m, 0.0, 0.0));
		return;
	}
	if (p.modo == 1) {
		ivec2 lim = textureSize(bloco, 0) - 1;
		vec2 m = vec2(0.0);
		float ml = 0.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 v = texelFetch(bloco, clamp(q + ivec2(x, y), ivec2(0), lim), 0).xy;
				float l = dot(v, v);
				if (l > ml) {
					ml = l;
					m = v;
				}
			}
		}
		imageStore(saida, q, vec4(m, 0.0, 0.0));
		return;
	}
	vec4 c = texelFetch(cor, q, 0);
	if (ruim(c.rgb)) {
		// um ponto inválido não pode se espalhar pelo rastro: vale a média dos vizinhos
		vec4 m = vec4(0.0);
		ivec2 fim = textureSize(cor, 0) - 1;
		for (int k = 0; k < 8; k++) {
			ivec2 d = ivec2[8](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1), ivec2(2, 1), ivec2(-2, 1), ivec2(1, -2), ivec2(-1, 2))[k];
			vec4 v = texelFetch(cor, clamp(q + d, ivec2(0), fim), 0);
			if (!ruim(v.rgb)) {
				m += vec4(min(v.rgb, vec3(24.0)), 1.0);
			}
		}
		c = vec4(m.rgb / max(m.a, 1.0), 1.0);
	}
	if (p.modo == 3) {
		imageStore(saida, q, c);
		return;
	}
	float gr = ruido(vec2(q));
	// a borda entre blocos some quando cada pixel sorteia um pouco de que bloco lê
	ivec2 bl = clamp((q + ivec2((vec2(gr, ruido(vec2(q.yx) + 17.0)) - 0.5) * float(BLOCO) * 0.8)) / BLOCO, ivec2(0), textureSize(bloco, 0) - 1);
	vec2 vb = texelFetch(bloco, bl, 0).xy;
	float lb = length(vb);
	if (lb < 0.7) {
		imageStore(saida, q, c);
		return;
	}
	float d0 = texelFetch(prof, q, 0).r;
	float l0 = max(length(rastro(q)), 0.5);
	ivec2 lim = textureSize(cor, 0) - 1;
	float peso = 1.0 / l0;
	vec3 soma = min(c.rgb, vec3(24.0)) * peso;
	int n = clamp(p.amostras, 5, 25);
	for (int i = 0; i < n; i++) {
		float t = mix(-0.5, 0.5, (float(i) + 0.5 + (gr - 0.5) * 0.8) / float(n));
		vec2 off = vb * t;
		ivec2 s = clamp(q + ivec2(round(off)), ivec2(0), lim);
		float dist = length(off);
		float ds = texelFetch(prof, s, 0).r;
		float ls = max(length(rastro(s)), 0.5);
		float f = frente(ds, d0);
		float b = frente(d0, ds);
		// raio de meia passada para cada lado: o rastro é centrado na posição de agora
		float w = f * cone(dist, ls * 0.5) + b * cone(dist, l0 * 0.5) + cilindro(dist, ls * 0.5) * cilindro(dist, l0 * 0.5) * 2.0;
		vec3 am = texelFetch(cor, s, 0).rgb;
		if (ruim(am)) {
			continue;
		}
		soma += min(am, vec3(24.0)) * w;
		peso += w;
	}
	imageStore(saida, q, vec4(soma / peso, c.a));
}
