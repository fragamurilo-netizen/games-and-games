extends Node
## bash tools/run.sh joint_limit_test
## Apoios e contatos no esqueleto final, já com a inércia da pose.
const Bn := preload("res://scripts/athlete/bones.gd")
const Fight := preload("res://scripts/sports/fight.gd")
const Judo := preload("res://scripts/sports/grapple.gd")
const DT := 1.0 / 60.0
var bad := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ", label)


func athlete(w: Node, id: String, kit: String, blue := false) -> Athlete:
	var ev := Roster.event(id)
	var person := Roster.person(ev, "JPN" if blue else "BRA", 21 if blue else 14)
	var a := Cast.make(person, kit, false, 216)
	w.add_child(a)
	a.set_process(false)
	return a


func _ready() -> void:
	seed(442)
	AthleteBody.warm_up()
	Sport.draw_anim = true
	for sex: String in ["m", "f"]:
		_dive(sex)
		_grab(sex)
		_glove(sex)
	print("Apoios e contato · %d verificações · %d falhas" % [checks,bad])
	get_tree().quit(int(bad > 0))


func _dive(sex: String) -> void:
	var a := athlete(self, "praia_" + sex, "praia")
	for on_court in [false, true]:
		var m := Mover.new(a, Vector3.ZERO)
		var keys := Volley._dive_keys()
		if on_court:
			m.hands = 1
			m.act(keys, 0.0, -1.0, Vector3(-0.10, 0.15, 1.42), 0.35)
			m.freeze = true
		else:
			a.play_keys(keys, {"blend":0.0})
		var ankle := 0.0
		var knee := 2.0
		var elbow := 2.0
		var wrist := 0.0
		var palm := 2.0
		var sole := 2.0
		var step := 0.0
		var prior: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
		for i in 95:
			if on_court:
				m.step(DT)
			a.advance(DT)
			for s in 2:
				var foot := Bn.PE_E if s == 0 else Bn.PE_D
				var hand := Bn.MAO_E if s == 0 else Bn.MAO_D
				var toe := Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D
				var q := a.sk.get_bone_pose_rotation(foot)
				ankle = maxf(ankle, q.angle_to(Quaternion.IDENTITY))
				knee = minf(knee, a.bone_pos(foot - 1).y)
				elbow = minf(elbow, a.bone_pos(hand - 1).y)
				wrist = maxf(wrist, a.sk.get_bone_pose_rotation(hand).angle_to(Quaternion.IDENTITY))
				palm = minf(palm, a.palm(s).y)
				sole = minf(sole, (a.bone_xf(toe) * Vector3(0,-0.015,0.064)).y)
				if i > 0:
					step = maxf(step, prior[s].angle_to(q))
				prior[s] = q
		print("Peixinho ",sex," jogo=",on_court," tornozelo %.1f° passo %.1f° punho %.1f° joelho %.3f m dedos %.3f m cotovelo %.3f m palma %.3f m" % [rad_to_deg(ankle),rad_to_deg(step),rad_to_deg(wrist),knee,sole,elbow,palm])
		check(ankle < 1.08 and step < 0.63, "tornozelo sem inversão")
		check(wrist < 1.38, "punho sem torção excessiva")
		check(knee >= 0.049 and sole >= -0.008, "perna acima do chão")
		check(elbow >= 0.036 and palm >= -0.015, "apoio dos braços")
	a.free()


func _grab(sex: String) -> void:
	var j := Judo.new()
	add_child(j)
	j.home.append(athlete(j,"judo_" + sex,"judogi"))
	j.away.append(athlete(j,"judo_" + sex,"judogi_azul",true))
	j._center()
	j.st = "pega"
	j.phase = "play"
	var pair := [j.home[0],j.away[0]]
	var gap := Vector2.ZERO
	var mean := Vector2.ZERO
	var miss := Vector2.ZERO
	for i in 90:
		j.t += DT
		j.pf = Vector2(sin(j.t*5.0),cos(j.t*4.0)) * 0.5
		j.bal = j.pf * 0.42
		j.yaw += 0.2
		j._stance(0.0)
		for a: Athlete in pair:
			a.advance(DT)
		j._after_pose(DT)
		for s in 2:
			var a: Athlete = pair[s]
			var b: Athlete = pair[1-s]
			var e := Vector2(a.palm(1).distance_to(Cloth.lapel(b)), a.palm(0).distance_to(Cloth.sleeve(b)))
			gap = gap.max(e)
			mean += e / 180.0
			# A peça tensionada desloca a superfície no sentido da puxada.
			var force := clampf(0.25 + 0.52 * (j.pf - j.rf).length() + 0.3 * j.bal.length(), 0.25, 1.0)
			var pull := j._ax() * (-1.0 if s == 0 else 1.0) * (0.020 + 0.025 * force)
			miss = miss.max(Vector2(a.palm(1).distance_to(Cloth.lapel(b) + pull), a.palm(0).distance_to(Cloth.sleeve(b) + pull)))
	print("Judô ",sex," lapela/manga · média ",mean," máximo ",gap," desvio da puxada ",miss)
	check(gap.x < 0.063 and gap.y < 0.063, "mãos acompanham a roupa")
	check(miss.x < 0.019 and miss.y < 0.019, "palmas seguem a direção da tração")
	j.free()


func _glove(sex: String) -> void:
	var s := Fight.new()
	add_child(s)
	s.home.append(athlete(s,"boxe_"+sex,"boxe"))
	s.away.append(athlete(s,"boxe_"+sex,"boxe_azul",true))
	s.phase = "play"
	s.st = "luta"
	s._reset()
	var a := s.away[0]
	var b := s.home[0]
	a.position = Vector3(0,0.915,0)
	b.position = Vector3(0,0.915,0.82)
	b.rotation.y = PI
	a.rotation.y = 0
	b.play("guarda",{"blend":0.0})
	b.advance(DT)
	var f: Dictionary = s.F[1]
	f.st = "golpe"
	f.hit = true
	f.landed = 1
	f.sp = 1.0
	for scenario: String in ["a", "b", "x", "y", "a_defesa", "b_corpo"]:
		var k := scenario.left(1)
		var block := scenario.ends_with("defesa")
		f.low = scenario.ends_with("corpo")
		f.landed = 0 if block else 1
		var m: Dictionary = Fight.BOX[k]
		f.k = k
		f.t = Clips.peak(m.c,m.l)
		var side := 1 if m.l == "mao_e" else -1
		var wrist := Bn.MAO_E if side == 1 else Bn.MAO_D
		var d: Vector3 = a.gp[Bn.finger(side,2,0)] - a.gp[wrist]
		a.play(m.c,{"blend":0.0,"from":float(f.t) - DT})
		a.advance(DT)
		s._after_pose(DT)
		var edge := a.bone_xf(wrist) * (d * 0.86 + d.normalized() * 0.088 * clampf(d.length() / 0.11, 0.92, 1.13))
		var target := Fight._target(b,not f.low,m.kind,block)
		var dist := edge.distance_to(target)
		print("Luva ",sex," ",scenario," desvio ",dist)
		check(dist < 0.02, "luva no alvo")
	# Não corrija a trajetória depois de uma esquiva bem-sucedida.
	f.landed = -1
	f.low = false
	a.play("guarda", {"blend":0.0})
	a.advance(DT)
	var before := a.palm(0)
	s._after_pose(DT)
	check(a.palm(0).distance_to(before) < 0.00001, "golpe no ar não segue o rosto")
	s.free()
