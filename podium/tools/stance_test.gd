extends Node
## Apoio de pés e continuidade de posturas. bash tools/run.sh stance_test
const Bn = preload("res://scripts/athlete/bones.gd")
const DT := 1.0 / 60.0

var bad := 0


func _ready() -> void:
	seed(604)
	AthleteBody.warm_up()
	for pair: Array in [["solo", 13, 1.54], ["basq_m", 8, 2.01]]:
		var ev := Roster.event(pair[0])
		var p := Roster.person(ev, "BRA", pair[1])
		p["spec"]["altura"] = pair[2]
		var a := Cast.make(p, ev["kit"])
		add_child(a)
		a.set_process(false)
		_measure(a)
		_point(a, 1 if pair[0] == "solo" else -1)
		_keeper_knees(a)
		a.free()
	print("Posturas: %d falhas" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _measure(a: Athlete) -> void:
	var m := Mover.new(a, Vector3.ZERO)
	var speed := 0.0
	var height := 0.0
	var slide := 0.0
	var jump := 0.0
	var sway := 0.0
	var hands := [Vector3.ZERO, Vector3.ZERO]
	var toes := [Vector3.ZERO, Vector3.ZERO]
	a.showcase()
	var start := a.bone_pos(Bn.RAIZ)
	for pose: String in ["editor", "soltar", "pulinhos", "base", "baixa", "marca", "rede", "goleiro"]:
		var sport := Mover.STANCE.has(pose)
		# a guarda abre com um pé de cada vez (Apoios): o segundo pisa até 0,65 s depois e dali em diante nenhum sai do lugar
		var settle := {"base": 40, "soltar": 30, "pulinhos": 30}.get(pose, 0) as int
		if pose == "soltar":
			a.play("parado", {"blend": 0.0})
		if sport:
			m.stance = pose
			a.emote_stop()
		elif pose != "editor":
			a.emote(pose)
		for frame in 100:
			if sport:
				m.step(DT)
			a.advance(DT)
			if pose == "editor":
				sway = maxf(sway, absf(a.bone_pos(Bn.RAIZ).x - start.x))
			# A entrada da postura em quadra tem o próprio tempo de mistura.
			if frame < settle:
				continue
			for s in 2:
				var b := Bn.DEDOS_PE_E + s
				var p := a.bone_pos(b)
				var dy := p.y - (a.gp[b] as Vector3).y
				if pose == "pulinhos":
					jump = maxf(jump, dy)
				else:
					height = maxf(height, absf(dy))
				if frame == settle and (not sport or pose == "base"):
					toes[s] = p
				var d := p - (toes[s] as Vector3)
				slide = maxf(slide, Vector2(d.x, d.z).length())
				var h := a.bone_pos(Bn.MAO_E if s == 0 else Bn.MAO_D)
				if sport and pose != "base":
					speed = maxf(speed, h.distance_to(hands[s]) / DT)
				hands[s] = h
	print("Atleta %.2f m, apoio %.2f mm, deslize %.2f mm, salto %.1f cm, balanço %.1f mm, punho %.2f m/s" %
		[a.height(), height * 1000, slide * 1000, jump * 100, sway * 1000, speed])
	if not (height < 0.003 and slide < 0.004 and jump > 0.04 and sway > 0.001 and speed < 7.0):
		bad += 1


## O indicador da mão dominante aponta, e a outra mantém a pegada.
func _point(a: Athlete, side: int) -> void:
	var held := 1 if side == 1 else 0
	a.play("parado", {"blend": 0.0})
	a.info["mao"] = "E" if side == 1 else "D"
	a.held[held] = true
	a.grip[held] = 1.0
	a.advance(DT)
	var b := Bn.finger(-side, 1, 0)
	var grip := a.sk.get_bone_pose_rotation(b)
	a.emote("dedo")
	for frame in 45:
		a.advance(DT)
	var index := a.bone_pos(Bn.finger(side, 1, 2)) - a.bone_pos(Bn.finger(side, 1, 0))
	var ring := a.bone_pos(Bn.finger(side, 3, 2)) - a.bone_pos(Bn.finger(side, 3, 0))
	if index.normalized().y < 0.8 or ring.normalized().y > 0.4 or not grip.is_equal_approx(a.sk.get_bone_pose_rotation(b)):
		print("FALHOU indicador ou pegada ", side, "  ", index.normalized().y, " ", ring.normalized().y, " ", grip.angle_to(a.sk.get_bone_pose_rotation(b)))
		bad += 1


## O goleiro precisa abrir a base ao encaixar e transferir o peso sem
## projetar um joelho sobre o outro na saída por baixo ou por cima.
func _keeper_knees(a: Athlete) -> void:
	var keeper := preload("res://scripts/sports/keeper.gd")
	var m := Mover.new(a,Vector3.ZERO)
	m.stance = "goleiro"
	var narrow := INF
	for keys: Array in [keeper.hold_pose(1.16,0),keeper.delivery(true),keeper.delivery(false)]:
		m.act(keys)
		for frame in 36:
			m.step(DT)
			a.advance(DT)
			if frame>=6:
				var width := a.bone_pos(Bn.CANELA_E).x-a.bone_pos(Bn.CANELA_D).x
				narrow = minf(narrow,width)
	print("Base do goleiro, menor distância lateral entre joelhos %.1f cm" % (narrow*100.0))
	if narrow<0.11:
		bad += 1
