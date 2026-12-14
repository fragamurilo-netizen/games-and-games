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
// Centro e chão no quadro, unidade em pixels e avanço da câmera em U.
uniform vec4 floor_view = vec4(0.);
uniform vec2 viewport_size = vec2(1.);
uniform vec4 lens = vec4(34., 10.35, 15.4, 0.);
uniform vec2 turn = vec2(1., 0.);
uniform sampler2D cloth : filter_linear_mipmap, repeat_enable;
uniform float house = 0.;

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
	float cloth_value = dot(fine, vec2(0.071, 0.066)) + 0.027 * chalk;
	// Queda de luz da bateria sobre o perímetro, com sombra curta sob o rodapé.
	float pool = 1.0 - smoothstep(0.21, 0.97, edge);
	float rim = smoothstep(0.73, 0.99, edge) * (1.0 - 0.76 * lens.w);
	// Bancos cruzados de refletores. A variação fica no espaço da arena
	// e acompanha a rotação, inclusive na câmera rente à grade.
	vec2 beam = (pos + pos.yx * vec2(0.36, -0.36)) / lens.z;
	vec2 fill = max(vec2(0.), 1. - 2.6 * (beam - vec2(0.22, -0.28)) * (beam - vec2(0.22, -0.28)));
	vec3 key = vec3(1.034, 1.028, 1.015) - (1. - fill.x * fill.y) * vec3(0.043, 0.026, 0.009);
	vec3 out_c = src * mix(vec3(0.76, 0.81, 0.86), key, pool);
	out_c *= 1.0 - (0.22 * rim + 0.20 * smoothstep(0.94, 1.0, edge));
	out_c += cloth_value * (0.36 + 0.64 * mark);
	return mix(src, out_c, 1.0 - smoothstep(0.99, 1.002, edge));
}
void fragment() {
	float lod = 0.0;
	if (UV.y < y_feet) {
		float k = clamp((y_feet - UV.y) / max(0.001, y_feet - y_base), 0.0, 1.0);
		lod = 0.56 * k * k + 0.77 * smoothstep(0.61, 1.0, k) * house;
		lod = mix(lod, max_lod, 1.0 - smoothstep(y_top - 0.14, y_top + 0.03, UV.y));
	}
	vec3 c;
	if (lod < 0.05) {
		c = texture(screen_tex, SCREEN_UV).rgb;
	} else {
		// Cinco leituras bilineares em cruz girada. Não gera a pirâmide de
		// texturas da tela inteira para desfocar apenas a arquibancada.
		vec2 px = SCREEN_PIXEL_SIZE * (0.44 + 0.74 * lod);
		vec2 u = px * vec2(1.0, 0.42);
		vec2 v = px * vec2(-0.42, 1.0);
		c = texture(screen_tex, SCREEN_UV).rgb * 0.28;
		c += (texture(screen_tex, SCREEN_UV + u).rgb + texture(screen_tex, SCREEN_UV - u).rgb) * 0.18;
		c += (texture(screen_tex, SCREEN_UV + v).rgb + texture(screen_tex, SCREEN_UV - v).rgb) * 0.18;
	}
	if (floor_view.z > 0.) {
		float above = 1.0 - smoothstep(y_top - 0.14, y_base, UV.y);
		c *= mix(vec3(1.), vec3(0.76, 0.86, 1.035), above * house);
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
// Centro físico do octógono, independente do enquadramento da transmissão.
uniform float stage_mid = 0.0;
uniform float ring_light = 0.0;
uniform float sweat = 0.3;
// Posições na lona e suor individual. Em sobreposição a luz varia continuamente.
uniform vec2 hips_x = vec2(-3.0, 3.0);
uniform vec2 sheen = vec2(0.3);
uniform vec4 forearm_a = vec4(0.);
uniform vec4 forearm_b = vec4(0.);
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
varying vec2 wpos;
void vertex() {
	wpos = VERTEX;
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
		if (relief_k > 0.0 && row > 24.0 && row < 1944.0 && px < 768.0) {
			vec2 local = fract(vec2(px / 128.0, (row - 24.0) / 192.0));
			vec2 texel = vec2(1.0 / 768.0, 1.0 / 1920.0);
			vec2 st = vec2(px, row - 24.0) * texel;
			float d = (texture(relief, st).r - 0.5) * 2.0 * relief_k;
			// Diferenças centrais dentro da mesma peça, mesmo em cotovelos dobrados.
			vec2 delta = texel * min(vec2(2.0), max(vec2(0.0), min(local, 1.0 - local) * vec2(128.0, 192.0) - 0.5));
			float du = texture(relief, st + vec2(delta.x, 0.0)).r - texture(relief, st - vec2(delta.x, 0.0)).r;
			float dv = texture(relief, st + vec2(0.0, delta.y)).r - texture(relief, st - vec2(0.0, delta.y)).r;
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
			// O arco da seção dá o volume maior. O relevo gira junto com os músculos.
			float arc = (2.0 * local.x - 1.0) * 0.93;
			float amp = (px >= 512.0 ? 1.8 : 2.25) * relief_k;
			if (px >= 256.0 && px < 384.0) { amp *= smoothstep(0.19, 0.35, local.y); }
			vec3 n = normalize(vec3(across * (arc - amp * du) - along * (amp * dv), sqrt(1.0 - arc * arc)));
			// Dois refletores fixos no teto. Ao cruzar o centro, a incidência
			// desliza sobre o ombro, sem acompanhar o zoom ou a câmera.
			float lane = clamp(wx / 13.0, -1.0, 1.0) * ring_light;
			float turn = yaw * ring_light;
			vec3 light = normalize(vec3(-0.45 - 0.69 * lane - 0.57 * turn, -0.78 + 0.12 * lit * ring_light, 0.57 - turn * 0.45));
			vec3 back = normalize(vec3(0.82 - 0.61 * lane + 0.22 * turn, -0.51, -0.22 + 0.82 * turn));
			float key_power = 1.0 - lane * 0.27;
			float fill_power = 1.0 + lane * 0.32;
			float diffuse = clamp((dot(n, light) + 0.22) / 1.22, 0.0, 1.0);
			vec3 half_ray = normalize(light + vec3(0., 0., 1.));
			float spec = pow(max(dot(n, half_ray), 0.0), mix(19.0, 42.0, moisture));
			float fresnel = pow(1.0 - max(n.z, 0.0), 2.0);
			float kicker = max(dot(n, back), 0.0);
			float wet = pow(max(dot(n, normalize(back + vec3(0., 0., 1.))), 0.0), 42.0);
			// Microtextura presa ao corpo. Atenuação na minificação, para evitar cintilação.
			vec2 grain_uv = floor(vec2(px, row) * 1.17);
			vec3 pore = fract(grain_uv.xyx * vec3(0.1031, 0.1030, 0.0973));
			pore += dot(pore, pore.yzx + 33.33);
			float grain = fract((pore.x + pore.y) * pore.z) - 0.5;
			float detail = 1.0 - smoothstep(1.0, 4.2, length((abs(uvx) + abs(uvy)) / TEXTURE_PIXEL_SIZE));
			diffuse *= key_power;
			// A luz rebatida na lona some na região de contato.
			float occlusion = smoothstep(-0.012, 0.105, h);
			COLOR.rgb *= mix(1.0, 0.76 + 0.24 * occlusion, ring_light);
			// A sombra de contato cresce entre os dois troncos no clinch.
			// O rebote quente da lona dá volume sob o peitoral e os braços.
			float span = abs(hips_x.x - hips_x.y);
			float seam = abs(wx - 0.5 * (hips_x.x + hips_x.y));
			float shade = (1.0 - smoothstep(2.1, 4.3, span)) * (1.0 - smoothstep(0.05, 0.78, seam));
			float key = mix(0.5, min(1.0, diffuse), contrast);
			vec3 tone = mix(vec3(0.624, 0.677, 0.757), vec3(1.24, 1.196, 1.158), key);
			tone += vec3(0.079, 0.056, 0.036) * max(n.y, 0.0) * occlusion * (1.0 - lit * 0.63);
			tone *= 1.0 - 0.16 * ring_light * shade * (1.0 - 0.6 * diffuse);
			// Luz rasante nas inserções. O tom quente se conserva na transição
			// para a sombra e um refletor oposto separa a silhueta da grade.
			tone += vec3(0.055, 0.018, 0.012) * (1.0 - abs(2.0 * key - 1.0)) * ring_light;
			COLOR.rgb *= tone + 0.068 * grain * detail;
			vec3 glow = vec3(1.0, 0.92, 0.85) * spec * (0.051 + moisture * 0.39) * key_power;
			glow += vec3(0.64, 0.78, 1.0) * fill_power * (kicker * (0.079 + fresnel * 0.41) +
				wet * ring_light * (0.03 + moisture * 0.32) * (1.0 + 0.48 * grain * detail));
			// Microgotas em coordenadas da malha, sem ruído preso à câmera.
			float bead = smoothstep(0.38, 0.492, grain) * detail * moisture * moisture;
			float gloss_strip = smoothstep(0.68, 0.99, dot(n, half_ray));
			glow += vec3(0.67, 0.84, 0.99) * bead * (gloss_strip * 0.31 + kicker * 0.16) * ring_light;
			glow += vec3(0.056, 0.075, 0.096) * kicker * fresnel * occlusion * ring_light;
			// Reflexo comprido dos painéis de luz no contorno dos ombros.
			float strip = max(0.0, 1.0 - abs(n.x - 0.67 + lane * 0.15) * 4.3);
			glow += vec3(0.12, 0.16, 0.21) * strip * strip * lit * moisture * ring_light * max(0.0, 0.65 - n.y);
			COLOR.rgb += max(vec3(0.0), 1.0 - COLOR.rgb) * glow * COLOR.a;
			// A cava ausente no modelo de perfil não deve reaparecer no
			// relevo fino. A luz aqui vem da superfície da escápula.
			if (px >= 256.0 && px < 384.0) {
				d *= smoothstep(0.19, 0.35, local.y);
			}
			// Luz fria de recorte no limite da pele. As últimas linhas de
			// pernas e antebraços recebem a luz mais difusa refletida na lona.
			float side = abs(2.0 * local.x - 1.0);
			float edge = smoothstep(0.78, 0.99, side) * (0.33 + lit * 0.67);
			// Refletores em dois ângulos: recorte frio, preenchimento mais
			// quente no lado oposto e luz difusa refletida pelo piso.
			vec3 rim = mix(vec3(1.0, 0.86, 0.70), vec3(0.67, 0.81, 1.0), smoothstep(-0.52, 0.22, n.x + 0.26 * lane));
			float rim_k = (0.09 + 0.25 * max(0., n.x - 0.42*n.y) * ring_light);
			COLOR.rgb += max(vec3(0.0), rim - COLOR.rgb) * edge * rim_k;
			// Fonte larga sobre a curvatura, com queda sob a axila e a guarda.
			vec3 half_panel = normalize(vec3(-0.22 - 0.38 * lane, -0.44, 0.87));
			float panel = pow(max(dot(n, half_panel), 0.0), 9.0) * lit;
			float exposure = 1.0 - smoothstep(0.15, 0.76, COLOR.g);
			float energy = (0.036 + 0.075 * exposure + 0.064 * moisture) * (1.0 - shade * 0.55);
			COLOR.rgb += (1.0 - COLOR.rgb) * vec3(1., 0.972, 0.925) * panel * energy * ring_light;
			if (px >= 512.0) {
				d *= 0.65 * (1.0 - smoothstep(0.88, 0.995, local.y));
			}
			// O sulco escurece; o alto do músculo clareia mais onde a pele é escura e quase nada onde
			// já é clara (a pele clara não estoura).
			if (d < 0.0) {
				COLOR.rgb *= 1.0 + d;
			} else {
				COLOR.rgb += (vec3(1.0) - clamp(COLOR.rgb, 0.0, 1.0)) * d;
			}
			// Luz difusa da lona nas faces voltadas para baixo. No tronco a
			// guarda intercepta o refletor, inclusive no contato entre atletas.
			float bounce = max(n.y, 0.) * (1. - 0.67 * lit) * ring_light * (0.65 + 0.35 * occlusion);
			COLOR.rgb += vec3(0.091, 0.070, 0.054) * bounce * (1. - COLOR.rgb) * COLOR.a;
			if (ring_light > 0. && px < 512.) {
				vec2 at = wpos + light.xy * (0.31 * unit);
				float shadow = max(arm_shadow(forearm_a, at, unit), arm_shadow(forearm_b, at, unit));
				COLOR.rgb *= 1. - vec3(0.22, 0.24, 0.23) * shadow * falloff;
			}
		}
		if (row < 16.0 || (row > 24.5 && row < 1943.5)) {
			vec4 t = texture(TEXTURE, UV);
			float m = max(t.r, max(t.g, t.b));
			// Luz difusa da lona por baixo. A reflexão especular usa o quanto
			// ainda cabe em cada canal, inclusive em peles muito claras.
			float luma = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
			float bounce = smoothstep(0.03, 0.23, luma) * (1.0 - smoothstep(0.25, 0.66, luma));
			COLOR.rgb += vec3(0.052, 0.043, 0.045) * bounce * (1.0 - 0.35 * lit);
			float gloss = smoothstep(0.766, 0.957, m) * (0.21 + 0.79 * lit);
			// A luz de suor acompanha o relevo do músculo e perde intensidade
			// gradualmente antes de apagar a cor nos tons de pele mais claros.
			gloss *= 1.0 - 0.76 * smoothstep(0.46, 0.86, luma);
			vec3 room = max(vec3(0.0), vec3(1.0) - COLOR.rgb);
			COLOR.rgb += room * vec3(0.82, 0.87, 0.94) * gloss * moisture * COLOR.a;
			float peak = max(COLOR.r, max(COLOR.g, COLOR.b));
			float excess = max(0.0, peak - 0.81);
			COLOR.rgb /= 1.0 + 1.65 * excess * excess;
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
		for y in 128:
			var thread := rng.randf_range(-0.13, 0.13)
			for x in 128:
				var over := 0.27 if (x + (y >> 1)) % 2 == 0 else 0.73
				img.set_pixel(x, y, Color(rng.randf(), over + thread, 0.5))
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
	m.set_shader_parameter("relief", RELIEF)
	m.set_shader_parameter("relief_k", RELIEF_K)
	return m


static func grade() -> ShaderMaterial:
	if _sh_grade == null:
		_sh_grade = _make(GRADE)
	var m := ShaderMaterial.new()
	m.shader = _sh_grade
	return m
