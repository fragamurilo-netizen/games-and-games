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
	s.trail = Trail.new(0.06,Color.WHITE,14)
	s.add_child(s.trail)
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
		if absf(float(m.data.get("toque",0.0))-0.08) < dt*0.5:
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
	if n < 5 or worst > 0.205 or visible != n:
		bad += 1
	print("Condução em 1ª pessoa: %d/%d toques em quadro com a meta, até %.3f m dos dedos ao centro da bola, %d falhas" % [visible,n,worst,bad])
	get_tree().quit(int(bad > 0))
