shader_type canvas_item;
// Recorte fotográfico por pontos anatômicos. Uma passagem por tamanho
// solicitado. O resultado é armazenado, não há shader de geração na lista.
uniform sampler2D sheet_a : filter_linear, repeat_disable;
uniform sampler2D sheet_b : filter_linear, repeat_disable;
uniform vec4 base;
uniform vec4 crown;
uniform vec4 hair_cut;
uniform vec3 tint_hair;
uniform vec4 orbit;
uniform vec4 alar;
uniform vec4 lips;
uniform vec3 profile;
uniform vec4 bounds;
uniform vec4 landmarks;
uniform vec4 skull;
uniform vec4 build;
uniform vec4 gaze;
uniform vec4 features;
uniform vec4 light;
uniform vec3 tint_base;
uniform vec3 tint_eyes;
uniform vec3 tint_nose;
uniform vec3 tint_lips;
uniform vec3 pigment;
uniform vec3 hair;
uniform vec3 iris;
uniform vec3 healing;

vec4 layer(vec2 xy, float page) {
	vec2 uv = xy / 1254.0;
	return page > 0.5 ? texture(sheet_b, uv) : texture(sheet_a, uv);
}

float ramp(float y, float a, float b) {
	return clamp((y - a) / (b - a), 0.0, 1.0);
}

float oval(vec2 p, vec2 radius, float core) {
	return 1.0 - smoothstep(core, 1.0, length(p / radius));
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Preserva o branco dos olhos e as altas luzes. A amostra de referência
// é a média das maçãs do rosto na prancha original, antes de qualquer ajuste.
vec3 match_skin(vec3 c, vec3 ref) {
	float tone = luma(c);
	float pivot = luma(ref);
	float level = clamp(min(tone / pivot, (1.0 - tone) / (1.0 - pivot)), 0.0, 1.0);
	return clamp(c + (tint_base - ref) * level, 0.0, 1.0);
}

void fragment() {
	float y = UV.y;
	float x = UV.x - 0.5;
	float side = x < 0.0 ? -1.0 : 1.0;
	float ax = abs(x);
	float eyes = landmarks.x;
	float nose = landmarks.y;
	float mouth = landmarks.z;
	float chin = landmarks.w;
	// Larguras locais e transição para o pescoço. A orelha se projeta
	// sem alargar a órbita, e o trapézio varia separado da mandíbula.
	float jaw = oval(vec2(0.0, y - mouth - 0.04), vec2(1.0, 0.16), 0.2);
	float zygoma = oval(vec2(0.0, y - nose + 0.03), vec2(1.0, 0.125), 0.1);
	float ear = smoothstep(0.18, 0.285, ax) * zygoma;
	float neck = smoothstep(chin - 0.04, chin + 0.058, y);
	float shoulder = smoothstep(chin + 0.04, 0.95, y);
	float width = 1.0 + 0.088 * skull.x + 0.095 * skull.y * jaw + 0.047 * skull.z * zygoma + 0.104 * skull.w * ear;
	width = mix(width, 1.0 + 0.125 * build.x, neck);
	width = mix(width, 1.14 + 0.05 * build.y, shoulder);
	float dx = x / width;
	dx += build.w * 0.012 * jaw;
	float dy = y + build.z * 0.07 * shoulder * ax;
	// Alinha o topo do crânio, as pupilas, a columela, a linha dos lábios,
	// o queixo e a gola sem achatar a testa ou cortar o cabelo.
	float sy = mix(bounds.x, base.y, ramp(dy, 0.026, eyes));
	sy += (profile.x - base.y) * ramp(dy, eyes, nose);
	sy += (profile.y - profile.x) * ramp(dy, nose, mouth);
	sy += (profile.z - profile.y) * ramp(dy, mouth, chin);
	sy += (bounds.y - profile.z) * ramp(dy, chin, 1.0);
	float sx = base.x + dx * 418.0;
	vec4 original = layer(vec2(clamp(sx, bounds.z, bounds.w), sy), base.w);
	vec3 c = original.rgb;
	float alpha = original.a;
	// Encaixa o corte nas têmporas, acima das sobrancelhas. Manter
	// a espessura original dos fios onde as fontes têm larguras diferentes.
	float top = 1.0 - smoothstep(0.229, 0.301, y);
	float hair_y = sy;
	if (top > 0.0) {
		float ratio = dx < 0.0 ? hair_cut.z : hair_cut.w;
		ratio = mix(1.0, ratio, 0.85 + 0.15 * smoothstep(0.1, 0.22, y));
		float hair_x = dx * 418.0 * ratio;
		hair_y = mix(hair_cut.x, crown.y - 47.0, ramp(y, 0.026, 0.258));
		hair_y += 47.0 * ramp(y, 0.258, eyes);
		if (abs(hair_x) < 176.0) {
			vec4 strand = layer(vec2(crown.x + hair_x, hair_y), crown.w);
			c = mix(c, match_skin(strand.rgb, tint_hair), top);
			alpha = mix(alpha, strand.a, top);
		} else {
			alpha *= 1.0 - top;
		}
	}
	alpha *= smoothstep(0.022, 0.033, y);
	// Olhos em par. A distância entre as pupilas e a abertura das
	// pálpebras variam sem duplicar as sobrancelhas.
	vec2 e = vec2(dx - side * (base.z / 418.0 + 0.009 * gaze.z), y - eyes);
	e.y += side * 0.0018 * build.w - gaze.w * 0.11 * side * e.x;
	float eye_mask = oval(e + vec2(0.0, -0.002), vec2(0.091, 0.055), 0.61);
	if (eye_mask > 0.0) {
		vec2 local = e * vec2(418.0 / (1.0 + 0.096 * gaze.x), 418.0 / (1.0 + 0.12 * gaze.y));
		vec2 pupil = orbit.xy + vec2(side * orbit.z, 0.0);
		vec3 brow = match_skin(layer(pupil + local, orbit.w).rgb, tint_eyes);
		float ring = oval(local, vec2(7.7, 6.2), 0.76) * smoothstep(2.0, 4.3, length(local));
		brow = mix(brow, iris * 0.68 + vec3(luma(brow) * 0.36), ring * 0.46);
		c = mix(c, brow, eye_mask);
	}
	// Nariz independente da largura do rosto. O recorte termina antes
	// do bigode do doador e suaviza para cima, na ponte nasal.
	vec2 n = vec2(dx, y - nose);
	n.x += 0.006 * build.w * smoothstep(eyes, nose, y);
	float nostril = oval(n + vec2(0.0, 0.027), vec2(0.107, 0.078), 0.65);
	nostril *= 1.0 - smoothstep(0.011, 0.037, n.y);
	if (nostril > 0.0) {
		vec2 local = n * vec2(418.0 / (1.0 + 0.15 * features.x), 418.0 / (1.0 + 0.09 * features.y));
		vec3 bridge = layer(alar.xy + local, alar.w).rgb;
		c = mix(c, match_skin(bridge, tint_nose), nostril);
	}
	vec2 p = vec2(dx, y - mouth + 0.003 * build.w * side * smoothstep(0.0, 0.08, ax));
	float pout = oval(p, vec2(0.136, 0.06), 0.62);
	if (pout > 0.0) {
		vec2 local = p * vec2(418.0 / (1.0 + 0.106 * features.z), 418.0 / (1.0 + 0.143 * features.w));
		vec3 lip = layer(lips.xy + local, lips.w).rgb;
		c = mix(c, match_skin(lip, tint_lips), pout);
	}
	// A mesma pigmentação alcança orelhas, pescoço e ombros. A camisa
	// grafite fica neutra e os fios não recebem a tinta da pele.
	float lum = luma(c);
	float scalp = hair_cut.y > 0.0 ? 1.0 - smoothstep(hair_cut.y - 12.0, hair_cut.y + 12.0, hair_y - ax * 61.0) : 0.0;
	scalp *= 1.0 - smoothstep(0.204, 0.296, y);
	scalp *= 1.0 - smoothstep(0.32, 0.63, lum);
	float skin = smoothstep(0.025, 0.14, c.r - c.b) * (1.0 - scalp);
	skin *= 1.0 - 0.65 * smoothstep(0.8, 0.97, lum);
	float pigment_weight = min(lum / luma(tint_base), (1.0 - lum) / (1.0 - luma(tint_base)));
	c += (pigment - tint_base) * skin * clamp(pigment_weight, 0.0, 1.0);
	c = mix(c, hair * (0.24 + lum) + vec3(0.48 * lum), scalp * 0.45);
	c += vec3(0.11) * light.w * scalp;
	// Recuperação da lesão registrada na carreira. Mesmo lado e três
	// estágios de cicatrização da versão desenhada.
	if (healing.x > 0.0) {
		float k = (4.0 - healing.y) / 3.0;
		vec2 ep = vec2(dx - healing.z * 0.104, y - eyes);
		if (healing.x == 1.0) {
			ep.y += 0.044 + ep.x * healing.z * 0.35;
			k *= oval(ep, vec2(0.022, 0.006), 0.14);
		} else if (healing.x == 2.0) {
			k *= oval(n + vec2(0.0, 0.025), vec2(0.052, 0.068), 0.0);
		} else {
			k *= oval(ep - vec2(0.0, 0.033), vec2(0.091, 0.053), 0.04);
		}
		c *= vec3(1.0) - k * vec3(0.19, 0.37, 0.27);
	}
	float shape = 1.0 + light.x * x - 0.19 * smoothstep(chin, 1.0, y);
	shape += 0.038 * light.y * zygoma * (1.0 - smoothstep(0.15, 0.24, ax));
	c = (c - 0.35) * (1.015 + light.z * 0.084) + 0.35;
	COLOR = vec4(clamp(c * shape, 0.0, 1.0), alpha);
}
