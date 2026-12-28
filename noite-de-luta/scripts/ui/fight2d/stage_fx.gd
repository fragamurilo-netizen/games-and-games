class_name StageFX
extends RefCounted
## Imagem de transmissão da luta 2D, em três shaders pequenos (ver as camadas em FightStage2D):
## - foco: o fundo (torcida, grade do fundo, fachos) sai desfocado como numa lente de TV, a lona
##   onde eles pisam fica nítida;
## - lutadores: a luz vem de cima (pernas na meia-luz, ombros e rosto no cheio) e o suor brilha
##   onde o volume já pega luz. Só mexe nos triângulos do atlas do Rig2D (896 px de largura);
## - cor: brilho em volta do que é muito claro (refletores, lona branca, clarão), sombras um
##   pouco frias e luzes quentes, contraste de cinema, vinheta e um grão fino que anda.
## Tudo depende de AppSettings.cinema: desligado, a luta volta ao desenho simples (mais leve).

static var _sh_dof: Shader
static var _sh_actors: Shader
static var _sh_grade: Shader

const DOF := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
// Alturas no quadro (0 em cima, 1 embaixo): onde eles pisam, o pé da grade do fundo e o alto dela.
uniform float y_feet = 0.86;
uniform float y_base = 0.8;
uniform float y_top = 0.2;
uniform float max_lod = 2.6;
uniform bool wide_aperture = false;
// Centro e chão no quadro, unidade em pixels e avanço da câmera em U.
uniform vec4 floor_view = vec4(0.);
uniform vec2 viewport_size = vec2(1.);
uniform vec4 lens = vec4(34., 10.35, 15.4, 0.);
uniform vec2 turn = vec2(1., 0.);
uniform sampler2D cloth : filter_linear_mipmap, repeat_enable;
uniform float house = 0.;
uniform float portrait_lens = 0.;
uniform vec3 key_tint = vec3(0.26, 0.56, 0.91);
uniform vec3 fill_tint = vec3(0.91, 0.73, 0.41);

// Inversa da perspectiva do palco. As fibras continuam presas à lona quando a câmera gira.
vec3 canvas_light(vec3 src, vec2 uv) {
	vec2 d = (uv - floor_view.xy) / max(0.001, floor_view.z);
	float scale = max(0.38, 1. + d.y / lens.y);
	vec2 projected = vec2(d.x / scale + floor_view.w, lens.x * (1. / scale - 1.));
	vec2 pos = vec2(dot(projected, turn), dot(projected, vec2(-turn.y, turn.x)));
	vec2 a = abs(pos);
	float edge = max(max(a.x, a.y), (1.0 - lens.w) * (a.x + a.y) * 0.707107) / lens.z;
	// Trama e desgaste em duas escalas. A filtragem acompanha o encurtamento em profundidade.
	float pixel = 1.0 / max(0.1, floor_view.z * scale);
	float lod = clamp(log2(78.0 * pixel / scale), 0.0, 5.0);
	vec2 fine = textureLod(cloth, pos * vec2(0.32, 0.145), lod).rg - 0.5;
	float chalk = textureLod(cloth, (pos + pos.yx * vec2(0.41,-0.41)) * 0.031, max(0., lod-2.)).r - 0.5;
	float mark = smoothstep(0.15, 0.7, src.g);
	float cloth_value = dot(fine, vec2(0.089, 0.082)) + 0.049 * chalk;
	// O vinil da impressão é mais liso que a trama. A luz difusa forma
	// uma faixa longa, que acompanha o plano da lona em perspectiva.
	vec2 strip = (pos - vec2(-3.1,4.4)) * vec2(0.15,0.29);
	float grazing = max(0.,1. - dot(strip,strip));
	// Queda de luz da bateria sobre o perímetro, com sombra curta sob o rodapé.
	float pool = 1.0 - smoothstep(0.14, 0.97, edge);
	float rim = smoothstep(0.73, 0.99, edge) * (1.0 - 0.76 * lens.w);
	// Bancos cruzados de refletores. A variação fica no espaço da arena
	// e acompanha a rotação, inclusive na câmera rente à grade.
	vec2 beam = (pos + pos.yx * vec2(0.36, -0.36)) / lens.z;
	vec2 fill = max(vec2(0.), 1. - 2.6 * (beam - vec2(0.22, -0.28)) * (beam - vec2(0.22, -0.28)));
	vec3 key = vec3(1.026, 1.031, 1.035) - (1. - fill.x * fill.y) * vec3(0.075, 0.048, 0.018);
	vec3 out_c = src * mix(vec3(0.68, 0.76, 0.88), key, pool);
	out_c *= 1.0 - (0.22 * rim + 0.20 * smoothstep(0.94, 1.0, edge));
	out_c += cloth_value * (0.36 + 0.64 * mark);
	out_c += vec3(0.066,0.078,0.088) * grazing * grazing * (0.43 + 0.57 * mark);
	// Luz de recorte refletida nas duas faixas de contato com o
	// piso. O desgaste da trama quebra a faixa sem amostra extra.
	vec2 band = beam * vec2(1.96, 1.55) - vec2(0.0, 0.13);
	float strip_x = abs(band.x) - 0.433;
	float spec = max(0., 1. - strip_x * strip_x * 6.0 - band.y * band.y * 1.7);
	float sheen = spec * spec * (0.076 + 0.048 * lens.w + cloth_value * 1.15) * house;
	vec3 light_bank = mix(key_tint, fill_tint, smoothstep(-0.44, 0.44, beam.x));
	out_c += light_bank * (sheen + 0.057 * (1. - pool) * house);
	// Rodapé acolchoado ou quatro cordas: a oclusão se fecha
	// antes do limite físico e volta a abrir fora do tablado.
	float contact = smoothstep(0.75, 0.946, edge);
	out_c *= 1. - (0.24 - lens.w * 0.09) * contact;
	return mix(src, out_c, 1.0 - smoothstep(0.99, 1.002, edge));
}
void fragment() {
	float lod = 0.0;
	if (UV.y < y_feet) {
		float k = clamp((y_feet - UV.y) / max(0.001, y_feet - y_base), 0.0, 1.0);
		// A pele dos protetores e a malha estão na frente da torcida.
		// Mantém a lona focada até perto da faixa da borda.
		lod = 0.46 * smoothstep(0.56, 1.0, k) + 0.30 * smoothstep(0.79, 1.0, k) * house;
		// O foco acompanha o plano dos combatentes e a abertura de cada câmera.
		float gate = 1. - smoothstep(y_base - 0.05, y_base + 0.04, UV.y);
		float seats = 1. - smoothstep(y_top - 0.12, y_top + 0.13, UV.y);
		lod += gate * (0.25 + 1.38 * portrait_lens);
		// A plateia já nasce com o desfoque da lente: aqui só entra o que muda com a abertura.
		lod = mix(lod, (max_lod + 1.8 * portrait_lens) * 0.5, seats);
	}
	vec3 c;
	if (lod < 0.105) {
		c = texture(screen_tex, SCREEN_UV).rgb;
	} else {
		// Cinco leituras bilineares em cruz girada. Não gera a pirâmide de
		// texturas da tela inteira para desfocar apenas a arquibancada.
		vec2 px = SCREEN_PIXEL_SIZE * (0.24 + 0.71 * lod);
		vec2 u = px * vec2(1.0, 0.42);
		vec2 v = px * vec2(-0.42, 1.0);
		c = texture(screen_tex, SCREEN_UV).rgb * 0.28;
		c += (texture(screen_tex, SCREEN_UV + u).rgb + texture(screen_tex, SCREEN_UV - u).rgb) * 0.18;
		c += (texture(screen_tex, SCREEN_UV + v).rgb + texture(screen_tex, SCREEN_UV - v).rgb) * 0.18;
		// Ultra completa o disco da lente com os quatro cantos.
		// A soma dos pesos é 1 para preservar a luminosidade.
		if (wide_aperture) {
			vec2 d1 = (u + v) * 0.707107;
			vec2 d2 = (u - v) * 0.707107;
			c *= 0.64;
			c += (texture(screen_tex, SCREEN_UV + d1).rgb + texture(screen_tex, SCREEN_UV - d1).rgb) * 0.09;
			c += (texture(screen_tex, SCREEN_UV + d2).rgb + texture(screen_tex, SCREEN_UV - d2).rgb) * 0.09;
		}
	}
	if (floor_view.z > 0.) {
		float above = 1.0 - smoothstep(y_top - 0.14, y_base, UV.y);
		// A plateia fica na penumbra, sem disputar com os corpos iluminados.
		vec3 gloom = mix(vec3(dot(c, vec3(0.30, 0.59, 0.11))), c, 0.74) * vec3(0.66, 0.72, 0.84);
		// A luz do tablado vaza para as primeiras filas e perde energia
		// até o alto da arquibancada. A grade escura recua atrás da guarda.
		gloom *= mix(vec3(1.),vec3(.67,.73,.85),above);
		c = mix(c, gloom, above * house);
		if (UV.y > y_base - 0.04) {
			c = canvas_light(c, UV * viewport_size);
		}
	}
	COLOR = vec4(c, 1.);
}
"""

const ACTORS := """
shader_type canvas_item;
// Coordenadas do palco (as mesmas do Rig2D antes da câmera): linha do chão e tamanho da unidade.
uniform float ground_y = 100.0;
uniform float unit = 20.0;
// Quanto a altura muda a luz: 1 em pé, menos com os dois embolados no chão.
uniform float falloff = 1.0;
uniform float lift = 1.025;
uniform bool direct_fill = false;
// Centro físico do octógono, independente do enquadramento da transmissão.
uniform float stage_mid = 0.0;
uniform float ring_light = 0.0;
uniform float sweat = 0.3;
// Posições na lona e suor individual.
uniform vec2 hips_x = vec2(-3.0, 3.0);
uniform vec2 sheen = vec2(0.3);
uniform vec4 forearm_a = vec4(0.);
uniform vec4 forearm_b = vec4(0.);
// Cabeça e ombro próximo, definição e gordura, deslocamento da textura na pele.
uniform vec4 crown_a = vec4(0.);
uniform vec4 crown_b = vec4(0.);
// Quadril e joelho mais próximos da lente. Cada atleta pisa no seu plano.
uniform vec4 base_a = vec4(0.);
uniform vec4 base_b = vec4(0.);
uniform vec2 mat_level = vec2(0.);
uniform bool cast_detail = false;
// Flexor e extensor do braço, quadríceps e posterior da coxa.
uniform vec4 near_a = vec4(0.);
uniform vec4 near_b = vec4(0.);
uniform vec4 far_a = vec4(0.);
uniform vec4 far_b = vec4(0.);
uniform vec4 profile_a = vec4(0.);
uniform vec4 profile_b = vec4(0.);
// Centro em pixels do palco, raio e carga remanescente do golpe na pele.
uniform vec4 pressure = vec4(0.);
uniform vec2 pressure_axis = vec2(1., 0.);
uniform float yaw = 0.;
uniform float contrast = 1.0;
uniform float relief_k = 0.0;
// Relevo muscular em volta do corpo inteiro (tools/bake_sculpt.py): tronco, braço e perna.
uniform sampler2D sculpt : filter_linear_mipmap, repeat_disable;
// R e B são os dois eixos das irregularidades da pele. G contém os
// fios do tecido, A distribui o pigmento e o filme úmido sem repetição visível.
uniform sampler2D dermis : filter_linear_mipmap, repeat_enable;

const float SHADE_MAX = 1.32;
const float PI2 = 6.2831853;

varying vec2 wpos;
varying vec4 tint;
varying flat float turn_a;
varying vec2 row_dir;
varying flat float athlete;

void vertex() {
	wpos = VERTEX;
	tint = COLOR;
	// O Rig2D soma 2 (k + 1) à altura do atlas: k / 1000 de volta é o ângulo da pele de frente.
	// A direção vem da malha, antes da câmera e da projeção de textura.
	// A parte inteira de U identifica também o dono do membro no clinch.
	row_dir = vec2(0.);
	athlete = -1.;
	if (UV.x > 1.5) {
		float code = floor(UV.x * .5);
		UV.x -= 2. * code;
		athlete = mod(code - 1., 2.);
		float rot = floor((code - 1.) * .5) * (PI2 / 256.);
		row_dir = vec2(cos(rot), sin(rot));
	}
	turn_a = -1.0;
	if (UV.y > 1.5) {
		float k = floor(UV.y * 0.5);
		UV.y -= 2.0 * k;
		turn_a = (k - 1.0) * 0.001 * PI2;
	}
}

// Distância à cápsula do antebraço. A luva alarga a sombra perto do punho.
float arm_shadow(vec4 ends, vec2 p, float scale) {
	vec2 ab = (ends.zw - ends.xy) / scale;
	vec2 ap = (p - ends.xy) / scale;
	float t = clamp(dot(ap, ab) / max(dot(ab, ab), 0.001), 0., 1.);
	vec2 v = ap - ab * t;
	return 1. - smoothstep(0.018, 0.145 + 0.105 * t * t, dot(v, v));
}
// Distância ao eixo do volume, no espaço do palco, em unidades do rig.
float axis_distance_sq(vec2 p, vec2 a, vec2 b) {
	vec2 span = b - a;
	vec2 delta = p - a;
	float t = clamp(dot(delta,span) / max(0.001,dot(span,span)), 0., 1.);
	vec2 d = (delta - t * span) / max(unit, 0.01);
	return dot(d,d);
}
vec2 plane_slope(vec2 offset, vec2 radius) {
	vec2 v = offset / radius;
	float weight = max(0., 1. - dot(v, v));
	return v * weight * weight;
}
vec3 skull_normal(vec2 local) {
	vec2 p = vec2(2.15 * local.x - 1., 2. * local.y - 1.);
	vec2 arc = (p - vec2(0.09, 0.015)) * vec2(0.84, 0.80);
	vec2 slope = 0.69 * plane_slope(p - vec2(0.52, 0.075), vec2(0.39, 0.24));
	slope -= 0.48 * plane_slope(p - vec2(0.64, -0.073), vec2(0.31, 0.16));
	slope += 0.57 * plane_slope(p - vec2(0.61, -0.295), vec2(0.34, 0.25));
	slope += 0.56 * plane_slope(p - vec2(0.77, 0.78), vec2(0.27, 0.21));
	slope += 0.72 * plane_slope(p - vec2(0.94, 0.17), vec2(0.18, 0.20));
	return vec3(arc + slope, sqrt(max(0.19, 1. - dot(arc, arc))));
}
// A silhueta já varia com a pose. Uma seção cilíndrica pura espalharia
// o mesmo reflexo do punho até a clavícula. Inclinar a normal ao longo
// dos ventres grandes antes de aplicar os detalhes do mapa de músculos.
vec2 anatomy_normal(float panel, float arc, float y) {
	vec2 p = vec2(arc, y);
	if (panel < 0.5) {
		vec2 s = plane_slope(p - vec2(-0.24, 0.283), vec2(0.96, 0.31));
		s += 0.63 * plane_slope(p - vec2(0.61, 0.268), vec2(0.68, 0.195));
		s += 0.40 * plane_slope(p - vec2(0.23, 0.692), vec2(0.83, 0.36));
		return s * vec2(0.26, 0.70);
	}
	if (panel < 1.5) {
		vec2 shoulder = plane_slope(p - vec2(0., 0.117), vec2(1.28, 0.153));
		vec2 arm = plane_slope(p - vec2(0.07, 0.297), vec2(1.31, 0.181));
		vec2 wrist = plane_slope(p - vec2(-0.12, 0.656), vec2(1.19, 0.231));
		return shoulder * vec2(0.21, 1.19) + (arm + wrist) * vec2(0.15, 0.59);
	}
	vec2 quad = plane_slope(p - vec2(0.23, 0.278), vec2(1.24, 0.218));
	vec2 calf = plane_slope(p - vec2(-0.37, 0.66), vec2(1.02, 0.186));
	vec2 knee = plane_slope(p - vec2(0.59, 0.508), vec2(0.7, 0.078));
	return (quad + calf + 0.72*knee) * vec2(0.18, 0.74);
}
// A contração altera a inclinação iluminada sem engrossar a silhueta.
// A inserção, a dobra e o tendão ficam fora do volume que se contrai.
vec2 active_slope(float panel, float arc, float y, vec4 tension) {
	vec2 p = vec2(arc,y);
	if (panel < .5) {
		// Dorsal ao puxar no clinch, serrátil e peitoral no alcance do soco.
		vec2 back = plane_slope(p - vec2(-.39, .392), vec2(.71, .29));
		vec2 chest = plane_slope(p - vec2(.47, .299), vec2(.67, .197));
		return (back * tension.x + chest * tension.y) * vec2(.46,.84);
	}
	if (panel < 1.5) {
		vec2 curl = plane_slope(p - vec2(.39, .32), vec2(.85,.148));
		vec2 push = plane_slope(p - vec2(-.42, .292), vec2(.83,.18));
		return (curl * tension.x + push * tension.y) * vec2(.57,1.19);
	}
	vec2 quad = plane_slope(p - vec2(.32, .28),vec2(.92,.19));
	vec2 ham = plane_slope(p - vec2(-.44, .30),vec2(.87,.15));
	vec2 calf = plane_slope(p - vec2(-.29, .655),vec2(1.09,.125));
	return ((quad + .61*calf)*tension.z + ham*tension.w)*vec2(.42,1.06);
}
float ggx(float nh, float rough) {
	float a2 = rough * rough;
	a2 *= a2;
	float d = nh * nh * (a2 - 1.) + 1.;
	return a2 / (3.14159 * d * d + 0.00001);
}
// Luz difusa que atravessa a pele: o vermelho passa mais longe da sombra do que o verde e o azul.
vec3 flesh(float ndl) {
	vec3 w = vec3(0.20, 0.08, 0.05);
	vec3 v = clamp((vec3(ndl) + w) / (1. + w), 0., 1.);
	return v * mix(v, vec3(1.), 0.62);
}
void fragment() {
	if (abs(TEXTURE_PIXEL_SIZE.x - 1.0 / 896.0) < 0.000001) {
		vec4 atlas = texture(TEXTURE, UV);
		COLOR = tint * atlas;
		float textile_strength = tint.a;
		float h = clamp((ground_y - wpos.y) / (unit * 7.0), -0.2, 1.2);
		float wx = (wpos.x - stage_mid) / max(unit, 0.01);
		vec2 near_hip = abs(hips_x - vec2(wx));
		float blend_side = smoothstep(-1.15, 1.15, near_hip.x - near_hip.y);
		if (athlete >= 0.) { blend_side = athlete; }
		float moisture = mix(sweat, mix(sheen.x, sheen.y, blend_side), ring_light);
		float lit = mix(1., smoothstep(-0.05, 0.9, h), falloff);
		float row = UV.y / TEXTURE_PIXEL_SIZE.y;
		float px = UV.x / TEXTURE_PIXEL_SIZE.x;
		// Derivadas fora da ramificação: na borda de cada ilha há pixels de outro material.
		vec2 uvx = dFdx(UV);
		vec2 uvy = dFdy(UV);
		// Rig2D.NAPE_RECT, na faixa livre sob a mancha radial.
		bool nape = row > 2262. && row < 2310. && px > 776. && px < 832.;
		if ((row > 24.0 && row < 1944.0) || nape) {
			bool head = px >= 768.0 && !nape;
			vec2 local = fract(vec2(px / 128.0, (row - 24.0) / 192.0));
			// Base da superfície na tela: `across` para a borda da frente, `along` para a ponta do membro.
			vec2 across = vec2(uvx.x, uvy.x);
			vec2 along = vec2(uvx.y, uvy.y);
			float len2 = dot(along, along);
			float wide = dot(across, across);
			along *= inversesqrt(max(len2, 0.0000000001));
			vec2 tangent = vec2(along.y, -along.x);
			if (dot(tangent, across) < 0.0) { tangent = -tangent; }
			across = len2 > 0.0000000001 ? tangent : across * inversesqrt(max(wide, 0.0000000001));
			if (athlete >= 0. && dot(row_dir,row_dir) > .01) {
				across = normalize(row_dir);
				vec2 axis = vec2(-across.y, across.x);
				along = axis * (dot(axis,along) < 0. ? -1. : 1.);
			}
			vec4 profile = mix(profile_a, profile_b, blend_side);
			vec3 surface;
			float cavity = 1.;
			float sweat_mask = 1.;
			float joint = 0.;
			float under_cloth = 0.;
			float grazing = 0.;
			vec3 albedo = COLOR.rgb;
			vec2 skin_uv = local * vec2(1.0, 1.5);
			if (head) {
				surface = skull_normal(local);
				sweat_mask = 1.26 - 0.58*smoothstep(0.3, 0.8, local.y);
				albedo = tint.rgb / SHADE_MAX * mix(vec3(1.), atlas.rgb * SHADE_MAX, 0.66);
			} else if (nape) {
				local = (vec2(px, row) - vec2(776., 2262.)) / vec2(56., 48.);
				float x = local.x * 2. - 1.;
				float y = local.y;
				vec2 neck = 0.931 * plane_slope(vec2(x + 0.43 - 1.12 * y, y - 0.55), vec2(0.39, 0.65));
				neck += 0.67 * plane_slope(vec2(x + 0.62, y - 0.78), vec2(0.51, 0.59));
				surface = vec3(vec2(0.82 * x, -0.16 * y) + neck, sqrt(1. - 0.67 * x * x));
				albedo = tint.rgb / SHADE_MAX * mix(vec3(1.), atlas.rgb * SHADE_MAX, 0.5);
				skin_uv = local * 0.55;
			} else {
				float arc = clamp((2.0 * local.x - 1.0) * 0.985, -0.985, 0.985);
				float front = sqrt(1. - arc * arc);
				surface = vec3(arc, 0., front);
				if (turn_a >= 0.) {
					// A pele inteira do membro está aberta no mapa. O ponto visível é o ângulo de frente
					// mais o arco da seção, então o músculo dá a volta quando o corpo gira.
					float bulk = floor((row - 24.) / 384.) * 0.25;
					float female = mod(floor((row - 24.) / 192.), 2.);
					float soft = athlete >= 0. ? profile.y : 0.;
					if (athlete >= 0.) { bulk = profile.x; }
					bool trunk = px < 512.;
					float way = !trunk && turn_a > 3.14159 ? 1. : -1.;
					float ang = turn_a + way * asin(arc);
					float span = PI2;
					if (trunk) {
						span = 3.14159;
						if (ang < 0.) { ang = -ang; way = -way; }
						if (ang > span) { ang = PI2 - ang; way = -way; }
					}
					float panel = trunk ? 0. : (px < 640. ? 1. : 2.);
					// Cobertura analítica da borda na escala real do pixel.
					float pixel = max(.001, sqrt(wide) * 7.);
					float edge = .496 - abs(local.x - .5);
					COLOR.a *= smoothstep(-.28*pixel, .94*pixel, edge);
					grazing = arc*arc;
					if (trunk) {
						under_cloth = smoothstep(.851,.995,local.y);
					} else if (panel < 1.5) {
						under_cloth = smoothstep(.846,.987,local.y);
					}
					vec2 st = vec2((panel * 512. + 16. + 480. * clamp(ang / span, -0.03, 1.03)) / 1536., clamp(local.y, 0.002, 0.998));
					// Texels do mapa por pixel, na direção mais apertada do encurtamento.
					float texel = max((trunk ? 2140. : 1070.) * sqrt(wide), 6200. * sqrt(len2));
					// O abdome se adapta ao flanco. As interseções tendíneas
					// não formam uma grade ortogonal idêntica em todo o elenco.
					float flanks = 0.;
					if (trunk) {
						flanks = smoothstep(.31, .48, local.y) * (1. - smoothstep(.92, 1.76, ang));
						float skew = (profile.z - .5) * .079;
						st.y += flanks * (ang * skew + (.023 - .017*profile.w) * ang*ang);
						st.x += flanks * .015 * (profile.w - .38) * (local.y - .61);
					}
					float spine = trunk ? smoothstep(2.08, 3.07, ang) * smoothstep(.12,.62,local.y) : 0.;
					float mip = clamp(log2(max(texel, .01)) - .18 + .32*flanks + spine, 0., 4.);
					vec3 map = textureLod(sculpt, st, mix(mip, 4., soft*.88)).rgb;
					vec2 slope = (map.rg * 2. - 1.) * 1.2 * vec2(way, 1.);
					// Secos mostram cada feixe; nos pesados e nas mulheres a pele cobre o relevo fino.
					float contour = mix(.82, 1.15, bulk) * (1. - .38*soft);
					float definition = cast_detail ? ring_light * (1. - .82 * soft) : 0.;
					contour *= 1. + .36 * definition;
					surface.xy += anatomy_normal(panel, arc, local.y) * contour;
					if (cast_detail && ring_light > 0. && athlete >= 0.) {
						vec4 load = way > 0. && !trunk ?
							mix(far_a,far_b,athlete) : mix(near_a,near_b,athlete);
						surface.xy += active_slope(panel,arc,local.y,load) * contour;
					}
					float cut = (.48 + .61 * bulk) * (1. - .21*female) * relief_k;
					cut *= 1. + .32 * definition;
					cut *= (1. - .60*soft) * (1. - flanks * (.38 + .24*soft)) * (1. - .71*spine);
					if (!trunk) {
						joint = 1. - smoothstep(0.008, 0.097, abs(local.y - (panel < 1.5 ? 0.52 : 0.50)));
						cut *= 1. - .57*joint;
						// A face interna comprime e a externa forma a ponta
						// do cotovelo ou da patela, sem a quina de um cilindro.
						float inside = panel < 1.5 ? arc : -arc;
						float fold = joint * smoothstep(.04,.84,inside);
						cavity *= 1. - .33*fold;
						surface.z += joint * (.13 + .43 * max(0., -inside));
					}
					sweat_mask = trunk ? 1.19 - 0.48*smoothstep(0.31, 0.82, local.y) :
						(panel < 1.5 ? 1.32 - 0.50*smoothstep(0.13, 0.48, local.y) : 0.86);
					sweat_mask *= 1. - 0.37*joint;
					surface -= slope.x * cut * vec3(front, 0., -arc) + vec3(0., slope.y * cut, 0.);
					cavity *= mix(1., map.b, min(1., .92 * cut));
					albedo = tint.rgb / SHADE_MAX;
					skin_uv = vec2(ang * (trunk ? 1.1 : 0.62), local.y * (trunk ? 2.2 : 3.4));
				}
			}
			skin_uv += profile.zw * 4.;
			float detail = log2(max(0.01, 128. * max(length(uvx) * 7., length(uvy) * 7.)));
			vec3 pores = textureLod(dermis, skin_uv * 1.26, clamp(detail + .73, 0., 7.)).rba - .5;
			vec3 patches = textureLod(dermis, skin_uv * .193, clamp(detail - 1.94, 0., 7.)).rba - .5;
			// O microrrelevo acompanha o tecido. A irregularidade larga
			// modula só uma parte da normal e controla onde o suor se reúne.
			surface.xy += pores.xy * .153 + patches.xy * (head || nape ? .055 : .076);
			float island = clamp(.50 + 1.55 * patches.z + 1.1 * pores.z, 0., 1.);
			vec3 n = normalize(vec3(across * surface.x + along * surface.y, surface.z));
			// A carga comprime a pele junto à luva e inclina a normal na direção do golpe.
			float compression = 0.;
			float exposed = 0.;
			if (pressure.w > 0.) {
				vec2 offset = (wpos - pressure.xy) / max(1., pressure.z);
				float distance_in = dot(offset, pressure_axis);
				float radius2 = dot(offset, offset) + 0.65 * distance_in * distance_in;
				float fall = max(0., 1. - radius2);
				compression = pressure.w * fall * fall;
				exposed = pressure.w * fall * max(0., distance_in);
				n = normalize(n - vec3(offset * compression * 1.8, 0.));
			}
			// Grade de refletores no teto do octógono: um banco à frente, um atrás de cada ombro.
			// Ficam presos na arena, então a luz corre pelo corpo quando a dupla anda ou a câmera gira.
			float lane = clamp(wx / 13.0, -1.0, 1.0) * ring_light;
			float turn = yaw * ring_light;
			vec3 key_l = normalize(vec3(-0.34 - 0.52 * lane - 0.5 * turn, -0.80, 0.50 - 0.30 * turn));
			vec3 top_l = normalize(vec3(0.46 - 0.42 * lane - 0.2 * turn, -0.84, 0.16));
			vec3 back_a = normalize(vec3(-0.80 - 0.2 * lane, -0.52, -0.30));
			vec3 back_b = normalize(vec3(0.82 - 0.2 * lane, -0.50, -0.30));
			// Oclusão junto à lona e entre os dois troncos no clinch.
			float floor_y = mix(ground_y, mix(mat_level.x,mat_level.y,blend_side), ring_light);
			float clearance = (floor_y - wpos.y) / max(unit, 0.01);
			float grounded = smoothstep(-0.14, 0.70, clearance);
			float span_x = abs(hips_x.x - hips_x.y);
			float seam = abs(wx - 0.5 * (hips_x.x + hips_x.y));
			float shade = (1.0 - smoothstep(2.1, 4.3, span_x)) * (1.0 - smoothstep(0.05, 0.78, seam)) * ring_light;
			// Quando os corpos se cruzam, a sombra precisa girar com a coluna,
			// inclusive quando o adversário está deitado ou com o joelho alto.
			// Na face, a base mais próxima pode ser a do outro lutador no clinch.
			float reflected = 1.;
			if (cast_detail && ring_light > 0.) {
				shade = 0.;
				if (span_x < 7.5) {
					vec2 side_a = wpos - crown_a.xy;
					vec2 side_b = wpos - crown_b.xy;
					float owner = head || nape ?
						smoothstep(-.23,.23,(dot(side_a,side_a) - dot(side_b,side_b))/max(unit*unit,.01)) : blend_side;
					vec4 upper = mix(crown_b, crown_a, owner);
					vec4 lower = mix(base_b, base_a, owner);
					vec2 p = wpos + key_l.xy * (0.44 * unit);
					float trunk = axis_distance_sq(p,upper.zw,lower.xy);
					float thigh = axis_distance_sq(p,lower.xy,lower.zw);
					vec2 diff = (p - upper.xy) / max(unit,0.01);
					float mask = max(1. - smoothstep(.17,1.58,trunk), 1. - smoothstep(.095,.90,dot(diff,diff)));
					mask = max(mask, .78 * (1. - smoothstep(.068,.61,thigh)));
					// A contraluz passa pelas bordas livres. O rebote esfria
					// no contato e desaparece no vão entre os troncos.
					shade = mask * (1. - smoothstep(6.2,7.5,span_x));
					reflected -= shade * .24;
				}
				reflected *= .52 + .48 * smoothstep(-.02,.47,clearance);
			}
			// A guarda corta a luz do teto, mas deixa passar a que volta do piso.
			float screen_k = 0.;
			if (ring_light > 0. && (px < 512. || head || nape)) {
				vec2 at = wpos + key_l.xy * (0.31 * unit);
				screen_k = max(arm_shadow(forearm_a, at, unit), arm_shadow(forearm_b, at, unit));
				// O ombro levantado corta a luz na mandíbula. A sombra da
				// cabeça cai no trapézio, sem escurecer o próprio rosto.
				vec4 crown = mix(crown_a, crown_b, blend_side);
				vec2 elbow = mix(forearm_a.xy, forearm_b.xy, blend_side);
				float upper = arm_shadow(vec4(elbow, crown.zw), at, unit * 1.17);
				screen_k = max(screen_k, upper * (head ? .91 : .72));
				if (!head) {
					vec2 occ = (at - crown.xy) / unit;
					screen_k = max(screen_k, .96 * (1. - smoothstep(.122, .61, dot(occ,occ))));
				}
				screen_k *= .37 + .63 * falloff;
			}
			// A pele escondida junto à roupa e a face inferior do volume
			// recebem menos rebote da lona.
			cavity *= 1. - .29 * under_cloth;
			cavity *= 1. - .22 * grazing * smoothstep(-.05,.83,n.y);
			float open_k = (1. - 0.70 * screen_k) * (1. - 0.42 * shade) * mix(0.72, 1., lit) * mix(0.8, 1., cavity);
			// Manchas de sangue sob a pele e sulcos mais quentes que a crista.
			vec3 alb = pow(max(albedo, vec3(0.)), vec3(2.2));
			// O contraste da luz afasta os extremos: a exposição devolve a pele ao tom cadastrado do atleta.
			alb *= clamp(pow(max(dot(alb, vec3(0.30, 0.59, 0.11)), 0.02) / 0.24, -0.26), 0.86, 1.50);
			float flush = .48 * patches.z + .27 * pores.z + .25 * patches.x;
			alb *= 1. + vec3(.14, .38, .45) * flush + pores.x * .089;
			// O rubor é mais visível na maçã do rosto, na ponta das
			// articulações e na pele fina da nuca.
			if (head || nape) {
				float cheek = nape ? .48 : 1. - smoothstep(.024, .23, distance(local, vec2(.77,.57)));
				alb *= 1. + cheek * vec3(.084,-.074,-.101);
			}
			alb *= 1. - vec3(0.026, 0.096, 0.101)*joint;
			alb *= 1. - vec3(.058, .147, .198)*smoothstep(.22, .72, alb.r);
			alb *= mix(vec3(0.70, 0.46, 0.40), vec3(1.), smoothstep(0.25, 0.95, cavity));
			alb *= 1. - vec3(0.18, 0.285, 0.271) * compression;
			alb *= 1. + vec3(0.23, 0.036, 0.021) * exposed;
			float k_l = dot(n, key_l);
			float t_l = dot(n, top_l);
			vec3 light = flesh(k_l) * vec3(1., .928, .825) * 1.36 * open_k;
			light += flesh(t_l) * vec3(.79, .92, 1.) * .29 * open_k;
			float ba = max(dot(n, back_a), 0.);
			float bb = max(dot(n, back_b), 0.);
			light += vec3(.53, .74, 1.) * (ba + bb) * .63 * (1. - .55 * shade);
			// Luz que sobra: teto frio, lona clara devolvendo por baixo e o ginásio de frente.
			// A difusão nos meios-tons retém a cor entre a sombra da
			// guarda e o reflexo frio da lona, inclusive na pele escura.
			float scatter = (1. - smoothstep(0.06, 0.72, abs(k_l))) * open_k;
			light += vec3(0.082, 0.045, 0.029) * scatter;
			vec3 amb = mix(vec3(.071, .087, .117), vec3(.177, .193, .238) * mix(1.13, .72, lit), .5 + .5 * n.y);
			amb += (head ? vec3(0.17, 0.155, 0.14) : vec3(0.075, 0.07, 0.066)) * n.z;
			// A lona devolve um preenchimento frio nas faces voltadas ao piso,
			// mais forte perto dele. A aproximação final corta essa contribuição.
			float bounce = max(n.y,0.) * ring_light * (1. - smoothstep(.55, 6.7,clearance));
			amb += vec3(.071,.088,.117) * bounce;
			amb *= reflected;
			light += amb * 0.86 * cavity * (1. - 0.35 * shade) * mix(0.45, 1., grounded) * (1. - 0.28 * screen_k);
			// O recorte superior recebe o feixe da passarela. Conservar
			// a cor do tecido nos meios-tons entre a luz e a oclusão.
			float crest = smoothstep(.16, .68, -n.y) * (.47 + .53 * grazing);
			light *= mix(.89, 1.16, crest);
			vec3 c = alb * light * mix(1., .9 + .1 * contrast, ring_light);
			// Brilho: a oleosidade da pele espalha, o suor em ilhas concentra.
			float wet = clamp(moisture * sweat_mask * (.24 + 1.46*island + .32*pores.y), 0., 1.) * (1. - .8 * compression);
			vec3 v = vec3(0., 0., 1.);
			float nv = clamp(n.z, .05, 1.);
			float fres = 0.030 + 0.55 * pow(1. - nv, 5.);
			float dry_r = (head ? .64 : .59) + .098 * patches.z;
			float wet_r = mix(.50, .325, wet);
			float kh = max(dot(n, normalize(key_l + v)), 0.);
			float th = max(dot(n, normalize(top_l + v)), 0.);
			float spec_k = (ggx(kh, dry_r) * 0.30 + ggx(kh, wet_r) * wet * 0.62) * max(k_l + 0.1, 0.);
			float spec_t = (ggx(th, dry_r) * 0.22 + ggx(th, wet_r) * wet * 0.50) * max(t_l + 0.1, 0.);
			vec3 spec = (vec3(1.0, 0.95, 0.88) * spec_k + vec3(0.8, 0.9, 1.0) * spec_t) * fres * 2.5 * open_k * cavity;
			// Contraluz rasante dos refletores do fundo: desenha ombro, braço e cabeça contra o escuro.
			float graze = pow(1. - nv, 1.73);
			vec3 cool = vec3(.53, .77, 1.) * ba + vec3(.93,.84,.77) * bb;
			spec += cool * graze * (.34 + .41*wet) * mix(.35, 1., grounded) * (1. - .5*shade);
			spec += vec3(.73,.90,1.) * crest * (.052 + .086 * wet) * open_k;
			float beads = smoothstep(.215, .375, pores.z + .44 * pores.x);
			spec += vec3(.84, .92, 1.) * beads * wet * wet * max(k_l, 0.) * .37 * open_k;
			if (head) { spec *= 0.62; }
			if (nape) { spec *= 0.5; c *= 0.86; }
			// Fileira de luz alta na passarela oposta. O corte alcança a crista
			// do deltoide e o maxilar, mas desaparece nas dobras e sob a guarda.
			if (cast_detail && ring_light > 0.) {
				float ridge = smoothstep(.18,.83,-n.y) * smoothstep(.11,.66,1. - nv);
				float softness = mix(.56,1.,wet);
				spec += vec3(.37,.51,.64) * ridge * softness * cavity * open_k;
				c *= 1. - .24 * (1. - smoothstep(-.42,.56,k_l)) * (1. - .58 * scatter);
				c += alb * vec3(.16,.135,.088) * open_k * max(0.,k_l);
			}
			// O brilho rasante não continua pela pele encostada no adversário.
			spec *= (1. - .48 * shade) * mix(1., .57 + .43 * grounded, ring_light);
			c += spec / (1. + spec*1.58) * (1. - 0.75 * compression) * mix(0.4, 1., ring_light);
			// Ombro de filme: segura a cor da pele no ponto mais claro.
			c *= lift;
			c = c * (1. + 0.10 * c) / (1. + 0.46 * c);
			// Comprimir os canais juntos conserva o tom de pele quando
			// a borda dos dois bancos de luz coincide no ombro.
			float peak = max(c.r, max(c.g, c.b));
			float excess = max(0., peak - 0.67);
			c *= (peak - excess + 0.30 * (1. - exp(-excess / 0.30))) / max(0.0001, peak);
			COLOR.rgb = pow(max(c, vec3(0.)), vec3(0.4545)) * 1.02;
			if (direct_fill) {
				COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * COLOR.rgb * (3. - 2. * COLOR.rgb), 0.10);
			}
		} else if (row >= 1944. && row < 2200. && px >= 768.) {
			// A malha do calção cisalha junto à costura. Filtrar o fio
			// pela projeção da peça impede o moiré em câmera aberta.
			vec2 cloth_pos = vec2(px - 768., row - 1944.);
			float span = max(length(uvx / TEXTURE_PIXEL_SIZE), length(uvy / TEXTURE_PIXEL_SIZE));
			vec2 yarn = textureLod(dermis, cloth_pos * vec2(0.0051, 0.0037), max(0., log2(max(0.01, span)) - 0.91)).rg - 0.5;
			vec2 along = vec2(uvx.y, uvy.y);
			along *= inversesqrt(max(dot(along, along), 0.0000000001));
			vec2 across = vec2(along.y, -along.x);
			if (dot(across, vec2(uvx.x, uvy.x)) < 0.0) { across = -across; }
			// O pano cai em volta da coxa: um cilindro com pregas que nascem no cós e abrem na barra,
			// mais as dobras de tração na virilha. Recebe os mesmos refletores da pele.
			float u = cloth_pos.x / 64. - 1.;
			float v = cloth_pos.y / 256.;
			float drift = sin(cloth_pos.y * 0.021 + 1.7 * u);
			float pleat = cos(5.6 * u + 1.9 * drift + 0.8) * smoothstep(0.04, 0.62, v);
			float pull = cos(cloth_pos.y * 0.075 - 3.4 * u + 1.3 * drift) * (1. - 0.6 * smoothstep(0.2, 0.9, v));
			float arc = clamp(u, -.97, .97);
			// As costuras seguram o tecido. As pregas finas mudam de
			// direção entre a boca da perna e a tração diagonal da virilha.
			float ease = smoothstep(.17, .56, v) * (1. - smoothstep(.83, .99, v));
			float wrinkle = sin(19.7*u + 4.1*drift - 2.2*v)*ease;
			float diagonal = cos(28.1*v + 4.6*u + 3.2*drift) * (1.-v);
			vec3 slope = vec3(across * (arc + .34 * pleat + .19*wrinkle) +
				along * (.33 * pull + .25*diagonal), sqrt(1. - arc * arc) + .12);
			vec3 n = normalize(slope);
			float lane = clamp((wpos.x - stage_mid) / max(unit, 0.01) / 13.0, -1.0, 1.0) * ring_light;
			vec3 key_l = normalize(vec3(-0.34 - 0.52 * lane - 0.5 * yaw * ring_light, -0.80, 0.50));
			float lamp = 1.16 * max(dot(n, key_l) + 0.12, 0.) + 0.26 * max(-n.y, 0.) + 0.16 + 0.12 * n.z;
			// Contraluz rasante na borda, mais forte no cetim que no tecido fosco.
			float edge = pow(1. - max(n.z, 0.), 3.) * 0.42 * step(0.4, abs(u));
			float thread = dot(yarn, vec2(0.10, 0.20));
			float value = (lamp - 0.94) * 0.92 + edge * mix(1., .64, ring_light) + thread;
			value = value > 0. ? value * .31 : value * 1.23;
			// A trama original tem fios de um texel. Na distância de
			// transmissão prevalecem apenas as pregas maiores.
			float fine = COLOR.a * (1. - smoothstep(0.91, 2.8, span));
			float alpha = abs(value) * textile_strength;
			vec3 dye = value > 0. ? vec3(0.81, 0.869, 0.99) : vec3(0.006, 0.009, 0.021);
			COLOR.rgb = mix(COLOR.rgb, dye, alpha / max(0.0001, fine + alpha));
			COLOR.a = fine + alpha;
		} else if (row < 16.) {
			// Peças cilíndricas sem mapa anatômico.
			vec3 t = texture(TEXTURE, UV).rgb;
			float gloss = smoothstep(0.766, 0.957, max(t.r, max(t.g, t.b))) * (0.21 + 0.79 * lit);
			COLOR.rgb += max(vec3(0.), 1. - COLOR.rgb) * vec3(0.59, 0.62, 0.67) * gloss * moisture * COLOR.a;
		}
	}
}
"""

const GRADE := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float bloom = 0.5;
uniform float grain = 0.017;
uniform float vig = 0.34;
uniform vec2 focus = vec2(0.5, 0.58);
uniform float time_s = 0.0;
float hash(vec2 p) {
	return fract(52.982 * fract(dot(p, vec2(0.06711, 0.00584))));
}
vec3 over(vec3 c, float t) {
	float m = max(c.r, max(c.g, c.b));
	return c * smoothstep(t, t + 0.3, m);
}
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	// Reaproveita as quatro amostras do halo para suavizar as diagonais de
	// alto contraste. A placa de placar e os textos são desenhados depois.
	vec2 dp = SCREEN_PIXEL_SIZE * vec2(0.74);
	vec3 nw = texture(screen_tex, SCREEN_UV - dp).rgb;
	vec3 se = texture(screen_tex, SCREEN_UV + dp).rgb;
	dp.y = -dp.y;
	vec3 sw = texture(screen_tex, SCREEN_UV - dp).rgb;
	vec3 ne = texture(screen_tex, SCREEN_UV + dp).rgb;
	vec3 avg = (nw + se + sw + ne) * 0.25;
	vec3 y = vec3(0.25, 0.61, 0.14);
	float a = abs(dot(nw - se, y));
	float b2 = abs(dot(sw - ne, y));
	float staircase = smoothstep(0.08, 0.39, max(a, b2)) * smoothstep(0.0, 0.14, abs(a - b2));
	vec3 tangent = mix(nw + se, sw + ne, smoothstep(-0.07, 0.07, a - b2)) * 0.5;
	c = mix(c, mix(tangent, avg, 0.24), 0.54 * staircase);
	vec3 b = over(avg, 0.70) * 0.72;
	// Preserva a textura no lado iluminado do corpo e no centro da lona.
	c += b * bloom * (1.0 - 0.78 * smoothstep(0.42, 0.96, max(c.r, max(c.g, c.b))));
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// Sombras um pouco frias, luzes quentes (refletor de tungstênio sobre o ginásio escuro).
	c = mix(c * vec3(0.93, 0.98, 1.07), c * vec3(1.032, 1.005, 0.986), smoothstep(0.12, 0.72, l));
	float peak = max(c.r, max(c.g, c.b));
	float excess = max(0.0, peak - 0.74);
	c *= (peak - excess + excess / (1.0 + 1.9 * excess)) / max(peak, 0.0001);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.13) + vec3(0.008, 0.009, 0.013);
	float l2 = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l2), c, 1.035);
	vec2 d = (UV - focus) * vec2(1.2, 1.0);
	c *= 1.0 - vig * smoothstep(0.32, 0.98, length(d));
	float g = hash(floor(FRAGCOORD.xy * 0.5) + fract(time_s * 7.0) * vec2(113.0, 71.0)) - 0.5;
	c += g * grain * (1.0 - 0.6 * l2);
	COLOR = vec4(c, 1.0);
}
"""


static func _make(code: String) -> Shader:
	var s := Shader.new()
	s.code = code
	return s


# Uma única trama pequena para todas as arenas. Os mipmaps evitam moiré ao afastar a câmera.
static var _fabric: ImageTexture


static func _weave() -> ImageTexture:
	if _fabric == null:
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		# Uma máscara contínua para as ilhas de suor. A amostra se repete
		# nas duas direções e reaproveita as leituras da trama e seus mips.
		var pattern := FastNoiseLite.new()
		pattern.seed = 3863
		pattern.frequency = 0.129
		pattern.fractal_octaves = 4
		var film := pattern.get_seamless_image(128, 128)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1709
		var pores := RandomNumberGenerator.new()
		pores.seed = 32103
		for y in 128:
			var thread := rng.randf_range(-0.13, 0.13)
			for x in 128:
				var over := 0.27 if (x + (y >> 1)) % 2 == 0 else 0.73
				img.set_pixel(x, y, Color(rng.randf(), over + thread, pores.randf(), film.get_pixel(x, y).r))
		img.generate_mipmaps()
		_fabric = ImageTexture.create_from_image(img)
	return _fabric


static func dof() -> ShaderMaterial:
	if _sh_dof == null:
		_sh_dof = _make(DOF)
	var m := ShaderMaterial.new()
	m.shader = _sh_dof
	m.set_shader_parameter("cloth", _weave())
	return m


const SCULPT := preload("res://assets/anatomy/sculpt.png")
const RELIEF_K := 1.48


static func actors() -> ShaderMaterial:
	if _sh_actors == null:
		_sh_actors = _make(ACTORS)
	var m := ShaderMaterial.new()
	m.shader = _sh_actors
	m.set_shader_parameter("dermis", _weave())
	m.set_shader_parameter("sculpt", SCULPT)
	m.set_shader_parameter("relief_k", RELIEF_K)
	return m


static func grade() -> ShaderMaterial:
	if _sh_grade == null:
		_sh_grade = _make(GRADE)
	var m := ShaderMaterial.new()
	m.shader = _sh_grade
	return m
