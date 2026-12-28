extends Node
## Mede a condução depois da pose, com o mesmo pé e a mesma bola que vão para a tela.

func _ready() -> void:
	var prefix := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			prefix = arg.substr(6)
	RenderingServer.render_loop_enabled = false
	AthleteBody.warm_up()
	var s := TeamSport.new()
	add_child(s)
	if not prefix.is_empty():
		Stage.sky(s,"dia",33.0)
		Stage.ground(s,"grama",Vector2(68,110))
	s.ev = Roster.event("fut_m")
	s.rng.seed = 302
	s.people = [Roster.person(s.ev,"BRA",2)]
	s._rules()
	s.live = true
	s.st = "jogo"
	s.phase = "play"
	var a := Cast.make(s.people[0], "futebol",false,302)
	s.add_child(a)
	a.set_process(false)
	seed(302)
	var m := Mover.new(a,Vector3.ZERO,PI)
	m._ph = 0.25
	m.data = {"s":0,"gk":false,"gap":0.36,"gv":3.0}
	s.all = [m]
	s.ath.append(a)
	s.own = m
	s.ctl = m
	s.ball = Gear.ball("futebol")
	s.add_child(s.ball)
	s.bp = Vector3(0,0.11,-0.36)
	s.cam = TvCam.new()
	s.add_child(s.cam)
	s.cam.eyes = s._eyes
	TvCam.mode = TvCam.FIRST
	var n := 0
	var visible := 0
	var worst := 0.0
	var bad := 0
	var dt := 1.0/60.0
	for i in 240:
		m.go(Vector3(0,0,-100),5.5)
		m.step(dt,true)
		s.own_t += dt
		s._place_ball(dt)
		a.advance(dt)
		var sim := s.bp
		s._after_pose(dt)
		s.cam.step(dt)
		var center := s.ball.position
		if not s.cam.subjective or not s.cam.global_transform.is_finite() or not center.is_finite() or center.y < 0.109 or sim != s.bp or center.distance_to(sim) > 0.17501:
			bad += 1
		# No quadro anterior o relógio pode estar a menos de meio passo
		# do impacto. Conte só o quadro em que o impulso zerou o tempo.
		if m.data.has("leva") and float(m.data.leva.t) == 0.0:
			if not is_equal_approx(float(m.data.get("toque",0.0)), Conducao.CONTACT_PEAK):
				bad += 1
			var toe := a.bone_pos(Athlete.Bn.DEDOS_PE_E if m.data["pe_toque"] == "pe_e" else Athlete.Bn.DEDOS_PE_D)
			n += 1
			worst = maxf(worst,center.distance_to(toe))
			if not prefix.is_empty() and n in [2,6,7]:
				for j in 2:
					await get_tree().process_frame
					RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg(prefix+"_%s.jpg"%n,0.96)
			if s.cam.is_position_in_frustum(center) and s.cam.is_position_in_frustum(s.goal_of(0)):
				visible += 1
			if toe.y < 0.0:
				bad += 1
	bad += _feet(s,m)
	bad += _penalty(s,m)
	if n < 5 or worst > 0.205 or visible != n:
		bad += 1
	print("Condução em 1ª pessoa: %d/%d toques em quadro com a meta, até %.3f m dos dedos ao centro da bola, %d falhas" % [visible,n,worst,bad])
	get_tree().quit(int(bad > 0))


## Amostra o último quadro antes de soltar a bola nas duas lateralidades.
func _feet(s: TeamSport, m: Mover) -> int:
	var bad := 0
	var a := m.a
	var dt := 1.0/60.0
	var radius := float(s.C.R)
	a.info = a.info.duplicate()
	for left in [true,false]:
		# O chute deve respeitar o pé inclusive em atletas de lateralidade cruzada.
		a.info["pe"] = "E" if left else "D"
		a.info["mao"] = "D" if left else "E"
		for kind: String in ["passe","chute"]:
			s.pend = {}
			m.release()
			m.p = Vector3.ZERO
			m.v = Vector3.ZERO
			m.yaw = PI
			m.go(m.p)
			s.bp = Vector3(0,radius,-0.36)
			# Cada montagem começa uma nova posse. O último impulso da corrida
			# pertence ao trecho anterior, mais de 20 m à frente do ponto reiniciado.
			s.gain(m)
			for i in 16:
				s.own_t += dt
				m.step(dt,true)
				s._place_ball(dt)
				a.advance(dt)
			if s.own != m:
				bad += 1
			# Na transição de uma condução viva para o gesto, testar também
			# o cancelamento da rolagem antes do próximo contato.
			m.data["leva"] = Conducao.rolando(Vector3.FORWARD*6.0,0.42)
			s._release(m,Vector3.FORWARD*12.0,kind,func(): pass)
			if m.data.get("pe_toque", "") != ("pe_e" if left else "pe_d"):
				bad += 1
			while float(s.pend.t) > dt:
				s.pend.t -= dt
				m.step(dt,true)
				s._place_ball(dt)
				a.advance(dt)
				s._after_pose(dt)
				if m.data.has("leva") or s.own != m:
					bad += 1
			var toe := a.bone_pos(Athlete.Bn.DEDOS_PE_E if left else Athlete.Bn.DEDOS_PE_D)
			var heel := a.bone_pos(Athlete.Bn.PE_E if left else Athlete.Bn.PE_D)
			var support := a.bone_pos(Athlete.Bn.PE_D if left else Athlete.Bn.PE_E)
			var contact := heel.lerp(toe,0.58) if kind=="passe" else toe
			var edge := contact.distance_to(s.ball.position)-radius
			print(kind," esquerda=",left," folga até o osso ",edge," m, tornozelo de apoio ",support.y," m")
			if edge > 0.085 or edge < -0.01 or support.y > 0.114 or support.distance_to(s.ball.position)<0.16 or toe.y < 0.0:
				bad += 1
	s.pend = {}
	m.release()
	s.hud = Hud.new()
	m.data["leva"] = Conducao.rolando(Vector3.FORWARD*6.0,0.42)
	s._cut(m,Vector3.FORWARD)
	if not m.data.cut.get("pedal",false):
		return bad + 1
	var clearance := 0.0
	var height := 0.0
	for i in 47:
		s._step_cut(dt)
		m.step(dt,true)
		s._place_ball(dt)
		a.advance(dt)
		s._after_pose(dt)
		if i == 0 and (m.data.has("leva") or s.own != m):
			bad += 1
		if m.data.has("cut") and not m.data.cut.has("push"):
			var toe := Athlete.Bn.DEDOS_PE_E if m.data.cut.side > 0 else Athlete.Bn.DEDOS_PE_D
			var lift := a.bone_pos(toe).y - 2.0 * radius
			if lift > clearance:
				clearance = lift
				height = a.bone_pos(Athlete.Bn.PE_D if toe == Athlete.Bn.DEDOS_PE_E else Athlete.Bn.PE_E).y
	print("Pedalada, folga sobre a bola ",clearance," m, tornozelo de apoio ",height," m")
	if clearance < 0.018 or height > 0.115 or m.data.has("cut_layer") or m.data.has("cut"):
		bad += 1
	s.hud.free()
	return bad


## A cobrança de desempate entrega a posse diretamente ao cobrador no exato
## quadro de início do chute. Nunca pode reaproveitar a trajetória do jogo.
func _penalty(s: TeamSport,m: Mover) -> int:
	var dt := 1.0 / 60.0
	m.data["leva"] = Conducao.rolando(Vector3.FORWARD*6.0,0.42)
	m.release()
	s.st = "pen"
	s.pend = {}
	s.own = null
	var spot := s.goal_of(0) * (1.0 - float(s._regulation().spot)/s.HL)
	s.kick = {"s":0,"m":m,"pos":spot,"tipo":"penalti"}
	s.pen = {"s":0,"m":m,"t":0.05,"fase":"corre","aim":0.38,"pw":0.55}
	m.p = spot + s._recuo(m,spot,"penalti")
	m.v = Vector3.ZERO
	m.go(m.p)
	m.yaw = PI
	var start := spot + Vector3.UP*float(s.C.R)
	s.bp = start
	s._pen_tick(dt)
	m.step(dt,true)
	s._place_ball(dt)
	var ok: bool = s.own == m and s.pen.fase == "chute" and s.pend.has("bola") and not m.data.has("leva") and s.bp.distance_to(start) < 0.001
	print("Pênalti após condução, bola na marca e posse do cobrador ",ok)
	return int(not ok)
