#[compute]
#version 450
// A água que sobe e desce a areia: equações de água rasa (volumes finitos, fluxo HLL com
// reconstrução hidrostática) numa faixa presa à linha da praia. A onda entra pela borda de fora como
// um rolo; daí em diante sobe por inércia, para, escorre de volta pela gravidade e bate na próxima.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0, std430) restrict readonly buffer Costa { vec4 costa[512]; };         // z da praia, largura até a quebra, recorte, 0
layout(set = 0, binding = 1, std430) restrict readonly buffer Alturas { float altura[2048]; };    // 4 ondas x 512
layout(set = 0, binding = 2, std430) restrict readonly buffer Num {
	vec4 onda[4];      // s da crista na coluna 0 (z), altura da linha, ligada, tempo
	vec4 corpo[8];     // x, z, vx, vz (vx > 900 = vazio)
	float x_esq, x0, dx, decl;
	float topo, prof, plato, mare;
	float cb, t, chuva, linha_alta;
	float s0, cel, relevo_on, n_corpos;
	vec4 resp;         // ondinhas longas: kx, w, amp, fase
};
layout(set = 0, binding = 3) uniform sampler2D relevo;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image2D mostra_p;   // fundura, nível, vx, vz
layout(set = 0, binding = 5, rgba16f) uniform restrict writeonly image2D mostra_q;   // espuma, úmida, lâmina, risco
layout(set = 0, binding = 6, std430) restrict buffer Resumo { vec4 resumo[]; };      // 256 x 40, para a física do jogo
layout(set = 1, binding = 0, rgba32f) uniform restrict readonly image2D a0;          // h, h.vx, h.vz, z da areia
layout(set = 1, binding = 1, rgba16f) uniform restrict readonly image2D b0;          // espuma, úmida, lâmina, risco
layout(set = 1, binding = 2, rgba32f) uniform restrict writeonly image2D a1;
layout(set = 1, binding = 3, rgba16f) uniform restrict writeonly image2D b1;

layout(push_constant, std430) uniform Empurra { int modo; int desloca; float dt; float dt_b; } pc;

const float G = 9.81;
const float SECO = 0.0012;
ivec2 T;

float qd(float a) { return a * a; }
vec4 da_costa(float x) {
	float f = clamp((x - x0) / dx - 0.5, 0.0, 510.99); int i = int(f);
	return mix(costa[i], costa[i + 1], f - float(i));
}
float da_onda(int k, float x) {
	float f = clamp((x - x0) / dx - 0.5, 0.0, 510.99); int i = int(f);
	return mix(altura[k * 512 + i], altura[k * 512 + i + 1], f - float(i));
}
// igual a Mar.chao() e praia.gdshaderinc
float areia(float x, float s, vec4 c) {
	if (s < 0.0) {
		float q = -s / c.y;
		float liso = pow(q, 0.8), laje = min(q * 5.0, 1.0) * 0.55 + 0.45 * smoothstep(0.55, 1.0, q);
		return -prof * mix(liso, laje, plato);
	}
	float h = topo * (1.0 - exp(-s * decl / topo));
	float cus = 0.085 * (cos(x * 0.49) + 0.6 * cos(x * 0.213 + 1.3)) * smoothstep(0.0, 2.5, s) * smoothstep(linha_alta + 7.0, linha_alta, s);
	float berma = 0.13 * exp(-qd((s - linha_alta - 1.4) / 1.5));
	float fofa = smoothstep(linha_alta - 0.4, linha_alta + 2.6, s);
	vec4 r = relevo_on > 0.5 ? textureLod(relevo, vec2(x, s + c.x) / 25.6, 0.0) : vec4(0.0);
	return h + cus + berma + (r.r * fofa + r.g * 0.35 * (1.0 - fofa) * smoothstep(0.0, 2.0, s));
}

struct Est { float h; vec2 u; float z; };
Est le(ivec2 p) {
	p.y = clamp(p.y, 0, T.y - 1); p.x = clamp(p.x, 0, T.x - 1);
	vec4 a = imageLoad(a0, p);
	Est e; e.h = max(a.x, 0.0); e.z = a.w;
	e.u = 2.0 * e.h * a.yz / (e.h * e.h + max(e.h * e.h, 4e-4));
	return e;
}
// fluxo pela face entre l e r (n = direção normal: x em .x), já com a parcela do degrau de l
vec3 hll(float hl, vec2 ul, float hr, vec2 ur) {
	if (hl < SECO && hr < SECO) return vec3(0.0);
	float cl = sqrt(G * hl), cr = sqrt(G * hr);
	float sl = min(ul.x - cl, ur.x - cr), sr = max(ul.x + cl, ur.x + cr);
	if (hl < SECO) { sl = ur.x - 2.0 * cr; sr = ur.x + cr; }
	if (hr < SECO) { sl = ul.x - cl; sr = ul.x + 2.0 * cl; }
	vec3 fl = vec3(hl * ul.x, hl * ul.x * ul.x + 0.5 * G * hl * hl, 0.0), fr = vec3(hr * ur.x, hr * ur.x * ur.x + 0.5 * G * hr * hr, 0.0);
	vec3 f;
	if (sl >= 0.0) f = fl; else if (sr <= 0.0) f = fr;
	else f = (sr * fl - sl * fr + sl * sr * (vec3(hr, hr * ur.x, 0.0) - vec3(hl, hl * ul.x, 0.0))) / max(sr - sl, 1e-5);
	f.z = f.x > 0.0 ? f.x * ul.y : f.x * ur.y;
	return f;
}
// contribuição da face para a célula `c` (vizinha `v`), com `c` do lado esquerdo do eixo
vec3 face(Est c, Est v, vec2 eixo, float sinal) {
	vec2 uc = vec2(dot(c.u, eixo) * sinal, dot(c.u, eixo.yx)), uv = vec2(dot(v.u, eixo) * sinal, dot(v.u, eixo.yx));
	float zm = max(c.z, v.z);
	float hc = max(0.0, c.h + c.z - zm), hv = max(0.0, v.h + v.z - zm);
	vec3 f = hll(hc, uc, hv, uv);
	f.y += 0.5 * G * (c.h * c.h - hc * hc);
	return vec3(f.x, vec2(eixo.x, eixo.y) * (f.y * sinal) + eixo.yx * f.z);
}
// nível que a onda impõe na borda de fora
vec3 borda(float x, float s, float zs) {
	float eta = 0.0, u = 0.0, esp = 0.0;
	for (int k = 0; k < 4; k++) {
		if (onda[k].z < 0.5) continue;
		float H = da_onda(k, x);
		float sc = onda[k].x - zs;                            // crista em relação à praia
		float A = 0.34 * min(H, 3.4) * smoothstep(5.0, -14.0, sc) * (0.72 + 0.56 * da_costa(x).z);
		float d = s - sc - 0.5 * H;                           // à frente do rolo é positivo
		float f = d > 0.0 ? exp(-qd(d / 0.7)) : exp(d / (3.0 + 1.9 * min(H, 3.4)));
		if (d < -40.0) f = 0.0;
		eta += A * f; esp = max(esp, f * smoothstep(0.08, 0.3, A));
	}
	eta += resp.z * sin(resp.x * x - resp.y * t);
	return vec3(eta, u, esp);
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	T = imageSize(a0);
	if (p.x >= T.x || p.y >= T.y) return;
	float x = x_esq + (float(p.x) + 0.5) * cel, s = s0 + (float(p.y) + 0.5) * cel;
	vec4 c = da_costa(x);

	if (pc.modo == 0) {                                       // começo e rolagem: traz o vizinho ou nasce parado
		ivec2 o = p + ivec2(pc.desloca, 0);
		if (o.x >= 0 && o.x < T.x) { imageStore(a1, p, imageLoad(a0, o)); imageStore(b1, p, imageLoad(b0, o)); return; }
		float z = areia(x, s, c);
		imageStore(a1, p, vec4(max(mare - z, 0.0), 0.0, 0.0, z));
		float um = smoothstep(linha_alta + 0.4, linha_alta - 0.8, s + 0.7 * sin(x * 0.31) + 0.4 * sin(x * 0.83));
		imageStore(b1, p, vec4(0.0, um * 0.92, 0.0, 0.0));
		return;
	}
	if (pc.modo == 2) {                                       // publica para os materiais e resume para o jogo
		vec4 a = imageLoad(a0, p), b = imageLoad(b0, p);
		Est e = le(p);
		imageStore(mostra_p, p, vec4(e.h, e.h + e.z, e.u));
		imageStore(mostra_q, p, b);
		if (p.x % 4 == 0 && p.y % 4 == 0) {
			float m = 0.0; vec2 v = vec2(0.0); float eta = 0.0;
			for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) { Est q = le(p + ivec2(i, j)); m += q.h / 16.0; v += q.u / 16.0; eta += (q.h + q.z) / 16.0; }
			resumo[(p.y / 4) * (T.x / 4) + p.x / 4] = vec4(m, eta, v);
		}
		return;
	}

	Est e = le(p), l = le(p - ivec2(1, 0)), r = le(p + ivec2(1, 0)), f = le(p - ivec2(0, 1)), g = le(p + ivec2(0, 1));
	if (p.y == T.y - 1) g.z = e.z + 5.0;
	vec3 soma = face(e, r, vec2(1, 0), 1.0) + face(e, l, vec2(1, 0), -1.0) + face(e, g, vec2(0, 1), 1.0) + face(e, f, vec2(0, 1), -1.0);
	vec3 U = vec3(e.h, e.h * e.u) - soma * pc.dt / cel;
	vec4 b = imageLoad(b0, p);
	U.x = max(U.x, 0.0);
	// a areia bebe: a seca bebe mais
	U.x = max(U.x - pc.dt * mix(0.0016, 0.00022, b.g) * step(0.0, s), 0.0);
	float h = U.x;
	vec2 u = 2.0 * h * U.yz / (h * h + max(h * h, 4e-4));
	// atrito com o fundo (Manning), implícito
	float v = length(u);
	u /= 1.0 + pc.dt * G * 0.00048 * v / pow(max(h, 0.004), 1.3333);
	u *= min(1.0, 7.0 / max(v, 1e-3));
	if (h < SECO) u = vec2(0.0);
	float faz = 0.0;
	// quem anda na água empurra e espirra
	for (int k = 0; k < int(n_corpos); k++) {
		vec2 d = vec2(x - corpo[k].x, s + c.x - corpo[k].y);
		float w = exp(-dot(d, d) / 0.09) * smoothstep(0.01, 0.06, h);
		float vc = length(corpo[k].zw);
		u = mix(u, corpo[k].zw * 0.9, w * min(vc, 1.0) * 0.5);
		faz = max(faz, 0.75 * w * smoothstep(0.6, 3.0, vc));
	}
	// borda de fora: a onda manda, e o que volta da praia sai sem bater
	float k_b = smoothstep(s0 + 7.0, s0 + 1.5, s);
	if (k_b > 0.0) {
		vec3 bo = borda(x, s, c.x);
		float hq = max(mare + bo.x - e.z, 0.05);
		float cel_on = sqrt(G * hq);
		vec2 uq = vec2(0.0, bo.x / hq * cel_on * 1.15);
		float kk = 1.0 - exp(-pc.dt * 14.0 * k_b);
		h = mix(h, hq, kk); u = mix(u, uq, kk);
		faz = max(faz, bo.z * k_b);
	}
	imageStore(a1, p, vec4(h, h * u, e.z));

	// ---- espuma, umidade, lâmina e risco de espuma na areia
	if (pc.dt_b <= 0.0) { imageStore(b1, p, b); return; }
	float db = pc.dt_b;
	vec2 q = vec2(p) - u * db / cel; q = clamp(q, vec2(0.0), vec2(T) - 1.001);
	ivec2 qi = ivec2(q); vec2 qf = q - vec2(qi);
	float esp = mix(mix(imageLoad(b0, qi).r, imageLoad(b0, qi + ivec2(1, 0)).r, qf.x), mix(imageLoad(b0, qi + ivec2(0, 1)).r, imageLoad(b0, qi + ivec2(1, 1)).r, qf.x), qf.y);
	if (h < SECO) esp = b.r * exp(-db * 1.5);
	float aperta = -((r.u.x - l.u.x) + (g.u.y - f.u.y)) / (2.0 * cel);      // água se amontoando = ar batido
	faz = max(faz, smoothstep(1.3, 4.0, aperta) * smoothstep(0.012, 0.05, h));
	// língua que avança sobre areia descoberta borbulha na ponta
	bool ponta = h > 0.004 && (g.h < 0.004 || f.h < 0.004 || l.h < 0.004 || r.h < 0.004);
	if (ponta) faz = max(faz, 0.85 * smoothstep(0.25, 0.9, u.y));
	esp = max(esp * exp(-db * mix(0.17, 0.30, smoothstep(0.02, 0.25, h))), faz);
	esp = min(esp, 1.0);
	float um = h > 0.002 ? 1.0 : b.g * exp(-db / 150.0);
	float lam = h > 0.0025 ? 1.0 : max(b.b - db * 0.12, 0.0);
	float risco = h > 0.02 ? b.a * exp(-db * 3.0) : b.a * exp(-db / 26.0);
	if (h < 0.006 && h > 0.0002) risco = max(risco, esp * 0.9 * smoothstep(0.7, 0.1, length(u)));
	if (chuva > 0.0) um = max(um, chuva);
	imageStore(b1, p, vec4(esp, um, lam, risco));
}
