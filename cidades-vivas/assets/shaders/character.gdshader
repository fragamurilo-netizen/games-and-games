shader_type spatial;
// Personagens: um material só para todo mundo. A cor vem do vértice; o tipo de superfície vem do
// UV.x (0 pele, 1 malha, 2 jeans, 3 couro/calçado, 4 cabelo, 5 olho, 6 metal, 7 tecido liso) e a
// coordenada do padrão vem do UV2 (volta x comprimento, em metros, no corpo em repouso), então a
// trama acompanha o corpo quando ele anima.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float cv_wet;
// Molhado pela água (Swimmer): quanto e até que altura do corpo, em metros a partir dos pés.
instance uniform float soak = 0.0;
instance uniform float soak_h = 0.0;

varying flat int mid;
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

void vertex() {
	mid = int(UV.x + 0.5);
	puv = UV2;
	body_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

void fragment() {
	// cor do vértice vem em sRGB (paletas do JSON): converte para linear
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float rough = 0.7;
	float h = 0.0;
	float spec = 0.5;
	float fw = length(fwidth(puv));
	float fade = clamp(1.0 - fw * 140.0, 0.0, 1.0);
	if (mid == 0) {
		// pele: poros, leve variação de tom, brilho suave
		float n = vnoise(puv * 90.0);
		float m = vnoise(puv * 9.0);
		c *= 0.96 + 0.05 * m + 0.03 * n * fade;
		rough = 0.52;
		spec = 0.35;
		h = n * 0.25 * fade;
		RIM = 0.12;
		RIM_TINT = 0.8;
	} else if (mid == 1) {
		// malha de camiseta
		float k = sin(puv.x * 260.0) * sin(puv.y * 240.0);
		c *= 0.97 + 0.03 * k * fade + 0.06 * (vnoise(puv * 14.0) - 0.5);
		rough = 0.92;
		spec = 0.2;
		h = k * 0.5 * fade;
	} else if (mid == 2) {
		// jeans: sarja diagonal e desbotado
		float t = sin((puv.x + puv.y) * 220.0);
		float fadebleach = vnoise(puv * 6.0);
		c *= (0.95 + 0.05 * t * fade) * (0.9 + 0.2 * fadebleach);
		rough = 0.95;
		spec = 0.2;
		h = t * 0.6 * fade;
	} else if (mid == 3) {
		// couro / tênis
		float n = vnoise(puv * 50.0);
		c *= 0.95 + 0.06 * n;
		rough = 0.38;
		spec = 0.55;
		h = n * 0.2;
	} else if (mid == 4) {
		// cabelo: fios ao longo do comprimento
		float s = vnoise(vec2(puv.x * 160.0, puv.y * 5.0));
		float s2 = vnoise(vec2(puv.x * 400.0, puv.y * 9.0));
		c *= 0.72 + 0.4 * s + 0.15 * s2 * fade;
		rough = 0.42;
		spec = 0.6;
		h = s;
	} else if (mid == 5) {
		rough = 0.08;
		spec = 0.9;
	} else if (mid == 6) {
		rough = 0.3;
		METALLIC = 0.8;
	} else {
		float n = vnoise(puv * 30.0);
		c *= 0.95 + 0.05 * n;
		rough = 0.85;
		spec = 0.25;
	}
	rough = mix(rough, 0.25, cv_wet * 0.5);
	// encharcado: tecido escurece e perde o fosco; pele e cabelo brilham; linha d'água suave
	float sw = soak * (1.0 - smoothstep(soak_h - 0.04, soak_h + 0.06, body_y));
	if (sw > 0.001) {
		bool cloth = mid == 1 || mid == 2 || mid == 7;
		c *= mix(1.0, cloth ? 0.5 : (mid == 4 ? 0.7 : 0.94), sw);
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
