shader_type spatial;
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
void vertex() {
	tuv = UV2;
	sleeve_edge = UV.y + 1.0;
	fabric = int(UV.x + 0.5);
}

void fragment() {
	vec2 dx = dFdx(tuv);
	vec2 dy = dFdy(tuv);
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec4 t = texture(tex, tuv);
	float aa = max(0.0005, fwidth(sleeve_edge));
	if (t.a < 0.4 || sleeve_edge < 0.0) {
		discard;
	}
	vec3 tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float mode = COLOR.a;
	float ratio = t.r * 2.0;          // desenho do tecido em volta da média da região
	float ao = mix(0.35, 1.0, t.g);   // dobras e costuras
	float lum = t.b;                  // brilho original
	vec3 c;
	if (mode < 0.25) {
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
	ALBEDO = c * mix(1.0, ao, 0.25) * (1.0 - 0.09 * hem - 0.2 * stitch);
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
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
			float close_weight = 1.0 - smoothstep(0.0008, 0.005, max(length(dx), length(dy)));
			if (close_weight > 0.0) {
				float tiling = fabric == 3 ? 23.0 : 42.0;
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
				ALBEDO *= 1.0 + close_weight * (0.36 * (weave.a - 0.5) - 0.12 * (1.0 - weave.b));
				bump += (weave.rg * 2.0 - 1.0) * close_weight * 0.32;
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
}
