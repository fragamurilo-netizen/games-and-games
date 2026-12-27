shader_type spatial;
// Roupas modeladas (ativos do MakeHuman, CC0). A textura traz só dobras (oclusão), relevo e o
// desenho do tecido; a cor de cada peça vem do personagem, no vértice.
// COLOR.a = modo: 0 cor lisa com dobras; 0.5 jeans (desbotado e costuras do tecido);
// 1 terno e sapato (o escuro pega a cor, o claro — camisa, gravata, sola — fica como é).
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_n = false;
uniform bool studio = false;
// Mesmos dois primeiros slots de instância da pele do avatar. Quando o
// figurino é usado fora da casa, coast.w = 0 desativa a resposta à inércia.
instance uniform float soak = 0.0;
#include "reality_motion.gdshaderinc"
uniform sampler2D tex_trama : filter_linear_mipmap_anisotropic, repeat_enable;
varying flat int footwear;
varying float body_y;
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
varying flat int cut_id;
varying flat float print_scale;
#include "res://assets/shaders/character_print.gdshaderinc"

void vertex() {
	tuv = UV2;
	sleeve_edge = UV.y + 1.0;
	fabric = int(UV.x + 0.5);
	panel = CUSTOM0;
	int code = int(CUSTOM1.x + 0.5);
	trim = vec4(float(code & 7), CUSTOM1.y, float((code >> 6) & 1), float((code >> 7) & 1));
	cut_id = (code >> 8) & 7;
	footwear = (code >> 11) & 3;
	if (studio && coast.w > 0.5 && footwear == 0) {
		// O simulador integra mola e amortecimento por personagem. Em cada
		// peça a gola, o cós e as ancoragens permanecem fixos. A barra
		// livre responde à aceleração e a malha acompanha a respiração.
		vec4 f = unpack_six(coast.w)*2.0-1.0;
		vec2 drag = cloth_pull(soak);
		float flow = fabric == 3 ? 0.36 : (fabric == 2 ? 0.54 : 1.0);
		if (trim.x > 0.5 && trim.x < 6.5) {
			float sleeve = trim.y;
			float hem = 1.0 - smoothstep(0.0,0.105,panel.w);
			float drop = smoothstep(0.026,0.14,panel.y);
			float diaphragm = 1.0-smoothstep(0.02,0.15,abs(panel.y-0.12));
			float fold = sin(panel.x*12.0 + panel.z*42.0 + panel.y*18.0);
			VERTEX.xz -= drag*flow*drop*hem*(0.008+0.004*sleeve);
			VERTEX.y += dot(drag,drag)*drop*hem*flow*0.005;
			float lift = (f.y*0.0026 + f.z*fold*0.0016)*flow;
			VERTEX += NORMAL * drop * (diaphragm*f.x*0.0041*(1.0-sleeve) + lift*hem);
			VERTEX.x -= f.z*hem*flow*drop*(0.003 + 0.002*sleeve);
			VERTEX.y += f.y*drop*flow*hem*0.0045;
			float grip = floor(max(0.0,coast.x-3.0)/65536.0)/15.0;
			float bunch = grip*hem*drop*(1.0-sleeve);
			VERTEX += NORMAL*bunch*(0.009+0.004*fold);
			VERTEX.y += (0.017+0.009*flow+0.004*fold)*bunch;
		} else if (cut_id >= 5) {
			float hem = 1.0-smoothstep(0.0,0.16,sleeve_edge);
			float seat = 1.0-smoothstep(0.01,0.135,abs(panel.y-0.078));
			float moving = smoothstep(0.012,0.076,panel.y);
			VERTEX.xz -= drag*moving*hem*flow*0.007;
			VERTEX.x -= moving*hem*flow*f.z*0.0033;
			VERTEX.y += moving*f.w*flow*(hem*0.004 + seat*0.0038);
		}
	}
	body_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
	print_id = (code >> 3) & 7;
	print_scale = clamp(CUSTOM1.a, 0.1, 8.0);
	int rgb = int(CUSTOM1.z);
	dye = pow(vec3(float(rgb >> 16), float((rgb >> 8) & 255), float(rgb & 255)) / 255.0, vec3(2.2));
}

// Linha fina com perda gradual de contraste quando fica menor que um pixel.
float seam(float distance_to_line, float size, float pixel) {
	return (1.0 - smoothstep(max(0.0, size - pixel), size + pixel, abs(distance_to_line))) * min(1.0, size * 1.9 / pixel);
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

// Recortes contínuos no molde, sem depender das ilhas UV do proxy.
// A filtragem deriva do tamanho do ponto projetado em tela.
vec3 tailoring_panels(vec3 fabric_color, vec3 aa, float feather) {
	float x = abs(panel.x);
	float y = panel.y;
	float line = max(aa.y, 0.00018);
	float front = smoothstep(0.002, 0.031, panel.z);
	float border = 1.0 - smoothstep(0.011 - line, 0.011 + line, panel.w);
	float mask = 0.0;
	float shade = 1.0;
	if (cut_id == 1) {
		float raglan = x*0.10 - 0.031 - y*0.49;
		float d = max(raglan, (trim.y - 0.24)*0.1);
		mask = smoothstep(-line, line, d);
		shade -= 0.32*seam(d-0.0024,0.0012,line);
		mask = mix(mask, 1.0-mask, border);
	} else if (cut_id == 2) {
		float d = y - 0.121 + 0.039*x;
		mask = seam(d,0.005,line) + 0.83*seam(d-0.011,0.0015,line);
		float center = 1.0 - smoothstep(0.015,0.022,x);
		float teeth = 0.5+0.5*cos(2900.0*y);
		float zip = center * front;
		shade -= 0.34 * seam(x-0.051,0.010,aa.x)*front;
		mask = mix(mask,dot(dye,vec3(0.333))>0.05 ? 0.55:0.25,zip);
		shade += zip*teeth*0.25*(1.0-smoothstep(0.0003,0.002,line));
	} else if (cut_id == 3) {
		float d = y - 0.15 + 0.031*panel.x;
		mask = 1.0-smoothstep(0.031-line,0.031+line,abs(d));
		mask += seam(abs(d)-0.04,0.002,line);
		shade -= 0.19*seam(d-0.032,0.001,line);
	} else if (cut_id == 4) {
		float ribs = cos(149.0*panel.x + 25.0*panel.z);
		shade += (ribs*0.095-0.04)*(1.0-smoothstep(0.0007,0.005,feather));
		mask = border + seam(panel.w-0.017,0.0016,line);
	} else if (cut_id == 5) {
		float d = abs(panel.z+0.002);
		float outer = smoothstep(0.51,0.78,x);
		mask = outer*seam(d-0.006,0.0035,line);
		shade -= 0.18*outer*seam(d-0.012,0.001,line);
	} else if (cut_id == 6) {
		float w = exp(-25.0*(x-0.53)*(x-0.53));
		float fade = w * smoothstep(0.025,0.135,y)*(1.0-smoothstep(0.23,0.39,y));
		float whisker = cos(212.0*y+11.0*x+sin(45.0*y+x*4.0)*1.6);
		shade += front * fade * (0.54+0.086*whisker);
		mask = 0.36*smoothstep(0.58,0.84,x)*seam(panel.z,0.0014,line);
	} else if (cut_id == 7) {
		float d = x - 0.53;
		float crease = front*smoothstep(0.055,0.19,y);
		shade += crease*(0.22*seam(d-0.021,0.026,aa.x)-0.24*seam(d+0.013,0.019,aa.x));
	}
	return mix(fabric_color,dye,clamp(mask,0.0,1.0))*shade;
}

// Bordas de borracha e painéis do cabedal acompanham o pé no espaço de
// repouso. Não dependem das ilhas UV nem de decalques colados à câmera.
vec3 finish_shoe(vec3 color, float pixel) {
	float along = panel.z;
	float height = panel.y - panel.w;
	float side = abs(panel.x);
	float tread = seam(height+0.008,0.00075,pixel);
	float welt = seam(height-0.002,0.0011,pixel);
	float sole = 1.0-smoothstep(-pixel,pixel,height);
	float stripe = seam(height+0.0054,0.0013,pixel);
	vec3 rubber = mix(vec3(0.63,0.60,0.53),vec3(0.023,0.019,0.015),step(1.5,float(footwear)));
	rubber = mix(rubber,dye,stripe);
	rubber *= 1.0 - 0.39*tread - 0.22*(1.0-smoothstep(0.001,0.008,panel.y));
	if (footwear == 1) {
		float badge = along * 0.18 - height * 0.87 - 0.048;
		float outer = smoothstep(0.029,0.045,side) * (1.0 - smoothstep(0.031,0.042,height));
		float band = seam(badge,0.005,pixel) + seam(badge-0.013,0.002,pixel);
		color = mix(color,dye,clamp(band * outer,0.0,1.0));
		color *= 1.0 - 0.26*seam(along*0.17-0.144+height*0.22,0.001,pixel);
	}
	return mix(color,rubber,sole)*(1.0-0.35*welt);
}

// Bordado opaco em três escalas. A fita contorna a barra, a flor segue
// o fio e o ponto desaparece antes que seu tamanho caia abaixo de um pixel.
// Nada aqui muda a cobertura geométrica do forro.
float embroidery(float edge, float along, float pixel) {
	float phase = along * 178.0;
	float scallop = 0.019 + 0.004*cos(phase);
	float fold = seam(edge-scallop,0.0012,pixel);
	float tape = seam(edge-0.005,0.001,pixel);
	vec2 local = vec2(fract(along/0.0352999+0.5)-0.5,(edge-0.012)/0.0352999);
	float petal = 0.15 + 0.056*cos(5.0*atan(local.y,local.x+0.00001));
	float motif = seam(0.0352999*(length(local)-petal),0.00079,pixel);
	float filament = 0.5+0.5*cos(phase*13.0+edge*1230.0);
	float detail = 1.0-smoothstep(0.00038,0.0024,pixel);
	float backing = 1.0-smoothstep(scallop-pixel,scallop+pixel,edge);
	return clamp(0.24*backing + 0.74*fold + 0.47*tape + 0.68*motif +
		0.15*filament*backing*detail,0.0,1.0);
}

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
		tint = pattern(print_id, laid_out, max(0.1,mod(print_scale,4.0)), tint, dye, print_pixel, 1.7);
	}
	if (cut_id > 0) {
		tint = tailoring_panels(tint, stitch_pixel, print_pixel);
		// O fio escuro também devolve uma fração da luz ambiente.
		tint = mix(tint, sqrt(tint), 0.15*(1.0-smoothstep(0.04,0.36,max(max(tint.x,tint.y),tint.z))));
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
	if (footwear > 0) {
		ALBEDO = finish_shoe(ALBEDO,stitch_pixel.y);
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
				if (studio && footwear == 0 && fabric != 3) {
					// Uma amostra de sarja 4K compartilhada, em escala de
					// roupa, sobreposta à microfibra de cada material.
					float density = fabric == 2 ? 2.1 : (fabric == 7 ? 2.9 : 2.45);
					vec4 staple = textureGrad(tex_trama,tuv*density,dx*density,dy*density);
					float mix_k = fabric == 7 ? 0.78 : (fabric == 2 ? 0.63 : 0.43);
					weave = mix(weave,staple,mix_k);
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
	if (studio && print_scale > 4.0 && footwear == 0) {
		float edge = trim.x > 0.5 ? min(panel.w*1.70,sleeve_edge) : sleeve_edge;
		if (edge < 0.034) {
			float stitch_k = embroidery(edge,laid_out.x,print_pixel);
			ALBEDO = mix(ALBEDO,dye,stitch_k*0.87);
			ROUGHNESS = mix(ROUGHNESS,0.40,stitch_k);
			SPECULAR = mix(SPECULAR,0.47,stitch_k);
		}
	}
	if (studio && soak > 0.0) {
		float h = waterline();
		float wet = clamp(mod(soak,2.0),0.0,1.0)*(1.0-smoothstep(h-0.04,h+0.06,body_y));
		ALBEDO *= 1.0-wet*0.27;
		ROUGHNESS = mix(ROUGHNESS,0.36,wet*0.81);
	}
	if (studio && OUTPUT_IS_SRGB) {
		// Preserva a textura das peças brancas sob os refletores sem HDR.
		// Compatibility ilumina em sRGB. A correção mantém as pregas
		// visíveis em jeans escuro sem levantar o branco da trama.
		ALBEDO = pow(max(ALBEDO,vec3(0.0)),vec3(0.68));
		float high = dot(ALBEDO, vec3(0.25, 0.60, 0.15));
		ALBEDO /= 1.0 + 0.83 * max(high - 0.20, 0.0);
		SPECULAR *= 1.0 - 0.36 * smoothstep(0.3, 0.96, high);
	}
	LUZ_DA_CASA
}
