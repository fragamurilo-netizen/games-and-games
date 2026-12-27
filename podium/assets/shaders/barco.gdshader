shader_type spatial;
render_mode cull_disabled;
// Casco de competição (skiff, caiaque de velocidade e de slalom): laminado brilhante com verniz, faixa que sobe da popa para a proa,
// filete, carbono à vista em volta da cabine e a parte molhada mais escura e lisa.
// UV.x = metros a partir do meio do barco (proa positiva); UV.y = 0 na quilha, 1 na borda, 2 no meio do convés.
uniform vec3 c1 : source_color = vec3(0.8, 0.1, 0.1);
uniform vec3 c2 : source_color = vec3(0.95);
uniform float meio = 4.1;        // metade do comprimento
uniform vec2 cabine = vec2(-1.0, 0.6);
uniform float agua = 0.09;       // altura da linha d'água no barco
uniform float carbono = 1.0;
uniform int modo = 0;            // 0 remo e caiaque, 1 veleiro branco com o país na proa, 2 prancha com EVA, 3 bote e lancha
varying vec3 lp;

float faixa(float d, float w) {
	float a = fwidth(d) + 1e-5;
	return smoothstep(-w - a, -w + a, d) * (1.0 - smoothstep(w - a, w + a, d));
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float z = UV.x / meio;
	float v = UV.y;
	float av = fwidth(v) + 1e-5;
	// linha da pintura: baixa na popa, sobe em curva até a proa e vira um bico no convés
	float corte = 0.42 + 1.05 * smoothstep(-0.15, 0.98, z) - 0.30 * smoothstep(-0.35, -1.0, z);
	float d = v - corte;
	vec3 alt = mix(c2, vec3(0.93), smoothstep(0.75, 0.55, distance(c1, c2)) * 0.0);
	vec3 k = mix(alt, c1, smoothstep(-av, av, d));
	k = mix(k, vec3(0.95), faixa(d + 0.075, 0.018));
	// convés: friso duplo acompanhando o eixo, só fora da cabine
	float e = 2.0 - v;
	float fora = smoothstep(0.0, 0.05, max(cabine.x - UV.x, UV.x - cabine.y));
	k = mix(k, alt, faixa(e - 0.16, 0.035) * step(1.0, v) * fora * step(z, 0.86));
	// carbono trançado à vista em volta da cabine, com borda em curva
	float perto = max(cabine.x - UV.x, UV.x - cabine.y);
	float lim = 0.16 + 0.22 * (v - 1.0);
	float car = carbono * step(1.0, v) * (1.0 - smoothstep(lim - fwidth(perto), lim + fwidth(perto), perto));
	vec2 t = vec2(lp.z + lp.x, lp.z - lp.x) * 190.0;
	float fio = sin(t.x) * sin(t.y);
	float some = 1.0 - smoothstep(0.4, 1.6, max(fwidth(t.x), fwidth(t.y)));
	k = mix(k, vec3(0.030, 0.032, 0.037) * (1.0 + 0.55 * fio * some), car);
	k = mix(k, vec3(0.95), carbono * step(1.0, v) * faixa(perto - lim, 0.007));
	float antes = 0.0;               // antiderrapante
	if (modo == 1) {
		k = vec3(0.90, 0.905, 0.91);
		car = 0.0;
		// faixas inclinadas na proa, que passam do costado para o convés
		float p = UV.x + 0.42 * (v < 1.0 ? v - 1.0 : (v - 1.0) * 0.5);
		float ap = fwidth(p) + 1e-5;
		k = mix(k, c1, smoothstep(1.02 - ap, 1.02 + ap, p));
		k = mix(k, c2, faixa(p - 0.90, 0.055));
		k = mix(k, c1, faixa(p - 0.74, 0.028));
		// lixa nos bancos laterais e no convés da frente
		antes = step(1.0, v) * smoothstep(1.10, 1.13, v) * (1.0 - smoothstep(0.80, 0.83, UV.x));
		k *= mix(1.0, 0.93, antes);
	} else if (modo == 2) {
		car = 0.0;
		k = vec3(0.035, 0.037, 0.042);
		float p = UV.x - 0.30 * abs(lp.x);
		float ap = fwidth(p) + 1e-5;
		k = mix(k, c1, smoothstep(0.42 - ap, 0.42 + ap, p));
		k = mix(k, c2, faixa(p - 0.36, 0.030));
		k = mix(k, c1, (1.0 - smoothstep(0.80, 0.82, v)) * step(v, 1.0));
		// tapete de EVA com canaletas
		float pad = step(1.0, v) * (1.0 - smoothstep(0.37, 0.375, abs(lp.x))) * smoothstep(-1.02, -1.01, UV.x) * (1.0 - smoothstep(0.22, 0.23, UV.x));
		float can = abs(fract(lp.x / 0.034 + 0.5) - 0.5);
		float ac = fwidth(lp.x / 0.034);
		k = mix(k, vec3(0.085, 0.09, 0.10) * mix(1.0, 0.55, (1.0 - smoothstep(0.06, 0.06 + ac + 0.03, can)) * (1.0 - smoothstep(0.3, 1.0, ac))), pad);
		antes = pad;
	} else if (modo == 3) {
		car = 0.0;
		k = vec3(0.90, 0.905, 0.91);
		k = mix(k, c1, faixa(v - 0.80, 0.060) * step(v, 1.0));
		k = mix(k, c2, faixa(v - 0.69, 0.014) * step(v, 1.0));
		k = mix(k, vec3(0.10, 0.13, 0.22), 1.0 - smoothstep(agua - 0.005, agua + 0.005, lp.y));
		antes = step(1.05, v);
		k *= mix(1.0, 0.90, antes);
	}
	// casca de laranja quase invisível, só para o reflexo não ficar de plástico perfeito
	float onda = sin(lp.z * 21.0 + lp.x * 13.0) * 0.5 + sin(lp.z * 47.0 - lp.y * 31.0) * 0.3;
	float molhado = 1.0 - smoothstep(agua - 0.01, agua + 0.05 + 0.02 * onda, lp.y);
	k *= mix(1.0, 0.72, molhado * 0.8);
	ALBEDO = k;
	ROUGHNESS = mix(0.23, 0.08, molhado) + 0.02 * onda + 0.10 * car;
	SPECULAR = 0.5;
	CLEARCOAT = 0.9;
	if (antes > 0.0) {
		vec2 g = lp.xz * 260.0;
		float perto_g = 1.0 - smoothstep(0.5, 1.8, max(fwidth(g.x), fwidth(g.y)));
		ROUGHNESS = mix(ROUGHNESS, 0.78, antes);
		CLEARCOAT = 0.9 * (1.0 - antes);
		ALBEDO *= 1.0 + 0.10 * antes * perto_g * sin(g.x) * sin(g.y);
	}
	CLEARCOAT_ROUGHNESS = 0.06;
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.045, 0.047, 0.053);
		ROUGHNESS = 0.75;
		CLEARCOAT = 0.0;
		NORMAL = -NORMAL;
	}
}
