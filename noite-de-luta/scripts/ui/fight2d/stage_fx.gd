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
		lod = mix(lod, max_lod + 1.8 * portrait_lens, seats);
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
		c *= mix(vec3(1.), vec3(0.78, 0.89, 1.075), above * house);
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
// Quanto a altura muda a luz (1 em pé; menos com os dois embolados no chão, que a luz de cima
// pega por inteiro) e quanto brilho de suor (sobe com os rounds).
uniform float falloff = 1.0;
// Quanto a luz de cima clareia quem está no alto (1 = só escurece embaixo, como nos menus).
uniform float lift = 1.025;
uniform bool direct_fill = false;
// Centro físico do octógono, independente do enquadramento da transmissão.
uniform float stage_mid = 0.0;
uniform float ring_light = 0.0;
uniform float sweat = 0.3;
// Posições na lona e suor individual. Em sobreposição a luz varia continuamente.
uniform vec2 hips_x = vec2(-3.0, 3.0);
uniform vec2 sheen = vec2(0.3);
uniform vec4 forearm_a = vec4(0.);
uniform vec4 forearm_b = vec4(0.);
// Centro em pixels do palco, raio e carga remanescente. O contato
// acompanha a pele em vez de ficar parado no ponto onde nasceu o spray.
uniform vec4 pressure = vec4(0.);
uniform vec2 pressure_axis = vec2(1., 0.);
uniform float yaw = 0.;
// Distância à cápsula do antebraço. A luva alarga a sombra perto do punho.
float arm_shadow(vec4 ends, vec2 p, float scale) {
	vec2 ab = (ends.zw - ends.xy) / scale;
	vec2 ap = (p - ends.xy) / scale;
	float t = clamp(dot(ap, ab) / max(dot(ab, ab), 0.001), 0., 1.);
	vec2 v = ap - ab * t;
	return 1. - smoothstep(0.018, 0.145 + 0.105 * t * t, dot(v, v));
}
uniform float contrast = 1.0;
// Relevo fino da anatomia (detail_rig.png, 128 = neutro) por cima dos quadros do body.png: as
// seis primeiras colunas do atlas, nas fileiras 24 a 1943.
uniform sampler2D relief : filter_linear, repeat_disable;
uniform float relief_k = 0.0;
// R e B são os dois eixos do microrrelevo da pele. G contém os fios do tecido.
uniform sampler2D dermis : filter_linear_mipmap, repeat_enable;
// Derivada de uma saliência elíptica com borda suave. A direção local de
// cada plano acompanha o giro da cabeça, enquanto a luz fica na arena.
vec2 plane_slope(vec2 offset, vec2 radius) {
	vec2 v = offset / radius;
	float weight = max(0., 1. - dot(v, v));
	return v * weight * weight;
}
// Uma fibra oblíqua desloca também a componente longitudinal da normal.
// A deriva é a mudança transversal ao longo da peça inteira, em meios diâmetros.
vec2 bundle(vec2 p, vec2 center, vec2 radius, float drift, float aspect) {
	vec2 d = p - center;
	vec2 slope = plane_slope(vec2(d.x - drift * d.y, d.y), radius);
	return vec2(slope.x, slope.y - slope.x * (drift * aspect));
}
// O atlas acompanha o giro do tórax. Cada coluna projeta a linha do
// esterno numa posição diferente, do frontal até a vista das costas.
vec2 trunk_slope(vec2 p, float column) {
	float sternum = 0.075 + 0.563 * column;
	float x = p.x - sternum;
	float y = p.y;
	float side = abs(x);
	float flank = x + 0.804;
	// Sob a escápula o grande dorsal se abre para o braço e se afina
	// junto à cintura. O oblíquo externo cruza no sentido oposto.
	vec2 s = 1.03 * bundle(vec2(flank,y), vec2(-0.25,0.36), vec2(0.56,0.423), 0.86, 0.32);
	s += 0.86 * bundle(vec2(flank,y), vec2(-0.37,0.175), vec2(0.52,0.19), -0.75, 0.32);
	s += 1.04 * bundle(vec2(flank,y), vec2(0.11,0.65), vec2(0.48,0.355), -1.06, 0.32);
	// Triângulo lombar e rebordo da crista ilíaca acima do cós.
	s += 0.65 * bundle(vec2(flank,y), vec2(-0.415,0.723), vec2(0.274,0.328), 0.46, 0.32);
	s += 0.65 * plane_slope(vec2(flank + 0.025, y - 0.864 - 0.22 * flank), vec2(0.439,0.113));
	// As digitações do serrátil são oblíquas, mais curtas no alto.
	vec2 ribs = vec2(flank - 0.102, y - 0.194 * (flank - 0.102));
	s += 0.76 * plane_slope(ribs - vec2(0.063, 0.337), vec2(0.274, 0.076));
	s += 0.72 * plane_slope(ribs - vec2(0.014, 0.405), vec2(0.309, 0.078));
	s += 0.57 * plane_slope(ribs - vec2(-0.053, 0.485), vec2(0.321, 0.093));
	// Dois lados do peitoral e do reto abdominal. O sulco central e
	// as interseções mudam de altura ao virar, sem espelhar os ventres.
	vec2 belly = vec2(side, y - x * 0.042 + side * 0.087);
	vec2 a = 1.12 * plane_slope(belly - vec2(0.366, 0.254), vec2(0.447, 0.195));
	// A prega sob o peitoral se estreita perto do esterno.
	a -= 0.62 * plane_slope(belly - vec2(0.354, 0.37), vec2(0.327,0.068));
	a += 0.74 * bundle(belly, vec2(0.383,0.773), vec2(0.161,0.255), -0.83, 0.32);
	a += 0.95 * plane_slope(belly - vec2(0.154, 0.454), vec2(0.203, 0.126));
	a += 0.92 * plane_slope(belly - vec2(0.176, 0.589), vec2(0.217, 0.133));
	a += 0.67 * plane_slope(belly - vec2(0.151, 0.742), vec2(0.208, 0.162));
	return s + vec2(a.x * smoothstep(-0.069, 0.069, x) * 2. - a.x, a.y);
}
// Planos no referencial de cada membro. A borda anterior do joelho e
// da dobra do cotovelo fica à direita no atlas mesmo com a base invertida.
vec2 limb_slope(vec2 p, bool leg) {
	vec2 slope;
	if (leg) {
		// Vasto lateral, porção distal do quadríceps e patela.
		slope = 1.22 * bundle(p, vec2(-0.072,0.275), vec2(0.734,0.224), 1.46, 0.11);
		slope += 0.824 * bundle(p, vec2(0.469,0.273), vec2(0.355,0.193), -0.98, 0.11);
		slope -= 0.67 * bundle(p, vec2(-0.416,0.351), vec2(0.208,0.175), 1.52, 0.11);
		slope += 1.04 * plane_slope(p - vec2(0.40, 0.39), vec2(0.55, 0.108));
		slope += 0.81 * plane_slope(p - vec2(-0.56, 0.306), vec2(0.397, 0.145));
		slope += 0.87 * plane_slope(p - vec2(-0.066, 0.455), vec2(0.398, 0.079));
		slope += 0.92 * plane_slope(p - vec2(0.455, 0.496), vec2(0.56, 0.069));
		// A fossa poplítea desaparece na sombra da panturrilha.
		slope -= 0.73 * plane_slope(p - vec2(-0.39, 0.497), vec2(0.51, 0.065));
		slope += 1.07 * bundle(p, vec2(-0.327, 0.65), vec2(0.559, 0.164), 0.46, 0.084);
		slope += 0.77 * bundle(p, vec2(0.39, 0.716), vec2(0.301, 0.201), 0.64, 0.061);
		slope += 0.71 * bundle(p, vec2(-0.017, 0.764), vec2(0.385, 0.188), 1.083, 0.061);
	} else {
		// Deltoide arredondado acima da inserção, bíceps e cabeça do tríceps.
		slope = 1.15 * plane_slope(p - vec2(0.04, 0.105), vec2(1.06, 0.163));
		// Os feixes laterais convergem para a inserção no úmero.
		slope += 0.77 * bundle(p, vec2(0.391,0.127), vec2(0.429,0.114), -2.81, 0.139);
		slope += 0.68 * bundle(p, vec2(-0.431,0.144), vec2(0.48,0.154), 2.27, 0.139);
		slope += 1.31 * bundle(p, vec2(0.434,0.287), vec2(0.611,0.181), -0.51, 0.108);
		slope += 1.09 * bundle(p, vec2(-0.447,0.282), vec2(0.654,0.207), 1.37, 0.108);
		slope += 0.94 * bundle(p, vec2(0.043,0.366), vec2(0.323,0.127), -1.26, 0.108);
		slope -= 0.53 * plane_slope(p - vec2(0.441, 0.486), vec2(0.491, 0.068));
		slope += 0.78 * plane_slope(p - vec2(-0.429, 0.511), vec2(0.485, 0.063));
		// O braquiorradial parte do lado externo do cotovelo e se
		// afina em direção ao punho. A sombra acompanha a rotação.
		slope += 1.02 * bundle(p, vec2(0.263,0.641), vec2(0.534,0.185), -1.92, 0.086);
		slope += 0.76 * bundle(p, vec2(-0.376,0.673), vec2(0.562,0.192), 1.17, 0.086);
		slope += 0.6 * bundle(p, vec2(0.149,0.812), vec2(0.252,0.143), -0.91, 0.069);
	}
	return slope;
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
// Uma gota é uma lente. O ponto do refletor ocupa a borda superior
// e a luz refratada se concentra do lado oposto. A posição vem dos
// poros locais da pele, inclusive quando a câmera inverte o eixo.
vec2 sweat_lens(vec2 cell, vec2 axis, float wet, float pixel) {
	vec2 pore = textureLod(dermis, (floor(cell) + 0.5) / 128., 0.).rb;
	float size_k = fract(dot(pore, vec2(31.31, 59.73)));
	vec2 v = (fract(cell) - 0.5 - (pore - 0.5) * 0.58) * vec2(1.06, 0.91);
	v /= 0.076 + 0.103 * size_k;
	// A retenção de água e o raio dos poros não são a mesma
	// grandeza. As gotas menores aparecem antes de o filme se unir.
	float retention = fract(dot(pore, vec2(17.81, 43.37)));
	float density = smoothstep(1. - wet * 0.32, 1.06 - wet * 0.32, retention);
	float cover = 1. - smoothstep(0.29, 1., dot(v,v));
	float light = clamp(dot(v, axis), -1., 1.);
	vec2 focus = v - 0.34 * axis;
	float glint = max(0., 1. - (1. - 0.42 * pixel) * 5.38 * dot(focus, focus));
	float caustic = max(-light, 0.) * cover;
	return vec2(cover, glint * glint + caustic * 0.76) * density;
}
// Distribuição de microfacetas normalizada no ápice. A película
// adere ao relevo da pele sem apagar os meios-tons em contraluz.
float skin_reflection(float h, float roughness2) {
	float k = roughness2 / (1. - (1. - roughness2) * h * h);
	return k * k;
}
varying vec2 wpos;
varying float textile_strength;
void vertex() {
	wpos = VERTEX;
	textile_strength = COLOR.a;
}
void fragment() {
	if (abs(TEXTURE_PIXEL_SIZE.x - 1.0 / 896.0) < 0.000001) {
		float h = clamp((ground_y - wpos.y) / (unit * 7.0), -0.2, 1.2);
		float wx = (wpos.x - stage_mid) / max(unit, 0.01);
		vec2 near_hip = abs(hips_x - vec2(wx));
		float blend_side = smoothstep(-1.15, 1.15, near_hip.x - near_hip.y);
		float moisture = mix(sweat, mix(sheen.x, sheen.y, blend_side), ring_light);
		float lit = smoothstep(-0.05, 0.9, h);
		COLOR.rgb *= mix(1.0, mix(0.86, lift, lit), falloff);
		// Brilho só nas fileiras de volume e nos quadros de anatomia (as lisas, as de borda e as
		// fibras ficam de fora: lá branco é cor, não luz).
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
			vec3 surface;
			float d = 0.;
			if (head) {
				surface = skull_normal(local);
			} else if (nape) {
				local = (vec2(px, row) - vec2(776., 2262.)) / vec2(56., 48.);
				float x = local.x * 2. - 1.;
				float y = local.y;
				vec2 neck = 0.931 * plane_slope(vec2(x + 0.43 - 1.12 * y, y - 0.55), vec2(0.39, 0.65));
				neck += 0.67 * plane_slope(vec2(x + 0.62, y - 0.78), vec2(0.51, 0.59));
				surface = vec3(vec2(0.82 * x, -0.16 * y) + neck, sqrt(1. - 0.84 * x * x));
			} else {
				vec2 texel = vec2(1.0 / 768.0, 1.0 / 1920.0);
				vec2 st = vec2(px, row - 24.0) * texel;
				// O atlas contém sombras da pose neutra. Usar só a
				// oclusão local evita gravar o vinco do cotovelo esticado
				// sobre o braço dobrado. O relevo vem da pose atual.
				float k = relief_k;
				if (px >= 256.0 && px < 384.0) { k *= smoothstep(0.19, 0.41, local.y); }
				if (px >= 512.0) { k *= 1. - smoothstep(0.88, 0.995, local.y); }
				float arc = (2.0 * local.x - 1.0) * 0.973;
				// As extremidades dos ventres musculares viram para a luz
				// e para a lona. A normal deixa de ser a de um cano reto.
				// Duas massas separadas pela articulação. Ao longo de
				// cada ventre o reflexo vira para baixo, em direção à inserção.
				float tilt = px >= 512. ? 0.135 * sin(12.56637 * (local.y - 0.205))
					: 0.123 * sin(6.283185 * (local.y - 0.27));
				float front = sqrt(1. - arc * arc);
				surface = vec3(arc, tilt * front, front);
				// A cobertura subcutânea arredonda o relevo mais cedo
				// nas costelas. Patela e cotovelo preservam a forma óssea.
				float build = floor((row - 24.) / 384.) * 0.25;
				vec2 body = vec2(arc, local.y);
				if (px >= 512.) {
					float joint = 1. - smoothstep(0.022, 0.102, abs(local.y - 0.491));
					float strength = mix(0.396 + 1.291 * build, 0.82, joint);
					// As fibras do atlas cedem lugar aos acidentes ósseos.
					// Evita uma segunda dobra ao flexionar o cotovelo.
					surface.y *= 1. - joint * 0.69;
					k *= 1. - 0.74 * joint;
					surface.xy += limb_slope(body, px >= 640.) * front * strength;
				} else {
					surface.xy += trunk_slope(body, floor(px / 128.)) * front * (0.224 + 1.508 * build);
				}
				float cavity = min(0., texture(relief, st).r - 0.5);
				d = max(-0.102, cavity) * (px >= 512. ? 0.61 : 0.72) * k;
			}
			vec2 across = vec2(uvx.x, uvy.x);
			vec2 along = vec2(uvx.y, uvy.y);
			// A largura varia entre as fileiras do atlas. Usar o gradiente de U
			// diretamente inclinava o reflexo em cada triângulo de uma mesma faixa.
			// A direção transversal é tangente à linha de V constante.
			float len2 = dot(along, along);
			along *= inversesqrt(max(len2, 0.0000000001));
			vec2 tangent = vec2(along.y, -along.x);
			if (dot(tangent, across) < 0.0) { tangent = -tangent; }
			across = len2 > 0.0000000001 ? tangent : across * inversesqrt(max(dot(across, across), 0.0000000001));
			// Poros e pigmento em duas escalas na malha. O nível do mipmap é
			// contínuo inclusive nas bordas e evita cintilação nos planos abertos.
			vec2 skin_uv = vec2(px, row) / 128.;
			// Uma ilha da perna tem o mesmo tamanho de uma do tronco,
			// mas cobre outra área de pele. Medir o pixel já na nova escala.
			vec2 scale = vec2(1.);
			if (!head && !nape) {
				scale = px < 512. ? vec2(1.454, 1.39) : (px < 640. ? vec2(0.684, 1.76) : vec2(0.933, 2.42));
				skin_uv = local * scale * vec2(1.,1.5) + vec2(0.13, 0.17) * floor((row - 24.) / 192.);
			}
			vec2 density = scale / TEXTURE_PIXEL_SIZE;
			float footprint = max(length(uvx * density), length(uvy * density));
			// A nuca ocupa uma ilha menor. Compensar a densidade do
			// atlas para não ampliar os poros ao lado dos do rosto.
			if (nape) {
				skin_uv *= vec2(1.64, 2.13);
				footprint *= 1.91;
			}
			float detail = log2(max(0.01, footprint));
			vec2 pores = textureLod(dermis, skin_uv * 1.36, max(0., detail + 0.45)).rb - 0.5;
			float grain = pores.x;
			float pigment = textureLod(dermis, skin_uv * 0.305, max(0., detail - 1.71)).r - 0.5;
			surface.xy += pores * (head || nape ? 0.147 - 0.055 * moisture : 0.17 - 0.047 * moisture) * (nape ? 0.51 : 1.);
			vec3 n = normalize(vec3(across * surface.x + along * surface.y, surface.z));
			// A carga comprime a pele junto à luva e inclina a normal na
			// direção do golpe. O reflexo acompanha a curvatura resultante.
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
			// Dois refletores fixos no teto. Ao cruzar o centro, a incidência
			// desliza sobre o ombro, sem acompanhar o zoom ou a câmera.
			float lane = clamp(wx / 13.0, -1.0, 1.0) * ring_light;
			float turn = yaw * ring_light;
			vec3 light = normalize(vec3(-0.45 - 0.69 * lane - 0.57 * turn, -0.78 + 0.12 * lit * ring_light, 0.57 - turn * 0.45));
			vec3 back = normalize(vec3(0.82 - 0.61 * lane + 0.22 * turn, -0.51, -0.22 + 0.82 * turn));
			float key_power = 1.0 - lane * 0.27;
			float fill_power = 1.0 + lane * 0.32;
			float incidence = dot(n, light);
			float diffuse = clamp((incidence + 0.21) / 1.21, 0.0, 1.0) * key_power;
			float fresnel = pow(1.0 - max(n.z, 0.0), 2.0);
			float kicker = max(dot(n, back), 0.0);
			// A luz rebatida na lona some na região de contato.
			float occlusion = smoothstep(-0.012, 0.105, h);
			COLOR.rgb *= mix(1.0, 0.76 + 0.24 * occlusion, ring_light);
			// A sombra de contato cresce entre os dois troncos no clinch.
			// O rebote quente da lona dá volume sob o peitoral e os braços.
			float span = abs(hips_x.x - hips_x.y);
			float seam = abs(wx - 0.5 * (hips_x.x + hips_x.y));
			float shade = (1.0 - smoothstep(2.1, 4.3, span)) * (1.0 - smoothstep(0.05, 0.78, seam));
			// A guarda corta a luz direta e o reflexo, mas deixa a luz do piso.
			float screen_k = 0.;
			if (ring_light > 0. && (px < 512. || head)) {
				vec2 at = wpos + light.xy * (0.31 * unit);
				screen_k = max(arm_shadow(forearm_a, at, unit), arm_shadow(forearm_b, at, unit)) * falloff;
			}
			float key = mix(0.5, min(1.0, diffuse), contrast);
			vec3 tone = mix(vec3(0.54, 0.59, 0.68), vec3(1.244, 1.217, 1.18), key);
			// Os contornos que viram para longe da luz recebem menos
			// claridade de frente. Conserva a tonalidade da pele.
			float edge_away = (1. - smoothstep(0.23, 0.74, n.z)) * (1. - diffuse);
			tone *= 1. - 0.176 * edge_away * ring_light;
			// Difusão quente nos meios-tons e nas regiões em penumbra.
			tone += vec3(0.082, 0.028, 0.014) * (1. - abs(2. * key - 1.));
			tone *= 1. - ring_light * (0.145 * shade * (1. - 0.6 * diffuse) + 0.22 * screen_k);
			tone += vec3(0.095, 0.065, 0.045) * max(n.y, 0.) * occlusion * (1. - lit * 0.63);
			// A lona devolve luz difusa às sombras do rosto e do tronco.
			// O reforço cai nos tons claros e na pele escondida pela guarda.
			float dark = 1. - smoothstep(0.16, 0.59, dot(COLOR.rgb, vec3(0.23,0.64,0.13)));
			float fill = ring_light * dark * occlusion * (1. - screen_k) * (0.32 + 0.68 * lit);
			tone += vec3(0.159, 0.138, 0.118) * fill;
			// O retrato de perfil já traz a luz de base do rosto no atlas.
			if (head) {
				tone = mix(vec3(1.045, 1.019, 1.005), tone, 0.57);
				// A parte de baixo do queixo se aproxima do pescoço
				// ao recolher a cabeça atrás da guarda.
				float tuck = smoothstep(-0.28, 0.58, across.y);
				tone *= 1. - smoothstep(0.74, 0.99, local.y) * (0.066 + 0.116 * tuck);
			}
			if (nape) {
				tone = mix(vec3(0.931, 0.901, 0.903), tone, 0.413 + 0.242 * ring_light);
				grain *= 0.46;
				pigment *= 0.46;
			}
			tone *= 1. + vec3(0.056, 0.129, 0.147) * pigment + grain * (head ? 0.091 : 0.133);
			// A superfície em contato perde luz direta e parte do suor.
			// A área contígua conserva o rubor e a luz rasante do refletor.
			tone *= 1. - vec3(0.18, 0.285, 0.271) * compression;
			tone *= 1. + vec3(0.23, 0.036, 0.021) * exposed;
			COLOR.rgb *= tone * (1. + d);
			// Reflexo difuso do estrato córneo e reflexo mais estreito do suor.
			// A água se acumula em ilhas. O brilho não depende da cor da pele.
			float wetness = clamp(moisture * (0.88 + 0.89 * pigment + 0.72 * grain), 0., 1.);
			wetness *= 1. - 0.8 * compression;
			float nh = max(dot(n, normalize(light + vec3(0., 0., 1.))), 0.);
			float bh = max(dot(n, normalize(back + vec3(0., 0., 1.))), 0.);
			float sheen_k;
			if (head) {
				sheen_k = (0.059 + 0.047 * wetness) * pow(nh, 9.);
				sheen_k += wetness * pow(nh, 48.) * (0.294 + 0.34 * grain);
			} else {
				float wet_roughness = mix(0.148, 0.048, wetness);
				sheen_k = 0.136 * skin_reflection(nh, 0.434)
					+ wetness * (0.35 + 0.43 * grain) * skin_reflection(nh,wet_roughness);
			}
			float bead = smoothstep(0.284, 0.465, grain) * wetness * wetness;
			sheen_k += bead * smoothstep(0.6, 0.98, nh) * 0.29;
			vec3 glow = vec3(1., 0.956, 0.89) * sheen_k * key_power * (1. - 0.81 * screen_k);
			// Recorte frio na silhueta oposta, atenuado no contato e junto à lona.
			float rim = kicker * (0.166 + 0.56 * fresnel) + (head ? pow(bh, 28.) : skin_reflection(bh, 0.106)) * (0.086 + 0.41 * wetness);
			glow += vec3(0.53, 0.663, 0.84) * fill_power * rim * (0.55 + 0.45 * ring_light);
			glow *= (1. - shade * ring_light * 0.37) * (0.71 + 0.29 * occlusion);
			float bounce = max(n.y, 0.) * (1. - 0.67 * lit) * ring_light * occlusion;
			glow += vec3(0.088, 0.070, 0.054) * bounce;
			// Um reflexo largo vem do banco de luz da lateral do octógono.
			float bank = max(dot(n, normalize(vec3(0.64 - lane * 0.32, -0.22, 0.78))), 0.);
			glow += vec3(0.88, 0.93, 1.) * ring_light * pow(bank, 24.) * (0.029 + 0.158 * wetness) * (1. - 0.68 * screen_k);
			glow *= 1. - 0.75 * compression;
			glow += vec3(0.51, 0.59, 0.67) * exposed * wetness * max(kicker, diffuse);
			if (!head) {
				// A passagem do refletor ao rebote da lona é mais quente
				// que a contraluz. Sob o suor a cor absorve um pouco de luz.
				vec2 skin = nape ? vec2(13., 17.) : vec2(20.,30.) * scale;
				vec2 patches = textureLod(dermis, skin_uv * 0.114, max(0., detail - 3.12)).rb - 0.5;
				float scatter = 1. - smoothstep(0., 0.66, abs(incidence));
				float damp = smoothstep(0.11, 0.94, moisture + 0.57 * patches.y + 0.24 * pigment);
				float penumbra = 1. - smoothstep(-0.23, 0.62, incidence);
				COLOR.rgb *= vec3(1.012, 0.996, 0.965) + vec3(0.091, -0.019, -0.047) * scatter;
				COLOR.rgb *= 1. - (0.16 - 0.063 * dark) * penumbra - 0.073 * damp;
				COLOR.rgb *= 1. + vec3(0.043, 0.142, 0.157) * patches.x;
				// As gotas menores desaparecem já no plano geral. O filme
				// úmido persiste nas superfícies que recebem luz rasante.
				float closeup = 1. - smoothstep(0.73, 2.58, footprint);
				if (closeup * moisture > 0.053) {
					vec2 axis = vec2(dot(light.xy, across), dot(light.xy, along));
					vec2 lens = sweat_lens(local * skin, axis, moisture, 1. - closeup) * closeup * moisture;
					COLOR.rgb *= 1. - 0.292 * lens.x;
					glow += vec3(1., 0.976, 0.947) * lens.y * (0.37 + 1.64 * diffuse) * (1. - screen_k);
				}
				float gleam = skin_reflection(nh, mix(0.23,0.127,damp)) * (1. - screen_k);
				glow += vec3(1., 0.957, 0.908) * gleam * damp * (0.16 + 0.26 * grain);
				glow += vec3(0.44, 0.59, 0.77) * kicker * (0.047 + 0.134 * damp);
				if (nape) {
					// A cabeça intercepta a maior parte da luz de cima.
					COLOR.rgb *= 0.824 + 0.134 * local.y;
					glow *= 0.27 + 0.33 * local.y;
				}
			}
			COLOR.rgb += max(vec3(0.), 1. - COLOR.rgb) * glow * COLOR.a;
			// Nos perfis sem correção de cor em tela cheia, a luz
			// rebatida é calculada aqui sem copiar outro quadro.
			if (direct_fill) {
				float mask = smoothstep(.014,.116,COLOR.r-COLOR.b);
				vec3 amber = vec3(.054,.021,.006);
				vec3 reflected = vec3(.019,.034,.063)*dark;
				float exposed_skin = mask*(.73+.27*occlusion)*(1.-.36*screen_k);
				COLOR.rgb += max(vec3(0.),1.-COLOR.rgb)*exposed_skin*(amber+reflected);
				if (head) {
					COLOR.rgb *= 1.+(.061+.136*dark)*exposed_skin;
				}
			}
		} else if (row >= 1944. && row < 2200. && px >= 768.) {
			// A malha do calção cisalha junto à costura. Filtrar o fio
			// pela projeção da peça impede o moiré em câmera aberta.
			vec2 cloth_pos = vec2(px - 768., row - 1944.);
			float span = max(length(uvx / TEXTURE_PIXEL_SIZE), length(uvy / TEXTURE_PIXEL_SIZE));
			vec2 yarn = textureLod(dermis, cloth_pos * vec2(0.0051, 0.0037), max(0., log2(max(0.01, span)) - 0.91)).rg - 0.5;
			vec2 along = vec2(uvx.y, uvy.y);
			along *= inversesqrt(max(dot(along, along), 0.0000000001));
			float light = dot(along, vec2(-0.42, -0.88));
			float bias = sin(cloth_pos.y * 0.035 + cloth_pos.x * 0.022);
			float ridge = sin(cloth_pos.y * 0.102 + cloth_pos.x * 0.021 + bias * 2.74);
			float thread = dot(yarn, vec2(0.126, 0.26));
			float lobe = ridge * (0.071 - 0.044 * light) + bias * 0.055;
			float value = lobe + thread;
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
		if (row < 16. || (row > 24. && row < 1944.) || nape) {
			// Curva de ombro contínua para manter cor nos pontos mais luminosos.
			float peak = max(COLOR.r, max(COLOR.g, COLOR.b));
			float excess = max(0., peak - 0.84);
			COLOR.rgb *= (peak - excess + excess / (1. + 2.65 * excess)) / max(peak, 0.0001);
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
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1709
		var pores := RandomNumberGenerator.new()
		pores.seed = 32103
		for y in 128:
			var thread := rng.randf_range(-0.13, 0.13)
			for x in 128:
				var over := 0.27 if (x + (y >> 1)) % 2 == 0 else 0.73
				img.set_pixel(x, y, Color(rng.randf(), over + thread, pores.randf()))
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


const RELIEF := preload("res://assets/anatomy/detail_rig.png")
const RELIEF_K := 0.8


static func actors() -> ShaderMaterial:
	if _sh_actors == null:
		_sh_actors = _make(ACTORS)
	var m := ShaderMaterial.new()
	m.shader = _sh_actors
	m.set_shader_parameter("dermis", _weave())
	m.set_shader_parameter("relief", RELIEF)
	m.set_shader_parameter("relief_k", RELIEF_K)
	return m


static func grade() -> ShaderMaterial:
	if _sh_grade == null:
		_sh_grade = _make(GRADE)
	var m := ShaderMaterial.new()
	m.shader = _sh_grade
	return m
