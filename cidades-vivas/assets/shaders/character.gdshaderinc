// Personagens: um material só para todo mundo. A cor vem do vértice; o tipo de superfície vem do
// UV.x (0 pele, 1 malha, 2 jeans, 3 couro/calçado, 4 cabelo, 5 olho, 6 metal, 7 tecido liso, 8 corpo em
// camadas, 9 pelo curto) e a
// coordenada do padrão vem do UV2 (volta x comprimento, em metros, no corpo em repouso), então a
// trama acompanha o corpo quando ele anima.

global uniform float cv_wet;
// Molhado pela água (Swimmer): quanto e até que altura do corpo, em metros a partir dos pés.
instance uniform float soak = 0.0;
instance uniform float soak_h = 0.0;

varying flat int mid;
varying flat int lay;
varying vec4 lt;
varying vec4 lb;
varying vec2 puv;
varying float body_y;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
// Some com o detalhe quando ele fica menor que um pixel (freq em radianos por metro).
float fd(float freq, float fw) {
	return clamp(1.5 - fw * freq * 0.5, 0.0, 1.0);
}

void vertex() {
	mid = int(UV.x + 0.5);
	lay = int(UV.y + 0.5);
	lt = CUSTOM0;
	lb = CUSTOM1;
	puv = UV2;
	body_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

// Superfície de cada material: mexe na cor e dá aspereza, especular e relevo (h).
void surf(int m, vec2 uv, float fw, inout vec3 c, out float rough, out float spec, out float h, out float rim) {
	rough = 0.7;
	spec = 0.5;
	h = 0.0;
	rim = 0.0;
	// dobras largas do tecido (só roupa): mais na horizontal, como em cintura, cotovelo e joelho
	float fold = vnoise(vec2(uv.x * 7.0, uv.y * 16.0)) + 0.5 * vnoise(vec2(uv.x * 15.0 + 3.1, uv.y * 31.0));
	if (m == 0) {
		// pele: tom que varia de leve, poros e linhas finas só de perto, brilho suave
		float tone = vnoise(uv * 7.0);
		float pore = vnoise(uv * 380.0);
		float fine = vnoise(vec2(uv.x * 60.0, uv.y * 140.0));
		c *= 0.965 + 0.05 * tone;
		rough = 0.5 - 0.08 * tone;
		spec = 0.35;
		h = pore * 0.01 * fd(2400.0, fw) + fine * 0.012 * fd(880.0, fw);
		rim = 0.12;
	} else if (m == 1) {
		// malha: canelado fino, fibra e dobras
		float f = fd(1300.0, fw);
		float rib = sin(uv.x * 1300.0);
		float fib = vnoise(uv * 160.0);
		c *= 0.965 + 0.035 * rib * f + 0.05 * (vnoise(uv * 14.0) - 0.5) + 0.03 * (fib - 0.5) * fd(1000.0, fw);
		rough = 0.93;
		spec = 0.2;
		h = rib * 0.06 * f + fold * 1.1;
	} else if (m == 2) {
		// jeans: sarja diagonal fina, fio irregular na vertical e desbotado
		float f = fd(1700.0, fw);
		float t = sin((uv.x + uv.y) * 1700.0);
		float slub = vnoise(vec2(uv.x * 220.0, uv.y * 7.0));
		float bleach = vnoise(uv * 5.0);
		c *= (0.95 + 0.06 * t * f) * (0.88 + 0.24 * bleach) * (0.95 + 0.08 * slub * fd(1400.0, fw));
		rough = 0.95;
		spec = 0.2;
		h = t * 0.07 * f + fold * 1.3;
	} else if (m == 3) {
		// couro / calçado
		float n = vnoise(uv * 50.0);
		c *= 0.95 + 0.06 * n;
		rough = 0.38;
		spec = 0.55;
		h = n * 0.2;
	} else if (m == 4) {
		// cabelo: fios ao longo do comprimento
		// mechas largas suaves + fios finos (somem de longe)
		float s = vnoise(vec2(uv.x * 70.0, uv.y * 4.0));
		float s2 = vnoise(vec2(uv.x * 700.0, uv.y * 12.0));
		c *= 0.84 + 0.22 * s + 0.14 * (s2 - 0.5) * fd(4400.0, fw);
		rough = 0.5;
		spec = 0.42;
		h = s * 0.4 + s2 * 0.12 * fd(4400.0, fw);
	} else if (m == 9) {
		// pelo curto (sobrancelha, barba, raspado): fosco, fios finos
		float s1 = vnoise(vec2(uv.x * 900.0, uv.y * 300.0));
		float s2 = vnoise(uv * 120.0);
		c *= 0.82 + 0.3 * s1 * fd(5600.0, fw) + 0.1 * s2;
		rough = 0.78;
		spec = 0.28;
		h = s1 * 0.03 * fd(5600.0, fw);
	} else if (m == 5) {
		// olho: UV2 = direção no olho (x, y); íris e pupila desenhadas aqui, a cor da íris vem do vértice
		float r = length(uv);
		float aa = max(fw * 1.5, 0.01);
		vec3 iris = c;
		float ang = atan(uv.y, uv.x);
		float fib = vnoise(vec2(ang * 9.0, r * 30.0));
		iris *= 0.75 + 0.5 * fib;
		iris = mix(iris * 1.25, iris * 0.6, smoothstep(0.15, 0.48, r));
		vec3 sclera = vec3(0.86, 0.83, 0.79) * mix(1.0, 0.82, smoothstep(0.6, 1.0, r));
		float ir = 1.0 - smoothstep(0.47 - aa, 0.47 + aa, r);
		float pu = 1.0 - smoothstep(0.17 - aa, 0.17 + aa, r);
		vec3 col = mix(sclera, iris, ir);
		col = mix(col, iris * 0.35, (1.0 - smoothstep(0.38, 0.47, r)) * smoothstep(0.42, 0.47, r) * 0.6);
		col = mix(col, vec3(0.015), pu);
		c = col;
		rough = 0.14;
		spec = 0.5;
	} else if (m == 6) {
		rough = 0.3;
		spec = 0.5;
	} else if (m == 11) {
		// borracha, plástico (sola, chinelo, botão)
		c *= 0.97 + 0.04 * vnoise(uv * 90.0);
		rough = 0.62;
		spec = 0.4;
	} else if (m == 12) {
		// unha
		rough = 0.28;
		spec = 0.55;
	} else if (m == 13) {
		// moletom / lã: felpudo, sem brilho
		float fz = vnoise(uv * 420.0);
		c *= 0.93 + 0.1 * (fz - 0.5) * fd(2600.0, fw) + 0.06 * (vnoise(uv * 11.0) - 0.5);
		rough = 0.98;
		spec = 0.12;
		h = fz * 0.05 * fd(2600.0, fw) + fold * 1.5;
		rim = 0.2;
	} else if (m == 14) {
		// elastano (banho, legging): liso, brilho suave, quase sem dobra
		c *= 0.97 + 0.04 * (vnoise(uv * 20.0) - 0.5);
		rough = 0.5;
		spec = 0.45;
		h = fold * 0.25;
	} else {
		// tecido liso (camisa, farda, saia): trama fina e dobras
		float n = vnoise(uv * 300.0);
		c *= 0.96 + 0.04 * (vnoise(uv * 30.0) - 0.5) + 0.03 * (n - 0.5) * fd(1900.0, fw);
		rough = 0.84;
		spec = 0.25;
		h = fold * 0.9;
	}
}

// Estampa das peças: 1 listras, 2 listras finas, 3 risca de giz, 4 xadrez, 5 poá, 6 floral.
vec3 pattern(int id, vec2 uv, float scale, vec3 a, vec3 b, float fw) {
	if (id == 0) {
		return a;
	}
	float aa = max(fw, 1e-4);
	if (id == 1 || id == 2) {
		float w = (id == 1 ? 0.045 : 0.014) * scale;
		float f = abs(fract(uv.y / w) - 0.5) * w;
		return mix(a, b, smoothstep(w * 0.25 - aa, w * 0.25 + aa, f) * fd(6.28 / w, fw));
	}
	if (id == 3) {
		float w = 0.016 * scale;
		float f = abs(fract(uv.x / w) - 0.5) * w;
		return mix(a, b, (1.0 - smoothstep(0.0009 - aa * 0.5, 0.0009 + aa, f)) * 0.75 * fd(6.28 / w, fw));
	}
	if (id == 4) {
		float w = 0.05 * scale;
		float fx = step(0.5, fract(uv.x / w));
		float fy = step(0.5, fract(uv.y / w));
		float k = (fx + fy) * 0.5;
		float lines = 1.0 - smoothstep(0.0, 0.003, min(abs(fract(uv.x / w + 0.25) - 0.5), abs(fract(uv.y / w + 0.25) - 0.5)) * w);
		return mix(mix(a, b, k * 0.6 * fd(6.28 / w, fw)), b, lines * 0.5 * fd(12.0 / w, fw));
	}
	if (id == 5) {
		float w = 0.03 * scale;
		vec2 g = fract(uv / w + vec2(0.5 * floor(uv.y / w), 0.0)) - 0.5;
		return mix(a, b, (1.0 - smoothstep(0.2 - aa / w, 0.2 + aa / w, length(g))) * fd(6.28 / w, fw));
	}
	// floral: manchas miúdas espalhadas
	vec2 q = uv / (0.035 * scale);
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	vec2 off = vec2(hash12(cell), hash12(cell + 7.3)) - 0.5;
	float r = length(f - off * 0.5);
	float pet = 0.5 + 0.5 * cos(atan(f.y - off.y * 0.5, f.x - off.x * 0.5) * 5.0);
	float k = (1.0 - smoothstep(0.1, 0.16 + 0.1 * pet, r)) * step(0.35, hash12(cell + 3.1));
	return mix(a, mix(b, a * 0.6, step(r, 0.05)), k * fd(180.0 / scale, fw));
}

void fragment() {
	// cor do vértice vem em sRGB (paletas do JSON): converte para linear
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float fw = length(fwidth(puv));
	float fade = clamp(1.0 - fw * 140.0, 0.0, 1.0);
	int m = mid;
	float edge = 1.0;
	bool shell = (lay & 512) != 0;
	if (shell) {
		// peça de roupa: cortada na borda (gola, cava, manga, barra) pela distância em CUSTOM0.a
		if (lt.a < 0.0) {
			discard;
		}
		edge = lt.a;
		c = pattern(lay & 31, puv, lb.r, c, pow(max(lt.rgb, vec3(0.0)), vec3(2.2)), fw);
	}
	// derivadas fora do if (o material é por triângulo e o if não é uniforme no quadradinho 2x2)
	float fwt = max(fwidth(lt.a), 1e-5);
	float fwb = max(fwidth(lb.a), 1e-5);
	if (mid == 8) {
		// corpo com roupa: pele, depois a peça de baixo e a de cima (ou o contrário se está
		// para dentro), cada uma cortada na sua borda por pixel
		bool tuck = (lay & 256) != 0;
		vec4 under = tuck ? lt : lb;
		vec4 over = tuck ? lb : lt;
		int mu = tuck ? (lay & 15) : ((lay >> 4) & 15);
		int mo = tuck ? ((lay >> 4) & 15) : (lay & 15);
		float wu = clamp(under.a / (tuck ? fwt : fwb) + 0.5, 0.0, 1.0);
		float wo = clamp(over.a / (tuck ? fwb : fwt) + 0.5, 0.0, 1.0);
		m = 0;
		c = mix(c, pow(max(under.rgb, vec3(0.0)), vec3(2.2)), wu);
		if (wu > 0.5) {
			m = mu;
			edge = under.a;
		}
		c = mix(c, pow(max(over.rgb, vec3(0.0)), vec3(2.2)), wo);
		if (wo > 0.5) {
			m = mo;
			edge = over.a;
		}
	}
	float rough;
	float spec;
	float h;
	float rim;
	surf(m, puv, fw, c, rough, spec, h, rim);
	if (m == 6) {
		METALLIC = 0.8;
	}
	if ((mid == 8 || shell) && (m == 1 || m == 2 || m == 7 || m == 13 || m == 14)) {
		// barra: dobra do tecido um pouco mais escura e levantada, com a linha da costura
		float hem = 1.0 - smoothstep(0.008, 0.0125, edge);
		float stitch = (1.0 - smoothstep(0.0006, 0.0014, abs(edge - 0.0115))) * fd(900.0, fw);
		c *= 1.0 - 0.1 * hem - 0.22 * stitch;
		h += hem * 0.6 - stitch * 0.5;
	}
#ifdef WEAR
	if (!FRONT_FACING) {
		// avesso da peça
		NORMAL = -NORMAL;
		c *= 0.5;
		rough = 0.95;
	}
#endif
	if (rim > 0.0) {
		RIM = rim;
		RIM_TINT = 0.8;
	}
	rough = mix(rough, 0.25, cv_wet * 0.5);
	// encharcado: tecido escurece e perde o fosco; pele e cabelo brilham; linha d'água suave
	float sw = soak * (1.0 - smoothstep(soak_h - 0.04, soak_h + 0.06, body_y));
	if (sw > 0.001) {
		bool cloth = m == 1 || m == 2 || m == 7 || m == 13 || m == 14;
		c *= mix(1.0, cloth ? 0.5 : (m == 4 ? 0.7 : 0.94), sw);
		rough = mix(rough, cloth ? 0.55 : 0.22, sw);
		spec = mix(spec, 0.6, sw);
	}
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	// Relevo pela derivada da tela. Na borda da silhueta (det perto de zero) e quando a pessoa fica
	// pequena na tela a conta degenera e a normal vira zero ou NaN: a luz estoura e o brilho da tela
	// espalha uma bola branca. Nesses casos fica a normal lisa da malha.
	vec3 nb = abs(det) * NORMAL - grad * 0.012;
	float l2 = dot(nb, nb);
	if (fade > 0.0 && l2 > 1e-24) {
		vec3 bn = nb * inversesqrt(l2);
		if (dot(bn, NORMAL) > 0.3) {
			NORMAL = normalize(mix(NORMAL, bn, fade));
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
