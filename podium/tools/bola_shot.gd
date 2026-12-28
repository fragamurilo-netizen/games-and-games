extends Node
## Lances do futebol armados de propósito, em grade: uma linha por lance, no mesmo código que o jogo usa.
## bash tools/run.sh --foto bola_shot --j=passe,passe_corre,chute,chute_corre,falta,conducao,dominio,corte --out=/tmp/b.jpg [--n=10 --dt=0.08 --ang=80 --w=260]
## --diz=1 escreve onde estão a bola e o pé; sem tela serve para conferir o contato em números.
const J := {"passe": 0.0, "passe_corre": 5.0, "chute": 1.0, "chute_corre": 5.6, "lado": 4.0, "falta": 0.0, "conducao": 6.0, "conducao_leve": 3.0, "dominio": 0.0, "peito": 0.0, "coxa": 0.0, "peito_corre": 3.4, "dominio_corre": 4.0, "corte": 4.5, "pedalada": 4.5}


func _ready() -> void:
	var a := {"j": "passe,chute", "out": "/tmp/b.jpg", "n": "10", "dt": "0.08", "ang": "80", "w": "260", "dist": "6", "ev": "fut_m", "q": "1", "cx": "1.2", "sd": "1", "alto": "0.95"}
	for x in OS.get_cmdline_user_args():
		if "=" in x:
			a[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Gfx.apply(int(a["q"]))
	Borrao.nivel = 0
	get_viewport().mesh_lod_threshold = 5.0 if int(a["q"]) <= 1 else 1.0
	var ev: Dictionary = Roster.event(str(a["ev"]))
	var hud := Hud.new()
	add_child(hud)
	var s: TeamSport = load("res://scripts/sports/team.gd").new()
	add_child(s)
	s.set_process(false)
	hud.sport = s
	hud.set_process(false)
	hud.visible = false
	s.setup(ev, Roster.make(ev, "BRA", int(a["sd"])), hud, 77 + int(a["sd"]))
	Cast.wait(Cast.start(s.specs()))
	s.build()
	if int(a["q"]) <= 1:
		load("res://tools/play_test.gd")._limpa(s, 2.0)
	Ctl.clear()
	Ctl.bot_on = true
	while s.st != "jogo" and s.t < 60.0:
		Ctl.poll()
		Sport.draw_anim = false
		s.step(1.0 / 60.0)
	Sport.draw_anim = true
	Ctl.bot_on = false
	Ctl.clear()
	var n := int(a["n"])
	var cw := int(a["w"])
	var ch := int(cw * float(a["cx"]))
	var names := str(a["j"]).split(",")
	var g := Image.create(cw * n, ch * names.size(), false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var sg := s.dz(0)
	for r in names.size():
		var nome: String = names[r]
		var m: Mover = s.M[0][8]
		var alvo: Mover = s.M[0][9]
		s.st = "jogo"
		s.pend = {}
		s.fixo = 0.0
		s.kick = {}
		s.charge = -1.0
		for o: Mover in s.all:
			o.release()
			o.y = 0.0
			o.v = Vector3.ZERO
			o.data.erase("cut")
			o.p = Vector3(30.0 + float(o.data["i"]), 0, -sg * 40.0)
			o.go(o.p)
		var d := Vector3(0, 0, sg)
		var v: float = J[nome]
		var p0 := Vector3(0, 0, sg * 20.0)
		m.p = p0
		m.yaw = atan2(d.x, d.z)
		alvo.p = p0 + Vector3(9.0, 0, sg * (7.0 if nome != "lado" else 0.0))
		alvo.go(alvo.p)
		# Cada linha começa em posse, sem resgatar a bola do lance anterior.
		s.rcv = null
		s.bp = p0 + d * 0.40 + Vector3.UP * float(s.C.R)
		s.bv = Vector3.ZERO
		s.bspin = Vector3.ZERO
		s.gain(m)
		s.ctl = alvo
		if nome == "falta":
			s.kick = {"s": 0, "pos": p0, "m": m, "tipo": "falta"}
			s.fixo = 5.0
			m.p = p0 + s._recuo(m, p0, "falta")
			m.face = p0
			s.bp = p0 + Vector3.UP * 0.11
		if nome.begins_with("dominio"):
			s.own = null
			s.bp = m.p + Vector3(0.9, 0.11, sg * 4.6)
			s.bv = (m.p - s.bp).normalized() * 11.0
			s.bv.y = 0.0
			s.rcv = m
			s.last = alvo
		if nome in ["peito", "coxa", "peito_corre"]:
			s.own = null
			s.rcv = m
			s.last = alvo
		for i in 70:
			m.top = maxf(v, 0.1)
			m.goal = m.p + d * 3.0 * minf(v, 1.0)
			if nome != "falta":
				m.face = m.p + d * 5.0
			if nome.begins_with("dominio"):
				m.watch = s.bp
				m.step(1.0 / 60.0, true)
				m.a.tick(1.0 / 60.0)
				if i == 69 and v > 0.0:
					s.bp = m.p + Vector3(5.0, 0.11, sg * 2.4)
					s.bv = (m.p + d * v * 0.45 - s.bp).normalized() * 11.0
					s.bv.y = 0.0
				continue
			_quadro(s, m)
		if nome in ["peito", "coxa", "peito_corre"]:
			# lançamento de 20 m que chega na altura pedida, já perto
			var h := 0.86 if nome == "coxa" else 1.28
			var de := m.p + Vector3(6.0, 0.11, sg * 20.0)
			s.bspin = Vector3.UP.cross(d) * 24.0
			s.bv = s._launch_v(de, m.p + d * (0.42 + v * 0.3) + Vector3.UP * h, 1.5, s.bspin)
			var q := [de, s.bv, s.bspin]
			for i in 72:
				s._advance_ball(q, 1.0 / 60.0)
			s.bp = q[0]
			s.bv = q[1]
			s.bspin = q[2]
			s.own = null
			s.rcv = m
			s.last = alvo
			m.watch = s.bp
		var gol := s.goal_of(0)
		match nome:
			"passe", "passe_corre", "lado": s._pass(m, alvo)
			"chute", "chute_corre", "falta": s._shoot(m, 0.7, 0.5)
			"corte": s._cut(m, d.cross(Vector3.UP))
			"pedalada":
				s.ctl = m
				s._cut(m, d)
		var tt := 0.0
		for c in n:
			var fim := 0.02 if c == 0 else tt + float(a["dt"])
			while tt < fim:
				tt += 1.0 / 60.0
				if not m.busy():
					m.goal = m.p + d * maxf(v, 0.0) * 2.0
				_quadro(s, m)
				if a.has("diz") and int(a["diz"]) > 1:
					_diz(s, m, nome, tt)
			if a.has("diz") and int(a["diz"]) == 1:
				_diz(s, m, nome, tt)
			if DisplayServer.get_name() == "headless":
				continue
			var an := deg_to_rad(float(a["ang"])) + atan2(d.x, d.z)
			var f := Vector3(m.p.x, float(a["alto"]) + m.y * 0.5, m.p.z)
			cam.look_at_from_position(f + Vector3(sin(an), 0.10, cos(an)) * float(a["dist"]), f)
			cam.make_current()
			await get_tree().process_frame
			await get_tree().process_frame
			var im := get_viewport().get_texture().get_image()
			var k := float(ch) / im.get_height()
			im.resize(int(im.get_width() * k), ch, Image.INTERPOLATE_LANCZOS)
			im.convert(Image.FORMAT_RGB8)
			g.blit_rect(im, Rect2i((im.get_width() - cw) / 2, 0, cw, ch), Vector2i(c * cw, r * ch))
		if gol == Vector3.INF:
			break
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	g.save_jpg(str(a["out"]), 0.88)
	print("ok ", a["out"])
	OS.kill(OS.get_process_id())   # sair da placa de vídeo por software às vezes trava


func _diz(s: TeamSport, m: Mover, nome: String, tt: float) -> void:
	var e := m.a.bone_pos(Athlete.Bn.PE_E)
	var d := m.a.bone_pos(Athlete.Bn.PE_D)
	print("%s %.3f falta=%.3f bola=%.2v pé_e=%.2v (%.2f) pé_d=%.2v (%.2f) p=%.2v v=%.1f yaw=%.0f %s" % [nome, tt, float(s.pend.get("t", -1.0)), s.ball.position, e, e.distance_to(s.ball.position), d,
		d.distance_to(s.ball.position), m.p, m.v.length(), rad_to_deg(m.yaw), m.lance.nome if m.lance != null else ""])


## Um quadro só do movimento e da bola: sem robô, sem relógio, sem os outros jogadores pensando.
func _quadro(s: TeamSport, m: Mover) -> void:
	var dt := 1.0 / 60.0
	s.t += dt
	s.own_t += dt
	if not s.pend.is_empty() and s.pend.get("m") == m:
		s.pend["t"] = float(s.pend["t"]) - dt
		if float(s.pend["t"]) <= 0.0:
			var f: Callable = s.pend["f"]
			s.pend = {}
			f.call()
	if s.own == m:
		s._step_cut(dt)
	s._step_one(m, dt)
	if s.own == null:
		var q := [s.bp, s.bv, s.bspin]
		s._advance_ball(q, dt)
		s.bp = q[0]
		s.bv = q[1]
		s.bspin = q[2]
		if s.rcv == m and m.dist(s.bp) < 0.62 and s.bp.y < s.reach_h():
			s.gain(m)
	s._place_ball(dt)
	m.a.tick(dt)
	s._after_pose(dt)
