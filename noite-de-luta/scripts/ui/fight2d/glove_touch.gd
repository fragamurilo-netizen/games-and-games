extends RefCounted
## O cumprimento no começo da luta. Quase todo mundo encosta a luva; quem brigou na coletiva não oferece nada; e o
## agressivo às vezes ignora a mão estendida e já vem para cima, então o outro recolhe a luva e arma a guarda às pressas.
## A escolha sai da personalidade dos dois e é sempre a mesma para a mesma luta.

const TOUCH := 0
const COLD := 1
const RUSH := 2
## Quando, na apresentação (0 a 1), as luvas se encontram.
const AT := 0.818
## Distância de cada um ao meio na hora do toque.
const SPACE := 1.62

var mode := TOUCH
## Quem parte para cima, ou -1.
var rusher := -1
var _key := 0
var _told := false


## `nerve` de cada um: x frieza, y ousadia, z disciplina.
static func choose(nerve: Array, manner: Array, heated: bool, salt: int) -> Vector2i:
	var drive := [0.0, 0.0]
	for i in 2:
		var n: Vector3 = nerve[i]
		drive[i] = 0.62 * n.y + 0.5 * float((manner[i] as Dictionary).get("press", 0.0)) - 0.34 * n.z + 0.22 * fposmod(sin(float(salt + i * 57) * 12.9898) * 43758.5, 1.0)
	var first := 0 if float(drive[0]) >= float(drive[1]) else 1
	if float(drive[first]) > (0.42 if heated else 0.62):
		return Vector2i(RUSH, first)
	return Vector2i(COLD if heated else TOUCH, -1)


func _decide(st: FightStage2D) -> void:
	var key := hash([st.rigs[0].get_instance_id(), st.rigs[1].get_instance_id()])
	if key == _key:
		return
	_key = key
	_told = false
	var names := hash([(st.rigs[0] as Rig2D).face.hash(), (st.rigs[1] as Rig2D).face.hash()])
	var pick := choose(st._temper, [(st.rigs[0] as Rig2D).manner, (st.rigs[1] as Rig2D).manner], st.heated, posmod(names, 9973))
	mode = pick.x
	rusher = pick.y


static func _offer(p: float) -> float:
	return smoothstep(0.782, 0.808, p) * (1.0 - smoothstep(0.832, 0.858, p))


## Quanto a mão de cada um está estendida para o cumprimento agora (0 a 1). `far` diz que é a mão de trás.
func reach(st: FightStage2D, i: int, far := false) -> float:
	var p := st._intro_p()
	if p < 0.77 or p > 0.87 or AppSettings.reduce_motion or st.boxing and mode != TOUCH:
		return 0.0
	if mode == TOUCH:
		return _offer(p)
	return _offer(p) if mode == RUSH and i != rusher and not far else 0.0


func pose(st: FightStage2D, p: float, poses: Array, pxs: Array) -> void:
	if p < 0.77:
		return
	_decide(st)
	for i in 2:
		var r: Rig2D = st.rigs[i]
		var out := -1.0 if i == 0 else 1.0
		var k := reach(st, i)
		if k > 0.0:
			var nod := sin(PI * smoothstep(AT - 0.012, AT + 0.02, p))
			var lift := {"La_s": 62.0, "La_e": 44.0, "torso": 7.0, "head": 7.0 + 8.0 * nod}
			if mode == TOUCH:
				lift.merge({"Ra_s": 58.0, "Ra_e": 50.0})
			st._mix(poses[i], st._resolve(r, r.dir, lift), k)
		if mode == TOUCH:
			# Só recuam depois do toque.
			pxs[i] = lerpf(float(pxs[i]), out * SPACE, smoothstep(0.775, 0.80, p) * (1.0 - smoothstep(0.835, 0.95 if st.spatial_view and not st.boxing else 0.885, p)))
		elif mode == RUSH:
			if i == rusher:
				# Queixo no peito, mãos altas e passada larga no instante em que o árbitro abaixa o braço.
				st._mix(poses[i], {"torso": 21.0, "head": 12.0, "crouch": 0.26}, smoothstep(0.935, 0.985, p))
				pxs[i] = lerpf(float(pxs[i]), float(pxs[i]) - out * 1.5, smoothstep(0.93, 1.0, p))
			else:
				var back := smoothstep(0.95, 0.99, p)
				st._mix(poses[i], {"torso": -5.0, "head": 8.0, "crouch": 0.17}, back)
				pxs[i] = lerpf(float(pxs[i]), float(pxs[i]) + out * 0.8, back)
	if not _told and p >= AT:
		_told = true
		st.event_shown.emit({"type": "luvas", "side": rusher, "ok": mode == TOUCH})
		if mode == TOUCH:
			st._sound("defesa_luva", -19.0, "hit", 0.05, 0.04)


## Depois das molas: as luvas se encontram no mesmo ponto, na altura do peito.
func hands(st: FightStage2D) -> void:
	if maxf(reach(st, 0), reach(st, 1)) <= 0.0:
		return
	var spot := meet(st)
	for i in 2:
		var r: Rig2D = st.rigs[i]
		for limb: String in [r.lead() + "a", r.rear() + "a"]:
			var far := not limb.begins_with(r.lead())
			SubScenes.apply_grab({"V": r}, ["V", limb], 1.0, reach(st, i, far), 0.30, spot + Vector2(-r.dir * 0.05, 0.10 if far else -0.05))


## O ponto do toque, no plano da luta. As luvas sobem um pouco e batem de leve.
func meet(st: FightStage2D) -> Vector2:
	var a: Rig2D = st.rigs[0]
	var b: Rig2D = st.rigs[1]
	var ja := a.joints(0.0, 0.0, 1.0)
	var jb := b.joints(0.0, 0.0, 1.0)
	var spot := Vector2((a.px + b.px) * 0.5, 0.5 * ((ja.neck as Vector2).y + (jb.neck as Vector2).y) + 0.55)
	spot.y += 0.16 * (1.0 - smoothstep(AT - 0.02, AT, st._intro_p()))
	return spot
