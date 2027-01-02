@tool
class_name BodyView
extends Control
## Corpo inteiro do lutador, de frente, como na pesagem: calção e equipamento de MMA ou boxe.
## O físico vem do mesmo FaceGen do retrato (categoria, músculo, gordura, trapézio,
## tatuagens) e a altura em cm define o tamanho no quadro (dois BodyView lado a lado com a mesma
## `ref_cm` comparam a altura de verdade). A cabeça é um PortraitView só de cabeça por cima.
##
## Luz igual à do retrato: refletor em cima, um pouco à esquerda. Cada parte é uma malha em faixas
## com a normal de um cilindro, e recebe o relevo do físico correspondente.


var face_seed: int = 1
var eth: int = 1
var age: int = 26
var look: Dictionary = {}
var height_cm: int = 178
var _cm := 1.0  # pixels por centímetro do atleta
var _lead := 1.0
var _spread := 0.0
var _flex := 0.0
var reach_cm: int = 0
## Altura que ocupa o quadro inteiro (a mesma nos dois lados de uma comparação).
var ref_cm: int = 200
var shorts: Color = Color("#16161A")
var trim: Color = Color("#C8102E")
var glove: Color = Color("#141416")
var kit_cut := 0
var kit_stripe := true
var kit_fabric := 0
var kit_pattern := 0
var kit_label := ""
var kit_nation := ""
var kit_thread := Color.TRANSPARENT
var kit_width := 1.0
var kit_title := false
var kit_band := false
var kit_panel := 0
var kit_piping := 0
var _edge_color := Color.WHITE
var boxing := false
var boxing_boot := Color("#161D29")

## Campeão (topo da ficha): o cinturão afivelado na cintura, como nas fotos oficiais de quem tem o
## título. `belt_logo` é a marca gravada na placa (null: a estrela com a pedra `belt_gem`).
var belt := false:
	set(v):
		belt = v
		queue_redraw()
var belt_logo: Texture2D = null
var belt_gem := Color("#C8102E")
## O cinturão que o atleta tem (BeltDesigns.held); vazio mostra o da liga do topo.
var _held := {}
var _belt_photo: Texture2D

## Verdadeiro (o padrão: editor de visual e folhas de teste): a cabeça é refeita na hora a cada
## mudança. Falso (a ficha do lutador, por `FightKit.body`): a cabeça é montada em outra thread e
## aparece quando fica pronta, para a tela abrir sem esperar por ela.
var live := true
## Cabeças sendo montadas em outra thread agora (as capturas de tela esperam chegar a zero).
static var pending := 0
## Números das tarefas dessas cabeças no WorkerThreadPool, para `drain` encerrar ao fechar o jogo.
static var _tasks: Array[int] = []

var _f: Dictionary = {}
# Modelos vindos de uma captura mantêm escala, pose e malha próprias.
var _generated := false
var _head: PortraitView = null
var _hair_back: PortraitView = null
## A cabeça cujas camadas já estão no cache de comandos (rosto, visual e tamanho).
var _heads_for := 0
var _warming := 0
var _skin := Color.WHITE
var _key := 0
## Altura do joelho ao longo da malha da perna (0 no alto da coxa, 1 no pé).
var _tk := 0.5
## Altura do cotovelo ao longo da malha do braço.
var _te := 0.55
var _contour: AthleteAnatomy.Contour
var _tilt := 0.0
var _arm_tone := 0.0
var _support := 0.0
var _rectus_offset := Vector3.ZERO
var _rectus_tilt := 0.0
var _pec_line := 0.37
var _chest_drop := 0.0
var _pectoral_scale := 1.0
var _abdominal_volume := 0.0
var _fill := 0.0
var _highlight := Color.WHITE
var _sheen := 1.0
# Todas as malhas com a mesma amostragem compartilham os índices.
static var _topology: Dictionary = {}


## Relevo fino de anatomia assado do MakeHuman (tools/bake_detail.py): tronco de frente, braço e
## perna, uma fileira por físico (homem nas pares, mulher nas ímpares; definição de 0 a 1 em cinco
## passos). 128 é neutro: a cor do vértice dobra para o meio-tom voltar à luz calculada aqui.
const DETAIL := preload("res://assets/anatomy/detail.png")
const DETAIL_W := 384.0
const DETAIL_H := 1920.0
const DETAIL_GAIN := 255.0 / 128.0
# O mapa de detalhe é uma fotografia de relevo, não uma segunda luz.
# Limitar os extremos evita dobrar a sombra na dobra do peito e do
# cotovelo. Mantém o grão preso às coordenadas da pele durante o zoom.
static var _skin_material: ShaderMaterial
const SURFACE := """
shader_type canvas_item;
varying vec4 paint;
void vertex() {
	paint = COLOR;
}
// Amostras presas à pele. A média dos tons varia devagar, os poros
// são pequenos e perdem contraste quando a ficha é reduzida.
float pore(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z) - 0.5;
}
void fragment() {
	if (UV.x > 1.5) {
		// A densidade dos fios acompanha as dimensões do molde.
		// A trama gira com o painel e desaparece abaixo de um pixel.
		vec2 cloth = UV - vec2(2.0, 0.0);
		vec2 yarn = vec2(cloth.x + 0.37 * cloth.y, cloth.y - 0.28 * cloth.x);
		float weave = 1.0 - smoothstep(0.75, 2.6, length(fwidth(yarn)));
		float thread = sin(4.71 * yarn.x) * cos(3.14 * yarn.y);
		float lint = pore(floor(2.0 * yarn));
		COLOR.rgb = paint.rgb * (1.0 + weave * (0.065 * thread + 0.084 * lint));
	} else if (textureSize(TEXTURE, 0) == ivec2(384, 1920)) {
		vec2 tile = UV * vec2(3.0, 10.0);
		// A borda da malha avança meio pixel. A cobertura em tela
		// acompanha a inclinação local da pele ao reduzir a ficha.
		float u = fract(tile.x);
		float distance_px = (min(u, 1.0 - u) - 1.0 / 128.0) / clamp(fwidth(u), 0.0001, 0.26);
		COLOR.a *= smoothstep(-0.049, 1.029, distance_px);
		float v = fract(tile.y);
		float depth = texture(TEXTURE, UV).r * (255.0 / 128.0) - 1.0;
		float gain = 0.85;
		if (tile.x < 1.0) {
			// A clavícula, o sulco peitoral e o umbigo já têm relevo próprio.
			gain = 0.68 + 0.22 * smoothstep(0.46, 0.6, v);
			// As fibras peitorais se projetam pouco, sem segunda sombra de bojo.
			gain -= 0.247 * smoothstep(0.19, 0.33, v) * (1.0 - smoothstep(0.405, 0.55, v));
		} else if (tile.x < 2.0) {
			gain = 0.75 - 0.32 * (1.0 - smoothstep(0.035, 0.13, abs(v - 0.48)));
		}
		// Atenuar nas bordas evita esticar um texel pelo pescoço e pelo tornozelo.
		float mask = smoothstep(0.008, 0.061, v) * (1.0 - smoothstep(0.91, 0.963, v));
		// Contraste local sem reforçar as linhas horizontais do atlas.
		vec2 px = TEXTURE_PIXEL_SIZE * 1.56;
		float near_depth = texture(TEXTURE, UV + vec2(px.x, 0.0)).r + texture(TEXTURE, UV - vec2(px.x, 0.0)).r;
		float relief = depth - (near_depth * (255.0 / 256.0) - 1.0);
		float edge = smoothstep(0.025, 0.087, min(u, 1.0 - u));
		float contrast = mask * gain * (depth + edge * 0.52 * relief) / (1.0 + 1.23 * abs(depth));
		vec2 skin = UV * vec2(740.0, 3480.0);
		if (tile.x > 1.0) {
			skin.x *= 0.36;
		}
		float resolution = 1.0 - smoothstep(1.3, 4.4, length(fwidth(skin)));
		float grain = pore(floor(skin)) * resolution * mask;
		vec2 patch_uv = skin * 0.125;
		vec2 v0 = floor(patch_uv);
		vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(patch_uv));
		float flush = mix(mix(pore(v0), pore(v0+vec2(1.0,0.0)), w.x),
			mix(pore(v0+vec2(0.0,1.0)), pore(v0+vec2(1.0)), w.x), w.y);
		vec3 tint = vec3(1.0) + vec3(0.031, -0.046, -0.055) * flush * mask;
		// O reflexo se parte sobre os poros. A difusão da pele aquece
		// as cavidades enquanto a luz do estúdio continua neutra.
		vec3 albedo = paint.rgb * (128.0 / 255.0);
		float spec = smoothstep(0.196, 0.82, albedo.g) * smoothstep(0.271, 0.5, grain);
		vec3 bounced = vec3(1.0) + vec3(0.88, 1.014, 1.105) * contrast;
		COLOR.rgb = albedo * tint * bounced * (1.0 + 0.062 * grain) + vec3(0.028 * spec);
	} else if (textureSize(TEXTURE, 0) == ivec2(512, 320)) {
		// 3.29: corpo escaneado (BodyScan). O atlas guarda a pele da foto em relação à média dela
		// (0,5 = igual): o tom e a luz larga são os do corpo desenhado embaixo; músculo, pelo,
		// veia e tatuagem são os da foto.
		vec4 photo = texture(TEXTURE, UV);
		COLOR = vec4(paint.rgb * photo.rgb * 2.0, paint.a * photo.a);
	}
}
"""
## Fileira do físico (0 a 9) deste corpo; -1 sem relevo assado.
var _drow := -1
## 3.29: corpo escaneado pela foto de corpo inteiro (`BodyScan`, `look.scanb`) e as peças que ele cobre.
var _scan_tex: CanvasTexture
var _scan_bits := 0


## UV no quadro de detalhe: `col` 0 tronco, 1 braço, 2 perna; `u` de 0 a 1 de uma borda à outra
## e `v` de 0 a 1 ao longo da peça.
func _duv(col: int, u: float, v: float) -> Vector2:
	var row := maxi(0, _drow)
	return Vector2((float(col) * 128.0 + 1.0 + clampf(u, 0.0, 1.0) * 126.0) / DETAIL_W,
		(float(row) * 192.0 + 1.0 + clampf(v, 0.0, 1.0) * 190.0) / DETAIL_H)


static func _gain(c: Color) -> Color:
	return Color(c.r * DETAIL_GAIN, c.g * DETAIL_GAIN, c.b * DETAIL_GAIN, c.a)


func set_fighter(w: GameWorld, f: Fighter) -> void:
	_held = BeltDesigns.held(w, f)
	var model := RealPhotos.model_look(f, w)
	face_seed = int(model.get("semente", f.face_seed))
	eth = int(model.get("base_visual", f.eth))
	age = w.age_of(f)
	look = model
	_generated = not bool(f.vida.get("real", false))
	height_cm = f.height_cm
	reach_cm = f.reach_cm
	_lead = -1.0 if f.southpaw else 1.0
	_spread = clampf((f.a("queda") + f.a("forca") - f.a("chutes") - f.a("movimentacao")) / 54.0, -1.0, 1.0)
	_flex = clampf((f.a("clinch") - f.a("movimentacao")) / 34.0 + 0.5, 0.0, 1.0)
	var kit := Wardrobe.fight_kit(w,f)
	shorts = kit.color
	trim = kit.trim
	kit_cut = kit.cut
	kit_stripe = kit.stripe
	kit_band = kit.band
	kit_fabric = kit.fabric
	kit_pattern = kit.pattern
	kit_label = kit.label
	kit_nation = f.nation
	kit_thread = kit.thread
	kit_width = kit.width
	kit_title = kit.title
	kit_panel = clampi(int(f.look.get("sh_panel", 0)), 0, Wardrobe.SEAMS.size() - 1)
	kit_piping = clampi(int(f.look.get("sh_edge", 0)), 0, Wardrobe.PIPING.size() - 1)
	_edge_color = [kit_thread if kit_thread.a > 0.0 else trim, trim, Color("#F6ECD6"), Color("#DCAD49")][kit_piping]
	boxing = f.look.has("bx_div")
	glove = Rig2D._gear_color(f, "sh_glove", Color("#232327"))
	if boxing:
		# Compartilha o ajuste de tecido, luva e bota com o atleta em luta.
		var gear := Rig2D.new()
		gear.kit_band = kit_band
		gear.kit_stripe = kit_stripe
		gear.kit_width = kit_width
		gear.equip_boxer(f, false)
		kit_cut = Wardrobe.CUT_IDS.find(gear.kit_cut)
		kit_band = gear.kit_band
		kit_stripe = gear.kit_stripe
		kit_width = gear.kit_width
		kit_fabric = gear.kit_fabric
		glove = gear.glove
		boxing_boot = gear.boxing_boot
	queue_redraw()


func _ready() -> void:
	if material == null and not Engine.is_editor_hint():
		if _skin_material == null:
			var surface := Shader.new()
			surface.code = SURFACE
			_skin_material = ShaderMaterial.new()
			_skin_material.shader = surface
		material = _skin_material
	clip_contents = false
	resized.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _weigh_in() -> bool:
	return _generated and not PortraitView.calibrated_look(look)


func _draw() -> void:
	if size.y < 40.0:
		return
	var k := hash([face_seed, eth, age, look, _generated])
	if k != _key or _f.is_empty():
		_f = FaceGen.features(face_seed, eth, age, look)
		if _generated:
			AthleteAnatomy.apply_physique(_f, look)
		Sculpt.press(_f, look)
		_key = k
	_skin = PortraitView.exposed_skin(_f["skin"])
	var body_tag := String(look.get("scanb", ""))
	_scan_tex = FaceScan.texture(body_tag) if body_tag != "" else null
	_scan_bits = BodyScan.bits_of(body_tag) if _scan_tex != null else 0
	_fill = 1.0 - smoothstep(0.184, 0.69, _skin.get_luminance())
	_highlight = _skin.lerp(Color("#FFF0E4"), 0.851)
	# A mesma oleosidade do rosto controla o brilho dos membros e do tronco.
	var rough := clampf(float(_f.get("skin_roughness", 0.51)), 0.39, 0.66)
	_sheen = clampf(float(_f.get("skin_gloss", 1.0)), 0.72, 1.25) * (1.0 + (0.51 - rough) * 1.73)
	var f := _f
	var fem: bool = bool(f.get("fem", false))
	var build: float = float(f.get("build", 0.5))
	var mus: float = float(f.get("muscle", 0.6))
	var bf: float = float(f.get("body_fat", 0.15))
	var trap: float = float(f.get("trap", 0.0))
	_drow = Rig2D.physique_row(f)
	# Curvas das lutadoras (FaceGen._apply_glam): busto, cintura (0 fina) e quadril, de 0 a 1.
	var bust: float = float(f.get("bust", 0.5))
	var waist_k: float = float(f.get("waist", 0.4))
	var hips_k: float = float(f.get("hips", 0.5))
	# Escala física: de 7 a 7,5 cabeças, sem alongar um segmento isolado.
	var fig_h := size.y * 0.97 * clampf(float(height_cm) / float(maxi(ref_cm, 140)), 0.5, 1.0)
	_cm = fig_h / float(maxi(height_cm, 140))
	var skeleton := AthleteAnatomy.measure(f,height_cm,reach_cm)
	var volumes: Dictionary = skeleton.volumes
	_contour = AthleteAnatomy.Contour.new(f, height_cm)
	var U := fig_h / float(skeleton.heads)
	var anatomy: Dictionary = f["anatomy"]
	var feet := size.y * 0.985
	var top := feet - fig_h
	var cx := size.x * 0.5
	var head_h := U * AthleteAnatomy.cranial_scale(f)
	# O crânio do perfil é projetado em perspectiva. De frente, manter
	# a linha do topo e devolver à cervical a altura da projeção.
	var weigh := _weigh_in()
	var lift := head_h * (0.059 if fem else 0.077) if weigh else 0.0
	head_h -= lift
	var fh_px := head_h / (2.02 + float(f.get("chin_len",0.0)))
	var asp := PortraitView.face_aspect(f)
	var s := fh_px / (float(f["fh"]) * PortraitView.HEAD_SCALE * float(f.get("head_k", 1.0)) * asp.y)
	var fw_px := float(f["fw"]) * s * PortraitView.HEAD_SCALE * PortraitView.HEAD_W * float(f.get("head_k", 1.0)) * asp.x
	# A base do crânio fica à mesma distância do osso da clavícula.
	# Reserva espaço no topo para cabelos altos e para o coque.
	var chin := top + U * 1.008 - lift
	var hc := Vector2(cx, chin - head_h + fh_px * 1.02)
	# A largura da nuca fica contida sob a mandíbula, inclusive em pesos altos.
	var nw := clampf(U * float(volumes.neck) * (0.846 - 0.066 * _contour.soft), fw_px * 0.526, fw_px * 0.736)
	# Um único esqueleto, em cabeças. A pose frontal projeta a abertura dos quadris.
	var arm_w := U * float(skeleton.arm_radius) * _contour.limb
	# O perímetro do braço cresce mais que o punho. A mudança de
	# composição preserva os centros articulares e a envergadura.
	arm_w *= clampf(0.985 + 0.102 * (mus - 0.5) + 0.026 * _contour.bulk, 0.92, 1.062)
	if weigh:
		# A nuca mantém a massa do trapézio ao reduzir o crânio. O
		# deltoide conserva o centro articular escolhido no esqueleto.
		nw = minf(nw * (1.062 + 0.044 * trap), fw_px * 0.787)
		arm_w *= 1.0 + (0.037 if fem else 0.082) * mus
	var sw := U*float(skeleton.socket_span)*0.5+arm_w*0.16
	# Sem a guarda o ombro desce. O peso do braço traciona a clavícula
	# para baixo e o trapézio mais alto preenche parte da inclinação.
	var shoulder_y := float(skeleton.shoulder_y) + 0.124 - 0.034 * trap
	if weigh:
		shoulder_y += 0.04 - 0.019 * trap
	var ys := top + U * (shoulder_y - 0.34)
	var y_chest := top + U * (float(skeleton.chest) + 0.054)
	var y_waist := top+U*float(skeleton.waist)
	var y_hip := top+U*(float(skeleton.hip)-0.08)
	var y_crotch := top+U*float(skeleton.crotch)
	var y_knee := top+U*float(skeleton.knee)
	var y_ankle := top+U*float(skeleton.ankle)
	var y_short := lerpf(y_crotch, y_knee, Wardrobe.block(kit_cut, false).y)
	var socket := float(skeleton.socket_span)*U*0.5
	# O dorsal termina antes do braço. O peitoral se junta ao deltoide sem atravessá-lo.
	# A medida torácica inclui os dorsais. Na projeção frontal a caixa
	# recua levemente antes da axila. O ombro mantém a envergadura real.
	var thorax := U * float(volumes.chest) * (0.921 if fem else 0.944)
	if weigh:
		thorax *= 1.0 + 0.046 * mus
	var chest_w := clampf(thorax, socket * 0.717, socket + arm_w * 0.196)
	var waist_w := minf(U * float(volumes.waist), chest_w * (1.01 + bf * 0.24))
	# A crista ilíaca é óssea. O resto da largura do quadril vem do
	# volume da coxa e da cobertura na região do trocanter.
	var hip_w := U * lerpf(float(volumes.hips), (0.757 if fem else 0.697) * _contour.pelvis, 0.43)
	waist_w *= lerpf(1.0, _contour.abdomen, 0.36)
	var trunk_mass := clampf(0.091 * _contour.bulk + 0.154 * _contour.soft - 0.054 * _contour.tone, -0.063, 0.132)
	waist_w = minf(waist_w * (1.0 + trunk_mass), chest_w * (1.01 + 0.128 * _contour.soft))
	hip_w *= 1.0 + trunk_mass * 0.41
	# Encaixe do braço no ombro (metade da distância entre os dois).
	if fem:
		# Corpo de atleta mulher: as larguras já saem das fotos (AthleteAnatomy, 3.82). Só a cintura e
		# o quadril ainda acompanham o que o editor pediu.
		sw = socket+arm_w*0.16
		waist_w *= 0.945 + 0.134 * waist_k
		hip_w *= 0.976 + 0.086 * hips_k
	# A distância entre a costela e a pelve limita a concavidade do flanco.
	# Evita um salto até a cintura em combinações extremas do editor.
	var room := minf(y_hip - y_waist, y_waist - y_chest)
	# A última costela e os oblíquos limitam o afunilamento, mesmo
	# em um atleta muito seco com os dorsais largos.
	var core_ratio := (0.698 if fem else 0.721) + 0.061 * _contour.soft - 0.027 * _contour.taper
	waist_w = maxf(waist_w, chest_w * core_ratio)
	waist_w = maxf(waist_w, maxf(chest_w - room * 0.47, hip_w - room * (0.383 if fem else 0.328)))
	hip_w = maxf(hip_w, waist_w * (0.861 + 0.09 * _contour.soft))
	# Cada atleta repousa o peso de maneira estável. O mesmo desvio
	# inclina a linha dos ombros e abre a perna que está mais livre.
	var side := float(posmod(hash([int(f.get("ink_seed", face_seed)), "postura"]), 2001)) / 1000.0 - 1.0
	var bias := side * 0.52 + 0.36 * _lead
	_tilt = bias
	var leg_x := hip_w * (0.465 + 0.013 * _contour.taper)
	var stance_x := U * float(skeleton.shoulder_span) * 0.346
	if fem:
		leg_x = hip_w * (0.473 + 0.014 * _contour.taper)
		stance_x = maxf(leg_x*1.05, U*float(skeleton.shoulder_span)*0.3)
	var thigh := U * float(volumes.thigh) * (0.968 - 0.082 * _contour.soft) * lerpf(1.0, _contour.thigh_root, 0.45)
	if fem:
		# A coxa continua a linha do quadril (o ponto mais largo delas fica na altura da virilha).
		thigh = maxf(thigh * 1.14, hip_w * 0.967 - leg_x)
	# Pernas (atrás dos shorts).
	var leg_cl: Array = []
	var leg_wd: Array = []
	var leg_shapes: Array = []
	var inks := _ink_pieces()
	var calf := U * float(volumes.calf) * (1.09 if fem else 0.985)
	if not fem:
		# Coxa de atleta: enche a boca do calção em vez de um palito saindo dele.
		thigh *= 1.028 + 0.054 * mus
		stance_x = U * float(skeleton.shoulder_span) * 0.341
	# Abertura pelo eixo dos fêmures, não pela largura total da bacia.
	# Um pesado tende a ter os adutores encostados até a metade da coxa.
	leg_x = clampf(leg_x + (hip_w - leg_x - thigh) * 0.41, hip_w * 0.36, hip_w * 0.53)
	stance_x += U * (0.057 + _spread * 0.121 + 0.061 * _contour.bulk)
	for sx: float in [-1.0, 1.0]:
		var support := bias * sx
		# Na perna de apoio o joelho vem para a linha do quadril, na
		# livre ele relaxa um pouco para fora. O pé continua na lona.
		var ankle_x := cx + sx * (stance_x - U * 0.145 * support)
		var loaded := smoothstep(-0.9, 0.9, support)
		var angle := (0.403 if fem else 0.487) - 0.093 * loaded + 0.041 * _contour.bulk
		var knee_x := lerpf(cx + sx * leg_x, ankle_x, angle)
		var knee_y := y_knee + U * (0.024 - 0.048 * loaded)
		var cl := PackedVector2Array([Vector2(cx+sx*leg_x,y_crotch-U*0.3),
			Vector2(lerpf(cx+sx*leg_x,knee_x,0.41),lerpf(y_crotch,y_knee,0.40)),
			Vector2(knee_x, knee_y), Vector2(ankle_x,y_ankle)])
		var wd := PackedFloat32Array([thigh,thigh*0.90,U*(0.17+0.035*mus+0.03*bf),U*0.115])
		if fem:
			# Coxa cheia no alto, joelhos mais juntos e tornozelo fino
			cl = PackedVector2Array([Vector2(cx+sx*leg_x,y_crotch-U*0.3),
				Vector2(lerpf(cx + sx * leg_x, knee_x, 0.216),lerpf(y_crotch,y_knee,0.40)),
				Vector2(knee_x, knee_y), Vector2(ankle_x,y_ankle)])
			wd = PackedFloat32Array([thigh,thigh*0.8,U*(0.15+0.03*mus+0.03*bf),U*0.098])
		leg_cl.append(cl)
		leg_wd.append(wd)
		_support = loaded
		var shape := _leg_rows(cl, y_crotch, knee_y, y_ankle, thigh * (0.98 + loaded * 0.04), calf, U, mus, bf, fem)
		leg_shapes.append(shape)
		_tk = (knee_y-cl[0].y)/maxf(1.0,y_ankle+U*0.08-cl[0].y)
		_limb_mesh(shape[0], shape[1], shape[2], _skin, sx, 5, true)
		if Wardrobe.outfit(look) not in [5,6] and _scan_part(5, sx) == "":
			_leg_ink(inks, shape, sx, y_crotch, knee_y, y_ankle)
		# Pé
		var ft := Vector2(ankle_x, feet - U * 0.105)
		if Wardrobe.outfit(look) not in [5,6]:
			if boxing:
				_boxing_boot(Vector2(ankle_x, feet), cl[2], U, sx, loaded)
			else:
				_foot(ft, U * lerpf(1.0, anatomy.feet, 0.68) * (0.95 if fem else 1.06), sx, loaded)
	# Braços: de frente, o braço fica na frente do dorsal e o deltoide cobre a quina do ombro,
	# então eles são desenhados depois do tronco (a sombra do braço cai no tronco antes).
	var arm_joints: Array = []
	for sx: float in [-1.0, 1.0]:
		var sh := Vector2(cx + sx * socket, top + U * (shoulder_y + 0.053 * sx * bias + float(anatomy.slope)))
		# Flexão discreta nos cotovelos. O antebraço volta para a linha
		# do quadril sem encurtar a envergadura de atletas longilíneos.
		var flex := _flex * (0.7 + 0.3 * sx * _lead)
		# A caixa torácica e o volume do braço determinam o afastamento de repouso.
		var clearance := maxf(0.0, maxf(chest_w, hip_w * 0.89) + arm_w * 0.83 - socket)
		var arm_angle := deg_to_rad(6.6 + 4.0 * mus + sx * bias * 3.2 + 3.1 * flex + 14.0 * clearance / U)
		var wrist_angle := deg_to_rad(-1.7 + 1.2 * mus - 1.8 * sx * bias - 6.3 * flex)
		var el := sh + Vector2(sx * sin(arm_angle), cos(arm_angle)) * float(skeleton.upper_arm) * U
		# A dobra leva o punho para a frente da coxa. A distância
		# projetada diminui sem alterar o alcance do atleta.
		var fo := float(skeleton.forearm) * U * cos(deg_to_rad(12.0 + 15.0 * flex))
		var wr := el + Vector2(sx * sin(wrist_angle), cos(wrist_angle)) * fo
		arm_joints.append(PackedVector2Array([sh, el, wr]))
	# Tronco
	var col_t := _skin
	# Do pescoço, o trapézio desce em rampa até o acrômio (onde o deltoide do braço assume); o
	# trapézio grande (`trap`) sobe e enche a rampa.
	var acr := socket - arm_w * 0.29
	var insertion := ys + U * (0.217 + float(anatomy.slope) - 0.014 * mus)
	var neck_length := (0.085 if fem else 0.06) - 0.041 * trap
	if weigh:
		neck_length += float(skeleton.neck) * 0.286
	var root_y := minf(insertion - U * 0.12, chin + U * neck_length)
	var ramp := (0.61 if fem else 0.53) - 0.099 * trap
	var rows := [
		[chin - U * 0.25, nw * 0.963],
		[root_y, nw * 1.073],
		[lerpf(root_y, insertion, ramp), lerpf(nw, acr, 0.435 + 0.065 * trap)],
		[insertion, acr],
		[ys + U * (0.452 + float(anatomy.slope) * 0.58), lerpf(sw, chest_w, 0.35)],
		[ys + U * 0.655, lerpf(sw, chest_w, 0.71)],
		[y_chest, chest_w],
		[lerpf(y_chest,y_waist,0.5), lerpf(chest_w, waist_w, 0.62 if fem else 0.55)],
		[y_waist, waist_w]]
	# Do oblíquo ao trocanter, o desenho frontal acompanha o mesmo
	# ponto alto da bacia que o perfil visto durante a luta.
	var crest_y := lerpf(y_waist, y_hip, 0.79 - _contour.crest)
	var crest_w := lerpf(waist_w, hip_w, (0.47 if fem else 0.4) + 0.12 * _contour.soft)
	rows.append([crest_y, crest_w])
	rows.append([y_hip, hip_w * 0.976])
	rows.append([y_crotch, lerpf(hip_w, leg_x + thigh, 0.54)])
	# O dorsal sai debaixo do braço e afunila antes da crista ilíaca.
	rows[6][1] *= lerpf(1.0, float(anatomy.lats), 0.36)
	rows[6][1] *= 1.0 + 0.008 * _contour.tone
	# A dobra do dorsal começa sob a axila. Para corpos muito secos, o
	# ponto mais largo do peito fica acima da base da caixa torácica.
	rows[6][1] = lerpf(rows[6][1], rows[5][1], 0.413 * _contour.tone)
	rows[7][0] = lerpf(y_chest, y_waist, 0.62 - 0.097 * _contour.soft)
	rows[7][1] *= lerpf(1.0, float(anatomy.lats), 0.52)
	# Contorno lateral contínuo da axila ao oblíquo. Mantém a linha do cós.
	rows[7][1] = lerpf(rows[7][1], lerpf(rows[6][1], waist_w, 0.71), 0.33 + 0.44 * _contour.soft)
	# Entre a última costela e a crista ilíaca a parede abdominal
	# relaxa lateralmente nos pesados. O quadril dita o limite no cós.
	rows[7][1] = lerpf(rows[7][1], lerpf(rows[6][1], waist_w, 0.46), 0.64 * _contour.soft)
	rows[8][1] = maxf(waist_w, float(rows[7][1]) * (0.72 + 0.19 * _contour.soft))
	rows[9][1] = lerpf(rows[9][1], lerpf(rows[8][1], rows[10][1], 0.44), 0.72)
	_torso(cx, rows, col_t, mus, bf, fem)
	if not fem:
		# Marcos do tórax, antes das tatuagens. A largura acompanha a caixa
		# torácica e o lado mais baixo do ombro desloca o peitoral.
		var tint := _skin.lerp(Color("#471713"), 0.61)
		for sx: float in [-1.0, 1.0]:
			var at := Vector2(cx + sx * _row_w(rows, y_chest - _chest_drop) * 0.56, y_chest - _chest_drop + U * 0.022 * sx * bias)
			_soft(at, U * 0.079, U * 0.061, Color(tint, 0.89))
			_soft(at + Vector2(0, U * 0.006), U * 0.032, U * 0.024, Color(tint.darkened(0.36), 0.73))
			_soft(at - Vector2(U * 0.007, U * 0.012), U * 0.018, U * 0.01, Color(_skin.lightened(0.14), 0.36))
	# Tatuagens do peito antes dos braços (que passam na frente delas); as do ombro vêm com cada
	# braço e a do pescoço com o pescoço.
	# 3.29: com o tronco escaneado, pelo e tatuagem do peito são os da foto.
	if not (_scan_bits & BodyScan.bit_of("tronco")):
		_chest_hair(cx, chest_w, y_chest, y_waist, U)
		_torso_ink(inks, cx, rows, sw, y_chest, U)
	# O calção vem antes dos braços: as mãos ficam na frente do pano, ao lado da coxa (por cima
	# delas o calção parecia colado no corpo).
	if Wardrobe.outfit(look) not in [5,6]:
		if kit_cut == 5:
			_front_liner(cx, y_crotch, lerpf(y_crotch, y_knee, Wardrobe.LINER_FRONT), leg_shapes, U)
		if fem:
			# A folga e a abertura de cada molde respeitam o quadril.
			var hem := lerpf(y_crotch, y_knee, Wardrobe.block(kit_cut, true).y)
			_shorts_fem(cx, rows, y_waist+U*0.06, y_crotch, hem, leg_shapes, U)
		else:
			_shorts(cx, rows, y_waist+U*0.10, y_crotch, y_short, leg_shapes, U)
	for arm in 2:
		var sx := -1.0 if arm == 0 else 1.0
		var j: PackedVector2Array = arm_joints[arm]
		# Mesmo em repouso o lado em guarda tem uma flexão discreta.
		var hinge := absf((j[1] - j[0]).angle_to(j[2] - j[1]))
		_arm_tone = smoothstep(0.062, 0.53, hinge)
		var shape := _arm_rows(j[0], j[1], j[2], arm_w, U, mus, bf, fem, sx)
		_arm_shadow(shape, sx, U, rows)
		_te = (j[1].y-float(shape[0][0][0]))/maxf(1.0,j[2].y-float(shape[0][0][0]))
		_limb_mesh(shape[0], shape[1], shape[2], _skin, sx, 4, true, rows)
		if _scan_part(4, sx) == "":
			_arm_vessels(shape, sx, j[0], j[1], j[2], U)
			_arm_ink(inks, shape, sx, j[0], j[1], j[2], U)
		# O eixo da faixa segue a inclinação do antebraço. A mão
		# pende levemente para dentro a partir da base do carpo.
		var angle := Vector2.DOWN.angle_to(j[2] - j[1]) * 0.72
		draw_set_transform(j[2], angle)
		_glove(Vector2.ZERO, float(shape[1][-1][1]), U * anatomy.hands, sx)
		draw_set_transform(Vector2.ZERO)
	if fem:
		_top_fem(cx, rows, ys, y_chest, nw, U, bust)
	_clothes(cx, rows, ys, y_hip, y_ankle, arm_w, arm_joints, leg_cl, leg_wd, U, leg_shapes)
	if belt:
		_waist_belt(cx, y_waist + U * (0.07 if fem else 0.12), maxf(waist_w, hip_w * 0.94), U)
	# A nuca e as clavículas fazem parte da superfície do tronco.
	_neck_ink(inks, cx, nw, chin, ys, U)
	# Sombra do queixo no pescoço
	_soft(Vector2(cx + nw * 0.09, chin + U * 0.047), nw * 1.18, U * 0.165, Color(_skin.darkened(0.64), 0.62))
	# Cabeça. Montar as camadas custa caro (dezenas de milissegundos): fora do editor, isso roda
	# em outra thread e, até ficar pronto, aparece uma cabeça lisa no tom da pele.
	var hk := hash([face_seed, eth, age, look, weigh, snappedf(s, 0.01)])
	if not live and _heads_for != hk:
		# Enquanto a cabeça nova não chega fica a anterior (um ajuste no editor não pisca); na
		# primeira vez, uma cabeça lisa.
		if _head == null:
			_blob(hc, fw_px * 0.96, fh_px, _skin, 0.6)
		if _warming != hk:
			_warm(hk, s)
		return
	if _head == null:
		# Duas camadas do mesmo retrato: o cabelo de trás fica atrás do corpo (cabelo comprido cai
		# pelas costas, não por cima do pescoço como uma barba) e a cabeça por cima de tudo.
		for back: bool in [true, false]:
			var pv := _head_view(back)
			pv.show_behind_parent = back
			add_child(pv)
			if back:
				_hair_back = pv
			else:
				_head = pv
	for pv: PortraitView in [_hair_back, _head]:
		pv.athlete_portrait = weigh
		pv.size = Vector2(s, s)
		pv.position = hc - Vector2(s * 0.5, s * (0.415 if weigh else 0.4))
		if pv.face_seed != face_seed or pv.eth != eth or pv.age != age or pv.look != look:
			pv.set_face(face_seed, eth, age, look)
		pv.queue_redraw()


## O cinturão de frente, na cintura: a tira dá a volta no corpo (afina nas pontas, que fogem para
## trás), as duas placas laterais e a placa grande no meio, com a marca.
func _waist_belt(cx: float, y: float, hw: float, U: float) -> void:
	if BeltStudio.available():
		var wide := hw * 2.0 / BeltStudio.WAIST_SPAN
		var want := {"shot": "cintura_meio", "px": 640, "kind": _held.get("kind", ""), "info": _held.get("info", {})}
		var photo := BeltStudio.photo(_held.get("look", OrgLook.top(Autoloads.world())), want)
		if photo != null:
			_belt_photo = photo
			draw_texture_rect(photo, Rect2(cx - wide * 0.5, y - wide * 0.4, wide, wide * 0.8), false)
		else:
			BeltStudio.wait(self)
		return
	var s := U * 2.2
	for sx: float in [-1.0, 1.0]:
		ChampBelt.draw_strap(self, Vector2(cx, y), Vector2(cx + sx * hw * 1.03, y + U * 0.02), U * 0.12, s)
	for sx: float in [-1.0, 1.0]:
		ChampBelt.draw_side_plate(self, Vector2(cx + sx * hw * 0.68, y + U * 0.01), U * 0.1, 0.0)
	ChampBelt.draw_plate(self, Vector2(cx, y), U * 0.29, 0.0, belt_logo, belt_gem)


static func _head_view(back: bool) -> PortraitView:
	var pv := PortraitView.new()
	pv.head_only = true
	pv.cutout = true
	pv.stage = false
	pv.framing = PortraitView.FRAME_CLASSIC
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.layers = 1 if back else 6
	return pv


## Monta as duas camadas da cabeça fora da thread principal, em retratos soltos iguais aos que
## vão para a tela, e guarda o resultado no cache de comandos do PortraitView.
func _warm(hk: int, s: float) -> void:
	_warming = hk
	pending += 1
	var pvs: Array = []
	for back: bool in [true, false]:
		var pv := _head_view(back)
		pv.athlete_portrait = _weigh_in()
		pv.size = Vector2(s, s)
		pv.set_face(face_seed, eth, age, look.duplicate(true))
		pvs.append(pv)
	var id := get_instance_id()
	# O número da tarefa vai numa caixa: quem recebe o resultado precisa dele para encerrá-la.
	var task: Array = [-1]
	task[0] = WorkerThreadPool.add_task(func() -> void:
		var out: Array = []
		for pv: PortraitView in pvs:
			out.append_array(pv.build_layers())
		BodyView._warm_done.call_deferred(id, hk, out, pvs, task), false, "cabeça do corpo")
	_tasks.append(int(task[0]))


static func _warm_done(id: int, hk: int, pairs: Array, pvs: Array, task: Array) -> void:
	# Toda tarefa do WorkerThreadPool precisa ser encerrada (sem isso o jogo aborta ao fechar).
	# Se `drain` já encerrou esta (o jogo fechando), não encerra de novo.
	var tid := int(task[0])
	if tid >= 0 and _tasks.has(tid):
		WorkerThreadPool.wait_for_task_completion(tid)
		_tasks.erase(tid)
	pending = maxi(0, pending - 1)
	PortraitView.cache_store(pairs)
	for pv: PortraitView in pvs:
		pv.free()
	var b := instance_from_id(id) as BodyView
	if b != null and is_instance_valid(b):
		if b._warming == hk:
			b._warming = 0
		b._heads_for = hk
		b.queue_redraw()


## Encerra as cabeças que ainda estão sendo montadas em outra thread. Chamado ao fechar o jogo
## (`Portraits._exit_tree`): fechar logo depois de abrir uma ficha, com a cabeça do corpo ainda em
## montagem, deixava a tarefa sem encerrar e o jogo travava na saída (a contagem de toques da
## verificação automática ficava presa até o tempo acabar).
static func drain() -> void:
	for tid: int in _tasks:
		preload("res://scripts/core/back_tasks.gd").settle(tid)
	_tasks.clear()


## Luz de cilindro: `x` de -1 (lado esquerdo, aceso) a 1, `y` desce a luz (0 em cima).
func _lit(base: Color, x: float, y: float) -> Color:
	var nrm := Vector3(x * 0.85, -0.25, sqrt(maxf(0.05, 1.0 - x * x * 0.72))).normalized()
	var l := PortraitView.LIGHT.normalized()
	var diff := clampf((nrm.dot(l) + 0.25) / 1.25, 0.0, 1.0)
	var lum := PortraitView.AMBIENT + PortraitView.KEY * diff - 0.22 * clampf(y, 0.0, 1.2)
	return PortraitView._shade(base, lum * 0.95)


## Membro como uma faixa ao longo da linha central (`cl`) com meias larguras `wd`; `bulge` engrossa
## no ponto `bulge_y` (bíceps, panturrilha).
func _limb(cl: PackedVector2Array, wd: PackedFloat32Array, bulge: float, bulge_y: float, base: Color, sx: float, tile: int) -> void:
	var rows_x: Array = []
	var rows_w: Array = []
	for i in cl.size():
		rows_x.append([cl[i].y,cl[i].x])
		rows_w.append([cl[i].y,wd[i]])
	var y0 := cl[0].y
	var y1 := cl[-1].y
	if bulge > 0.0:
		# A saliência entra como mais uma linha da largura, sem mexer no resto do contorno.
		var dense: Array = []
		for i in 25:
			var y := lerpf(y0,y1,float(i)/24.0)
			var width := _row_w(rows_w,y)
			dense.append([y,maxf(width,lerpf(width,bulge,exp(-pow((y-bulge_y)/((y1-y0)*0.15),2.0))))])
		rows_w = dense
	_limb_mesh(rows_x,rows_w,rows_w,base,sx,tile,false)


## Malha de um membro com contorno de fora (`rows_o`) e de dentro (`rows_i`) próprios, em linhas
## [y, meia largura] a partir do eixo `rows_x` ([y, x]). `shaped`: o contorno já traz os músculos
## (pernas e braços desenhados por anatomia), sem o inchaço genérico nas bordas.
func _limb_mesh(rows_x: Array, rows_o: Array, rows_i: Array, base: Color, sx: float, tile: int, shaped: bool, chest: Array = []) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	# Relevo assado só nos membros desenhados por anatomia (braço 4, perna 5).
	var baked := shaped and tile in [4, 5] and _drow >= 0
	var y0: float = float(rows_x[0][0])
	var y1: float = float(rows_x[-1][0])
	var rows := 64 if shaped and size.y > 490.0 else (48 if shaped else 36)
	var columns := 18 if shaped and size.y > 490.0 else (14 if shaped else 10)
	# Guardar uma amostra por vértice mais a margem. As normais dos
	# vizinhos passam a partilhar a mesma superfície anatômica.
	var stride := columns + 3
	var relief := PackedFloat32Array()
	if tile >= 0:
		relief.resize(stride * (rows + 3))
		for i in rows + 3:
			var y := float(i - 1) / rows
			for k in stride:
				relief[i * stride + k] = _limb_relief(2.0 * (k - 1) / columns - 1.0, y, tile, sx)
	# Tecido (tile < 0: shorts e mangas) não ganha o volume de músculo nas bordas.
	var definition := 0.0 if tile < 0 else 0.54 + 0.86 * _contour.tone
	var bumps := 0.0 if shaped else definition
	for i in rows+1:
		var t := float(i)/rows
		var y := lerpf(y0,y1,t)
		var c := Vector2(_row_w(rows_x,y),y)
		var w_o := _row_w(rows_o,y)
		var w_i := _row_w(rows_i,y)
		# Inclinação do eixo e do contorno no plano. O reflexo acompanha o
		# músculo mesmo quando o antebraço ou a canela estão em diagonal.
		var step_y := (y1 - y0) / rows
		var axis_slope := (_row_w(rows_x, y + step_y) - _row_w(rows_x, y - step_y)) / (2.0 * step_y)
		var edge_slope := (_row_w(rows_o, y + step_y) - _row_w(rows_o, y - step_y) + _row_w(rows_i, y + step_y) - _row_w(rows_i, y - step_y)) / (4.0 * step_y)
		var outer := 0.0
		var inner := 0.0
		if bumps > 0.0:
			outer = (0.16 if tile == 4 else 0.15) * exp(-pow((t - (0.13 if tile == 4 else 0.66)) / 0.13, 2))
			inner = (0.1 if tile == 4 else 0.12) * exp(-pow((t - (0.34 if tile == 4 else 0.45)) / 0.15, 2))
		var cap := 0.0
		var overlap := 0.0
		var pit := 0.0
		if tile == 4 and t < 0.5:
			cap = -0.41 * exp(-pow(t / 0.079, 2))
			# Profundidade da área onde o braço se projeta sobre o tronco.
			# Não deixar o fundo aparecer por transparência em ombros largos.
			if not chest.is_empty():
				overlap = clampf((_row_w(chest, y) - absf(c.x - size.x * 0.5) + w_i) / maxf(0.01, w_i), 0.0, 1.0)
			pit = exp(-pow((t - 0.229) / 0.091, 2)) * (0.51 + 0.49 * overlap)
		var lean := (0.192 if tile == 4 else 0.179) if shaped else 0.25
		var rk := 0.934 if baked else 1.0
		var v := 0.0
		if baked:
			var mid := _te if tile == 4 else _tk
			var at := 0.5 if tile == 4 else 0.52
			if t <= mid:
				# O detalhe original inclui a axila, já calculada no encaixe do
				# braço. A perna usa o mapa completo até o joelho.
				v = lerpf(0.177 if tile == 4 else 0.0, at, t / maxf(0.05, mid))
			else:
				v = at + (1.0 - at) * (t - mid) / maxf(0.05, 0.97 - mid)
			if tile == 5:
				# A última faixa do mapa de perna não inclui o pé.
				v = minf(v, 0.949)
		for k in columns+1:
			var across := lerpf(-1.0,1.0,float(k)/columns)
			var width := w_o if across*sx > 0.0 else w_i
			var radius := width*(1.0+bumps*lerpf(inner,outer,(across*sx+1.0)*0.5))
			if baked:
				radius += 0.5
			points.append(c+Vector2(across*radius,0))
			if tile < 0:
				colors.append(_lit(base,across,t*0.4))
				continue
			var at_grid := (i + 1) * stride + k + 1
			var dx := (relief[at_grid + 1] - relief[at_grid - 1]) * columns * 0.25
			var dy := (relief[at_grid + stride] - relief[at_grid - stride]) * rows * 0.5
			var nx := across * 0.962 - dx * definition * rk
			# A cabeça do úmero une-se ao peitoral. Na parte superior
			# do deltoide a luz prossegue pela mesma superfície.
			if tile == 4 and t < 0.21:
				var socket := (1.0 - smoothstep(0.063, 0.203, t)) * smoothstep(-0.25, 0.85, -across * sx)
				nx = lerpf(nx, 0.414 * sx, socket)
			var slope := clampf(axis_slope * nx * 0.68 + edge_slope * 0.264, -0.48, 0.48)
			var normal := Vector3(nx, -0.056 + cap - dy * lean * definition * rk - slope, sqrt(maxf(0.04, 1.0 - across * across * 0.963))).normalized()
			var inward := -across * sx
			var junction := pit * smoothstep(0.27, 0.98, inward)
			# O painel de recorte fica do lado externo. A face do braço
			# que toca o tronco recebe a luz refletida pelo peitoral.
			var covered := smoothstep(0.45, 0.944, inward) * overlap
			var lit := _skin_tone(_skin_light(base, normal, (1.0 - junction) * (1.0 - covered)), across, t, tile, sx)
			if tile == 4:
				# Mesma pele dos dois lados do sulco deltopeitoral. A dobra
				# reaparece à medida que o braço se solta do tórax.
				var seam := smoothstep(0.0, 0.239, t)
				lit = lit.darkened(0.397 * junction)
				if overlap > 0.0:
					var edge := smoothstep(0.018, 0.296, overlap - (1.0 - inward))
					lit.a *= 1.0 - edge * smoothstep(-0.476 + 0.827 * seam, 0.877, inward)
				elif t < 0.06:
					lit = lit.darkened(0.1 * smoothstep(0.43, 1.0, inward))
			elif tile == 5:
				var cleft := smoothstep(0.55, 0.99, -across * sx) * (1.0 - smoothstep(0.23, 0.62, t))
				lit = lit.darkened(0.075 * smoothstep(0.7, 1.0, t) + 0.135 * cleft)
			if baked:
				uvs.append(_duv(1 if tile == 4 else 2, (across * sx + 1.0) * 0.5, v))
				lit = _gain(lit)
			colors.append(lit)
	var triangles := _triangles(rows, columns)
	if baked and uvs.size() == points.size():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,points,colors,uvs,PackedInt32Array(),PackedFloat32Array(),DETAIL.get_rid())
	else:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,points,colors)
	var part := _scan_part(tile, sx)
	if part != "":
		# 3.29: a pele da foto por cima do braço ou da perna, de uma borda à outra.
		var suv := PackedVector2Array()
		var scol := PackedColorArray()
		for i in rows + 1:
			var t := float(i) / rows
			# O deltoide fica desenhado: na foto ele se mistura com o ombro e o tronco.
			var fade := smoothstep(0.16, 0.3, t) if tile == 4 else 1.0 - smoothstep(0.93, 1.0, t)
			for k in columns + 1:
				var across := lerpf(-1.0, 1.0, float(k) / columns)
				suv.append(BodyScan.uv(part, across, t))
				# A cor de baixo (com a luz do corpo desenhado) é a base; a foto entra como detalhe.
				var under := colors[i * (columns + 1) + k]
				if baked:
					under = Color(under.r / DETAIL_GAIN, under.g / DETAIL_GAIN, under.b / DETAIL_GAIN, under.a)
				under.a *= fade * (1.0 - 0.3 * smoothstep(0.84, 1.0, absf(across)))
				scol.append(under)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, points, scol, suv, PackedInt32Array(), PackedFloat32Array(), _scan_tex.get_rid())


## Peça do corpo escaneado que cobre este membro, ou "".
func _scan_part(tile: int, sx: float) -> String:
	if _scan_bits == 0 or tile not in [4, 5]:
		return ""
	var part := ("braco_" if tile == 4 else "perna_") + ("d" if sx < 0.0 else "e")
	return part if _scan_bits & BodyScan.bit_of(part) else ""


# Apenas cinco grades fixas, sem dados de atleta ou referência à cena.
static func _triangles(rows: int, columns: int) -> PackedInt32Array:
	var key := Vector2i(columns, rows)
	if _topology.has(key):
		return _topology[key]
	var indices := PackedInt32Array()
	indices.resize(rows * columns * 6)
	var i := 0
	for row in rows:
		for column in columns:
			var p := row * (columns + 1) + column
			indices[i] = p
			indices[i + 1] = p + 1
			indices[i + 2] = p + columns + 1
			indices[i + 3] = p + 1
			indices[i + 4] = p + columns + 2
			indices[i + 5] = p + columns + 1
			i += 6
	_topology[key] = indices
	return indices


## O painel da foto ocupa uma área grande acima do atleta. Uma luz frontal
## mais fraca entra nos sulcos e uma tira à direita recorta o contorno.
func _skin_light(base: Color, normal: Vector3, visibility: float = 1.0) -> Color:
	var diffuse := clampf(0.171 + normal.dot(Vector3(-0.38, -0.629, 0.476)), 0.0, 1.0)
	var panel := maxf(0.0, normal.dot(Vector3(-0.227, -0.371, 0.9)))
	var side := maxf(0.0, normal.dot(Vector3(0.954, -0.185, 0.233)))
	var bounce := maxf(0.0, normal.dot(Vector3(0.186, 0.58, 0.706)))
	# 3.82: a foto oficial tem mais luz de preenchimento e menos brilho (contraste de 28 em L*, contra 47).
	var lum := 0.31 + 0.72 * diffuse + (0.103 + 0.063 * _fill) * bounce
	var c := PortraitView._shade(base, lum)
	# As duas fontes de estúdio têm larguras diferentes. A reflexão do
	# painel preenche a pele, a faixa lateral fica restrita à silhueta.
	var broad := pow(panel, 15.0)
	var oil := broad * broad * broad * broad
	var gloss := (0.034 + 0.042 * _fill) * broad + (0.085 + 0.034 * _fill) * oil * _sheen
	var edge := pow(side, 9.0)
	var rim := visibility * ((0.11 + 0.015 * _fill) * edge + 0.17 * edge * edge * edge * _sheen)
	return c.lerp(_highlight, gloss).lerp(Color("#BAD7F1"), rim)



func _limb_relief(x: float, y: float, tile: int, side: float) -> float:
	# Cada feixe só contribui perto da sua inserção. O cotovelo e o joelho
	# mantêm uma zona de sobreposição para as normais dos dois segmentos.
	var o := x * side
	var a: Dictionary = _f.anatomy
	var h := 0.0
	if tile == 4:
		var height := y / _te
		var fore := (y - _te) / maxf(0.05, 1.0 - _te)
		if height < 0.814:
			var cap_t := height - 0.179
			var deltoid := 0.255 * exp(-pow((o-0.112+0.47*cap_t)/0.74,2)-pow(cap_t/0.182,2))
			var lower_cap := -0.053 * exp(-pow((o-0.22)/0.48,2)-pow((height-0.38+0.136*o)/0.081,2))
			h += (deltoid + lower_cap) * float(a.delts)
		if height < 1.326:
			var tension := _arm_tone
			var peak := float(a.get("bicep_peak", 0.0))
			var belly := height - (0.617 - 0.79 * peak - 0.041 * tension)
			var biceps := (0.191+0.079*tension)*exp(-pow((o+0.176+0.731*belly)/0.524,2)-pow(belly/(0.245-0.042*tension),2))
			var brach := 0.111*exp(-pow((o-0.495)/0.322,2)-pow((height-0.779)/0.157,2))
			var triceps := 0.148 * exp(-pow((o - 0.562 - 0.33*belly) / 0.388, 2) - pow((height - 0.508) / 0.2, 2))
			var groove := -0.046 * exp(-pow((o - 0.283 + 0.4*belly) / 0.192, 2) - pow((height - 0.52) / 0.206, 2))
			# Intervalo entre o deltoide e os flexores do cotovelo.
			# A prega perde força com maior cobertura subcutânea.
			var furrow := -0.056 * exp(-pow((o-0.113+0.32*belly)/0.173,2)-pow((height-0.722)/0.19,2))
			h += biceps * float(a.biceps) + triceps * float(a.triceps) + groove + brach
			h += (furrow + 0.31 * brach) * (1.0 - _contour.soft)
		if absf(height - 0.969) < 0.321:
			var fossa := -0.06*exp(-pow((o+0.192)/0.414,2)-pow((height-0.969+o*0.102)/0.071,2))
			# Tendão distal entre a dobra e o braquiorradial.
			var chord := 0.036 * exp(-pow((o - 0.091 + 0.294 * (height - 1.0)) / 0.151, 2) - pow((height - 1.0) / 0.174, 2))
			h += fossa + chord
		if fore > -0.654:
			var radialis := 0.183*exp(-pow((o-0.52+0.673*fore)/0.384,2)-pow((fore-0.196)/0.304,2))
			var flexors := 0.145*exp(-pow((o+0.527-0.387*fore)/0.439,2)-pow((fore-0.237)/0.249,2))
			var tendon := 0.029 * exp(-pow((o - 0.14 + (fore - 0.46) * 0.3) / 0.17, 2) - pow((fore - 0.61) / 0.22, 2))
			h += (radialis + flexors + tendon) * float(a.forearms)
		return h
	var tk := _tk
	var level := y / tk
	var shin_t := (y - tk) / maxf(0.05, 1.0 - tk)
	var drive := 0.78 + 0.43 * _support
	if level < 1.475:
		# O vasto medial faz a gota junto à patela. A linha do sartório
		# separa os vastos do reto femoral e cruza a coxa em diagonal.
		var vl := 0.178*exp(-pow((o-0.504+0.34*(level-0.5))/0.42,2)-pow((level-0.525)/0.339,2))
		var rf := 0.146*exp(-pow((o+0.089-0.156*(level-0.5))/0.33,2)-pow((level-0.49)/0.35,2))
		var vm := 0.168*drive*exp(-pow((o+0.422-0.69*(level-0.84))/0.346,2)-pow((level-0.827-0.022*_support)/0.129,2))
		var line_o := lerpf(0.72,-0.55,clampf(level,0.0,1.0))
		var groove := -0.032*exp(-pow((o-line_o)/0.17,2))*smoothstep(0.27,0.52,level)*(1.0-smoothstep(0.85,0.98,level))
		h += (vl + rf + vm) * float(a.quads) + groove
	if absf(y - tk - 0.018) < 0.146:
		var patella := 0.168*exp(-pow((o+0.06)/0.453,2)-pow((y-tk)/0.036,2))
		# Os dois côndilos aparecem a alturas diferentes da patela.
		var condyle := 0.072 * exp(-pow((absf(o + 0.032) - 0.641) / 0.211, 2) - pow((y - tk + 0.012 * o) / 0.026, 2))
		var ligament := 0.045*exp(-pow(o/0.22,2)-pow((y-tk-0.055)/0.035,2))
		var hollow := -0.027*exp(-pow((absf(o+0.06)-0.48)/0.14,2)-pow((y-tk-0.01)/0.04,2))
		h += (patella + ligament + hollow + condyle) * (1.13 - 0.29 * _contour.tone)
	if shin_t > -0.446:
		# O tibial passa pela frente e os gastrocnêmios surgem nas bordas.
		var tib := 0.084*exp(-pow((o-0.4+0.34*shin_t)/0.38,2)-pow((shin_t-0.35)/0.25,2))
		var calf_t := shin_t + float(a.calf_height) + 0.022 * _support
		var gm := 0.107*drive*exp(-pow((o+0.705)/0.335,2)-pow((calf_t-0.36)/0.19,2))
		var gl := 0.087*drive*exp(-pow((o-0.722)/0.355,2)-pow((calf_t-0.273)/0.182,2))
		var tendon_line := 0.018 * exp(-pow((o + 0.13) / 0.16, 2) - pow((shin_t - 0.65) / 0.26, 2))
		h += tib + (gm + gl) * float(a.calves) + tendon_line
		# A borda anterior da tíbia segue a rotação da perna e se
		# aproxima da linha central ao chegar ao tornozelo.
		var crest := o + 0.06 + 0.18 * shin_t - 0.093 * _support
		h += 0.068 * exp(-pow(crest / 0.216, 2) - pow((shin_t - 0.45) / 0.34, 2))
	if y > 0.898:
		# A extremidade da tíbia fica acima da fíbula.
		var mm := 0.03*exp(-pow((o+0.55)/0.25,2)-pow((y-0.955)/0.018,2))
		var lm := 0.03*exp(-pow((o-0.55)/0.25,2)-pow((y-0.975)/0.018,2))
		h += mm + lm
	return h


func _leg_rows(cl: PackedVector2Array, y_crotch: float, y_knee: float, y_ankle: float, thigh: float, calf: float, U: float, mus: float, bf: float, fem: bool) -> Array:
	var y_top := cl[0].y
	var y_end := y_ankle+U*0.08
	var lt := y_knee-y_crotch
	var ls := y_ankle-y_knee
	var axis: Array = []
	for p: Vector2 in cl:
		axis.append([p.y,p.x])
	axis.append([y_end,cl[-1].x])
	var soft := bf*U
	# O joelho é osso: cresce pouco com a coxa e um pouco com a gordura, que também apaga a gota
	# do vasto medial e a volta da panturrilha (um pesado tem a perna mais lisa e grossa).
	var big := maxf(0.0,thigh-U*0.4)
	var knee_o := U * (0.185 + 0.018 * mus) * _contour.joint + big * 0.16 + soft * 0.122
	var knee_i := U * (0.19 + 0.018 * mus) * _contour.joint + big * 0.21 + soft * 0.145
	calf = minf(calf, U * (0.265 + 0.025 * mus) * lerpf(1.0, _f.anatomy.calves, 0.60)) + soft * 0.048
	var drop := clampf(1.0-bf*2.2,0.25,1.0) * (0.77 + 0.42 * _support)
	calf *= 0.938 + 0.032 * _support - _contour.soft * 0.035
	var out: Array
	var inn: Array
	if fem:
		# Coxa cheia que continua o quadril, joelho mais fino e panturrilha baixa e longa.
		out = [[y_top,thigh*1.0],[y_crotch+lt*0.16,thigh*(0.98+0.03*mus)],[y_crotch+lt*0.62,thigh*0.74],
			[y_knee-U*0.05,knee_o*0.92],[y_knee+ls*0.28,calf*(0.84+0.06*mus)],[y_knee+ls*0.72,U*0.13],
			[y_ankle-U*0.13,U*0.112],[y_ankle-U*0.03,U*0.13],[y_end,U*0.115]]
		inn = [[y_top,thigh*0.96],[y_crotch+lt*0.12,thigh*0.84],[y_crotch+lt*0.55,thigh*0.58],
			[y_knee-lt*0.14,maxf(thigh*0.56,knee_i*0.9)+U*(0.02+0.02*mus)*drop],[y_knee+U*0.03,knee_i*0.9],[y_knee+ls*0.13,maxf(U*0.165,knee_i*0.82)],
			[y_knee+ls*0.38,calf*(0.92+0.06*mus)],[y_knee+ls*0.76,U*0.125],[y_ankle-U*0.10,U*0.135],[y_end,U*0.115]]
	else:
		out = [[y_top,thigh*1.0],[y_crotch+lt*0.20,thigh*(1.02+0.05*mus)],[y_crotch+lt*0.62,thigh*0.80],
			[y_knee-U*0.05,knee_o],[y_knee+ls*0.27,calf*(0.92+0.08*mus)],[y_knee+ls*0.72,U*0.15],
			[y_ankle-U*0.13,U*0.128],[y_ankle-U*0.03,U*0.148],[y_end,U*0.13]]
		inn = [[y_top,thigh*0.98],[y_crotch+lt*0.10,thigh*0.88],[y_crotch+lt*0.52,thigh*0.60],
			[y_knee-lt*0.15,maxf(thigh*0.58,knee_i)+U*(0.035+0.035*mus)*drop],[y_knee+U*0.03,knee_i],[y_knee+ls*0.13,maxf(U*0.185,knee_i*0.9)],
			[y_knee+ls*0.36,calf*(1.0+0.08*mus)],[y_knee+ls*0.76,U*0.14],[y_ankle-U*0.10,U*0.152],[y_end,U*0.13]]
	# O topo da coxa está sob a bacia. Evita uma linha horizontal
	# visível sob o cós e reserva o maior diâmetro para o trocanter.
	out[0][1] *= 0.867
	inn[0][1] *= 0.888
	# O lado externo da coxa perde volume antes da patela. Abaixo dela,
	# a cabeça interna da panturrilha desce mais que a externa.
	out.insert(3, [y_knee - lt * 0.155, lerpf(out[2][1], out[3][1], 0.57)])
	out.insert(5, [y_knee + ls * 0.091, knee_o * (0.87 if fem else 0.947)])
	inn.insert(4, [y_knee - lt * 0.063, lerpf(inn[3][1], inn[4][1], 0.86)])
	var an: Dictionary = _f.anatomy
	var tension := _support * _contour.tone
	# A gota medial fica mais baixa na perna de apoio. A borda externa
	# recua antes de chegar à patela e deixa o tendão aparente.
	out[2][1] *= 1.0 + 0.082 * tension
	out[3][1] *= 1.0 - 0.067 * drop
	# A saliência medial se funde ao tendão em vez de formar uma
	# ponta isolada acima do joelho quando o peso cai sobre esta perna.
	var thigh_roll := lerpf(inn[2][1], inn[4][1], 0.61)
	inn[3][1] = lerpf(inn[3][1], thigh_roll, 0.51) * (1.0 + 0.049 * tension)
	inn[4][1] = lerpf(inn[3][1], inn[5][1], 0.58)
	inn[3][0] += lt * 0.027 * tension
	for edge: Array in [out, inn]:
		for pair: Array in edge:
			var t := (float(pair[0]) - y_crotch) / lt
			if t > 0.15 and t < 0.93:
				pair[1] *= lerpf(1.0, an.quads if edge == out else an.hamstrings, sin(t * PI))
			var shank := (float(pair[0]) - y_knee) / ls
			if shank > 0.21 and shank < 0.5:
				pair[0] -= ls * (an.calf_height + 0.022 * tension)
			pair[1] *= lerpf(1.0, float(an.get("ankles", 1.0)), smoothstep(0.55, 0.94, shank))
		# O maléolo termina dentro do pé e desaparece na transição do peito do pé.
		edge[-1][1] *= 0.79
	var high := lerpf(0.185, 0.068, _support)
	var lateral := thigh * (0.956 + 0.031 * _support + 0.046 * _contour.soft)
	out.insert(1, [y_crotch - U * high, lateral])
	inn.insert(1, [y_crotch - U * 0.151, thigh * (0.965 + 0.038 * _contour.soft)])
	# Os adutores continuam descendo até o terço médio. A curva
	# posterior é mais longa nos atletas com maior base.
	var inner_belly := lerpf(inn[2][1], inn[3][1], 0.49) * (1.013 + 0.058 * _contour.soft)
	inn.insert(3, [y_crotch + lt * 0.36, inner_belly])
	return [axis,out,inn]


## Contorno do braço pendurado, de frente (palma virada para a coxa): o deltoide arredonda o
## ombro por cima e por fora e afina na inserção; por dentro, a borda desce do acrômio pelo sulco
## do peitoral até a axila e o bíceps. No antebraço, o braquiorradial abre por fora logo abaixo
## do cotovelo e os flexores por dentro, afinando até o punho.
func _arm_rows(sh: Vector2, el: Vector2, wr: Vector2, a: float, U: float, mus: float, bf: float, fem: bool, sx: float) -> Array:
	# O alto do deltoide encosta na linha do trapézio, logo abaixo do acrômio.
	var y_top := sh.y - U * 0.128 - a * 0.027
	var up := el.y-sh.y
	var fo := wr.y-el.y
	var soft := bf*U
	var m := mus
	var axis: Array = [[y_top, sh.x - sx * a * 0.396], [sh.y, sh.x - sx * a * 0.163],
		[sh.y + up * 0.30, lerpf(sh.x, el.x, 0.3)], [el.y - up * 0.23, lerpf(sh.x, el.x, 0.77)],
		[el.y, el.x], [el.y + fo * 0.29, lerpf(el.x, wr.x, 0.29)], [wr.y, wr.x]]
	var tension := _arm_tone * (0.49 + 0.51 * _contour.tone)
	var delt := (1.046 + 0.088*m + 0.048*tension - (0.043 if fem else 0.0)) * float(_f.anatomy.delts)
	var fore := lerpf(a, U * 0.22 * _contour.joint, 0.29) * lerpf(1.0, _f.anatomy.forearms, 0.79)
	var out: Array = [[y_top,a*0.082],[y_top+U*0.051,a*0.521],[y_top+U*0.132,a*(delt-0.219)],[sh.y+up*0.133,a*delt],
		[sh.y+up*0.50,a*(0.81+0.03*m)+soft*0.052],[sh.y+up*0.70,a*(0.77+0.04*m)+soft*0.041],[el.y-up*0.04,a*0.66+soft*0.06],
		[el.y+fo*0.20,fore*(0.74+0.08*m)],[el.y+fo*0.62,lerpf(a,fore,0.6)*0.53],[wr.y,a*0.41]]
	var inn: Array = [[y_top,a*0.1],[y_top+U*0.05,a*0.45],[y_top+U*0.16,a*0.64],[sh.y+up*0.34,a*(0.77+0.06*m)+soft*0.057],
		[sh.y+up*0.56,a*(0.82+0.07*m)+soft*0.062],[sh.y+up*0.86,a*0.65+soft*0.06],[el.y+fo*0.02,a*0.60],
		[el.y+fo*0.24,fore*(0.69+0.05*m)],[el.y+fo*0.66,lerpf(a,fore,0.6)*0.50],[wr.y,a*0.40]]
	# A cabeça posterior do deltoide afunila no terço superior do braço.
	out[3][0] -= up * 0.019 * tension
	out[4][1] *= _f.anatomy.triceps * (1.084 - 0.039 * tension)
	out[5][1] *= lerpf(1.0, _f.anatomy.triceps, 0.83)
	inn[3][1] *= lerpf(1.0, _f.anatomy.biceps, 0.52)
	# A inserção distal varia com o comprimento do ventre muscular.
	# O antebraço se estreita até o osso do punho, mais estável que o braço.
	var peak := float(_f.anatomy.get("bicep_peak", 0.0))
	inn[3][0] -= up * peak * 0.48
	inn[4][0] -= up * peak
	inn[4][1] *= _f.anatomy.biceps * (0.958 + peak * 0.54 + 0.13 * tension)
	inn[4][0] -= up * 0.043 * tension
	inn[5][0] -= up * 0.012 * tension
	inn[5][1] *= 1.0 - 0.064 * tension
	out[7][1] *= 0.967 + 0.035 * tension
	inn[5][1] *= 1.0 - peak * 0.51
	# O arco dos flexores se insere acima dos extensores. No punho
	# a largura volta a depender dos ossos, não da massa muscular.
	inn[7][0] -= fo * (0.028 + 0.018 * tension)
	inn[7][1] *= 0.953 + 0.038 * tension
	out[8][1] *= 1.042 + 0.033 * _contour.tone
	var carpal := lerpf(a * 0.41, U * (0.102 if fem else 0.114) * _contour.joint, 0.62) * float(_f.anatomy.get("wrists", 1.0))
	for edge: Array in [out, inn]:
		edge[-2][1] = lerpf(edge[-2][1], carpal, 0.21)
		edge[-1][1] = carpal
	# As duas pontas do úmero convergem antes dos flexores, sem a quina
	# que surgia quando o músculo se ligava diretamente ao antebraço.
	var elbow := lerpf(a * 0.707, U * 0.151 * _contour.joint, 0.58)
	elbow = maxf(elbow, fore * 0.631)
	out[6][1] = elbow
	inn[6][1] = elbow * 0.93
	# A saliência lateral é mais alta e o limite medial desce no
	# antebraço. Deslocar os ápices também evita alargar os dois
	# contornos de uma vez logo depois da articulação.
	out[7][0] = el.y + fo * (0.185 - 0.019 * tension)
	inn[7][0] = el.y + fo * (0.253 + 0.023 * _contour.taper)
	inn[7][1] = minf(inn[7][1], 1.136 * elbow)
	out[7][1] = minf(out[7][1], 1.17 * elbow)
	# As alturas do contorno precisam crescer: o fim do deltoide vem
	# antes do ápice do tríceps. Suaviza a transição para braços finos.
	# O tríceps curva para dentro antes do cotovelo. A sombra entre ele
	# e o deltoide se acentua quando o punho se fecha.
	var groove := lerpf(out[3][1], out[4][1], 0.87) - a * (0.038 + 0.065 * _contour.tone)
	out.insert(4, [sh.y + up * 0.354, groove])
	inn.insert(5, [sh.y + up * (0.731 - 0.045 * tension - 0.52 * peak), lerpf(inn[4][1], inn[5][1], 0.47)])
	out.insert(8, [el.y + fo * 0.072, lerpf(elbow, out[7][1], 0.42)])
	inn.insert(7, [el.y - up * 0.044, elbow * 0.948])
	# A curva de dentro passa pelo tendão junto à dobra do cotovelo.
	# O ângulo externo é distribuído pelos dois últimos centímetros.
	axis.insert(4, [el.y - up * 0.105, lerpf(sh.x, el.x, 0.911)])
	axis.insert(6, [el.y + fo * 0.12, lerpf(el.x, wr.x, 0.092)])
	return [axis,out,inn]


## Sombra que o braço faz no tronco: o dorsal e a axila ficam no escuro junto da borda de dentro.
func _arm_shadow(shape: Array, sx: float, U: float, chest: Array) -> void:
	var axis: Array = shape[0]
	var inn: Array = shape[2]
	var y0: float = float(axis[1][0])
	var y1 := lerpf(y0, float(axis[3][0]), 0.788)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var dark := Color(_skin.darkened(0.6), 0.0)
	for i in 13:
		var y := lerpf(y0, y1, float(i)/12.0)
		var inner := _row_w(axis, y) - sx * _row_w(inn, y)
		var limit := size.x * 0.5 + sx * (_row_w(chest, y) - U * 0.023)
		var gap := maxf(0.0, sx * (inner - limit))
		var x := inner - sx * gap
		var k := smoothstep(0.182, 0.492, i / 12.0) * (1.0 - smoothstep(0.58, 1.0, i / 12.0)) * (1.0 - smoothstep(0.0, 0.17, gap / U))
		pts.append(Vector2(x+sx*U*0.02, y))
		cols.append(Color(dark, 0.331*k))
		pts.append(Vector2(x-sx*U*0.13, y))
		cols.append(Color(dark, 0.0))
	var idx := PackedInt32Array()
	for i in 12:
		var a := i*2
		idx.append_array([a, a+1, a+2, a+1, a+3, a+2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)


## Tom da pele por região, por cima da luz: joelho e cotovelo um pouco mais rosados, canela e
## antebraço de fora um pouco mais escuros (sol), a parte de dentro do membro mais clara.
func _skin_tone(c: Color, across: float, t: float, tile: int, sx: float) -> Color:
	var o := across*sx
	var flush := 0.0
	var dark := 0.0
	if tile == 5:
		flush = (0.51 + 0.11 * _support) * exp(-pow((t-_tk)/0.052,2)-pow((o+0.1)/0.71,2)) + 0.27 * smoothstep(0.88,0.98,t)
		dark = 0.05*smoothstep(_tk+0.05,0.8,t)*(1.0-smoothstep(0.9,1.0,t))
	elif tile == 4:
		flush = 0.54 * exp(-pow((t-_te)/0.073,2)-pow((o-0.38)/0.65,2)) + 0.18 * (1.0 - smoothstep(0.1, 0.26, t))
		dark = 0.05*smoothstep(0.4,0.9,o)*smoothstep(_te-0.05,_te+0.15,t)
	dark -= 0.035*smoothstep(0.3,0.9,-o)
	var out := AthleteAnatomy.perfusion(c, flush)
	return out.darkened(dark) if dark > 0.0 else out.lightened(-dark)


## Uma malha por peça. As células vizinhas compartilham posição e cor.
func _grid(pts: Array, weave: Vector2 = Vector2.ZERO) -> void:
	var uvs := PackedVector2Array()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var columns: int = pts[0].size()
	for i in pts.size():
		var row: Array = pts[i]
		for k in columns:
			var cell: Array = row[k]
			points.append(cell[0])
			colors.append(cell[1])
			if weave != Vector2.ZERO:
				uvs.append(Vector2(2.0 + weave.x * k / (columns - 1), weave.y * i / (pts.size() - 1)))
			if i > 0 and k > 0:
				var j := i * columns + k
				indices.append_array([j - columns - 1, j - columns, j, j - columns - 1, j, j - 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors, uvs)


## Tronco: linhas [y, meia largura] de cima para baixo, com peitoral, abdômen e umbigo pela
## definição (músculo menos gordura).
func _torso(cx: float, rows: Array, base: Color, mus: float, bf: float, fem: bool) -> void:
	var pts := PackedVector2Array()
	var tint := PackedColorArray()
	var uvs := PackedVector2Array()
	var y0 := float(rows[0][0])
	var y1 := float(rows[-1][0])
	var clavicle := float(rows[2][0])
	var waistband := lerpf(float(rows[8][0]), y1, 0.48 if fem else 0.18)
	var definition := (0.147 + 0.985 * _contour.tone) * (1.0 - 0.812 * _contour.soft)
	# As dobras, o mapa de relevo e as marcas do peitoral usam a mesma
	# referência mesmo com clavículas, cintura e comprimentos diferentes.
	var unit := (float(rows[6][0]) - y0) / 1.11
	_chest_drop = unit * (0.143 + 0.031 * mus - 0.192 * bf)
	_pec_line = clampf(inverse_lerp(clavicle, waistband, float(rows[6][0]) - _chest_drop), 0.292, 0.456)
	var seed_ink := int(_f.ink_seed)
	_rectus_tilt = 0.03 * sin(float(seed_ink % 101))
	for k in 3:
		_rectus_offset[k] = float((seed_ink >> (k * 4)) & 15) / 15.0 - 0.5
	var anatomy: Dictionary = _f["anatomy"]
	_pectoral_scale = (0.8 + 0.3 * definition) * (0.7 if fem else 1.0) * float(anatomy.pecs) * float(anatomy.upper)
	_abdominal_volume = (0.42 * bf + 0.125 * _contour.soft) * float(anatomy.abdomen)
	# Superfície bidimensional, em vez de esticar a mesma faixa entre duas bordas.
	# Peitoral, oblíquos e abdômen deformam também o interior e suas normais.
	var columns := 52 if size.y > 490.0 else 36
	var height := 92 if size.y > 490.0 else 68
	var stride := columns + 3
	var relief := PackedFloat32Array()
	var dv := (y1 - y0) / (height * (waistband - clavicle))
	relief.resize(stride * (height + 3))
	for i in height + 3:
		var v := inverse_lerp(clavicle, waistband, y0) + (i - 1) * dv
		for k in stride:
			relief[i * stride + k] = _body_relief(2.0 * (k - 1) / columns - 1.0, v, anatomy, definition)
	for i in height + 1:
		var y := lerpf(y0, y1, float(i) / height)
		var w := _row_w(rows, y)
		var v := inverse_lerp(clavicle, waistband, y)
		var lat := exp(-pow((v - _pec_line - 0.055) / 0.157, 2))
		var core := exp(-pow((v - 0.749) / 0.198, 2))
		var flank := exp(-pow((v - 0.559) / 0.163, 2))
		var shape := 1.0 + definition * (0.038 * lat - 0.021 * flank + 0.006 * core) + 0.087 * _contour.soft * core
		var tilt := _tilt * (waistband - clavicle) * 0.023 * (1.0 - smoothstep(0.18, 0.66, v))
		var shoulder_blend := smoothstep(float(rows[2][0]),float(rows[4][0]),y)*(1.0-smoothstep(float(rows[6][0]),float(rows[7][0]),y))
		var shoulder := smoothstep(-0.076, 0.052, v) * (1.0 - smoothstep(0.146, 0.39, v))
		var axillary := exp(-pow((v - _pec_line - 0.014) / 0.162, 2))
		var warmth := 0.17 * (1.0 - smoothstep(0.27, 0.52, v))
		# Dobras do tórax e umbigo em suas alturas individuais. A textura
		# começa no osso da clavícula, sem linhas horizontais no pescoço.
		var uv_y := 0.392 * v / _pec_line if v <= _pec_line else 0.392 + 0.371 * (v - _pec_line) / (0.811 - _pec_line)
		var shadow := 1.0 - smoothstep(-0.063, 0.094, v)
		for k in columns + 1:
			var x := lerpf(-1.0, 1.0, float(k) / columns)
			var center := (i + 1) * stride + k + 1
			var dx := (relief[center + 1] - relief[center - 1]) * columns * 0.25
			var dy := (relief[center + stride] - relief[center - stride]) / (2.0 * dv)
			var nx := x * 0.901 - dx * 0.883
			var ny := -0.061 - dy * 0.503
			# Sob o deltoide a superfície continua em direção ao braço.
			# Usar o raio do tronco aqui criava uma quina escura na junção.
			var cap := shoulder * smoothstep(0.43, 0.92, absf(x))
			nx *= 1.0 - shoulder_blend * 0.271
			nx = lerpf(nx, x * 0.312, cap * 0.65)
			ny = lerpf(ny, -0.273, cap * 0.51)
			var normal := Vector3(nx, ny, sqrt(maxf(0.05, 1.0 - x*x*(0.95 - 0.58 * cap)))).normalized()
			pts.append(Vector2(cx + x * (w * shape + 0.5), y + x * tilt))
			var blocked := shoulder_blend * smoothstep(0.61, 0.959, absf(x))
			var c := AthleteAnatomy.perfusion(_skin_light(base, normal, 1.0 - blocked), warmth)
			c = c.darkened((0.026 + 0.147 * axillary) * blocked)
			if shadow > 0.0:
				# O queixo bloqueia parte do painel, mas não a luz lateral.
				c = c.darkened(shadow * (0.079 + 0.35 * (1.0 - smoothstep(0.06, 0.79, absf(x - 0.116)))))
			tint.append(_gain(c))
			uvs.append(_duv(0, (x + 1.0) * 0.5, uv_y))
	var triangles := _triangles(height, columns)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, pts, tint, uvs, PackedInt32Array(), PackedFloat32Array(), DETAIL.get_rid())
	if not fem:
		_torso_marks(rows, cx, clavicle, waistband, base)
	if _scan_bits & BodyScan.bit_of("tronco"):
		# 3.29: a pele da foto por cima, presa às mesmas bordas (x) e alturas (clavícula a cós).
		var suv := PackedVector2Array()
		var scol := PackedColorArray()
		for i in height + 1:
			var y := lerpf(y0, y1, float(i) / height)
			var v := inverse_lerp(clavicle, waistband, y)
			var fade := smoothstep(-0.07, 0.03, v) * (1.0 - smoothstep(1.04, 1.1, v))
			for k in columns + 1:
				var x := lerpf(-1.0, 1.0, float(k) / columns)
				suv.append(BodyScan.uv("tronco", x, v))
				var under := tint[i * (columns + 1) + k]
				scol.append(Color(under.r / DETAIL_GAIN, under.g / DETAIL_GAIN, under.b / DETAIL_GAIN,
					under.a * fade * (1.0 - 0.3 * smoothstep(0.86, 1.0, absf(x)))))
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, pts, scol, suv, PackedInt32Array(), PackedFloat32Array(), _scan_tex.get_rid())


## Mamilos e umbigo do homem (3.82), na linha do peitoral dele. O relevo sozinho sumia na luz de estúdio.
func _torso_marks(rows: Array, cx: float, clavicle: float, waistband: float, base: Color) -> void:
	var span := waistband - clavicle
	var y := lerpf(clavicle, waistband, _pec_line - 0.052)
	var w := _row_w(rows, y)
	var areola := base.lerp(Color("#7A3B2E"), 0.42).darkened(0.16)
	for sx: float in [-1.0, 1.0]:
		var c := Vector2(cx + sx * w * 0.56, y + sx * _tilt * span * 0.012)
		for ring: Array in [[1.0, 0.3], [0.78, 0.5], [0.34, 0.6]]:
			_spot(c, Vector2(w * 0.066, w * 0.052) * float(ring[0]), areola.darkened(0.16 if float(ring[0]) < 0.5 else 0.0), float(ring[1]))
	var navel := lerpf(clavicle, waistband, 0.86)
	_spot(Vector2(cx, navel), Vector2(w * 0.036, w * 0.058), base.darkened(0.55), 0.62)
	_spot(Vector2(cx, navel + w * 0.06), Vector2(w * 0.05, w * 0.024), base.lightened(0.16), 0.3)


## Mancha oval de borda macia.
func _spot(c: Vector2, r: Vector2, col: Color, alpha: float) -> void:
	var pts := PackedVector2Array([c])
	var cols := PackedColorArray([Color(col, alpha)])
	var idx := PackedInt32Array()
	for i in 17:
		pts.append(c + Vector2.from_angle(TAU * i / 16.0) * r)
		cols.append(Color(col, 0.0))
		if i > 0:
			idx.append_array(PackedInt32Array([0, i, i + 1]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)


## Primeira altura entre `y0` e `y1` em que o tronco tem pelo menos `half_w` de meia largura.
static func _y_at_w(rows: Array, half_w: float, y0: float, y1: float) -> float:
	for i in 41:
		var y := lerpf(y0, y1, float(i) / 40.0)
		if _row_w(rows, y) >= half_w:
			return y
	return y1


static func _row_w(rows: Array, y: float) -> float:
	if y <= float(rows[0][0]):
		return rows[0][1]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i+1]
		if y > float(b[0]):
			continue
		var span := maxf(0.001, float(b[0])-float(a[0]))
		var t := (y-float(a[0]))/span
		var slope := (float(b[1])-float(a[1]))/span
		var left := slope
		var right := slope
		if i > 0:
			left = (float(a[1])-float(rows[i-1][1]))/maxf(0.001,float(a[0])-float(rows[i-1][0]))
		if i+2 < rows.size():
			right = (float(rows[i+2][1])-float(b[1]))/maxf(0.001,float(rows[i+2][0])-float(b[0]))
		var m0 := 2.0*left*slope/(left+slope) if left*slope > 0.0 else 0.0
		var m1 := 2.0*right*slope/(right+slope) if right*slope > 0.0 else 0.0
		return (2*t*t*t-3*t*t+1)*float(a[1])+(t*t*t-2*t*t+t)*span*m0+(-2*t*t*t+3*t*t)*float(b[1])+(t*t*t-t*t)*span*m1
	return rows[-1][1]


## União suave dos dois contornos. Quando o apoio muda de lado, o pano
## encosta primeiro na superfície que estiver mais para fora.
static func _hip_fit(body: float, thigh: float, weight: float, unit: float) -> float:
	var extent := unit * 0.084
	var gap := maxf(0.0, extent - absf(body - thigh))
	return lerpf(body, maxf(body, thigh) + gap * gap / (4.0 * extent), weight)


## Calção de luta (eles): veste o corpo como o das lutadoras, só que folgado. O cós acompanha a
## cintura e dá a volta no corpo; o pano desce pelo quadril e cobre a coxa inteira até a barra, com
## folga que cresce para baixo, o painel lateral na cor de destaque (`kit_stripe`) e a fenda do lado
## de fora da barra. Até a 1.68.0 era um retângulo mais largo que a cintura e mais estreito que a coxa
## (a pele aparecia dos lados da barra): parecia colado por cima do corpo.
func _shorts(cx: float, rows: Array, y0: float, y_crotch: float, y1: float, legs: Array, U: float) -> void:
	var block := Wardrobe.block(kit_cut, false)
	var ease := block.z * maxf(0.78,Wardrobe.material(kit_fabric).x)
	# Colunas uniformes mantêm a estampa centrada nas duas pernas.
	var us := [0.0,0.0625,0.125,0.1875,0.25,0.3125,0.375,0.4375,0.50,0.5625,0.625,0.6875,0.75,0.8125,0.875,0.9375,1.0]
	var n := 14
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var shape: Array = legs[k]
		var leg_top := float((shape[1] as Array)[0][0])
		var pts: Array = []
		for i in n + 1:
			var t := float(i) / n
			var row: Array = []
			for u: float in us:
				# A barra desce um pouco no meio da perna e sobe na fenda do lado de fora.
				var y := lerpf(y0, y1, t) + U*t*t*t*_front_slit(block,u)
				var lc := absf(_row_w(shape[0], y) - cx)
				var w_o := _row_w(shape[1], y)
				var w_i := _row_w(shape[2], y)
				var body := _row_w(rows, minf(y, y_crotch))
				var crotch := smoothstep(y_crotch + U * 0.033, y_crotch + U * 0.216, y)
				# No alto o pano veste o quadril e vai abrindo até cobrir o alto da coxa, que começa
				# reto (sem isso a quina da coxa aparecia do lado do calção).
				var thigh_k := smoothstep(leg_top - U * 0.3, leg_top + U * 0.02, y)
				var fit := _hip_fit(body, lc + w_o, thigh_k, U)
				fit = lerpf(fit, maxf(lc + w_o, body), crotch)
				# Justo no cós, folgado na barra.
				var outer := fit * 1.02 + U * (0.012 + ease * 0.444 * t*t)
				# Por dentro o pano cobre a coxa inteira (antes sobrava um fio de pele entre as pernas).
				var inner := maxf(0.0, lc - w_i * 1.03 - U * 0.03 * t) * crotch
				# A malha desloca a estampa com a prega. O centro e a
				# costura lateral permanecem presos à borda da coxa.
				var drag := _drape(u, t, sx, ease)
				var d := lerpf(inner, outer, u + drag.x)
				y += drag.y * U
				# Luz: cilindro do quadril em cima, da coxa embaixo.
				var xb := d / maxf(1.0, outer)
				var xl := clampf((d - lc) / maxf(1.0, w_o if d > lc else w_i), -1.0, 1.0)
				var xn := sx * lerpf(xb, xl, crotch * 0.8)
				var panel := shorts.lerp(Color("#0B0E18"), 0.54) if u > 0.845 else shorts
				var c := _lit(panel, xn * 0.9, 0.12 + t * 0.35)
				c = _fabric_light(c, xn, t)
				c = _taut_cloth(c, u, t, sx, ease)
				# Costura do painel: as duas colunas da beirada ficam um pouco mais escuras.
				if absf(u - 0.845) < 0.04:
					c = c.darkened(0.12)
				# Pano solto: uma dobra clara descendo para fora e a sombra da virilha.
				c = c.darkened(0.16 * (1.0 - u) * t * crotch + 0.12 * exp(-pow((y - y_crotch) / (U * 0.1), 2.0)) * (1.0 - u))
				row.append([Vector2(cx + sx * d, y), c])
			if sx < 0.0:
				row.reverse()
			pts.append(row)
		# Sombra da barra na coxa, embaixo do pano (o calção assenta na perna). Só onde há coxa
		# embaixo: na folga de fora ela ficaria solta no fundo.
		var shade := PackedVector2Array()
		for q in range(1, 13):
			var cell: Array = (pts[n] as Array)[q if sx > 0.0 else us.size() - 1 - q]
			shade.append(cell[0] + Vector2(0, U * 0.035))
		var cast := Wardrobe.lining(shorts) if kit_cut == 5 else _skin
		draw_polyline(shade, Color(cast.darkened(0.6), 0.28), maxf(1.0, U * 0.07), true)
		_grid(pts, Vector2(38.0, 46.0 * (y1 - y0) / maxf(U, 0.001)))
		_short_finish(pts, sx, U)
	# Cós: acompanha a cintura com um pouco de folga e dá a volta no corpo (as pontas sobem um pouco,
	# o meio fica embaixo), com a luz de cilindro.
	var bc := trim if kit_band else shorts.lightened(0.09)
	var bh := U * (0.234 if boxing or kit_cut == 4 else 0.13)
	var band: Array = []
	for r in 2:
		var y := y0 + bh * float(r)
		var hw := _row_w(rows, y) * 1.02 + U * 0.014
		var row: Array = []
		for q in 9:
			var x := lerpf(-1.0, 1.0, float(q) / 8.0)
			row.append([Vector2(cx + x * hw, y - U * 0.022 * x * x), _lit(bc.darkened(0.1 * float(r)), x, 0.05 * float(r))])
		band.append(row)
	_grid(band, Vector2(86.0, 6.0))
	_waist_stitching(cx,y0,bh,float(band[0][8][0].x)-cx,float(band[1][8][0].x)-cx,U)
	# A costura do meio, do cós até a virilha, e o cordão: sai dos dois ilhoses, dá o nó e as duas
	# pontas caem por cima do pano (antes era uma barra reta em T, chapada no cós).
	draw_line(Vector2(cx, y0 + bh + U * 0.01), Vector2(cx, y_crotch + U * 0.02), Color(shorts.darkened(0.6), 0.4), maxf(0.8, U * 0.025), true)
	# O elástico canelado e as peças de compressão fecham por dentro.
	if not boxing and kit_cut not in [2,4,6]:
		var cord := shorts.lightened(0.3) if kit_band else trim
		var lw := maxf(0.7, U * 0.018)
		var knot := Vector2(cx + U * 0.005, y0 + U * 0.075)
		for sx: float in [-1.0, 1.0]:
			var eye := Vector2(cx + sx * U * 0.06, y0 + U * 0.045)
			draw_circle(eye, maxf(0.6, U * 0.012), Color(shorts.darkened(0.5), 0.8))
			draw_line(eye, knot, _lit(cord, sx * 0.4, 0.1), lw, true)
		var ends := [[Vector2(-0.012, 0.11), Vector2(-0.03, 0.17), Vector2(-0.024, 0.22)], [Vector2(0.014, 0.1), Vector2(0.026, 0.15), Vector2(0.02, 0.19)]]
		for e: Array in ends:
			var line := PackedVector2Array([knot])
			for p: Vector2 in e:
				line.append(knot + p * U)
			draw_polyline(line, Color(0, 0, 0, 0.25), lw * 1.6, true)
			draw_polyline(line, _lit(cord, -0.2, 0.15), lw, true)
		draw_circle(knot, maxf(0.9, U * 0.022), _lit(cord, -0.3, 0.05))
	# Dobras do encontro da coxa com o quadril.
	for sx: float in [-1.0, 1.0]:
		var hw := _row_w(rows, y_crotch)
		draw_line(Vector2(cx + sx * hw * 0.06, y_crotch + U * 0.03), Vector2(cx + sx * hw * 0.45, y_crotch - U * 0.14), Color(shorts.darkened(0.55), 0.16), maxf(1.0, U * 0.022), true)


## Top esportivo das lutadoras.
func _top(cx: float, ys: float, y_chest: float, cw: float, sw: float, U: float) -> void:
	var y0 := ys + U * 0.42
	var y1 := y_chest + U * 0.35
	var pts: Array = []
	for i in 7:
		var t := float(i) / 6.0
		var y := lerpf(y0, y1, t)
		var w := lerpf(cw * 0.98, cw * 0.9, t)
		var row: Array = []
		for k in 11:
			var u := lerpf(-1.0, 1.0, float(k) / 10.0)
			var bump := 0.0 if t > 0.75 else 0.08 * sin(PI * clampf(t / 0.75, 0.0, 1.0))
			row.append([Vector2(cx + u * w, y), _lit(glove, u, t * 0.5 - bump).lightened(0.05)])
		pts.append(row)
	_grid(pts)
	for sx: float in [-1.0, 1.0]:
		draw_line(Vector2(cx + sx * cw * 0.55, y0 + U * 0.02), Vector2(cx + sx * sw * 0.45, ys + U * 0.05), _lit(glove, sx * 0.5, 0.0), maxf(2.0, U * 0.12), true)
	draw_line(Vector2(cx - cw * 0.9, y1), Vector2(cx + cw * 0.9, y1), trim, maxf(1.5, U * 0.06), true)


## Shorts justos das lutadoras: uma peça só que veste o quadril e continua pela coxa até a barra
## (sem um bloco de quadril com dois canos por baixo). A borda de fora segue o maior entre o
## quadril e a coxa; a de dentro desce do meio do corpo e abre na virilha pela borda de dentro da
## coxa. A barra sobe um pouco do lado de fora, como num calção de luta cortado.
func _shorts_fem(cx: float, rows: Array, y0: float, y_crotch: float, y1: float, legs: Array, U: float) -> void:
	var block := Wardrobe.block(kit_cut, true)
	var ease := block.z * maxf(0.78,Wardrobe.material(kit_fabric).x)
	var cols := 10
	var n := 14
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var shape: Array = legs[k]
		var leg_top := float((shape[1] as Array)[0][0])
		var pts: Array = []
		for i in n + 1:
			var t := float(i) / n
			var row: Array = []
			for j in cols + 1:
				var u := float(j) / cols
				var y := lerpf(y0, y1, t) + U*t*t*t*_front_slit(block,u)
				var lc := absf(_row_w(shape[0], y) - cx)
				var w_o := _row_w(shape[1], y)
				var w_i := _row_w(shape[2], y)
				var body := _row_w(rows, minf(y, y_crotch))
				var crotch := smoothstep(y_crotch + U * 0.033, y_crotch + U * 0.216, y)
				# No alto o tecido veste só o quadril (antes o cós saía da largura da coxa e virava um
				# retângulo mais largo que a cintura) e vai abrindo até cobrir o alto da coxa, que
				# começa reto: sem isso a quina dela aparecia do lado dos shorts.
				var thigh_k := smoothstep(leg_top - U * 0.3, leg_top + U * 0.02, y)
				var outer := lerpf(_hip_fit(body, lc + w_o, thigh_k, U), lc + w_o, crotch) * 1.02 + U*(0.008+ease*t*t*0.444)
				var inner := maxf(0.0, lc - w_i * 0.98) * crotch
				# A malha desloca a estampa com a prega. O centro e a
				# costura lateral permanecem presos à borda da coxa.
				var drag := _drape(u, t, sx, ease)
				var d := lerpf(inner, outer, u + drag.x)
				y += drag.y * U
				# Luz: cilindro do quadril em cima, da coxa embaixo.
				var xb := d / maxf(1.0, outer)
				var xl := clampf((d - lc) / maxf(1.0, w_o if d > lc else w_i), -1.0, 1.0)
				var xn := sx * lerpf(xb, xl, crotch * 0.85)
				var c := _lit(shorts, xn * 0.9, 0.12 + t * 0.35)
				c = _fabric_light(c, xn, t)
				c = _taut_cloth(c, u, t, sx, ease)
				# Tecido esticado: luz no alto do glúteo/quadril e uma dobra suave na virilha.
				c = c.lightened(0.05 * exp(-pow((t - 0.25) / 0.2, 2.0)) * (1.0 - u * 0.4))
				c = c.darkened(0.12 * exp(-pow((y - y_crotch) / (U * 0.1), 2.0)) * (1.0 - u))
				row.append([Vector2(cx + sx * d, y), c])
			if sx < 0.0:
				row.reverse()
			pts.append(row)
		_grid(pts, Vector2(38.0, 46.0 * (y1 - y0) / maxf(U, 0.001)))
		_short_finish(pts, sx, U)
	# Cós
	var w0 := _row_w(rows, y0) * 1.02 + U * 0.008
	var bh := U * (0.234 if boxing or kit_cut == 4 else 0.12)
	var w1 := _row_w(rows, y0 + bh) * 1.02 + U * 0.008
	var band := PackedVector2Array([Vector2(cx - w0, y0), Vector2(cx + w0, y0), Vector2(cx + w1, y0 + bh), Vector2(cx - w1, y0 + bh)])
	var bc := trim if kit_band else shorts.lightened(0.09)
	draw_polygon(band, PackedColorArray([_lit(bc, -0.9, 0.0), _lit(bc, 0.9, 0.0), _lit(bc.darkened(0.08), 0.9, 0.1), _lit(bc.darkened(0.08), -0.9, 0.1)]))
	_waist_stitching(cx,y0,bh,w0,w1,U)
	# Costura do meio até a virilha e as dobras do encontro da coxa com o quadril.
	draw_line(Vector2(cx, y0 + bh), Vector2(cx, y_crotch + U * 0.02), Color(shorts.darkened(0.55), 0.35), maxf(0.8, U * 0.02), true)
	for sx: float in [-1.0, 1.0]:
		var hw := _row_w(rows, y_crotch)
		draw_line(Vector2(cx + sx * hw * 0.06, y_crotch + U * 0.03), Vector2(cx + sx * hw * 0.45, y_crotch - U * 0.14), Color(shorts.darkened(0.55), 0.14), maxf(1.0, U * 0.022), true)


func _front_slit(block: Vector4, u: float) -> float:
	if block.w == 0.0:
		return -0.04*u*u
	return (0.05+0.09*block.z)*sin(u*PI)-(0.05+block.w)*smoothstep(0.72,1.0,u)


## Segunda camada do duplo. Usa a curva real da coxa, sem prolongar a
## malha solta que vem por cima e termina mais cedo.
func _front_liner(cx: float, start: float, end: float, legs: Array, unit: float) -> void:
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var shape: Array = legs[k]
		var rows := []
		var seam := PackedVector2Array()
		for i in 12:
			var t := float(i)/11.0
			var y := lerpf(start,end,t)
			var center := absf(_row_w(shape[0],y)-cx)
			var left := maxf(0.0,center-_row_w(shape[2],y)-unit*0.01)
			var right := center+_row_w(shape[1],y)+unit*0.012
			var line := []
			for j in 9:
				var u := float(j)/8.0
				var pos := Vector2(cx+sx*lerpf(left,right,u),y-unit*0.028*u*u)
				line.append([pos,_lit(Wardrobe.lining(shorts),sx*(2.0*u-1.0),t*0.7)])
			if sx<0.0:
				line.reverse()
			rows.append(line)
			seam.append(_textile(rows,sx,0.73,0.999) if i>0 else line[4][0])
		_grid(rows)
		draw_polyline(seam,Color(trim,0.54),maxf(0.7,unit*0.012),true)
		for j in 2:
			var edge := PackedVector2Array()
			for cell: Array in rows[-1]:
				edge.append(cell[0]-Vector2(0,unit*0.04*j))
			draw_polyline(edge,Color("#090B11",0.9) if j==0 else Color(trim,0.62),unit*(0.022 if j==0 else 0.012),true)


func _waist_stitching(cx: float,y: float,h: float,a: float,b: float,unit: float) -> void:
	var dark := Color("#060B14",0.45)
	var lw := maxf(0.55,unit*0.009)
	var elastic := boxing or kit_cut == 4
	for i in (7 if elastic else 2):
		var k := 0.10+float(i)*(0.136 if elastic else 0.8)
		var w := lerpf(a,b,k)*0.984
		draw_line(Vector2(cx-w,y+h*k),Vector2(cx+w,y+h*k),dark,lw,true)
		draw_line(Vector2(cx-w,y+h*k+lw),Vector2(cx+w,y+h*k+lw),Color(1,1,1,0.25),lw,true)
	if not elastic:
		return
	for i in 29:
		var s := (i-14)*0.066
		draw_line(Vector2(cx+s*a,y),Vector2(cx+s*b,y+h),Color(dark,0.29),lw*1.5,true)
	var patch := Rect2(cx-unit*0.185,y+h*0.17,unit*0.37,h*0.66)
	draw_rect(patch,Color("#181B28"))
	draw_rect(patch,Color(trim,0.78),false,lw)
	_print_mark(patch.get_center(),unit*0.73)


## Painel e acabamento iguais aos do perfil em luta. As referências vêm
## da malha final, inclusive em barras curtas e quadris bem largos.
func _textile(pts: Array, sx: float, u: float, v: float) -> Vector2:
	# Na última costura a amostra fica no fim da última célula.
	var rows := pts.size() - 1
	var columns: int = pts[0].size() - 1
	var y := clampf(v, 0.0, 1.0) * rows
	var x := clampf(u if sx > 0.0 else 1.0 - u, 0.0, 1.0) * columns
	var i := mini(rows - 1, floori(y))
	var j := mini(columns - 1, floori(x))
	var above: Vector2 = pts[i][j][0].lerp(pts[i][j + 1][0], x - j)
	var below: Vector2 = pts[i + 1][j][0].lerp(pts[i + 1][j + 1][0], x - j)
	return above.lerp(below, y - i)


## A carga do quadril tensiona uma perna e solta a outra. A presilha
## lateral ancora o vinco diagonal e a barra projeta luz na dobra interna.
func _drape(u: float, t: float, sx: float, ease: float) -> Vector2:
	# As pregas nascem no cós e abrem na barra do lado sem carga.
	# Mantemos o tecido elástico junto ao corpo nos cortes de compressão.
	var drag := (0.14 + 0.86 * smoothstep(0.0, 0.186, ease)) * (1.0 - 0.25 * _tilt * sx)
	var wave := sin(15.0 * u - 2.2 * t + _tilt * sx)
	var envelope := sin(PI * u) * smoothstep(0.061, 0.341, t)
	var dx := 0.027 * wave * drag * envelope * (1.0 - t * 0.41)
	var dy := drag * envelope * (0.017 * wave * t - sx * _tilt * 0.035 * t * t)
	return Vector2(dx, dy)


func _taut_cloth(c: Color, u: float, t: float, sx: float, ease: float) -> Color:
	var hang := 0.5 - 0.5 * _tilt * sx
	var loose := clampf(ease * 1.67 + hang * 0.32, 0.08, 1.0)
	var line := u - 0.486 - 0.154 * hang - (0.18 - 0.259 * hang) * t
	var top := smoothstep(0.042, 0.207, t)
	var ridge := exp(-pow((line + 0.075) / 0.093, 2)) - 1.42 * exp(-pow((line - 0.026) / 0.067, 2))
	var dart := t - 0.592 + 0.324 * u - 0.128 * hang
	var fold := exp(-pow((dart + 0.046) / 0.062, 2)) - 1.267 * exp(-pow(dart / 0.058, 2))
	var exposure := (ridge * loose * (1.0 - t) + fold * (1.0 - u)) * top
	var shadow := 0.207 * (1.0 - top) + 0.136 * smoothstep(0.82, 1.0, u) + 0.086 * t * t
	# Compressão no quadril e cristas verticais onde o painel fica livre.
	var gather := cos(15.0 * u - 2.2 * t + _tilt * sx)
	var slant := t + u * (0.29 + hang * 0.024) - 0.773 + hang * 0.099
	var crease := exp(-pow((slant - 0.05) / 0.064, 2)) - 1.39 * exp(-pow(slant / 0.055, 2))
	exposure += top * (gather * 0.506 * loose * sin(PI * u) + crease * 0.597 * (1.0 - u))
	shadow += 0.239 * exp(-pow((t - 0.116) / 0.038, 2)) + 0.104 * smoothstep(0.72, 0.95, u)
	c = c.darkened(shadow)
	return c.lightened(exposure * 0.117) if exposure > 0.0 else c.darkened(-exposure * 0.327)


func _fabric_light(c: Color, x: float, t: float) -> Color:
	match kit_fabric:
		1:
			c = c.lightened(0.16 * exp(-pow((x + 0.19 + 0.14 * sin(t * 6.0)) / 0.21, 2)))
		3:
			c = c.lightened(0.078 * exp(-pow((x + 0.21) / 0.43, 2))).darkened(0.09 * t * t)
		4:
			c = c.lightened(0.095 * exp(-pow((x + 0.1 + 0.18 * sin(t * 5.0)) / 0.28, 2)))
		5:
			c = c.darkened(0.076 + 0.047 * sin(5.0 * x + t * 1.7))
		6:
			c = c.darkened(0.104*t*t)
		7:
			c = c.lightened(0.066+0.036*sin(22.0*x+9.0*t))
		8:
			c = c.lightened(0.062*exp(-pow((x+0.19+0.09*sin(9.0*t))/0.37,2))).darkened(0.14*t*t)
	return c


## Cada prega tem três cristas de luz e sombra. A profundidade diminui
## quando a malha está rente à coxa. Tudo é submetido em uma só malha.
func _front_drape(pts: Array, sx: float, unit: float) -> void:
	if unit < 15.0:
		return
	var weave := Wardrobe.weave(kit_fabric)
	var loose := float(Wardrobe.MOBILITY[kit_cut])*Wardrobe.material(kit_fabric).x
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	var shadow := Color("#080818",0.114+loose*0.199)
	var light := Color("#EEF5FF",(0.091+0.138*weave.y)*(0.45+loose*0.56))
	var col := [Color(shadow,0.0),shadow,light,Color(light,0.0)]
	var sag := _tilt * sx * 0.058
	for i in (8 if unit>45.0 else 4):
		var a: Vector2
		var b: Vector2
		var c: Vector2
		if i%2==0:
			var h := 0.38+0.064*i+sx*0.023*sin(0.7*i+kit_cut)-sag
			a = Vector2(0.065,h)
			b = Vector2(0.28,h-0.047+0.04*sin(sx*i+kit_cut))
			c = Vector2(0.6-0.039*i,h-0.14+0.068*sin(i+sx))
		else:
			var u := 0.155+0.083*i
			a = Vector2(u,0.104)
			b = Vector2(u+0.049*sx+sag,0.33)
			c = Vector2(u+0.069*sin(i+sx),0.62-0.225*cos(i*1.4)*cos(i*1.4)-sag)
		var radius := unit*(0.031+0.049*loose)/weave.z
		for q in 7:
			var t := float(q)/6.0
			var p := a.lerp(b,t)
			var tip := b.lerp(c,t)
			var norm := (tip-p).orthogonal().normalized()
			norm.x *= sx
			var mid := p.lerp(tip,t)
			var center := _textile(pts,sx,mid.x,mid.y)
			var fade := sin(t*PI)
			for j in 4:
				var pigment: Color = col[j]
				pigment.a *= fade
				colors.append(pigment)
				points.append(center+norm*radius*float([-1.0,-0.223,0.19,1.0][j])*fade)
				if j>0 and q>0:
					var k := points.size()-1
					idx.append_array([k-5,k-1,k,k-5,k,k-4])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),idx,points,colors)


func _short_finish(pts: Array, sx: float, U: float) -> void:
	var n := pts.size() - 1
	var last: Array = pts[n]
	var edge := 0 if sx < 0.0 else last.size() - 1
	var hem := PackedVector2Array()
	for cell: Array in last:
		hem.append(cell[0] - Vector2(0, U * 0.018))
	var thread_color := kit_thread if kit_thread.a > 0.0 else trim
	if kit_pattern in Wardrobe.INLAYS:
		for strip: Array in Wardrobe.inlays(kit_pattern, kit_width):
			var patch := []
			for i in range(1,strip.size()):
				var pair: Vector4 = strip[i]
				var row := []
				for j in 2:
					var u := pair[2*j]
					var v := pair[2*j+1]
					var ink := _lit(thread_color,sx*(u-0.46)*1.7,v*0.44)
					row.append([_textile(pts,sx,u,v),Color(ink,strip[0])])
				patch.append(row)
			_grid(patch)
	for line: Vector4 in Wardrobe.PANELS[kit_pattern]:
		var stripe := PackedVector2Array()
		var colors := PackedColorArray()
		var steps := clampi(ceili(Vector2(line.x - line.z, line.y - line.w).length() * n), 2, n)
		for step in steps + 1:
			var ratio := float(step) / steps
			var u := lerpf(line.x, line.z, ratio)
			var v := lerpf(line.y, line.w, ratio)
			stripe.append(_textile(pts, sx, u, v))
			var ink := _lit(thread_color, sx * (u - 0.419) * 1.65, v * 0.382)
			colors.append(Color(ink, 0.784 if kit_title else 0.581))
		draw_polyline_colors(stripe, colors, maxf(0.85, U * kit_width * (0.045 if kit_pattern == 2 else 0.021)), true)
	if kit_fabric == 2:
		for i in range(1, 9):
			var t := i * 0.1
			draw_line(_textile(pts, sx, t, 0.15), _textile(pts, sx, t, 0.96), Color(1, 1, 1, 0.094), maxf(0.6, U * 0.01), true)
			draw_line(_textile(pts, sx, 0.05, t), _textile(pts, sx, 0.96, t), Color(0, 0, 0, 0.12), maxf(0.55, U * 0.01), true)
	if kit_fabric >= 3:
		var lit := Color(shorts.lightened(0.64), 0.41)
		var thread := maxf(0.66, U * 0.012)
		match kit_fabric:
			3:
				var path := PackedVector2Array()
				for row in 10:
					var v := 0.13 + 0.09 * row
					path.append(_textile(pts, sx, 0.25 + 0.62 * smoothstep(0.0, 1.0, v), v))
				draw_polyline(path, Color("#080D17",0.43), thread * 3.0, true)
				draw_polyline(path, lit, thread, true)
			4:
				for i in 4:
					for j in 3:
						draw_circle(_textile(pts, sx, 0.76 + j * 0.047, 0.33 + 0.1 * i + 0.048 * (j % 2)),
							maxf(0.54, 0.013 * U), Color("#090B14",0.54), true, -1.0, true)
			6:
				for i in 8:
					for j in 4:
						draw_circle(_textile(pts,sx,0.51+j*0.075,0.29+0.068*i+0.024*(j%2)),maxf(0.54,U*0.009),Color("#00050C",0.51))
			7:
				for i in 5:
					for j in 3:
						var p := _textile(pts,sx,0.24+0.25*j,0.23+0.151*i)
						var radius := Vector2(0.061,0.104)*U
						draw_polyline(PackedVector2Array([p-Vector2(radius.x,0),p+Vector2(0,radius.y),p+Vector2(radius.x,0)]),Color(lit,0.23),thread*0.98,true)
			8:
				var path := PackedVector2Array()
				for i in 12:
					var v := 0.122+0.074*i
					path.append(_textile(pts,sx,0.89-0.42*sin(v*PI),v))
				draw_polyline(path,Color("#090B19",0.5),thread*2.68,true)
				draw_polyline(path,lit,thread,true)
			5:
				for i in 9:
					var u := 0.15 + 0.09 * i
					draw_line(_textile(pts, sx, u, 0.11), _textile(pts, sx, u - 0.11, 0.89), Color(lit, 0.119), thread, true)
	_front_drape(pts,sx,U)
	# O mesmo recorte do perfil segue as dobras da malha de cada coxa.
	for run: Vector4 in Wardrobe.SEAMS[kit_panel]:
		var line := PackedVector2Array()
		for i in 13:
			var t := float(i) / 12.0
			line.append(_textile(pts, sx, lerpf(run.x, run.z, t), lerpf(run.y, run.w, t)))
		draw_polyline(line, Color("#070A11", .54), maxf(1.1, U * .048), true)
		draw_polyline(line, _edge_color, maxf(.85, U * .031), true)
	if kit_piping:
		var inset := PackedVector2Array()
		for i in last.size():
			inset.append(_textile(pts, sx, float(i) / (last.size() - 1), .938))
		draw_polyline(inset, _edge_color, maxf(.82, U * .021), true)
	var dark := Color("#090C14", 0.65)
	var bias := 0.067 if kit_cut == 4 else 0.035
	draw_polyline(hem, Color(trim, 0.92) if kit_band else dark, maxf(0.8, U * bias), true)
	if U>20.0:
		var stitching := PackedVector2Array()
		for point: Vector2 in hem:
			stitching.append(point-Vector2(0,U*(bias*0.5+0.014)))
		draw_polyline(stitching,Color("#F4F5FF",0.38),maxf(0.57,U*0.009),true)
	var path := PackedVector2Array()
	for i in range(1, n + 1):
		var p: Vector2 = pts[i][edge][0]
		var v := float(i)/n
		var delta := 0.068 + 0.13*smoothstep(0.48,0.93,v)
		if kit_cut == 6:
			delta = 0.064 + 0.215 * sin(PI*v)
		elif kit_cut == 7:
			delta = 0.082 + 0.22 * (1.0-smoothstep(0.08,0.78,v))
		path.append(p - Vector2(sx * U * delta, 0))
	draw_polyline(path, dark, maxf(0.82, U * (0.061 if kit_stripe else 0.023)), true)
	if kit_stripe:
		var vent: float = Wardrobe.BLOCKS[kit_cut].w
		if vent > 0.0:
			path[-1] = path[-1].lerp(last[edge][0],0.63)
		draw_polyline(path,Color(trim,0.94),maxf(0.9,U*0.04),true)
	var p: Vector2 = pts[roundi(n * 0.55)][edge][0]
	_print_mark(p - Vector2(sx * U * 0.31, 0), U * 0.89)
	if kit_label != "" and sx < 0.0:
		_name_label(pts, sx, U)


## A mesma etiqueta do boneco da luta: bandeira e sobrenome perto da barra.
func _name_label(pts: Array, sx: float, U: float) -> void:
	var left := _textile(pts, sx, 0.80, 0.8)
	var right := _textile(pts, sx, 0.10, 0.8)
	var tall := absf(_textile(pts, sx, 0.5, 1.0).y - _textile(pts, sx, 0.5, 0.0).y)
	var high := minf(absf(right.x - left.x) / KitLabel.RATIO / maxf(1.0, tall), 0.36)
	var spot := func(q: Vector2) -> Vector2:
		return _textile(pts, sx, 0.80 - 0.70 * q.x, 0.91 - high * (1.0 - q.y))
	var cells := KitLabel.flag_cells(kit_nation)
	if not cells.is_empty():
		var size := KitLabel.FLAG_BOX.size / Vector2(KitLabel.CELLS)
		for y in KitLabel.CELLS.y:
			for x in KitLabel.CELLS.x:
				var a := KitLabel.FLAG_BOX.position + size * Vector2(x, y)
				var tint := _lit(cells[y * KitLabel.CELLS.x + x], 0.0, 0.3)
				draw_primitive([spot.call(a), spot.call(a + Vector2(size.x, 0)), spot.call(a + size), spot.call(a + Vector2(0, size.y))], [tint, tint, tint, tint], [])
	var ink := KitLabel.ink(shorts)
	for path: PackedVector2Array in KitLabel.strokes(kit_label):
		var line := PackedVector2Array()
		for q in path:
			line.append(spot.call(q))
		draw_polyline(line, ink, maxf(0.6, U * 0.0145 * KitLabel.weight(kit_label)), true)


func _print_mark(center: Vector2, U: float) -> void:
	var accent := Wardrobe.badge_ink(shorts, kit_title)
	var body := shorts.darkened(0.71) if accent.get_luminance() > 0.36 else Color("#F4EDD9")
	var u := Vector2.RIGHT * U * 0.099
	var v := Vector2.DOWN * U * 0.111
	var outer := Transform2D(u, v, center)
	draw_colored_polygon(outer * Wardrobe.BADGE, accent)
	if U < 21.0:
		return
	draw_colored_polygon(Transform2D(u * 0.818, v * 0.818, center) * Wardrobe.BADGE, body)
	if U > 37.0:
		var motif := Wardrobe.CROWN if kit_title else Wardrobe.PULSE
		draw_polyline(outer * motif, accent, maxf(0.65, U * 0.0118), true)
		if kit_title:
			draw_line(center - u * 0.402 + v * 0.336, center + u * 0.402 + v * 0.336, accent, maxf(0.61, U * 0.01), true)
	else:
		draw_circle(center, U * 0.033, accent)


## Top esportivo das lutadoras: decote redondo, alças, cava e o volume do busto na luz de cima.
func _top_fem(cx: float, rows: Array, ys: float, y_chest: float, nw: float, U: float, bust: float) -> void:
	var col := shorts.darkened(0.15)
	if col.get_luminance() < 0.07:
		col = col.lightened(0.08)
	# Modelagem de compressão para MMA. O tecido distribui a tensão pela
	# largura do tórax, sem copas ou divisão estampada pela iluminação.
	var y_neck := y_chest - U * (0.374 - 0.014 * bust)
	var y_strap := ys + U * 0.276
	var y_arm := y_chest - U * 0.158
	var y_bot := y_chest + U * (0.287 + 0.086 * bust)
	var yb := y_chest + U * (0.016 + 0.039 * bust)
	var ry := U * (0.253 + 0.051 * bust)
	var top_y := func(a: float) -> float:
		if a <= 0.5:
			return y_neck - (y_neck - y_strap) * pow(a * 2.0, 2.4)
		return lerpf(y_strap, y_arm, smoothstep(0.583, 0.984, a))
	var nu := 24
	var nv := 12
	var pts: Array = []
	for j in nv + 1:
		var t := float(j) / nv
		var row: Array = []
		for i in nu + 1:
			var u := lerpf(-1.0, 1.0, float(i) / nu)
			var au := absf(u)
			var y := lerpf(top_y.call(au), y_bot + U * 0.03 * (1.0 - u * u), t)
			var dy := (y - yb) / ry
			var span := exp(-dy * dy)
			var w := _row_w(rows, y) * (0.993 + 0.009 * bust * span)
			var c := _lit(col, u * (0.787 + 0.048 * span), 0.12 + t * 0.196)
			var broad := exp(-pow((dy + 0.53) / 0.783, 2) - pow((u + 0.149) / 0.844, 2))
			var pull := exp(-pow((au - 0.49 + t * 0.229) / 0.174, 2) - pow((dy + 0.841) / 0.478, 2))
			var tension := 0.091 + 0.052 * bust
			var fold := t + 0.27 * au - 0.841
			var tuck := smoothstep(0.264, 0.769, au) * (exp(-pow((fold - 0.046) / 0.084, 2)) - 1.27 * exp(-pow(fold / 0.069, 2)))
			c = c.lightened(tension * broad + 0.074 * pull + 0.085 * maxf(0.0, tuck))
			c = c.darkened(0.219 * maxf(0.0, -tuck))
			c = c.darkened((0.138 + 0.094 * bust) * smoothstep(0.0, 0.91, dy))
			var lower_band := smoothstep(0.655, 0.949, t)
			c = c.darkened((0.108 + 0.058 * bust) * lower_band)
			var panel := smoothstep(0.67, 0.78, au + t * 0.17)
			c = c.lerp(Color("#0B0E18"), 0.50 * panel)
			row.append([Vector2(cx + u * w, y), c])
		pts.append(row)
	# Alças por baixo da malha do top
	for sx: float in [-1.0, 1.0]:
		var w_s := _row_w(rows, y_strap)
		var a0 := Vector2(cx + sx * w_s * 0.431, y_strap + U * 0.092)
		var a1 := Vector2(cx + sx * w_s * 0.684, y_strap + U * 0.092)
		# O alto da alça pousa no trapézio (antes ficava solta acima do ombro).
		var xb0 := nw + U * 0.033
		var xb1 := nw + U * 0.175
		var b0 := Vector2(cx + sx * xb0, _y_at_w(rows, xb0 + U * 0.02, ys - U * 0.05, y_strap))
		var b1 := Vector2(cx + sx * xb1, _y_at_w(rows, xb1 + U * 0.02, ys - U * 0.05, y_strap))
		var strap: Array = []
		for j in 6:
			var t := j * 0.2
			var curve := Vector2(-sx * U * 0.016 * sin(t * PI), 0)
			var row: Array = []
			for k in 5:
				var across := k * 0.25
				var p := b0.lerp(b1, across).lerp(a0.lerp(a1, across), t) + curve
				var tint := _lit(col, sx * lerpf(0.41, 0.65, across), 0.11 * t)
				row.append([p, tint.lightened(0.113 * (1.0 - t) * sin(PI * across))])
			strap.append(row)
		_grid(strap)
	_grid(pts, Vector2(87.0, 43.0))
	# Barra de baixo na cor de destaque e o friso do decote
	var hem := PackedVector2Array()
	var edge := PackedVector2Array()
	for i in nu + 1:
		hem.append((pts[nv][i] as Array)[0] + Vector2(0, -U * 0.025))
		edge.append((pts[0][i] as Array)[0])
	draw_polyline(hem, Color("#130E13", 0.46), maxf(1.8, U * 0.101), true)
	draw_polyline(hem, Color(trim, 0.92) if kit_band else col.darkened(0.46), maxf(1.5, U * 0.061), true)
	if kit_stripe:
		for sx: float in [-1.0, 1.0]:
			var line := PackedVector2Array()
			for i in nv + 1:
				var q := 12 + 8 * int(sx)
				var a: Vector2 = pts[i][q][0]
				var b: Vector2 = pts[i][q - 2 * int(sx)][0]
				line.append(a.lerp(b, float(i) / nv))
			draw_polyline(line, Color(trim, 0.83), maxf(0.7, U * 0.029), true)
	_print_mark(Vector2(cx, yb - 0.055 * U), U * 0.72)
	# As bainhas param no tecido das alças.
	var piping := _edge_color if kit_piping else Color(col.lightened(0.194), 0.69)
	var gauge := maxf(0.76, U * 0.017)
	draw_polyline(edge.slice(7, 18), piping, gauge, true)
	draw_polyline(edge.slice(0, 6), piping, gauge, true)
	draw_polyline(edge.slice(19), piping, gauge, true)


## Luva de MMA vestida na mão do braço pendurado: o punho da luva sai do antebraço (da largura
## do pulso, abrindo até a mão), a tira do velcro dá a volta nele na cor de destaque, e embaixo o
## acolchoado fechado, com o polegar na frente e a ponta dos dedos (luva aberta) por baixo. `wr` é
## o pulso, `wrist` a meia largura do antebraço ali e `U` já vem na escala da mão. Até a 1.68.0 a
## tira era uma barra reta mais larga que a luva, colada por cima.
## Dedo em perspectiva. O centro da falange recebe a luz, a pele
## comprime na articulação e termina numa ponta arredondada.
func _card_digit(a: Vector2, b: Vector2, c: Vector2, radius: float, pigment: Color, nail: bool) -> void:
	var rows: Array = []
	var axis := (c-b).normalized()
	var normal := Vector2(-axis.y,axis.x)
	for t: float in [0.0,0.16,0.36,0.43,0.51,0.683,0.791,0.867,0.926,0.973,0.995,1.0]:
		var joint := a.lerp(b,t).lerp(b.lerp(c,t),t)
		var k := 1.0 - absf(0.64-t)
		var thickness := radius * (0.94+0.084*k-0.113*t)
		if t > 0.76:
			thickness *= sqrt(maxf(0.015,1.0-pow((t-0.76)/0.24,2.0)))
		var strip: Array = []
		for j in 7:
			var u := (j-3.0)/3.0
			var center := joint + normal*thickness*u
			var crease := 0.166*exp(-pow((t-0.434)/0.051,2.0))
			var col := _lit(pigment,-u,0.31-0.22*k).darkened(0.17*u*u+crease+0.17*t*t)
			strip.append([center,col])
		rows.append(strip)
	_grid(rows)
	if radius > 1.1:
		var knuckle := (a+b*2.0+c)*0.25
		draw_line(knuckle-normal*radius*0.61,knuckle+normal*radius*0.48+axis*radius*0.091,Color(pigment.darkened(0.62),0.42),maxf(0.32,radius*0.076),true)
		if nail:
			var tip := c-axis*radius*0.71
			var shade := pigment.lerp(Color("#F2C3AB"),0.54)
			_soft(tip,radius*0.68,radius*0.79,Color(shade,0.88))
			_soft(tip-normal*radius*0.08,radius*0.41,radius*0.36,Color(shade.lightened(0.32),0.64))


## Cada seção define centro, meia largura e curvatura da peça de couro.
func _leather(p: Vector2, u: float, sx: float, sections: Array, leather: Color) -> Array:
	var mesh := []
	for s: Vector4 in sections:
		var row := []
		for i in 13:
			var x := (i - 6) / 6.0
			var pt := p + Vector2(sx * (s.x + x * s.z), s.y - s.w * x * x) * u
			var light := _lit(leather, x * sx, s.y * .18).darkened(.45 * x * x)
			row.append([pt, light.lightened(.15 * exp(-pow((x * sx + .34) * 3., 2.)))])
		mesh.append(row)
	_grid(mesh)
	return mesh


func _boxing_mitt(wr: Vector2, u: float, sx: float) -> void:
	var pad := _leather(wr, u, sx, [
		Vector4(0,-.27,.19,.018), Vector4(0,-.05,.20,.016), Vector4(-.02,.10,.226,.012),
		Vector4(-.043,.23,.278,.016), Vector4(-.051,.40,.302,.037), Vector4(-.063,.53,.279,.054),
		Vector4(-.064,.605,.223,.052), Vector4(-.064,.639,.142,.023), Vector4(-.064,.65,.031,.003)], glove)
	var seam := Color(glove.darkened(.78), .84)
	_soft(wr + Vector2(-.14 * sx, .31) * u, u * .19, u * .22, seam)
	_card_digit(wr + Vector2(-sx*.135,.114)*u, wr + Vector2(-sx*.244,.246)*u,
		wr + Vector2(-sx*.218,.392)*u, u*.103, glove, false)
	for i in [1, 2]:
		var line := PackedVector2Array()
		for cell: Array in pad[i]:
			line.append(cell[0])
		draw_polyline(line, seam, maxf(.65, u*.021), true)
	_leather(wr, u, sx, [Vector4(0,-.214,.203,.019),Vector4(0,-.072,.21,.016)], Color("#C8102E"))
	for dy: float in [.264, .333]:
		var mid := wr + Vector2(.042*sx,dy)*u
		draw_polyline(PackedVector2Array([mid + Vector2(-.111,.057)*u, mid, mid + Vector2(.111,.057)*u]),
			Color("#F4EFDF"), maxf(.9, u*.034), true)


func _boxing_boot(foot: Vector2, knee: Vector2, u: float, sx: float, loaded: float) -> void:
	var tilt := (foot.lerp(knee,.27).x - foot.x) * sx / u
	var toe := .139 - .056 * loaded
	var laces := Color("#ECEAE0") if boxing_boot.get_luminance() < .4 else Color("#343947")
	_soft(foot + Vector2(sx*toe, .016)*u, .34*u, .067*u, Color(0,0,0,.45))
	var boot := _leather(foot, u, sx, [
		Vector4(tilt,-.897,.245,.038),Vector4(tilt,-.836,.246,.037),Vector4(tilt*.65,-.641,.215,.033),
		Vector4(0,-.43,.194,.029),Vector4(.02,-.308,.203,.035),Vector4(toe*.75,-.192,.226,.036),
		Vector4(toe,-.10,.237,.044),Vector4(toe,-.038,.221,.058)], boxing_boot)
	for i in [1, 6, 7]:
		var strip := PackedVector2Array()
		for cell: Array in boot[i]:
			strip.append(cell[0])
		draw_polyline(strip, Color("#12141B"), maxf(.97, u*(.08 if i == 7 else .027)), true)
		draw_polyline(strip, laces, maxf(.6, u*(.042 if i == 7 else .014)), true)
	for j in 6:
		var t := .193 + j * .095
		for side: float in [.287, .713]:
			draw_line(_textile(boot, 1., side, t), _textile(boot, 1., 1.-side, t+.095),
				laces, maxf(.75, u*.018), true)
	draw_line(_textile(boot,1.,.80,.30), _textile(boot,1.,.92,.60), _edge_color, maxf(.9,u*.044), true)


func _glove(wr: Vector2, wrist: float, U: float, sx: float) -> void:
	if boxing:
		_boxing_mitt(wr, U, sx)
		return
	var clench := 0.215 + 0.74 * _flex * (0.83 + 0.17 * sx * _lead)
	var turn := 0.021 + clench * 0.037
	var c := wr + Vector2(-sx * U * turn, U * 0.249)
	var seam := Color(glove.darkened(0.83), 0.81)
	for finger in 4:
		var x := (float(finger) - 1.5) * 0.087
		var reach := float([0.313, 0.350, 0.333, 0.288][finger]) - clench * (0.039 + 0.014 * finger)
		var tilt := -0.018 - 0.041 * clench - x * 0.078
		var a := c+Vector2(sx*x,0.092)*U
		var b := c + Vector2(sx * (x + tilt * 0.091), 0.254 - 0.017 * clench) * U
		var tip := c+Vector2(sx*(x+tilt),reach)*U
		var r := U * (0.052 - 0.0021 * finger)
		_card_digit(a,b,tip,r,_skin.darkened(0.03+0.036*finger),true)
		var root := a.lerp(b,0.685)
		draw_line(root-Vector2(r*0.91,0.0),root+Vector2(r*0.91,-0.011*U*sx),glove.darkened(0.56),maxf(0.38,0.017*U),true)
	# A linha do couro desce sobre o médio e sobe sobre o mínimo.
	var pad_rows: Array = []
	for shape in [[-0.201,0.139],[-0.153,0.162],[-0.107,0.18],[-0.043,0.196],[0.016,0.215],[0.061,0.222],[0.107,0.219],[0.156,0.206],[0.182,0.191],[0.193,0.179]]:
		var row: Array = []
		for i in 17:
			var v := float(i) / 8.0 - 1.0
			var y := float(shape[0])
			var side := v * float(shape[1]) - y * 0.052
			var end := smoothstep(0.018,0.185,y)
			var z := y - (0.039*v*v+0.014*v)*end
			z += 0.006*end*sin(12.4*v+0.15)
			var lit := exp(-pow((v*sx+0.32)/0.62,2.0)-pow((y-0.037)/0.125,2.0))
			var col := glove.lightened(0.164 * lit).darkened(0.52 * absf(v*v) + end * 0.29)
			row.append([c + Vector2(sx * side, z) * U, col])
		pad_rows.append(row)
	_grid(pad_rows)
	var thumb := c + Vector2(-sx * 0.168, 0.029) * U
	var joint := thumb + Vector2(-sx * 0.091, 0.141) * U
	var end := thumb + Vector2(sx * (-0.016 + 0.092 * clench), 0.246 - 0.044 * clench) * U
	_soft(joint+Vector2(sx*U*0.058,0),0.099*U,0.132*U,Color(0.0,0.0,0.0,0.54))
	_card_digit(thumb,joint,end,0.059*U,_skin.darkened(0.021),true)
	var start := thumb+Vector2(sx*0.09,-0.154)*U
	var knuckle := thumb + Vector2(-sx * 0.042, 0.134) * U
	_card_digit(start, thumb + Vector2(-sx * 0.075, -0.032) * U, knuckle, U * 0.078, glove.lightened(0.039), false)
	_soft(thumb + Vector2(-sx * 0.031, 0.016) * U, 0.049 * U, 0.097 * U, Color(glove.lightened(0.347), 0.37))
	draw_line(knuckle + Vector2(-sx * 0.032, -0.025) * U, knuckle + Vector2(sx * 0.038, -0.036) * U, seam, maxf(0.62, 0.012 * U), true)
	# Punho da luva: do pulso até o acolchoado, um cilindro que abre um pouco.
	var y_top := wr.y - U * 0.139
	var y_bot := c.y - U * 0.08
	var w_top := maxf(wrist * 1.19, U * 0.143)
	var w_bot := U * 0.174
	var cuff: Array = []
	for r in 3:
		var t := float(r) / 2.0
		var y := lerpf(y_top, y_bot, t)
		var hw := lerpf(w_top, w_bot, t * t)
		var x0 := lerpf(wr.x, c.x, t)
		var row: Array = []
		for q in 7:
			var x := lerpf(-1.0, 1.0, float(q) / 6.0)
			row.append([Vector2(x0 + x * hw, y + U * 0.015 * (1.0 - x * x)), _lit(glove, x, 0.1 + 0.2 * t)])
		cuff.append(row)
	_grid(cuff)
	# A tira do velcro dá a volta no punho: da largura dele, o meio mais baixo que as pontas, as
	# beiradas escurecendo onde o cilindro foge da vista e a sombra dela no couro logo abaixo.
	var band: Array = []
	for r in 3:
		var t := lerpf(0.16, 0.59, float(r) / 2.0)
		var y := lerpf(y_top, y_bot, t)
		var hw := lerpf(w_top, w_bot, t * t) * 1.03
		var x0 := lerpf(wr.x, c.x, t)
		var row: Array = []
		for q in 9:
			var x := lerpf(-1.0, 1.0, float(q) / 8.0)
			var col := _lit(trim.darkened(0.073 + 0.167 * absf(float(r) - 0.7)), x, 0.05)
			col = col.lightened(0.19 * exp(-pow((x + 0.26) / 0.291, 2.0)))
			row.append([Vector2(x0 + x * hw, y + U * 0.02 * (1.0 - x * x)), col.darkened(0.3 * pow(absf(x), 3.0))])
		band.append(row)
	var under := PackedVector2Array()
	for cell: Array in band[2]:
		under.append(cell[0] + Vector2(0, U * 0.012))
	draw_polyline(under, Color(0, 0, 0, 0.35), maxf(1.0, U * 0.03), true)
	_grid(band)
	var tab := 5 if sx > 0.0 else 3
	draw_line(band[0][tab][0], band[2][tab][0], Color(trim.darkened(0.72), 0.83), maxf(0.46, U * 0.012), true)
	for i in range(1, 8, 2):
		var offset := Vector2.UP * U * 0.016
		draw_line(band[2][i][0] + offset, band[2][i + 1][0] + offset, Color(trim.lightened(0.64), 0.54), maxf(0.31, U * 0.004), true)
	var rim := PackedVector2Array()
	for cell: Array in pad_rows[-1]:
		rim.append(cell[0])
	draw_polyline(rim, seam, maxf(0.65,U * 0.014),true)
	for k in 4:
		var x := (k - 1.5) * 0.091
		var pad := c + Vector2(sx*x, 0.083 - x*x*0.61 - x*0.16) * U
		_soft(pad, U * 0.054, U * 0.093, Color(glove.lightened(0.3), 0.39))
		if k < 3:
			draw_line(pad + U * Vector2(sx*0.046,-0.036),pad + U * Vector2(sx*0.035,0.1),seam,maxf(0.45,U*0.012),true)
	var stitch := Color(glove.lightened(0.34),0.58)
	for i in range(1,15,2):
		var shift := Vector2.UP*U*0.015
		draw_line(rim[i]+shift,rim[i+1]+shift,stitch,maxf(0.32,U*0.005),true)
	var a := c+Vector2(sx*0.023,-0.038)*U
	draw_line(a+Vector2(sx*0.046,-0.016)*U,a+Vector2(-sx*0.029,0.058)*U,trim,maxf(0.55,U*0.019),true)
	draw_line(a+Vector2(sx*0.018,-0.019)*U,a+Vector2(-sx*0.043,0.043)*U,stitch,maxf(0.34,U*0.009),true)


## Elipse com luz de cilindro.
func _blob(c: Vector2, rx: float, ry: float, base: Color, lum: float) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.append(c + Vector2(-rx * 0.3, -ry * 0.3))
	cols.append(_lit(base, -0.4, 0.0).lightened(0.05 * lum))
	for i in 25:
		var a := float(i) / 24.0 * TAU
		var p := Vector2(cos(a), sin(a))
		pts.append(c + Vector2(p.x * rx, p.y * ry))
		cols.append(_lit(base, p.x, 0.3 + 0.3 * p.y))
	var idx := PackedInt32Array()
	for i in 24:
		idx.append_array([0, i + 1, i + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)


func _soft(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array([c])
	var cols := PackedColorArray([col])
	for i in 17:
		var a := float(i) / 16.0 * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		cols.append(Color(col, 0.0))
	var idx := PackedInt32Array()
	for i in 16:
		idx.append_array([0, i + 1, i + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)


## Peças de tatuagem do lutador (InkArt): as mesmas do retrato e da luta, com a do pescoço.
func _ink_pieces() -> Array:
	return RigInk.for_face(_f)


## Tatuagens do peito (peitoral, peito de lado a lado, esterno, clavícula): antes dos braços, que
## passam na frente delas. O peito é um cilindro: a peça encolhe na curva e some na borda do corpo.
func _torso_ink(inks: Array, cx: float, rows: Array, sw: float, y_chest: float, U: float) -> void:
	for pc: Dictionary in inks:
		var sx: float = float(pc.get("sx", 1.0))
		var c := Vector2.ZERO
		var h := 0.0
		var rot := 0.0
		var asp := -1.0
		match String(pc["z"]):
			"pec":
				c = Vector2(cx + sx * sw * 0.42, y_chest - U * 0.156)
				h = U * 0.256
			"chest":
				# Asas e águia ocupam o alto do peito; escrita é uma linha (antes as asas saíam com a
				# altura de uma linha de letra e viravam uma fita espetada, como uma costura).
				h = U * (0.235 if String(pc["m"]) in InkStudio.TALL else 0.11)
				c = Vector2(cx, y_chest - U * 0.22)
				asp = sw * 0.8 / h
			"sternum":
				c = Vector2(cx, y_chest - (0.2 * U if pc.m == "crowned_t" else 0.0))
				h = U * 0.2
			"belly":
				c = Vector2(cx, lerpf(y_chest, float(rows[8][0]), 0.62))
				h = U * (0.115 if String(pc["m"]) in ["script", "blackletter", "roman"] else 0.23)
				asp = 1.5
			"flank":
				c = Vector2(cx + sx * float(rows[7][1]) * 0.77, lerpf(y_chest, float(rows[8][0]), 0.58))
				h = U * 0.28
				asp = 0.59
			"clav":
				h = U * 0.035
				c = Vector2(cx + sx * sw * 0.4, y_chest - U * 0.42)
				rot = sx * 0.13
				asp = sw * 0.28 / h
			_:
				continue
		h *= float(pc.get("scale", 1.0))
		_ink_draw(pc, h, asp, func(v: Vector2) -> Array:
			var p := c + (v * h).rotated(rot)
			var R := maxf(1.0, _row_w(rows, p.y) * 1.06)
			var ang := clampf((p.x - cx) / R, -1.5, 1.5)
			var x := sin(ang)
			var edge := 1.0 - smoothstep(0.9, 0.99, absf(x))
			return [Vector2(cx + R * x, p.y), edge, x])


## Ombro (`delt`), manga fechada (`sleeve`) e antebraço (`forearm`, 1.75) do braço `sx`: a peça dá a
## volta no braço, um cilindro em volta do eixo dele, virada um pouco para fora, e some atrás dele;
## não passa do alto do ombro nem entra na luva.
func _arm_ink(inks: Array, shape: Array, sx: float, sh: Vector2, el: Vector2, wr: Vector2, U: float) -> void:
	var axis: Array = shape[0]
	var out: Array = shape[1]
	var inn: Array = shape[2]
	var y_top := float(axis[0][0])
	var up := el.y - sh.y
	for pc: Dictionary in inks:
		var z := String(pc["z"])
		if not z in ["delt", "sleeve", "forearm"] or float(pc.get("sx", 1.0)) != sx:
			continue
		var sleeve := z == "sleeve"
		var cy := sh.y + up * (0.42 if sleeve else 0.2)
		var h := up * (0.445 if sleeve else 0.235)
		var turn := 0.18 if sleeve else 0.31
		var piece := pc
		var y_end := INF
		if z == "forearm":
			# Antebraço: do cotovelo até perto da luva, no desenho estreito da luta 2D.
			var low := wr.y - el.y
			cy = el.y + low * 0.46
			h = low * 0.34
			turn = 0.2
			y_end = wr.y - U * 0.08
			piece = pc.duplicate()
			piece["z"] = "sleeve"
			piece["asp"] = float(RigInk.ASP_2D["forearm"])
		h *= float(pc.get("scale", 1.0))
		_ink_draw(piece, h, -1.0, func(v: Vector2) -> Array:
			var q := v * h
			# Reduz o encurtamento no topo do deltoide e afina rumo ao punho.
			var bend := 0.062 * minf(1.0, v.x * v.x)
			var y := cy + q.y - h * bend
			q.x *= (1.0 - 0.14 * v.y) if z == "forearm" else 1.0 - 0.12 * v.y * v.y
			var wo := _row_w(out, y)
			var wi := _row_w(inn, y)
			var ang := q.x / maxf(1.0, (wo + wi) * 0.5) + turn
			var x := sin(clampf(ang, -1.6, 1.6))
			var px := _row_w(axis, y) + sx * x * (wo if x > 0.0 else wi)
			var vis := (1.0 - smoothstep(1.2, 1.55, absf(ang))) * smoothstep(y_top + U * 0.03, y_top + U * 0.1, y)
			if sleeve:
				# A manga acaba esfumando no meio do braço, em vez de um corte reto.
				vis *= 1.0 - smoothstep(0.72, 1.0, v.y)
			if y_end < INF:
				vis *= 1.0 - smoothstep(y_end - U * 0.06, y_end, y)
			return [Vector2(px, y), vis, sx * x])


## A peça acompanha a curva da coxa ou da panturrilha. O calção é desenhado depois.
func _leg_ink(inks: Array, shape: Array, sx: float, hip: float, knee: float, ankle: float) -> void:
	for pc: Dictionary in inks:
		if pc.z not in ["calf", "thigh"] or float(pc.sx) != sx:
			continue
		var calf: bool = pc.z == "calf"
		var cy := lerpf(knee, ankle, 0.42 - float(_f.anatomy.calf_height) * 0.5) if calf else lerpf(hip, knee, 0.73)
		var h := ((ankle - knee) * 0.245 if calf else (knee - hip) * 0.176) * float(pc.get("scale", 1.0))
		_ink_draw(pc, h, RigInk.ASP_2D[pc.z], func(v: Vector2) -> Array:
			var y := cy + h * v.y
			var w := _row_w(shape[1], y)
			var angle := v.x * h / maxf(1.0, w) + sx * (0.39 if calf else 0.21)
			var x := sin(clampf(angle, -1.55, 1.55))
			var px := _row_w(shape[0], y) + x * (w if sx * x > 0.0 else _row_w(shape[2], y))
			return [Vector2(px, y), 1.0 - smoothstep(1.06, 1.5, absf(angle)), x])


func _chest_hair(cx: float, width: float, chest: float, waist: float, unit: float) -> void:
	var density := AthleteAnatomy.chest_hair(_f)
	if density < 0.04 or unit < 22.0 or Wardrobe.outfit(look) != 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(_f.ink_seed), "pelos do tronco"])
	var shade := (_f.beard_col as Color).darkened(0.17)
	var strokes := PackedVector2Array()
	for i in roundi(390 * density):
		var upper := i % 5 != 0
		var x := clampf(rng.randfn(0.0, 0.31 if upper else 0.052), -0.72, 0.72)
		var y := chest - unit * clampf(rng.randfn(0.11 + 0.13 * absf(x), 0.117), -0.23, 0.34) if upper else lerpf(chest, waist, rng.randf())
		var root := Vector2(cx + x * width, y)
		var d := Vector2(x * 1.15 + rng.randf_range(-0.36, 0.36), 1) * unit * rng.randf_range(0.017, 0.054)
		strokes.append(root)
		strokes.append(root + d)
	if not strokes.is_empty():
		draw_multiline(strokes, Color(shade, 0.32), maxf(0.62, unit * 0.008), true)


func _arm_vessels(shape: Array, sx: float, sh: Vector2, el: Vector2, wr: Vector2, unit: float) -> void:
	var amount := AthleteAnatomy.vascularity(_f)
	if amount < 0.06 or unit < 22:
		return
	for line in 3:
		var points := PackedVector2Array()
		var widths := PackedFloat32Array()
		var tint := PackedColorArray()
		for i in 19:
			var t := float(i) / 18
			var y := lerpf(el.y, wr.y, t * 0.78) if line == 0 else lerpf(sh.y, el.y, 0.29 + t * 0.68)
			if line == 2:
				y = lerpf(el.y, wr.y, 0.17 + t * 0.29)
			var x := 0.14 + 0.26 * sin(t * 5.0 + sx) if line == 0 else 0.43 - t * 0.65 + 0.09 * sin(t * 7.2)
			if line == 2:
				x = 0.14 + 0.26 * sin(0.17 / 0.78 * 5.0 + sx) - 0.65 * t
			points.append(Vector2(_row_w(shape[0], y) + sx * x * _row_w(shape[1], y), y))
			widths.append(maxf(0.57, unit * 0.017) * sin(PI * t))
			tint.append(_skin.darkened(0.39).lerp(Color("#243C35"), 0.42))
		_ink_ribbon(points, widths, tint, amount * 0.181)
		for i in points.size():
			points[i].x -= unit * 0.009
			tint[i] = _skin.lightened(0.176)
		_ink_ribbon(points, widths, tint, amount * 0.175)


## Tatuagem do pescoço (a mesma do retrato), na lateral, depois do pescoço e antes da cabeça.
func _neck_ink(inks: Array, cx: float, nw: float, chin: float, ys: float, U: float) -> void:
	for pc: Dictionary in inks:
		if String(pc["z"]) != "neck":
			continue
		var sx: float = float(pc.get("sx", 1.0))
		var top := chin + U * 0.04
		var base := ys + U * 0.06
		var h := maxf(2.0, (base - top) * 0.5)
		var c := Vector2(cx + sx * nw * 0.4, lerpf(top, base, 0.56))
		var rot := -sx * 0.12
		h *= float(pc.get("scale", 1.0))
		_ink_draw(pc, h, -1.0, func(v: Vector2) -> Array:
			var p := c + (v * h).rotated(rot)
			var R := nw * 1.05
			var x := sin(clampf((p.x - cx) / R, -1.5, 1.5))
			var vis := (1.0 - smoothstep(0.82, 0.97, absf(x))) * smoothstep(chin - U * 0.02, chin + U * 0.03, p.y) * (1.0 - smoothstep(base - U * 0.02, base + U * 0.04, p.y))
			return [Vector2(cx + R * x, p.y), vis, x])


## Desenha uma peça inteira, como o retrato (`PortraitView._ink_piece`): traço com pressão,
## preenchimento e sombreado. A tinta escurece a pele já iluminada no ponto (a luz e a sombra do
## corpo passam por ela), espalha um pouco por baixo da pele e desbota e azula com os anos.
## `place(v)` leva um ponto do desenho (y de -1 a 1) para [ponto na tela, visível de 0 a 1, x da
## normal]. Até a 1.69.0 a figura de frente usava só o contorno das peças da luta, solto por cima
## do braço: a manga virava um quadrado quadriculado entre o peito e o ombro e o arame farpado no
## peito parecia uma costura.
func _ink_draw(pc: Dictionary, h: float, asp: float, place: Callable) -> void:
	if h * 2.0 < 5.0:
		return
	if pc.has("cm"):
		_ink_plate(pc, h, place)
		return
	var piece := pc.duplicate()
	if asp > 0.0:
		piece["asp"] = clampf(asp, 0.4, 8.0)
	var fade: float = float(pc.get("fade", 0.2))
	var dark := clampf(float(_f.get("skin_i", 3.0)) / 9.0, 0.0, 1.0)
	var strength := (0.88 - 0.28 * fade) * (1.0 - 0.18 * dark)
	var ink_col := func(nx: float, ink: int, a: float) -> Color:
		var m := InkArt.pigment(ink, fade)
		var sk := _skin_light(_skin, Vector3(nx * 0.85, -0.12, sqrt(maxf(0.08, 1.0 - nx * nx * 0.76))).normalized())
		return Color(sk.r * m.r, sk.g * m.g, sk.b * m.b, clampf(a, 0.0, 1.0))
	for it: Dictionary in InkArt.motif(piece):
		var ink := int(it["c"])
		match int(it["k"]):
			InkArt.BLOB:
				var o: Vector2 = it["o"]
				var rr: Vector2 = it["r"]
				var a := float(it["a"]) * 0.95 * strength
				var m0: Array = place.call(o)
				var pts := PackedVector2Array([m0[0]])
				var cols := PackedColorArray([ink_col.call(float(m0[2]), ink, a * float(m0[1]))])
				var idx := PackedInt32Array()
				for i in 14:
					var ang := TAU * i / 14.0
					var mi: Array = place.call(o + Vector2(cos(ang) * rr.x, sin(ang) * rr.y))
					pts.append(mi[0])
					cols.append(ink_col.call(float(mi[2]), ink, 0.0))
					idx.append_array([0, 1 + i, 1 + (i + 1) % 14])
				RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
			InkArt.FILL:
				var src: PackedVector2Array = it["p"]
				var a := float(it["a"]) * 0.88 * strength
				if a <= 0.01:
					continue
				# O recorte sai do desenho plano: a curva do corpo pode cruzar as bordas projetadas.
				var tri := Geometry2D.triangulate_polygon(src)
				if tri.is_empty():
					continue
				var pts := PackedVector2Array()
				var cols := PackedColorArray()
				for v in src:
					var mv: Array = place.call(v)
					pts.append(mv[0])
					cols.append(ink_col.call(float(mv[2]), ink, a * float(mv[1]) * InkArt.density(v)))
				RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), tri, pts, cols)
				var ring := pts.duplicate()
				ring.append(pts[0])
				var rc := cols.duplicate()
				rc.append(cols[0])
				var ws := PackedFloat32Array()
				ws.resize(ring.size())
				ws.fill(0.0)
				_ink_ribbon(ring, ws, rc, 1.0)
			_:
				var src: PackedVector2Array = it["p"]
				var pts := PackedVector2Array()
				var cols := PackedColorArray()
				for v in src:
					var mv: Array = place.call(v)
					pts.append(mv[0])
					cols.append(ink_col.call(float(mv[2]), ink, float(mv[1])))
				var ws: PackedFloat32Array = (it["w"] as PackedFloat32Array).duplicate()
				for i in ws.size():
					ws[i] *= h
				# Tinta que espalha um pouco embaixo da pele (mais nas antigas)
				var wide := ws.duplicate()
				for i in wide.size():
					wide[i] = wide[i] * 2.2 + 1.2
				_ink_ribbon(pts, wide, cols, (0.09 + 0.10 * fade) * strength)
				_ink_ribbon(pts, ws, cols, 0.83 * strength)


## Peça do catálogo: a própria gravura, no tamanho dela em centímetros, numa grade que acompanha a curva do corpo.
func _ink_plate(pc: Dictionary, h: float, place: Callable) -> void:
	var sheet := InkPlate.texture(InkPlate.plate_of(pc))
	if sheet == null:
		return
	var art := sheet.get_size()
	var size := art * float(pc.cm) / maxf(art.x, art.y)
	if InkPlate.wraps(pc):
		size = Vector2(Body3D.INK_GIRTH.get(pc.z, 32.0), art.y * float(pc.cm) / art.x)
	var unit := _cm / h
	var dark := clampf(float(_f.get("skin_i", 3.0)) / 9.0, 0.0, 1.0)
	var ink := InkPlate.ink_of(pc, dark, true)
	const N := 12
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in N + 1:
		for i in N + 1:
			var at := Vector2(float(i) / N, float(j) / N)
			var v := ((at - Vector2(0.5, 0.5)) * size).rotated(float(pc.angle)) + Vector2(float(pc.x), float(pc.y))
			var m: Array = place.call(v * unit)
			var sk := _skin_light(_skin, Vector3(float(m[2]) * 0.85, -0.12, sqrt(maxf(0.08, 1.0 - float(m[2]) * float(m[2]) * 0.76))).normalized())
			pts.append(m[0])
			uvs.append(Vector2(1.0 - at.x if pc.flip else at.x, at.y))
			cols.append(Color(sk.r * ink.x / 255.0, sk.g * ink.y / 255.0, sk.b * ink.z / 255.0, clampf(float(m[1]), 0.0, 1.0) * 0.94))
			if i < N and j < N:
				var k := j * (N + 1) + i
				idx.append_array([k, k + 1, k + N + 1, k + 1, k + N + 2, k + N + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), sheet.get_rid())


## Traço de largura variável como faixa de triângulos com 0,8 px de borda suave. Abaixo de 0,8 px
## o traço afina na transparência, não na largura. `cols` traz a cor e a visibilidade de cada ponto.
func _ink_ribbon(pts: PackedVector2Array, ws: PackedFloat32Array, cols_in: PackedColorArray, a: float) -> void:
	var n := pts.size()
	if n < 2 or a <= 0.005:
		return
	var vs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n:
		var d := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		if d.length_squared() < 0.0001:
			d = Vector2.RIGHT
		var nn := Vector2(-d.y, d.x).normalized()
		var w := ws[i] * 0.5
		var ai := a
		if w < 0.4:
			ai *= maxf(0.15, w / 0.4)
			w = 0.4
		var core := Color(cols_in[i], cols_in[i].a * ai)
		var edge := Color(core, 0.0)
		vs.append_array([pts[i] + nn * (w + 0.8), pts[i] + nn * w, pts[i] - nn * w, pts[i] - nn * (w + 0.8)])
		cols.append_array([edge, core, core, edge])
		if i > 0:
			var b0 := (i - 1) * 4
			var q := i * 4
			for k in 3:
				idx.append_array([b0 + k, q + k, q + k + 1, b0 + k, q + k + 1, b0 + k + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, vs, cols)


## Na ficha o pé está em escorço. Com mais peso, o arco desce, o
## antepé se abre e os dedos passam a ocupar uma área maior na lona.
func _foot(p: Vector2, u: float, sx: float, loaded: float) -> void:
	var gy := p.y + u * 0.08
	var y0 := gy - u * 0.346
	var y1 := gy + u * 0.025
	var turn := 0.127 - 0.071 * loaded + 0.019 * _contour.taper
	var center := p.x + sx * u * turn
	var spread := (0.953 + 0.083 * loaded) * _contour.sole_span
	var shadow := Color(_skin.darkened(0.76), 0.47)
	var light := Color(_skin.lightened(0.43), 0.29)
	_soft(Vector2(center - sx * u * 0.027, gy + u * 0.059), u * 0.33, u * 0.067, Color(0.03, 0.02, 0.038, 0.43))
	_soft(Vector2(center - sx * u * 0.02, gy + u * 0.076), u * 0.224, u * 0.05, Color(0.03, 0.02, 0.038, 0.39))
	# As duas saliências dos maléolos ficam em alturas diferentes.
	# A borda interna recua antes do primeiro metatarso. A externa
	# desce em arco e encontra a base do dedo mínimo.
	var pts: Array = []
	var rows := 22 if u > 82.0 else 15
	var cols := 22 if u > 82.0 else 12
	for i in rows + 1:
		var t := float(i) / rows
		var t2 := t * t
		var inside := 0.127 + 0.019 * exp(-pow((t - 0.31) * 9.0, 2.0))
		inside += (0.087 + 0.016 * loaded) * smoothstep(0.46, 0.87, t) - 0.012 * smoothstep(0.88, 1.0, t)
		var outside := 0.127 + 0.017 * exp(-pow((t - 0.39) * 8.0, 2.0))
		outside += 0.084 * smoothstep(0.38, 0.84, t) - 0.035 * smoothstep(0.8, 1.0, t)
		var fore := smoothstep(0.31, 0.91, t)
		inside *= lerpf(1.0, spread, fore)
		outside *= lerpf(1.0, spread, fore)
		inside -= 0.018 * _contour.instep * sin(PI * fore)
		var xc := p.x + sx * u * turn * smoothstep(0.28, 0.96, t)
		var row: Array = []
		var instep := smoothstep(0.22, 0.52, t) * (1.0 - smoothstep(0.78, 1.0, t))
		for k in cols + 1:
			var x := lerpf(-1.0, 1.0, float(k) / cols)
			var px := xc + sx * x * u * (outside if x > 0.0 else inside)
			var y := lerpf(y0, y1, t) - u * (0.022 * x + 0.023 * x * x) * t2
			# A luz do terço distal da perna continua pelo tornozelo.
			var norm := Vector3(sx * x * 0.95, -0.286 * instep, sqrt(maxf(0.05, 1.0 - x*x*0.935))).normalized()
			var c := _skin_light(_skin, norm, 0.671).darkened(0.078 + 0.089 * t)
			var hollow := exp(-pow((t - 0.57) * 6.4, 2.0)) * smoothstep(0.25, 1.0, -x)
			var dark := 0.26 * pow(absf(x), 3.1) * t + 0.18 * hollow + 0.21 * smoothstep(0.83, 1.0, t)
			var bone := exp(-pow((t - (0.35 + x * 0.045)) * 10.0, 2.0)) * smoothstep(0.38, 0.85, absf(x))
			c = AthleteAnatomy.perfusion(c, 0.39 * bone + 0.27 * t)
			c = c.lightened(instep * 0.085 * _contour.instep * exp(-pow((x + 0.21) * 2.7, 2.0)) + 0.093 * bone)
			c = c.darkened(dark + 0.033 * instep * (1.0 - cos(12.5 * (x + 0.08) / (0.34 + 0.79 * t))))
			c.a = smoothstep(0.0, 0.29, t)
			row.append([Vector2(px, y), c])
		pts.append(row)
	_grid(pts)
	for sign_x: float in [-1.0, 1.0]:
		var ankle := Vector2(p.x + sx * sign_x * 0.107 * u, y0 + (0.142 + 0.017 * sign_x) * u)
		_soft(ankle + Vector2.DOWN * u * 0.024, u * 0.027, u * 0.047, Color(shadow, 0.36))
		_soft(ankle, u * 0.028, u * 0.034, light)
	# As cabeças dos metatarsos formam uma curva. A segunda pode
	# avançar tanto quanto o hálux, de acordo com o físico do atleta.
	var long_second := _contour.toe_arc
	var widths := [0.118, 0.079, 0.073, 0.064, 0.056]
	var lengths := [0.102 - long_second * 0.012, 0.079 + long_second * 0.028, 0.066 + long_second * 0.014, 0.054, 0.038]
	var x := center - sx * u * 0.216 * spread
	for i in 5:
		var width := u * float(widths[i]) * spread
		var top := y1 - u * (0.064 + 0.009 * maxf(0.0, i - 1.0))
		var bottom := gy + u * (float(lengths[i]) - 0.006 * loaded)
		var base := Vector2(x + sx * width * 0.5, top)
		var arch := Vector2(p.x + sx * (0.027 * i - 0.049) * u, y0 + 0.135 * u)
		if u > 58.0 and i < 4:
			# Tendões abrem em leque e desaparecem antes da junta.
			for step in 9:
				var phase := float(step + 1) * 0.1
				var line := arch.lerp(base, phase)
				line.x += sx * sin(PI * phase) * (0.007 * i - 0.012) * u
				_soft(line + Vector2.RIGHT * u * 0.006, u * 0.009, u * 0.029, Color(shadow, 0.083))
				_soft(line, u * 0.008, u * 0.024, Color(light, 0.096))
		_soft(base - Vector2.DOWN * u * 0.008, width * 0.53, width * 0.47, light)
		_toe(base, width * 0.5, bottom - top, sx, u >= 26.0, i, loaded, turn)
		x += sx * (width + u * (0.007 + loaded * 0.005 if i == 0 else 0.001))


## Falange proximal, junta e polpa. A extremidade se achata na lona,
## com a unha acompanhando a inclinação de cada dedo.
func _toe(top: Vector2, hw: float, h: float, sx: float, nail: bool, digit: int, loaded: float, turn: float) -> void:
	var big := digit == 0
	var tilt := sx * (turn * 0.91 + (-0.067 * loaded if big else 0.144 - 0.046 * digit))
	var pts: Array = []
	var rows := 17 if hw > 5.0 else 8
	var cols := 8 if hw > 5.0 else 4
	var joint := 0.23 if big else 0.32
	for i in rows + 1:
		var t := float(i) / rows
		var knuckle := exp(-pow((t - joint) * 7.2, 2.0))
		var width := hw * (0.905 + 0.095 * knuckle + (0.079 + 0.043 * loaded) * smoothstep(0.37, 0.7, t))
		var pad := smoothstep(0.57, 1.0, t)
		width *= pow(maxf(0.0, 1.0 - 0.91 * pow(pad, 2.65)), 0.34)
		var row: Array = []
		for k in cols + 1:
			var x := 2.0 * k / cols - 1.0
			var point := top + Vector2(x * width + t * h * tilt, h * t)
			var c := _lit(_skin, x * 0.96, 0.37 - 0.23 * t)
			var crease := exp(-pow((t - joint - 0.114 + 0.027 * x * x) * 22.0, 2.0))
			c = AthleteAnatomy.perfusion(c, (0.57 + 0.29 * loaded) * pad + knuckle * 0.38)
			c = c.lightened(0.064 * knuckle * (1.0 - x * x))
			c = c.darkened(0.264 * smoothstep(0.45, 1.0, absf(x)) + 0.24 * smoothstep(0.73, 1.0, t) + crease * 0.125)
			c.a = smoothstep(0.0, 0.23, t)
			row.append([point, c])
		pts.append(row)
	var tip := top + Vector2(tilt, 1.0) * h
	_soft(tip, hw * 1.12, h * 0.097, Color(0.041, 0.021, 0.029, 0.59))
	_grid(pts)
	if not nail:
		return
	var center := top + Vector2(tilt, 1.0) * (h * 0.705)
	var scale_x := hw * (0.594 if big else 0.502)
	var scale_y := h * (0.154 if big else 0.124)
	var plate := _skin.lerp(Color("#E3AE9B"), 0.35)
	if hw < 4.2:
		_soft(center, scale_x, scale_y, Color(plate, 0.85))
		return
	# Placa levemente convexa, meia-lua e borda livre.
	var nail_rows: Array = []
	for k in 7:
		var t := k / 3.0 - 1.0
		var row: Array = []
		for j in 7:
			var x := j / 3.0 - 1.0
			var px := x * scale_x * (1.0 - 0.21 * pow(t, 4.0))
			var py := scale_y * (t + (0.039 - 0.17 * t) * x * x)
			var c := plate.darkened(x * x * 0.19 + (0.25 if k == 0 else 0.0))
			c = c.lightened((0.16 if k == 6 else 0.0) + 0.092 * exp(-pow((x + 0.22) * 2.6, 2.0)))
			c.a = 0.85
			row.append([center + Vector2(px + py * tilt, py - px * tilt), c])
		nail_rows.append(row)
	_grid(nail_rows)


## Calçado fechado na escala individual do pé, com cabedal e sola.
func _shoe(p: Vector2, u: float, sx: float, col: Color) -> void:
	var shape := [Vector2(-0.17,-0.24),Vector2(0.12,-0.24),Vector2(0.25,-0.12),
		Vector2(0.57,0.015),Vector2(0.79,0.11),Vector2(0.82,0.21),
		Vector2(0.67,0.27),Vector2(0.12,0.19),Vector2(-0.19,0.12)]
	var poly := PackedVector2Array()
	for q: Vector2 in shape:
		poly.append(p+Vector2(sx*q.x,q.y)*u)
	_soft(p+Vector2(sx*0.30,0.24)*u,u*0.52,u*0.075,Color(0,0,0,0.34))
	var tint := PackedColorArray()
	for q: Vector2 in shape:
		tint.append(_lit(col.lerp(Color("343640"),0.45),sx*q.x,q.y+0.1))
	draw_polygon(poly,tint)
	var outline := poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline,Color("20222a"),maxf(0.65,u*0.025),true)
	var sole := PackedVector2Array()
	for q: Vector2 in [Vector2(-0.17,0.095),Vector2(0.12,0.16),Vector2(0.66,0.24),Vector2(0.80,0.19)]:
		sole.append(p+Vector2(sx*q.x,q.y)*u)
	draw_polyline(sole,Color("b5b8bd"),maxf(1.0,u*0.05),true)
	for i in 3:
		var center := p+Vector2(sx*(0.15+i*0.09),-0.10+i*0.05)*u
		draw_line(center+Vector2(-sx*0.08,0.015)*u,center+Vector2(sx*0.05,-0.025)*u,Color("d0d2d4"),maxf(0.55,u*0.018),true)


## Tecido com folga, mangas separadas e pregas nas articulações.
func _clothes(cx: float, rows: Array, ys: float, hip: float, ankle: float, arm_w: float, arms: Array, legs: Array, widths: Array, u: float, shapes: Array = []) -> void:
	var mode := Wardrobe.outfit(look)
	if mode == 0:
		return
	var col := Wardrobe.color(look)
	var loose := 1.07 if mode in [4, 5, 6] else 1.035
	var points: Array = []
	for j in 17:
		var t := float(j) / 16.0
		var row: Array = []
		for i in 17:
			var x := lerpf(-1.0, 1.0, float(i) / 16.0)
			var start := ys + u * (0.16 + 0.28 * exp(-pow(x / 0.32, 2)))
			var y := lerpf(start, hip + u * 0.22, t)
			var width := _row_w(rows, y) * loose
			if mode == 2:
				width *= 0.86 + 0.14 * smoothstep(0.0, 0.3, t)
			var folds := sin(x * 19.0 + t * 9.0) * exp(-pow((t - 0.86) / 0.25, 2))
			var light := _lit(col, x, 0.15 + t * 0.25).lightened(0.055 + 0.035 * folds)
			row.append([Vector2(cx + x * width, y), light])
		points.append(row)
	for sx: float in [-1.0, 1.0]:
		if mode != 2:
			var joints: PackedVector2Array = arms[0 if sx < 0 else 1]
			var shoulder: Vector2 = joints[0]
			var elbow: Vector2 = joints[1]
			var wrist: Vector2 = joints[2]
			var long_sleeve := mode in [3, 4, 5]
			# Cabeça da manga arredondada sobre o deltoide, presa às articulações.
			var cap := shoulder+Vector2(-sx*arm_w*0.40,-u*0.28)
			var end := wrist if long_sleeve else shoulder.lerp(elbow,0.48)
			var centers := PackedVector2Array([cap,shoulder+Vector2(-sx*arm_w*0.10,-u*0.10),shoulder.lerp(elbow,0.20)])
			var sizes := PackedFloat32Array([arm_w*0.20,arm_w*0.88,arm_w*1.12])
			if long_sleeve:
				centers.append(elbow)
				sizes.append(arm_w*0.94)
			centers.append(end)
			sizes.append(arm_w*(0.66 if long_sleeve else 1.04))
			_limb(centers,sizes,arm_w*1.10,shoulder.y+u*0.20,col,sx,-1)
			var cuff := sizes[-1]
			draw_line(end+Vector2(-cuff,0),end+Vector2(cuff,u*0.018),col.darkened(0.25),maxf(0.7,u*0.026),true)
			if long_sleeve:
				for fold in 2:
					var at := elbow+Vector2(sx*arm_w*0.08,u*(fold*0.07-0.02))
					draw_line(at-Vector2(arm_w*0.55,u*0.025),at+Vector2(arm_w*0.46,u*0.01),Color(col.darkened(0.35),0.32),maxf(0.6,u*0.018),true)
		if mode in [5, 6]:
			var n := 0 if sx < 0 else 1
			var leg: PackedVector2Array = legs[n]
			if shapes.size() == 2:
				# A calça veste a perna desenhada por anatomia (coxa, joelho e panturrilha de agora):
				# o contorno dela um pouco maior, sem a pele escapando pelas bordas.
				var shape: Array = shapes[n]
				var o2: Array = []
				var i2: Array = []
				for q: Array in shape[1]:
					o2.append([q[0], maxf(float(q[1]) * 1.1 + u * 0.025, u * 0.17)])
				for q: Array in shape[2]:
					i2.append([q[0], maxf(float(q[1]) * 1.1 + u * 0.025, u * 0.17)])
				_limb_mesh(shape[0], o2, i2, col.darkened(0.2), sx, -1, false)
			else:
				var wd: PackedFloat32Array = widths[n].duplicate()
				for k in wd.size():
					wd[k] = maxf(wd[k] * 1.08, u * 0.17)
				_limb(leg, wd, u * 0.31, ankle - u * 0.9, col.darkened(0.2), sx, -1)
			# O calçado substitui o pé descalço e usa o mesmo eixo e escala individual.
			_shoe(leg[-1]+Vector2(0,u*0.12),u*float(_f.anatomy.feet),sx,col)
	# O torso cobre a costura interna da manga e a cintura da calça.
	_grid(points)
	# Gola acompanha o recorte do pescoço; a linha não cruza a cabeça.
	var collar := PackedVector2Array()
	for i in 17:
		var x := lerpf(-0.42,0.42,i/16.0)
		var y := ys+u*(0.16+0.28*exp(-pow(x/0.32,2)))
		collar.append(Vector2(cx+x*_row_w(rows,y)*loose,y))
	draw_polyline(collar,col.lightened(0.11),maxf(0.7,u*0.045),true)
	if mode in [4, 5]:
		draw_line(Vector2(cx, ys + u * 0.48), Vector2(cx, hip + u * 0.18), col.lightened(0.3), maxf(0.7, u * 0.018), true)
		if mode == 4:
			draw_arc(Vector2(cx, ys + u * 0.12), u * 0.52, 0.12, PI - 0.12, 20, col.lightened(0.12), u * 0.16, true)


func _body_relief(x: float, y: float, anatomy: Dictionary, definition: float) -> float:
	var lateral := absf(x)
	var side := float(_f.get("asym", 0.0)) * x
	var soft := _contour.soft
	# Caixa torácica, gordura e pele permanecem contínuas por baixo das
	# fibras. Limitar cada feixe ao segmento em que é visível poupa cálculos.
	var volume := 0.071 * exp(-pow(x / 0.882, 4) - pow((y - 0.354) / 0.369, 4))
	if y < 0.296:
		# Os esternocleidomastóideos saem por trás das orelhas e convergem
		# nas extremidades mediais das clavículas.
		var neck := 1.0 - smoothstep(-0.15, 0.117, y)
		var tendon := 0.119 + 0.551 * neck
		volume += (0.064 - 0.022 * soft) * neck * exp(-pow((lateral - tendon) / 0.187, 2))
		var collar := y - 0.138 + lateral * 0.082 - sin(lateral * TAU) * 0.012
		var ridge := smoothstep(0.01, 0.16, lateral) * (1.0 - smoothstep(0.61, 0.904, lateral))
		volume += (0.046 - 0.018 * soft) * exp(-pow(collar / 0.031, 2)) * ridge
		volume -= 0.019 * exp(-pow((collar + 0.047) / 0.033, 2)) * ridge
		volume -= 0.035 * exp(-pow(x / 0.153, 2) - pow((y - 0.103) / 0.061, 2))
	if y < _pec_line + 0.294:
		# Feixe alto em direção ao braço. A borda inferior arqueia para a
		# axila e forma uma dobra rasa apenas em corpos bem definidos.
		var outer := smoothstep(0.466, 0.99, lateral)
		var u := y - _pec_line + 0.104 * outer - 0.018 * side
		# Feixe amplo e raso. Limita sobretudo a projeção inferior em
		# corpos muito musculosos, preservando o esterno e o arco costal.
		var sternal := 1.0 - (0.148 + 0.11 * definition) * exp(-pow(lateral / 0.109, 2))
		var fan := exp(-pow((u + 0.123) / 0.17, 2) - pow((lateral - 0.426) / 0.52, 4))
		var shelf := exp(-pow((u + 0.038) / (0.071 + 0.051 * soft), 2) - pow((lateral - 0.438) / 0.395, 4))
		var fold := exp(-pow((u - 0.052) / 0.034, 2) - pow((lateral - 0.486) / 0.37, 4))
		var insertion := exp(-pow((u+0.19*lateral+0.018)/0.077,2)-pow((lateral-0.614)/0.255,2))
		volume += _pectoral_scale * sternal * (0.109 * fan + 0.067 * shelf + 0.026*insertion*definition)
		volume -= (0.03 + 0.034 * definition) * fold
		# Transição do feixe da clavícula para a inserção do deltoide.
		var delta := lateral - 0.661 - 0.175 * smoothstep(0.054, 0.307, y)
		var join := exp(-pow((y - 0.221) / 0.122, 2))
		volume += join * (0.56 + 0.35 * definition) * (0.041 * exp(-pow((delta - 0.142) / 0.145, 2)) - 0.026 * exp(-pow(delta / 0.081, 2)))
		volume -= 0.009 * exp(-pow(x / 0.115, 2) - pow((u + 0.074) / 0.17, 2))
		if lateral > 0.278:
			var axilla := -0.058 * exp(-pow((lateral - 0.841 + (u + 0.136) * 0.46) / 0.134, 2) - pow((u + 0.061) / 0.129, 2))
			var lat := 0.052 * float(anatomy.lats) * exp(-pow((lateral - 0.83) / 0.208, 2) - pow((y - 0.372) / 0.193, 2))
			volume += (axilla + lat) * (0.54 + 0.46 * definition)
	if y < 0.14:
		return volume
	volume += _abdominal_volume * exp(-pow(x / 0.798, 2) - pow((y - 0.752) / 0.289, 2))
	if y > 1.19:
		return volume
	var abdomen := 0.0
	if lateral < 0.8:
		# Os feixes do reto têm comprimento e assimetria próprios. As
		# interseções tendinosas não se alinham como numa grade perfeita.
		var mid := absf(x - 0.024 * _tilt * smoothstep(0.41, 0.85, y))
		var top := _pec_line + 0.099
		var pitch := (0.757 - top) * 0.5
		# A bainha fibrosa se estende até a pelve e une as interseções.
		# A linha central acompanha a torção do tronco.
		abdomen += 0.043 * exp(-pow((mid - 0.174) / 0.283, 2) - pow((y - 0.703) / 0.267, 4))
		for row in 3:
			var offset := _rectus_offset[row]
			var center := top + row * pitch + 0.011 * side + _rectus_tilt * x + 0.043 * lateral + offset * 0.059 * x
			var width := 0.225 + offset * 0.046 + soft * 0.044
			var block := mid - (0.214 - 0.019 * row + 0.036*offset)
			var fiber := exp(-pow(block / width, 2) - pow((y - center) / (pitch * 0.521 + 0.006 * row), 2))
			abdomen += (0.127 - row * 0.008) * fiber
		abdomen -= 0.008 * exp(-pow(mid / 0.059, 2) - pow((y - 0.618) / 0.197, 2))
		volume -= 0.009 * exp(-pow(x / 0.064, 2) - pow((y - 0.811) / 0.037, 2))
	if lateral > 0.18:
		var arch := y - _pec_line - 0.044 - 0.289 * lateral
		var rib := 0.036 * exp(-pow(arch / 0.086, 2) - pow((lateral - 0.513) / 0.286, 2))
		var diagonal := y - _pec_line + (lateral - 0.71) * 0.36
		var serratus := 0.035 * exp(-pow((lateral - 0.736) / 0.172, 2) - pow((diagonal - 0.134) / 0.051, 2))
		serratus += 0.022 * exp(-pow((lateral - 0.693) / 0.143, 2) - pow((diagonal - 0.206) / 0.047, 2))
		var oblique := 0.113 * exp(-pow((lateral - 0.887 + y * 0.369) / 0.214, 2) - pow((y - 0.673) / 0.229, 2))
		var semilunar := -0.018 * exp(-pow((lateral - 0.508 + y * 0.116) / 0.114, 2) - pow((y - 0.678) / 0.169, 2))
		var iliac := 0.038 * exp(-pow((y - 1.041 + lateral * 0.381) / 0.069, 2) - pow((lateral - 0.682) / 0.269, 2))
		abdomen += oblique + semilunar + serratus + iliac + rib
	return volume + abdomen * definition
