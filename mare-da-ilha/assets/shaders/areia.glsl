#[compute]
#version 450
// Areia que cede. modo 0: relevo que se repete a cada 25,6 m (pegada velha, monte e marola de vento);
// 1: rola o mapa; 2: carimba pegadas; 3: escorrega até o repouso e a água apaga.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0, rgba16f) uniform restrict writeonly image2D relevo;
layout(set = 0, binding = 1, r32f) uniform restrict readonly image2D m0;
layout(set = 0, binding = 2, r32f) uniform restrict writeonly image2D m1;
layout(set = 0, binding = 3, std430) restrict readonly buffer Costa { vec4 costa[512]; };
layout(set = 0, binding = 4, std430) restrict readonly buffer Pisadas { vec4 pis[64]; };   // x,z,ang,lado | meia larg, meio comp, fundura, tipo
layout(set = 0, binding = 5) uniform sampler2D agua_p;
layout(set = 0, binding = 6) uniform sampler2D agua_q;
layout(push_constant, std430) uniform Empurra {
	int modo; int n; ivec2 desloca;
	vec2 centro; float cel; float dt;
	float x0; float dx; float x_esq; float s0;
	vec4 tam;          // 1/largura e 1/altura da faixa de água (m), ligada, 0
} pc;

float qd(float a) { return a * a; }
vec3 h3(vec2 p) { return fract(sin(vec3(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)))) * 43758.5453); }
float vn(vec2 p, float per) {
	vec2 i = floor(p), f = p - i; f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	#define Q(a) h3(mod(i + a, per)).x
	return mix(mix(Q(vec2(0, 0)), Q(vec2(1, 0)), f.x), mix(Q(vec2(0, 1)), Q(vec2(1, 1)), f.x), f.y) - 0.5;
}
/// Perfil de uma pegada em (u, v) do pé: -1 no fundo, positivo na borda que subiu.
float pe(vec2 q, float a, float b, float lado, bool dedos) {
	// calcanhar redondo, arco para dentro, bola larga
	float v = q.y / b, u = q.x * lado / a;                       // u > 0 = lado de fora
	float larg = mix(0.62, 1.0, smoothstep(-0.7, 0.45, v)) * (1.0 - 0.10 * smoothstep(0.5, 1.0, v));
	float meio = 0.10 * v;
	float arco = 0.42 * exp(-qd((v + 0.10) / 0.30));
	float uu = (u - meio); uu = uu < 0.0 ? uu / (larg - arco) : uu / larg;
	float ponta = dedos ? 0.80 : 1.0;
	float vv = v > 0.0 ? v / ponta : v;
	float r = sqrt(uu * uu + vv * vv * vv * vv * 0.55 + vv * vv * 0.45);
	float f = -smoothstep(1.06, 0.72, r) * (0.72 + 0.28 * smoothstep(0.15, 0.6, abs(v + 0.05)));
	float borda = 0.42 * exp(-qd((r - 1.22) / 0.17)) * (1.0 + 0.8 * smoothstep(-0.3, -1.0, v));
	if (dedos) {
		for (int k = 0; k < 5; k++) {
			float fk = float(k);
			vec2 d = vec2(u - mix(-0.68, 0.80, fk / 4.0), v - (0.98 - 0.045 * fk * fk * 0.55 - 0.02 * fk));
			float rd = length(d * vec2(1.0, b / a)) / (k == 0 ? 0.30 : 0.19 - 0.01 * fk);
			f = min(f, -smoothstep(1.1, 0.5, rd) * (k == 0 ? 0.95 : 0.75));
		}
	}
	return f + borda * (1.0 + f);
}
vec4 da_costa(float x) {
	float f = clamp((x - pc.x0) / pc.dx - 0.5, 0.0, 510.99); int i = int(f);
	return mix(costa[i], costa[i + 1], f - float(i));
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (pc.modo == 0) {
		ivec2 T = imageSize(relevo); if (p.x >= T.x || p.y >= T.y) return;
		vec2 w = (vec2(p) + 0.5) / vec2(T) * 25.6;
		float per = 25.6;
		// montes largos e areia revirada
		float gr = vn(w / 1.6, 16.0) * 0.075 + vn(w / 0.8 + 31.0, 32.0) * 0.040 + vn(w / 0.4 + 7.0, 64.0) * 0.020 + vn(w / 0.2 + 3.0, 128.0) * 0.008;
		// pegadas velhas, meio desmanchadas, uma por célula de 0,43 m
		float v = 0.0; float nc = 60.0, tc = per / nc; vec2 g = floor(w / tc);
		for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
			vec2 c = mod(g + vec2(i, j), nc); vec3 r = h3(c + 5.0), r2 = h3(c + 91.0);
			if (r.z > 0.86) continue;
			vec2 d = w - (g + vec2(i, j) + 0.5 + (r.xy - 0.5) * 0.7) * tc;
			float an = r2.x * 6.2832; d = mat2(cos(an), -sin(an), sin(an), cos(an)) * d;
			float idade = r2.y;
			v += pe(d, 0.052 + 0.03 * idade, 0.14 + 0.03 * idade, r2.z > 0.5 ? 1.0 : -1.0, false) * mix(0.034, 0.012, idade);
		}
		// marolinha de vento, com falhas
		float fas = w.y * (6.2831853 / per) * 240.0 + vn(w / 0.8, 32.0) * 7.0 + vn(w / 3.2, 8.0) * 16.0;
		float mv = (sin(fas) + 0.28 * sin(2.0 * fas + 0.7)) * 0.0032 * smoothstep(-0.12, 0.2, vn(w / 6.4 + 9.0, 4.0));
		imageStore(relevo, p, vec4(gr + v + mv, vn(w / 1.6 + 51.0, 16.0) * 0.03, mv, 0.0));
		return;
	}
	ivec2 T = imageSize(m0); if (p.x >= T.x || p.y >= T.y) return;
	if (pc.modo == 1) {
		ivec2 o = p + pc.desloca;
		float h = all(greaterThanEqual(o, ivec2(0))) && all(lessThan(o, T)) ? imageLoad(m0, o).r : 0.0;
		imageStore(m1, p, vec4(h)); return;
	}
	float h = imageLoad(m0, p).r;
	vec2 w = pc.centro + (vec2(p) + 0.5 - vec2(T) * 0.5) * pc.cel;
	if (pc.modo == 2) {
		for (int k = 0; k < pc.n; k++) {
			vec4 a = pis[k * 2], b = pis[k * 2 + 1];
			vec2 d = w - a.xy; if (dot(d, d) > 0.25) continue;
			vec2 fr = vec2(sin(a.z), cos(a.z)), la = vec2(fr.y, -fr.x);
			vec2 q = vec2(dot(d, la), dot(d, fr));
			if (b.w > 1.5) {                                            // pneu: fundo com cravos e areia empurrada para os lados
				float ax = abs(q.x) / b.x, ay = abs(q.y) / b.y;
				float cr = smoothstep(-0.3, 0.5, sin((q.y + a.w) * 62.83 + ax * 2.2 * sign(q.x)));
				float dentro = smoothstep(1.10, 0.86, ax) * smoothstep(1.02, 0.90, ay);
				h = mix(h, min(h, -b.z * (0.62 + 0.38 * cr)), dentro);
				h = max(h, b.z * 0.55 * exp(-qd((ax - 1.34) / 0.20)) * smoothstep(1.0, 0.7, ay));
				continue;
			}
			if (b.w > 0.5) {                                            // marca comprida (rabeta arrastada, joelho)
				float r = length(q / b.xy);
				h = min(h, -b.z * smoothstep(1.0, 0.5, r)) + b.z * 0.4 * exp(-qd((r - 1.15) / 0.15));
				continue;
			}
			float f = pe(q, b.x, b.y, a.w, true) * b.z;
			h = f < 0.0 ? min(h, h * 0.25 + f) : (h < 0.0 ? h * (1.0 - min(f * 14.0, 0.6)) : h + f);   // a borda soterra o que havia ao lado
		}
		imageStore(m1, p, vec4(h)); return;
	}
	// 3: repouso e água
	float zs = da_costa(w.x).x;
	vec2 uv = vec2((w.x - pc.x_esq) * pc.tam.x, (w.y - zs - pc.s0) * pc.tam.y);
	vec4 ag = vec4(0.0), aq = vec4(0.0);
	if (pc.tam.z > 0.5 && all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)))) { ag = textureLod(agua_p, uv, 0.0); aq = textureLod(agua_q, uv, 0.0); }
	float lim = mix(0.62, 1.7, smoothstep(0.2, 0.7, aq.g)) * pc.cel;
	float nov = h;
	const ivec2 V[4] = { ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1) };
	float media = 0.0;
	for (int k = 0; k < 4; k++) {
		ivec2 q = p + V[k]; float o = all(greaterThanEqual(q, ivec2(0))) && all(lessThan(q, T)) ? imageLoad(m0, q).r : h;
		float df = h - o; media += o * 0.25;
		if (abs(df) > lim) nov -= (abs(df) - lim) * 0.2 * sign(df);
	}
	if (ag.x > 0.003) {
		float forca = clamp(ag.x * 14.0, 0.15, 1.0) * (0.35 + length(ag.zw));
		float k = 1.0 - exp(-pc.dt * 2.2 * forca);
		nov = mix(nov, media, min(k * 2.0, 0.8)); nov *= 1.0 - k * 0.45;
		if (abs(nov) < 0.0002) nov = 0.0;
	}
	imageStore(m1, p, vec4(nov));
}
