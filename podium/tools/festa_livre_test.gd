extends Node
## O atleta na mão de quem joga depois do gol e depois da vitória.
## bash tools/run.sh festa_livre_test
var dt := 1.0 / 60.0
var checks := 0
var failures := 0


func _ready() -> void:
	Cast.stub = true
	Sport.draw_anim = true
	_gol()
	for id in ["fut_m", "volei_m", "basq_f", "100m", "judo_m", "tenis_m"]:
		if not Roster.event(id).is_empty():
			_vitoria(id)
	Sport.draw_anim = false
	print("Festa na mão de quem joga · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FALHA ", label)
		failures += 1


func _arma(id: String) -> Sport:
	seed(7)
	var ev := Roster.event(id)
	var s: Sport = load("res://scripts/sports/%s.gd" % ev["script"]).new()
	var hud := Hud.new()
	add_child(s)
	s.add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 7), hud, 21)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = false
	Ctl.dir = Vector2.ZERO
	return s


func _aperta(b: String) -> void:
	Ctl._prev.erase(b)
	Ctl._now[b] = true


func _solta() -> void:
	Ctl._now.clear()
	Ctl._prev.clear()


func _gol() -> void:
	var s := _arma("fut_m") as TeamSport
	s.cine.cala = true
	s.phase = "play"
	s.live = true
	for modo in ["sozinho", "corre", "festas"]:
		s._kickoff(0)
		s.st = "jogo"
		var m: Mover = s.M[0][9]
		m.p = Vector3(3, 0, s.dz(0) * (s.HL - 12.0))
		s.last = m
		s.own = null
		s.bp = s.goal_of(0) + Vector3(0, 0.6, s.dz(0) * 0.5)
		s._goal_in(0)
		var de := m.p
		var tempo := 0.0
		var feitas := {}
		while s.st == "gol" and tempo < 20.0:
			Ctl.dir = Vector2.ZERO
			if modo != "sozinho" and tempo > 0.6 and tempo < 3.0:
				Ctl.dir = Vector2(-1, 0)
			if modo == "festas":
				for q: Array in [[1.6, "x"], [5.0, "y"], [8.4, "b"]]:
					if tempo >= q[0] and tempo < float(q[0]) + dt:
						_aperta(q[1])
			s.t += dt
			s._tick(dt)
			m.a.tick(dt)
			_solta()
			if s.comemora.t0 >= 0.0:
				feitas[s.comemora.festa] = true
			tempo += dt
		match modo:
			"sozinho":
				_check(not s.comemora.livre, "gol · sem comando a festa é a dele")
				_check(tempo > 6.0 and tempo < 9.0, "gol · festa sozinha durou %.1f s" % tempo)
			"corre":
				_check(s.comemora.livre, "gol · a alavanca assume o artilheiro")
			"festas":
				_check(feitas.has("joelhos") and feitas.has("ceu") and feitas.has("coracao"), "gol · três festas pedidas: %s" % [feitas.keys()])
				_check(tempo > 10.5 and tempo < 18.5, "gol · festa comandada durou %.1f s" % tempo)
	# quem manda para a esquerda da tela vê o atleta ir para a esquerda
	s.free()


func _vitoria(id: String) -> void:
	var s := _arma(id)
	s.phase = "play"
	if "live" in s:
		s.set("live", true)
	var w: Athlete = s.athlete_of(s.me)
	if s is Duel:
		s.log_txt = [["x", true]]
		w = s.home[0]
	else:
		s.results = [{"p": s.P(), "txt": "1"}]
	var c := s.cine
	Diretor.force = false
	c.festa = null
	c._fechou = 1
	c._vencedor()
	_check(c.solta != null, id + " · a vitória dá o atleta a quem joga")
	if c.solta == null:
		s.free()
		return
	w = c.solta.a
	var de := Vector3.ZERO
	var maior := 0.0
	var longe := 0.0
	var pose := false
	var tempo := 0.0
	while c.estado == "vencedor" and tempo < 25.0:
		Ctl.dir = Vector2(1.0 if tempo < 2.2 else -1.0, 0.3).normalized() if tempo > 1.0 and tempo < 3.5 else Vector2.ZERO
		if tempo >= 4.0 and tempo < 4.0 + dt:
			_aperta("y")
		c.hold(dt)
		_solta()
		if c.solta.ativo:
			if de == Vector3.ZERO:
				de = w.global_position
			longe = maxf(longe, w.global_position.distance_to(de))
			maior = maxf(maior, c.solta._v.length())
			pose = pose or c.solta._pose == "ceu"
		tempo += dt
	_check(maior > 2.5, "%s · correu a %.1f m/s" % [id, maior])
	_check(longe > 0.8 and longe <= float(FestaLivre.RAIO[c.solta._script]) * 2.0 + 0.2, "%s · andou %.1f m" % [id, longe])
	_check(pose, id + " · fez a festa do botão")
	_check(c.estado == "resultado", id + " · a transmissão segue depois (%.1f s)" % tempo)
	s.free()
