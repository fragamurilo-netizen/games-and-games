shader_type spatial;
// Mechas de cabelo, sobrancelha, cílio e barba (scripts/reality/view/avatar_groom.gd). Cada fita traz
// dezenas de fios do atlas assets/reality/fios/fios.png: R = tom do fio, G = lado, B = fundura, A = cobertura.
// COLOR = cor da mecha + oclusão no alfa; UV2 = atlas; TANGENT = direção do fio;
// CUSTOM0 = (sorteio, ao longo da raiz à ponta, meia largura em metros, 0 cabelo / 0,25 crespo / 1 pelo do rosto / 2 cílio).
render_mode blend_mix, depth_draw_opaque, cull_disabled, alpha_to_coverage;

// Mesma ordem de reality_body: molhado pela água, altura da água e espuma.
instance uniform float soak : instance_index(0) = 0.0;
instance uniform float soak_h : instance_index(1) = 0.0;

uniform sampler2D fios : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.36;

varying vec4 info;
varying float thin;
varying float body_y;
varying vec3 v_dir;
varying vec3 v_tint;
varying float v_shine;
varying vec2 v_gloss;      // aspereza do fio, água
varying float v_occ;       // o fundo da mecha e a raiz não brilham

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

#include "res://assets/shaders/reality_rosto.gdshaderinc"

void vertex() {
	info = CUSTOM0;
	if (info.w > 0.5) {
		rosto_fio(VERTEX, NORMAL, TANGENT, CUSTOM1.xyz, CUSTOM2, UV.x);
	}
	thin = 1.0;
	if (info.w > 0.5) {
		// Fio mais fino que o pixel engorda até caber e perde força na mesma medida: não pisca nem some.
		float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float px = dist / (abs(PROJECTION_MATRIX[1][1]) * max(VIEWPORT_SIZE.y, 1.0));
		float want = px * 0.75;
		float half_w = max(info.z, 0.00002);
		if (half_w < want) {
			vec3 side = normalize(cross(TANGENT, NORMAL) + vec3(1e-5));
			VERTEX += side * (fract(UV2.x * 8.0) < 0.5 ? -1.0 : 1.0) * (want - half_w);
			thin = clamp(half_w / want, 0.0, 1.0);
		}
	}
	body_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	vec4 t = texture(fios, UV2);
	vec2 texel = UV2 * vec2(2048.0, 1024.0);
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(texel), dFdx(texel)), dot(dFdy(texel), dFdy(texel)))));
	// longe, a média da textura afina o cabelo: devolve a cobertura
	float a = t.a * (1.0 + 0.16 * min(mip, 5.0));
	bool face_hair = info.w > 0.5;
	if (face_hair) {
		a *= mix(0.45, 1.0, thin);
	}
	ALPHA = clamp(a, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = face_hair ? 0.24 : alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.30;
	ALPHA_TEXTURE_COORDINATE = texel;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;          // a normal já aponta para fora da cabeça dos dois lados da fita
	}
	float fine = 1.0 - smoothstep(1.0, 4.5, mip);
	vec3 along = normalize(TANGENT);
	vec3 across = normalize(cross(NORMAL, along) + vec3(1e-5));
	// cada fio é um cilindro: a normal gira de um lado ao outro
	vec3 n = normalize(NORMAL + across * (t.g * 2.0 - 1.0) * 0.55 * fine);
	float rnd = info.x;
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float tone = mix(0.5, t.r, 0.35 + 0.65 * fine);
	// no fio claro o contraste de um para o outro é menor
	float pale = smoothstep(0.10, 0.42, dot(c, vec3(0.3, 0.6, 0.1)));
	c *= mix(0.66 + 0.70 * tone, 0.80 + 0.42 * tone, pale);
	// raiz mais escura (o fio nasce na sombra dos vizinhos), ponta queimada de sol
	c *= mix(mix(0.70, 0.90, pale), 1.0, smoothstep(0.0, 0.30, info.y));
	c = mix(c, c * vec3(1.14, 1.07, 0.98), smoothstep(0.55, 1.0, info.y) * 0.8);
	float occ = COLOR.a * mix(0.55, 1.0, mix(0.6, t.b, fine));
	c *= mix(0.42, 1.0, occ);
	float rough = 0.42 + 0.12 * hash11(rnd * 91.0);
	float wet = 0.0;
	float s = mod(soak, 2.0) * (1.0 - smoothstep(soak_h - 0.04, soak_h + 0.06, body_y));
	if (s > 0.001 && info.w < 1.5) {
		wet = clamp(s, 0.0, 1.0);
		c *= mix(1.0, 0.52, wet);
		rough = mix(rough, 0.22, wet);
	}
	c = max(c, vec3(0.0075, 0.0056, 0.0046));      // cabelo preto ainda é um castanho muito escuro
	ALBEDO = c;
	ROUGHNESS = mix(0.62, 0.42, wet);
	SPECULAR = (info.w > 1.5 ? 0.04 : mix(0.06, 0.30, wet)) * occ;
	AO = occ;
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = n;
	// cada fio e cada mecha têm a escama num ângulo: o brilho se parte em riscos em vez de uma faixa lisa
	v_dir = normalize(along + NORMAL * ((t.r - 0.5) * 0.34 * fine + (hash11(rnd * 57.0) - 0.5) * 0.20));
	v_occ = occ * occ * smoothstep(0.02, 0.22, info.y) * mix(0.75, 0.35 + 1.3 * t.r, fine);
	v_tint = c;
	// crespo espalha a luz para todo lado: quase sem brilho corrido
	float curly = info.w > 0.1 && info.w < 0.5 ? 1.0 : 0.0;
	SPECULAR *= 1.0 - 0.6 * curly;
	v_shine = 1.0 - 0.72 * curly;
	v_gloss = vec2(rough, info.w > 1.5 ? -1.0 : wet);
	LUZ_DA_CASA
}

float lobe(vec3 dir, vec3 h, float power) {
	float d = dot(dir, h);
	return smoothstep(-1.0, 0.0, d) * pow(max(1.0 - d * d, 0.0), power * 0.5);
}

void light() {
	// Fio de cabelo: difusa que dá a volta, brilho branco da superfície, brilho colorido de dentro do fio e
	// luz que atravessa a mecha por trás (modelo de Kajiya-Kay com os dois brilhos de Marschner).
	float nl = dot(NORMAL, LIGHT);
	float tl = dot(v_dir, LIGHT);
	float wrap = clamp((nl + 0.32) / 1.32, 0.0, 1.0);
	float sin_tl = sqrt(max(1.0 - tl * tl, 0.0));
	vec3 lit = LIGHT_COLOR * ATTENUATION;
	DIFFUSE_LIGHT += lit * mix(wrap, wrap * sin_tl, 0.55) / PI;
	if (v_gloss.y > -0.5) {
		vec3 h = normalize(LIGHT + VIEW);
		float facing = clamp((nl + 0.10) / 0.70, 0.0, 1.0);
		vec3 d1 = normalize(v_dir - NORMAL * 0.12);
		vec3 d2 = normalize(v_dir + NORMAL * 0.16);
		float p1 = mix(230.0, 90.0, clamp((v_gloss.x - 0.2) / 0.36, 0.0, 1.0));
		float vh = 1.0 - clamp(dot(VIEW, h), 0.0, 1.0);
		float fres = 0.45 + 0.55 * vh * vh * vh;
		// Quanto mais claro o fio, menos o brilho da superfície se destaca dele. No escuro ele é estreito e
		// fraco: se passar da cor do fio, o cabelo preto vira prata.
		float white = lobe(d1, h, p1) * (0.030 + 0.12 * max(v_gloss.y, 0.0)) * fres;
		vec3 inner = pow(max(v_tint, vec3(0.0)), vec3(0.78)) * lobe(d2, h, p1 * 0.16) * 0.26;
		// contraluz: a borda da cabeleira acende na cor do fio
		float through = pow(clamp(dot(-LIGHT, VIEW) * 0.5 + 0.5, 0.0, 1.0), 6.0) * sin_tl;
		vec3 back = sqrt(max(v_tint, vec3(0.0))) * v_tint * through;
		SPECULAR_LIGHT += lit * ((white + inner) * facing * v_shine * v_occ + back * mix(0.35, 1.0, v_occ)) * SPECULAR_AMOUNT;
	}
}
