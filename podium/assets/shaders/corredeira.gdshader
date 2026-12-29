shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, diffuse_burley;
// Corredeira: a malha traz as ondas paradas; aqui a água escorre por cima delas, ferve nos rolos e arrasta a espuma.
// UV = metros (de lado, ao longo), UV2 = velocidade da água nos mesmos eixos, COLOR.r = espuma, COLOR.g = agitação,
// COLOR.b = altura em relação ao nível do trecho (0,5 = nível), COLOR.a = distância da margem.
global uniform float stadium_rain;
#include "chuva.gdshaderinc"
uniform sampler2D ruido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bolhas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rolo_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marola : filter_linear, repeat_disable;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 fundo : source_color = vec3(0.075, 0.205, 0.195);
uniform vec3 raso : source_color = vec3(0.30, 0.52, 0.47);
uniform vec3 espuma : source_color = vec3(0.95, 0.975, 0.98);
uniform vec3 absorve = vec3(1.55, 0.75, 0.85);     // água de rio: fecha em um metro
uniform vec4 barcos[4];                            // x, s, cosseno e seno do rumo
uniform vec4 barcos_v[4];                          // velocidade na água (x, s), força, -
uniform int n_barcos = 0;
varying vec2 uv;
varying vec2 vel;
varying float agi;
varying float casco;

vec4 marola_em(vec2 p, float q) {
	float f = fract(q / 8.0) * 48.0;
	float a = floor(f);
	float b = mod(a + 1.0, 48.0);
	vec2 m = clamp(fract(p), 0.5 / 256.0, 1.0 - 0.5 / 256.0);
	vec2 ca = vec2(mod(a, 8.0), floor(a / 8.0));
	vec2 cb = vec2(mod(b, 8.0), floor(b / 8.0));
	return mix(textureLod(marola, (ca + m) / vec2(8.0, 6.0), 0.0), textureLod(marola, (cb + m) / vec2(8.0, 6.0), 0.0), f - a);
}

/// Duas fases que se revezam: a textura anda com a correnteza sem esticar. O contraste perdido na média volta.
vec4 corre(sampler2D t, vec2 p, vec2 esc, vec2 v, float per, float desl) {
	float a = fract(TIME / per + desl);
	float b = fract(a + 0.5);
	vec4 x = texture(t, (p - v * (a - 0.5) * per) * esc + floor(TIME / per + desl) * vec2(0.37, 0.71));
	vec4 y = texture(t, (p - v * (b - 0.5) * per) * esc + floor(TIME / per + desl + 0.5) * vec2(0.37, 0.71) + 0.19);
	float k = abs(a * 2.0 - 1.0);
	return (mix(x, y, k) - 0.5) / sqrt(k * k + (1.0 - k) * (1.0 - k)) + 0.5;
}

/// Casco: a água sobe na proa, abre em V e deixa espuma na esteira. Devolve (altura, espuma).
vec2 cascos(vec2 p) {
	vec2 r = vec2(0.0);
	for (int i = 0; i < n_barcos; i++) {
		vec2 d = p - barcos[i].xy;
		if (dot(d, d) > 30.0) {
			continue;
		}
		vec2 e = barcos[i].zw;
		float ao = d.x * e.y + d.y * e.x;
		float la = abs(d.x * e.x - d.y * e.y);
		float k = barcos_v[i].z;
		float borda = la - 0.30 * sqrt(clamp(1.0 - ao * ao / 3.1, 0.0, 1.0));
		float junto = exp(-borda * borda * 46.0) * smoothstep(1.95, 1.4, abs(ao));
		float v = la - (1.35 - ao) * 0.34;
		float asa = exp(-v * v * 26.0) * smoothstep(1.6, 1.0, ao) * smoothstep(-3.6, 0.6, ao);
		float rasto = exp(-la * la * 5.5) * smoothstep(-0.9, -1.6, ao) * smoothstep(-4.8, -1.8, ao);
		r.x += k * (0.055 * junto + 0.075 * asa - 0.030 * rasto);
		r.y += k * (0.62 * junto + 0.55 * asa + 0.60 * rasto);
	}
	return r;
}

void vertex() {
	uv = UV;
	vel = UV2;
	agi = COLOR.g;
	vec2 q = UV - UV2 * TIME * 0.35;
	float calombo = (corre(rolo_t, UV, vec2(0.21), UV2 * 0.8, 1.3, 0.0).r - 0.5) * 0.30 + (corre(rolo_t, UV, vec2(0.56), UV2, 0.8, 0.3).g - 0.5) * 0.13;
	float ond = (marola_em(q / 6.1, TIME * 1.4).b - 0.5) * 0.22 + (marola_em(q.yx / 2.3, TIME * 2.2).b - 0.5) * 0.09;
	float livre = smoothstep(0.0, 0.10, COLOR.a);
	vec2 c = cascos(UV);
	casco = c.y;
	VERTEX.y += (calombo * agi * agi * 1.35 + ond * (0.30 + 0.70 * agi)) * (0.35 + 0.65 * livre) + c.x;
}

float renda(vec2 q, float cob) {
	return smoothstep(1.0 - cob - 0.18, 1.0 - cob + 0.10, texture(bolhas, q).r) * smoothstep(0.0, 0.08, cob);
}

float linear_z(vec2 suv, mat4 inv) {
	vec4 q = inv * vec4(suv * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, textureLod(prof, suv, 0.0).r), 1.0);
	return -q.z / max(q.w, 0.00001);
}

void fragment() {
	float dist = length(VERTEX);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(cross(dFdy(VERTEX), dFdx(VERTEX)), 0.0)).xyz);
	vec3 lisa = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lisa *= sign(lisa.y);
	wn *= sign(wn.y);
	wn = normalize(mix(lisa, wn, 0.35 * smoothstep(40.0, 8.0, dist)));
	float rap = length(vel);
	vec2 dir = vel / max(rap, 0.05);
	// eixos da correnteza: x atravessa, y corre junto. A espuma velha estica no rumo da água.
	mat2 eixo = mat2(vec2(dir.y, dir.x), vec2(-dir.x, dir.y));
	vec2 u = eixo * uv;
	vec2 vu = eixo * vel;
	float e = clamp(1.12 * smoothstep(0.13, 0.92, COLOR.r) + casco * 0.8, 0.0, 1.2);
	float longe = smoothstep(14.0, 55.0, dist);
	vec4 f1 = corre(rolo_t, uv, vec2(0.40), vel, 0.9, 0.0);
	vec4 f2 = corre(rolo_t, uv, vec2(1.25), vel, 0.55, 0.27);
	vec4 f3 = corre(rolo_t, uv, vec2(3.4), vel, 0.34, 0.61);
	float tur = f1.r * 0.50 + f2.r * 0.32 + f3.r * 0.18;
	// ---- espuma: rolo grosso que ferve, rendado solto e fios compridos corrente abaixo
	float cob = clamp(e * (0.46 + tur * 1.02), 0.0, 0.97);
	// blocos grandes de espuma e de água limpa: o rolo não cobre tudo por igual
	float ilha = smoothstep(0.34, 0.66, corre(ruido, u, vec2(0.21, 0.095), vu, 1.9, 0.33).g * 0.65 + f1.g * 0.35);
	cob *= mix(0.42 + 0.75 * ilha, 1.0, smoothstep(0.55, 0.95, e));
	float larga = corre(bolhas, u, vec2(0.62, 0.24), vu, 1.1, 0.15).r;
	float fina = corre(bolhas, u, vec2(1.9, 0.80), vu, 0.7, 0.52).r;
	float fio = corre(ruido, u, vec2(1.05, 0.075), vu, 1.7, 0.4).b;
	float massa = smoothstep(0.60, 0.40, tur + 0.62 - cob * 1.18 + (larga - 0.5) * -0.22);
	float F = massa * smoothstep(0.10, 0.34, cob);
	F = max(F, 0.62 * smoothstep(1.0 - cob - 0.20, 1.0 - cob + 0.14, larga) * smoothstep(0.02, 0.16, cob));
	F = max(F, 0.42 * smoothstep(1.0 - cob * 0.80 - 0.16, 1.0 - cob * 0.80 + 0.12, fina) * smoothstep(0.12, 0.40, cob));
	F = max(F, 0.34 * smoothstep(0.60, 0.74, fio) * smoothstep(0.02, 0.25, e + 0.03 * rap) * (0.4 + 0.6 * f3.r));
	float miolo = smoothstep(0.44, 0.92, e * (0.40 + tur * 1.15));
	F = clamp(max(F, miolo), 0.0, 1.0);
	F = mix(F, smoothstep(0.05, 0.95, e) * (0.62 + 0.5 * tur), longe * 0.65);
	// ---- superfície limpa: esticada pela corrente, crespa onde ferve
	vec2 q = uv - vel * TIME * 0.35;
	vec4 m1 = corre(ruido, uv, vec2(0.33), vel, 1.0, 0.1);
	vec4 m2 = marola_em(q / 1.7, TIME * 2.4);
	vec4 m3 = marola_em(q.yx / 0.62 + 0.3, TIME * 3.1);
	vec2 g = (m1.rg - 0.5) * (0.35 + 0.8 * agi) + (m2.rg - 0.5) * (0.55 + 0.75 * agi) + (m3.gr - 0.5) * 0.45 * smoothstep(22.0, 6.0, dist);
	g += (f2.ba - 0.5) * 0.7 * agi;
	vec2 ge = (f1.ba - 0.5) * 1.5 + (f2.ba - 0.5) * 1.5 + (f3.ba - 0.5) * 0.9 * (1.0 - longe);
	// as inclinações estão nos eixos do canal; TANGENT aponta para x crescente
	vec3 tx = normalize((INV_VIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	vec3 tz = normalize(cross(wn, tx));
	vec3 na = normalize(wn - (tx * g.x + tz * g.y) * 0.62);
	float cn = dot(na, V);
	na = normalize(na + V * (0.5 * (sqrt(cn * cn + 0.012) - cn)));
	vec3 ne = normalize(wn - (tx * ge.x + tz * ge.y) * 0.72);
	float nv = clamp(dot(na, V), 0.0, 1.0);
	// ---- fundo do canal e pá do remo vistos através da água
	vec2 suv = SCREEN_UV;
	float atras = max(linear_z(suv, INV_PROJECTION_MATRIX) + VERTEX.z, 0.0);
	vec3 nvw = (VIEW_MATRIX * vec4(na - wn, 0.0)).xyz;
	vec2 suv2 = clamp(suv + nvw.xy * 0.10 * clamp(atras, 0.0, 1.0) / max(1.0, dist * 0.15), 0.001, 0.999);
	float z1 = linear_z(suv2, INV_PROJECTION_MATRIX);
	if (z1 < -VERTEX.z) {
		suv2 = suv;
		z1 = atras - VERTEX.z;
	}
	float caminho = max(z1 + VERTEX.z, 0.0) * dist / max(-VERTEX.z, 0.01);
	vec3 passa = exp(-absorve * caminho * (1.0 + 2.2 * clamp(e, 0.0, 1.0)));
	vec3 baixo = textureLod(tela, suv2, 1.0 + clamp(caminho, 0.0, 2.0)).rgb;
	// ---- cor: verde escuro nas cavas, leitosa onde o ar entrou, acesa na crista fina
	float alto = clamp((COLOR.b - 0.5) * 2.0, -1.0, 1.0);
	float leite = clamp(e * (0.40 + 0.75 * tur), 0.0, 1.0);
	vec3 c = mix(fundo, raso, clamp(0.10 + 0.20 * agi + 0.34 * max(alto, 0.0), 0.0, 0.7));
	c = mix(c, raso * 1.35 + 0.05, leite * 0.62);
	c *= 0.80 + 0.30 * clamp(alto + 0.5, 0.0, 1.0);
	float refletida = 0.0204 + 0.9796 * pow(1.0 - nv, 5.0);
	float cheio = 1.0 - dot(passa, vec3(0.2, 0.5, 0.3));
	// a espuma tem relevo: fresta escura entre os flocos
	float fresta = mix(0.42, 1.0, smoothstep(0.26, 0.68, f1.r * 0.35 + f2.r * 0.40 + f3.r * 0.25)) * (0.66 + 0.34 * clamp(alto * 1.2 + 0.55, 0.0, 1.0));
	if (stadium_rain > 0.0) {
		vec2 an = chuva_aneis(uv, TIME, 0.25 + 0.65 * stadium_rain, 4.6) * 0.30 * stadium_rain * (1.0 - smoothstep(0.012, 0.055, length(fwidth(uv))));
		na = normalize(na + vec3(an.x, 0.0, an.y));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(na, ne, F)), 0.0)).xyz);
	ALBEDO = mix(c * cheio * (1.0 - refletida), espuma * 0.90 * fresta, F);
	EMISSION = (baixo * passa * (1.0 - refletida) + raso * 0.10 * max(alto, 0.0) * pow(1.0 - nv, 2.0)) * (1.0 - F);
	ROUGHNESS = mix(0.06 + 0.10 * agi + 0.12 * longe, 0.90, F);
	SPECULAR = mix(0.36, 0.12, F);
	BACKLIGHT = vec3(0.16) * F;
}
