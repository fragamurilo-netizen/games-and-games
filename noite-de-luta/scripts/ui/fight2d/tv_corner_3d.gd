extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## O córner no intervalo (4.63), no MMA e no boxe: o atleta no banco de costas para a espuma, o técnico ajoelhado na
## frente, o cutman no rosto com o ferro gelado ou o cotonete e o auxiliar com a água e o gelo. Quando o palco chama o
## médico, é ele quem entra: lanterna no olho, o dedo para seguir e o veredito para o árbitro.
## A tela pode abrir o tratamento (`open`, `tool`, `aim`) e a mão do cutman vai aonde o jogador manda.
const Placa := preload("res://scripts/ui/fight2d/tv_card_3d.gd")
const Tools := preload("res://scripts/ui/fight2d/cutman_tools_3d.gd")
const Touch := preload("res://scripts/ui/fight2d/face_touch.gd")

const TIRED := [0.10, 0.42, 0.0, 0.35, 0.25, 0.0]
const HURTS := [0.55, 0.20, 0.30, 0.65, 0.50, 0.0]
const CAREFUL := [0.05, 0.05, 0.0, 0.40, 0.30, 0.0]
## Segundos do exame: a lanterna, o dedo, o veredito.
const LAMP := 2.3
const FINGER := 4.3

## Lado em cena e há quanto tempo; quantas vezes cada canto já apareceu neste intervalo.
var _who := -1
var _since := 0.0
var _seen := [0, 0]
var _shot := ""
var _round := -1
var _exam := 0.0
var _heads := [Vector3.ZERO, Vector3.ZERO]
## Quem bebe agora: a pose, o boneco, a mão e quanto (o corpo é posto antes das peças).
var _sipping: Array = []
var _faces: Array = [null, null]

## Tratamento na mão do jogador: lado (-1 = ninguém), ferramenta, ponto do rosto e força.
var treat := -1
var tool := ""
## A tela pediu um canto só: a câmera não alterna. -1 segue o intervalo da transmissão.
var only := -1
var aim := Vector2(0.55, 0.45)
var press := 0.0
## Quanto a lente chega no rosto (1 = a distância do cutman) e a fisgada de dor, que passa sozinha.
var lean_in := 1.0
var sting := 0.0
## O estado da ferramenta que a pessoa tem na mão: gelo no metal e sangue no algodão.
var cold := 1.0
var soak := 0.0
var _wince := 0.0
var _relief: Array = [null, null]
var _aim := Vector2(0.55, 0.45)
var _press := 0.0
## 1 = a ferramenta está na mão direita do cutman (esquerda do atleta), 0 = na esquerda.
var _arm := 1.0
var _card: Placa

## Exame com a tela no comando (`doctor_exam.gd`): quem está diante do médico (-1 = o palco decide), se os dois ficaram de
## pé no meio do round, o relógio da cena e a resposta.
var exam_side := -1
var exam_up := false
var exam_clock := 0.0
var exam_stop := false
## Pelos olhos do atleta: para onde ele olha e onde está a lanterna, de -1 a 1 para a direita e para cima dele.
var inside := false
var gaze := Vector2.ZERO
var lamp_at := Vector2.ZERO


## Quanto o técnico de cada lado recuou para dar lugar à cabeça e ao braço do atleta, sem tranco (-1 = ainda não chegou).
var _yield := [-1.0, -1.0]


func _init(view: FightView3D) -> void:
	super(view)
	_card = Placa.new(view)


# --- Tratamento -----------------------------------------------------------------------------

## `near`: pelos olhos do cutman, com a câmera no rosto. Sem isso, o canto inteiro daquele lado, sem trocar para o outro.
func open(side: int, near := true) -> void:
	treat = side if near else -1
	only = side
	_shot = ""


func close() -> void:
	treat = -1
	only = -1
	tool = ""
	press = 0.0
	_shot = ""


## O ponto do rosto debaixo de um ponto da tela (0 a 1 na largura e na altura da vista).
func face_at(screen: Vector2) -> Vector2:
	var side := treat if treat >= 0 else _who
	if side < 0 or _faces[side] == null:
		return Vector2.ZERO
	var look: Look = _faces[side]
	var best := Vector2.ZERO
	var near := INF
	var px := screen * Vector2(v._vp.size)
	for i in 21:
		for j in 21:
			var q := Vector2(i / 10.0 - 1.0, j / 10.0 - 1.0)
			var d := v._cam.unproject_position(relief(side).at(look, q)).distance_squared_to(px)
			if d < near:
				near = d
				best = q
	return best


## O caminho de volta: onde um ponto do rosto aparece, de 0 a 1 na vista. Infinito quando não há rosto em cena.
func on_screen(at: Vector2) -> Vector2:
	var side := treat if treat >= 0 else _who
	if side < 0 or _faces[side] == null:
		return Vector2.INF
	return v._cam.unproject_position(relief(side).at(_faces[side], at)) / Vector2(v._vp.size)


## A pele do rosto de cada um, medida uma vez na malha.
func relief(i: int) -> Touch:
	var body: RefCounted = v._figs[i].body
	if _relief[i] == null or _relief[i].body != body:
		_relief[i] = Touch.new(body)
	return _relief[i]


# --- Exame na mão da tela -------------------------------------------------------------------

func exam_open(side: int, on_feet: bool) -> void:
	exam_side = side
	exam_up = on_feet
	_ending = false
	exam_clock = 0.0
	exam_stop = false
	inside = false
	gaze = Vector2.ZERO
	lamp_at = Vector2.ZERO
	_shot = ""


## Parou: a cena fica no ar e anda sozinha até o palco dar a luta por encerrada, e dali ele assume sem voltar ao começo
## do exame. Liberou: a câmera volta para onde estava.
func exam_close() -> void:
	inside = false
	_ending = exam_stop
	if not _ending:
		exam_side = -1
		_shot = ""


## O médico parou a luta e o encerramento do palco ainda não chegou.
var _ending := false


func _hand_over() -> void:
	var st := v.brain
	if st._medical_side < 0 or st._ended and st._method == "medical":
		_ending = false
		exam_side = -1


## Quanto a cabeça vira de uma ponta à outra da luz, em radianos. Em pé, na tela estreita, a lanterna passa mais perto.
func _sweep() -> Vector2:
	return Vector2(0.30, 0.20) if aspect() < 0.8 else Vector2(0.52, 0.27)


func _sight(c: Dictionary, at: Vector2) -> Vector3:
	var turn_by := at * _sweep()
	var flat: Vector3 = (c.ahead as Vector3) * cos(turn_by.x) + (c.right as Vector3) * sin(turn_by.x)
	return (flat * cos(turn_by.y) + Vector3.UP * sin(turn_by.y)).normalized()


## Os olhos dele, um palmo à frente do crânio, para o próprio rosto não entrar na lente.
func _eye_point(i: int) -> Vector3:
	var u: float = v._figs[i].rig.height_k
	return _heads[i] + (corner(i).ahead as Vector3) * 0.62 * u + Vector3.UP * 0.05 * u


func _lamp_point(i: int) -> Vector3:
	return _eye_point(i) + _sight(corner(i), lamp_at) * 1.75 * float(v._figs[i].rig.height_k)


## Onde a lanterna aparece, de 0 a 1 na vista. Infinito quando ela está atrás da lente.
func lamp_on_screen() -> Vector2:
	if exam_side < 0 or _who < 0:
		return Vector2.INF
	var at := _lamp_point(_who)
	return Vector2.INF if v._cam.is_position_behind(at) else v._cam.unproject_position(at) / Vector2(v._vp.size)


# --- Lugar ----------------------------------------------------------------------------------

func begin() -> void:
	_who = -1
	_seen = [0, 0]
	_shot = ""
	_exam = 0.0
	_yield = [-1.0, -1.0]


## O canto de cada um: a espuma vermelha de um lado, a azul do outro, e o banco a um palmo dela.
func corner(i: int) -> Dictionary:
	var st := v.brain
	var sides := 4 if st.ring else (24 if st._circle else st.cage_sides)
	var half := PI / sides
	var panel := (2 if i == 0 else 0) if st.ring else (3 * sides / 4 if i == 0 else sides / 4)
	var a := 2.0 * half * panel + half
	var out := Vector3(sin(a), 0, cos(a))
	var radius := v._bowl.apothem / cos(half)
	var seat := out * (radius - (2.1 if st.ring else 2.0))
	return {"seat": seat, "ahead": -out, "right": (-out).cross(Vector3.UP), "yaw": Actor.yaw_of(-out)}


## De que lado do atleta o técnico se ajoelha; o cutman fica do outro.
func _hand(i: int) -> float:
	return 1.0 if (v.brain._fgt[i].id / 3) % 2 == 0 else -1.0


func medical() -> bool:
	return exam_side >= 0 or v.brain._medical_side >= 0


## A câmera está com a placa do round.
func on_card() -> bool:
	return treat < 0 and only < 0 and not medical() and v.brain._girl_live and v.brain._girl_cam


## O árbitro parou o round e levou o atleta até o médico: o exame é com os dois em pé.
func standing() -> bool:
	return exam_up if exam_side >= 0 else medical() and not v.brain._between


func focus() -> int:
	var st := v.brain
	if treat >= 0:
		return treat
	if exam_side >= 0:
		return exam_side
	if medical():
		return st._medical_side
	if only >= 0:
		return only
	return st._focus if st._focus in [0, 1] else (0 if st._bt < 4.8 else 1)


# --- Corpos ---------------------------------------------------------------------------------

func play() -> void:
	var st := v.brain
	clock += v._dt
	_since += v._dt
	if _ending:
		_hand_over()
	# No meio do round a parada é curta: o mesmo exame, mais apressado.
	if exam_side >= 0 and not _ending:
		_exam = exam_clock
	else:
		_exam = _exam + v._dt * (1.75 if standing() else 1.0) if medical() else 0.0
	if st._round_now != _round:
		_round = st._round_now
		_seen = [0, 0]
	var on := focus()
	if on != _who:
		_who = on
		_since = 0.0
		_seen[on] += 1
		_shot = ""
	_aim = _aim.lerp(aim, 1.0 - exp(-12.0 * v._dt))
	_press = lerpf(_press, press, 1.0 - exp(-10.0 * v._dt))
	_sipping = []
	sting = maxf(0.0, sting - v._dt * 2.4)
	for i in 2:
		if standing():
			_waits(i)
		else:
			_athlete(i)


## Round parado: quem vai ser examinado fica em pé perto do canto dele; o outro espera do lado de lá, andando no lugar.
func _waits(i: int) -> void:
	var fig: Dictionary = v._figs[i]
	var r: Rig2D = fig.rig
	var c := corner(i)
	var at: Vector3 = c.seat + c.ahead * 1.3 * r.height_k
	var look := idle(fig, at, rad_to_deg(c.yaw), "fala_outro" if i == _who else "fala_calma", clock + i * 2.0, 0.55, 0.10, false)
	var breath := sin(clock * 4.6 + i)
	for n: int in [P.NECK, P.HEAD, P.SH, P.SH + 1, P.EL, P.EL + 1]:
		look.p[n] += Vector3.UP * breath * 0.05 * r.height_k
	look.palms = Vector2(0.42, 0.42)
	if i == _who:
		_follow(look, r, c)
		look.mood = PackedFloat32Array(HURTS)
	else:
		watch(look, _heads[1 - i], 0.9)
		look.mood = PackedFloat32Array(TIRED)
	look.mood[0] = maxf(look.mood[0], 1.0 if fmod(clock + i * 1.7, 3.4) < 0.14 else 0.0)
	wear(fig, look)
	_faces[i] = look
	_heads[i] = look.p[P.HEAD]


## Sentado de costas para a espuma, mãos nas coxas, o peito subindo e descendo no fôlego que sobrou.
func _athlete(i: int) -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[i]
	var r: Rig2D = fig.rig
	var u := r.height_k
	var c := corner(i)
	var k := Take.new("banco_ouve", 0.0, 0.0, 3.1)
	lay(k, r, c.seat, c.yaw, true)
	var list: Array[Take] = [k]
	var look := pose(r, fig.body, list, absf(fposmod(clock * 0.20 + i * 0.7, 2.0) - 1.0) * k.span)
	var air := clampf(float(st._strain[i]), 0.0, 1.0)
	var breath := sin(clock * lerpf(2.3, 5.4, air) + i * 1.3)
	# Recostado na espuma, e cada inspiração levanta o peito e os ombros.
	var right: Vector3 = c.right
	lean(look.p, right, 0.06 - 0.02 * breath)
	for n: int in [P.NECK, P.HEAD, P.SH, P.SH + 1, P.EL, P.EL + 1]:
		look.p[n] += Vector3.UP * breath * lerpf(0.03, 0.09, air) * u
	var ahead: Vector3 = c.ahead
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var knee := look.p[P.KN + s]
		var thigh := look.p[P.HP + s].lerp(knee, 0.72) + Vector3.UP * 0.42 * u + right * z * 0.05
		Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(thigh, 0.75), right * z - Vector3.UP * 0.3 - ahead * 0.3)
	look.palms = Vector2(0.42, 0.42)
	var drink := _drinks(i)
	var coach: Vector3 = c.seat + ahead * 2.3 * u + right * _hand(i) * 2.0 * u + Vector3.UP * 5.1 * u
	var care := treat == i or _cares(i)
	if medical() and i == _who:
		_follow(look, r, c)
	elif care:
		# De cara erguida para o cutman, os olhos para a frente.
		look.eyes = turn(look.eyes, (ahead + Vector3.UP * 0.20 - right * _hand(i) * 0.10).normalized(), 0.95)
		look.crown = (Vector3.UP - ahead * 0.2).normalized()
	else:
		watch(look, coach, 0.85)
	look.mood = PackedFloat32Array(HURTS if care else TIRED)
	if treat == i:
		# Ele olha para quem cuida. Com a mão perto do olho, aperta as pálpebras.
		var near := _press * (1.0 - smoothstep(0.30, 0.62, Vector2(absf(_aim.x) - 0.48, (_aim.y - 0.12) * 0.8).length())) if tool != "agua" else 0.0
		_wince = move_toward(_wince, near, v._dt * 5.0)
		for n in look.mood.size():
			look.mood[n] = lerpf(TIRED[n], HURTS[n], _wince)
	look.mood[1] = clampf(look.mood[1] * (0.65 + 0.5 * breath), 0.0, 1.0)
	look.mood[0] = maxf(look.mood[0], 1.0 if fmod(clock + i * 1.7, 3.4) < 0.14 else 0.0)
	if treat == i and sting > 0.0:
		# A mão pesou: ele fecha os olhos, trinca os dentes e tira o rosto um palmo.
		look.eyes = turn(look.eyes, (look.eyes + right * signf(_aim.x + 0.001) * 0.30 - Vector3.UP * 0.10).normalized(), sting)
		look.mood[0] = maxf(look.mood[0], sting * 0.9)
		look.mood[2] = maxf(look.mood[2], sting * 0.8)
		look.mood[3] = maxf(look.mood[3], sting)
	if drink > 0.0:
		var own := treat != i
		# Na mão dele o queixo quase não sobe; servido pelo cutman, ele entrega a cabeça para trás.
		var back := 0.30 if own else 0.75
		look.eyes = turn(look.eyes, (ahead + Vector3.UP * back).normalized(), drink)
		look.crown = turn(look.crown, (Vector3.UP - ahead * back).normalized(), drink)
		var nape := look.p[P.HEAD] - look.p[P.NECK]
		look.p[P.HEAD] = look.p[P.NECK] + nape.slerp((Vector3.UP * 0.95 - ahead * 0.30 * back / 0.75).normalized() * nape.length(), drink)
		look.mood[1] = lerpf(look.mood[1], 0.35, drink)
		if own:
			_sip(look, r, i, drink)
	wear(fig, look)
	_faces[i] = look
	_heads[i] = look.p[P.HEAD]


## A garrafa na mão do lado livre, o que dá para a câmera: sobe da coxa, encosta na boca e desce.
func _sip(look: Look, r: Rig2D, i: int, k: float) -> void:
	var u := r.height_k
	var s := 0 if _hand(i) < 0.0 else 1
	var z := 1.0 if s == 0 else -1.0
	var right: Vector3 = corner(i).right
	var mouth := look.p[P.HEAD] + (look.eyes * 0.52 - look.crown * 0.27) * u
	var hold := mouth + (look.eyes * 0.34 - Vector3.UP * 0.66 + right * z * 0.14) * u
	Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(hold, k), right * z * 0.9 - Vector3.UP * 0.8)
	look.palms = Vector2(lerpf(0.42, 0.20, k), 0.42) if s == 0 else Vector2(0.42, lerpf(0.42, 0.20, k))
	_sipping = [look, r, s, k]


## A garrafa acompanha a mão já no lugar final.
func _bottle_up() -> void:
	var look: Look = _sipping[0]
	var r: Rig2D = _sipping[1]
	var k: float = _sipping[3]
	var u := r.height_k
	var mouth := look.p[P.HEAD] + (look.eyes * 0.52 - look.crown * 0.27) * u
	var g := grip(look, r, _sipping[2])
	# Na boca ela aponta para os lábios; na coxa fica em pé na mão.
	var axis := Vector3.UP.slerp((mouth - g[0]).normalized(), smoothstep(0.55, 1.0, k))
	var flat := axis.cross(look.eyes).normalized()
	thing("garrafa dele", _bottle).transform = Transform3D(Basis(flat, axis, flat.cross(axis)).scaled(Vector3.ONE * u), g[0] + axis * 0.06 * u)


## Machucado o bastante para o cutman entrar.
func _hurt(i: int) -> bool:
	var r: Rig2D = v._figs[i].rig
	return r.cut > 0.18 or r.swelling > 0.22 or r.bruise > 0.35


func _cares(i: int) -> bool:
	return not medical() and i == _who and _hurt(i) and (_seen[i] % 2 == 1 or _since < 1.9)


## A água na boca: no primeiro corte de quem não precisa de cutman e no segundo de quem precisa.
func _drinks(i: int) -> float:
	if treat == i:
		return _press * 0.8 if tool == "agua" else 0.0
	if medical() or treat >= 0 or i != _who or _cares(i):
		return 0.0
	return smoothstep(0.55, 1.15, _since) * (1.0 - smoothstep(2.75, 3.35, _since))


func cast() -> void:
	var st := v.brain
	put_away()
	if not v._ref_fig.is_empty():
		v._ref_fig.root.visible = false
	# O técnico do intervalo em 2D já vem posado de outro lugar: só aparece quem esta cena colocar.
	for c: Rig2D in st.coaches:
		if v._cast.has(c):
			v._cast[c].root.visible = false
	for i in 2:
		if standing():
			if i < v._seats.size():
				v._seats[i].visible = false
			continue
		_stool(i)
		if i != _who and i < st.coaches.size():
			_coach(i, 0.0)
	var still := {}
	if treat == _who:
		still = {v._figs[_who].rig: -1.0, _medic(_who): -1.0}
	elif inside:
		still = {v._figs[_who].rig: -1.0, st.doctor: -1.0}
	v._tv.contact.hold = still
	v._scene = "cena"
	v._subjects = [v._figs[_who]]
	if v._board != null:
		v._board.visible = false
	if v._cast.has(st.girl):
		v._cast[st.girl].root.visible = false
	if medical():
		_examine(_who)
		return
	if on_card():
		_card.cast()
	# Pelos olhos do cutman o técnico ajoelhado fica atrás da câmera.
	if _who < st.coaches.size() and treat != _who:
		_coach(_who, 1.0)
	if treat == _who or _cares(_who) or _hurt(_who):
		_cutman(_who)
	_aide(_who)
	if not _sipping.is_empty():
		v._tv.contact.late(_bottle_up)


func _stool(i: int) -> void:
	v._seat(i)
	var c := corner(i)
	var hip := (v._figs[i].spots[0] as PackedVector3Array)[P.HIP]
	var u: float = v._figs[i].rig.height_k
	var seat: Node3D = v._seats[i]
	var tall := (hip.y - 0.58 * u) / 1.68
	seat.transform = Transform3D(Basis(c.ahead * 1.0, Vector3.UP * tall, c.right * 1.0), Vector3(hip.x, 0, hip.z))


## O técnico com um joelho na lona, falando com as mãos e de olho no atleta dele.
func _coach(i: int, near: float) -> void:
	var st := v.brain
	var r: Rig2D = st.coaches[i]
	var fig := v._guest(r, -1.3)
	var u := r.height_k
	var c := corner(i)
	var hand := _hand(i)
	# Curvado para a frente, com a cabeça abaixo da do atleta: quem fala olha para cima, e o rosto dele fica livre.
	var at: Vector3 = c.seat + c.ahead * 3.15 * u + c.right * hand * 2.68 * u
	var to: Vector3 = (_heads[i] - at) * FLAT
	var look := knelt(r, fig.body, at, Actor.yaw_of(to), clock + i * 2.0, 0.30)
	# Perto do rosto dele, nunca colado: quando o tronco sobe na gravação, o corpo inteiro recua o que passou. O braço de
	# quem bebe ou gesticula também pede lugar.
	var gap: Vector3 = (look.p[P.HEAD] - _heads[i]) * FLAT
	var need := maxf(0.0, 2.25 * u - gap.length())
	var mine: PackedVector3Array = v._figs[i].spots[0]
	for a: Vector2i in [Vector2i(P.SH, P.EL), Vector2i(P.EL, P.WR), Vector2i(P.SH + 1, P.EL + 1), Vector2i(P.EL + 1, P.WR + 1)]:
		var near_arm := Geometry3D.get_closest_point_to_segment(look.p[P.HEAD], mine[a.x], mine[a.y])
		need = maxf(need, 0.74 * u - near_arm.distance_to(look.p[P.HEAD]))
	var gave := float(_yield[i])
	_yield[i] = need if gave < 0.0 else move_toward(gave, need, maxf(0.0, v._film_dt) * (2.6 if need > gave else 0.7) * u)
	move(look.p, gap.normalized() * float(_yield[i]))
	borrow_arms(look, r, "fala_solta" if i == 0 else "fala_outro", clock * 1.1 + i * 3.0, 0.9, hand < 0.0)
	# Uma mão volta e meia segura o joelho dele.
	var hold := smoothstep(0.2, 0.7, sin(clock * 0.9 + i)) * near
	var s := 0 if P.chest_of(look.p).z.dot(c.right) * hand < 0.0 else 1
	var fp: PackedVector3Array = v._figs[i].spots[0]
	var knee := fp[P.KN] if hand > 0.0 else fp[P.KN + 1]
	var side_of_knee: Vector3 = knee + (c.right * hand * 0.42 + c.ahead * 0.22 - Vector3.UP * 0.05) * u
	Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(side_of_knee, hold), Vector3.DOWN * 0.4 + P.chest_of(look.p).z * (1.0 if s == 0 else -1.0))
	look.palms = Vector2(0.62, 0.62)
	watch(look, _heads[i], 0.95)
	look.mood = PackedFloat32Array(URGE)
	look.mood[1] = 0.12 + 0.55 * absf(sin(clock * 7.9 + i)) * (0.55 + 0.45 * sin(clock * 1.9))
	if near > 0.0 and _shot == "alto":
		v._subjects.append(fig)
	wear(fig, look)


## De pé ao lado, dobrado sobre o rosto: uma mão firma a cabeça, a outra encosta a ferramenta.
func _over(r: Rig2D, body: Human3D, i: int, side: float, t: float) -> Look:
	var u := r.height_k
	var c := corner(i)
	var at: Vector3 = c.seat + c.right * side * 2.20 * u + c.ahead * 0.55 * u
	var fig := {"rig": r, "body": body}
	var to: Vector3 = (_heads[i] - at) * FLAT
	var look := idle(fig, at, rad_to_deg(Actor.yaw_of(to)), "fala_calma", t, 0.5, 0.2, false)
	var drop := clampf(look.p[P.HEAD].y - _heads[i].y - 1.0 * u, 0.0, 1.5 * u)
	squat(look, r, drop * 0.55, 0.35 * u)
	lean(look.p, P.chest_of(look.p).z, -clampf(0.20 + drop * 0.16, 0.0, 0.5))
	return look


func _cutman(i: int) -> void:
	var r := _medic(i)
	if r == null:
		return
	var fig := v._guest(r, -1.0)
	var u := r.height_k
	var side := -_hand(i)
	if treat == i:
		_first_person(i, r, fig)
		return
	if not _cares(i):
		# Fez a parte dele: espera de pé ao lado, com o pano no ombro e de olho no rosto.
		var c0 := corner(i)
		var by: Vector3 = c0.seat + c0.right * side * 2.9 * u - c0.ahead * 0.2 * u
		var still := idle(fig, by, rad_to_deg(Actor.yaw_of((_heads[i] - by) * FLAT)), "fala_calma", clock, 0.6, 0.35, false)
		watch(still, _heads[i], 0.9)
		wear(fig, still)
		return
	var look := _over(r, fig.body, i, side, clock)
	var face: Look = _faces[i]
	var fr: Rig2D = v._figs[i].rig
	var c := P.chest_of(look.p)
	# A ferramenta que o rosto pede: corte, cotonete; inchaço, ferro gelado.
	var what := "cotonete" if fr.cut > 0.18 and fr.cut >= fr.swelling * 0.7 else "ferro"
	# O lado machucado é o de cá: ele trabalha na sobrancelha e no osso do rosto, em voltas curtas.
	var spot := Vector2(-side * 0.55, 0.42 if what == "cotonete" else -0.12) + Vector2(cos(clock * 5.0), sin(clock * 5.0)) * 0.07
	var force := 0.75 + 0.25 * sin(clock * 2.4)
	var s := 0 if side > 0.0 else 1
	var right := face.eyes.cross(face.crown).normalized()
	var point := on_face(face, fr, spot)
	var off := (face.eyes * 0.85 - right * spot.x * 0.8 + c.x * -0.25).normalized()
	var reach_len := {"cotonete": 0.62, "ferro": 0.34, "vaselina": 0.20, "gelo": 0.42, "toalha": 0.25}.get(what, 0.30) as float
	var hand := point + off * (reach_len + 0.20 + 0.45 * (1.0 - force)) * u + Vector3.DOWN * 0.10 * u
	Actor.reach(look.p, r, s, hand, c.z * (1.0 if s == 0 else -1.0) - Vector3.UP * 0.8)
	var o := 1 - s
	var nape := face.p[P.HEAD] - face.eyes * 0.35 * u + right * side * 0.52 * u + face.crown * 0.12 * u
	Actor.reach(look.p, r, o, nape, c.z * (1.0 if o == 0 else -1.0) - Vector3.UP * 0.4)
	look.palms = Vector2(0.14, 0.62) if s == 0 else Vector2(0.62, 0.14)
	watch(look, point, 1.0)
	look.mood = PackedFloat32Array(CAREFUL)
	wear(fig, look)
	v._tv.contact.late(_hold.bind(what, look, r, s, point, off))


## Pelos olhos do cutman: a câmera entra no lugar da cabeça dele e só as mãos aparecem. Cada mão cuida do seu lado do
## rosto: uma leva a ferramenta, a outra firma a mandíbula, e elas trocam quando o ponto passa do nariz.
func _first_person(i: int, r: Rig2D, fig: Dictionary) -> void:
	var u := r.height_k
	var c := corner(i)
	var face: Look = _faces[i]
	var fr: Rig2D = v._figs[i].rig
	var front: Vector3 = c.seat + c.ahead * 3.85 * u
	var look := idle(fig, front, rad_to_deg(float(c.yaw) + PI), "fala_calma", clock, 0.4, 0.15, false)
	squat(look, r, clampf(look.p[P.HEAD].y - _heads[i].y - 0.35 * u, 0.0, 2.6 * u), 0.0)
	lean(look.p, P.chest_of(look.p).z, -0.18)
	var ch := P.chest_of(look.p)
	# A cabeça dele fica atrás da lente.
	look.p[P.HEAD] = look.p[P.NECK] - ch.x * 1.5 * u + Vector3.UP * 0.1 * u
	_arm = move_toward(_arm, 1.0 if _aim.x > 0.08 else (0.0 if _aim.x < -0.08 else roundf(_arm)), v._dt * 5.0)
	var right := face.eyes.cross(face.crown).normalized()
	# A água vai sempre à boca, onde quer que o dedo esteja.
	var at := _aim if tool != "agua" else Vector2(_aim.x * 0.15, -0.62)
	var map := relief(i)
	var point := map.at(face, at)
	var skin := map.out(face, at).slerp(face.eyes, 0.25)
	var lead := 0 if _arm >= 0.5 else 1
	var swap := 1.0 - absf(_arm * 2.0 - 1.0)
	var lift := 0.24 * (1.0 - smoothstep(0.0, 0.35, _press))
	var tip := point + skin * lift * u
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var pole := ch.z * z * 0.9 - Vector3.UP
		var jaw := face.p[P.HEAD] + (face.eyes * 0.05 - right * z * 0.74 - face.crown * 0.46) * u
		var low := face.p[P.HEAD] + (face.eyes * 0.9 - right * z * 1.15 - Vector3.UP * 1.5) * u
		if s != lead or tool == "":
			Actor.reach(look.p, r, s, jaw.lerp(low, swap * 0.8), pole)
			continue
		# A palma vem de fora e de baixo: a ferida fica à vista, com a ponta da ferramenta em cima dela.
		var side := (-right * z * 0.80 - Vector3.UP * Tools.low(tool) + face.eyes * 0.2).slide(skin).normalized()
		var arm := Tools.arm(tool)
		var palm := (tip + (skin * arm.x + side * arm.y) * u).lerp(low, swap * 0.8)
		# Se o braço não chega, ele dá um passo para perto.
		var short := (palm - look.p[P.SH + s]) * FLAT
		var gap := look.p[P.SH + s].distance_to(palm) - (r.upper_arm + r.forearm) * u * 0.94
		if gap > 0.0:
			for n in look.p.size():
				look.p[n] += short.normalized() * gap
		var goal := palm
		for k in 3:
			Actor.reach(look.p, r, s, goal, pole)
			goal += palm - grip(look, r, s)[0]
		Actor.reach(look.p, r, s, goal, pole)
	var held := float(Tools.PALMS.get(tool, 0.14))
	look.palms = Vector2(held, 0.60) if lead == 0 else Vector2(0.60, held)
	v._subjects.append(fig)
	wear(fig, look)
	if tool != "":
		var palm := grip(look, r, lead)[0]
		# No meio da troca de mão a ferramenta vai junto com ela.
		var free := palm - (palm - tip).normalized() * Tools.arm(tool).length() * u
		Tools.put(self, tool, tip.lerp(free, smoothstep(0.0, 0.3, swap)), skin, palm, u, cold, soak)


## O que está na mão: `point` é onde encosta, `off` a direção de quem segura.
func _hold(what: String, look: Look, r: Rig2D, s: int, point: Vector3, off: Vector3) -> void:
	var u := r.height_k
	var g := grip(look, r, s)
	var axis := (point - g[0]).normalized()
	var flat := axis.cross(Vector3.UP).normalized()
	var basis := Basis(flat, axis, flat.cross(axis))
	match what:
		"cotonete":
			var n := thing(what, _swab)
			n.transform = Transform3D(basis.scaled(Vector3.ONE * u), g[0] - axis * 0.10 * u)
		"ferro":
			var n := thing(what, _iron)
			n.transform = Transform3D(Basis(flat, off.cross(flat).normalized(), off).scaled(Vector3.ONE * u), g[0] + axis * 0.16 * u)
		"gelo":
			var n := thing("gelo na mão", _bag)
			n.transform = Transform3D(basis.scaled(Vector3.ONE * u), g[0] + axis * 0.20 * u)
		"agua":
			var n := thing("água na mão", _bottle)
			n.transform = Transform3D(basis.scaled(Vector3.ONE * u), g[0] + axis * 0.10 * u)
		"vaselina":
			pass
		"toalha":
			var n := thing(what, _towel)
			n.transform = Transform3D(Basis(flat, Vector3.UP, flat.cross(Vector3.UP)).scaled(Vector3.ONE * u), g[0])


## O auxiliar do outro lado, com a bolsa de gelo na nuca dele.
func _aide(i: int) -> void:
	var r: Rig2D = v._tv.finish.aide(i)
	if r == null:
		return
	var fig := v._guest(r, -2.0)
	var u := r.height_k
	var c := corner(i)
	# Com a câmera nos olhos do cutman ele atende por entre as cordas, em pé do lado de fora, e o rosto dele cabe no quadro.
	var outside := treat == i
	# Sem cutman ele fica do lado vazio. Com os três no canto, atrás do técnico e junto da grade.
	var side := _hand(i) if outside or _hurt(i) or medical() else -_hand(i)
	var at: Vector3 = c.seat + c.right * side * (1.70 if outside else 2.70) * u + c.ahead * (-1.85 if outside else -0.30) * u
	var to: Vector3 = (_heads[i] - at) * FLAT
	var look := idle(fig, at, rad_to_deg(Actor.yaw_of(to)) + (4.0 if outside else 10.0) * side, "fala_outro", clock + 4.0, 0.5, 0.15, false)
	squat(look, r, (1.55 if outside else 0.50) * u, (0.45 if outside else 0.25) * u)
	lean(look.p, P.chest_of(look.p).z, -0.20 if outside else -0.42)
	if outside:
		v._subjects.append(fig)
	var face: Look = _faces[i]
	var ch := P.chest_of(look.p)
	var right := face.eyes.cross(face.crown).normalized()
	var s := 1 if side > 0.0 else 0
	var z := 1.0 if s == 0 else -1.0
	var nape := face.p[P.NECK].lerp(face.p[P.HEAD], 0.35) - face.eyes * 0.66 * u + right * side * 0.30 * u
	Actor.reach(look.p, r, s, nape, ch.z * z - Vector3.UP * 0.6)
	var o := 1 - s
	var back := face.p[P.SH + (0 if side > 0.0 else 1)] + Vector3.UP * 0.34 * u
	Actor.reach(look.p, r, o, back, -ch.z * z - Vector3.UP * 0.6)
	look.palms = Vector2(0.2, 0.6) if s == 0 else Vector2(0.6, 0.2)
	watch(look, face.p[P.HEAD], 0.9)
	look.mood = PackedFloat32Array(CAREFUL)
	if _shot == "alto":
		v._subjects.append(fig)
	wear(fig, look)
	v._tv.contact.late(_ice.bind(look, r, s, face))


## A bolsa de gelo entre a palma dele e a nuca do atleta.
func _ice(look: Look, r: Rig2D, s: int, face: Look) -> void:
	var u := r.height_k
	var palm := grip(look, r, s)[0]
	var skin := face.p[P.NECK].lerp(face.p[P.HEAD], 0.35) - face.eyes * 0.50 * u
	var back := (palm - skin).normalized()
	var side := face.crown.cross(back).normalized()
	thing("gelo", _bag).transform = Transform3D(Basis(side, back.cross(side).normalized(), back).scaled(Vector3.ONE * u), palm.lerp(skin, 0.5))


# --- Médico ---------------------------------------------------------------------------------

## Quem cuida dos cortes: a mesma pessoa a noite toda, de camisa da comissão.
func _medic(i: int) -> Rig2D:
	return v._tv.cutman(i)


## De frente para o atleta: a lanterna passa de um olho ao outro, depois o dedo que ele tem de seguir, e a resposta.
func _examine(i: int) -> void:
	var st := v.brain
	var r: Rig2D = st.doctor
	var fig := v._guest(r, -0.6)
	if inside:
		_face_to_face(i, r, fig)
		return
	var u := r.height_k
	var c := corner(i)
	var ahead: Vector3 = c.ahead
	var right: Vector3 = c.right
	var hand := _hand(i)
	var face: Look = _faces[i]
	var fr: Rig2D = v._figs[i].rig
	var upright_exam := standing()
	var at: Vector3 = (_heads[i] * FLAT + ahead * 2.5 * u + right * hand * 0.55 * u) if upright_exam else c.seat + ahead * 3.05 * u + right * hand * 0.75 * u
	var to: Vector3 = (_heads[i] - at) * FLAT
	var look := idle(fig, at, rad_to_deg(Actor.yaw_of(to)), "fala_calma", clock, 0.6, 0.25, false)
	var verdict := smoothstep(FINGER, FINGER + 0.45, _exam)
	# Com o atleta sentado ele se abaixa até o rosto; em pé, só chega perto.
	var bow := (1.0 - verdict) * (0.22 if upright_exam else 1.0)
	squat(look, r, 0.85 * u * bow, 0.35 * u * bow)
	lean(look.p, P.chest_of(look.p).z, -0.50 * bow)
	var ch := P.chest_of(look.p)
	var finger := smoothstep(LAMP - 0.2, LAMP + 0.2, _exam)
	var eye_x := 0.42 * signf(sin(_exam * 2.6))
	var spot := on_face(face, fr, Vector2(eye_x, 0.22))
	var lamp := spot + (face.eyes * 1.15 - Vector3.UP * 0.12 + right * eye_x * 0.25) * u
	var track := _finger_at(face, u)
	Actor.reach(look.p, r, 0, lamp.lerp(track, finger).lerp(look.p[P.WR], verdict), ch.z * 0.8 - Vector3.UP * 0.7)
	# A outra mão firma o queixo e, no corte, afasta a pele com a gaze.
	var chin := on_face(face, fr, Vector2(0.55, -0.85 if fr.swelling >= fr.cut else 0.75)) + face.eyes * 0.14 * u
	Actor.reach(look.p, r, 1, chin.lerp(look.p[P.WR + 1], maxf(verdict, finger * 0.55)), -ch.z * 0.8 - Vector3.UP * 0.7)
	look.palms = Vector2(0.10, 0.55)
	watch(look, face.p[P.HEAD], 1.0)
	look.mood = PackedFloat32Array(CAREFUL)
	look.mood[1] = 0.06 + 0.42 * absf(sin(clock * 7.1)) * (0.5 + 0.5 * sin(clock * 1.7 + 1.0))
	var stop := exam_stop if exam_side >= 0 else st._ended or bool(st._act.get("b", {}).get("stop", false))
	if verdict > 0.0:
		_verdict(look, r, stop, verdict, _exam - FINGER, c)
	wear(fig, look)
	if verdict < 0.5:
		v._tv.contact.late(_torch.bind(look, r, spot, finger))
	_watchers(i, stop, verdict)


func _torch(look: Look, r: Rig2D, spot: Vector3, finger: float) -> void:
	var g := grip(look, r, 0)
	var axis := (spot - g[0]).normalized().slerp(Vector3.UP, finger * 0.75).normalized()
	var flat := axis.cross(Vector3.UP).normalized()
	thing("lanterna", penlight).transform = Transform3D(Basis(flat, axis, flat.cross(axis)).scaled(Vector3.ONE * r.height_k), g[0] + axis * 0.14 * r.height_k)


## Pelos olhos do atleta: o rosto do médico de frente, a um braço de distância, e a lanterna entre os dois, sempre apontada
## para quem olha.
func _face_to_face(i: int, r: Rig2D, fig: Dictionary) -> void:
	var u := r.height_k
	var c := corner(i)
	var ahead: Vector3 = c.ahead
	var eye_at := _eye_point(i)
	var at: Vector3 = (eye_at * FLAT) + ahead * 3.25 * u + (c.right as Vector3) * 0.22 * u
	var look := idle(fig, at, rad_to_deg(Actor.yaw_of(-ahead)), "fala_calma", clock, 0.5, 0.12, false)
	squat(look, r, clampf(look.p[P.HEAD].y - eye_at.y - 0.62 * u, 0.0, 2.6 * u), 0.15 * u)
	lean(look.p, P.chest_of(look.p).z, -0.20)
	var ch := P.chest_of(look.p)
	var lamp := _lamp_point(i)
	var axis := (eye_at - lamp).normalized()
	var palm := lamp - axis * 0.43 * u
	var pole := ch.z * 0.9 - Vector3.UP
	var goal := palm
	look.palms = Vector2(0.10, 0.5)
	for k in 3:
		Actor.reach(look.p, r, 0, goal, pole)
		goal += palm - grip(look, r, 0)[0]
	Actor.reach(look.p, r, 0, goal, pole)
	watch(look, eye_at, 1.0)
	look.mood = PackedFloat32Array(CAREFUL)
	look.mood[0] = 1.0 if fmod(clock, 3.7) < 0.13 else look.mood[0]
	v._subjects.append(fig)
	wear(fig, look)
	var flat := axis.cross(Vector3.UP).normalized()
	thing("lanterna", penlight).transform = Transform3D(Basis(flat, axis, flat.cross(axis)).scaled(Vector3.ONE * u), lamp - axis * 0.29 * u)
	_judge(i, false, 0.0, 9.4, 4.4)


## Onde o dedo passa: de um lado ao outro, a um palmo e meio do nariz.
func _finger_at(face: Look, u: float) -> Vector3:
	var right := face.p[P.SH] - face.p[P.SH + 1]
	right = (right * FLAT).normalized()
	var front := Vector3.UP.cross(right)
	return face.p[P.HEAD] + (front * 1.45 - Vector3.UP * 0.20 + right * 0.85 * sin((_exam - LAMP) * 2.4)) * u


## O atleta segue a luz e o dedo só com os olhos e um pouco da cabeça.
func _follow(look: Look, r: Rig2D, c: Dictionary) -> void:
	var ahead: Vector3 = c.ahead
	look.eyes = turn(look.eyes, (ahead + Vector3.UP * 0.18).normalized(), 0.96)
	look.crown = (Vector3.UP - ahead * 0.18).normalized()
	if _exam > LAMP and _exam < FINGER:
		look.eyes = turn(look.eyes, (_finger_at(look, r.height_k) - look.p[P.HEAD]).normalized(), 0.55)


## Libera: aceno de cabeça e a mão no ombro. Para: a cabeça diz que não e os braços cruzam no alto para o árbitro.
func _verdict(look: Look, r: Rig2D, stop: bool, w: float, t: float, c: Dictionary) -> void:
	var u := r.height_k
	var ch := P.chest_of(look.p)
	var face: Look = _faces[_who]
	if stop:
		# Cruza os braços no alto duas vezes, desce e fica com a mão no ombro de quem teve a luta tirada dele.
		var held := minf(w, smoothstep(0.0, 0.85, t)) * (1.0 - smoothstep(2.0, 2.9, t))
		var cross := 0.5 - 0.5 * cos(clampf(t - 0.55, 0.0, TAU / 4.2 * 2.0) * 4.2)
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			var high := look.p[P.NECK] + (Vector3.UP * 1.50 + ch.x * 0.95 + ch.z * z * (0.62 - 0.92 * cross)) * u
			Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(high, held), ch.z * z - Vector3.UP * 0.3)
		look.palms = Vector2(0.9, 0.9)
		look.eyes = turn(look.eyes, (look.eyes + ch.z * 0.26 * sin(t * 5.4) * held).normalized(), 1.0)
		rest(look, r, 1, face.p, v._figs[_who].rig, "ombro_d", 0.10, Vector3.UP * 0.8 + ch.x * -0.3, -ch.z - Vector3.UP * 0.5, smoothstep(2.6, 3.5, t), 0.0)
		return
	var pat := face.p[P.SH + 1] + Vector3.UP * (0.30 + 0.20 * absf(sin(t * 6.0))) * u
	Actor.reach(look.p, r, 1, look.p[P.WR + 1].lerp(pat, w), -ch.z - Vector3.UP * 0.5)
	var thumb := look.p[P.NECK] + (ch.x * 1.35 + ch.z * 0.75 - Vector3.UP * 0.25) * u
	Actor.reach(look.p, r, 0, look.p[P.WR].lerp(thumb, w), ch.z - Vector3.UP * 0.8)
	look.palms = Vector2(0.15, 0.8)
	look.eyes = turn(look.eyes, (look.eyes - Vector3.UP * 0.22 * sin(t * 8.0)).normalized(), 1.0)


## O técnico de pé ao lado, e o árbitro perto do médico esperando a resposta.
func _watchers(i: int, stop: bool, verdict: float) -> void:
	var st := v.brain
	var c := corner(i)
	var hand := _hand(i)
	if i < st.coaches.size() and not standing():
		var r: Rig2D = st.coaches[i]
		var fig := v._guest(r, -2.0)
		var at: Vector3 = c.seat + c.right * hand * 2.6 * r.height_k - c.ahead * 0.2
		var look := idle(fig, at, rad_to_deg(Actor.yaw_of((_heads[i] - at) * FLAT)), "fala_outro", clock, 0.9, 0.25 + 0.6 * verdict * float(stop), false)
		watch(look, _heads[i], 0.9)
		look.mood = PackedFloat32Array(URGE)
		wear(fig, look)
	_judge(i, stop, verdict, 5.6, 2.3)


## O árbitro espera a resposta a esta distância da cadeira, para a frente e para o lado.
func _judge(i: int, stop: bool, verdict: float, far: float, aside: float) -> void:
	if v._ref_fig.is_empty():
		return
	v._ref_fig.root.visible = true
	var c := corner(i)
	var ref: Rig2D = v.brain.ref
	var u := ref.height_k
	var spot: Vector3 = c.seat + c.ahead * far * u + c.right * _hand(i) * aside * u
	var look := idle(v._ref_fig, spot, rad_to_deg(Actor.yaw_of((_heads[i] - spot) * FLAT)), "fala_calma", clock + 2.0, 0.7, 0.12, false)
	if stop and verdict > 0.5:
		# Ele repete para a mesa o que o médico mandou: duas voltas dos braços no alto, e as mãos descem.
		var t := _exam - FINGER - 0.55
		var held := smoothstep(0.0, 0.8, t) * (1.0 - smoothstep(2.9, 3.8, t))
		var wave := 0.5 - 0.5 * cos(clampf(t - 0.6, 0.0, TAU / 4.4 * 2.0) * 4.4)
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			var ch := P.chest_of(look.p)
			var high := look.p[P.NECK] + (Vector3.UP * 1.9 + ch.x * 0.6 + ch.z * z * lerpf(0.9, -0.35, wave)) * u
			Actor.reach(look.p, ref, s, look.p[P.WR + s].lerp(high, held), ch.z * z)
		look.palms = Vector2(0.9, 0.9)
	watch(look, _heads[i], 0.8)
	wear(v._ref_fig, look)


# --- Peças ----------------------------------------------------------------------------------

func _swab(n: Node3D) -> void:
	Props._tube(n, Props._finish(Color("#EFE9DC")), Vector3.UP * 0.26, 0.62, 0.014, 0.014)
	Props._tube(n, Props._finish(Color("#F7F5F0")), Vector3.UP * 0.60, 0.13, 0.034, 0.030)


func _iron(n: Node3D) -> void:
	var steel := Props._finish(Color("#C9D0D6"))
	steel.metallic = 0.85
	steel.roughness = 0.24
	Props._box(n, Vector3(0.40, 0.22, 0.07), steel, Vector3.ZERO)
	Props._box(n, Vector3(0.30, 0.07, 0.10), steel, Vector3(0, 0, 0.10))


func _bag(n: Node3D) -> void:
	var ice := Props._finish(Color("#D6E8F2"))
	ice.roughness = 0.30
	var ball := SphereMesh.new()
	ball.radial_segments = 14
	ball.rings = 7
	ball.radius = 0.5
	ball.height = 1.0
	Props._piece(n, ball, ice, Vector3.ZERO).scale = Vector3(0.66, 0.52, 0.34)
	Props._piece(n, ball, Props._finish(Color("#2F62A8")), Vector3(0, 0.27, 0)).scale = Vector3(0.22, 0.14, 0.20)


func _bottle(n: Node3D) -> void:
	Props._tube(n, Props._finish(Color("#BFD9E6")), Vector3.UP * 0.02, 0.62, 0.13, 0.145)
	Props._tube(n, Props._finish(Color("#20242C")), Vector3.UP * 0.37, 0.10, 0.10, 0.13)
	Props._tube(n, Props._finish(Color("#F0F2F4")), Vector3.UP * 0.47, 0.14, 0.03, 0.045)


func _towel(n: Node3D) -> void:
	Props._box(n, Vector3(0.62, 0.80, 0.06), Props._finish(Color("#F3F1EA")), Vector3(0, -0.34, 0))


# --- Câmera ---------------------------------------------------------------------------------

## O plano que o canto pede agora.
func _wants() -> String:
	if on_card():
		return "placa"
	if treat >= 0:
		return "rosto"
	if medical():
		return "exame" if _exam < FINGER else "veredito"
	if _cares(_who) and _since > 1.3 or _seen[_who] % 2 == 1 and _hurt(_who) and _since > 1.3 and _since < 1.9:
		return "rosto"
	return "alto" if _seen[_who] % 2 == 1 else "canto"


func cue() -> String:
	return "%d:%s" % [_who, _wants()]


func lens(dt: float, cut: bool) -> void:
	if on_card():
		_card.lens(dt, cut or _shot != "placa")
		_shot = "placa"
		return
	var c := corner(_who)
	var hand := _hand(_who)
	var narrow := aspect() < 0.8
	var fig: Dictionary = v._figs[_who]
	var u: float = fig.rig.height_k
	var p: PackedVector3Array = fig.spots[0]
	var seat: Vector3 = c.seat
	if inside and exam_side >= 0:
		_shot = "olhos"
		v._cam.fov = 52.0 if not narrow else 68.0
		var eye_at := _eye_point(_who)
		place(eye_at, eye_at + _sight(c, gaze) * 3.0, 1.0, dt, true)
		return
	var want := _wants()
	if want != _shot:
		_shot = want
		cut = true
		v._snap = false
		_yaw = float(c.yaw) + {"canto": 0.46, "alto": 0.62, "rosto": 0.16, "exame": 1.05, "veredito": 0.95}[want] * -hand
	_yaw += dt * 0.025 * hand
	var head := p[P.HEAD]
	match _shot:
		"alto":
			# A câmera de mão dentro da jaula, por cima dos ombros de quem está agachado: olha para baixo, perto e aberta, e
			# a torcida aparece atrás da tela.
			v._cam.fov = 44.0 if not narrow else 58.0
			var near_in := 0.0 if AppSettings.reduce_motion else 0.35 * smoothstep(0.0, 4.5, _since)
			var look_at: Vector3 = head + (Vector3.DOWN * (1.0 if not narrow else 1.4) + c.ahead * 0.55 + c.right * hand * (0.85 if not narrow else 0.35)) * u
			var from := look_at + eye(_yaw, deg_to_rad(27.0)) * (7.6 - near_in) * u
			place(from + sway(v._t) * 1.1, look_at, 4.0, dt, cut)
		"rosto":
			if treat >= 0:
				v._cam.fov = 40.0 if not narrow else 46.0
				var ahead: Vector3 = c.ahead
				var from := head + ahead * 2.95 * lean_in * u + Vector3.UP * 0.30 * u
				place(from + sway(v._t) * 0.35, head + ahead * 0.35 * u - Vector3.UP * (0.10 if not narrow else 0.24) * u, 6.0, dt, cut)
				return
			# Só o rosto e as mãos de quem cuida, com a cabeça no terço de cima.
			v._cam.fov = 20.0
			var room := 1.35
			var list := PackedVector3Array([head + Vector3.UP * room * u, head - Vector3.UP * 1.3 * u, head + c.right * room * u, head - c.right * room * u])
			shoot(list, head - Vector3.UP * 0.12 * u, eye(_yaw, 0.03), 0.1, 5.0, dt, cut, 7.5, 0.5)
		"exame":
			v._cam.fov = 21.0
			var list := PackedVector3Array([head + Vector3.UP * 1.4 * u, head - Vector3.UP * 1.9 * u, head + c.ahead * 2.6 * u, head - c.ahead * 0.8 * u])
			shoot(list, head + c.ahead * 0.9 * u - Vector3.UP * 0.1 * u, eye(_yaw, 0.02), 0.35, 4.0, dt, cut, 8.0, 0.7)
		"veredito":
			v._cam.fov = 26.0
			var list := PackedVector3Array([head + Vector3.UP * 2.7 * u, seat + Vector3.UP * 1.4 * u, seat + c.ahead * 4.6 * u + Vector3.UP * 8.6 * u])
			for z: float in [-1.0, 1.0]:
				list.append(seat + c.right * z * (2.0 if narrow else 3.4) * u + Vector3.UP * 5.0 * u)
			shoot(list, seat + c.ahead * 2.0 * u + Vector3.UP * 4.9 * u, eye(_yaw, 0.03), 0.3, 3.0, dt, cut, 11.0)
		_:
			v._cam.fov = 25.0
			var list := PackedVector3Array([head + Vector3.UP * 1.9 * u, seat + Vector3.UP * (1.2 if not narrow else 0.4) * u, seat + c.ahead * 3.0 * u + Vector3.UP * 4.0 * u])
			for z: float in [-1.0, 1.0]:
				list.append(seat + c.right * z * (1.9 if narrow else 3.0) * u + Vector3.UP * 4.6 * u)
			shoot(list, seat + c.ahead * 0.9 * u + Vector3.UP * 4.0 * u, eye(_yaw, 0.02), 0.25, 3.0, dt, cut, 10.0)
