// Forma da onda, igual à de scripts/mar/mar.gd (mudou aqui, mude lá).
#define MAXO 9
const float G = 9.81;
const float WB = 5.0; const float WF = 4.6;
const float PRE = 48.0; const float OV = 56.0; const float CO = 40.0; const float BO = 16.0;
const float LIN = 160.0; const float COL = 224.0; const float C_A = 88.0; const float C_B = 200.0;
uniform sampler2DArray perfis : filter_linear, repeat_disable;
uniform sampler2D linhas : filter_linear, repeat_disable; // por onda: tb, H, camada, variação
uniform sampler2D costa_tex : filter_linear, repeat_disable; // por x: z da praia, z da quebra, recorte
uniform vec4 ondas[MAXO]; // zc, t desde a chegada, linha na textura, vão máximo (m)
uniform int n_ondas = 0;
uniform float t_mar = 0.0;
uniform float cb = 4.6;      // velocidade da onda na quebra
uniform float x0 = -256.0;
uniform float dx = 1.0;
uniform float t_co = 2.4;    // duração do tubo depois do toque (em raiz de H/g)
uniform float t_bo = 9.0;    // segundos de espumeiro
uniform float mare = 0.0;
uniform vec4 fundo_ondas[3]; // kx, kz, w, amplitude

vec4 linha_de(int k, float x) {
	return textureLod(linhas, vec2((x - x0) / (512.0 * dx), (ondas[k].z + 0.5) / float(MAXO)), 0.0);
}
vec3 costa(float x) { return textureLod(costa_tex, vec2((x - x0) / (512.0 * dx), 0.5), 0.0).xyz; }
float por_cam(vec4 t, float c) { float k = clamp(floor(c), 0.0, 2.0); return mix(t[int(k)], t[int(k) + 1], clamp(c - k, 0.0, 1.0)); }

struct Fase { float p; float H; float A; float st; float cam; float extra; };

float fase_p(float tr, float H, float cam) {
	float u = sqrt(max(H, 0.15) / G);
	float tp = por_cam(vec4(3.2, 3.2, 4.0, 3.1), cam) * u * 1.25, to = por_cam(vec4(1.5, 1.48, 1.52, 1.77), cam) * u;
	float tc = t_co * u;
	if (tr < 0.0) return max(tr / tp, -3.0);
	if (tr < to) return tr / to;
	if (tr < to + tc) return 1.0 + (tr - to) / tc;
	return min(2.0 + (tr - to - tc) / t_bo, 3.0);
}
Fase fase(int k, float x) {
	vec4 L = linha_de(k, x);
	Fase f; f.H = max(L.y, 0.05); f.cam = L.z; f.extra = L.w;
	f.p = fase_p(ondas[k].y - L.x, f.H, f.cam);
	float s = smoothstep(-0.55, -3.0, f.p);
	f.st = min(1.0 + 3.0 * s, ondas[k].w / (f.H * (WB + WF)));
	float zs = costa(x).x;
	float raso = smoothstep(zs + 2.0, zs - 45.0, ondas[k].x);
	f.A = mix(1.0, 0.55, s) * mix(0.0, 1.0, raso);
	f.A *= smoothstep(-1500.0, -700.0, ondas[k].x) * 0.35 + 0.65;
	return f;
}
float linha_tex(float p) {
	float l = p <= 0.0 ? max(p + 1.0, 0.0) * PRE : p <= 1.0 ? PRE + p * (OV - 1.0) : p <= 2.0 ? PRE + OV - 1.0 + (p - 1.0) * CO : PRE + OV - 1.0 + CO + min(p - 2.0, 1.0) * BO;
	return (min(l, LIN - 1.0) + 0.5) / LIN;
}
vec4 perfil(float cam, float p, float col) {
	float k = clamp(floor(cam), 0.0, 2.0), f = clamp(cam - k, 0.0, 1.0);
	vec2 uv = vec2((col + 0.5) / COL, linha_tex(p));
	return mix(textureLod(perfis, vec3(uv, k), 0.0), textureLod(perfis, vec3(uv, k + 1.0), 0.0), f);
}
float swell_fundo(vec2 q) {
	float h = 0.0;
	for (int i = 0; i < 3; i++) h += fundo_ondas[i].w * cos(dot(fundo_ondas[i].xy, q) - fundo_ondas[i].z * t_mar);
	return h;
}
