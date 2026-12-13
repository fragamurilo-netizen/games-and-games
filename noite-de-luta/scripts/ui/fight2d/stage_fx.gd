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
void fragment() {
	float lod = 0.0;
	if (UV.y < y_feet) {
		float k = clamp((y_feet - UV.y) / max(0.001, y_feet - y_base), 0.0, 1.0);
		lod = 0.85 * k * k;
		lod = mix(lod, max_lod, 1.0 - smoothstep(y_top - 0.14, y_top + 0.03, UV.y));
	}
	if (lod < 0.05) {
		COLOR = vec4(texture(screen_tex, SCREEN_UV).rgb, 1.0);
	} else {
		// Cinco leituras bilineares em cruz girada. Não gera a pirâmide de
		// texturas da tela inteira para desfocar apenas a arquibancada.
		vec2 px = SCREEN_PIXEL_SIZE * (0.44 + 0.74 * lod);
		vec2 u = px * vec2(1.0, 0.42);
		vec2 v = px * vec2(-0.42, 1.0);
		vec3 c = texture(screen_tex, SCREEN_UV).rgb * 0.28;
		c += (texture(screen_tex, SCREEN_UV + u).rgb + texture(screen_tex, SCREEN_UV - u).rgb) * 0.18;
		c += (texture(screen_tex, SCREEN_UV + v).rgb + texture(screen_tex, SCREEN_UV - v).rgb) * 0.18;
		COLOR = vec4(c, 1.0);
	}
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
			across *= inversesqrt(max(dot(across, across), 0.0000000001));
			along *= inversesqrt(max(dot(along, along), 0.0000000001));
			// O arco da seção dá o volume maior. O relevo gira junto com os músculos.
			float arc = (2.0 * local.x - 1.0) * 0.93;
			float amp = (px >= 512.0 ? 2.3 : 2.9) * relief_k;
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
			float grain = fract(52.982 * fract(dot(grain_uv, vec2(0.06711, 0.00584)))) - 0.5;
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
			vec3 tone = mix(vec3(0.76, 0.78, 0.84), vec3(1.19, 1.15, 1.09), key);
			tone += vec3(0.079, 0.056, 0.036) * max(n.y, 0.0) * occlusion * (1.0 - lit * 0.63);
			tone *= 1.0 - 0.16 * ring_light * shade * (1.0 - 0.6 * diffuse);
			COLOR.rgb *= tone + 0.038 * grain * detail;
			vec3 glow = vec3(1.0, 0.92, 0.85) * spec * (0.075 + moisture * 0.43) * key_power;
			glow += vec3(0.64, 0.78, 1.0) * fill_power * (kicker * (0.13 + fresnel * 0.56) +
				wet * ring_light * (0.03 + moisture * 0.36) * (1.0 + grain * detail));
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
			vec3 rim = vec3(0.67, 0.78, 0.94);
			COLOR.rgb += max(vec3(0.0), rim - COLOR.rgb) * edge * 0.12;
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
			float bounce = max(n.y, 0.) * (1. - 0.67 * lit) * ring_light;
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
	// Reconstrói o halo curto dos refletores sem uma segunda cadeia de mipmaps.
	vec2 dp = SCREEN_PIXEL_SIZE * vec2(1.65, 1.2);
	vec3 halo = texture(screen_tex, SCREEN_UV + dp).rgb + texture(screen_tex, SCREEN_UV - dp).rgb;
	dp.y = -dp.y;
	halo += texture(screen_tex, SCREEN_UV + dp).rgb + texture(screen_tex, SCREEN_UV - dp).rgb;
	vec3 b = over(halo * 0.25, 0.66) * 0.86;
	// Preserva a textura no lado iluminado do corpo e no centro da lona.
	c += b * bloom * (1.0 - 0.78 * smoothstep(0.42, 0.96, max(c.r, max(c.g, c.b))));
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// Sombras um pouco frias, luzes quentes (refletor de tungstênio sobre o ginásio escuro).
	c = mix(c * vec3(0.93, 0.98, 1.07), c * vec3(1.05, 1.0, 0.93), smoothstep(0.12, 0.72, l));
	float peak = max(c.r, max(c.g, c.b));
	float excess = max(0.0, peak - 0.74);
	c *= (peak - excess + excess / (1.0 + 1.9 * excess)) / max(peak, 0.0001);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.16) + vec3(0.008, 0.009, 0.013);
	float l2 = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l2), c, 1.08);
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


static func dof() -> ShaderMaterial:
	if _sh_dof == null:
		_sh_dof = _make(DOF)
	var m := ShaderMaterial.new()
	m.shader = _sh_dof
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
