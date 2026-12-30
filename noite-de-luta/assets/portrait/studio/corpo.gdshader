shader_type canvas_item;
// Corpo do retrato: uma pessoa inteira fotografada, sem a cabeça. As medidas
// estão em alturas de cabeça a partir do queixo, a mesma régua do rosto.
uniform sampler2D body_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D bust_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D parts_map : filter_linear_mipmap, repeat_disable; // top, calção, pele
uniform sampler2D ink_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D print_map : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec4 view = vec4(-0.6, -0.8, 1.2, 1.2);   // canto e tamanho do quadro
uniform vec4 frame = vec4(448.0, 230.0, 270.0, 1.0); // queixo x, y, pixels por cabeça, espelho
uniform vec2 sheet = vec2(896.0, 1088.0);
uniform vec4 bust_box = vec4(0.0, 0.0, 1.0, 1.0); // em pixels da folha
uniform vec4 ink_box = vec4(0.0, 0.0, 1.0, 1.0);  // em alturas de cabeça
uniform bool has_ink = false;
uniform bool has_print = false;
uniform vec4 build = vec4(1.0, 1.0, 1.0, 1.0);    // pescoço, ombros, cintura, altura
uniform vec4 levels = vec4(0.5, 1.9, 0.4, 1.1);   // ombro, cós, meia largura do ombro, cotovelo
uniform vec2 drop = vec2(0.0);                    // caimento dos ombros e volume dos braços
uniform vec3 tint = vec3(0.7, 0.5, 0.4);
uniform vec3 pigment = vec3(0.7, 0.5, 0.4);
uniform vec3 garment = vec3(0.09);
uniform vec3 trim = vec3(0.7, 0.2, 0.2);
uniform vec3 thread = vec3(0.9);
uniform vec4 finish = vec4(0.0, 0.0, 0.0, 1.0);   // sardas, faixa do cós, listra, luz
uniform vec2 cloth_level = vec2(0.2);            // claridade média do top e do calção na foto
uniform vec4 jaw = vec4(0.0);                      // ângulo do maxilar (meia largura, altura), pescoço no topo da foto (centro, meia largura)
uniform vec3 jaw_left = vec3(0.19, 0.10, 2.0); // meia largura, altura e curvatura do arco
uniform vec3 jaw_right = vec3(0.19, 0.10, 2.0);
uniform vec4 cervical = vec4(0.5, 0.0, 0.0, 0.0); // definição, feminino, comprimento e azimute da luz
uniform float session = 0.0;
uniform vec2 head_turn = vec2(0.0);                // eixo do rosto relativo ao esterno
uniform float unit = 1.0;                         // escala do corpo na régua da cabeça
uniform float rise = 0.0;                         // quanto o corpo sobe para o trapézio ficar na altura real
uniform vec4 shadow = vec4(0.0, 0.05, 0.24, 0.13); // sombra do queixo: centro e raio

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// A mesma troca de melanina do rosto: a pele multiplica a luz, e o brilho da lâmpada continua branco.
vec3 repaint(vec3 c, vec3 source, vec3 goal) {
	vec3 gain = clamp(goal / max(source, vec3(0.03)), 0.12, 2.6);
	vec3 painted = c * gain;
	float shine = max(0.0, luma(c) - luma(source) * 1.04);
	painted += shine * max(vec3(0.0), 1.0 - gain) * 0.55;
	vec3 over = max(painted - 0.80, vec3(0.0));
	return clamp(min(painted, vec3(0.80)) + over / (1.0 + over * 4.0), 0.0, 1.0);
}

float bell(float x, float r) {
	float q = x / r;
	return exp(-q * q);
}

#include "res://assets/portrait/studio/revelacao.gdshaderinc"

void fragment() {
	vec2 p = view.xy + UV * view.zw;
	vec2 at = p;
	// Deformações suaves, só para um mesmo corpo não se repetir igual.
	at.y = at.y / build.w + rise;
	float ax = abs(at.x);
	float neck = (1.0 - smoothstep(0.02, 0.17, at.y)) * (1.0 - smoothstep(0.24, 0.50, ax));
	float upper = bell(at.y - levels.x - 0.25, 0.62) * smoothstep(0.12, 0.5, ax);
	float middle = bell(at.y - mix(levels.x, levels.y, 0.82), 0.60);
	at.y -= drop.x * smoothstep(0.16, levels.z, ax) * (1.0 - smoothstep(levels.x + 0.5, levels.x + 1.1, at.y));
	// O braço engrossa em volta do próprio eixo, por fora do peito.
	at.x -= sign(at.x) * drop.y * smoothstep(levels.z * 0.92, levels.z * 1.35, ax) * bell(at.y - mix(levels.x, levels.w, 0.55), 0.5);
	at.x /= mix(1.0, build.x, neck) * mix(1.0, build.y, upper) * mix(1.0, build.z, middle);
	float hide = 1.0;
	float fill_neck = 0.0;
	float span = clamp(jaw.w * build.x, 0.135, 0.24) * mix(1.024, 0.970, cervical.y);
	vec3 arc = p.x < 0.0 ? jaw_left : jaw_right;
	if (jaw.x > 0.0 && p.y < 0.26) {
		// Da mandíbula ao trapézio a nuca afunila e volta a abrir.
		// O centro da base é o esterno e a largura decorre do porte.
		float root = 0.018 * cervical.z + 0.008 * cervical.y
			+ (head_turn.x * 0.054 + head_turn.y * 0.065) * sign(p.x);
		// A espessura se mantém entre as orelhas e a laringe.
		// Um giro encurta o tendão oposto e deixa o mesmo lado mais aberto.
		float pivot = head_turn.x * sign(p.x);
		float waist = bell(p.y - root + 0.021, 0.092);
		float width = span * (1.004 - 0.060 * waist - 0.16*pivot*waist);
		width = mix(min(arc.x * 0.99, width * 0.976), width, smoothstep(-arc.y, 0.043, p.y));
		float flare = max(0.0, p.y - root + 0.009);
		// A abertura é quase vertical junto à mandíbula. No trapézio,
		// a inclinação se aproxima da silhueta da foto sem criar bicos.
		float room = width + flare * flare / (0.030 + 0.40 * flare);
		// Ombro alto e largo: a borda desce em curva até o deltoide, sem degrau reto.
		room += 0.62 * smoothstep(0.085, 0.245, p.y);
		at.x = mix(p.x * jaw.w / max(width, 0.07) + jaw.z, at.x, smoothstep(0.0, 0.15, p.y));
		// Quando a foto começa no ombro, o tecido de baixo completa
		// o trapézio, mas sem repetir a textura do outro queixo.
		// Repetir a fotografia invertida logo abaixo do queixo também
		// duplicava a alça do top e a tatuagem de quem tinha ombros altos.
		// O preenchimento fica limitado ao mesmo arco nos dois sentidos.
		at.y = max(at.y, -0.012);
		float soft_edge = 0.006 + 0.011 * smoothstep(0.0, 0.14, p.y);
		hide = smoothstep(jaw.y - 0.03, jaw.y + 0.02, p.y);
		hide *= 1.0 - smoothstep(room - soft_edge, room + soft_edge, ax) * (1.0 - smoothstep(0.20, 0.26, p.y));
		// Completar a borda até o trapézio também quando o busto da
		// fotografia é mais estreito que a inserção gerada pela ficha.
		// Só a coluna do pescoço: o trapézio é o da foto, sem abas pintadas.
		float column = min(room, width + 0.35 * flare * flare / (0.096 + 0.166 * flare));
		fill_neck = 1.0 - smoothstep(column - 0.006, column + 0.014, ax);
		fill_neck *= 1.0 - smoothstep(0.057, 0.116, p.y);
	}
	vec2 px = frame.xy + vec2(at.x * frame.w, at.y) * frame.z;
	vec2 uv = px / sheet;
	vec4 c = texture(body_map, uv);
	vec4 wide = textureLod(body_map, uv, 4.5);
	float footprint = max(fwidth(p.x), fwidth(p.y));
	vec2 q = (px - bust_box.xy) / bust_box.zw;
	if (all(greaterThan(q, vec2(0.0))) && all(lessThan(q, vec2(1.0)))) {
		vec2 edge = smoothstep(vec2(0.0), vec2(0.05, 0.02), q) * smoothstep(vec2(0.0), vec2(0.05, 0.12), 1.0 - q);
		c = mix(c, texture(bust_map, q), edge.x * edge.y);
		wide = mix(wide, textureLod(bust_map, q, 4.5), edge.x * edge.y);
		// Corrige rebarbas do recorte na curva entre o trapézio e o ombro.
		// A transição mantém a resolução da textura da pele e do tecido.
		if (p.y < 0.245 && ax > 0.13 && ax < 0.50) {
			float outline = smoothstep(0.24, 0.76, textureLod(bust_map, q, 2.85).a);
			c.a = mix(c.a, outline, edge.x * edge.y * 0.82);
		}
	}
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		c.a = 0.0;
	}
	vec3 parts = texture(parts_map, uv).rgb;
	// Continuidade da alça sobre o ombro: o recorte da foto é mais
	// detalhado que a máscara de cor e pode deixar a borda sem tecido.
	if (cervical.y > 0.5 && p.y < 0.24 && ax > 0.16 && ax < 0.52) {
		float strap = textureLod(parts_map, uv + vec2(0.0, 0.041 * frame.z / sheet.y), 1.4).r;
		float seam = (1.0 - smoothstep(0.13, 0.23, p.y)) * smoothstep(0.16, 0.24, ax);
		parts.r = max(parts.r, smoothstep(0.17, 0.83, strap) * seam);
	}
	float cloth = clamp(parts.r + parts.g, 0.0, 1.0);
	float y = luma(c.rgb);
	// O corpo pode estar espelhado e trazer a sombra do outro lado.
	// Tire a luz larga do doador só onde há pele contínua. A clavícula,
	// os tendões e a tinta não podem sair junto.
	float base = max(0.035, luma(tint));
	float neck_mask = 1.0 - smoothstep(0.26, 0.69, p.y);
	float weight = smoothstep(0.69, 0.99, wide.a) * smoothstep(0.45, 0.98, parts.b);
	float remove = clamp(base / max(0.04, luma(wide.rgb)), 0.70, 2.1);
	float flatten = mix(1.0, remove, (0.10 + 0.42 * neck_mask) * weight);
	vec3 skin = repaint(c.rgb * flatten, tint, pigment);
	// O corpo e o rosto são de pessoas diferentes: aproximar o matiz.
	// Sombra puxa para o tom do atleta, luz abre para um branco morno.
	float sy = luma(skin);
	float py = max(0.02, luma(pigment));
	// Luz de estúdio macia: a foto do banco tem sombra e brilho duros demais.
	float soft = py * pow(max(sy, 0.004) / py, 1.02);
	// Osso e suor não chegam a branco: brilho forte ali parece plástico.
	float peak = py * 1.18;
	soft = soft > peak ? peak + (soft - peak) * 0.60 : soft;
	skin *= soft / max(0.004, sy);
	sy = soft;
	vec3 ramp = sy < py ? pigment * sy / py : mix(pigment, vec3(1.0, 0.955, 0.915), (sy - py) / max(0.02, 0.96 - py));
	skin = mix(skin, ramp, 0.34);
	// Refaça a transição até a clavícula antes da tinta.
	if (jaw.x > 0.0 && p.y < 0.40 && ax < 0.42) {
		// Os dois feixes do esternocleidomastoideo saem de trás da
		// mandíbula e se separam na clavícula. A pele preserva o relevo
		// da foto fora da região que precisava cobrir o queixo antigo.
		float length_y = 0.232 + 0.014 * cervical.y + 0.031 * cervical.z - 0.17 * rise;
		float v = p.y / length_y;
		float tx = ax / span;
		float center = 1.0 - smoothstep(0.90, 1.54, tx);
		float key_side = smoothstep(-0.48, 0.48, p.x / span);
		float lean = 0.72 + 0.82 * cervical.x;
		float roll = smoothstep(0.04, 1.08, tx);
		// A garganta segue o queixo, mas a inserção do músculo junto
		// à clavícula é fixa. O feixe oposto fica tenso na rotação.
		float turn = head_turn.x * sign(p.x);
		float throat = (p.x - head_turn.x * span * 0.58 * (1.0 - v)) / span;
		float tendon = tx - (0.84 - 0.66 * v - 0.09 * v * (1.0 - v))
			- turn * (0.45 - 0.56 * v);
		float tension = 1.0 - 1.78 * turn;
		float sternum = bell(tendon + 0.035, 0.15) - 0.75 * bell(tendon - 0.135, 0.19);
		float collar = bell(tendon - 0.34 * v, 0.22) - bell(tendon - 0.34 * v - 0.21, 0.19);
		float muscle = tension * (0.143 * sternum + 0.076 * collar) * bell(v - 0.52, 0.49);
		float notch = bell(tx, 0.225) * bell(v - 1.0, 0.111);
		float central = v - 0.455 + 0.25 * abs(throat) + head_turn.y * throat;
		float larynx = (bell(central, 0.082) - 0.69 * bell(central - 0.133, 0.11)) * bell(throat, 0.205);
		// O esterno encontra a curva dupla das clavículas.
		float bone_y = v - 1.04 + 0.153 * tx + 0.034 * sin(4.8 * tx + 0.32 * frame.w);
		float bone = (bell(bone_y, 0.102) - 0.6 * bell(bone_y - 0.13, 0.088)) * smoothstep(0.13, 0.4, tx);
		float volume = 0.987 - 0.186 * roll - 0.036 * key_side;
		volume += 0.071 * bell(tx - 0.69, 0.36) * (1.0 - key_side);
		float band = (1.0 - smoothstep(-0.016, 0.350, p.y)) * (1.0 - smoothstep(0.94, 1.86, tx));
		float fill = max(0.80 * fill_neck, 0.72 * band);
		// O recorte de alguns bustos traz uma segunda curva de queixo
		// na garganta. Recupere a pele até a inserção dos músculos.
		fill = max(fill, (1.0 - smoothstep(0.67, 1.28, tx)) * (1.0 - smoothstep(0.45, 1.01, v)));
		// Em corpos sem pescoço visível a dobra no topo da foto
		// não deve reaparecer invertida acima da clavícula.
		if (rise < 0.0) {
			fill = max(fill, 0.95 * center * (1.0 - smoothstep(0.105, 0.264, p.y)));
		}
		skin = mix(skin, pigment * volume, fill);
		// Dois planos oblíquos sob o ângulo do maxilar, com a luz
		// do mesmo lado do rosto. A fossa termina na curva da clavícula.
		float key = clamp(.57 + .43*sign(p.x)*(.57*cervical.w-1.),.05,1.);
		float side_plane = bell(tendon-.212,.247)*bell(v-.37,.44);
		float hollow = bell(tendon-.46,.228)*bell(v-.727,.22);
		float windpipe = bell(abs(throat)-.228,.10)*bell(v-.635,.24);
		float relief = muscle*(.64+.48*key) + mix(.137,.051,cervical.y) * larynx;
		relief += .126*bone - .193*notch - .091*hollow - .057*windpipe;
		relief -= (.063+.078*(1.-key))*side_plane;
		skin *= 1.0 + center * lean * relief;
		// Reflexo ao longo do tendão no lado da fonte, absorção
		// avermelhada na dobra que acompanha a cartilagem.
		float sheen = bell(tendon + 0.048, 0.087) * bell(v - 0.52, 0.36);
		skin += (1.0 - skin) * vec3(0.069, 0.060, 0.053) * sheen * (1.0 - 0.61 * key_side);
		skin *= 1.0 - vec3(0.013, 0.040, 0.047) * bell(central - 0.13, 0.069) * bell(throat, 0.28);
		// Luz de recorte na borda externa do tendão. O painel esquerdo
		// é quente e a luz de preenchimento à direita é mais fria.
		vec3 rim_neck = mix(vec3(0.077, 0.070, 0.054), vec3(0.078, 0.093, 0.115), key_side);
		skin += (1.0 - skin) * rim_neck * bell(tx - 0.956, 0.147) * bell(v - 0.112, 0.428);
		sy = luma(skin);
	}
	// O busto do banco tem menos resolução que a cabeça. Use o mesmo
	// tamanho de poro que nela, sem tocar na roupa nem nos contornos.
	float grain = pores(vec2(at.x, p.y) + frame.xy * 0.05, footprint);
	float dark = 1.0 - smoothstep(0.25, 0.55, py);
	float mottling = capillaries(vec2(at.x, p.y) + frame.xy * 0.05, footprint);
	skin += (grain * 0.026 + mottling * vec3(0.029, -0.010, -0.014)) * smoothstep(0.06, 0.26, sy);
	// Recupera o relevo da foto do busto depois da troca de pigmento.
	// O reforço termina antes da borda da pele e do tecido.
	float contour = clamp(y / max(0.08, luma(wide.rgb)) - 1.0, -0.35, 0.30);
	skin *= 1.0 + 0.23 * contour * weight * (1.0 - smoothstep(0.13, 0.5, cloth)) * smoothstep(0.13, 0.34, p.y);
	skin += vec3(0.022, 0.022, 0.024) * (1.0 - smoothstep(0.05, 0.40, sy)) * (0.68 + dark);
	if (has_ink) {
		// A folha de tatuagens segue o corpo antes do espelho: letra não inverte.
		vec2 k = (vec2(at.x * frame.w, at.y) - ink_box.xy) / ink_box.zw;
		if (all(greaterThan(k, vec2(0.0))) && all(lessThan(k, vec2(1.0)))) {
			vec3 ink = texture(ink_map, k).rgb;
			skin *= mix(vec3(1.0), ink, parts.b);
		}
	}
	// O tecido guarda dobras e brilho da foto e recebe a cor do uniforme.
	// O preto da foto quase não tem dobra: somar uma base evita virar cetim.
	float level = mix(cloth_level.x, cloth_level.y, step(parts.r, parts.g));
	float fold = clamp((y + 0.11) / (level + 0.11), 0.36, 1.62);
	vec3 dye = garment * (0.46 + 0.50 * fold) + vec3(0.020 * fold);
	float below = at.y - levels.y;
	float trunks = smoothstep(0.3, 0.7, parts.g) * step(-0.12, below);
	if (trunks > 0.0) {
		if (has_print) {
			vec4 art = texture(print_map, vec2(at.x * 0.8 + 0.5, below * 0.8));
			dye = mix(dye, thread * (0.4 + 0.5 * fold), art.r * 0.75 * trunks);
		}
		// A faixa acompanha a borda de cima do calção, reta ou caída na barriga.
		float above = texture(parts_map, uv - vec2(0.0, 0.088 * frame.z / sheet.y)).g;
		float band = (1.0 - smoothstep(0.35, 0.65, above)) * step(below, 0.42) * finish.y * trunks;
		dye = mix(dye, trim * (0.46 + 0.50 * fold), band);
	}
	vec3 color = mix(skin, clamp(dye, 0.0, 1.0), cloth);
	// O queixo faz sombra na garganta e as duas tiras recortam a borda.
	if (jaw.x > 0.0) {
		float cut = p.y + arc.y * pow(clamp(ax / arc.x, 0.0, 1.0), arc.z);
		color *= 1.0 - vec3(0.20, 0.24, 0.25) * (1.0 - smoothstep(0.004, 0.060, cut));
		vec3 lit = neck_light(color, p * unit, span * unit, py);
		color = mix(lit, color, cloth * 0.75);
	} else if (jaw.x == 0.0) {
		vec2 d = (p - shadow.xy - vec2(0.041, 0.019)) / shadow.zw;
		color *= 1.0 - 0.255 * exp(-dot(d, d));
	}
	// Peito quase tão claro quanto o rosto, com a queda só no pé do quadro.
	float edge = smoothstep(0.22, 0.55, abs(p.x));
	float clavicle = bell(p.y - 0.25 + 0.084 * edge, 0.080);
	float key = 1.0 + 0.055 * clavicle - 0.10 * smoothstep(0.38, 0.72, ax);
	vec3 rim = vec3(0.30, 0.29, 0.28);
	if (jaw.x > 0.0) {
		color *= finish.w * mix(1.0, key, 1.0 - cloth * 0.55);
	} else {
		float side_light = smoothstep(-0.114, 0.209, p.x);
		float fall = mix(1.0, 0.84, smoothstep(0.09, 0.53, p.y));
		rim = mix(vec3(0.072, 0.067, 0.059), vec3(0.141, 0.172, 0.218), side_light);
		color *= finish.w * mix(1.0, mix(1.014, 0.827, side_light) + clavicle * (0.068 + 0.098 * edge), 1.0 - cloth * 0.55);
		color += rim * edge * (0.28 + 0.72 * clavicle) * neck_mask * (1.0 - color);
		color *= mix(fall, 0.94, cloth);
	}
	// Largura relativa ao porte. O feixe da lâmpada acompanha a
	// linha do trapézio, mesmo quando o busto está espelhado.
	float glow = 0.0;
	if (p.y < 0.51 && ax > 0.10) {
		vec2 direction = vec2(sign(p.x) * frame.w, -0.86) * frame.z / sheet;
		float penumbra = 1.0 - textureLod(body_map, uv + direction * 0.032, 2.7).a;
		float rimlight = 1.0 - textureLod(body_map, uv + direction * 0.012, 1.4).a;
		glow = (0.44 * penumbra + 0.48 * rimlight) * smoothstep(0.12, 0.216, ax);
		glow *= 1.0 - smoothstep(0.287, 0.51, p.y);
	}
	if (session == 0.0) {
		color += (1.0 - color) * rim * glow * 1.4;
	} else {
		float axis = p.x / mix(span, 0.50, smoothstep(0.0, 0.34, p.y));
		color = session_light(color, axis, session, glow);
	}
	COLOR = vec4(mix(develop(color), color, 0.6 * cloth), max(c.a, fill_neck) * hide);
}
