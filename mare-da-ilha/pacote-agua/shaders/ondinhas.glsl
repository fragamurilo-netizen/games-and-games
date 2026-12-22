#[compute]
#version 450
// Superfície da piscina: equação de onda em grade, com as raias comendo a onda e a borda devolvendo parte.
// r = altura (m), g = altura no passo anterior, b = espuma, a = água mexida (bolha embaixo da superfície).
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict readonly image2D antes;
layout(rgba16f, set = 1, binding = 0) uniform restrict writeonly image2D depois;
struct Fonte { vec4 p; vec4 q; };          // p: x, z (m, a partir do canto), raio, empurrão (m/s); q: espuma/s, bolha/s, -, -
layout(std430, set = 2, binding = 0) restrict readonly buffer Fontes { Fonte f[]; } fontes;
layout(std430, set = 2, binding = 1) restrict readonly buffer Raias { float z[]; } raias;
layout(push_constant, std430) uniform Dados {
	float cel; float dt; float c; float amortece;
	float espuma_dura; float borda; int n_fontes; int n_raias;
} d;

void main() {
	ivec2 i = ivec2(gl_GlobalInvocationID.xy), n = imageSize(antes);
	if (i.x >= n.x || i.y >= n.y) return;
	ivec2 m = n - 1;
	vec4 o = imageLoad(antes, i);
	vec4 e = imageLoad(antes, clamp(i + ivec2(-1, 0), ivec2(0), m)), w = imageLoad(antes, clamp(i + ivec2(1, 0), ivec2(0), m));
	vec4 a = imageLoad(antes, clamp(i + ivec2(0, -1), ivec2(0), m)), b = imageLoad(antes, clamp(i + ivec2(0, 1), ivec2(0), m));
	vec4 v1 = imageLoad(antes, clamp(i + ivec2(-1, -1), ivec2(0), m)), v2 = imageLoad(antes, clamp(i + ivec2(1, 1), ivec2(0), m));
	vec4 v3 = imageLoad(antes, clamp(i + ivec2(1, -1), ivec2(0), m)), v4 = imageLoad(antes, clamp(i + ivec2(-1, 1), ivec2(0), m));
	// laplaciano de nove pontos: o anel sai redondo
	float lap = ((e.r + w.r + a.r + b.r) * 4.0 + v1.r + v2.r + v3.r + v4.r - 20.0 * o.r) / 6.0;
	float k = d.c * d.dt / d.cel; k *= k;
	float h = o.r + (o.r - o.g) * exp(-d.amortece * d.dt) + k * lap;
	vec4 med = (e + w + a + b) * 0.25;
	float esp = mix(o.b, med.b, min(d.dt * 2.2, 0.5)) * exp(-d.dt / d.espuma_dura);
	float bol = mix(o.a, med.a, min(d.dt * 5.0, 0.5)) * exp(-d.dt / (d.espuma_dura * 0.7));
	vec2 P = (vec2(i) + 0.5) * d.cel;
	float ant = o.r;
	for (int q = 0; q < d.n_fontes; q++) {
		vec4 s = fontes.f[q].p; vec2 r = P - s.xy;
		float x = dot(r, r) / (s.z * s.z);
		if (x > 9.0) continue;
		float g = exp(-x);
		// empurra e devolve a mesma água (o nível não sobe); mexe nos dois instantes para não virar impulso
		float e2 = s.w * d.dt * g * (1.0 - x); h += e2; ant += e2;
		esp += fontes.f[q].q.x * d.dt * g; bol += fontes.f[q].q.y * d.dt * g;
	}
	for (int q = 0; q < d.n_raias; q++) h = mix(h, med.r * 0.6, 0.35 * smoothstep(0.12, 0.04, abs(P.y - raias.z[q])));
	int perto = min(min(i.x, i.y), min(m.x - i.x, m.y - i.y));
	if (perto < 3) h *= 1.0 - d.borda;
	h = clamp(h, -0.45, 0.45);
	imageStore(depois, i, vec4(h, ant, clamp(esp, 0.0, 1.6), clamp(bol, 0.0, 1.6)));
}
