shader_type particles;
render_mode disable_velocity;
// Respingos presos à onda de verdade: nascem onde o perfil diz que há lábio, impacto ou rolo.
#include "res://assets/shaders/mar.gdshaderinc"
uniform int modo = 0;              // 0 lábio ao vento, 1 impacto do lábio, 2 rolo, 3 baforada do tubo, 4 crista, 5 gotas do impacto, 6 gotas do lábio, 7 gotas do rolo, 8 crista do espumeiro, 9 gotas da crista do espumeiro
uniform vec3 centro;
uniform float alcance = 70.0;
uniform float vento = 3.0;
uniform float lado = 1.0;
uniform float escala = 1.0;
uniform float baforada = 0.0;
uniform vec2 quebras[4];           // onde o lábio toca em cada onda (x menor, x maior); 9999 = não quebrou
uniform float corrida = 8.0;       // velocidade com que a quebra anda ao longo da onda
float r1(inout uint s) { s ^= s << 13u; s ^= s >> 17u; s ^= s << 5u; return float(s & 0xffffffu) / 16777215.0; }
void start() {
	uint s = NUMBER * 747796405u + RANDOM_SEED * 2891336453u + 77u; r1(s); r1(s);
	ACTIVE = true; CUSTOM = vec4(0.0); COLOR = vec4(1.0);
	bool ok = false; vec3 P = vec3(0.0, -50.0, 0.0), V = vec3(0.0); float tam = 0.0; float alto = 1.0;
	for (int i = 0; i < 7; i++) {
		int k = int(r1(s) * 3.999); if (k >= n_ondas) continue;
		float x = centro.x + (r1(s) * 2.0 - 1.0) * alcance;
		if (modo < 8 && r1(s) < 0.85 && quebras[k].x < 9000.0) {
			// perto do ponto de quebra: para fora o lábio ainda cai, para dentro já é impacto e rolo
			bool dir = abs(quebras[k].y - centro.x) < abs(quebras[k].x - centro.x) ? r1(s) < 0.8 : r1(s) < 0.2;
			float fora = r1(s);
			float d = (modo == 0 || modo == 6) ? fora * corrida * 0.8 : modo == 4 ? fora * corrida * 1.4 - 1.0
				: (modo == 1 || modo == 5) ? 0.8 - fora * corrida * 0.45 : modo == 3 ? -fora * 2.0 : -fora * fora * corrida * 3.0 - corrida * 0.2;
			x = dir ? quebras[k].y + d : quebras[k].x - d;
			if (abs(x - centro.x) > alcance) continue;
		}
		if (abs(ondas[k].x - centro.z) > alcance * 1.3) continue;
		Fase f = fase(k, x); float u = sqrt(G * f.H);
		if (f.A < 0.25 || f.H < 0.5) continue;
		float col = 0.0; bool quer = false;
		if (modo == 0 || modo == 6) { quer = f.p > 0.12 && f.p < 1.05 && f.cam > 0.6; col = C_A + r1(s) * 5.0 - 3.0; }
		else if (modo == 1 || modo == 5) { quer = f.p > 0.93 && f.p < 1.42 && f.cam > 0.7; col = C_A + r1(s) * 3.0; }
		else if (modo == 2 || modo == 7) { quer = f.p > 1.25 && f.p < 2.55; col = C_A - 8.0 + r1(s) * 80.0; }
		else if (modo == 3) { quer = f.p > 0.75 && f.p < 1.15 && f.cam > 1.7 && baforada > 0.0; col = C_A + 58.0; }
		else if (modo >= 8) { quer = f.p > 1.45 && f.p < 2.75; float z = r1(s); col = C_A - 10.0 + (r1(s) < 0.72 ? z * 26.0 : z * 108.0); }
		else { quer = f.p > -0.5 && f.p < 0.5 && vento > 2.0; col = C_A - 6.0 + r1(s) * 5.0; }
		if (!quer) continue;
		vec4 q = perfil(f.cam, f.p, col);
		P = vec3(x, q.y * f.H * f.A + mare, ondas[k].x + q.x * f.H * f.st);
		float a = r1(s), b = r1(s), c = r1(s);
		float resta = 1.0 - 0.6 * smoothstep(2.0, 2.75, f.p);
		if (modo == 8) { V = vec3((a - 0.5) * 1.6, u * (0.16 + 0.62 * b * b) * resta, cb * (0.92 + 0.35 * c)); tam = 0.30 + 0.85 * a * a; P.y += 0.07 * f.H; }
		else if (modo == 9) { V = vec3((a - 0.5) * 3.0, u * (0.22 + 0.95 * b * b) * resta, cb * (0.9 + 0.5 * c)); tam = 0.006 + 0.020 * a * a * a; }
		else if (modo == 0) { V = vec3((a - 0.5) * 1.6 + lado * 0.8, 0.4 + b * 1.6 * sqrt(f.H), cb * (0.75 + 0.35 * c)); V.z -= max(vento, 0.0) * 0.45; tam = 0.25 + 0.55 * c * c; }
		else if (modo == 1) { V = vec3((a - 0.5) * 3.6 + lado * u * 0.25 * b, u * (0.40 + 1.05 * b * b), cb * 1.02 + (c - 0.3) * u * 0.6); tam = 0.35 + 0.8 * a * a; P.y = max(P.y, -0.35 * f.H); }
		else if (modo == 2) { V = vec3((a - 0.5) * 2.0, u * (0.14 + 0.62 * b * b * b), cb * (0.85 + 0.3 * c)); tam = 0.35 + 0.9 * a * a; }
		else if (modo == 3) { V = vec3(lado * u * (1.3 + a), 0.3 + b, cb + (c - 0.3) * 2.0); tam = 1.0 + a; }
		else if (modo == 5) { float g = a * 6.283; float r = u * (0.15 + 0.55 * c); V = vec3(cos(g) * r * 0.8 + lado * u * 0.2, u * (0.35 + 1.45 * b * b), cb + sin(g) * r * 0.6 + u * 0.25); tam = 0.008 + 0.028 * c * c * c; P.y = max(P.y, -0.35 * f.H); }
		else if (modo == 6) { V = vec3((a - 0.5) * 2.0 + lado * 0.6, 0.6 + b * 2.4 * sqrt(f.H), cb * (0.70 + 0.5 * c) - max(vento, 0.0) * 0.3); tam = 0.006 + 0.018 * a * a; }
		else if (modo == 7) { V = vec3((a - 0.5) * 3.4, u * (0.15 + 0.65 * b * b), cb * (0.8 + 0.45 * c)); tam = 0.007 + 0.024 * a * a * a; }
		else { V = vec3((a - 0.5) * 0.8, 0.5 + 1.2 * b, cb * 0.55 - max(vento, 0.0) * (0.5 + 0.4 * c)); tam = 0.3 + 0.7 * c; }
		if (modo < 5 || modo == 8) tam *= mix(0.55, 1.25, clamp(f.H / 3.5, 0.0, 1.2));
		alto = f.H;
		ok = true; break;
	}
	TRANSFORM = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(P, 1.0));
	VELOCITY = V;
	CUSTOM = vec4(floor(r1(s) * 15.99) + clamp(alto / 20.0, 0.02, 0.95), 0.0,   // inteiro: quadro do atlas; fração: altura da onda
		 ok ? tam * escala : 0.0, r1(s) * 6.283);
	if (!ok) ACTIVE = false;
}
void process() {
	CUSTOM.y += DELTA / LIFETIME;
	float h_onda = max(fract(CUSTOM.x) * 20.0, 0.3);
	float leve = modo == 4 || modo == 3 ? 1.0 : (modo >= 5 && modo != 8 ? 0.0 : 0.35);
	VELOCITY.y -= 9.81 * mix(1.0, 0.22, leve) * DELTA;
	vec3 ar = vec3(0.0, 0.0, -vento * 0.8);
	VELOCITY += (ar - VELOCITY) * DELTA * mix(0.7, 2.4, leve);
	TRANSFORM[3].xyz += VELOCITY * DELTA;
	COLOR = vec4(clamp(VELOCITY / 60.0 + 0.5, 0.0, 1.0), clamp((TRANSFORM[3].y - mare + 0.25 * h_onda) / (1.15 * h_onda), 0.0, 1.0));
	if (CUSTOM.y >= 1.0) ACTIVE = false;
}
