extends Node
## Cobranças de ambos os lados, sem depender da sorte do adversário.
## bash tools/run.sh football_flow_test [--anim] [--hz=60]
var dt := 1.0 / 60.0
var checks := 0
var failures := 0


func _ready() -> void:
	Cast.stub = true
	Sport.draw_anim = "--anim" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hz="):
			dt = 1.0 / clampf(float(arg.get_slice("=", 1)), 30.0, 120.0)
	for id in ["fut_m", "futsal_m", "areia_m"]:
		_run(id)
	print("Bola e reposições · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FALHA ", label)
		failures += 1


func _run(id: String) -> void:
	seed(42)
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
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s.live = true
	s._match()
	for side in 2:
		for action in ["saida", "tiro", "lateral", "escanteio"]:
			_restart(s, side, action)
	s.free()
	hud.free()


func _advance(s: TeamSport) -> void:
	s.t += dt
	s._tick(dt)
	if Sport.draw_anim:
		for actor: Athlete in s.ath:
			actor.tick(dt)
		s._after_pose(dt)


func _restart(s: TeamSport, side: int, action: String) -> void:
	var key := "%s %d %s" % [s.pitch, side, action]
	s._kickoff(side)
	if action == "saida":
		var radius := 9.15 if s.pitch == "campo" else (3.0 if s.pitch == "futsal" else 5.0)
		var nearest := 100.0
		for rival: Mover in s.M[1 - side]:
			nearest = minf(nearest, rival.dist(Vector3.ZERO))
		_check(nearest >= radius, "%s · rival a %.2f m" % [key, nearest])
		var mate := s._nearest(side, Vector3.ZERO, s.kick.m)
		_check(mate.dist(Vector3.ZERO) < (8.0 if s.pitch == "campo" else 4.8), key + " · opção de passe curto")
	else:
		var origin := Vector3(s.HW + 0.12, s.C.R, s.dz(side) * 1.3)
		if action == "tiro":
			origin = Vector3(s.dz(side) * (float(s.C.gw) + 0.8), s.C.R, -s.dz(side) * (s.HL + 0.15))
		elif action == "escanteio":
			origin = Vector3(0.0, s.C.R, s.dz(side) * (s.HL + 0.15))
		s.bp = origin
		s.bspin = Vector3.UP
		s._restart(side, origin, action)
		_check(s.bspin.is_zero_approx(), key + " · giro residual")
		if action == "escanteio":
			_check(absf(s.kick.pos.x) > s.HW - 0.8, key + " · cobrança na bandeira")
	var tk: Mover = s.kick.m
	var clock := 0.0
	var peak := 0.0
	while s.st == "parada" and clock < 16.0:
		var old := s.bp
		_advance(s)
		clock += dt
		peak = maxf(peak, s.bp.distance_to(old) / dt)
	_check(s.st == "jogo" and s.own == tk and s.fixo > 0.0, key + " · espera a cobrança")
	if s.own != tk:
		return
	var hands := action == "tiro" and s.pitch != "campo"
	var throwing := action == "lateral" and s.pitch != "futsal"
	_check(bool(tk.data.get("caught", false)) == hands, key + " · goleiro repõe pela mão só na quadra ou praia")
	if throwing:
		_check(absf(tk.p.x) >= s.HW, key + " · cobrador atrás da linha")
	for frame in ceili(0.60 / dt):
		var old := s.bp
		_advance(s)
		peak = maxf(peak, s.bp.distance_to(old) / dt)
	var mark: Vector3 = s.kick.pos
	mark.y = float(s.C.R)
	if not hands and not throwing:
		_check(s.bp.distance_to(mark) < 0.005, key + " · bola parada na marca")
	else:
		_check(s.bp.y > 0.85, key + " · bola nas mãos %.2f m" % s.bp.y)
		if Sport.draw_anim:
			var palms := tk.a.palm(0).lerp(tk.a.palm(1), 0.5)
			var error := s.ball.position.distance_to(palms)
			_check(error < 0.15, "%s · distância das mãos %.2f m" % [key, error])
	_check(peak <= 21.0, "%s · retorno sem salto %.1f m/s" % [key, peak])
	var mate := s._nearest(side, tk.p, tk)
	s._pass(tk, mate)
	var drift := 0.0
	while not s.pend.is_empty() and clock < 19.0:
		_advance(s)
		clock += dt
		if not s.pend.is_empty():
			drift = maxf(drift, s.bp.distance_to(mark))
	if not hands and not throwing:
		_check(drift < 0.005, "%s · bola andou %.2f m antes do toque" % [key, drift])
	_check(s.pend.is_empty() and s.own == null and s.bv.is_finite() and s.bv.length() > 2.0, key + " · passe sai em jogo")
	_check(s.safe < 0.6, key + " · defesa pode reagir")
	print("COBRANÇA %s · %.2f s, pico %.2f m/s" % [key,clock,peak])
