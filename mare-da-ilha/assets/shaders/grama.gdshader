shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// Grama em lâminas de verdade. A malha só diz o lado e a altura de cada ponto; o resto nasce aqui: onde a
// lâmina está, se há grama ali, o tamanho, a curva, o vento, e o que a pisou.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D costa_tex : filter_linear, repeat_disable;
uniform float x0 = -256.0; uniform float dx = 1.0;
#include "res://assets/shaders/praia.gdshaderinc"
#include "res://assets/shaders/gramado.gdshaderinc"
uniform sampler2D alt_t : filter_nearest, repeat_disable;      // altura da malha de perto, um texel por vértice
uniform vec3 alt_a = vec3(0.0);                                // x0, z0, passo
uniform float alcance = 18.0;                                  // esta camada some até aqui (m)
uniform float largo = 1.0;                                     // lâmina mais larga onde há menos lâminas
uniform float vento = 0.5;
uniform vec2 vento_d = vec2(0.33, -0.94);
uniform vec3 seca = vec3(0.34, 0.28, 0.12);
uniform float altura_max = 0.5;
uniform vec4 pisado[6];                                        // x, z, raio, força
uniform float chuva = 0.0;
varying float t; varying float h1; varying float som; varying float palha; varying float espiga;

float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
/// Mesma leitura de Relevo.pisa(): nos triângulos da malha. xy = inclinação, z = altura.
vec3 terra_em(vec2 p) {
	vec2 u = (p - alt_a.xy) / alt_a.z; ivec2 T = textureSize(alt_t, 0);
	ivec2 i = clamp(ivec2(floor(u)), ivec2(0), T - 2); vec2 f = clamp(u - vec2(i), 0.0, 1.0);
	float a = texelFetch(alt_t, i, 0).r, b = texelFetch(alt_t, i + ivec2(1, 0), 0).r, c = texelFetch(alt_t, i + ivec2(0, 1), 0).r, d = texelFetch(alt_t, i + ivec2(1, 1), 0).r;
	if (f.x + f.y < 1.0) return vec3((b - a) / alt_a.z, (c - a) / alt_a.z, a + (b - a) * f.x + (c - a) * f.y);
	return vec3((d - c) / alt_a.z, (d - b) / alt_a.z, d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y));
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xz;
	h1 = h21(floor(p * 97.0)); float h2 = h21(floor(p * 61.0) + 7.0), h3 = h21(floor(p * 43.0) + 19.0);
	vec4 vd = verde_em(p);
	float q = gramado(p, vd);
	vec3 te = terra_em(p);
	float s = p.y - costa_em(p.x), y = te.z;
	if (s > 0.0 && s < 66.0 && abs(p.x) < 300.0) y = max(y, areia_lisa(p.x, s) - 2.0 * smoothstep(48.0, 66.0, s));
	q *= smoothstep(1.0, 0.55, length(te.xy));
	float dist = distance(vec3(p.x, y, p.y), CAMERA_POSITION_WORLD);
	float mancha = textureLod(ruido, p * 0.013 + 0.6, 0.0).r, tufo = textureLod(ruido, p * 0.19, 0.0).b;
	palha = clamp(smoothstep(0.42, 0.72, textureLod(ruido, p * 0.017, 0.0).b) * 0.75 + (h2 - 0.6) * 0.8, 0.0, 1.0);
	float alto = altura_max * mix(0.42, 1.0, smoothstep(0.36, 0.66, mancha)) * mix(0.6, 1.3, tufo) * mix(0.6, 1.15, h2);
	alto *= mix(0.45, 1.0, q) * (1.0 - 0.55 * smoothstep(5.5, 2.5, da_estrada(p, vd))) * (1.0 - 0.6 * smoothstep(0.0, 0.35, vd.b));
	alto *= 1.0 - smoothstep(alcance * (0.62 + 0.3 * h3), alcance * (0.70 + 0.3 * h3), dist);
	espiga = step(0.93, h3) * smoothstep(0.20, 0.34, alto) ;
	alto *= 1.0 + 0.35 * espiga;
	if (q < h1 * 0.96 + 0.02 || alto < 0.012) {
		VERTEX = vec3(p.x, y - 3.0, p.y); NORMAL = vec3(0.0, 1.0, 0.0); t = 0.0; som = 0.0;
	} else {
		t = UV.y;
		float ang = COLOR.r * 6.2832 + h2 * 6.2832;
		vec2 dir = vec2(cos(ang), sin(ang));
		float curva = mix(0.18, 1.15, COLOR.g) * mix(1.0, 0.45, espiga);
		// rajadas que correm pelo campo mais o tremor de cada lâmina
		vec2 pv = p * 0.045 - vento_d * TIME * (0.10 + 0.10 * vento);
		float raj = textureLod(ruido, pv, 0.0).g, tr = sin(TIME * (5.0 + 3.0 * h1) + h3 * 40.0 + p.x * 2.0);
		vec2 emp = vento_d * vento * (0.18 + 1.15 * smoothstep(0.35, 0.75, raj)) + vec2(-vento_d.y, vento_d.x) * tr * 0.07 * vento;
		vec2 cur = dir * curva + emp * mix(0.6, 1.0, alto / altura_max);
		float amassa = 0.0;
		for (int k = 0; k < 6; k++) {
			vec2 d = p - pisado[k].xy; float L = length(d);
			float f = smoothstep(pisado[k].z, pisado[k].z * 0.45, L) * pisado[k].w;
			cur += d / max(L, 0.02) * f * 1.5; amassa = max(amassa, f);
		}
		float c = length(cur); cur *= min(1.0, 1.35 / max(c, 0.001)); c = min(c, 1.35);
		float cai = mix(1.0, 0.72, chuva * 0.5) * (1.0 - 0.6 * amassa);
		vec3 pos = vec3(p.x, y - 0.015, p.y) + alto * vec3(cur.x * t * t * 0.72, (t - 0.36 * min(c, 1.3) * t * t) * cai, cur.y * t * t * 0.72);
		vec3 tang = normalize(vec3(cur.x * t * 1.44, 1.0 - 0.72 * min(c, 1.3) * t, cur.y * t * 1.44));
		vec3 lado = normalize(cross(vec3(dir.x, 0.0, dir.y), vec3(0.0, 1.0, 0.0)));
		// de longe a lâmina nunca fica mais fina que um pixel: menos cintilação e a mesma cobertura
		float px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float perfil = pow(1.0 - t, 0.62) * (0.75 + 0.5 * t);
		perfil = mix(perfil, 0.28 + 1.5 * smoothstep(0.70, 0.80, t) * smoothstep(1.0, 0.86, t), espiga);
		float w = max(mix(0.0046, 0.0088, h2) * largo, px * 0.62 * sqrt(largo)) * perfil;
		pos += lado * UV.x * w;
		VERTEX = pos;
		vec3 n = normalize(cross(lado, tang)); if (n.y < 0.0) n = -n;
		vec3 chao = normalize(vec3(-te.x, 1.0, -te.y));
		NORMAL = normalize(mix(n + lado * UV.x * 0.55, chao, mix(0.62, 0.90, smoothstep(6.0, 40.0, dist))));
		som = mix(0.50, 1.0, smoothstep(0.0, 0.75, t + 0.25 * (1.0 - q))); som = mix(som, 0.85, smoothstep(10.0, 60.0, dist));
	}
}
void fragment() {
	vec3 verde = capim * mix(vec3(0.72, 0.98, 0.72), vec3(1.45, 1.35, 0.95), h1) * mix(0.85, 1.35, t);
	vec3 cor = mix(verde, seca * mix(0.75, 1.2, h1), clamp(palha * (0.45 + 0.65 * t) + espiga * 0.7, 0.0, 1.0));
	ALBEDO = cor * som * mix(1.0, 0.72, chuva);
	ROUGHNESS = mix(0.58, 0.30, chuva); SPECULAR = 0.28 * som;
	BACKLIGHT = cor * vec3(0.95, 1.05, 0.55) * 0.75 * som;
	AO = mix(0.5, 1.0, som); AO_LIGHT_AFFECT = 0.2;
}
