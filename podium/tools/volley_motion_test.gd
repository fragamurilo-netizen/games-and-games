extends Node
## bash tools/run.sh volley_motion_test
const Bn := preload("res://scripts/athlete/bones.gd")
const DT := 1.0 / 60.0
var checks := 0
var bad := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ",label)


func _ready() -> void:
	seed(372)
	AthleteBody.warm_up()
	Sport.draw_anim = true
	for id: String in ["praia_m", "volei_f"]:
		var v := Volley.new()
		add_child(v)
		v.st = "jogo"
		v.beach = id.begins_with("praia")
		v.wind = Vector3(-0.4, 0, 0.7) if v.beach else Vector3.ZERO
		_physics(v)
		_control(v)
		var ev := Roster.event(id)
		var a := Cast.make(Roster.person(ev,"BRA",14),ev.kit)
		v.add_child(a)
		a.set_process(false)
		_dive(v,a)
		_jump(v,a)
		var b := Cast.make(Roster.person(ev,"BRA",21),ev.kit)
		v.add_child(b)
		b.set_process(false)
		_dialogue(v, a, b)
		v.free()
	print("Física do vôlei · %d verificações · %d falhas" % [checks,bad])
	get_tree().quit(int(bad > 0))


func _physics(v: Volley) -> void:
	for side: float in [-1.0,1.0]:
		var p0 := Vector3(-2,2.85,side*8)
		var target := Vector3(1,0.11,-side*7)
		for amplitude: float in [0.25,0.0]:
			v._launch(p0,target,1.18,13.0,amplitude)
			var u := v._cross_time()
			check(u > 0 and u < 1.18 and absf(v._bpos(u).z) < 0.00002,"cruzamento com arrasto")
			check(v._bpos(1.18).distance_to(target+v._drift(1.18)) < 0.00002,"destino com vento")
			var diff := (v._bpos(u+0.001)-v._bpos(u-0.001))*500
			check(diff.distance_to(v._velocity(u)) < 0.003,"velocidade contínua")
			check(absf(v._velocity(0).z) > absf(v._velocity(1.18).z),"resistência do ar")
			check(v._spin().length() < 1.0 if amplitude > 0 else v._spin().x * side < -20.0,"giro do saque")
			check(absf(v._bpos(v._descending(0.205)).y-0.205) < 0.00001,"altura do peixinho")


func _dive(v: Volley, a: Athlete) -> void:
	var m := Mover.new(a,Vector3(0,0,5),PI)
	m.acc = 15.0 if v.beach else 20.0
	m.inert = true
	m.v = Vector3.FORWARD * 3.0
	var straight := v._arrival(m,Vector3(0,0,2))
	m.v *= -1.0
	check(v._arrival(m,Vector3(0,0,2)) > straight+0.2,"IA considera a freada")
	m.v = Vector3.ZERO
	v.M = [[m],[]]
	v._launch(Vector3(0,3,-1),Vector3(0,0.11,3.15),0.85)
	var high := v._descending(0.8)
	v.nx = {"kind":"dig","s":0,"i":0,"t":high,"pos":v._bpos(high),"hard":0.65}
	v.tb = high - 0.34
	v._dig_plan(m)
	check(v.nx.get("dive",false) and v.nx.t > high,"defesa espera a bola baixa")
	v.tb = v.nx.t-0.349
	v._prep(0.349,v._dive)
	var min_elbow := 5.0
	var max_yaw := 0.0
	var gap := 0.0
	for i in 77:
		v.tb += DT
		v.bp = v._bpos(minf(v.tb,v.nx.t)) if i <= 20 else Vector3(5,2,8)
		v._step_movers(DT)
		a.advance(DT)
		min_elbow = minf(min_elbow, a.bone_pos(Bn.ANTEBRACO_D).y)
		if i == 20:
			gap = a.palm(1).distance_to(v.nx.pos)
		if i > 25:
			max_yaw = maxf(max_yaw, absf(wrapf(m.yaw-PI,-PI,PI)))
	print("praia=",v.beach," palma ao centro ",gap," cotovelo ",min_elbow," desvio ",max_yaw)
	check(gap < 0.22 and gap > 0.05,"mão na bola")
	check(min_elbow > 0.036,"cotovelo fora do piso")
	check(max_yaw < 0.32,"tronco sem girar no chão")
	v.M = [[],[]]


func _jump(v: Volley, a: Athlete) -> void:
	for keys: Array in [v._spike_keys,v._block_keys,v._dig_keys,v._set_keys]:
		var m := Mover.new(a,Vector3.ZERO)
		m.act(keys)
		if keys in [v._spike_keys, v._block_keys]:
			m.leap(0.58,0.35)
		var ankle := 0.0
		var wrist := 0.0
		for i in 48:
			m.step(DT)
			a.advance(DT)
			if i > 5:
				for k in [Bn.PE_D,Bn.PE_E]:
					ankle = maxf(ankle,a.sk.get_bone_pose_rotation(k).angle_to(Quaternion.IDENTITY))
				for k in [Bn.MAO_D,Bn.MAO_E]:
					wrist = maxf(wrist,a.sk.get_bone_pose_rotation(k).angle_to(Quaternion.IDENTITY))
		print("animação ",keys.size()," tornozelo ",rad_to_deg(ankle)," punho ",rad_to_deg(wrist))
		check(ankle < 1.05,"tornozelo sem inversão no salto")
		check(wrist < 1.45,"punho sem inversão no toque")


func _control(v: Volley) -> void:
	Ctl.clear()
	v.t = 3.0
	Ctl.dir = Vector2.LEFT
	Ctl.gesture(Vector2(0.91, -0.36))
	v._read_control()
	check(v.press_k == "a" and v._aim().x > 0.8 and v._aim().y > 0.25, "gesto aponta sem mudar a corrida")
	Ctl.gesture(Vector2(0.91, -0.36))
	v.t += 0.16
	v._read_control()
	check(is_equal_approx(v.press_t, 3.0), "manter o gesto não repete o toque")
	Ctl.clear()
	for level in 3:
		v.dif = level
		var slow := v._chase_speed(Vector3.RIGHT, Vector2.ZERO)
		var mid := v._chase_speed(Vector3.RIGHT, Vector2(0.24,0))
		var full := v._chase_speed(Vector3.RIGHT, Vector2.RIGHT)
		check(slow < mid and mid < full and full < 7.61, "curso contínuo do analógico")
		check(v._chase_speed(Vector3.RIGHT, Vector2.LEFT) == slow, "ajuda não acelera no sentido errado")
	var qualities := []
	for level in 3:
		v.dif = level
		v.press_t = v.t - 0.36
		qualities.append(v._first_touch(0.82,false))
		v.press_t = -9.0
		check((v._first_touch(0.82,true)>0) == (level == 0), "manchete mantida só no fácil")
	check(qualities[0] > qualities[1] and qualities[1] > qualities[2], "precisão por dificuldade")
	v.dif = 0
	v.out = true
	check(v._first_touch(0.1,true) < 0 and v._leave_long(0), "sem defesa automática fora das linhas")
	v.press_t = v.t - 0.1
	check(not v._leave_long(0), "toque intencional tem prioridade")
	v.press_t = -9.0
	v.out = false
	v.dif = 1
	check(v._set_choice(Vector2(0.42,0.84)) == 2 and v._set_choice(Vector2(0.74,0.18)) == 3, "direção dominante no levantamento")
	for side: float in [-1.0,1.0]:
		v.bp = Vector3(0,v.NET+0.12,0.02*side)
		var incoming := Vector3(0,-5,side*14)
		var edge := v._wall(incoming,0.9,0.84)
		var center := v._wall(incoming,0.0,0.84)
		check(edge.x > center.x and edge.z*side < 0 and edge.y < 0, "desvio do bloqueio para a lateral")
		check(edge.length() < incoming.length()*0.75, "bloqueio absorve energia")
		var flight := v._rebound(edge)
		check(v._velocity(0).distance_to(edge)<0.0001, "sem ganho de velocidade na saída da mão")
		check(absf(v._bpos(flight).y - 0.11) < 0.0001, "rebote até o piso")

func _dialogue(v: Volley, a: Athlete, b: Athlete) -> void:
	var team := [Mover.new(a, Vector3.ZERO), Mover.new(b, Vector3.RIGHT * 12)]
	v.st = "ponto"
	v.live = true
	v.t = 25.0
	v.exchange(team[0], team, "ponto", [["Boa!", "Valeu!"]])
	check(not v.chatting(), "sem conversa à distância")
	team[1].p = Vector3.RIGHT * 1.3
	v.exchange(team[0], team, "ponto", [["Boa!", "Valeu!"]])
	check(v.chatting() and a.face.talking() and a._glance == b and b._glance == a, "giro dos olhares na pausa")
	v.t += 0.80
	v._timers[-1][1].call()
	check(b.face.talking(), "resposta do companheiro")
	v.st = "saque"
	check(not v.chatting(), "a reposição encerra a conversa")
