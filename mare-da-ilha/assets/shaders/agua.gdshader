shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled, specular_schlick_ggx;
// O mar. Vértice: posição pelo perfil simulado. Fragmento: refração com absorção por cor,
// luz atravessando o lábio, marola animada, espuma por idade e filme molhado na areia.
#include "res://assets/shaders/mar.gdshaderinc"
#include "res://assets/shaders/praia.gdshaderinc"
uniform sampler2D marola : filter_linear, repeat_disable;
uniform sampler2D espuma : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D espuma_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rolo_t : filter_linear_mipmap_anisotropic, repeat_enable; // tufos do espumeiro
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform float centro_x = 0.0;
uniform vec3 centro;
uniform float vento = 3.0;
uniform float altura = 2.0;
uniform float decl_areia = 0.085;
uniform float chuva = 0.0;
uniform float submersa = 0.0;
uniform float mar_aberto = 0.0;   // 1 = recife no meio do oceano, sem areia
uniform vec3 absorve = vec3(0.42, 0.075, 0.05);
uniform vec3 espalha = vec3(0.004, 0.030, 0.036);
uniform vec3 sol_dir = vec3(0.3, 0.5, -0.6);   // para o sol
uniform vec3 sol_cor = vec3(1.0);
uniform vec3 ceu_cor = vec3(0.45, 0.6, 0.8);
uniform sampler2D rastro : filter_linear, repeat_disable; // esteira das pranchas: x,z relativos ao centro
uniform vec4 rastro_area = vec4(0.0, 0.0, 0.0, 1.0);

uniform float dbg = 0.0;
varying vec3 v_pos;       // mundo
varying vec2 v_mat;       // coordenada material (x, z da água)
varying vec2 v_mat2;      // idem medida pelas costas
varying float v_mistura;  // 0 frente, 1 costas
varying vec4 v_onda;      // p, coluna, H*A, camada
varying vec4 v_esp;       // rolo, espuma velha, idade, dentro da onda
varying float v_zona;     // 1 onde quem manda é a água simulada na areia
varying float v_extra;
varying vec3 v_rolo;      // arco a partir da crista (m), espuma à frente do pé, altura relativa

vec4 marola_em(vec2 uv, float t) {
	// atlas 8x6 de quadros em laço
	float f = fract(t / 8.0) * 48.0; float a = floor(f), k = f - a;
	uv = fract(uv);
	vec2 m = clamp(uv, 0.5 / 256.0, 1.0 - 0.5 / 256.0);
	float b = mod(a + 1.0, 48.0);
	vec2 ca = vec2(mod(a, 8.0), floor(a / 8.0)), cbq = vec2(mod(b, 8.0), floor(b / 8.0));
	return mix(textureLod(marola, (ca + m) / vec2(8.0, 6.0), 0.0), textureLod(marola, (cbq + m) / vec2(8.0, 6.0), 0.0), k);
}

vec2 a2(float n) { return fract(sin(vec2(n * 12.9898, n * 78.233) + 1.7) * 43758.5453); }
/// Espumeiro em movimento: q = (x, arco) em metros. Desce pela frente mais rápido que a onda e ferve:
/// duas fases que se revezam, cada uma com um pedaço novo da textura.
vec4 tufos(vec2 q, float esc, float vel, float ritmo, float lod) {
	float T = t_mar * ritmo + esc; float f0 = fract(T), f1 = fract(T + 0.5);
	vec2 u0 = (q - vec2(0.0, (f0 - 0.5) * vel / ritmo)) / esc + a2(floor(T)), u1 = (q - vec2(0.0, (f1 - 0.5) * vel / ritmo)) / esc + a2(floor(T + 0.5) + 37.0);
	float w = abs(f0 * 2.0 - 1.0);
	vec4 a = lod < 0.0 ? texture(rolo_t, u0) : textureLod(rolo_t, u0, lod), b = lod < 0.0 ? texture(rolo_t, u1) : textureLod(rolo_t, u1, lod);
	return (mix(a, b, w) - 0.5) / sqrt(w * w + (1.0 - w) * (1.0 - w)) + 0.5;
}

void vertex() {
	float tipo = VERTEX.y, par = VERTEX.z;
	float x = VERTEX.x + centro_x;
	vec3 cs = costa(x);
	float zs = cs.x;
	vec3 P; vec3 N = vec3(0.0, 1.0, 0.0);
	v_onda = vec4(-3.0, 0.0, 0.0, 1.0); v_esp = vec4(0.0); v_extra = 0.0; v_mistura = 0.0; v_rolo = vec3(0.0);
	int ant = -1;  // última onda que passou por aqui
	if (tipo >= -0.5 && tipo < 99.0) {
		int k = int(tipo + 0.5);
		Fase f = fase(k, x);
		float col = par;
		vec4 q = perfil(f.cam, f.p, col);
		float hx = f.H * f.st, hy = f.H * f.A;
		P = vec3(x, q.y * hy, ondas[k].x + q.x * hx);
		vec4 qa = perfil(f.cam, f.p, max(col - 1.0, 0.0)), qb = perfil(f.cam, f.p, min(col + 1.0, COL - 1.0));
		vec3 Tc = vec3(0.0, (qb.y - qa.y) * hy, (qb.x - qa.x) * hx);
		Fase g = fase(k, x + 0.4);
		vec4 q2 = perfil(g.cam, g.p, col);
		vec3 Tx = vec3(0.4, q2.y * g.H * g.A - P.y, q2.x * g.H * g.st - q.x * hx);
		N = normalize(cross(Tc, Tx));
		if (length(Tc) < 1e-5) N = vec3(0.0, 1.0, 0.0);
		float S = q.z * hx;
		v_mat = vec2(x, ondas[k].x + S);
		v_mat2 = v_mat;
		v_onda = vec4(f.p, col, hy, f.cam);
		v_extra = f.extra;
		ant = col >= C_A ? k - 1 : k;
		// rolo: do alto da crista ao pé, depois que o lábio toca
		float dentro = smoothstep(C_A, C_A + 8.0, col) * smoothstep(1.75, 1.45, f.p);
		float pe = 20.0 * textureLod(ruido, vec2(x * 0.11, t_mar * 0.12), 0.0).g;   // o pé avança em línguas
		float r = smoothstep(mix(0.92, 1.18, dentro), mix(1.24, 1.62, dentro), f.p) * smoothstep(C_A - 34.0, C_A - 14.0, col) * smoothstep(C_B + 8.0 - pe, C_B - 8.0 - pe, col);
		float arco = S - perfil(f.cam, f.p, C_A).z * hx;
		float dpe = S - perfil(f.cam, f.p, C_B - 14.0).z * hx;
		v_rolo = vec3(arco, smoothstep(1.25, 1.8, f.p) * smoothstep(-0.35 * f.H, 0.0, dpe) * exp(-max(dpe, 0.0) / (0.75 * f.H + 0.4)), q.y);
		// crista esfarelando na onda gorda e na ponta do lábio
		float gordo = smoothstep(1.0, 0.2, f.cam);
		r = max(r, smoothstep(-0.15, 0.5, f.p) * gordo * smoothstep(C_A - 12.0, C_A, col) * smoothstep(C_A + 14.0 + 90.0 * smoothstep(0.0, 1.0, f.p), C_A + 2.0, col));
		v_esp.x = r; v_esp.w = 1.0;
		// volume do espumeiro: borbulha para fora
		if (r > 0.01) {
			// níveis de detalhe casados com o passo da malha (0,34 m): sem bicos de triângulo
			float g1 = tufos(vec2(x, arco), 9.0, cb * 0.5, 0.45, 5.4).r, g2 = tufos(vec2(x + 3.0, arco), 3.4, cb * 0.65, 0.8, 7.2).r;
			float jog = textureLod(ruido, vec2(x * 0.035 + v_extra * 7.0, t_mar * 0.25), 0.0).r;
			// os altos arredondam (couve-flor), só os vãos são fundos: sem pico de montanha
			float vol = (g1 - 0.42) * 0.55 + (g2 - 0.45) * 0.22 + (jog - 0.5) * 0.36;
			vol = vol > 0.0 ? 0.17 * (1.0 - exp(-vol / 0.17)) : vol;
			P += N * r * hy * (vol + 0.05);
			// jatos que saltam da crista do rolo
			P.y += r * hy * (0.03 + 0.09 * smoothstep(0.35, 1.0, g2 * 0.5 + g1 * 0.5) * smoothstep(34.0, 4.0, abs(col - C_A - 8.0)) * (1.0 - dentro));
		}
	} else if (tipo < 0.0) {
		Fase f = fase(0, x);
		float zf = min(ondas[0].x + WF * f.H * f.st, zs + 45.0);
		if (mar_aberto > 0.5) { float pa = par * 0.5; P = vec3(x, 0.0, mix(zf, max(zs + 45.0, zf), pa) + 9000.0 * pa * pa * pa * pa); }
		else P = vec3(x, 0.0, par <= 1.0 ? mix(min(zf, zs - 10.0), zs - 10.0, par) : zs - 10.0 + 36.0 * (par - 1.0));
		v_mat = P.xz; v_mat2 = v_mat;
	} else if (tipo < 199.0) {
		int k = int(tipo - 100.0 + 0.5);
		Fase f = fase(k, x), g = fase(k + 1, x);
		float za = ondas[k].x - WB * f.H * f.st, zb = ondas[k + 1].x + WF * g.H * g.st;
		P = vec3(x, 0.0, mix(za, zb, par));
		v_mat = P.xz; v_mat2 = v_mat; ant = k;
	} else {
		int k = MAXO - 1;
		Fase f = fase(k, x);
		P = vec3(x, 0.0, mix(ondas[k].x - WB * f.H * f.st, -9000.0, par));
		v_mat = P.xz; v_mat2 = v_mat;
	}
	// ondulação de fundo e marola nos vértices
	float longe = smoothstep(420.0, 60.0, distance(P.xz, centro.xz));
	P.y += swell_fundo(P.xz) * 0.6 + mare;
	float am = (0.10 + abs(vento) * 0.035);
	float calmo = max(smoothstep(zs + 1.0, zs - 14.0, P.z), mar_aberto * 0.6);
	if (longe > 0.0) P.y += (marola_em(v_mat / 24.0, t_mar).b - 0.5) * 0.74 * am * 2.2 * longe * calmo * (1.0 - v_esp.x);
	// espuma que a onda anterior deixou
	float idade = 99.0;
	for (int j = 0; j < 2; j++) {
		int k = ant - j;
		if (k < 0 || k >= n_ondas) continue;
		vec4 L = linha_de(k, x);
		float d = ondas[k].x - v_mat.y;
		float id = d / cb;
		float quando = ondas[k].y - id - L.x;
		float u = sqrt(max(L.y, 0.15) / G);
		if (quando > u * 1.4 && id > -0.5) idade = min(idade, max(id, 0.0) + (1.0 - smoothstep(0.35, 1.0, L.y / altura)) * 3.0);
	}
	v_esp.y = exp(-idade / 8.5); v_esp.z = idade;
	// água na areia: daqui para dentro a superfície é a da simulação (varrido.glsl)
	v_zona = 0.0;
	if (mar_aberto < 0.5) {
		if (tipo >= -0.5) P.z = min(P.z, zs - 10.0);
		float s = P.z - zs;
		v_zona = smoothstep(-13.6, -10.3, s);
		if (v_zona > 0.0) {
			float eta = textureLod(varrido_p, uv_varrido(x, s), 0.0).y;
			P.y = mix(P.y, eta + 0.004 + 0.0005 * distance(P.xz, centro.xz) * step(0.0, s), v_zona);
			v_esp.xy *= 1.0 - v_zona; v_rolo.y *= 1.0 - v_zona;
			N = normalize(mix(N, vec3(0.0, 1.0, 0.0), v_zona));
		}
	}
	v_pos = P;
	VERTEX = P;
	NORMAL = N;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - N * N.x);
	BINORMAL = normalize(cross(N, TANGENT));
}

float renda(vec2 uv, float cob) {
	// limiar pelo histograma: cob = fração coberta
	float a = texture(espuma, uv).r;
	return smoothstep(1.0 - cob - 0.16, 1.0 - cob + 0.10, a) * smoothstep(0.0, 0.08, cob);
}

vec3 a3(vec2 p) { return fract(sin(vec3(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)))) * 43758.5453); }
/// Anéis que cada gota abre: inclinação da superfície em (x, z).
vec2 aneis(vec2 p, float t) {
	vec2 r = vec2(0.0);
	for (int k = 0; k < 3; k++) {
		vec2 g = p * (3.1 + float(k) * 0.9) + float(k) * 5.7; vec2 c = floor(g), f = fract(g) - 0.5;
		vec3 h = a3(c + float(k) * 17.0); float tt = t * 1.7 + h.x * 9.0; float a = fract(tt);
		vec3 q = a3(c + floor(tt) * 3.7 + 40.0); if (q.z > chuva) continue;
		vec2 d = f - (q.xy - 0.5) * 0.5; float l = length(d); float raio = a * 0.42;
		r += d / max(l, 1e-3) * sin((l - raio) * 75.0) * smoothstep(0.10, 0.0, abs(l - raio)) * (1.0 - a);
	}
	return r;
}

void fragment() {
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 Ng = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float dist = length(VERTEX);
	vec4 vp = vec4(1.0, 0.0, 0.0, 0.0), vq = vec4(0.0);
	if (v_zona > 0.0) {
		float s = v_pos.z - costa(v_pos.x).x;
		vec2 uvv = uv_varrido(v_pos.x, s);
		vp = texture(varrido_p, uvv); vq = texture(varrido_q, uvv);
		// a língua d'água termina recortada, não em degraus da malha
		float rec = (texture(espuma, v_pos.xz / 1.7).r - 0.5) * 0.006 + (texture(ruido, v_pos.xz / 5.0).b - 0.5) * 0.008;
		vp.x += rec * smoothstep(0.05, 0.0, vp.x) * smoothstep(0.0012, 0.004, vp.x);
		if (s > -2.0 && vp.x < 0.0028) discard;
		vec2 e = 0.25 * varrido_faixa.zw * mix(1.0, 3.0, smoothstep(10.0, 60.0, dist));
		float k = mix(1.0, 3.0, smoothstep(10.0, 60.0, dist)) * 0.5;
		vec2 gr = vec2(texture(varrido_p, uvv + vec2(e.x, 0.0)).y - texture(varrido_p, uvv - vec2(e.x, 0.0)).y, texture(varrido_p, uvv + vec2(0.0, e.y)).y - texture(varrido_p, uvv - vec2(0.0, e.y)).y) / k;
		Ng = normalize(mix(Ng, normalize(vec3(-gr.x, 1.0, -gr.y)), v_zona));
	}
	float p = v_onda.x, col = v_onda.y;
	bool na_onda = v_esp.w > 0.5;
	// o avesso do lábio nunca se vê de fora: onde o relevo da espuma o empurra para cima da crista, some
	if (na_onda && submersa < 0.5 && !FRONT_FACING && p > 0.9 && col > C_A - 6.0) discard;
	float curva = na_onda ? smoothstep(-0.6, 0.1, p) : 0.0;
	// ---- marola em três escalas, na coordenada da água (sobe a parede junto com ela)
	vec2 m = v_mat;
	float t = t_mar;
	vec4 a = marola_em(m / 24.0, t), b = marola_em(m.yx / 7.3 + 0.37, t * 1.31), c = marola_em(m / 2.1 + vec2(0.61, 0.13), t * 1.9);
	float forca = 0.55 + abs(vento) * 0.10;
	float lisa = mix(1.0, vento >= 0.0 ? 0.62 : 0.95, curva);   // terral alisa a parede
	vec2 incl = ((a.rg - 0.5) * 1.6 * 0.9 + (b.gr - 0.5) * 1.6 * 0.55 * smoothstep(260.0, 40.0, dist) + (c.rg - 0.5) * 1.6 * 0.42 * smoothstep(90.0, 10.0, dist)) * forca * lisa;
	vec2 incl_g = incl;      // sem o arrepio miúdo: é o que entorta o que está debaixo d'água
	vec4 c2 = marola_em(m.yx / 0.83 + vec2(0.21, 0.73), t * 2.6);
	incl += (c2.gr - 0.5) * 1.6 * 0.36 * smoothstep(30.0, 3.0, dist) * forca * mix(1.0, lisa, 0.5);
	vec4 c3 = marola_em(m / 0.31 + vec2(0.43, 0.09), t * 3.4);
	incl += (c3.rg - 0.5) * 1.6 * 0.30 * smoothstep(12.0, 1.5, dist) * forca * mix(1.0, lisa, 0.4);
	// estrias da água puxada para cima na parede
	float parede = curva * smoothstep(C_A - 2.0, C_A + 10.0, col) * smoothstep(C_B + 8.0, C_B - 24.0, col);
	vec2 uve = vec2(m.x / 5.0, m.y / 22.0);
	float e0 = texture(espuma, uve).a, e1 = texture(espuma, uve + vec2(0.006, 0.0)).a;
	incl.x += ((e1 - e0) * 0.55 + (texture(espuma, uve * vec2(0.23, 0.5) + vec2(0.004, 0.0)).a - texture(espuma, uve * vec2(0.23, 0.5)).a) * 1.1) * parede * smoothstep(90.0, 10.0, dist);
	incl *= mix(1.0, clamp(vp.x * 5.0, 0.10, 0.8), v_zona);     // lâmina fina não faz marola
	if (chuva > 0.01) incl += aneis(v_pos.xz, t) * 0.55 * smoothstep(26.0, 6.0, dist);
	// rente à água as ondinhas se escondem umas atrás das outras: a inclinação que se vê encolhe
	// e o que some vira aspereza (senão o reflexo vira mancha recortada)
	float raso = clamp(abs(dot(Ng, V)), 0.0, 1.0);
	float encolhe = mix(mix(0.62, 0.30, smoothstep(15.0, 160.0, dist)), 1.0, smoothstep(0.03, 0.42, raso));
	float ruga = length(incl);
	float perdido = ruga * (1.0 - encolhe);
	incl *= encolhe; incl_g *= encolhe;
	vec3 T = normalize((INV_VIEW_MATRIX * vec4(TANGENT, 0.0)).xyz), B = normalize((INV_VIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	vec3 n = normalize(Ng - T * incl.x * (FRONT_FACING ? 1.0 : -1.0) - B * incl.y);
	{ float nv = dot(n, V); n = normalize(n + V * (0.5 * (sqrt(nv * nv + 0.012) - nv))); }
	// ---- espuma
	vec2 uvf = m / 4.6;
	vec2 torce = (texture(ruido, m / 38.0 + t * 0.006).rg - 0.5) * 0.35;
	uvf += torce;
	float velha = v_esp.y * smoothstep(-2.0, 2.0, v_esp.z + 2.0);
	float man = texture(ruido, m / 55.0).b;
	float man2 = texture(ruido, m / 17.0 + 0.37).b;
	velha *= 1.0 - 0.45 * smoothstep(40.0, 220.0, dist);
	float cob = clamp(velha * (0.86 + (man - 0.5) * 2.1 + (man2 - 0.5) * 1.3), 0.0, 0.94);
	cob = mix(cob, cob * cob, 0.6);
	cob = max(cob, clamp(v_rolo.y * (0.62 + (man2 - 0.5) * 1.2), 0.0, 0.92));
	// a parede estica a espuma velha em fios
	vec2 uvp = mix(uvf, vec2(m.x / 3.4, m.y / 9.0) + torce * 0.4, parede);
	float perto1 = smoothstep(70.0, 12.0, dist), perto2 = smoothstep(22.0, 4.0, dist);
	float g1 = texture(espuma, uvp * 2.9 + 0.13).r, g2 = texture(espuma, uvp * 8.3 + 0.57).r, g3 = texture(espuma, uvp * 23.0).g;
	float fv = renda(uvp, cob);
	// dentro da mancha há furos cada vez menores: é o que dá o tamanho de verdade à espuma
	float furos = smoothstep(0.30 - cob * 0.28, 0.62 - cob * 0.30, g1);
	float furos2 = smoothstep(0.26 - cob * 0.22, 0.60 - cob * 0.24, g2);
	fv *= mix(0.72, furos, 0.85 * (0.35 + 0.65 * perto1)) * mix(0.80, furos2, 0.75 * perto1) * mix(0.90, 0.55 + 0.6 * g3, perto2);
	// véu fino que sobra em volta
	fv = max(fv, renda(uvp * 3.3 + 0.2, cob * 0.66) * mix(0.42, furos2 * 0.55, perto1) * smoothstep(0.02, 0.3, cob) * (1.0 - 0.8 * smoothstep(25.0, 110.0, dist)));
	fv *= 0.5 + 0.5 * smoothstep(0.1, 0.6, cob);
	// sopro de cristas ao vento
	float crista = smoothstep(0.55, 0.95, a.a * b.a * 2.4) * smoothstep(5.0, 10.0, abs(vento)) * 0.8;
	// rolo
	vec2 uvr = vec2(m.x, m.y) / 5.5 + vec2(t * 0.05, -t * 0.34);
	vec2 uvr2 = uvr * 2.7 + vec2(0.0, -t * 0.28);
	vec4 t1 = vec4(0.5), t2 = vec4(0.5), t3 = vec4(0.5); float t2s = 0.5;
	bool tem_rolo = v_esp.x > 0.01 || (na_onda && p > 0.06 && p < 1.9 && abs(col - C_A) < 28.0);
	vec3 Lq = normalize(sol_dir);
	if (tem_rolo) {
		vec2 qr = vec2(m.x, v_rolo.x);
		t1 = tufos(qr, 9.0, cb * 0.5, 0.45, -1.0); t2 = tufos(qr + vec2(3.0, 0.0), 3.4, cb * 0.65, 0.8, -1.0);
		vec2 ls = vec2(dot(Lq, normalize((INV_VIEW_MATRIX * vec4(TANGENT, 0.0)).xyz)), dot(Lq, normalize((INV_VIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz)));
		t2s = tufos(qr + vec2(3.0, 0.0) + ls * 0.16, 3.4, cb * 0.65, 0.8, -1.0).r;
		if (dist < 40.0) t3 = mix(tufos(qr, 0.95, cb * 0.7, 1.3, -1.0), vec4(0.5), smoothstep(14.0, 40.0, dist));
	}
	float tur = tem_rolo ? t1.r * 0.45 + t2.r * 0.35 + t3.r * 0.20 : texture(espuma, uvr).b * 0.6 + texture(espuma, uvr2).b * 0.4;
	float costas = na_onda ? smoothstep(C_A - 12.0, C_A - 30.0, col) * (1.0 - smoothstep(1.3, 1.9, p) * 0.6) : 0.0;
	float rolo = smoothstep(0.02, 0.34, v_esp.x * (0.62 + tur * 0.9) - 0.12);
	rolo *= mix(1.0, renda(vec2(m.x / 2.6, m.y / 4.2), clamp(v_esp.x * 1.10, 0.0, 0.92)), costas);
	rolo = max(rolo, smoothstep(0.30, 0.62, v_esp.x + (t2.r - 0.5) * 0.5) * (1.0 - costas) * 0.97);   // miolo do espumeiro é todo branco
	// lábio: a borda se desfia em branco
	float ponta = 0.0;
	if (na_onda && p > 0.06) {
		float dcol = abs(col - (C_A + 1.0));
		float larg = mix(3.0, 13.0, smoothstep(0.1, 0.9, p)) * (0.5 + 1.1 * texture(ruido, vec2(m.x / 3.1 + v_extra * 5.0, t * 0.35)).g);
		ponta = smoothstep(larg, larg * 0.25, dcol) * smoothstep(0.06, 0.4, p) * smoothstep(0.25, 0.7, texture(espuma, vec2(m.x / 2.2, m.y / 3.5)).g * 0.8 + 0.32 * smoothstep(0.1, 0.7, p));
		// fios brancos caindo pela cortina
		float cort = smoothstep(C_A - 24.0, C_A, col) * smoothstep(C_A + 26.0, C_A + 2.0, col) * smoothstep(0.3, 1.0, p);
		ponta = max(ponta, cort * smoothstep(0.62, 0.95, texture(espuma, vec2(m.x / 2.7, m.y / 11.0)).a) * 0.75);
		// a ponta se rasga em tufos e gotas, não é um cano liso
		float ras = t2.r * 0.55 + t3.r * 0.45;
		ponta *= mix(1.0, smoothstep(0.26, 0.58, ras + 0.10 * smoothstep(0.4, 1.0, p)), smoothstep(60.0, 20.0, dist) * 0.9);
	}
	// espuma que a água carrega pela areia: o desenho anda com a corrente e se refaz em duas fases
	float na_areia = 0.0;
	if (v_zona > 0.0) {
		const float RT_ = 0.55;
		float f0 = fract(t * RT_), f1 = fract(t * RT_ + 0.5), w = abs(f0 * 2.0 - 1.0);
		vec2 base = v_pos.xz + (texture(ruido, v_pos.xz / 9.0).rg - 0.5) * 1.2;
		vec2 u0 = (base - vp.zw * (f0 - 0.5) / RT_) / 2.7, u1 = (base - vp.zw * (f1 - 0.5) / RT_) / 2.7 + 0.37;
		float cz = clamp(pow(vq.r, 1.25) * (0.80 + (man2 - 0.5) * 1.1), 0.0, 0.96);
		na_areia = mix(renda(u0, cz), renda(u1, cz), w);
		float bolh = mix(texture(espuma, u0 * 4.3).r, texture(espuma, u1 * 4.3).r, w);
		na_areia *= mix(1.0, smoothstep(0.34 - cz * 0.34, 0.66 - cz * 0.36, bolh), 0.85 * perto1);
		na_areia = max(na_areia, renda(mix(u0, u1, step(0.5, w)) * 2.6, cz * 0.7) * 0.4 * perto1);
		// colarinho branco na ponta da língua que ainda sobe
		na_areia = max(na_areia, smoothstep(0.022, 0.004, vp.x) * smoothstep(0.10, 0.45, vq.r) * (0.55 + 0.45 * bolh));
		na_areia *= v_zona;
	}
	// esteira da prancha
	vec2 uvw = (v_pos.xz - rastro_area.xy) * rastro_area.w + 0.5;
	float est = 0.0;
	if (rastro_area.w < 0.9 && uvw.x > 0.0 && uvw.x < 1.0 && uvw.y > 0.0 && uvw.y < 1.0) est = texture(rastro, uvw).r;
	est = renda(m / 1.9, clamp(est, 0.0, 0.95)) * step(0.02, est);
	float F = max(max(max(fv, crista), rolo), max(ponta, max(na_areia, est)));
	F = clamp(F, 0.0, 1.0);
	// ---- refração e absorção
	vec3 Rf = refract(-V, n, 1.0 / 1.333);
	float zlin; vec2 suv = SCREEN_UV;
	{
		float d0 = textureLod(prof, suv, 0.0).r;
		vec4 w = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, d0, 1.0); zlin = -w.z / w.w;
	}
	float atras = max(zlin + VERTEX.z, 0.0);
	vec3 nv = normalize((VIEW_MATRIX * vec4(normalize(Ng - T * incl_g.x * (FRONT_FACING ? 1.0 : -1.0) - B * incl_g.y), 0.0)).xyz);
	// o raio entorta um quarto da inclinação da água; o desvio na tela cresce com a água que há até a coisa vista.
	// Três voltas: a cada uma, a espessura é a de onde o raio caiu. Coisa rente à superfície quase não sai do lugar.
	vec2 bq = smoothstep(vec2(0.0), vec2(0.10), suv) * smoothstep(vec2(1.0), vec2(0.90), suv);
	vec2 tilt = (nv.xy - normalize((VIEW_MATRIX * vec4(Ng, 0.0)).xyz).xy) * 0.36 * bq.x * bq.y;
	vec2 foco = 0.5 * vec2(PROJECTION_MATRIX[0][0], -PROJECTION_MATRIX[1][1]);
	float esp_r = min(atras, 6.0), zl1 = zlin; vec2 suv2 = suv;
	for (int k = 0; k < 3; k++) {
		vec2 dv = tilt * foco * esp_r / max(-VERTEX.z + esp_r, 0.2);
		dv *= min(1.0, 0.07 / max(length(dv), 1e-5));
		vec2 q2 = clamp(suv + dv, 0.001, 0.999);
		vec4 w1 = INV_PROJECTION_MATRIX * vec4(q2 * 2.0 - 1.0, textureLod(prof, q2, 0.0).r, 1.0); float zq = -w1.z / w1.w;
		// não pode buscar coisa que está na frente ou acima da água (a prancha escorria na parede)
		vec3 am = (INV_VIEW_MATRIX * vec4(w1.xyz / w1.w - VERTEX, 0.0)).xyz;
		if (zq < -VERTEX.z || (dot(am, Ng) > -0.01 && dot(am, am) < 16.0)) { esp_r *= 0.35; continue; }
		suv2 = q2; zl1 = zq;
		esp_r = min(esp_r, zq + VERTEX.z);
	}
	float cam_k = dist / max(-VERTEX.z, 0.01);
	float caminho = max(zl1 + VERTEX.z, 0.0) * cam_k;
	// espessura do lábio: fino na ponta, cresce para a crista e para a parede
	float fina = 1e3;
	if (na_onda && p > -0.5) {
		float dc = col - C_A;
		float e = dc < 0.0 ? mix(0.05, 0.55, smoothstep(0.0, 40.0, -dc)) : mix(0.05, 0.9, smoothstep(0.0, 42.0, dc));
		fina = (0.06 + e * v_onda.z * 0.8) + (1.0 - smoothstep(-0.5, 0.25, p)) * 6.0;
		if (p > 1.0) fina += (p - 1.0) * 3.0;
	}
	float atrav = min(caminho, fina * 1.6);
	vec3 sig = absorve + espalha * 5.0;
	vec3 trans = exp(-sig * caminho);
	vec3 L = normalize(sol_dir);
	// luz dentro da água: céu por cima + sol refratado; no lábio e no alto da parede a luz atravessa por trás
	float solh = clamp(L.y * 1.4 + 0.08, 0.0, 1.0);
	vec3 luz = sol_cor * solh * 0.62 + ceu_cor * 0.42;
	vec3 inf = espalha / (absorve + espalha * 1.4) * luz;
	vec3 vol = inf * (1.0 - trans) * (1.0 + (a.b - 0.5) * 0.5 + (texture(ruido, m / vec2(9.0, 21.0)).b - 0.5) * 0.7 * curva);
	float contra = pow(clamp(dot(-V, L) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	float alto = na_onda ? smoothstep(-0.25, 0.55, v_pos.y / max(v_onda.z, 0.4)) * smoothstep(-2.0, -0.1, p) : 0.0;
	vec3 tl = exp(-sig * min(fina, 5.0) * 0.8);
	vec3 brilho = tl * vec3(0.55, 0.95, 0.88) * (sol_cor * (0.16 + 0.9 * contra) * smoothstep(-0.05, 0.25, L.y) + ceu_cor * 0.25) * alto * 0.50;
	vol += brilho * (1.0 - exp(-caminho * 0.5)) * vec3(0.55, 1.0, 0.95);
	vec3 fundo_c = textureLod(tela, suv2, clamp(caminho * 0.25, 0.0, 3.0)).rgb;
	vec3 agua = fundo_c * trans + vol;
	// ar batido na água logo depois que a onda passa: turquesa leitoso
	float leite = clamp(v_esp.y * 0.55 * smoothstep(0.0, 0.5, cob) + v_esp.x * 0.6, 0.0, 0.8);
	agua = mix(agua, luz * vec3(0.16, 0.36, 0.38), leite * 0.55 * (1.0 - exp(-caminho * 1.2)));
	// ---- oclusão dentro do tubo
	float tubo = 0.0;
	if (na_onda) tubo = smoothstep(0.15, 0.95, p) * smoothstep(C_A + 1.0, C_A + 16.0, col) * smoothstep(C_B + 14.0, C_B - 30.0, col) * smoothstep(0.8, 1.6, v_onda.w) * (1.0 - smoothstep(1.7, 2.0, p));
	tubo *= 1.0 - smoothstep(0.15, 0.55, max(rolo, v_esp.x));   // tubo que desabou virou espumeiro: não há mais sombra lá dentro
	float ao = 1.0 - tubo * 0.72;
	// ---- saída
	float bol = texture(espuma, m / 0.9).g * 0.5 + texture(espuma, m / 0.31).g * 0.5;
	vec2 ir = (t1.ba - 0.5) * 1.5 + (t2.ba - 0.5) * 1.7 + (t3.ba - 0.5) * 1.5;
	vec3 nf = normalize(Ng - T * ir.x - B * ir.y);
	vec3 nfl = normalize(Ng + (T * (texture(espuma_n, uvp).b - 0.5) + B * (texture(espuma_n, uvp).a - 0.5)) * 0.9);
	vec3 nesp = normalize(mix(nfl, nf, rolo));
	float fundo_t = smoothstep(0.28, 0.80, tur) * (0.75 + 0.25 * bol);
	float cav = mix(0.72 + 0.28 * bol, 0.16 + 0.84 * fundo_t, rolo);
	ALBEDO = mix(vec3(0.66, 0.70, 0.72), vec3(0.80, 0.83, 0.845), rolo) * F * cav;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(n, nesp, F)), 0.0)).xyz);
	float micro = clamp(ruga * 0.14 + perdido * 0.34 + 0.10 + 0.13 * curva + smoothstep(2.0, 24.0, dist) * 0.15 + smoothstep(20.0, 500.0, dist) * 0.12
		+ parede * 0.11, 0.03, 0.46);   // na parede as estrias finas espalham o sol: sem fileira de risquinhos brancos
	ROUGHNESS = mix(micro, 0.92, F);
	ROUGHNESS = min(ROUGHNESS + chuva * 0.16 * smoothstep(6.0, 40.0, dist), 0.95);
	SPECULAR = mix(0.255, 0.15, F);
	METALLIC = 0.0;
	AO = ao; AO_LIGHT_AFFECT = 0.55;
	EMISSION = agua * (1.0 - F) * (1.0 - 0.02) * mix(1.0, 0.72, tubo);
	EMISSION += F * brilho * 0.35 * (1.0 - rolo);
	// espuma fina do lábio vista por baixo: a luz atravessa e ela continua branca
	EMISSION += ponta * (1.0 - rolo) * (sol_cor * 0.30 + ceu_cor * 0.34) * vec3(0.86, 1.0, 1.0) * (FRONT_FACING ? 0.35 : 1.0) * (1.0 - tubo * 0.5);
	ALBEDO *= mix(vec3(1.0), vec3(0.45, 0.72, 0.80), tubo);
	EMISSION += F * tubo * (sol_cor * 0.07 + ceu_cor * 0.05) * vec3(0.35, 0.95, 1.0) * tur;
	BACKLIGHT = vec3(0.25) * F;
	// lençol do lábio: fino, com a luz passando por dentro
	float labio = na_onda && p < 1.95 ? smoothstep(30.0, 9.0, abs(col - C_A)) * smoothstep(0.05, 0.35, p) : 0.0;
	float branco = max(rolo, labio);
	if (branco > 0.001) {
		// espuma espessa: a luz entra, espalha e sai em volta. Sombra macia e azulada nos vãos, nunca preta
		float hr = clamp(tur, 0.0, 1.0);
		float dl = max(dot(nf, L) * 0.70 + 0.30, 0.40);
		float som = clamp(1.0 - (t2s - t2.r) * 1.5, 0.45, 1.0);
		float vao = smoothstep(0.24, 0.70, hr);
		float baixo = mix(0.70, 1.0, smoothstep(-0.05, 0.75, v_rolo.z));
		float so_labio = labio * (1.0 - rolo);
		baixo = mix(baixo, 1.0, so_labio); vao = mix(vao, 1.0, so_labio * 0.5); som = mix(som, 1.0, so_labio * 0.6); dl = mix(dl, max(dl, 0.50), so_labio);
		vec3 le = sol_cor * 2.3 * dl * max(mix(0.42, 1.0, vao) * som * baixo, 0.50) + ceu_cor * (0.62 + 0.38 * nf.y) * mix(0.50, 1.0, vao) * baixo;
		le += (sol_cor * 0.40 * solh + ceu_cor * 0.20) * vec3(0.55, 0.90, 1.0) * (1.0 - vao);
		// salpico miúdo: grão de gota branca
		float gr = smoothstep(0.62, 0.86, t3.g) * smoothstep(40.0, 8.0, dist);
		le *= mix(vec3(0.80, 0.925, 0.97), vec3(1.0), vao) * (0.74 + 0.20 * gr);
		float qr = branco * F;
		ALBEDO *= 1.0 - qr; SPECULAR *= 1.0 - qr; BACKLIGHT *= 1.0 - qr;
		EMISSION = mix(EMISSION, le * mix(ao, 1.0, labio), qr);
	}
	if (submersa > 0.5) {
		// olhando de baixo: dentro do cone de 48,6 graus aparece o céu; fora, a superfície vira espelho do fundo
		vec3 nb = dot(n, V) < 0.0 ? -n : n; float ci = clamp(dot(nb, V), 0.0, 1.0);
		float sen2 = 1.777 * (1.0 - ci * ci);
		float ct = sqrt(max(1.0 - sen2, 0.0));
		float ra = (1.333 * ci - ct) / (1.333 * ci + ct), rb = (1.333 * ct - ci) / (1.333 * ct + ci);
		float fr = sen2 >= 1.0 ? 1.0 : clamp(0.5 * (ra * ra + rb * rb), 0.0, 1.0);
		vec2 su = clamp(SCREEN_UV + nv.xy * 0.10, 0.002, 0.998);
		vec3 ceuv = textureLod(tela, su, 1.5).rgb;
		vec3 esp = inf * (0.75 + 0.5 * (a.b - 0.5)) + luz * 0.015;
		vec3 c0 = mix(ceuv * vec3(0.86, 0.98, 1.0), esp, fr);
		c0 = mix(c0, (sol_cor * 0.34 * solh + ceu_cor * 0.30) * vec3(0.62, 0.95, 1.0) * (0.45 + 0.8 * tur), clamp(F, 0.0, 1.0) * 0.88);
		ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = c0; BACKLIGHT = vec3(0.0); AO = 1.0;
	}
	if (dbg > 1.5) { if (dbg < 2.5) { ALBEDO *= 0.0; EMISSION = agua; ROUGHNESS = micro; SPECULAR = 0.255; } else if (dbg < 3.5) { SPECULAR = 0.0; ROUGHNESS = 1.0; } else if (dbg < 4.5) { EMISSION = vec3(F); ALBEDO = vec3(0.0); SPECULAR = 0.0; } else { EMISSION = vec3(0.0); ALBEDO = vec3(0.0); } }
	else if (dbg > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; BACKLIGHT = vec3(0.0); EMISSION = vec3(col / 224.0, p / 3.0, tubo) * 1.5; }
	if (v_zona > 0.0) {
		float fim = mix(1.0, smoothstep(0.0028, 0.010, vp.x), step(-2.0, v_pos.z - costa(v_pos.x).x));
		ALPHA = 1.0;
		EMISSION = mix(textureLod(tela, SCREEN_UV, 0.0).rgb * 0.92, EMISSION, fim);
		ALBEDO *= fim;
	}
}
