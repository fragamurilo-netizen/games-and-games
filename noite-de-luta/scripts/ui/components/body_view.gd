@tool
class_name BodyView
extends Control
## Corpo inteiro do lutador, de frente, como na pesagem: shorts nas cores da equipe, luvas de MMA,
## pés descalços. O físico vem do mesmo FaceGen do retrato (categoria, músculo, gordura, trapézio,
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
var kit_title := false
var kit_band := false

## Campeão (topo da ficha): o cinturão afivelado na cintura, como nas fotos oficiais de quem tem o
## título. `belt_logo` é a marca gravada na placa (null: a estrela com a pedra `belt_gem`).
var belt := false:
	set(v):
		belt = v
		queue_redraw()
var belt_logo: Texture2D = null
var belt_gem := Color("#C8102E")

## Verdadeiro (o padrão: editor de visual e folhas de teste): a cabeça é refeita na hora a cada
## mudança. Falso (a ficha do lutador, por `FightKit.body`): a cabeça é montada em outra thread e
## aparece quando fica pronta, para a tela abrir sem esperar por ela.
var live := true
## Cabeças sendo montadas em outra thread agora (as capturas de tela esperam chegar a zero).
static var pending := 0
## Números das tarefas dessas cabeças no WorkerThreadPool, para `drain` encerrar ao fechar o jogo.
static var _tasks: Array[int] = []

var _f: Dictionary = {}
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


## Relevo fino de anatomia assado do MakeHuman (tools/bake_detail.py): tronco de frente, braço e
## perna, uma fileira por físico (homem nas pares, mulher nas ímpares; definição de 0 a 1 em cinco
## passos). 128 é neutro: a cor do vértice dobra para o meio-tom voltar à luz calculada aqui.
const DETAIL := preload("res://assets/anatomy/detail.png")
const DETAIL_W := 384.0
const DETAIL_H := 1920.0
const DETAIL_GAIN := 255.0 / 128.0
## Fileira do físico (0 a 9) deste corpo; -1 sem relevo assado.
var _drow := -1


## UV no quadro de detalhe: `col` 0 tronco, 1 braço, 2 perna; `u` de 0 a 1 de uma borda à outra
## e `v` de 0 a 1 ao longo da peça.
func _duv(col: int, u: float, v: float) -> Vector2:
	var row := maxi(0, _drow)
	return Vector2((float(col) * 128.0 + 1.0 + clampf(u, 0.0, 1.0) * 126.0) / DETAIL_W,
		(float(row) * 192.0 + 1.0 + clampf(v, 0.0, 1.0) * 190.0) / DETAIL_H)


static func _gain(c: Color) -> Color:
	return Color(c.r * DETAIL_GAIN, c.g * DETAIL_GAIN, c.b * DETAIL_GAIN, c.a)


func set_fighter(w: GameWorld, f: Fighter) -> void:
	face_seed = int(f.look.get("semente", f.face_seed))
	eth = int(f.look.get("base_visual", f.eth))
	age = w.age_of(f)
	look = f.look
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
	kit_title = kit.title
	queue_redraw()


func _ready() -> void:
	clip_contents = false
	resized.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if size.y < 40.0:
		return
	var k := hash([face_seed, eth, age, look])
	if k != _key or _f.is_empty():
		_f = FaceGen.features(face_seed, eth, age, look)
		_key = k
	_skin = _f["skin"]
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
	var skeleton := AthleteAnatomy.measure(f,height_cm,reach_cm)
	var volumes: Dictionary = skeleton.volumes
	_contour = AthleteAnatomy.Contour.new(f, height_cm)
	var U := fig_h / float(skeleton.heads)
	var anatomy: Dictionary = f["anatomy"]
	var feet := size.y * 0.985
	var top := feet - fig_h
	var cx := size.x * 0.5
	var fh_px := U / (2.02 + float(f.get("chin_len",0.0)))
	var asp := PortraitView.face_aspect(f)
	var s := fh_px / (float(f["fh"]) * PortraitView.HEAD_SCALE * float(f.get("head_k", 1.0)) * asp.y)
	var fw_px := float(f["fw"]) * s * PortraitView.HEAD_SCALE * PortraitView.HEAD_W * float(f.get("head_k", 1.0)) * asp.x
	var hc := Vector2(cx, top + fh_px * 1.02)
	var chin := top + U
	# A largura da nuca fica contida sob a mandíbula, inclusive em pesos altos.
	var nw := minf(U * float(volumes.neck) * (0.91 - 0.08 * _contour.soft), fw_px * 0.82)
	# Um único esqueleto, em cabeças. A pose frontal projeta a abertura dos quadris.
	var arm_w := U * float(skeleton.arm_radius) * _contour.limb
	var sw := U*float(skeleton.socket_span)*0.5+arm_w*0.16
	var ys := top+U*(float(skeleton.shoulder_y)-0.34)
	var y_chest := top+U*float(skeleton.chest)
	var y_waist := top+U*float(skeleton.waist)
	var y_hip := top+U*(float(skeleton.hip)-0.08)
	var y_crotch := top+U*float(skeleton.crotch)
	var y_knee := top+U*float(skeleton.knee)
	var y_ankle := top+U*float(skeleton.ankle)
	var y_short := lerpf(y_crotch, y_knee, [0.52, 0.38, 0.28][kit_cut])
	var socket := float(skeleton.socket_span)*U*0.5
	# O dorsal termina antes do braço. O peitoral se junta ao deltoide sem atravessá-lo.
	var chest_w := clampf(U * float(volumes.chest), socket * 0.72, socket + arm_w * 0.42)
	var waist_w := minf(U * float(volumes.waist), chest_w * (1.01 + bf * 0.24))
	var hip_w := U*float(volumes.hips)
	# Encaixe do braço no ombro (metade da distância entre os dois).
	if fem:
		# Corpo de atleta mulher: ombro mais estreito e caído, braço e pescoço mais finos, cintura
		# marcada e quadril mais largo que a cintura (a ampulheta vem de `waist` e `hips`).
		socket *= 0.93
		arm_w *= 0.86
		sw = socket+arm_w*0.16
		nw *= 0.9
		chest_w *= 0.95
		waist_w *= 0.82+0.15*waist_k
		hip_w *= 0.98+0.12*hips_k
	# Cada atleta repousa o peso de maneira estável. O mesmo desvio
	# inclina a linha dos ombros e abre a perna que está mais livre.
	var side := float(posmod(hash([int(f.get("ink_seed", face_seed)), "postura"]), 2001)) / 1000.0 - 1.0
	var bias := side * 0.52 + 0.36 * _lead
	_tilt = bias
	var leg_x := hip_w*0.48
	var stance_x := U*float(skeleton.shoulder_span)*0.40
	if fem:
		leg_x = hip_w*0.5
		stance_x = maxf(leg_x*1.05, U*float(skeleton.shoulder_span)*0.3)
	var thigh := U * float(volumes.thigh) * (0.98 - 0.074 * _contour.soft)
	if fem:
		# A coxa continua a linha do quadril (o ponto mais largo delas fica na altura da virilha).
		thigh = maxf(thigh*1.04, hip_w*0.98-leg_x)
	# Pernas (atrás dos shorts).
	var leg_cl: Array = []
	var leg_wd: Array = []
	var leg_shapes: Array = []
	var inks := _ink_pieces()
	var calf := U*float(volumes.calf)
	if not fem:
		# Coxa de atleta: enche a boca do calção em vez de um palito saindo dele.
		thigh *= 1.028 + 0.054 * mus
		stance_x = U*float(skeleton.shoulder_span)*0.37
	stance_x += U * (0.014 + _spread * 0.085 + 0.08 * _contour.bulk)
	for sx: float in [-1.0, 1.0]:
		var support := bias * sx
		# Na perna de apoio o joelho vem para a linha do quadril, na
		# livre ele relaxa um pouco para fora. O pé continua na lona.
		var ankle_x := cx + sx * (stance_x - U * 0.145 * support)
		var loaded := smoothstep(-0.9, 0.9, support)
		var knee_x := lerpf(cx + sx * leg_x, ankle_x, (0.55 if fem else 0.62) - 0.12 * loaded)
		var knee_y := y_knee + U * (0.024 - 0.048 * loaded)
		var cl := PackedVector2Array([Vector2(cx+sx*leg_x,y_crotch-U*0.3),
			Vector2(lerpf(cx+sx*leg_x,knee_x,0.41),lerpf(y_crotch,y_knee,0.40)),
			Vector2(knee_x, knee_y), Vector2(ankle_x,y_ankle)])
		var wd := PackedFloat32Array([thigh,thigh*0.90,U*(0.17+0.035*mus+0.03*bf),U*0.115])
		if fem:
			# Coxa cheia no alto, joelhos mais juntos e tornozelo fino
			cl = PackedVector2Array([Vector2(cx+sx*leg_x,y_crotch-U*0.3),
				Vector2(cx+sx*leg_x*1.0,lerpf(y_crotch,y_knee,0.40)),
				Vector2(knee_x, knee_y), Vector2(ankle_x,y_ankle)])
			wd = PackedFloat32Array([thigh,thigh*0.8,U*(0.15+0.03*mus+0.03*bf),U*0.098])
		leg_cl.append(cl)
		leg_wd.append(wd)
		var shape := _leg_rows(cl, y_crotch, knee_y, y_ankle, thigh * (0.98 + loaded * 0.04), calf, U, mus, bf, fem)
		leg_shapes.append(shape)
		_tk = (knee_y-cl[0].y)/maxf(1.0,y_ankle+U*0.08-cl[0].y)
		_limb_mesh(shape[0], shape[1], shape[2], _skin, sx, 5, true)
		if Wardrobe.outfit(look) not in [5,6]:
			_leg_ink(inks, shape, sx, y_crotch, knee_y, y_ankle)
		# Pé
		var ft := Vector2(ankle_x, feet - U * 0.105)
		if Wardrobe.outfit(look) not in [5,6]:
			_foot(ft, U * lerpf(1.0, anatomy.feet, 0.68) * (0.95 if fem else 1.06), sx, loaded)
	# Braços: de frente, o braço fica na frente do dorsal e o deltoide cobre a quina do ombro,
	# então eles são desenhados depois do tronco (a sombra do braço cai no tronco antes).
	var arm_joints: Array = []
	for sx: float in [-1.0, 1.0]:
		var sh := Vector2(cx+sx*socket,top+U*(float(skeleton.shoulder_y)+0.036*sx*bias+float(anatomy.slope))+(U*0.03 if fem else 0.0))
		# Flexão discreta nos cotovelos. O antebraço volta para a linha
		# do quadril sem encurtar a envergadura de atletas longilíneos.
		var flex := _flex * (0.7 + 0.3 * sx * _lead)
		# A caixa torácica e o volume do braço determinam o afastamento de repouso.
		var clearance := maxf(0.0, chest_w + arm_w * 0.83 - socket)
		var arm_angle := deg_to_rad(5.4 + 3.0 * mus + sx * bias * 2.2 + 4.0 * flex + 12.0 * clearance / U)
		var wrist_angle := deg_to_rad(-2.5 + 1.5 * mus - 3.8 * sx * bias - 9.3 * flex)
		var el := sh+Vector2(sx*sin(arm_angle),cos(arm_angle))*float(skeleton.upper_arm)*U
		var wr := el+Vector2(sx*sin(wrist_angle),cos(wrist_angle))*float(skeleton.forearm)*U
		arm_joints.append(PackedVector2Array([sh, el, wr]))
	# Tronco
	var col_t := _skin
	# Do pescoço, o trapézio desce em rampa até o acrômio (onde o deltoide do braço assume); o
	# trapézio grande (`trap`) sobe e enche a rampa.
	var acr := socket - arm_w * 0.1
	var rows := [
		[chin - U * 0.25, nw], [ys + U * 0.06, nw * 1.07], [ys + U * (0.17 - 0.04 * trap), lerpf(nw * 1.07, acr, 0.52 + 0.1 * trap)], [ys + U * 0.29, acr], [ys + U * 0.46, sw * 0.96],
		[ys + U * 0.7, sw * 0.94], [y_chest, chest_w], [lerpf(y_chest,y_waist,0.5), lerpf(chest_w, waist_w, 0.55)], [y_waist, waist_w], [y_hip, hip_w], [y_crotch, hip_w * 1.02]]
	if fem:
		# Trapézio baixo e em rampa até um ombro redondo (sem a "ombreira" quadrada), costelas
		# afinando até a cintura e o quadril abrindo logo abaixo dela.
		# Como neles, o trapézio desce em rampa do pescoço até o acrômio, mais baixo e mais fino.
		rows = [
			[chin - U * 0.25, nw], [ys + U * 0.02, nw * 1.05], [ys + U * (0.13 - 0.03 * trap), lerpf(nw * 1.05, acr, 0.46 + 0.08 * trap)], [ys + U * 0.26, acr], [ys + U * 0.44, sw * 0.97],
			[ys + U * 0.64, sw * 0.93], [y_chest, chest_w], [lerpf(y_chest,y_waist,0.5), lerpf(chest_w, waist_w, 0.62)], [y_waist, waist_w],
			[lerpf(y_waist,y_hip,0.55), lerpf(waist_w, hip_w, 0.8)], [y_hip, hip_w], [y_crotch, hip_w * 0.97]]
	# O dorsal sai debaixo do braço e afunila antes da crista ilíaca.
	rows[3][0] += U * anatomy.slope
	rows[4][0] += U * anatomy.slope * 0.58
	rows[3][0] -= U * ((0.014 if fem else 0.044) + 0.015 * mus)
	rows[3][1] -= arm_w * 0.17
	rows[4][1] = lerpf(sw, chest_w, 0.35)
	rows[5][1] = lerpf(sw, chest_w, 0.71)
	rows[6][1] *= lerpf(1.0, float(anatomy.lats), 0.43)
	rows[7][1] *= lerpf(1.0, float(anatomy.lats), 0.52)
	# Contorno lateral contínuo da axila ao oblíquo. Mantém a linha do cós.
	rows[7][1] = lerpf(rows[7][1], lerpf(rows[6][1], waist_w, 0.71), 0.33 + 0.44 * _contour.soft)
	_torso(cx, rows, col_t, mus, bf, fem)
	if not fem:
		# Marcos do tórax, antes das tatuagens. A largura acompanha a caixa
		# torácica e o lado mais baixo do ombro desloca o peitoral.
		var tint := _skin.lerp(Color("#4B1A18"), 0.54)
		for sx: float in [-1.0, 1.0]:
			var at := Vector2(cx + sx * chest_w * 0.533, y_chest - U * (0.132 - 0.045 * bf - sx * bias * 0.031))
			_soft(at, U * 0.075, U * 0.052, Color(tint, 0.72))
			_soft(at + Vector2(0, U * 0.006), U * 0.034, U * 0.02, Color(tint.darkened(0.44), 0.88))
			_soft(at - Vector2(U * 0.007, U * 0.012), U * 0.021, U * 0.009, Color(_skin.lightened(0.2), 0.54))
	# Tatuagens do peito antes dos braços (que passam na frente delas); as do ombro vêm com cada
	# braço e a do pescoço com o pescoço.
	_chest_hair(cx, chest_w, y_chest, y_waist, U)
	_torso_ink(inks, cx, rows, sw, y_chest, U)
	# O calção vem antes dos braços: as mãos ficam na frente do pano, ao lado da coxa (por cima
	# delas o calção parecia colado no corpo).
	if Wardrobe.outfit(look) not in [5,6]:
		if fem:
			# Shorts justos de luta (acompanham o quadril), um pouco mais curtos que os deles.
			var hem := lerpf(y_crotch, y_knee, [0.40, 0.32, 0.24][kit_cut])
			_shorts_fem(cx, rows, y_waist+U*0.06, y_crotch, hem, leg_shapes, U)
		else:
			_shorts(cx, rows, y_waist+U*0.10, y_crotch, y_short, leg_shapes, U)
	for arm in 2:
		var sx := -1.0 if arm == 0 else 1.0
		var j: PackedVector2Array = arm_joints[arm]
		var shape := _arm_rows(j[0], j[1], j[2], arm_w, U, mus, bf, fem, sx)
		_arm_shadow(shape, sx, U)
		_te = (j[1].y-float(shape[0][0][0]))/maxf(1.0,j[2].y-float(shape[0][0][0]))
		_limb_mesh(shape[0], shape[1], shape[2], _skin, sx, 4, true)
		_arm_vessels(shape, sx, j[0], j[1], j[2], U)
		_arm_ink(inks, shape, sx, j[0], j[1], j[2], U)
		_glove(j[2], float(shape[1][-1][1]), U * anatomy.hands, sx)
	if fem:
		_top_fem(cx, rows, ys, y_chest, nw, U, bust)
	_clothes(cx, rows, ys, y_hip, y_ankle, arm_w, arm_joints, leg_cl, leg_wd, U, leg_shapes)
	if belt:
		_waist_belt(cx, y_waist + U * (0.07 if fem else 0.12), maxf(waist_w, hip_w * 0.94), U)
	# Pescoço por cima dos ombros, até o queixo
	var neck := PackedVector2Array()
	var ncols := PackedColorArray()
	for i in 9:
		var t := float(i) / 8.0
		var x := lerpf(-1.0, 1.0, t)
		neck.append(Vector2(cx + x * nw * 0.81, chin - U * 0.35))
		ncols.append(_lit(_skin, x, -0.1))
	for i in 9:
		var t := 1.0 - float(i) / 8.0
		var x := lerpf(-1.0, 1.0, t)
		neck.append(Vector2(cx + x * nw * (1.065 + 0.08 * trap), ys + U * (0.04 if fem else 0.08)))
		var sternum := 0.09 * (1.0 - absf(x))
		var tendon := 0.06 * exp(-pow((absf(x) - 0.36) / 0.22, 2.0))
		ncols.append(_lit(_skin, x, 0.05).darkened(sternum - tendon))
	draw_polygon(neck, ncols)
	_neck_ink(inks, cx, nw, chin, ys, U)
	# Sombra do queixo no pescoço
	_soft(Vector2(cx, chin + U * 0.06), nw * 0.95, U * 0.1, Color(_skin.darkened(0.55), 0.35))
	# Cabeça. Montar as camadas custa caro (dezenas de milissegundos): fora do editor, isso roda
	# em outra thread e, até ficar pronto, aparece uma cabeça lisa no tom da pele.
	var hk := hash([face_seed, eth, age, look, snappedf(s, 0.01)])
	if not live and _heads_for != hk:
		# Enquanto a cabeça nova não chega fica a anterior (um ajuste no editor não pisca); na
		# primeira vez, uma cabeça lisa.
		if _head == null:
			_blob(hc + Vector2(0, fh_px * 0.42), fh_px * 0.36, fh_px * 0.5, _skin, 0.6)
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
		pv.size = Vector2(s, s)
		pv.position = hc - Vector2(s * 0.5, s * 0.4)
		if pv.face_seed != face_seed or pv.eth != eth or pv.age != age or pv.look != look:
			pv.set_face(face_seed, eth, age, look)
		pv.queue_redraw()


## O cinturão de frente, na cintura: a tira dá a volta no corpo (afina nas pontas, que fogem para
## trás), as duas placas laterais e a placa grande no meio, com a marca.
func _waist_belt(cx: float, y: float, hw: float, U: float) -> void:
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
		WorkerThreadPool.wait_for_task_completion(tid)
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
func _limb_mesh(rows_x: Array, rows_o: Array, rows_i: Array, base: Color, sx: float, tile: int, shaped: bool) -> void:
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
	var definition := 0.0 if tile < 0 else 0.31 + 0.77 * _contour.tone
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
		var outer := (0.16 if tile==4 else 0.15)*exp(-pow((t-(0.13 if tile==4 else 0.66))/0.13,2.0))
		var inner := (0.1 if tile==4 else 0.12)*exp(-pow((t-(0.34 if tile==4 else 0.45))/0.15,2.0))
		for k in columns+1:
			var across := lerpf(-1.0,1.0,float(k)/columns)
			var width := w_o if across*sx > 0.0 else w_i
			var radius := width*(1.0+bumps*lerpf(inner,outer,(across*sx+1.0)*0.5))
			points.append(c+Vector2(across*radius,0))
			if tile < 0:
				colors.append(_lit(base,across,t*0.4))
				continue
			var at_grid := (i + 1) * stride + k + 1
			var dx := (relief[at_grid + 1] - relief[at_grid - 1]) * columns * 0.25
			var dy := (relief[at_grid + stride] - relief[at_grid - stride]) * rows * 0.5
			var cap := -0.34 * exp(-pow(t/0.10,2)) if tile == 4 else 0.0
			var lean := 0.185 if shaped else 0.25
			var rk := 0.91 if baked else 1.0
			var nx := across * 0.95 - dx * definition * rk
			var slope := clampf(axis_slope * nx + edge_slope * 0.41, -0.56, 0.56)
			var normal := Vector3(nx, -0.056 + cap - dy * lean * definition * rk - slope, sqrt(maxf(0.04, 1.0 - across * across * 0.963))).normalized()
			var lit := _skin_tone(_skin_light(base,normal),across,t,tile,sx)
			if tile == 4:
				var pit := smoothstep(0.18, 0.91, -across * sx) * exp(-pow((t - 0.23) / 0.15, 2.0))
				lit = lit.darkened(0.34 * pit)
				var blend := smoothstep(0.23, 0.96, -across * sx) * (1.0 - smoothstep(0.085, 0.215, t))
				lit.a *= 1.0 - 0.94 * blend
			elif tile == 5:
				var cleft := smoothstep(0.55, 0.99, -across * sx) * (1.0 - smoothstep(0.23, 0.62, t))
				lit = lit.darkened(0.075 * smoothstep(0.7, 1.0, t) + 0.135 * cleft)
			if baked:
				# Cotovelo e joelho do corpo caem no meio do quadro (0,5 e 0,52 do MakeHuman).
				var mid := _te if tile == 4 else _tk
				var at := 0.5 if tile == 4 else 0.52
				var v := at * t / maxf(0.05, mid) if t <= mid else at + (1.0 - at) * (t - mid) / maxf(0.05, 0.97 - mid)
				if tile == 5:
					# As últimas fileiras do quadro da perna saíram claras no cozimento: no tornozelo
					# viravam uma faixa clara cortada reto, logo acima do pé.
					v = minf(v, 0.94)
				uvs.append(_duv(1 if tile == 4 else 2, (across * sx + 1.0) * 0.5, v))
				lit = _gain(lit)
			colors.append(lit)
	var triangles := PackedInt32Array()
	for row in rows:
		for column in columns:
			var first := row*(columns+1)+column
			triangles.append_array([first,first+1,first+columns+1,first+1,first+columns+2,first+columns+1])
	if baked and uvs.size() == points.size():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,points,colors,uvs,PackedInt32Array(),PackedFloat32Array(),DETAIL.get_rid())
	else:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,points,colors)


## Mesma luz para tronco e membros. Os volumes mudam a normal, não a cor da pele.
func _skin_light(base: Color, normal: Vector3) -> Color:
	# Luz principal alta e lateral. Uma segunda fonte fria desenha o
	# contorno no lado em sombra, mais visível em pele escura.
	var key := Vector3(-0.425, -0.735, 0.53).normalized()
	var diffuse := clampf((normal.dot(key) + 0.14) / 1.14, 0.0, 1.0)
	var fill := maxf(0.0, normal.dot(Vector3(0.81, 0.1, 0.57)))
	var c := PortraitView._shade(base, 0.265 + 0.857 * diffuse + 0.108 * fill)
	var spec := pow(maxf(0.0, normal.dot((key + Vector3.BACK).normalized())), 29.0)
	var rim := pow(clampf(1.0 - normal.z, 0.0, 1.0), 2.0) * smoothstep(-0.6, 0.85, normal.x)
	var sheen := base.lightened(0.44).lerp(Color("#FFEEE1"), 0.47)
	# Reflexo amplo dos painéis da arena e um brilho menor no pico do músculo.
	var softbox := pow(maxf(0.0, normal.dot(Vector3(-0.24, -0.46, 0.855))), 8.0)
	var bounce := smoothstep(0.07, 0.75, normal.y) * (1.0 - diffuse)
	c = c.lerp(Color("#D5BAAB"), 0.077 * bounce)
	# A faixa longa de retorno do lado oposto separa o braço do tronco
	# em fundo escuro. A fonte frontal se espalha mais em pele escura.
	var back := maxf(0.0, normal.dot(Vector3(0.91, -0.34, 0.22)))
	var exposure := 1.0 - smoothstep(0.16, 0.7, base.get_luminance())
	c = c.lerp(sheen, (0.071 + 0.072 * exposure) * softbox + 0.088 * spec * spec)
	return c.lerp(Color("#CEE3FB"), 0.245 * rim + (0.063 + 0.072 * exposure) * pow(back, 8.0))


func _limb_relief(x: float, y: float, tile: int, side: float) -> float:
	if tile==4:
		var te := _te
		var o := x*side
		var fore := (y-te)/maxf(0.05,1.0-te)
		# Deltoide em cúpula; bíceps na frente, um pouco para dentro;
		# braquial por fora; no antebraço, braquiorradial por fora e flexores por dentro.
		var deltoid := 0.11*exp(-pow((o-0.15)/0.8,2)-pow((y-te*0.14)/(te*0.22),2))
		var peak := float(_f.anatomy.get("bicep_peak", 0.0))
		var biceps := 0.143*exp(-pow((o+0.18+0.26*(y/te-0.55))/0.5,2)-pow((y-te*(0.61-peak))/(te*0.234),2))
		var brach := 0.05*exp(-pow((o-0.75)/0.25,2)-pow((y-te*0.72)/(te*0.12),2))
		var fossa := -0.025*exp(-pow((o+0.3)/0.3,2)-pow((y-te)/0.03,2))
		var radialis := 0.08*exp(-pow((o-0.35)/0.42,2)-pow((fore-0.22)/0.2,2))
		var flexors := 0.06*exp(-pow((o+0.45)/0.4,2)-pow((fore-0.28)/0.22,2))
		var triceps := 0.088 * exp(-pow((o - 0.55) / 0.36, 2) - pow((y - te * 0.49) / (te * 0.27), 2))
		var groove := -0.034 * exp(-pow((o - 0.19 - y * 0.19) / 0.22, 2) - pow((y - te * 0.54) / (te * 0.17), 2))
		var tendon := 0.017 * exp(-pow((o - 0.14 + (fore - 0.46) * 0.3) / 0.17, 2) - pow((fore - 0.61) / 0.22, 2))
		return deltoid * _f.anatomy.delts + biceps * _f.anatomy.biceps + triceps * _f.anatomy.triceps + groove + brach + fossa + (radialis + flexors + tendon) * _f.anatomy.forearms
	var tk := _tk
	var o := x*side
	var shin_t := (y-tk)/maxf(0.05,1.0-tk)
	# Quadríceps: o vasto lateral por fora, o reto femoral no meio e o vasto medial em gota
	# por dentro, logo acima do joelho, separados pelo sulco do sartório em diagonal.
	var vl := 0.10*exp(-pow((o-0.38)/0.45,2)-pow((y-tk*0.45)/(tk*0.3),2))
	var rf := 0.07*exp(-pow((o+0.02)/0.32,2)-pow((y-tk*0.52)/(tk*0.3),2))
	var vm := 0.125*exp(-pow((o+0.5)/0.32,2)-pow((y-tk*0.86)/(tk*0.09),2))
	var line_o := lerpf(0.8,-0.55,clampf(y/tk,0.0,1.0))
	var groove := -0.025*exp(-pow((o-line_o)/0.11,2))*smoothstep(0.25,0.45,y/tk)*(1.0-smoothstep(0.85,0.98,y/tk))
	# Joelho: patela e o tendão abaixo, com as cavidades dos lados.
	var patella := 0.096*exp(-pow((o+0.06)/0.41,2)-pow((y-tk)/0.036,2))
	var ligament := 0.027*exp(-pow(o/0.22,2)-pow((y-tk-0.055)/0.035,2))
	var hollow := -0.027*exp(-pow((absf(o+0.06)-0.48)/0.14,2)-pow((y-tk-0.01)/0.04,2))
	# Canela: tibial anterior por fora; os dois gastrocnêmios aparecem nas bordas.
	var tib := 0.069*exp(-pow((o-0.4+0.34*shin_t)/0.38,2)-pow((shin_t-0.35)/0.25,2))
	var gm := 0.05*exp(-pow((o+0.78)/0.3,2)-pow((shin_t-0.36)/0.16,2))
	var gl := 0.035*exp(-pow((o-0.8)/0.28,2)-pow((shin_t-0.27)/0.15,2))
	# Maléolos: o de dentro mais alto que o de fora.
	var mm := 0.03*exp(-pow((o+0.55)/0.25,2)-pow((y-0.955)/0.018,2))
	var lm := 0.03*exp(-pow((o-0.55)/0.25,2)-pow((y-0.975)/0.018,2))
	var tendon_line := 0.018 * exp(-pow((o + 0.13) / 0.16, 2) - pow((shin_t - 0.65) / 0.26, 2))
	return (vl + rf + vm) * _f.anatomy.quads + groove + patella + ligament + hollow + tib + (gm + gl) * _f.anatomy.calves + mm + lm + tendon_line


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
	var drop := clampf(1.0-bf*2.2,0.25,1.0)
	calf *= 1.0 - _contour.soft * 0.055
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
	# O lado externo da coxa perde volume antes da patela. Abaixo dela,
	# a cabeça interna da panturrilha desce mais que a externa.
	out.insert(3, [y_knee - lt * 0.155, lerpf(out[2][1], out[3][1], 0.57)])
	out.insert(5, [y_knee + ls * 0.091, knee_o * (0.87 if fem else 0.947)])
	inn.insert(4, [y_knee - lt * 0.063, lerpf(inn[3][1], inn[4][1], 0.86)])
	var an: Dictionary = _f.anatomy
	for edge: Array in [out, inn]:
		for pair: Array in edge:
			var t := (float(pair[0]) - y_crotch) / lt
			if t > 0.15 and t < 0.93:
				pair[1] *= lerpf(1.0, an.quads if edge == out else an.hamstrings, sin(t * PI))
			var shank := (float(pair[0]) - y_knee) / ls
			if shank > 0.21 and shank < 0.5:
				pair[0] -= ls * an.calf_height
			pair[1] *= lerpf(1.0, float(an.get("ankles", 1.0)), smoothstep(0.55, 0.94, shank))
		# O maléolo termina dentro do pé e desaparece na transição do peito do pé.
		edge[-1][1] *= 0.79
	return [axis,out,inn]


## Contorno do braço pendurado, de frente (palma virada para a coxa): o deltoide arredonda o
## ombro por cima e por fora e afina na inserção; por dentro, a borda desce do acrômio pelo sulco
## do peitoral até a axila e o bíceps. No antebraço, o braquiorradial abre por fora logo abaixo
## do cotovelo e os flexores por dentro, afinando até o punho.
func _arm_rows(sh: Vector2, el: Vector2, wr: Vector2, a: float, U: float, mus: float, bf: float, fem: bool, sx: float) -> Array:
	# O alto do deltoide encosta na linha do trapézio, logo abaixo do acrômio.
	var y_top := sh.y - U * (0.133 if fem else 0.128) - a * 0.095
	var up := el.y-sh.y
	var fo := wr.y-el.y
	var soft := bf*U
	var m := mus
	var axis: Array = [[y_top, sh.x - sx * a * 0.36], [sh.y, sh.x - sx * a * 0.064],
		[sh.y + up * 0.30, lerpf(sh.x, el.x, 0.3)], [el.y - up * 0.23, lerpf(sh.x, el.x, 0.77)],
		[el.y, el.x], [el.y + fo * 0.29, lerpf(el.x, wr.x, 0.29)], [wr.y, wr.x]]
	var delt := (0.98 + 0.08*m - (0.06 if fem else 0.0)) * float(_f.anatomy.delts)
	var fore := lerpf(a, U * 0.22 * _contour.joint, 0.21) * lerpf(1.0, _f.anatomy.forearms, 0.79)
	var out: Array = [[y_top,a*0.1],[y_top+U*0.05,a*0.57],[y_top+U*0.13,a*(delt-0.18)],[sh.y+up*0.17,a*delt],
		[sh.y+up*0.50,a*(0.81+0.03*m)+soft*0.052],[sh.y+up*0.70,a*(0.77+0.04*m)+soft*0.041],[el.y-up*0.04,a*0.66+soft*0.06],
		[el.y+fo*0.20,fore*(0.74+0.08*m)],[el.y+fo*0.62,lerpf(a,fore,0.6)*0.53],[wr.y,a*0.41]]
	var inn: Array = [[y_top,a*0.1],[y_top+U*0.05,a*0.45],[y_top+U*0.16,a*0.64],[sh.y+up*0.34,a*(0.77+0.06*m)+soft*0.057],
		[sh.y+up*0.56,a*(0.82+0.07*m)+soft*0.062],[sh.y+up*0.86,a*0.65+soft*0.06],[el.y+fo*0.02,a*0.60],
		[el.y+fo*0.24,fore*(0.69+0.05*m)],[el.y+fo*0.66,lerpf(a,fore,0.6)*0.50],[wr.y,a*0.40]]
	out[4][1] *= _f.anatomy.triceps
	out[5][1] *= lerpf(1.0, _f.anatomy.triceps, 0.83)
	inn[3][1] *= lerpf(1.0, _f.anatomy.biceps, 0.52)
	# A inserção distal varia com o comprimento do ventre muscular.
	# O antebraço se estreita até o osso do punho, mais estável que o braço.
	var peak := float(_f.anatomy.get("bicep_peak", 0.0))
	inn[3][0] -= up * peak * 0.48
	inn[4][0] -= up * peak
	inn[4][1] *= _f.anatomy.biceps * (1.0 + peak * 0.76)
	inn[5][1] *= 1.0 - peak * 0.51
	var carpal := lerpf(a * 0.41, U * (0.102 if fem else 0.114) * _contour.joint, 0.62) * float(_f.anatomy.get("wrists", 1.0))
	for edge: Array in [out, inn]:
		edge[-2][1] = lerpf(edge[-2][1], carpal, 0.21)
		edge[-1][1] = carpal
	# As duas pontas do úmero convergem antes dos flexores, sem a quina
	# que surgia quando o músculo se ligava diretamente ao antebraço.
	var elbow := lerpf(a * 0.68, U * 0.147 * _contour.joint, 0.58)
	elbow = maxf(elbow, fore * 0.631)
	out[6][1] = elbow
	inn[6][1] = elbow * 0.93
	out.insert(5, [sh.y + up * 0.37, a * (0.82 + 0.055 * mus)])
	out.insert(8, [el.y + fo * 0.072, lerpf(elbow, out[7][1], 0.42)])
	inn.insert(6, [el.y - up * 0.044, elbow * 0.94])
	return [axis,out,inn]


## Sombra que o braço faz no tronco: o dorsal e a axila ficam no escuro junto da borda de dentro.
func _arm_shadow(shape: Array, sx: float, U: float) -> void:
	var axis: Array = shape[0]
	var inn: Array = shape[2]
	var y0: float = float(axis[1][0])
	var y1: float = float(axis[2][0])
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var dark := Color(_skin.darkened(0.6), 0.0)
	for i in 13:
		var y := lerpf(y0, y1, float(i)/12.0)
		var x := _row_w(axis, y)-sx*_row_w(inn, y)
		var k := sin(PI*float(i)/12.0)
		pts.append(Vector2(x+sx*U*0.02, y))
		cols.append(Color(dark, 0.32*k))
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
		flush = 0.10*exp(-pow((t-_tk)/0.035,2)-pow((o+0.1)/0.5,2))
		dark = 0.05*smoothstep(_tk+0.05,0.8,t)*(1.0-smoothstep(0.9,1.0,t))
	elif tile == 4:
		flush = 0.08*exp(-pow((t-_te)/0.04,2)-pow((o-0.55)/0.4,2))
		dark = 0.05*smoothstep(0.4,0.9,o)*smoothstep(_te-0.05,_te+0.15,t)
	dark -= 0.035*smoothstep(0.3,0.9,-o)
	var out := c.lerp(Color(c.r*1.05,c.g*0.9,c.b*0.88),flush)
	return out.darkened(dark) if dark > 0.0 else out.lightened(-dark)


## Uma malha por peça. As células vizinhas compartilham posição e cor.
func _grid(pts: Array) -> void:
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
			if i > 0 and k > 0:
				var j := i * columns + k
				indices.append_array([j - columns - 1, j - columns, j, j - columns - 1, j, j - 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)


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
	var definition := 0.13 + 0.86 * _contour.tone
	var anatomy: Dictionary = _f["anatomy"]
	# Superfície bidimensional, em vez de esticar a mesma faixa entre duas bordas.
	# Peitoral, oblíquos e abdômen deformam também o interior e suas normais.
	var columns := 44 if size.y > 490.0 else 36
	var height := 83 if size.y > 490.0 else 68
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
		var shape := 1.0 + definition * 0.053 * exp(-pow((v - 0.31) / 0.165, 2))
		var tilt := _tilt * (waistband - clavicle) * 0.023 * (1.0 - smoothstep(0.18, 0.66, v))
		for k in columns + 1:
			var x := lerpf(-1.0, 1.0, float(k) / columns)
			var center := (i + 1) * stride + k + 1
			var dx := (relief[center + 1] - relief[center - 1]) * columns * 0.25
			var dy := (relief[center + stride] - relief[center - stride]) / (2.0 * dv)
			# O relevo fino (peitoral, abdômen, umbigo) vem do quadro assado; aqui fica só a forma
			# larga (o volume do peito e da barriga), para os dois não brigarem.
			var normal := Vector3(x * 0.926 - dx * 0.716, -0.072 - dy * 0.344, sqrt(maxf(0.048, 1.0 - x*x*0.95))).normalized()
			pts.append(Vector2(cx + x * w * shape, y + x * tilt))
			# O deltoide está sob esta borda: transição de pele, sem costura de dois cilindros.
			var shoulder_blend := smoothstep(float(rows[3][0]),float(rows[4][0]),y)*(1.0-smoothstep(float(rows[6][0]),float(rows[7][0]),y))
			normal.x *= 1.0-shoulder_blend*0.37
			tint.append(_gain(_skin_light(base,normal.normalized())))
			# Clavícula a 0,08 e umbigo a 0,81 do relevo caem a 0,08 e 0,76 do quadro do MakeHuman.
			uvs.append(_duv(0, (x + 1.0) * 0.5, 0.005 + 0.93 * v))
	var triangles := PackedInt32Array()
	for row in height:
		for column in columns:
			var a0 := row * (columns + 1) + column
			triangles.append_array([a0, a0 + 1, a0 + columns + 1, a0 + 1, a0 + columns + 2, a0 + columns + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, pts, tint, uvs, PackedInt32Array(), PackedFloat32Array(), DETAIL.get_rid())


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


## Calção de luta (eles): veste o corpo como o das lutadoras, só que folgado. O cós acompanha a
## cintura e dá a volta no corpo; o pano desce pelo quadril e cobre a coxa inteira até a barra, com
## folga que cresce para baixo, o painel lateral na cor de destaque (`kit_stripe`) e a fenda do lado
## de fora da barra. Até a 1.68.0 era um retângulo mais largo que a cintura e mais estreito que a coxa
## (a pele aparecia dos lados da barra): parecia colado por cima do corpo.
func _shorts(cx: float, rows: Array, y0: float, y_crotch: float, y1: float, legs: Array, U: float) -> void:
	# Colunas de dentro (entre as pernas) para fora; duas quase juntas fazem a beirada do painel.
	var us := [0.0, 0.14, 0.28, 0.42, 0.56, 0.68, 0.78, 0.84, 0.85, 0.93, 1.0]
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
				var y := lerpf(y0, y1, t) + U * t * t * t * (0.05 * sin(u * PI) - 0.16 * smoothstep(0.7, 1.0, u))
				var lc := absf(_row_w(shape[0], y) - cx)
				var w_o := _row_w(shape[1], y)
				var w_i := _row_w(shape[2], y)
				var body := _row_w(rows, minf(y, y_crotch))
				var crotch := smoothstep(y_crotch - U * 0.14, y_crotch + U * 0.08, y)
				# No alto o pano veste o quadril e vai abrindo até cobrir o alto da coxa, que começa
				# reto (sem isso a quina da coxa aparecia do lado do calção).
				var thigh_k := smoothstep(leg_top - U * 0.3, leg_top + U * 0.02, y)
				var fit := lerpf(lerpf(body, maxf(body, lc + w_o), thigh_k), maxf(lc + w_o, body), crotch)
				# Justo no cós, folgado na barra.
				var outer := fit * 1.02 + U * (0.012 + 0.065 * t * t * Wardrobe.material(kit_fabric).x)
				# Por dentro o pano cobre a coxa inteira (antes sobrava um fio de pele entre as pernas).
				var inner := maxf(0.0, lc - w_i * 1.03 - U * 0.03 * t) * crotch
				var d := lerpf(inner, outer, u)
				# Luz: cilindro do quadril em cima, da coxa embaixo.
				var xb := d / maxf(1.0, outer)
				var xl := clampf((d - lc) / maxf(1.0, w_o if d > lc else w_i), -1.0, 1.0)
				var xn := sx * lerpf(xb, xl, crotch * 0.8)
				var panel := shorts.lerp(Color("#0B0E18"), 0.54) if u > 0.845 else shorts
				var c := _lit(panel, xn * 0.9, 0.12 + t * 0.35)
				c = _fabric_light(c, xn, t)
				# Costura do painel: as duas colunas da beirada ficam um pouco mais escuras.
				if absf(u - 0.845) < 0.01:
					c = c.darkened(0.12)
				# Pano solto: uma dobra clara descendo para fora e a sombra da virilha.
				var wrinkle := sin(13.0 * u + 8.0 * t + float(k)) * exp(-pow((u - (0.24 + t * 0.44)) / 0.24, 2.0))
				c = c.lightened(0.065 * wrinkle) if wrinkle > 0.0 else c.darkened(-0.14 * wrinkle)
				c = c.darkened(0.16 * (1.0 - u) * t * crotch + 0.12 * exp(-pow((y - y_crotch) / (U * 0.1), 2.0)) * (1.0 - u))
				row.append([Vector2(cx + sx * d, y), c])
			if sx < 0.0:
				row.reverse()
			pts.append(row)
		# Sombra da barra na coxa, embaixo do pano (o calção assenta na perna). Só onde há coxa
		# embaixo: na folga de fora ela ficaria solta no fundo.
		var shade := PackedVector2Array()
		for q in range(1, 8):
			var cell: Array = (pts[n] as Array)[q if sx > 0.0 else us.size() - 1 - q]
			shade.append(cell[0] + Vector2(0, U * 0.035))
		draw_polyline(shade, Color(_skin.darkened(0.6), 0.28), maxf(1.0, U * 0.07), true)
		_grid(pts)
		_short_finish(pts, sx, U)
	# Cós: acompanha a cintura com um pouco de folga e dá a volta no corpo (as pontas sobem um pouco,
	# o meio fica embaixo), com a luz de cilindro.
	var bc := trim if kit_band else shorts.lightened(0.09)
	var bh := U * 0.13
	var band: Array = []
	for r in 2:
		var y := y0 + bh * float(r)
		var hw := _row_w(rows, y) * 1.02 + U * 0.014
		var row: Array = []
		for q in 9:
			var x := lerpf(-1.0, 1.0, float(q) / 8.0)
			row.append([Vector2(cx + x * hw, y - U * 0.022 * x * x), _lit(bc.darkened(0.1 * float(r)), x, 0.05 * float(r))])
		band.append(row)
	_grid(band)
	# A costura do meio, do cós até a virilha, e o cordão: sai dos dois ilhoses, dá o nó e as duas
	# pontas caem por cima do pano (antes era uma barra reta em T, chapada no cós).
	draw_line(Vector2(cx, y0 + bh + U * 0.01), Vector2(cx, y_crotch + U * 0.02), Color(shorts.darkened(0.6), 0.4), maxf(0.8, U * 0.025), true)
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
				var y := lerpf(y0, y1 - U * 0.07 * u * u, t)
				var lc := absf(_row_w(shape[0], y) - cx)
				var w_o := _row_w(shape[1], y)
				var w_i := _row_w(shape[2], y)
				var body := _row_w(rows, minf(y, y_crotch))
				var crotch := smoothstep(y_crotch - U * 0.14, y_crotch + U * 0.08, y)
				# No alto o tecido veste só o quadril (antes o cós saía da largura da coxa e virava um
				# retângulo mais largo que a cintura) e vai abrindo até cobrir o alto da coxa, que
				# começa reto: sem isso a quina dela aparecia do lado dos shorts.
				var thigh_k := smoothstep(leg_top - U * 0.3, leg_top + U * 0.02, y)
				var outer := lerpf(lerpf(body, maxf(body, lc + w_o), thigh_k), lc + w_o, crotch) * 1.02 + U * 0.008
				var inner := maxf(0.0, lc - w_i * 0.98) * crotch
				var d := lerpf(inner, outer, u)
				# Luz: cilindro do quadril em cima, da coxa embaixo.
				var xb := d / maxf(1.0, outer)
				var xl := clampf((d - lc) / maxf(1.0, w_o if d > lc else w_i), -1.0, 1.0)
				var xn := sx * lerpf(xb, xl, crotch * 0.85)
				var c := _lit(shorts, xn * 0.9, 0.12 + t * 0.35)
				c = _fabric_light(c, xn, t)
				# Tecido esticado: luz no alto do glúteo/quadril e uma dobra suave na virilha.
				c = c.lightened(0.05 * exp(-pow((t - 0.25) / 0.2, 2.0)) * (1.0 - u * 0.4))
				c = c.darkened(0.12 * exp(-pow((y - y_crotch) / (U * 0.1), 2.0)) * (1.0 - u))
				row.append([Vector2(cx + sx * d, y), c])
			if sx < 0.0:
				row.reverse()
			pts.append(row)
		_grid(pts)
		_short_finish(pts, sx, U)
	# Cós
	var w0 := _row_w(rows, y0) * 1.02 + U * 0.008
	var w1 := _row_w(rows, y0 + U * 0.12) * 1.02 + U * 0.008
	var band := PackedVector2Array([Vector2(cx - w0, y0), Vector2(cx + w0, y0), Vector2(cx + w1, y0 + U * 0.12), Vector2(cx - w1, y0 + U * 0.12)])
	var bc := trim if kit_band else shorts.lightened(0.09)
	draw_polygon(band, PackedColorArray([_lit(bc, -0.9, 0.0), _lit(bc, 0.9, 0.0), _lit(bc.darkened(0.08), 0.9, 0.1), _lit(bc.darkened(0.08), -0.9, 0.1)]))
	# Costura do meio até a virilha e as dobras do encontro da coxa com o quadril.
	draw_line(Vector2(cx, y0 + U * 0.14), Vector2(cx, y_crotch + U * 0.02), Color(shorts.darkened(0.55), 0.35), maxf(0.8, U * 0.02), true)
	for sx: float in [-1.0, 1.0]:
		var hw := _row_w(rows, y_crotch)
		draw_line(Vector2(cx + sx * hw * 0.06, y_crotch + U * 0.03), Vector2(cx + sx * hw * 0.45, y_crotch - U * 0.14), Color(shorts.darkened(0.55), 0.14), maxf(1.0, U * 0.022), true)


## Painel e acabamento iguais aos do perfil em luta. As referências vêm
## da malha final, inclusive em barras curtas e quadris bem largos.
func _textile(pts: Array, sx: float, u: float, v: float) -> Vector2:
	var y := v * (pts.size() - 1)
	var x: float = (u if sx > 0.0 else 1.0 - u) * (pts[0].size() - 1)
	var i := floori(y)
	var j := floori(x)
	var above: Vector2 = pts[i][j][0].lerp(pts[i][j + 1][0], x - j)
	var below: Vector2 = pts[i + 1][j][0].lerp(pts[i + 1][j + 1][0], x - j)
	return above.lerp(below, y - i)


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
	return c


func _short_finish(pts: Array, sx: float, U: float) -> void:
	var n := pts.size() - 1
	var last: Array = pts[n]
	var edge := 0 if sx < 0.0 else last.size() - 1
	var hem := PackedVector2Array()
	for cell: Array in last:
		hem.append(cell[0] - Vector2(0, U * 0.018))
	for line: Vector4 in Wardrobe.PANELS[kit_pattern]:
		var from := _textile(pts, sx, line.x, line.y)
		var to := _textile(pts, sx, line.z, line.w)
		draw_line(from, to, Color(trim, 0.74 if kit_title else 0.53), maxf(0.85, U * (0.045 if kit_pattern == 2 else 0.021)), true)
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
			5:
				for i in 9:
					var u := 0.15 + 0.09 * i
					draw_line(_textile(pts, sx, u, 0.11), _textile(pts, sx, u - 0.11, 0.89), Color(lit, 0.119), thread, true)
	var dark := Color("#090C14", 0.65)
	draw_polyline(hem, Color(trim, 0.92) if kit_band else dark, maxf(0.8, U * 0.035), true)
	var path := PackedVector2Array()
	for i in range(1, n + 1):
		var p: Vector2 = pts[i][edge][0]
		var delta := 0.068 + 0.13 * smoothstep(0.48, 0.93, float(i) / n)
		path.append(p - Vector2(sx * U * delta, 0))
	draw_polyline(path, dark, maxf(1.0, U * 0.095), true)
	if kit_stripe:
		draw_polyline(path.slice(0, n - 2), Color(trim, 0.94), maxf(0.9, U * 0.049), true)
		draw_line(path[-3], path[-1] + Vector2(sx * U * 0.12, -U * 0.07), trim, maxf(0.9, U * 0.043), true)
	var p: Vector2 = pts[roundi(n * 0.55)][edge][0]
	_print_mark(p - Vector2(sx * U * 0.31, 0), U * 0.89)


func _print_mark(center: Vector2, U: float) -> void:
	if kit_title:
		var star := PackedVector2Array()
		for i in 10:
			star.append(center + Vector2.UP.rotated(i * PI / 5.0) * U * (0.135 if i % 2 == 0 else 0.062))
		draw_colored_polygon(star, Color("#F6CB68"))
		draw_line(center + Vector2(-0.055, -0.015) * U, center + Vector2(0.064, -0.032) * U, Color("#FFF1CF"), U * 0.024, true)
		return
	var paint := Color("#161923") if shorts.get_luminance() > 0.64 else Color("#F4F2ED")
	for i in 3:
		var p := center + Vector2((i - 1.0) * U * 0.071, 0)
		var h := Vector2(0.032, -0.073 + i * 0.013) * U
		draw_line(p - h, p + h, paint, maxf(0.8, U * 0.039), true)


## Top esportivo das lutadoras: decote redondo, alças, cava e o volume do busto na luz de cima.
func _top_fem(cx: float, rows: Array, ys: float, y_chest: float, nw: float, U: float, bust: float) -> void:
	var col := shorts.darkened(0.15)
	if col.get_luminance() < 0.07:
		col = col.lightened(0.08)
	var y_neck := y_chest - U * (0.28 - 0.045 * bust)
	var y_strap := ys + U * 0.3
	var y_arm := y_chest - U * 0.12
	var y_bot := y_chest + U * (0.4 + 0.06 * bust)
	var yb := y_chest + U * (0.08 + 0.05 * bust)
	var amp := 0.3 + 0.7 * bust
	var ru := 0.4 + 0.04 * bust
	var ry := U * (0.24 + 0.1 * bust)
	var shade := _skin.darkened(0.55)
	if bust > 0.4:
		# Colo: a sombra discreta entre os seios, acima do decote
		_soft(Vector2(cx, y_neck - U * 0.02), U * 0.035, U * 0.17 * bust, Color(shade, 0.32 * bust))
	var top_y := func(a: float) -> float:
		if a <= 0.55:
			return y_neck - (y_neck - y_strap) * pow(a / 0.55, 2.4)
		return lerpf(y_strap, y_arm, smoothstep(0.55, 1.0, a))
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
			var w := _row_w(rows, y) * (0.975 + 0.035 * bust * exp(-pow((y - yb) / ry, 2.0)))
			# Bojo: luz no alto do seio (mais do lado do refletor), sombra na dobra de baixo e no meio
			var du := (au - 0.46) / ru
			var dy := (y - yb) / ry
			var g := exp(-du * du - dy * dy)
			var hi := exp(-pow(du + 0.15 * signf(u), 2.0) - pow(dy + 0.55, 2.0))
			var under := exp(-du * du * 0.8 - pow((dy - 1.0) / 0.42, 2.0))
			var seam := exp(-pow(u / 0.08, 2.0)) * smoothstep(y_neck - U * 0.02, y_neck + U * 0.12, y) * (1.0 - smoothstep(yb + ry * 0.6, y_bot, y))
			var c := _lit(col, clampf(u * 0.82 + signf(u) * amp * 0.35 * du * g, -1.0, 1.0), 0.2 + t * 0.2)
			c = c.lightened(clampf(0.2 * amp * hi * (1.25 if u < 0.0 else 0.8), 0.0, 0.4))
			c = c.darkened(clampf(0.42 * amp * under + 0.38 * bust * seam, 0.0, 0.6))
			var panel := smoothstep(0.67, 0.78, au + t * 0.17)
			c = c.lerp(Color("#0B0E18"), 0.50 * panel)
			row.append([Vector2(cx + u * w, y), c])
		pts.append(row)
	# Alças por baixo da malha do top
	for sx: float in [-1.0, 1.0]:
		var w_s := _row_w(rows, y_strap)
		var a0 := Vector2(cx + sx * w_s * 0.46, y_strap + U * 0.03)
		var a1 := Vector2(cx + sx * w_s * 0.64, y_strap + U * 0.03)
		# O alto da alça pousa no trapézio (antes ficava solta acima do ombro).
		var xb0 := nw + U * 0.05
		var xb1 := nw + U * 0.16
		var b0 := Vector2(cx + sx * xb0, _y_at_w(rows, xb0 + U * 0.02, ys - U * 0.05, y_strap))
		var b1 := Vector2(cx + sx * xb1, _y_at_w(rows, xb1 + U * 0.02, ys - U * 0.05, y_strap))
		var poly := PackedVector2Array([a0, b0, b1, a1])
		if sx < 0.0:
			poly.reverse()
		draw_polygon(poly, PackedColorArray([_lit(col, sx * 0.4, 0.1), _lit(col, sx * 0.4, 0.0), _lit(col, sx * 0.5, 0.0), _lit(col, sx * 0.5, 0.1)]))
	_grid(pts)
	# Barra de baixo na cor de destaque e o friso do decote
	var hem := PackedVector2Array()
	var edge := PackedVector2Array()
	for i in nu + 1:
		hem.append((pts[nv][i] as Array)[0] + Vector2(0, -U * 0.025))
		edge.append((pts[0][i] as Array)[0])
	draw_polyline(hem, Color(trim, 0.92) if kit_band else col.darkened(0.46), maxf(1.5, U * 0.06), true)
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
	draw_polyline(edge, Color(col.lightened(0.22), 0.7), maxf(1.0, U * 0.022), true)


## Luva de MMA vestida na mão do braço pendurado: o punho da luva sai do antebraço (da largura
## do pulso, abrindo até a mão), a tira do velcro dá a volta nele na cor de destaque, e embaixo o
## acolchoado fechado, com o polegar na frente e a ponta dos dedos (luva aberta) por baixo. `wr` é
## o pulso, `wrist` a meia largura do antebraço ali e `U` já vem na escala da mão. Até a 1.68.0 a
## tira era uma barra reta mais larga que a luva, colada por cima.
func _glove(wr: Vector2, wrist: float, U: float, sx: float) -> void:
	var c := wr + Vector2(-sx * U * 0.034, U * 0.295)
	# Palma meio fechada. Os dedos recolhem em arco, do indicador ao
	# mindinho, por baixo da borda costurada da luva.
	var seam := Color(glove.darkened(0.83), 0.81)
	var nail := Color(_skin.lerp(Color("#F2CDC4"), 0.39), 0.62)
	for finger in 4:
		var x := sx * (float(finger) - 1.5) * U * 0.088
		var rad := U * (0.049 - 0.003 * finger)
		var tip := c + Vector2(x, U * [0.195, 0.207, 0.192, 0.152][finger])
		_blob(tip, rad, rad * 1.58, _skin.darkened(0.13), 0.63)
		_soft(tip + Vector2(0, rad * 0.65), rad * 0.72, rad * 0.59, nail)
	# A palma abre para os nós e afunila pelo lado da mão. A inclinação da
	# almofada acompanha as falanges, sem a elipse de uma luva de boxe.
	var pad_rows: Array = []
	for shape in [[-0.19,0.135],[-0.117,0.177],[-0.024,0.207],[0.074,0.218],[0.151,0.21],[0.19,0.173]]:
		var row: Array = []
		for i in 13:
			var v := float(i) / 6.0 - 1.0
			var y := float(shape[0])
			var side := v * float(shape[1]) - y * 0.09
			var end := smoothstep(0.015,0.19,y)
			var z := y - (0.039 * v * v + 0.027 * v) * end
			var lit := exp(-pow((v * sx + 0.32) / 0.63, 2.0) - pow((y - 0.014) / 0.106, 2.0))
			var col := glove.lightened(0.226 * lit).darkened(0.61 * absf(v*v) + end * 0.26)
			row.append([c + Vector2(sx * side, z) * U, col])
		pad_rows.append(row)
	_grid(pad_rows)
	# Polegar voltado para a coxa e parcialmente coberto de couro.
	var thumb := c + Vector2(-sx * U * 0.199, U * 0.057)
	_blob(thumb, U * 0.069, U * 0.113, _skin.darkened(0.08), 0.8)
	_soft(thumb + U * Vector2(-sx * 0.017, 0.057), U * 0.036, U * 0.046, nail)
	_blob(thumb - U * Vector2(-sx * 0.013, 0.076), U * 0.077, U * 0.103, glove.lightened(0.036), 0.8)
	# Punho da luva: do pulso até o acolchoado, um cilindro que abre um pouco.
	var y_top := wr.y - U * 0.098
	var y_bot := c.y - U * 0.08
	var w_top := maxf(wrist * 1.12, U * 0.13)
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
		var t := lerpf(0.34, 0.64, float(r) / 2.0)
		var y := lerpf(y_top, y_bot, t)
		var hw := lerpf(w_top, w_bot, t * t) * 1.03
		var x0 := lerpf(wr.x, c.x, t)
		var row: Array = []
		for q in 9:
			var x := lerpf(-1.0, 1.0, float(q) / 8.0)
			var col := _lit(trim.darkened(0.06 + 0.12 * absf(float(r) - 0.7)), x, 0.05)
			row.append([Vector2(x0 + x * hw, y + U * 0.02 * (1.0 - x * x)), col.darkened(0.3 * pow(absf(x), 3.0))])
		band.append(row)
	var under := PackedVector2Array()
	for cell: Array in band[2]:
		under.append(cell[0] + Vector2(0, U * 0.012))
	draw_polyline(under, Color(0, 0, 0, 0.35), maxf(1.0, U * 0.03), true)
	_grid(band)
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
	var stitch := Color(trim.lightened(0.12),0.61)
	for i in range(1,11,2):
		draw_line(rim[i],rim[i+1],stitch,maxf(0.35, U*0.008),true)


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
				h = U * (0.235 if String(pc["m"]) in ["wings", "eagle"] else 0.11)
				c = Vector2(cx, y_chest - U * 0.22)
				asp = sw * 0.8 / h
			"sternum":
				c = Vector2(cx, y_chest)
				h = U * 0.2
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
			widths.append(maxf(0.7, unit * 0.019) * sin(PI * t))
			tint.append(_skin.lerp(Color("#293B36"), 0.68))
		_ink_ribbon(points, widths, tint, amount * 0.43)
		for i in points.size():
			points[i].x -= unit * 0.013
			tint[i] = _skin.lightened(0.36)
		_ink_ribbon(points, widths, tint, amount * 0.35)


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


## Pé descalço visto de frente, como na pesagem: uma peça só do tornozelo até a base dos dedos,
## abrindo para baixo (o lado do dedão um pouco mais largo) e levemente virada para fora, com a luz
## de cima no peito do pé e as beiradas escurecendo; o alto se mistura à perna. Na frente, os cinco
## dedos encostados no chão, o dedão maior do lado de dentro e os outros diminuindo e subindo para
## fora, com os sulcos entre eles e as unhas; embaixo, a sombra no chão. Até a 1.69.0 era uma pilha
## de bolinhas (tornozelo, peito do pé, antepé e dedos) que lia como um casco.
func _foot(p: Vector2, u: float, sx: float, loaded: float) -> void:
	# `p` fica 0,08 acima do chão. O peito do pé desce em escorço do tornozelo até a base dos dedos
	# e os dedos vêm para a frente, um pouco abaixo da linha do chão (o calcanhar fica atrás).
	var gy := p.y + u * 0.08
	var y0 := gy - u * 0.3
	var y1 := gy + u * 0.014
	var turn_out := 0.132 - 0.069 * loaded
	var turn := func(t: float) -> float:
		return p.x + sx * u * turn_out * smoothstep(0.10,1.0,t)
	var xc1: float = turn.call(1.0)
	_soft(Vector2(xc1 - sx * u * 0.03, gy + u * 0.07), u * 0.33, u * 0.06, Color(0, 0, 0, 0.4))
	# Sombra de contato dos dedos no chão
	_soft(Vector2(xc1 - sx * u * 0.02, gy + u * 0.1), u * 0.21, u * 0.02, Color(0, 0, 0, 0.32))
	# Peito do pé: linhas de cima para baixo, colunas do lado de dentro (-sx) para fora (+sx).
	var pts: Array = []
	var rows := 14
	var cols := 12
	for i in rows + 1:
		var t := float(i) / rows
		var w_in := u * (0.134 + 0.081 * smoothstep(0.25, 0.9, t) + 0.014 * loaded)
		var w_out := u * (0.131 + 0.083 * smoothstep(0.25, 0.84, t) - 0.018 * smoothstep(0.86, 1.0, t))
		var xc: float = turn.call(t)
		var row: Array = []
		for k in cols + 1:
			var x := lerpf(-1.0, 1.0, float(k) / cols)
			var px := xc + sx * x * (w_out if x > 0.0 else w_in)
			# A base dos dedos desce um pouco do lado do dedão.
			var y := lerpf(y0,y1,t) - u * (0.018 * x + 0.019 * x*x) * t*t
			# Em cima o pé olha para a frente (como a perna); embaixo vira para cima e pega a luz.
			var c := _lit(_skin, sx * x * 0.9, 0.6 - 0.45 * smoothstep(0.1, 0.8, t))
			c = c.lightened(0.05 * exp(-pow((x + 0.2) / 0.5, 2.0)) * smoothstep(0.2, 0.7, t))
			# Beiradas e o arco de dentro, perto do chão, na sombra.
			c = c.darkened(0.16 * smoothstep(0.5, 1.0, absf(x)) * t + (0.08 * smoothstep(0.0, -1.0, x) * smoothstep(0.6, 1.0, t)))
			# Tendões do dorso abrem em leque até a raiz dos dedos.
			var instep := smoothstep(0.18,0.49,t) * (1.0 - smoothstep(0.68,1.0,t))
			c = c.darkened(instep * (0.038 + 0.042*cos(11.0*x + 1.3*t)))
			c.a = smoothstep(0.0, 0.28, t)
			row.append([Vector2(px, y), c])
		pts.append(row)
	_grid(pts)
	# Dedos, do dedão (dentro) para fora: largura e quanto descem (o dedão vai mais longe).
	# De frente os dedos ficam em escorço: curtos, quase tão altos quanto largos, encostados uns nos
	# outros; só o dedão se afasta um pouco.
	var toes := [[0.119, 0.105], [0.078, 0.097], [0.071, 0.082], [0.065, 0.063], [0.061, 0.037]]
	var x := xc1 - sx * u * (0.21 + 0.006 * loaded)
	var nails := u >= 26.0
	for i in toes.size():
		var tw := u * float(toes[i][0])
		var top := y1 - u * 0.046 - u * 0.011 * maxf(0.0, i - 2.0)
		var bottom := gy + u * float(toes[i][1])
		_toe(Vector2(x + sx * tw * 0.5, top), tw * 0.5, bottom - top, sx, nails)
		x += sx * (tw + (u * 0.008 if i == 0 else -u * 0.002))


## Um dedo do pé visto de frente: some no antepé em cima, ponta redonda embaixo, luz de cilindro,
## unha na ponta e o sulco do lado.
func _toe(top: Vector2, hw: float, h: float, sx: float, nail: bool) -> void:
	var pts: Array = []
	for i in 9:
		var t := float(i) / 8.0
		# Pescoço do dedo um pouco mais fino que a ponta, que é redonda.
		var w := hw * lerpf(0.9, 1.0, smoothstep(0.2, 0.55, t))
		if t > 0.5:
			w *= sqrt(maxf(0.0, 1.0 - pow((t - 0.5) / 0.52, 2.0)))
		var row: Array = []
		for k in 5:
			var x := lerpf(-1.0, 1.0, float(k) / 4.0)
			var c := _lit(_skin, x * 0.95, 0.4 - 0.3 * t)
			c = c.darkened(0.14 * smoothstep(0.55, 1.0, absf(x)) + 0.1 * smoothstep(0.75, 1.0, t))
			c.a = smoothstep(0.0, 0.4, t)
			row.append([top + Vector2(x * w, t * h), c])
		pts.append(row)
	_grid(pts)
	# Sulcos dos dois lados, onde o dedo encosta nos vizinhos.
	var line := Color(_skin.darkened(0.62), 0.3)
	for e: float in [-1.0, 1.0]:
		draw_line(top + Vector2(e * hw * 0.96, h * 0.3), top + Vector2(e * hw * 0.8, h * 0.86), line, maxf(0.6, hw * 0.1), true)
	if nail:
		_soft(top + Vector2(0, h * 0.7), hw * 0.58, h * 0.19, Color(_skin.lerp(Color(1.0, 0.9, 0.86), 0.4), 0.85))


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
	var attachment := 0.236 - 0.061 * smoothstep(0.39, 0.97, lateral) + 0.014 * side + 0.027 * _contour.soft
	var fan := exp(-pow((y-attachment)/(0.165+0.017*(1.0-lateral)),4))
	# A borda inferior do peitoral curva-se em direção ao braço. A divisão
	# central termina abaixo da clavícula e não atravessa o torso inteiro.
	var fold := -0.028 * exp(-pow((y-attachment-0.176)/0.04,2) - pow((lateral-0.438)/0.37,4))
	var dip := 1.0 - 0.59 * exp(-pow(lateral / 0.098, 2.0))
	var pectoral: float = 0.129*anatomy.pecs*anatomy.upper*fan*dip*(1.0-smoothstep(0.72,1.10,lateral))
	# Caixa torácica sustenta o músculo; evita dois caroços sobre uma chapa plana.
	var ribcage := 0.055*exp(-pow(x/0.86,4)-pow((y-0.38)/0.40,4))
	var abdominal := 0.0
	# Desnível das interseções tendíneas próprio de cada atleta.
	var skew := 0.028 * sin(float(int(_f.ink_seed) % 101)) * x
	for row in 3:
		var offset := ((int(_f.ink_seed) >> (row * 4)) & 15) / 15.0 - 0.5
		var center := 0.48 + row * 0.137 + 0.018 * side + skew + 0.043 * lateral + offset * 0.036 * x
		var width := 0.177 + offset * 0.031 + _contour.soft * 0.026
		abdominal += (0.079 - row * 0.007) * exp(-pow((lateral - 0.207) / width, 2) - pow((y - center) / 0.073, 2))
	var oblique := 0.057 * exp(-pow((absf(x) - 0.68 + y * 0.16) / 0.12, 2) - pow((y - 0.63) / 0.27, 2))
	var belly: float = 0.4 * float(_f.get("body_fat", 0.16)) * anatomy.abdomen * exp(-pow(x / 0.66, 2) - pow((y - 0.75) / 0.3, 2))
	var clavicle := 0.023 * exp(-pow((y - 0.09 + lateral * 0.046 - sin(lateral * PI) * 0.018) / 0.041, 2))
	var notch := -0.019 * exp(-pow(x / 0.16, 2) - pow((y - 0.066) / 0.05, 2))
	var serratus := 0.017 * exp(-pow((lateral - 0.74) / 0.14, 2) - pow((y - 0.46) / 0.16, 2)) * cos((y + lateral * 0.28) * 51.0)
	var sternum := -0.014 * exp(-pow(x/0.106,2)-pow((y-0.3)/0.26,2))
	var axilla := -0.049 * exp(-pow((lateral - 0.84 + (y - 0.18) * 0.42) / 0.146, 2) - pow((y - 0.186) / 0.138, 2))
	var collar := 0.025 * exp(-pow((lateral - 0.54) / 0.31, 2) - pow((y - 0.11 + lateral * 0.041) / 0.076, 2))
	var navel := -0.018 * exp(-pow(x/0.05,2)-pow((y-0.81)/0.025,2))
	var iliac := 0.044 * exp(-pow((y - 1.02 + lateral * 0.39) / 0.065, 2.0) - pow((lateral - 0.68) / 0.26, 2.0))
	var lat := 0.055 * float(anatomy.lats) * exp(-pow((lateral - 0.83) / 0.19, 2) - pow((y - 0.35) / 0.22, 2))
	var linea := -0.012 * exp(-pow(x / 0.07, 2.0) - pow((y - 0.67) / 0.22, 2.0))
	return ribcage + pectoral * (0.46 + definition * 0.65) + (abdominal + fold + lat + oblique + sternum + serratus + iliac + linea + axilla) * definition + belly + clavicle + collar + navel + notch
