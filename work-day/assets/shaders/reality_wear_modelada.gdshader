shader_type spatial;
// Cópia do character_cloth para o Vigiados, com dobras de caimento (avatar_body.cloth_material).
// Roupas modeladas (ativos do MakeHuman, CC0). A textura traz só dobras (oclusão), relevo e o
// desenho do tecido; a cor de cada peça vem do personagem, no vértice.
// COLOR.a = modo: 0 cor lisa com dobras; 0.5 jeans (desbotado e costuras do tecido);
// 1 terno e sapato (o escuro pega a cor, o claro — camisa, gravata, sola — fica como é).
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_n = false;
// Microtrama compartilhada com as peças de alfaiataria procedural.
uniform sampler2D tex_malha : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_tecido : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_jeans : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_couro : filter_linear_mipmap_anisotropic, repeat_enable;
// UV.x vem do tecido da peça (Wear.fabric). A mesma malha serve ao jeans e à sarja.
varying flat int fabric;

varying vec2 tuv;
varying float sleeve_edge;
// Coordenadas da peça em repouso. Para calça e sapato CUSTOM1.x é zero.
varying vec4 panel;
varying vec4 trim;
varying flat vec3 dye;
varying flat int print_id;
varying flat float print_scale;
#include "res://assets/shaders/character_print.gdshaderinc"

void vertex() {
	tuv = UV2;
	sleeve_edge = UV.y + 1.0;
	fabric = int(UV.x + 0.5);
	panel = CUSTOM0;
	int code = int(CUSTOM1.x + 0.5);
	trim = vec4(float(code & 7), CUSTOM1.y, float((code >> 6) & 1), float((code >> 7) & 1));
	print_id = (code >> 3) & 7;
	print_scale = clamp(CUSTOM1.a, 0.1, 8.0);
	int rgb = int(CUSTOM1.z);
	dye = pow(vec3(float(rgb >> 16), float((rgb >> 8) & 255), float(rgb & 255)) / 255.0, vec3(2.2));
}

// Linha fina com perda gradual de contraste quando fica menor que um pixel.
float seam(float distance_to_line, float size, float pixel) {
	return (1.0 - smoothstep(max(0.0, size - pixel), size + pixel, abs(distance_to_line))) * min(1.0, size * 1.9 / pixel);
}

float cn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 k = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43.7585);
	return mix(mix(k.x, k.y, f.x), mix(k.z, k.w, f.x), f.y);
}

// Dobras de caimento: cristas longas e tortas, umas na vertical e outras em diagonal.
float drape(vec2 u) {
	vec2 a = vec2(u.x * 17.0 + 2.2 * cn(u * 7.0 + 2.0), u.y * 5.0 + cn(u * 4.0));
	vec2 b = vec2(u.x * 9.0 - u.y * 14.0, u.x * 6.0 + u.y * 5.0) + 1.7 * cn(u * 8.0 + 8.0);
	float r = 1.0 - abs(cn(a) * 2.0 - 1.0);
	float s = 1.0 - abs(cn(b) * 2.0 - 1.0);
	return r * r * 0.6 + s * s * s * 0.6;
}

float tailoring(vec4 coord, vec4 model, vec3 aa) {
	float x = coord.x;
	float y = coord.y;
	float edge = coord.w;
	float width = mix(0.012, 0.031, model.z * model.y);
	float band = 1.0 - smoothstep(width - aa.z, width + aa.z, edge);
	float result = 1.0 - band * mix(0.06, 0.17, model.y);
	result -= 0.26 * seam(edge - width, 0.0009, aa.z);
	result += 0.14 * seam(edge - width + 0.0027, 0.00065, aa.z);
	float front = smoothstep(0.006, 0.030, coord.z) * (1.0 - model.y);
	if (model.x > 1.5 && model.x < 5.5 && front > 0.0) {
		float placket = smoothstep(0.032, 0.07, y);
		if (model.x < 2.5) {
			placket *= 1.0 - smoothstep(0.106, 0.11, y);
		}
		float d = abs(x) - (model.x > 4.5 ? 0.113 : 0.072);
		result -= front * placket * (0.09 * (1.0 - smoothstep(-aa.x, aa.x, d)) + 0.26 * seam(d, 0.008, aa.x));
		result += front * placket * 0.19 * seam(d + 0.018, 0.007, aa.x);
		if (model.w > 0.5) {
			// Bolso esquerdo com cantos chanfrados e bainha de duas costuras.
			vec2 q = abs(vec2((x - 0.48) * 0.101, y - 0.139));
			float pocket = max(max(q.x - 0.028, q.y - 0.032), q.x + max(y - 0.139, 0.0) - 0.052);
			float pixel = max(aa.x * 0.101, aa.y);
			float mask = 1.0 - smoothstep(-pixel, pixel, pocket);
			float lip = mask * (1.0 - smoothstep(0.114, 0.119, y));
			result += front * (0.065 * mask - 0.31 * seam(pocket, 0.0013, pixel)
				- 0.12 * mask * seam(pocket + 0.0032, 0.0007, pixel)
				- 0.26 * mask * seam(y - 0.116, 0.0011, pixel) + 0.17 * lip);
		}
	}
	if (model.x < 1.5) {
		float neck = length(vec2(x * 0.093, (y + 0.006) * 1.48));
		result -= front * (0.21 * (1.0 - smoothstep(0.057, 0.062, neck)) + 0.19 * seam(neck - 0.061, 0.001, aa.y));
	}
	return result;
}

#include "res://assets/shaders/reality_luz.gdshaderinc"

void fragment() {
	vec2 dx = dFdx(tuv);
	vec2 dy = dFdy(tuv);
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec4 t = texture(tex, tuv);
	float aa = max(0.0005, fwidth(sleeve_edge));
	vec3 stitch_pixel = max(fwidth(panel.xyw) * 0.65, vec3(0.00012));
	vec2 laid_out = vec2(panel.x * 0.18 + panel.z * 0.11, panel.y * 1.7 - 1.43);
	float print_pixel = max(0.0001, length(fwidth(laid_out)));
	if (t.a < 0.4 || sleeve_edge < 0.0) {
		discard;
	}
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	if (print_id != 0) {
		tint = pattern(print_id, laid_out, print_scale, tint, dye, print_pixel, 1.7);
	}
	float mode = COLOR.a;
	float ratio = t.r * 2.0;          // desenho do tecido em volta da média da região
	float ao = mix(0.35, 1.0, t.g);   // dobras e costuras
	float lum = t.b;                  // brilho original
	vec3 c;
	if (trim.x > 6.5) {
		// A gravata ocupa a ponta da ilha da camisa. As listras originais
		// funcionam como relevo acetinado sobre a cor escolhida.
		if (trim.z > 0.5) {
			float tie = smoothstep(0.075, 0.093, tuv.y) * (1.0 - smoothstep(0.18, 0.19, tuv.y));
			tie *= (1.0 - smoothstep(0.37, 0.66, lum)) * (1.0 - smoothstep(0.157, 0.21, abs(panel.x)));
			c = mix(tint, dye, tie) * mix(1.0, ratio, 0.25);
		} else {
			// Sem gravata, o tecido é contínuo sob a gola e recebe a
			// costura da vista vertical junto aos dois botões de camisa.
			ratio = 1.0;
			ao = 1.0;
			float band = smoothstep(0.022, 0.04, panel.y);
			float d = abs(panel.x) - 0.066;
			c = tint * (1.0 - band * (0.20 * seam(d, 0.008, stitch_pixel.x)
				+ 0.06 * (1.0 - smoothstep(-stitch_pixel.x, stitch_pixel.x, d))));
		}
	} else if (trim.x > 5.5) {
		c = tint * pow(max(0.1, ratio), 1.12);
	} else if (mode < 0.25) {
		// cor lisa: só um pouco do desenho (trama), as dobras inteiras
		c = tint * mix(1.0, ratio, 0.05);
	} else if (mode < 0.75) {
		c = tint * pow(ratio, 1.6);
	} else {
		float light = smoothstep(0.32, 0.62, lum);
		vec3 orig = vec3(pow(lum, 2.2)) * 1.05;
		c = mix(tint * ratio, orig, light);
	}
	// Bainha em centímetros no tecido, independente da escala da textura.
	float hem = 1.0 - smoothstep(0.012 - aa, 0.012 + aa, sleeve_edge);
	float stitch = (1.0 - smoothstep(0.0005, 0.0015 + aa, abs(sleeve_edge - 0.01))) * (1.0 - smoothstep(0.001, 0.006, aa));
	ALBEDO = max(c, vec3(0.022)) * mix(1.0, ao, 0.25) * (1.0 - 0.09 * hem - 0.2 * stitch);
	if (trim.x > 0.5 && trim.x < 6.5) {
		ALBEDO *= tailoring(panel, trim, stitch_pixel);
	}
	AO = ao;
	AO_LIGHT_AFFECT = 0.72;
	if (trim.x > 0.5 && trim.x < 6.5) {
		// Sombra sob a gola e pequenos vincos na junção com a manga.
		float side = abs(panel.x);
		float collar = (1.0 - smoothstep(0.0, 0.039, abs(panel.y - 0.032 + 0.07*side))) * (1.0 - smoothstep(0.44,0.81,side));
		float shoulder = smoothstep(0.41,0.82,side) * (1.0 - smoothstep(0.83,1.05,side));
		float fold = sin(panel.y * 136.0 + side * 28.0 + sin(panel.y*38.0 + side*36.0));
		float arm = smoothstep(0.05,0.13,panel.y) * (1.0 - smoothstep(0.17,0.26,panel.y));
		ALBEDO *= 1.0 - 0.18*collar + fold*0.082*arm*shoulder*(1.0-smoothstep(0.001,0.013,print_pixel));
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO *= 0.6;
	}
	// A malha animada só fornece UV2 e normais. Reconstrói a base no espaço
	// da câmera a cada quadro, inclusive nas ilhas espelhadas da textura.
	float detail = 1.0 - smoothstep(0.002, 0.025, max(length(dx), length(dy)));
	float variance = 0.0;
	if (detail > 0.0) {
		vec3 u = cross(py, NORMAL);
		vec3 v = cross(NORMAL, px);
		vec3 tangent = u * dx.x + v * dy.x;
		vec3 bitangent = u * dx.y + v * dy.y;
		float norm2 = max(dot(tangent, tangent), dot(bitangent, bitangent));
		if (norm2 > 1e-20) {
			vec2 bump = vec2(0.0);
			if (use_n) {
				bump = textureGrad(tex_n, tuv, dx, dy).rg * 2.0 - 1.0;
			}
			if (fabric != 3) {
				float d0 = drape(tuv);
				bump += vec2(d0 - drape(tuv + vec2(0.006, 0.0)), drape(tuv + vec2(0.0, 0.006)) - d0) * (fabric == 2 ? 3.2 : 5.0);
				ALBEDO *= 0.94 + 0.10 * d0;
			}
			float close_weight = 1.0 - smoothstep(0.0008, 0.005, max(length(dx), length(dy)));
			if (close_weight > 0.0) {
				float tiling = fabric == 3 ? 23.0 : (fabric == 7 ? 34.0 : 28.0);
				vec2 uv = tuv * tiling;
				vec2 sx = dx * tiling;
				vec2 sy = dy * tiling;
				vec4 weave;
				if (fabric == 3) {
					weave = textureGrad(tex_couro, uv, sx, sy);
				} else if (fabric == 2) {
					weave = textureGrad(tex_jeans, uv, sx, sy);
				} else if (fabric == 7) {
					weave = textureGrad(tex_tecido, uv, sx, sy);
				} else {
					weave = textureGrad(tex_malha, uv, sx, sy);
				}
				ALBEDO *= 1.0 + close_weight * (0.46 * (weave.a - 0.5) - 0.15 * (1.0 - weave.b));
				bump += (weave.rg * 2.0 - 1.0) * close_weight * 0.41;
			}
			variance = dot(bump, bump) * detail;
			vec3 offset = (tangent * bump.x - bitangent * bump.y) * inversesqrt(norm2);
			NORMAL = normalize(NORMAL + offset * detail * 0.84);
		}
	}
	bool leather = fabric == 3;
	float rough = leather ? 0.39 : (fabric == 7 ? 0.70 : 0.84);
	if (fabric == 2 || fabric == 13) {
		rough = 0.90;
	}
	// O fundo das dobras é mais fosco. A trama perde contraste à distância.
	ROUGHNESS = clamp(rough + (1.0 - ao) * 0.18 + variance * 0.16 - (ratio - 1.0) * 0.17 * detail, 0.23, 0.99);
	SPECULAR = leather ? 0.48 : (fabric == 7 ? 0.34 : 0.24);
	RIM = leather ? 0.0 : (fabric == 13 ? 0.16 : 0.055);
	RIM_TINT = 0.88;
	LUZ_DA_CASA
}
