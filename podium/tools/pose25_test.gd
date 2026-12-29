extends Node
## Prova poses montadas com as duas lateralidades e estaturas distintas.
const P := preload("res://scripts/anim/presentation.gd")
const Bn := preload("res://scripts/athlete/bones.gd")
const DT := 1.0 / 60.0
var bad := 0


func _ready() -> void:
	seed(2501)
	AthleteBody.warm_up()
	var styles := {}
	_choreography()
	for event: Dictionary in DB.sports:
		var style := P.photo(0, {}, event)
		styles[style] = true
		_check(style != "portrait" and P.STANCE.has(style), "Prova sem postura: " + str(event.id))
	print("%d provas, %d bases esportivas, %d gestos no total." % [DB.sports.size(), styles.size(), P.STANCE.size()])
	for variant: Array in [["solo", 13, 1.54, "E"], ["basq_m", 8, 2.01, "D"]]:
		var event := Roster.event(variant[0])
		var person := Roster.person(event, "BRA", variant[1])
		person.spec.altura = variant[2]
		person.mao = variant[3]
		var athlete := Cast.make(person, event.kit)
		add_child(athlete)
		athlete.set_process(false)
		_measure(athlete, event)
		athlete.free()
	print("Apresentação: %d falhas" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _check(ok: bool, why: String) -> void:
	if not ok:
		bad += 1
		push_error(why)


func _choreography() -> void:
	var lineups := {}
	var goals := {}
	var celebrations := {}
	seed(25)
	var expected := randi()
	seed(25)
	for i in Person.TRACOS.size():
		var person := {"visual": i * 107, "traco": Person.TRACOS[i], "modalidade": "judo"}
		var close := P.goal(person, 1, false, 1.0)
		var late := P.goal(person, 1, false, 30.0)
		var first := P.goal(person, 1, true)
		_check(close[0][1] < late[0][1], "Reação distante começou antes da próxima")
		_check(first[0][0] != P.goal(person, 2, true)[0][0], "Mesmo gesto em gols seguidos")
		_check(first == P.goal(person, 1, true), "A mesma ficha precisa repetir o gesto")
		goals[first[0][0]] = true
		lineups[P.lineup(person)[1][0]] = true
		celebrations[P.victory(person, 0.4)[0]] = true
	_check(randi() == expected, "Gestos consumiram o sorteio da prova")
	_check(goals.size() >= 4 and lineups.size() >= 6 and celebrations.size() >= 3, "Pouca variação por perfil")
	print("Oito perfis: %d gestos de gol, %d de entrada, %d de vitória." % [goals.size(), lineups.size(), celebrations.size()])


func _measure(a: Athlete, event: Dictionary) -> void:
	var studio := Studio.new()
	studio.hero = a
	studio.portrait(0, event)
	studio._update_pose()
	for frame in 40:
		a.advance(DT)
	_check(a.emo == P.sport(a.info, event), "A prova perdeu a pose do Almanaque")
	var toes := [a.bone_pos(Bn.DEDOS_PE_E), a.bone_pos(Bn.DEDOS_PE_D)]
	var hands := [a.bone_pos(Bn.MAO_E), a.bone_pos(Bn.MAO_D)]
	var first := a.bone_pos(Bn.RAIZ)
	var speed := 0.0
	var worst := ""
	var slide := 0.0
	var height := 0.0
	var load_x := 0.0
	var bend := 0.0
	var lens := Vector3(-0.25, a.height() - 0.12, 2.2)
	for action: String in P.STANCE:
		var index := P.PHOTOS.find(action)
		a.portrait_look = lens if index in [1, 2, 4, 5] else null
		if index > 0:
			studio.portrait(index, event)
			studio._update_pose()
		else:
			a.emote(action)
		for frame in 106:
			a.advance(DT)
			var hip := a.bone_pos(Bn.RAIZ)
			load_x = maxf(load_x, absf(hip.x - first.x))
			bend = maxf(bend, absf(hip.y - first.y))
			for side in 2:
				var toe := Bn.DEDOS_PE_E + side
				var foot := a.bone_pos(toe)
				var delta := foot - (toes[side] as Vector3)
				slide = maxf(slide, Vector2(delta.x, delta.z).length())
				height = maxf(height, absf(foot.y - (a.gp[toe] as Vector3).y))
				var hand := a.bone_pos(Bn.MAO_E if side == 0 else Bn.MAO_D)
				var motion := hand.distance_to(hands[side]) / DT
				if motion > speed:
					speed = motion
					worst = "%s %d/%d" % [action, side, frame]
				hands[side] = hand
				if not (hip.is_finite() and foot.is_finite() and hand.is_finite()):
					_check(false, "Pose inválida: " + action)
					return
		_check(a.emo == action and a.emo_w == 1.0, "Transição incompleta: " + action)
		if action == "fold":
			_check(hands[0].x < hands[1].x, "Os braços não cruzaram")
		if a.portrait_look != null:
			var head := a.bone_xf(Bn.CABECA)
			var direction := head.origin.direction_to(lens)
			var difference := rad_to_deg(direction.angle_to(head.basis.z))
			_check(difference < 8.0, "Desvio da lente em %s (%.1f°)" % [action, difference])
		if action == "champion":
			var side := 0 if str(a.info.mao) == "E" else 1
			_check(hands[side].y > a.bone_pos(Bn.CABECA).y, "O punho dominante não subiu")
	studio.portrait(Studio.POSES.size() - 1, event)
	studio._update_pose()
	_check(not a.reacting(), "A opção neutra manteve o gesto anterior")
	studio.editing = true
	studio._update_pose()
	a.advance(DT)
	_check(not a.reacting() and a.emo == "" and a._showing, "Gesto vazou para o editor")
	studio.free()
	print("%.2f m %s: apoio %.2f mm, deslize %.2f mm, peso %.1f cm, flexão %.1f cm, punho %.2f m/s (%s)" %
		[a.height(), a.info.mao, height * 1000, slide * 1000, load_x * 100, bend * 100, speed, worst])
	_check(slide < 0.004 and height < 0.003, "Pé fora da base")
	_check(load_x > 0.02 and bend > 0.04, "Base rígida")
	_check(speed < 9.0, "Salto de quadro no pulso: " + worst)
