extends Node
## Ponte aérea, flutuante, passo europeu e arremesso recuando: encontro no alto, bola na mão e aproveitamento.
## bash tools/run.sh basquete_lances_test
## Fotos: SEM_TORCIDA=1 RES=360x400 bash tools/run.sh --foto basquete_lances_test --out=/tmp/bq --l=ponte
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
	Sport.draw_anim = foto or "--anim" in OS.get_cmdline_user_args()
	for id: String in ["basq_m"] if foto else ["basq_m", "basq_f", "b3_m"]:
		await _run(id, args)
	print("Lances do basquete · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _run(id: String, args: Dictionary) -> void:
	var ev := Roster.event(id)
	var s := Basket.new()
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
	Ctl.bot_on = true
	s.phase = "play"
	s.live = true
	s._match()
	hud.hide()
	for l: String in str(args.get("l", "ponte,flutuante,europeu,recuo")).split(","):
		var ok := 0
		var fim := 0
		var n := 1 if args.has("out") else 24
		for i in n:
			var r: int = await _lance(s, l, i, args)
			ok += int(r == 2)
			fim += int(r > 0)
		print("%s %s · %d de %d terminaram, %d cestas" % [id, l, fim, n, ok])
		if not args.has("out"):
			_check(fim >= n * 0.9, "%s %s · só %d de %d chegaram ao aro" % [id, l, fim, n])
			var faixa: Array = {"ponte": [0.70, 1.0], "flutuante": [0.20, 0.85], "europeu": [0.45, 1.0], "recuo": [0.15, 0.80]}[l]
			_check(ok >= n * float(faixa[0]) and ok <= n * float(faixa[1]) + 0.5, "%s %s · %d cestas em %d" % [id, l, ok, n])
	if not args.has("out"):
		_floater_context(s, id)
		_handoff(s, id)
	s.free()
	hud.free()


## No cruzamento dos atletas, a projeção do passe no piso pode
## coincidir com a mão. Conferir a trajetória física até o peito.
func _handoff(s: Basket, id: String) -> void:
	for start: Vector3 in [Vector3(0, 0.45, -4.0), Vector3(0.015, 2.25, -4.0)]:
		var target := Vector3(0, 1.35, -4.0)
		var speed := s._launch_v(start, target, start.x / 13.5)
		_check(speed.is_finite() and speed.length() < 9.0, id + " · velocidade na entrega curta")
		var flight := [start, speed]
		s._advance_ball(flight, 0.12)
		_check((flight[0] as Vector3).distance_to(target) < 0.01, id + " · entrega chega ao peito")


## Mesma distância e mesmos atributos. Só mudam a direção e a guarda.
func _floater_context(s: Basket, id: String) -> void:
	var m: Mover = s.M[0][0]
	var g := s.goal_of(0)
	var to_rim := Vector3(0, 0, signf(g.z))
	m.p = g - to_rim * 3.0
	for o: Mover in s.M[1]:
		o.p = m.p + Vector3.LEFT * 5.0
	var defender: Mover = s.M[1][0]
	defender.y = 0.0
	defender.data["blk"] = 0.0
	defender.data["stun"] = 0.0
	defender.stance = "base"
	var free := BasqueteLances.floater_accuracy(s, m)
	defender.p = m.p - to_rim * 1.1
	var behind := BasqueteLances.floater_accuracy(s, m)
	defender.p = m.p + to_rim * 1.1
	var ahead := BasqueteLances.floater_accuracy(s, m)
	defender.stance = "marca"
	var challenged := BasqueteLances.floater_accuracy(s, m)
	_check(free > behind and behind > ahead and ahead > challenged, id + " · direção e contestação do flutuante")
	var state := s.rng.state
	var goal := s.goal_of(0)
	var from := m.p + Vector3.UP * 2.35
	var normal := s.aim_at(from, goal, free, 0.0)
	s.rng.state = state
	var flight := s._time_for(m.dist(goal))
	var ratio := (flight + 0.26) / flight
	var high := s.aim_at(from, goal, free, 0.0, ratio)
	var center := goal + Vector3.UP * s.RIM
	_check(absf(high.distance_to(center) - normal.distance_to(center) * ratio) < 0.00001, id + " · erro de soltura no arco alto")
	s.rng.state = state


## 0 não saiu, 1 arremessou, 2 cesta.
func _lance(s: Basket, l: String, i: int, args: Dictionary) -> int:
	var gol := s.goal_of(0)
	var back := -signf(gol.z)
	s._kickoff(0)
	s.st = "jogo"
	s.st_t = 0.0
	s.fixo = 0.0
	s.shot = {}
	s.pend = {}
	s.ar = {}
	s.clear_need = false
	s.poss = [0.0, 0.0]
	for q: Mover in s.all:
		q.release()
		q.leap(0.0, 0.0)
		q.y = 0.0
		q._j0 = -1.0
		q.data["stun"] = 9.0 if int(q.data["s"]) == 1 else 0.0
		q.data["cool"] = 0.0
		q.p = Vector3(-s.HW + 1.0 + int(q.data["i"]) * 0.9, 0, gol.z + back * 12.0) if not s.half else Vector3(-s.HW + 0.8 + int(q.data["i"]) * 0.7, 0, -0.8)
		q.v = Vector3.ZERO
		q.go(q.p)
	var m: Mover = s.M[0][0]
	var r: Mover = s.M[0][s.M[0].size() - 1]
	var lado := -1.0 if i % 2 == 0 else 1.0
	if l == "ponte":
		m.p = gol + Vector3(lado * 2.5, 0, back * (6.0 + 0.1 * i))
		r.p = gol + Vector3(-lado * (1.2 + 0.08 * i), 0, back * 3.9)
		r.v = (gol - r.p).normalized() * 4.6
		r.yaw = atan2(r.v.x, r.v.z)
	else:
		m.p = gol + Vector3(lado * (0.4 + 0.05 * i), 0, back * (3.6 if l != "recuo" else 5.2))
		if l == "europeu":
			m.v = (gol - m.p).normalized() * 5.0
		var o: Mover = s.M[1][0]
		o.data["stun"] = 0.0
		o.p = m.p + (gol - m.p).normalized() * 1.35
		o.p.x += 0.2 * lado
		o.yaw = PI if back < 0.0 else 0.0
	m.yaw = atan2(gol.x - m.p.x, gol.z - m.p.z)
	s.bp = m.p + Vector3(0, 1.1, 0) + Vector3(sin(m.yaw), 0, cos(m.yaw)) * 0.4
	s.bv = Vector3.ZERO
	s.last = m
	s.gain(m)
	s.ctl = s.M[0][1]
	s.tat.zera()
	match l:
		"ponte": BasqueteLances.ponte(s, m, r)
		"flutuante": BasqueteLances.flutuante(s, m)
		"europeu": s._layup(m, false)
		"recuo": s._shoot(m, 0.0, 0.72)
	var a0: int = s.pts[0]
	var saiu := false
	var k := 0
	var pior := 0.0
	while k < 240:
		s.t += DT
		if s.ar.is_empty() == false:
			BasqueteLances.passo_ponte(s, DT)
		if not s.pend.is_empty():
			s.pend["t"] = float(s.pend["t"]) - DT
			if float(s.pend["t"]) <= 0.0:
				var f: Callable = s.pend["f"]
				s.pend = {}
				f.call()
		s.lock -= DT
		if s.own == null:
			s._free_ball(DT)
		var antes := s.bp
		for q: Mover in [m, r, s.M[1][0]]:
			q.step(DT, Sport.draw_anim)
		s._place_ball(DT)
		if Sport.draw_anim:
			for q: Mover in [m, r, s.M[1][0]]:
				q.a.tick(DT)
			s._after_pose(DT)
		if s.own != null:
			pior = maxf(pior, antes.distance_to(s.bp))
		saiu = saiu or not s.shot.is_empty()
		if args.has("out") and k % 6 == 0 and k < 96:
			var c := r if l == "ponte" else m
			var olha := c.p.lerp(gol, 0.4) + Vector3.UP * 1.9
			s.cam.place(olha + Vector3(5.2, 0.6, back * 3.4), olha, 46)
			for x in 2:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg("%s_%s_%03d.jpg" % [args["out"], l, k], 0.92)
		if s.pts[0] > a0:
			if not args.has("out"):
				return 2
		elif saiu and s.shot.is_empty():
			break
		k += 1
	if OS.has_environment("DBG"):
		print(l, " ", i, " saiu ", saiu, " salto da bola ", pior)
	return 2 if s.pts[0] > a0 else int(saiu)
