extends Node
## Voleio, tesoura e bicicleta: começo do lance, contato do pé com a bola, saída para o gol e volta do corpo.
## bash tools/run.sh lance_alto_test
## Fotos: SEM_TORCIDA=1 RES=360x400 bash tools/run.sh --foto lance_alto_test --out=/tmp/alto --tipo=bicicleta [--lado=1] [--ang=75]
const DT := 1.0 / 60.0
const FOTOS := [0, 8, 16, 21, 24, 28, 34, 40, 50, 64, 84, 104]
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
	for id: String in ["fut_m"] if foto else str(args.get("ev", "fut_m,fut_f,areia_m,futsal_m")).split(","):
		await _run(id, args)
	print("Lances altos · %d verificações, %d falhas" % [checks, failures])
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
	for tipo: String in [str(args["tipo"])] if args.has("tipo") else ["voleio", "tesoura", "bicicleta"]:
		if tipo == "bicicleta" and s.pitch == "futsal":
			continue
		for lado: int in [int(args.get("lado", "-1"))] if args.has("out") else [-1, 1]:
			await _lance(s, id, tipo, lado, args)
	s.free()
	hud.free()


func _lance(s: TeamSport, id: String, tipo: String, lado: int, args: Dictionary) -> void:
	var nome := "%s %s %d" % [id, tipo, lado]
	var m: Mover = s.M[0][3 if s.M[0].size() > 5 else 2]
	var gol := s.goal_of(0)
	var rumo := signf(gol.z)
	s._kickoff(0)
	s.st = "jogo"
	s.fixo = 0.0
	s.shot = {}
	s.pend = {}
	s.own = null
	s.lock = 0.0
	var n := 0
	for o: Mover in s.all:
		o.release()
		o.data["stun"] = 0.0
		if o != m:
			o.p = Vector3(-s.HW + 2.0 + n * 1.5, 0, -gol.z * 0.6)
			o.v = Vector3.ZERO
			o.go(o.p)
			n += 1
	m.p = Vector3(0.6, 0, gol.z - rumo * 8.5)
	m.v = Vector3.ZERO
	m.go(m.p)
	m.yaw = (0.0 if rumo > 0.0 else PI) + (PI if tipo == "bicicleta" else 0.0)
	m.face = m.p + Vector3(sin(m.yaw), 0, cos(m.yaw)) * 5.0
	for k in 12:
		m.step(DT)
		m.a.tick(DT)
	# bola cruzada que passa pelo ponto do contato em 0,5 s
	var k_ := m.a.hip_h / 0.95
	var h := {"voleio": 0.75, "tesoura": 1.24, "bicicleta": 1.92}[tipo] as float
	var dir := Vector3(-rumo, 0, 0)
	var c := m.p + dir * (0.5 * -lado) + Vector3(0, h * k_, rumo * 0.25)
	if tipo == "bicicleta":
		c = m.p + Vector3(-lado * 0.1 * rumo, h * k_, 0.0)
	var T := 0.62
	s.bp = c + Vector3(6.5, 0.9, rumo * 2.0)
	s.bv = (c - s.bp) / T + Vector3(0, 4.9 * T, 0)
	s.bspin = Vector3.ZERO
	s.ctl = m
	s.last = s.M[0][1]
	s.rcv = null
	s.shots += 1
	Ctl.clear()
	Ctl.bot_on = false
	Ctl._now["x"] = true
	Ctl._prev["x"] = true
	var veio := ""
	var tc := -1
	var pior := 9.0
	var antes := Vector3.ZERO
	for k in 260:
		s.t += DT
		antes = s.bp
		if s.own == null and veio == "":
			s._free_ball(DT)
		elif s.own != null:
			if not s.pend.is_empty():
				s.pend["t"] = float(s.pend["t"]) - DT
				if float(s.pend["t"]) <= 0.0:
					var f: Callable = s.pend["f"]
					s.pend = {}
					f.call()
					tc = k
		elif tc >= 0 and k < tc + 40:
			_voa(s)
		if veio == "" and m.data.has("alto_lance"):
			veio = str(m.data["alto_lance"]["tipo"])
			n = 0
		m.step(DT)
		s._place_ball(DT)
		m.a.tick(DT)
		if veio != "" and (tc < 0 or k <= tc + 1):
			for b: int in [Athlete.Bn.PE_E, Athlete.Bn.PE_D]:
				pior = minf(pior, m.a.bone_pos(b).distance_to(s.bp))
			if OS.has_environment("DBG") and tc < 0 and s.own == m:
				print("  ", s.bp, " corpo ", m.p, " E ", m.a.bone_pos(Athlete.Bn.PE_E), " D ", m.a.bone_pos(Athlete.Bn.PE_D), " sg ", m.data.get("alto_lance", {}).get("sg"))
		if veio != "" and args.has("out"):
			if n in FOTOS:
				var g := deg_to_rad(float(args.get("ang", "75")))
				var olha := m.p + Vector3.UP * (1.0 if tipo != "bicicleta" else 1.15)
				s.cam.place(olha + Vector3(sin(g), 0.12, cos(g) * rumo).normalized() * 4.4, olha, 38)
				for x in 2:
					await get_tree().process_frame
					RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg("%s_%s_%03d.jpg" % [args["out"], tipo, n], 0.92)
			n += 1
		if veio != "" and tc >= 0 and not m.busy():
			break
		if veio == "" and k > 60:
			break
	_check(veio == tipo, "%s · começou como '%s'" % [nome, veio])
	_check(tc >= 0, "%s · a bola saiu" % nome)
	if OS.has_environment("DBG"):
		print(nome, " veio ", veio, " mirando ", m.a.info.get("mao"), " tc ", tc, " pé ", pior)
	_check(pior < 0.30, "%s · pé a %.2f m da bola" % [nome, pior])
	_check(int(s.stats.get("voleios" if tipo != "bicicleta" else "bicicletas", [0, 0])[0]) > 0, "%s · estatística" % nome)
	_check(not m.busy(), "%s · voltou a jogar" % nome)
	_check(m.y < 0.02, "%s · no chão" % nome)


func _voa(s: TeamSport) -> void:
	var q := [s.bp, s.bv, s.bspin]
	s._advance_ball(q, DT)
	s.bp = q[0]
	s.bv = q[1]
