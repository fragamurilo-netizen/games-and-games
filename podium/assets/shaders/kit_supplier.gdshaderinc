// Fornecedores fictícios de material esportivo. Os três símbolos são
// desenhados aqui em coordenadas locais da peça, inclusive no avesso.
uniform int supplier = 0;
uniform sampler2D sponsor_png : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sponsor_ratio = 0.0;

// Inscreve a arte na área de aplicação, sem esticar nem colorir a estampa.
vec4 local_print(sampler2D tex, float ratio, vec2 p, vec2 box) {
	float h = min(box.y, box.x / ratio);
	vec2 uv = 0.5 + p / vec2(h * ratio, -h);
	if (any(greaterThan(abs(uv - 0.5), vec2(0.5)))) {
		return vec4(0.0);
	}
	return texture(tex, uv);
}
uniform ivec4 brand_l = ivec4(-1);
uniform ivec4 brand_r = ivec4(-1);

// Campo de distância dos bordados: semente vazada, pipa bipartida e hélice.
float badge(vec2 q, float aa) {
	float line;
	if (supplier == 1) {
		q.x -= q.y * 0.42;
		float shell = length(q * vec2(0.96, 1.0)) - 0.91;
		float hole = length((q - vec2(-0.12, 0.07)) * vec2(1.0, 1.15)) - 0.55;
		float pod = length((q - vec2(0.08, -0.05)) * vec2(1.1, 1.0)) - 0.27;
		line = min(max(shell, -hole), pod);
	} else if (supplier == 2) {
		q.x -= q.y * 0.15;
		float kite = abs(q.x) * 0.79 + abs(q.y) * 0.89 - 0.86;
		float cut = min(abs(q.y - 0.38 * q.x), abs(q.x + 0.32 * q.y + 0.12));
		line = max(kite, 0.075 - cut);
	} else {
		vec2 p = q * (q.y > 0.0 ? 1.0 : -1.0);
		float blade = length((p - vec2(-0.18, 0.12)) * vec2(0.92, 1.18)) - 0.83;
		float cut = length((p - vec2(0.56, -0.17)) * vec2(0.84, 1.32)) - 0.76;
		line = max(max(blade, -cut), 0.072 - p.y);
	}
	return 1.0 - smoothstep(-aa, aa, line);
}

// Nome com seis letras do atlas do jogo. Mantém o espaçamento mesmo quando
// uma dobra passa pelo letreiro e atenua o detalhe abaixo de dois pixels.
float supplier_name(vec2 p, vec2 half_size, float pixel) {
	vec2 q = p / half_size;
	q.x -= q.y * (supplier == 2 ? 0.049 : 0.024);
	if (abs(q.x) >= 1.0 || abs(q.y) >= 1.0) {
		return 0.0;
	}
	float at = 3.0 * (q.x + 1.0);
	int i = clamp(int(at), 0, 5);
	int letter = i < 3 ? brand_l[i] : brand_r[i - 3];
	vec2 uv = vec2(fract(at), 0.5 + 0.5 * q.y);
	return glyph(letter, uv) * (1.0 - smoothstep(0.24, 0.91, pixel / half_size.y));
}

vec3 brand_ink(vec3 panel) {
	return dot(panel, vec3(0.30, 0.59, 0.11)) > 0.30 ? vec3(0.008, 0.016, 0.035) : vec3(0.96);
}

vec3 supplier_print(vec3 c, bool bottom, bool skirt, float pixel, inout float height, inout float ink) {
	if (supplier == 0 || c0.z > 0.48 || pixel > 0.014) {
		return c;
	}
	bool front = c0.y > 0.0;
	bool sponsor = design == CUT_FOOTBALL || design == CUT_KEEPER || design == CUT_VOLLEYBALL || design == CUT_HOCKEY;
	float x = c0.x * 0.19;
	float y = c1.z * torso_m;
	float mask = 0.0;
	vec3 color = brand_ink(top_col);
	float raised = 0.00042;
	if (bottom) {
		if (!front || skirt || design == CUT_GI || design == CUT_GYM || design == CUT_RIDING || design == CUT_STAFF || bot_leg < 0.17) {
			return c;
		}
		// Selo na perna oposta à numeração. No traje de banho, fica
		// na lateral oposta à sigla do país, logo abaixo do cós.
		bool trunks = top_on < 0.5;
		float h = trunks ? (bot_waist - c1.z) * torso_m : (bot_leg - c1.y) * limbs_m;
		float side = (design == CUT_WRESTLING || design == CUT_WEIGHT || design == CUT_AQUATIC || design == CUT_SPRINT) ? 0.060 : 0.087;
		vec2 p = vec2(x - (trunks ? -0.055 : side), h - (trunks ? 0.047 : 0.064));
		if (sponsor_ratio > 0.0) {
			vec4 art = local_print(sponsor_png, sponsor_ratio, p, vec2(0.051, 0.029));
			color = art.rgb;
			mask = art.a;
		} else if (length(p) < 0.032) {
			mask = badge(p / 0.016, pixel / 0.016);
			color = brand_ink(bot_col);
		}
	} else if (bib > 0.5 && abs(y - 0.52 * torso_m - 0.0635) < 0.011) {
		// Cota da prova impressa na faixa do número, nos dois lados.
		vec2 p = vec2(x * (front ? 1.0 : -1.0), y - 0.52 * torso_m - 0.0635);
		if (sponsor_ratio > 0.0) {
			vec4 art = local_print(sponsor_png, sponsor_ratio, p, vec2(0.090, 0.019));
			color = art.rgb;
			mask = art.a;
		} else {
			mask = supplier_name(p, vec2(0.045, 0.010), pixel);
			color = brand_ink(trim_col);
		}
		raised = 0.0;
	} else if (front) {
		bool compact = design == CUT_WEIGHT || design == CUT_WRESTLING || design == CUT_AQUATIC || design == CUT_POLO;
		float ox = design == CUT_GI ? 0.115 : (compact ? 0.103 : 0.073);
		if (design == CUT_WRESTLING) {
			ox = 0.075;
		}
		float oy = design == CUT_GI ? 0.755 : (compact ? 0.772 : 0.835);
		if (design == CUT_SPRINT || bib > 0.5) {
			oy = 0.857;
		}
		vec2 p = vec2(x + ox, y - oy * torso_m);
		if (sponsor_ratio > 0.0 && !sponsor && bib < 0.5) {
			vec4 art = local_print(sponsor_png, sponsor_ratio, p, vec2(compact ? 0.049 : 0.063, 0.030));
			color = art.rgb;
			mask = art.a;
		} else if (length(p) < 0.039) {
			// Bordado no peito direito. No quimono, recua para
			// deixar espaço para a lapela que cruza na frente.
			float r = sponsor || bib > 0.5 ? 0.017 : (compact ? 0.015 : 0.0135);
			vec2 uv = (p - vec2(0.0, r < 0.015 ? 0.008 : 0.0)) / r;
			mask = badge(uv, pixel / r);
			color = brand_ink(c);
			if (r < 0.015) {
				mask = max(mask, supplier_name(p + vec2(0.0, 0.012), vec2(0.029, 0.006), pixel));
			}
			if (top_pattern == 6 || top_pattern == 7) {
				// Sobre listras contrastantes o bordado vem num aplique próprio.
				float edge = max(abs(p.x) - 0.031, abs(p.y) - 0.017);
				float patch = 1.0 - smoothstep(0.002 - pixel, 0.002 + pixel, edge);
				c = mix(c, top_col, patch * 0.96);
				color = brand_ink(top_col);
				height += 0.00077 * patch;
			}
			raised = 0.00125;
			color *= 0.97 + 0.085 * cos(dot(p, vec2(2750.0, 840.0))) * (1.0 - smoothstep(0.00074, 0.0015, pixel));
		} else if (sponsor) {
			// Área de patrocínio separada do número de jogo e do brasão.
			vec2 q = vec2(x, y - 0.474 * torso_m);
			if (top_pattern == 3 || top_pattern == 5) {
				// Reserva uma janela de tecido sobre faixas diagonais e verticais.
				float zone = max(abs(q.x) - 0.087, abs(q.y) - 0.023);
				c = mix(c, top_col, 1.0 - smoothstep(-pixel, 0.002 + pixel, zone));
			} else if (design == CUT_VOLLEYBALL) {
				color = brand_ink(c);
			}
			if (sponsor_ratio > 0.0) {
				vec4 art = local_print(sponsor_png, sponsor_ratio, q, vec2(0.166, 0.043));
				color = art.rgb;
				mask = art.a;
			} else {
				mask = supplier_name(q, vec2(0.080, 0.0215), pixel);
			}
		}
	}
	height += raised * mask;
	ink = max(ink, mask);
	return mix(c, color, mask);
}
