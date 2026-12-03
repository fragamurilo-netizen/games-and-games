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

const BODY_TEXTURE := preload("res://assets/anatomy/body.png")

var face_seed: int = 1
var eth: int = 1
var age: int = 26
var look: Dictionary = {}
var height_cm: int = 178
var reach_cm: int = 0
## Altura que ocupa o quadro inteiro (a mesma nos dois lados de uma comparação).
var ref_cm: int = 200
var shorts: Color = Color("#16161A")
var trim: Color = Color("#C8102E")
var glove: Color = Color("#141416")

## Verdadeiro (o padrão: editor de visual e folhas de teste): a cabeça é refeita na hora a cada
## mudança. Falso (a ficha do lutador, por `FightKit.body`): a cabeça é montada em outra thread e
## aparece quando fica pronta, para a tela abrir sem esperar por ela.
var live := true
## Cabeças sendo montadas em outra thread agora (as capturas de tela esperam chegar a zero).
static var pending := 0

var _f: Dictionary = {}
var _head: PortraitView = null
var _hair_back: PortraitView = null
## A cabeça cujas camadas já estão no cache de comandos (rosto, visual e tamanho).
var _heads_for := 0
var _warming := 0
var _skin := Color.WHITE
var _surface_row := 4
var _key := 0


func set_fighter(w: GameWorld, f: Fighter) -> void:
	face_seed = f.face_seed
	eth = f.eth
	age = w.age_of(f)
	look = f.look
	height_cm = f.height_cm
	reach_cm = f.reach_cm
	var t := w.team(f.team_id)
	if t != null:
		shorts = t.color1
		trim = t.color2 if not t.color2.is_equal_approx(t.color1) else t.color1.lightened(0.4)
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
		_surface_row = Rig2D.physique_row(_f)
	_skin = _f["skin"]
	var f := _f
	if look.has("kit_color"):
		shorts = Wardrobe.color(look)
	var fem: bool = bool(f.get("fem", false))
	var build: float = float(f.get("build", 0.5))
	var mus: float = float(f.get("muscle", 0.6))
	var bf: float = float(f.get("body_fat", 0.15))
	var trap: float = float(f.get("trap", 0.0))
	# Curvas das lutadoras (FaceGen._apply_glam): busto, cintura (0 fina) e quadril, de 0 a 1.
	var bust: float = float(f.get("bust", 0.5))
	var waist_k: float = float(f.get("waist", 0.4))
	var hips_k: float = float(f.get("hips", 0.5))
	# Escala: a figura inteira (cabeça aos pés) tem 7,5 cabeças.
	var fig_h := size.y * 0.97 * clampf(float(height_cm) / float(maxi(ref_cm, 140)), 0.5, 1.0)
	var U := fig_h / 7.5
	var anatomy: Dictionary = f["anatomy"]
	var T: float = U * anatomy.torso
	var feet := size.y * 0.985
	var top := feet - fig_h
	var cx := size.x * 0.5
	var fh_px := U / 1.78
	var s := fh_px / (float(f["fh"]) * PortraitView.HEAD_SCALE)
	var fw_px := float(f["fw"]) * s * PortraitView.HEAD_SCALE * PortraitView.HEAD_W
	var hc := Vector2(cx, top + fh_px * 0.95)
	var chin := hc.y + fh_px * (1.0 + float(f.get("chin_len", 0.0)))
	var nw := fw_px * float(f.get("neck_w", 0.68)) * (1.0 + 0.1 * float(f.get("fat", 0.0)))
	nw = minf(maxf(nw, fw_px * 0.6), fw_px * float(f["jaw"]) * 0.95 * (0.92 + 0.16 * trap))
	# Medidas do tronco (meia largura).
	var sw := U * ((0.74 + 0.16 * build + 0.04 * trap) if fem else (0.86 + 0.3 * build + 0.1 * mus + 0.08 * trap))
	var ys := chin + U * (0.36 - 0.08 * trap)
	var y_chest := chin + T * 1.05
	var y_waist := chin + T * 2.25
	var y_hip := chin + T * 2.5
	var chest_w := sw * (0.8 if fem else 0.84)
	var waist_w := U * ((0.5 + 0.14 * build) if fem else (0.58 + 0.24 * build)) + U * 0.75 * maxf(0.0, bf - 0.14)
	var hip_w := waist_w * (1.22 if fem else 1.04) + U * 0.04
	var y_crotch := chin + T * 3.05
	var y_short := chin + T * (3.4 if fem else 3.55)
	y_short -= T * [0.0, 0.28, 0.48][clampi(int(look.get("kit_cut", 0)), 0, 2)]
	var y_knee := chin + U * 4.65
	var y_ankle := chin + U * 6.2
	if fem:
		# Ampulheta: ombro estreito, cintura alta e fina, quadril largo e coxa cheia.
		var soft := maxf(0.0, bf - 0.16)
		sw = U * (0.75 + 0.14 * build + 0.04 * trap)
		chest_w = sw * (0.79 + 0.05 * bust)
		waist_w = U * (0.4 + 0.11 * waist_k + 0.1 * build) + U * 0.7 * soft
		hip_w = U * (0.66 + 0.19 * hips_k + 0.05 * build) + U * 0.35 * soft
		y_waist = chin + T * 1.98
		y_hip = chin + T * 2.72
	sw *= anatomy.shoulders
	chest_w *= anatomy.shoulders * anatomy.chest
	waist_w *= anatomy.abdomen
	hip_w *= anatomy.hips
	ys += U * (anatomy.neck - 1.0) * 0.35
	y_knee = lerpf(y_crotch, y_ankle, 0.51 + anatomy.leg_split * 0.18)
	y_chest = maxf(y_chest, ys + U * 0.68)
	var leg_x := hip_w * 0.5
	var thigh: float = (hip_w * (0.515 if fem else 0.5) + U * 0.02 * mus) * anatomy.lower
	# Pernas (atrás dos shorts).
	var leg_cl: Array = []
	var leg_wd: Array = []
	for sx: float in [-1.0, 1.0]:
		var cl := PackedVector2Array([Vector2(cx + sx * leg_x, y_crotch - U * 0.3), Vector2(cx + sx * (leg_x + U * 0.02), y_knee),
			Vector2(cx + sx * (leg_x + U * 0.11), y_ankle)])
		var wd := PackedFloat32Array([thigh, U * (0.2 + 0.03 * mus), U * 0.12])
		if fem:
			# Coxa cheia que afina até o joelho, panturrilha marcada e tornozelo fino
			cl = PackedVector2Array([Vector2(cx + sx * leg_x, y_crotch - U * 0.3), Vector2(cx + sx * (leg_x * 0.97 + U * 0.01), y_crotch + U * 0.5),
				Vector2(cx + sx * (leg_x * 0.9 + U * 0.03), y_knee), Vector2(cx + sx * (leg_x * 0.86 + U * 0.035), y_ankle)])
			wd = PackedFloat32Array([thigh, thigh * 0.9, U * (0.185 + 0.03 * mus + 0.02 * hips_k), U * 0.105])
		leg_cl.append(cl)
		leg_wd.append(wd)
		_limb(cl, wd, U * ((0.245 + 0.045 * mus) if fem else (0.27 + 0.05 * mus)) * anatomy.lower, y_knee + U * 0.5, _skin, sx, 5)
		# Pé
		var ft := Vector2(cx + sx * (leg_x + U * 0.05), feet - U * 0.08)
		_foot(ft, U * anatomy.feet, sx)
	# Braços (atrás do tronco: o ombro do tronco cobre o encontro)
	var arm_w: float = U * (0.2 + 0.08 * mus + 0.05 * build) * (0.82 if fem else 1.0) * anatomy.upper
	for sx: float in [-1.0, 1.0]:
		var sh := Vector2(cx + sx * (sw - arm_w * 0.55), ys + U * 0.32)
		var el := Vector2(cx + sx * (sw + U * 0.08 + U * 0.1 * bf), chin + U * 2.05)
		var wr := Vector2(cx + sx * (sw + U * 0.14 + U * 0.12 * bf), chin + U * 3.0)
		var reach := Rig2D.arm_ratio(height_cm, reach_cm)
		wr = sh.lerp(wr, reach)
		el = sh.lerp(wr, 0.53 + anatomy.arm_split * 0.14)
		var cl2 := PackedVector2Array([sh + Vector2(-sx * arm_w * 0.3, -U * 0.02), sh + (el - sh) * 0.45, el, wr])
		var wd2 := PackedFloat32Array([arm_w * 1.12, arm_w, arm_w * 0.82, arm_w * 0.62])
		if fem:
			# Ombro arredondado: o braço nasce estreito junto do trapézio e abre no deltoide
			cl2 = PackedVector2Array([Vector2(cx + sx * (sw - arm_w * 1.0), ys + U * 0.1), sh + Vector2(-sx * arm_w * 0.2, U * 0.04), sh + (el - sh) * 0.5, el, wr])
			wd2 = PackedFloat32Array([arm_w * 0.35, arm_w * 1.08, arm_w * 0.96, arm_w * 0.8, arm_w * 0.6])
		_limb(cl2, wd2, arm_w * 1.08, (sh.y + el.y) * 0.5, _skin, sx, 4)
		_glove(wr + Vector2(sx * U * 0.02, U * 0.22), U * anatomy.hands, sx)
	# Tronco
	var col_t := _skin
	var rows := [
		[chin - U * 0.25, nw], [ys - U * 0.02, nw * 1.05], [ys + U * 0.03, lerpf(nw, sw, 0.55)], [ys + U * 0.1, sw * 0.86], [ys + U * 0.3, sw * 1.08],
		[ys + U * 0.55, sw * 1.0], [y_chest, chest_w], [chin + T * 1.6, lerpf(chest_w, waist_w, 0.55)], [y_waist, waist_w], [y_hip, hip_w], [y_crotch, hip_w * 1.02]]
	if fem:
		rows = [
			[chin - U * 0.25, nw], [ys - U * 0.03, nw * 1.05], [ys + U * 0.05, lerpf(nw, sw, 0.42)], [ys + U * 0.15, sw * 0.76], [ys + U * 0.34, sw * 1.0],
			[ys + U * 0.6, sw * 0.95], [y_chest, chest_w], [chin + T * 1.5, lerpf(chest_w, waist_w, 0.5)], [y_waist, waist_w],
			[chin + T * 2.38, lerpf(waist_w, hip_w, 0.68)], [y_hip, hip_w], [y_crotch, hip_w]]
	_torso(cx, rows, col_t, mus, bf, fem)
	if fem:
		_shorts_fem(cx, rows, chin + T * 2.4, y_crotch, y_crotch + U * 0.36, leg_cl, leg_wd, U)
		_top_fem(cx, rows, ys, y_chest, nw, U, bust)
	else:
		_shorts(cx, y_hip - U * 0.12, y_crotch, y_short, hip_w, leg_x, thigh, U)
	_tattoos(cx, sw, ys, y_chest, arm_w, chin, U)
	_clothes(cx, rows, ys, y_hip, y_ankle, sw, arm_w, leg_cl, leg_wd, U)
	# Pescoço por cima dos ombros, até o queixo
	var neck := PackedVector2Array()
	var ncols := PackedColorArray()
	for i in 9:
		var t := float(i) / 8.0
		var x := lerpf(-1.0, 1.0, t)
		neck.append(Vector2(cx + x * nw, chin - U * 0.35))
		ncols.append(_lit(_skin, x, -0.1))
	for i in 9:
		var t := 1.0 - float(i) / 8.0
		var x := lerpf(-1.0, 1.0, t)
		neck.append(Vector2(cx + x * nw * (1.08 + 0.1 * trap), ys + U * 0.04))
		ncols.append(_lit(_skin, x, 0.05).darkened(0.12 * (1.0 - absf(x))))
	draw_polygon(neck, ncols)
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


static func _warm_done(id: int, hk: int, pairs: Array, pvs: Array, task: Array) -> void:
	# Toda tarefa do WorkerThreadPool precisa ser encerrada (sem isso o jogo aborta ao fechar).
	if int(task[0]) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(task[0]))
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
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var y0 := cl[0].y
	var y1 := cl[-1].y
	var rows := 28
	var mus := float(_f.get("muscle", 0.6))
	var definition := clampf(mus * (1.1 - float(_f.get("body_fat", 0.15))), 0.15, 1.0)
	for i in rows + 1:
		var t := float(i) / rows
		var y := lerpf(y0, y1, t)
		var j := 0
		while j < cl.size() - 2 and y > cl[j + 1].y:
			j += 1
		var f := inverse_lerp(cl[j].y, cl[j+1].y, y)
		var c := cl[j].lerp(cl[j+1], f)
		var w := lerpf(wd[j], wd[j+1], smoothstep(0.0, 1.0, f))
		w = maxf(w, lerpf(w, bulge, exp(-pow((y-bulge_y)/((y1-y0)*0.15), 2.0))))
		# A cabeça do deltoide e a panturrilha não são simétricas no perfil frontal.
		var outer := (0.25 if tile == 4 else 0.18) * exp(-pow((t - (0.13 if tile == 4 else 0.66)) / 0.13, 2.0))
		var inner := (0.17 if tile == 4 else 0.15) * exp(-pow((t - (0.34 if tile == 4 else 0.45)) / 0.15, 2.0))
		for side: float in [-1.0, 1.0]:
			points.append(c + Vector2(side*w*(1.0 + definition*(outer if side == sx else inner)), 0))
			uvs.append(_surface_uv(tile, 0.0 if side == sx else 1.0, t))
			colors.append(_lit(base, side, t * 0.4) if tile < 0 else Color(base.r*1.25, base.g*1.25, base.b*1.25))
	_skin_strip(points, colors, uvs, tile >= 0)


func _surface_uv(tile: int, u: float, v: float) -> Vector2:
	return Vector2((tile * 128.0 + 0.5 + clampf(u, 0, 1) * 127.0) / 896.0,
		(_surface_row * 192.0 + 0.5 + clampf(v, 0, 1) * 191.0) / BODY_TEXTURE.get_height())


func _skin_strip(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, textured := true) -> void:
	var idx := PackedInt32Array()
	for i in range(0, points.size() - 2, 2):
		idx.append_array([i, i+1, i+2, i+2, i+1, i+3])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), BODY_TEXTURE.get_rid() if textured else RID())


func _grid(pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		for k in a.size() - 1:
			var q := PackedVector2Array([a[k][0], a[k + 1][0], b[k + 1][0], b[k][0]])
			var qc := PackedColorArray([a[k][1], a[k + 1][1], b[k + 1][1], b[k][1]])
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), q, qc)


## Tronco: linhas [y, meia largura] de cima para baixo, com peitoral, abdômen e umbigo pela
## definição (músculo menos gordura).
func _torso(cx: float, rows: Array, base: Color, mus: float, bf: float, fem: bool) -> void:
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var tint := PackedColorArray()
	var y0 := float(rows[0][0])
	var y1 := float(rows[-1][0])
	var clavicle := float(rows[2][0])
	var waistband := lerpf(float(rows[8][0]), y1, 0.48 if fem else 0.18)
	var definition := clampf(mus * (1.15 - 2.1 * bf), 0.05, 0.95)
	var anatomy: Dictionary = _f["anatomy"]
	# Superfície bidimensional, em vez de esticar a mesma faixa entre duas bordas.
	# Peitoral, oblíquos e abdômen deformam também o interior e suas normais.
	var columns := 18
	for i in 49:
		var y := lerpf(y0, y1, float(i) / 48.0)
		var w := _row_w(rows, y)
		var v := inverse_lerp(clavicle, waistband, y)
		var shape := 1.0 + definition * 0.05 * exp(-pow((v - 0.30) / 0.17, 2))
		for k in columns + 1:
			var x := lerpf(-1.0, 1.0, float(k) / columns)
			var epsilon := 0.025
			var dx := (_body_relief(x + epsilon, v, anatomy, definition) - _body_relief(x - epsilon, v, anatomy, definition)) / (epsilon * 2)
			var dy := (_body_relief(x, v + epsilon, anatomy, definition) - _body_relief(x, v - epsilon, anatomy, definition)) / (epsilon * 2)
			var normal := Vector3(-dx, -dy * 0.4, 1.0).normalized()
			var light := clampf(1.0 + (normal.dot(Vector3(-0.45, -0.55, 0.7).normalized()) - 0.7) * 0.38, 0.78, 1.15)
			pts.append(Vector2(cx + x * w * shape, y))
			var chest_band := exp(-pow((v - 0.25) / 0.25, 2))
			var sample_x := x / lerpf(1.0, anatomy.chest, chest_band)
			var sample_y: float = v + (anatomy.torso - 1.0) * 0.14 * sin(v * PI)
			uv.append(_surface_uv(0, sample_x * 0.5 + 0.5, sample_y))
			tint.append(Color(base.r * 1.25 * light, base.g * 1.25 * light, base.b * 1.25 * light))
	var triangles := PackedInt32Array()
	for row in 48:
		for column in columns:
			var a0 := row * (columns + 1) + column
			triangles.append_array([a0, a0 + 1, a0 + columns + 1, a0 + 1, a0 + columns + 2, a0 + columns + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, pts, tint, uv, PackedInt32Array(), PackedFloat32Array(), BODY_TEXTURE.get_rid())
	# Em corpos com mais gordura a transição de luz no abdômen é contínua.
	var softness := smoothstep(0.17, 0.43, bf) * (1.0 - 0.3 * mus)
	if softness > 0.01:
		var center := Vector2(cx, lerpf(clavicle, waistband, 0.72))
		_soft(center, _row_w(rows, center.y), (waistband - clavicle) * 0.4, Color(base, 0.8 * softness))


static func _row_w(rows: Array, y: float) -> float:
	if y <= float(rows[0][0]):
		return rows[0][1]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		if y <= float(b[0]):
			var t := (y - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
			t = t * t * (3.0 - 2.0 * t)
			return lerpf(float(a[1]), float(b[1]), t)
	return rows[rows.size() - 1][1]


## Shorts de luta: cós, faixa lateral na cor de destaque e a abertura nas coxas.
func _shorts(cx: float, y0: float, y_crotch: float, y1: float, hip_w: float, leg_x: float, thigh: float, U: float) -> void:
	var cols := 10
	for sx: float in [-1.0, 1.0]:
		var pts: Array = []
		var n := 8
		for i in n + 1:
			var t := float(i) / n
			var y := lerpf(y0, y1, t)
			var outer := hip_w * 1.04 + U * 0.06 * t
			var inner := maxf(U * 0.065, leg_x - thigh * 0.92) * smoothstep(y_crotch - U * 0.1, y1, y)
			var row: Array = []
			for k in cols / 2 + 1:
				var u := float(k) / (cols / 2)
				var x := lerpf(inner, outer, u)
				var xn := sx * x / (hip_w * 1.1)
				var wrinkle := sin(13.0*u + 8.0*t) * exp(-pow((u - (0.24 + t*0.44)) / 0.24, 2))
				var fabric := _lit(shorts, xn, t*0.6).lightened(0.035 + 0.03 * wrinkle)
				fabric = fabric.darkened(0.22 * (1.0 - u) * t + 0.10 * (1.0 - wrinkle))
				var hem := U * t*t*t * (0.13 * sin(u*PI) - 0.15 * smoothstep(0.78, 1.0, u))
				row.append([Vector2(cx + sx * x, y + hem), fabric])
			if sx < 0.0:
				row.reverse()
			pts.append(row)
		_grid(pts)
		# Faixa lateral
		draw_line(Vector2(cx + sx * hip_w * 0.98, y0 + U * 0.1), Vector2(cx + sx * (hip_w * 1.04 + U * 0.05), y1), Color(trim, 0.9), maxf(1.5, U * 0.07), true)
	# Cós
	var band := PackedVector2Array([Vector2(cx - hip_w * 1.03, y0), Vector2(cx + hip_w * 1.03, y0), Vector2(cx + hip_w * 1.03, y0 + U * 0.13), Vector2(cx - hip_w * 1.03, y0 + U * 0.13)])
	draw_polygon(band, PackedColorArray([_lit(trim, -0.9, 0.0), _lit(trim, 0.9, 0.0), _lit(trim, 0.9, 0.1), _lit(trim, -0.9, 0.1)]))
	# Dobra entre as pernas
	draw_line(Vector2(cx, y_crotch - U * 0.25), Vector2(cx, y1 - U * 0.1), Color(shorts.darkened(0.6), 0.5), maxf(1.0, U * 0.03), true)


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


## Shorts justos das lutadoras: acompanham o quadril e descem até o alto da coxa.
func _shorts_fem(cx: float, rows: Array, y0: float, y_crotch: float, y1: float, leg_cl: Array, leg_wd: Array, U: float) -> void:
	# Pernas do shorts: a mesma coxa, um pouco mais larga, só até a barra
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var cl: PackedVector2Array = leg_cl[k]
		var wd: PackedFloat32Array = leg_wd[k]
		var t := clampf((y1 - cl[0].y) / maxf(1.0, cl[1].y - cl[0].y), 0.0, 1.0)
		var end := cl[0].lerp(cl[1], t)
		var w_end := lerpf(wd[0], wd[1], t) * 1.03
		_limb(PackedVector2Array([cl[0], end]), PackedFloat32Array([wd[0] * 1.03, w_end]), 0.0, 0.0, shorts, sx, -1)
		# Barra na cor de destaque
		draw_line(end + Vector2(-w_end, 0), end + Vector2(w_end, 0), Color(trim, 0.9), maxf(1.5, U * 0.05), true)
	# Quadril
	var cols := 10
	var pts: Array = []
	var n := 8
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(y0, y_crotch, t)
		var w := _row_w(rows, y) * 1.02
		var row: Array = []
		for k in cols + 1:
			var u := lerpf(-1.0, 1.0, float(k) / cols)
			row.append([Vector2(cx + u * w, y), _lit(shorts, u * 0.85, t * 0.5)])
		pts.append(row)
	_grid(pts)
	# Cós e listra lateral
	var w0 := _row_w(rows, y0) * 1.03
	var w1 := _row_w(rows, y0 + U * 0.12) * 1.03
	var band := PackedVector2Array([Vector2(cx - w0, y0), Vector2(cx + w0, y0), Vector2(cx + w1, y0 + U * 0.12), Vector2(cx - w1, y0 + U * 0.12)])
	draw_polygon(band, PackedColorArray([_lit(trim, -0.9, 0.0), _lit(trim, 0.9, 0.0), _lit(trim, 0.9, 0.1), _lit(trim, -0.9, 0.1)]))
	for sx: float in [-1.0, 1.0]:
		var side := PackedVector2Array()
		for i in 7:
			var y := lerpf(y0 + U * 0.12, y_crotch, float(i) / 6.0)
			side.append(Vector2(cx + sx * _row_w(rows, y) * 0.93, y))
		draw_polyline(side, Color(trim, 0.85), maxf(1.5, U * 0.06), true)
	# Dobras: o meio e o encontro da coxa com o quadril
	draw_line(Vector2(cx, y_crotch - U * 0.22), Vector2(cx, y_crotch + U * 0.06), Color(shorts.darkened(0.6), 0.5), maxf(1.0, U * 0.03), true)
	for sx: float in [-1.0, 1.0]:
		var hw := _row_w(rows, y_crotch)
		draw_line(Vector2(cx + sx * hw * 0.08, y_crotch + U * 0.04), Vector2(cx + sx * hw * 0.62, y_crotch - U * 0.26), Color(shorts.darkened(0.55), 0.32), maxf(1.0, U * 0.025), true)


## Top esportivo das lutadoras: decote redondo, alças, cava e o volume do busto na luz de cima.
func _top_fem(cx: float, rows: Array, ys: float, y_chest: float, nw: float, U: float, bust: float) -> void:
	var col := shorts.darkened(0.15)
	if col.get_luminance() < 0.07:
		col = col.lightened(0.08)
	var y_neck := y_chest - U * (0.13 - 0.07 * bust)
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
			row.append([Vector2(cx + u * w, y), c])
		pts.append(row)
	# Alças por baixo da malha do top
	for sx: float in [-1.0, 1.0]:
		var w_s := _row_w(rows, y_strap)
		var a0 := Vector2(cx + sx * w_s * 0.46, y_strap + U * 0.03)
		var a1 := Vector2(cx + sx * w_s * 0.64, y_strap + U * 0.03)
		var b0 := Vector2(cx + sx * (nw + U * 0.12), ys + U * 0.03)
		var b1 := Vector2(cx + sx * (nw + U * 0.25), ys + U * 0.07)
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
	draw_polyline(hem, Color(trim, 0.92), maxf(1.5, U * 0.06), true)
	draw_polyline(edge, Color(col.lightened(0.22), 0.7), maxf(1.0, U * 0.022), true)


## Luva de MMA: punho fechado e a faixa do velcro na cor de destaque.
func _glove(c: Vector2, U: float, sx: float) -> void:
	_blob(c, U * 0.25, U * 0.3, glove, 1.0)
	var band := c + Vector2(0, -U * 0.26)
	draw_line(band + Vector2(-U * 0.2, 0), band + Vector2(U * 0.2, 0), trim, maxf(1.5, U * 0.1), true)
	# Dedos de fora (luva aberta): a pele aparece embaixo do punho
	_blob(c + Vector2(0, U * 0.2), U * 0.17, U * 0.07, _skin.darkened(0.1), 0.6)
	_blob(c + Vector2(0, -U * 0.02), U * 0.2, U * 0.2, glove, 1.0)
	draw_arc(c, U * 0.2, PI * 0.1 if sx > 0 else PI * 0.6, PI * 0.4 if sx > 0 else PI * 0.9, 6, Color(1, 1, 1, 0.12), maxf(1.0, U * 0.03), true)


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


## Tatuagens (`body_tat`): 1 ombro; 2 os dois ombros e escrita no peito; 3 manga fechada num braço.
func _tattoos(cx: float, sw: float, ys: float, y_chest: float, arm_w: float, chin: float, U: float) -> void:
	var n := int(_f.get("body_tat", 0))
	if n <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([face_seed, "tatuagem"])
	var dark := clampf(float(_f["skin_i"]) / 9.0, 0.0, 1.0)
	var ink := Color(0.1, 0.12, 0.17, lerpf(0.6, 0.4, dark))
	var lw := maxf(1.0, U * 0.03)
	var first := -1.0 if rng.randf() < 0.5 else 1.0
	var sides: Array = [first] if n == 1 else [first, -first]
	for sx: float in sides:
		var c := Vector2(cx + sx * (sw - arm_w * 0.5), ys + U * 0.45)
		var r := arm_w * 0.85
		for k in 5:
			var a := -PI * 0.5 + (k - 2) * 0.5
			var p0 := c + Vector2(cos(a), sin(a)) * r * 0.35
			var p1 := c + Vector2(cos(a + sx * 0.55), sin(a + sx * 0.55)) * r * 1.2
			var p2 := c + Vector2(cos(a + sx * 0.15), sin(a + sx * 0.15)) * r * 0.9
			draw_colored_polygon(PackedVector2Array([p0, p1, p2]), ink)
	if n >= 2:
		var sx2 := -first
		var y0 := y_chest - U * 0.48
		for k in 2:
			var x0 := cx + sx2 * U * 0.16
			var pts := PackedVector2Array()
			var letters := rng.randi_range(5, 8)
			for i in letters * 6 + 1:
				var t := float(i) / 6.0
				var x := x0 + sx2 * t * U * 0.07
				var loop := sin(t * TAU) * U * 0.03
				pts.append(Vector2(x + cos(t * TAU) * U * 0.015 * sx2, y0 + k * U * 0.12 - loop))
			draw_polyline(pts, Color(ink, ink.a * 0.85), maxf(1.0, lw * 0.6), true)
	if n >= 3:
		var sh := Vector2(cx + first * (sw - arm_w * 0.4), ys + U * 0.5)
		for k in 10:
			var y := sh.y + U * 0.15 * k
			draw_line(Vector2(sh.x - arm_w * 0.7 + first * U * 0.02 * k, y), Vector2(sh.x + arm_w * 0.7 + first * U * 0.02 * k, y + U * 0.05), Color(ink, ink.a * 0.7), lw * 1.3, true)
			_soft(Vector2(sh.x + first * U * 0.02 * k + rng.randf_range(-0.4, 0.4) * arm_w, y + U * 0.07), arm_w * 0.35, U * 0.05, Color(ink, ink.a * 0.6))


## Talão, peito do pé e dedos apoiados. O mesmo tamanho individual acompanha o rig.
func _foot(p: Vector2, u: float, sx: float) -> void:
	_soft(p + Vector2(sx * u * 0.08, u * 0.08), u * 0.28, u * 0.06, Color(0, 0, 0, 0.55))
	_blob(p + Vector2(0, -u * 0.12), u * 0.125, u * 0.23, _skin, 0.68)
	_blob(p + Vector2(sx * u * 0.08, 0), u * 0.23, u * 0.115, _skin, 0.9)
	for i in 5:
		var t := float(i) / 4.0
		var toe := p + Vector2(sx * lerpf(-0.1, 0.24, t) * u, u * (0.06 - t * 0.035))
		_blob(toe, u * lerpf(0.064, 0.039, t), u * lerpf(0.08, 0.045, t), _skin, 0.92)


## Tecido com folga, mangas separadas e pregas nas articulações.
func _clothes(cx: float, rows: Array, ys: float, hip: float, ankle: float, sw: float, arm_w: float, legs: Array, widths: Array, u: float) -> void:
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
	_grid(points)
	for sx: float in [-1.0, 1.0]:
		if mode != 2:
			var shoulder := Vector2(cx + sx * (sw - arm_w * 0.35), ys + u * 0.28)
			var elbow := Vector2(cx + sx * (sw + u * 0.08), ys + u * 1.7)
			var wrist := Vector2(cx + sx * (sw + u * 0.14), ys + u * 2.64)
			var long_sleeve := mode in [3, 4, 5]
			var centers := PackedVector2Array([shoulder, elbow if long_sleeve else shoulder.lerp(elbow, 0.42), wrist if long_sleeve else shoulder.lerp(elbow, 0.45)])
			var sizes := PackedFloat32Array([arm_w * 1.15, arm_w * (0.98 if long_sleeve else 1.1), arm_w * (0.72 if long_sleeve else 1.1)])
			_limb(centers, sizes, arm_w * 1.12, shoulder.y + u * 0.3, col, sx, -1)
		if mode in [5, 6]:
			var n := 0 if sx < 0 else 1
			var leg: PackedVector2Array = legs[n]
			var wd: PackedFloat32Array = widths[n].duplicate()
			for k in wd.size():
				wd[k] = maxf(wd[k] * 1.08, u * 0.17)
			_limb(leg, wd, u * 0.31, ankle - u * 0.9, col.darkened(0.2), sx, -1)
			var foot: Vector2 = leg[-1] + Vector2(sx * u * 0.08, u * 0.15)
			_blob(foot, u * 0.25, u * 0.12, col.lightened(0.1), 0.85)
			draw_line(foot + Vector2(-u * 0.23, u * 0.09), foot + Vector2(u * 0.23, u * 0.09), Color("d1d0c9"), u * 0.05, true)
	if mode in [4, 5]:
		draw_line(Vector2(cx, ys + u * 0.48), Vector2(cx, hip + u * 0.18), col.lightened(0.3), maxf(0.7, u * 0.018), true)
		if mode == 4:
			draw_arc(Vector2(cx, ys + u * 0.12), u * 0.52, 0.12, PI - 0.12, 20, col.lightened(0.12), u * 0.16, true)


func _body_relief(x: float, y: float, anatomy: Dictionary, definition: float) -> float:
	var pectoral: float = 0.08 * anatomy.upper * exp(-pow((absf(x) - 0.42) / (0.3 * anatomy.chest), 2) - pow((y - 0.26) / 0.15, 2))
	var abdominal := 0.0
	for row in 3:
		abdominal += 0.022 * exp(-pow((absf(x) - 0.19) / 0.14, 2) - pow((y - 0.49 - row * 0.13) / 0.06, 2))
	var oblique := 0.028 * exp(-pow((absf(x) - 0.68 + y * 0.16) / 0.12, 2) - pow((y - 0.63) / 0.27, 2))
	var belly: float = 0.12 * float(_f.get("body_fat", 0.16)) * anatomy.abdomen * exp(-pow(x / 0.66, 2) - pow((y - 0.75) / 0.3, 2))
	return (pectoral + abdominal + oblique) * definition + belly
