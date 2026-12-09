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
var reach_cm: int = 0
## Altura que ocupa o quadro inteiro (a mesma nos dois lados de uma comparação).
var ref_cm: int = 200
var shorts: Color = Color("#16161A")
var trim: Color = Color("#C8102E")
var glove: Color = Color("#141416")
var kit_cut := 0
var kit_stripe := true
var kit_band := false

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
var _key := 0


func set_fighter(w: GameWorld, f: Fighter) -> void:
	face_seed = f.face_seed
	eth = f.eth
	age = w.age_of(f)
	look = f.look
	height_cm = f.height_cm
	reach_cm = f.reach_cm
	var kit := Wardrobe.fight_kit(w,f)
	shorts = kit.color
	trim = kit.trim
	kit_cut = kit.cut
	kit_stripe = kit.stripe
	kit_band = kit.band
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
	# Curvas das lutadoras (FaceGen._apply_glam): busto, cintura (0 fina) e quadril, de 0 a 1.
	var bust: float = float(f.get("bust", 0.5))
	var waist_k: float = float(f.get("waist", 0.4))
	var hips_k: float = float(f.get("hips", 0.5))
	# Escala física: de 7 a 7,5 cabeças, sem alongar um segmento isolado.
	var fig_h := size.y * 0.97 * clampf(float(height_cm) / float(maxi(ref_cm, 140)), 0.5, 1.0)
	var skeleton := AthleteAnatomy.measure(f,height_cm,reach_cm)
	var volumes: Dictionary = skeleton.volumes
	var U := fig_h / float(skeleton.heads)
	var anatomy: Dictionary = f["anatomy"]
	var feet := size.y * 0.985
	var top := feet - fig_h
	var cx := size.x * 0.5
	var fh_px := U / (2.02 + float(f.get("chin_len",0.0)))
	var s := fh_px / (float(f["fh"]) * PortraitView.HEAD_SCALE * float(f.get("head_k", 1.0)))
	var fw_px := float(f["fw"]) * s * PortraitView.HEAD_SCALE * PortraitView.HEAD_W * float(f.get("head_k", 1.0))
	var hc := Vector2(cx, top + fh_px * 1.02)
	var chin := top + U
	var nw := U*float(volumes.neck)
	# Um único esqueleto, em cabeças. A pose frontal projeta a abertura dos quadris.
	var arm_w := U*float(skeleton.arm_radius)
	var sw := U*float(skeleton.socket_span)*0.5+arm_w*0.16
	var ys := top+U*(float(skeleton.shoulder_y)-0.34)
	var y_chest := top+U*float(skeleton.chest)
	var y_waist := top+U*float(skeleton.waist)
	var y_hip := top+U*(float(skeleton.hip)-0.08)
	var y_crotch := top+U*float(skeleton.crotch)
	var y_knee := top+U*float(skeleton.knee)
	var y_ankle := top+U*float(skeleton.ankle)
	var y_short := lerpf(y_crotch,y_knee,0.52)
	# A escolha manual de comprimento continua disponível; o padrão esportivo é meia coxa.
	if look.has("kit_cut"):
		y_short = lerpf(y_crotch,y_knee,[0.52,0.38,0.28][clampi(int(look.kit_cut),0,2)])
	var chest_w := U*float(volumes.chest)
	var waist_w := U*float(volumes.waist)
	var hip_w := U*float(volumes.hips)
	# Encaixe do braço no ombro (metade da distância entre os dois).
	var socket := float(skeleton.socket_span)*U*0.5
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
	var leg_x := hip_w*0.48
	var stance_x := U*float(skeleton.shoulder_span)*0.40
	if fem:
		leg_x = hip_w*0.5
		stance_x = maxf(leg_x*1.05, U*float(skeleton.shoulder_span)*0.3)
	var thigh := U*float(volumes.thigh)
	if fem:
		# A coxa continua a linha do quadril (o ponto mais largo delas fica na altura da virilha).
		thigh = maxf(thigh*1.04, hip_w*0.98-leg_x)
	# Pernas (atrás dos shorts).
	var leg_cl: Array = []
	var leg_wd: Array = []
	for sx: float in [-1.0, 1.0]:
		var cl := PackedVector2Array([Vector2(cx+sx*leg_x,y_crotch-U*0.3),
			Vector2(cx+sx*lerpf(leg_x,stance_x,0.38),lerpf(y_crotch,y_knee,0.40)),
			Vector2(cx+sx*(stance_x-U*0.04),y_knee),Vector2(cx+sx*stance_x,y_ankle)])
		var wd := PackedFloat32Array([thigh,thigh*0.90,U*(0.17+0.035*mus+0.03*bf),U*0.115])
		if fem:
			# Coxa cheia no alto, joelhos mais juntos e tornozelo fino
			cl = PackedVector2Array([Vector2(cx+sx*leg_x,y_crotch-U*0.3),
				Vector2(cx+sx*leg_x*1.0,lerpf(y_crotch,y_knee,0.40)),
				Vector2(cx+sx*lerpf(leg_x,stance_x,0.35),y_knee),Vector2(cx+sx*stance_x,y_ankle)])
			wd = PackedFloat32Array([thigh,thigh*0.8,U*(0.15+0.03*mus+0.03*bf),U*0.098])
		leg_cl.append(cl)
		leg_wd.append(wd)
		_limb(cl, wd, U * float(volumes.calf) * (0.9 if fem else 1.0), y_knee + U * 0.5, _skin, sx, 5)
		# Pé
		var ft := Vector2(cx + sx * stance_x, feet - U * 0.08)
		if Wardrobe.outfit(look) not in [5,6]:
			_foot(ft, U * anatomy.feet * (0.88 if fem else 1.0), sx)
	# Braços (atrás do tronco: o ombro do tronco cobre o encontro)
	var arm_joints: Array = []
	for sx: float in [-1.0, 1.0]:
		var sh := Vector2(cx+sx*socket,top+U*float(skeleton.shoulder_y)+(U*0.03 if fem else 0.0))
		var arm_angle := deg_to_rad(9.0+bf*8.0)
		var el := sh+Vector2(sx*sin(arm_angle),cos(arm_angle))*float(skeleton.upper_arm)*U
		var wr := el+Vector2(sx*sin(arm_angle*0.45),cos(arm_angle*0.45))*float(skeleton.forearm)*U
		arm_joints.append(PackedVector2Array([sh, el, wr]))
		var cl2 := PackedVector2Array([sh + Vector2(-sx * arm_w * 0.5, 0), sh + Vector2(-sx * arm_w * 0.1, U * 0.18), sh + (el - sh) * 0.44, el, el.lerp(wr, 0.37), wr])
		var wd2 := PackedFloat32Array([arm_w * 0.05, arm_w, arm_w * 0.94, arm_w * 0.63, arm_w * 0.72, arm_w * 0.40])
		_limb(cl2, wd2, arm_w * 1.08, (sh.y + el.y) * 0.5, _skin, sx, 4)
		_glove(wr + Vector2(sx * U * 0.02, U * 0.22), U * anatomy.hands, sx)
	# Tronco
	var col_t := _skin
	var rows := [
		[chin - U * 0.25, nw], [ys - U * 0.01, nw * 1.05], [ys + U * 0.13, lerpf(nw, sw, 0.46)], [ys + U * 0.28, sw * 0.83], [ys + U * 0.48, sw * 0.99],
		[ys + U * 0.7, sw * 0.94], [y_chest, chest_w], [lerpf(y_chest,y_waist,0.5), lerpf(chest_w, waist_w, 0.55)], [y_waist, waist_w], [y_hip, hip_w], [y_crotch, hip_w * 1.02]]
	if fem:
		# Trapézio baixo e em rampa até um ombro redondo (sem a "ombreira" quadrada), costelas
		# afinando até a cintura e o quadril abrindo logo abaixo dela.
		rows = [
			[chin - U * 0.25, nw], [ys - U * 0.02, nw * 1.04], [ys + U * 0.1, lerpf(nw, sw, 0.36)], [ys + U * 0.23, sw * 0.8], [ys + U * 0.42, sw * 0.98],
			[ys + U * 0.64, sw * 0.93], [y_chest, chest_w], [lerpf(y_chest,y_waist,0.5), lerpf(chest_w, waist_w, 0.62)], [y_waist, waist_w],
			[lerpf(y_waist,y_hip,0.55), lerpf(waist_w, hip_w, 0.8)], [y_hip, hip_w], [y_crotch, hip_w * 0.97]]
	_torso(cx, rows, col_t, mus, bf, fem)
	_tattoos(cx, sw, ys, y_chest, arm_w, chin, U)
	if fem:
		# Shorts justos de luta (acompanham o quadril), um pouco mais curtos que os deles.
		if Wardrobe.outfit(look) not in [5,6]:
			var hem := y_short if look.has("kit_cut") else lerpf(y_crotch, y_knee, 0.4)
			_shorts_fem(cx, rows, y_waist+U*0.06, y_crotch, hem, leg_cl, leg_wd, U)
		_top_fem(cx, rows, ys, y_chest, nw, U, bust)
	else:
		if Wardrobe.outfit(look) not in [5,6]:
			_shorts(cx, y_waist+U*0.10, y_crotch, y_short, hip_w, leg_x, thigh, U)
	_clothes(cx, rows, ys, y_hip, y_ankle, arm_w, arm_joints, leg_cl, leg_wd, U)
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
	var colors := PackedColorArray()
	var rows_x: Array = []
	var rows_w: Array = []
	for i in cl.size():
		rows_x.append([cl[i].y,cl[i].x])
		rows_w.append([cl[i].y,wd[i]])
	var y0 := cl[0].y
	var y1 := cl[-1].y
	var rows := 36
	var columns := 10
	var mus := float(_f.get("muscle",0.6))
	# Tecido (tile < 0: shorts e mangas) não ganha o volume de músculo nas bordas.
	var definition := 0.0 if tile < 0 else clampf(mus*(1.1-float(_f.get("body_fat",0.15))),0.15,1.0)
	for i in rows+1:
		var t := float(i)/rows
		var y := lerpf(y0,y1,t)
		var c := Vector2(_row_w(rows_x,y),y)
		var width := _row_w(rows_w,y)
		width = maxf(width,lerpf(width,bulge,exp(-pow((y-bulge_y)/((y1-y0)*0.15),2.0))))
		var outer := (0.16 if tile==4 else 0.15)*exp(-pow((t-(0.13 if tile==4 else 0.66))/0.13,2.0))
		var inner := (0.1 if tile==4 else 0.12)*exp(-pow((t-(0.34 if tile==4 else 0.45))/0.15,2.0))
		for k in columns+1:
			var across := lerpf(-1.0,1.0,float(k)/columns)
			var radius := width*(1.0+definition*lerpf(inner,outer,(across*sx+1.0)*0.5))
			points.append(c+Vector2(across*radius,0))
			var eps := 0.015
			var dx := (_limb_relief(across+eps,t,tile,sx)-_limb_relief(across-eps,t,tile,sx))/(2*eps)
			var dy := (_limb_relief(across,t+eps,tile,sx)-_limb_relief(across,t-eps,tile,sx))/(2*eps)
			var cap := -0.75 * exp(-pow(t/0.10,2))
			var normal := Vector3(across*0.78-dx*definition,-0.12+cap-dy*0.3*definition,sqrt(maxf(0.09,1-across*across*0.82))).normalized()
			colors.append(_lit(base,across,t*0.4) if tile<0 else _skin_light(base,normal))
	var triangles := PackedInt32Array()
	for row in rows:
		for column in columns:
			var first := row*(columns+1)+column
			triangles.append_array([first,first+1,first+columns+1,first+1,first+columns+2,first+columns+1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,points,colors)


## Mesma luz para tronco e membros. Os volumes mudam a normal, não a cor da pele.
func _skin_light(base: Color, normal: Vector3) -> Color:
	var key := PortraitView.LIGHT.normalized()
	var diffuse := clampf((normal.dot(key)+0.18)/1.18,0.0,1.0)
	var fill := maxf(0.0,normal.dot(Vector3(0.75,-0.1,0.65).normalized()))
	return PortraitView._shade(base,0.39+0.62*diffuse+0.075*fill)


func _limb_relief(x: float, y: float, tile: int, side: float) -> float:
	if tile==4:
		var deltoid := 0.17*exp(-pow((x-side*0.15)/0.72,2)-pow((y-0.13)/0.12,2))
		var biceps := 0.16*exp(-pow((x+side*0.18)/0.52,2)-pow((y-0.34)/0.17,2))
		var forearm := 0.11*exp(-pow((x-side*(0.12-y*0.1))/0.48,2)-pow((y-0.72)/0.16,2))
		return deltoid+biceps+forearm
	var quad := 0.13*exp(-pow((x-side*0.15)/0.52,2)-pow((y-0.23)/0.22,2))
	var inner := 0.07*exp(-pow((x+side*0.46)/0.3,2)-pow((y-0.43)/0.1,2))
	var patella := 0.035*exp(-pow(x/0.48,2)-pow((y-0.52)/0.06,2))
	var shin := 0.05*exp(-pow((x+side*0.1)/0.2,2)-pow((y-0.78)/0.22,2))
	return quad+inner+patella+shin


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
	var tint := PackedColorArray()
	var y0 := float(rows[0][0])
	var y1 := float(rows[-1][0])
	var clavicle := float(rows[2][0])
	var waistband := lerpf(float(rows[8][0]), y1, 0.48 if fem else 0.18)
	var definition := clampf(mus * (1.15 - 2.1 * bf), 0.05, 0.95)
	var anatomy: Dictionary = _f["anatomy"]
	# Superfície bidimensional, em vez de esticar a mesma faixa entre duas bordas.
	# Peitoral, oblíquos e abdômen deformam também o interior e suas normais.
	var columns := 32
	for i in 65:
		var y := lerpf(y0, y1, float(i) / 64.0)
		var w := _row_w(rows, y)
		var v := inverse_lerp(clavicle, waistband, y)
		var shape := 1.0 + definition * 0.05 * exp(-pow((v - 0.30) / 0.17, 2))
		for k in columns + 1:
			var x := lerpf(-1.0, 1.0, float(k) / columns)
			var epsilon := 0.025
			var dx := (_body_relief(x + epsilon, v, anatomy, definition) - _body_relief(x - epsilon, v, anatomy, definition)) / (epsilon * 2)
			var dy := (_body_relief(x, v + epsilon, anatomy, definition) - _body_relief(x, v - epsilon, anatomy, definition)) / (epsilon * 2)
			var normal := Vector3(x * 0.82 - dx, -0.12 - dy * 0.68, sqrt(maxf(0.08, 1.0 - x*x*0.76))).normalized()
			pts.append(Vector2(cx + x * w * shape, y))
			var color := _skin_light(base, normal)
			# O deltoide está sob esta borda: transição de pele, sem costura de dois cilindros.
			var shoulder_blend := smoothstep(float(rows[3][0]),float(rows[4][0]),y)*(1.0-smoothstep(float(rows[6][0]),float(rows[7][0]),y))
			normal.x *= 1.0-shoulder_blend*0.5
			color = _skin_light(base,normal.normalized())
			tint.append(color)
	var triangles := PackedInt32Array()
	for row in 64:
		for column in columns:
			var a0 := row * (columns + 1) + column
			triangles.append_array([a0, a0 + 1, a0 + columns + 1, a0 + 1, a0 + columns + 2, a0 + columns + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, pts, tint)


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


## Shorts de luta: cós, faixa lateral na cor de destaque e a abertura nas coxas.
func _shorts(cx: float, y0: float, y_crotch: float, y1: float, hip_w: float, leg_x: float, thigh: float, U: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var pts: Array = []
		var n := 8
		for i in n + 1:
			var t := float(i) / n
			var y := lerpf(y0, y1, t)
			var outer := hip_w * (1.04-0.05*t) + U * 0.07 * sin(PI*t)
			var inner := maxf(U * 0.065, leg_x - thigh * 0.92) * smoothstep(y_crotch - U * 0.1, y1, y)
			var row: Array = []
			# Colunas extras na borda do painel lateral: a faixa tem beirada, não um degradê.
			for u: float in [0.0, 0.2, 0.4, 0.6, 0.77, 0.79, 0.9, 1.0]:
				var x := lerpf(inner, outer, u)
				var xn := sx * x / (hip_w * 1.1)
				var wrinkle := sin(13.0*u + 8.0*t) * exp(-pow((u - (0.24 + t*0.44)) / 0.24, 2))
				var panel := shorts.lerp(trim,0.8) if kit_stripe and u>0.78 else shorts
				var fabric := _lit(panel, xn, t*0.6).lightened(0.025 + 0.045 * wrinkle)
				fabric = fabric.darkened(0.22 * (1.0 - u) * t + 0.10 * (1.0 - wrinkle))
				var hem := U * t*t*t * (0.13 * sin(u*PI) - 0.15 * smoothstep(0.78, 1.0, u))
				row.append([Vector2(cx + sx * x, y + hem), fabric])
			if sx < 0.0:
				row.reverse()
			pts.append(row)
		_grid(pts)
		# Faixa lateral
		draw_line(Vector2(cx + sx * hip_w * 0.99, y1 - U * 0.20), Vector2(cx + sx * hip_w * 0.94, y1 - U * 0.03), Color(shorts.lightened(0.22),0.75), maxf(0.6,U*0.018), true)
	# Cós
	var band := PackedVector2Array([Vector2(cx - hip_w * 1.03, y0), Vector2(cx + hip_w * 1.03, y0), Vector2(cx + hip_w * 1.03, y0 + U * 0.13), Vector2(cx - hip_w * 1.03, y0 + U * 0.13)])
	var bc := trim if kit_band else shorts.lightened(0.09)
	draw_polygon(band, PackedColorArray([_lit(bc, -0.9, 0.0), _lit(bc, 0.9, 0.0), _lit(bc.darkened(0.08), 0.9, 0.1), _lit(bc.darkened(0.08), -0.9, 0.1)]))
	# Fecho e duas costuras do cós.
	draw_line(Vector2(cx-U*0.12,y0+U*0.035),Vector2(cx+U*0.12,y0+U*0.035),shorts if kit_band else trim,maxf(0.7,U*0.025),true)
	draw_line(Vector2(cx,y0+U*0.04),Vector2(cx,y0+U*0.13),shorts.lightened(0.35),maxf(0.6,U*0.02),true)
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
		draw_line(end + Vector2(-w_end, 0), end + Vector2(w_end, 0), Color(trim, 0.6), maxf(0.7, U * 0.025), true)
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
	var bc := trim if kit_band else shorts.lightened(0.09)
	draw_polygon(band, PackedColorArray([_lit(bc, -0.9, 0.0), _lit(bc, 0.9, 0.0), _lit(bc.darkened(0.08), 0.9, 0.1), _lit(bc.darkened(0.08), -0.9, 0.1)]))
	for sx: float in [-1.0, 1.0]:
		var side := PackedVector2Array()
		for i in 7:
			var y := lerpf(y0 + U * 0.12, y_crotch, float(i) / 6.0)
			side.append(Vector2(cx + sx * _row_w(rows, y) * 0.93, y))
		if kit_stripe:
			draw_polyline(side, Color(trim, 0.85), maxf(0.9, U * 0.06), true)
	# Dobras: o meio e o encontro da coxa com o quadril
	draw_line(Vector2(cx, y_crotch - U * 0.22), Vector2(cx, y_crotch + U * 0.06), Color(shorts.darkened(0.6), 0.5), maxf(1.0, U * 0.03), true)
	for sx: float in [-1.0, 1.0]:
		var hw := _row_w(rows, y_crotch)
		draw_line(Vector2(cx + sx * hw * 0.08, y_crotch + U * 0.04), Vector2(cx + sx * hw * 0.5, y_crotch - U * 0.16), Color(shorts.darkened(0.55), 0.16), maxf(1.0, U * 0.022), true)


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
	draw_polyline(hem, Color(trim, 0.92), maxf(1.5, U * 0.06), true)
	draw_polyline(edge, Color(col.lightened(0.22), 0.7), maxf(1.0, U * 0.022), true)


## Luva de MMA: punho fechado e a faixa do velcro na cor de destaque.
func _glove(c: Vector2, U: float, sx: float) -> void:
	_blob(c, U * 0.25, U * 0.3, glove, 1.0)
	var band := c + Vector2(0, -U * 0.26)
	draw_line(band + Vector2(-U * 0.2, 0), band + Vector2(U * 0.2, 0), trim.darkened(0.12), maxf(1.2, U * 0.075), true)
	# Dedos de fora (luva aberta): a pele aparece embaixo do punho
	for finger in 4:
		var x := (float(finger)-1.5)*U*0.078
		_blob(c+Vector2(x,U*(0.21-absf(finger-1.5)*0.012)),U*0.041,U*0.085,_skin,0.6)
	_blob(c+Vector2(-sx*U*0.20,U*0.06),U*0.09,U*0.15,_skin,0.8)
	_blob(c+Vector2(-sx*U*0.20,-U*0.005),U*0.092,U*0.1,glove.lightened(0.04),0.8)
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
	var ink := Color(_skin.darkened(0.68).lerp(Color("293138"),0.3),0.62)
	var first := AthleteInk.side(face_seed)
	var sides: Array = [first] if n==1 else [first,-first]
	for sx: float in sides:
		var center := Vector2(cx+sx*(sw-arm_w*0.18),ys+U*0.65)
		for path: PackedVector2Array in AthleteInk.paths(face_seed,0):
			draw_polyline(AthleteInk.project(path,center,Vector2(arm_w*0.68,U*0.23),sx),ink,maxf(0.55,U*0.016),true)
	if n>=2:
		var center := Vector2(cx-first*sw*0.39,y_chest-U*0.11)
		for path: PackedVector2Array in AthleteInk.paths(face_seed,1):
			draw_polyline(AthleteInk.project(path,center,Vector2(sw*0.22,U*0.19),-first),ink,maxf(0.5,U*0.015),true)
	if n>=3:
		for row in 3:
			var center := Vector2(cx+first*(sw+U*0.04*row),ys+U*(1.03+row*0.27))
			for path: PackedVector2Array in AthleteInk.paths(face_seed,2):
				draw_polyline(AthleteInk.project(path,center,Vector2(arm_w*0.62,U*0.12),first),Color(ink,0.48),maxf(0.5,U*0.014),true)


## Pé descalço visto de frente, como na pesagem: tornozelo, peito do pé descendo na direção de
## quem olha, a fileira de dedos (o dedão do lado de dentro) e a sombra no chão. Levemente aberto
## para fora, sem virar nadadeira. O mesmo tamanho individual acompanha o rig.
func _foot(p: Vector2, u: float, sx: float) -> void:
	var out := sx * u * 0.07
	_soft(p + Vector2(out, u * 0.1), u * 0.34, u * 0.07, Color(0, 0, 0, 0.38))
	# Maléolos e o calcanhar por trás
	_blob(p + Vector2(0, -u * 0.14), u * 0.11, u * 0.16, _skin, 0.7)
	# Peito do pé e o antepé, mais largo
	_blob(p + Vector2(out * 0.5, -u * 0.03), u * 0.15, u * 0.12, _skin, 0.85)
	_blob(p + Vector2(out, u * 0.045), u * 0.185, u * 0.075, _skin, 0.9)
	# Dedos: o dedão para o meio do corpo, os outros diminuindo para fora
	for i in 5:
		var x := out - sx * u * (0.115 - 0.058 * i)
		var r := u * (0.05 if i == 0 else 0.036 - 0.003 * i)
		_blob(p + Vector2(x, u * (0.1 - 0.008 * i)), r, r * 1.1, _skin, 0.6)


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
func _clothes(cx: float, rows: Array, ys: float, hip: float, ankle: float, arm_w: float, arms: Array, legs: Array, widths: Array, u: float) -> void:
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
	var attachment := 0.30 - 0.12 * smoothstep(0.20,0.95,lateral)
	var fan := exp(-pow((y-attachment)/(0.20+0.045*(1.0-lateral)),4))
	var pectoral: float = 0.115*anatomy.upper*fan*(1.0-exp(-pow(lateral/0.14,2)))*(1.0-smoothstep(0.72,1.10,lateral))
	# Caixa torácica sustenta o músculo; evita dois caroços sobre uma chapa plana.
	var ribcage := 0.055*exp(-pow(x/0.86,4)-pow((y-0.38)/0.40,4))
	var abdominal := 0.0
	for row in 3:
		abdominal += 0.065 * exp(-pow((absf(x) - 0.19) / 0.14, 2) - pow((y - 0.49 - row * 0.13) / 0.06, 2))
	var oblique := 0.045 * exp(-pow((absf(x) - 0.68 + y * 0.16) / 0.12, 2) - pow((y - 0.63) / 0.27, 2))
	var belly: float = 0.4 * float(_f.get("body_fat", 0.16)) * anatomy.abdomen * exp(-pow(x / 0.66, 2) - pow((y - 0.75) / 0.3, 2))
	var clavicle := 0.022 * exp(-pow((y - 0.08 - absf(x)*0.055)/0.035,2))
	var sternum := -0.022 * exp(-pow(x/0.09,2)-pow((y-0.3)/0.26,2))
	var navel := -0.018 * exp(-pow(x/0.05,2)-pow((y-0.81)/0.025,2))
	return ribcage + pectoral * (0.38 + definition * 0.72) + (abdominal + oblique + sternum) * definition + belly + clavicle + navel
