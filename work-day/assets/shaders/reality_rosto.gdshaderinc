// Expressões do rosto (scripts/reality/view/avatar_head.gd). Chame rosto(VERTEX, NORMAL, TANGENT, CUSTOM2) no começo do vertex().
uniform sampler2D expr_tex : filter_nearest, repeat_disable;
uniform int expr_rows = 1;
uniform vec4 expr_a = vec4(0.0);   // piscar_e, piscar_d, olhos_abertos, aperta
uniform vec4 expr_b = vec4(0.0);   // testa_dentro, testa_fora, franzir, nariz
uniform vec4 expr_c = vec4(0.0);   // sorriso_e, sorriso_d, triste, boca
uniform vec4 expr_d = vec4(0.0);   // labios_apertados, labios_estica, bico, bochecha
uniform vec4 expr_k = vec4(1.0, 1.0, 0.0, 0.0);   // abertura do olho, escala do corpo, quanto a pálpebra já fica baixa

uniform float expr_lado = 0.0;          // uma sobrancelha mais alta que a outra (-1..1)

vec3 rosto_tangente(vec3 n) {
	vec3 ax = abs(n.x) > 0.7 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	return normalize(ax - n * dot(n, ax));
}

// Giro do repouso para a pose de agora, tirado da normal e da tangente antes e depois dos ossos.
mat3 rosto_giro(vec3 n, vec3 t, vec3 n0) {
	vec3 r0 = rosto_tangente(n0);
	vec3 t1 = normalize(t - n * dot(n, t));
	return mat3(t1, cross(n, t1), n) * transpose(mat3(r0, cross(n0, r0), n0));
}

// lado: x do ponto em repouso, a partir do meio do rosto (m)
void rosto_mexe(inout vec3 v, inout vec3 n, mat3 giro, vec3 n0, int id, float lado) {
	float solta = expr_k.z * (1.0 - clamp(expr_a.z, 0.0, 1.0));   // olho relaxado: a pálpebra cobre um pouco da íris
	if (solta + dot(abs(expr_a) + abs(expr_b) + abs(expr_c) + abs(expr_d), vec4(1.0)) + abs(expr_lado) < 0.002) {
		return;
	}
	// A textura de cada sorriso já inclui 30% do volume da bochecha.
	// Ao sorrir dos dois lados, desconta a parcela já somada. Mantém
	// a elevação e evita estufar as duas maçãs como se soprasse.
	float cheeks = 0.29 * expr_d.w - 0.23 * min(expr_c.x, expr_c.y);
	float w[16] = {mix(solta, 1.0, expr_a.x) * expr_k.x, mix(solta, 1.0, expr_a.y) * expr_k.x, expr_a.z, expr_a.w, expr_b.x, expr_b.y, expr_b.z, expr_b.w,
		expr_c.x, expr_c.y, expr_c.z, expr_c.w, expr_d.x, expr_d.y, expr_d.z, cheeks};
	float solo = expr_lado * clamp(lado / 0.012, -1.0, 1.0);
	w[5] += max(solo, 0.0);
	w[4] += max(solo, 0.0) * 0.4;
	ivec2 c = ivec2(id % 1024, id / 1024);
	vec3 dp = vec3(0.0);
	vec3 dn = vec3(0.0);
	float puff = 0.0;
	for (int i = 0; i < 16; i++) {
		if (abs(w[i]) > 0.002) {
			vec4 a = texelFetch(expr_tex, c + ivec2(0, i * 2 * expr_rows), 0);
			// O risório alarga os lábios. O zigomático só leva
			// os cantos ao máximo quando o maxilar também se abre.
			if (i == 8 || i == 9) {
				a.y *= mix(0.64, 0.84, smoothstep(0.10, 0.65, expr_c.w));
				a.x *= 1.09;
			}
			dp += a.xyz * w[i];
			puff += a.w * 4.0 * clamp(w[i] * (1.0 - w[i]), 0.0, 0.25);
			dn += texelFetch(expr_tex, c + ivec2(0, (i * 2 + 1) * expr_rows), 0).xyz * w[i];
		}
	}
	v += giro * ((dp + n0 * puff) * expr_k.y);
	n = normalize(n + giro * dn);
}

// Pele: o giro sai da normal e da tangente (CUSTOM2.xyz = normal em repouso, w = linha da textura).
void rosto(inout vec3 v, inout vec3 n, vec3 t, vec4 c2, float lado) {
	if (c2.w < 0.5 || dot(c2.xyz, c2.xyz) < 0.5) {
		return;
	}
	rosto_mexe(v, n, rosto_giro(n, t, c2.xyz), c2.xyz, int(c2.w + 0.5), lado);
}

// Fio: a tangente é a direção do pelo, então o repouso vem com as duas direções.
void rosto_fio(inout vec3 v, inout vec3 n, vec3 t, vec3 t0, vec4 c2, float lado) {
	if (c2.w < 0.5) {
		return;
	}
	vec3 a = normalize(cross(t, n) + 1e-6);
	vec3 a0 = normalize(cross(t0, c2.xyz) + 1e-6);
	vec3 m = normalize(n);
	vec3 m0 = normalize(c2.xyz);
	mat3 giro = mat3(a, cross(m, a), m) * transpose(mat3(a0, cross(m0, a0), m0));
	rosto_mexe(v, n, giro, vec3(0.0), int(c2.w + 0.5), lado);
}
