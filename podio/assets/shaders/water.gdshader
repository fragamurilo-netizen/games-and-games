shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Água aberta (raia, mar, lagos): marola e espuma do Swellborn sobre uma superfície plana, com
// esteiras e rajadas. A textura da marola é um laço de 8 s em 48 quadros (inclinação em rg, altura em b).
uniform sampler2D marola : filter_linear, repeat_disable;
uniform sampler2D espuma : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.0, 0.22, 0.42);
uniform vec3 shallow : source_color = vec3(0.05, 0.55, 0.72);
uniform float wave_h = 0.02;      // altura da ondulação (m)
uniform float wave_s = 1.0;       // escala: menor = ondas mais compridas
uniform float clarity = 0.75;     // quanto o verde claro aparece olhando de cima
uniform vec4 wakes[16];           // xz, força, raio
uniform int n_wakes = 0;
uniform vec4 gusts[10];           // rajadas de vento: xz, raio, força
uniform int n_gusts = 0;
uniform vec2 flow = vec2(0.0);
uniform float chop = 0.0;         // cristas quebrando ao vento
uniform float amp = 1.0;          // 0 deixa a malha parada (tanques rasos)
varying vec3 wp;

vec4 marola_em(vec2 uv, float t) {
	float f = fract(t / 8.0) * 48.0;
	float a = floor(f);
	float b = mod(a + 1.0, 48.0);
	uv = fract(uv);
	vec2 m = clamp(uv, 0.5 / 256.0, 1.0 - 0.5 / 256.0);
	vec2 ca = vec2(mod(a, 8.0), floor(a / 8.0));
	vec2 cb = vec2(mod(b, 8.0), floor(b / 8.0));
	return mix(textureLod(marola, (ca + m) / vec2(8.0, 6.0), 0.0), textureLod(marola, (cb + m) / vec2(8.0, 6.0), 0.0), f - a);
}

float wake(vec2 p) {
	float s = 0.0;
	for (int i = 0; i < n_wakes; i++) {
		float d = distance(p, wakes[i].xy);
		s += wakes[i].z * exp(-d * d / (wakes[i].w * wakes[i].w));
	}
	return s;
}

// fração coberta -> renda de espuma pelo histograma da textura
float renda(vec2 uv, float cob) {
	float a = texture(espuma, uv).r;
	return smoothstep(1.0 - cob - 0.16, 1.0 - cob + 0.10, a) * smoothstep(0.0, 0.08, cob);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = (wp.xz - flow * TIME) * wave_s;
	float w = wake(wp.xz);
	VERTEX.y += amp * ((marola_em(q / 24.0, TIME).b - 0.5) * wave_h * 2.6 + w * 0.04 * sin(TIME * 9.0 + wp.x * 7.0 + wp.z * 5.0));
	wp.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float dist = length(VERTEX);
	vec2 m = (wp.xz - flow * TIME) * wave_s;
	float t = TIME;
	float w = wake(wp.xz);
	float gu = 0.0;
	for (int i = 0; i < n_gusts; i++) {
		vec2 g = (wp.xz - gusts[i].xy) / gusts[i].z;
		g.y *= 0.72;
		gu = max(gu, gusts[i].w * smoothstep(1.05, 0.35, length(g) + (texture(ruido, wp.xz / 60.0).b - 0.5) * 0.7));
	}
	// marola em quatro escalas; as miúdas somem com a distância
	vec4 a = marola_em(m / 24.0, t);
	vec4 b = marola_em(m.yx / 7.3 + 0.37, t * 1.31);
	vec4 c = marola_em(m / 2.1 + vec2(0.61, 0.13), t * 1.9);
	vec4 d = marola_em(m.yx / 0.83 + vec2(0.21, 0.73), t * 2.6);
	float forca = 0.42 + min(wave_h, 0.12) * 4.2 + gu * 0.45 + min(w, 1.0) * 0.5;
	vec2 incl = (a.rg - 0.5) * 1.44 + (b.gr - 0.5) * 0.88 * smoothstep(260.0, 40.0, dist);
	incl += (c.rg - 0.5) * 0.67 * smoothstep(90.0, 10.0, dist) + (d.gr - 0.5) * 0.48 * smoothstep(26.0, 3.0, dist);
	incl *= forca;
	// rente à água as ondinhas se escondem umas atrás das outras; o que some vira aspereza
	float raso = clamp(abs(V.y), 0.0, 1.0);
	float encolhe = mix(mix(0.62, 0.30, smoothstep(15.0, 160.0, dist)), 1.0, smoothstep(0.03, 0.42, raso));
	float ruga = length(incl);
	float perdido = ruga * (1.0 - encolhe);
	incl *= encolhe;
	vec3 n = normalize(vec3(-incl.x, 1.0, -incl.y));
	float nv = dot(n, V);
	n = normalize(n + V * (0.5 * (sqrt(nv * nv + 0.012) - nv)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// cor do corpo da água: mais clara nas cristas e olhando de cima
	float ver = pow(clamp(dot(n, V), 0.0, 1.0), 1.5);
	float claro = clamp(0.10 + clarity * 0.5 + (a.b - 0.5) * 0.7 + (b.b - 0.5) * 0.35 + w * 0.35, 0.0, 1.0) * mix(0.35, 1.0, ver);
	vec3 corpo = mix(deep, shallow, claro) * (0.86 + 0.28 * texture(ruido, wp.xz / 90.0).b);
	corpo *= mix(vec3(1.0), vec3(0.50, 0.58, 0.66), gu);
	// espuma: esteiras e cristas ao vento
	vec2 uvf = m / 4.6 + (texture(ruido, m / 38.0 + t * 0.006).rg - 0.5) * 0.35;
	float man = texture(ruido, m / 17.0 + 0.37).b;
	float cob = clamp(w * (0.75 + (man - 0.5) * 0.9), 0.0, 0.94);
	float fo = renda(uvf * 1.7, cob);
	fo *= mix(1.0, smoothstep(0.22, 0.60, texture(espuma, uvf * 6.3 + 0.57).r + cob * 0.25), smoothstep(40.0, 6.0, dist) * 0.8);
	float alto = smoothstep(0.60, 0.92, a.b * 0.62 + b.b * 0.45) * chop * smoothstep(0.42, 0.70, texture(ruido, m / 46.0 + t * 0.012).b);
	fo = max(fo, renda(uvf * 1.3, clamp(alto * 1.3, 0.0, 0.7)) * 0.85);
	fo = clamp(fo, 0.0, 1.0);
	ALBEDO = mix(corpo, vec3(0.86, 0.90, 0.92), fo);
	ROUGHNESS = mix(clamp(ruga * 0.10 + perdido * 0.34 + 0.05 + smoothstep(20.0, 500.0, dist) * 0.16 + gu * 0.10, 0.04, 0.42), 0.9, fo);
	SPECULAR = mix(0.32, 0.15, fo);
	METALLIC = 0.0;
}
