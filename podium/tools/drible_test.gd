extends Node
## Roleta, chapéu e caneta: a bola acompanha o gesto, passa por cima ou por baixo do marcador e o atleta segue com ela.
## bash tools/run.sh drible_test
## Fotos: SEM_TORCIDA=1 RES=360x400 bash tools/run.sh --foto drible_test --out=/tmp/drible --d=roleta [--ang=60]
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FALHA ", label)
		failures += 1


func _ready() -> void:
	var args := {}
	for q in OS.get_cmdline_user_args():
		if "=" in q:
			args[q.trim_prefix("--").get_slice("=", 0)] = q.get_slice("=", 1)
	var foto := args.has("out")
	Cast.stub = not foto
	Sport.draw_anim = true
	for id: String in ["fut_m"] if foto else ["fut_m", "fut_f", "areia_m", "futsal_m"]:
		await _run(id, args)
	print("Dribles · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _run(id: String, args: Dictionary) -> void:
	var ev := Roster.event(id)
	var s := TeamSport.new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 42), hud, 119)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	if OS.has_environment("SEM_TORCIDA"):
		for n in s.find_children("*", "MultiMeshInstance3D", true, false):
			(n as Node3D).hide()
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s.live = true
	s._match()
	hud.hide()
	for d: String in str(args.get("d", "roleta,chapeu,caneta")).split(","):
		for lado: int in [1] if args.has("out") else [1, -1]:
			await _drible(s, "%s %s %d" % [id, d, lado], d, lado, args)
	s.free()
	hud.free()


func _drible(s: TeamSport, nome: String, d: String, lado: int, args: Dictionary) -> void:
	var m: Mover = s.M[0][3 if s.M[0].size() > 5 else 2]
	var o: Mover = s.M[1][2]
	s._kickoff(0)
	s.st = "jogo"
	s.fixo = 0.0
	s.shot = {}
	s.pend = {}
	s.lock = 0.0
	var n := 0
	for q: Mover in s.all:
		q.release()
		q.data["stun"] = 0.0
		q.data["cool"] = 0.0
		if q != m and q != o:
			q.p = Vector3(-s.HW + 2.0 + n * 1.2, 0, s.HL * 0.7)
			q.v = Vector3.ZERO
			q.go(q.p)
			n += 1
	m.p = Vector3(0, 0, 3.0)
	m.yaw = PI
	m.v = Vector3(0, 0, -3.6)
	m.go(m.p + Vector3(0, 0, -9), 4.2)
	m.face = m.p + Vector3(0, 0, -9)
	o.p = Vector3(0.1, 0, -1.8)
	o.v = Vector3(1.6, 0, 0)
	o.yaw = 0.0
	o.face = m.p
	s.bp = m.p + Vector3(0, float(s.C["R"]), -0.4)
	s.bv = Vector3.ZERO
	s.last = m
	s.gain(m)
	s.ctl = m
	for k in 40:
		s.t += DT
		o.go(o.p)
		m.go(m.p + Vector3(0, 0, -5), 4.2)
		m.face = m.p + Vector3(0, 0, -9)
		m.step(DT)
		o.step(DT)
		s._place_ball(DT)
		m.a.tick(DT)
		o.a.tick(DT)
	o.p = m.p + Vector3(0.05, 0, -1.55 if d != "chapeu" else -1.7)
	o.goal = o.p
	var giro := 0.0
	var y0 := m.yaw
	var pior := 0.0
	var alto := 0.0
	var passou := false
	var longe := 0.0
	match d:
		"roleta": DribleCampo.roleta(s, m, lado)
		"chapeu": DribleCampo.chapeu(s, m, Vector3(0, 0, -1))
		_:
			seed(1)
			for k in 60:
				if DribleCampo.caneta(s, m, Vector3(0, 0, -1)):
					passou = true
					break
			s._knock(m, Vector3(0, 0, -1))
	if d == "caneta":
		_check(passou, nome + " · a bola nunca achou as pernas abertas")
	var y_no_corpo := 9.0
	for k in 110:
		s.t += DT
		o.go(o.p)
		if s.own == m:
			s._step_cut(DT)
			if not m.data.has("cut"):
				m.go(m.p + Vector3(0, 0, -5), 5.0)
				m.face = m.p + Vector3(0, 0, -9)
		else:
			var q := [s.bp, s.bv, s.bspin]
			s._advance_ball(q, DT)
			s.bp = q[0]
			s.bv = q[1]
			m.go(s.receive_at if d == "chapeu" else s.bp, 7.0)
			m.face = s.bp
			if Vector2(s.bp.x - o.p.x, s.bp.z - o.p.z).length() < 0.35:
				y_no_corpo = minf(y_no_corpo, s.bp.y) if d == "chapeu" else (maxf(y_no_corpo, s.bp.y) if y_no_corpo < 5.0 else s.bp.y)
		m.step(DT)
		o.step(DT)
		s._place_ball(DT)
		m.a.tick(DT)
		o.a.tick(DT)
		s._after_pose(DT)
		giro += absf(wrapf(m.yaw - y0, -PI, PI))
		y0 = m.yaw
		alto = maxf(alto, s.bp.y)
		if s.own == m and d == "roleta":
			longe = maxf(longe, m.dist(s.bp))
		if args.has("out") and k in ([2, 8, 14, 20, 26, 32, 38, 44, 52, 60] if d == "roleta" else [1, 6, 12, 20, 28, 38, 48, 58, 70, 84]):
			var g := deg_to_rad(float(args.get("ang", "70")))
			var olha := (m.p + o.p) * 0.5 + Vector3.UP * 0.9 if d != "roleta" else m.p + Vector3.UP * 0.75
			s.cam.place(olha + Vector3(sin(g), 0.20, -cos(g)).normalized() * (5.6 if d != "roleta" else 4.0), olha, 40)
			for x in 2:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%03d.jpg" % [args["out"], d, k], 0.92)
	if OS.has_environment("DBG"):
		print(nome, " giro ", rad_to_deg(giro), " alto ", alto, " no corpo ", y_no_corpo, " longe ", longe)
	match d:
		"roleta":
			_check(giro > TAU * 0.93, "%s · girou %.0f°" % [nome, rad_to_deg(giro)])
			_check(longe < 0.75, "%s · bola a %.2f m" % [nome, longe])
			_check(not m.data.has("cut"), nome + " · terminou")
		"chapeu":
			_check(alto > 2.1 and alto < 3.0, "%s · subiu %.2f m" % [nome, alto])
			_check(y_no_corpo > 1.9, "%s · passou a %.2f m sobre o marcador" % [nome, y_no_corpo])
		"caneta":
			_check(y_no_corpo < 0.55, "%s · passou a %.2f m do chão" % [nome, y_no_corpo])
