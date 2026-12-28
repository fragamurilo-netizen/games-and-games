extends Node
## Basquete com alguém assistindo: bola ao alto, reposição depois da cesta e da lateral sem a bola voar, e a mão no
## arremesso (palma na bola até a soltura, bola acima da testa, braço esticado no fim).
## bash tools/run.sh basquete_etapas_test --ev=basq_m [--diz=1]
var dt := 1.0 / 60.0
var checks := 0
var failures := 0
var diz := false


func _ready() -> void:
	Athlete.lod = false          # mede a mão de perto; de longe a pose é calculada em parte dos quadros (ritmo_pose_test)
	Cast.stub = true
	Sport.draw_anim = true
	var provas := ["basq_m", "b3_m"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ev="):
			provas = Array(arg.get_slice("=", 1).split(","))
		diz = diz or arg.begins_with("--diz")
	for id: String in provas:
		_run(id)
	Sport.draw_anim = false
	print("Etapas do basquete · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FALHA ", label)
		failures += 1


func _run(id: String) -> void:
	seed(42)
	var ev := Roster.event(id)
	var s: Basket = load("res://scripts/sports/basket.gd").new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 42), hud, 119)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	s.cine.cala = true
	Ctl.clear()
	Ctl.bot_on = false
	s.phase = "play"
	s.live = true
	s._match()
	if not s.half:
		_ao_alto(s, id)
	for i in 4:
		_depois(s, id, i % 2, "fundo", i == 3)
		_depois(s, id, i % 2, "lateral", i == 3)
	for i in 3:
		_arremesso(s, id, i)
	s.free()
	hud.free()


func _passo(s: Basket) -> void:
	Ctl.poll()
	s.step(dt)


func _ao_alto(s: Basket, id: String) -> void:
	s.pts = [0, 0]
	s._kickoff(0)
	_check(str(s.kick["tipo"]) == "alto", id + " · começa na bola ao alto")
	var maior := 0.0
	var salto := 0.0
	var tt := 0.0
	var antes := s.bp
	while s.st == "parada" and tt < 8.0:
		_passo(s)
		tt += dt
		maior = maxf(maior, s.bp.distance_to(antes) / dt)
		antes = s.bp
		for m in (s.repoe as ReposicaoCesta)._pivos:
			salto = maxf(salto, m.y)
	if diz:
		print("%s ao alto · %.1f s, bola até %.1f m/s, salto %.2f m, toque a %.2f m" % [id, tt, maior, salto, antes.y])
	_check(s.st == "jogo" and tt < 4.5, id + " · a bola ao alto termina")
	_check(salto > 0.35 and antes.y > 2.9, id + " · os pivôs saltam e tocam no alto (%.2f, %.2f)" % [salto, antes.y])
	while s.own == null and tt < 12.0:
		_passo(s)
		tt += dt
	_check(s.own != null, id + " · alguém domina o desvio")


func _depois(s: Basket, id: String, lado: int, tipo: String, pressa: bool) -> void:
	var nome := "%s %s %d%s" % [id, tipo, lado, " com pressa" if pressa else ""]
	s.st = "jogo"
	s.tm = 0.0
	s.poss = [0.0, 0.0]
	s.pend = {}
	s.shot = {}
	s.charge = -1.0
	s.fixo = 0.0
	var g := s.goal_of(lado)
	if tipo == "fundo":
		var m: Mover = s.M[lado][1]
		m.release()
		m.p = g - Vector3(0, 0, signf(g.z) * 4.6)
		s.own = null
		s.last = m
		s.shot = {"s": lado, "T": 1.0, "t": 1.0, "to": g, "pts": 2, "enterrada": false, "quem": m}
		s.bp = g + Vector3(0, 2.98, 0)
		s.bv = Vector3(0, -4.0, 0)
		s._basket(lado)
	else:
		s.own = null
		s.last = s.M[lado][2]
		s.bp = Vector3(s.HW + 0.31, 1.0, clampf(g.z * 0.4, -s.HL + 1.0, -1.0 if s.half else s.HL - 1.0))
		s.bv = Vector3(3.5, 1.0, 0.5)
		s._restart(1 - lado, s.bp, "lateral")
	var tt := 0.0
	var antes := s.bp
	var maior := 0.0
	var folga := 0.0
	var corre := 0.0
	while s.st != "jogo" and tt < 16.0:
		if pressa and tt > 1.8 and not s.repoe.pressa:
			s._apressa()
		s.step(dt)
		tt += dt
		if s.st == "parada" and not s.repoe.pressa:
			maior = maxf(maior, s.bp.distance_to(antes) / dt)
			corre = maxf(corre, s.repoe.quem.v.length() if s.repoe.quem != null else 0.0)
			if s.repoe.fase == "pronta" and s.repoe._k >= 1.0:
				for k in 2:
					folga = maxf(folga, s.repoe.quem.a.palm(k).distance_to(s.bp) - 0.12)
		antes = s.bp
	var x := s.own.p if s.own != null else Vector3.ZERO
	if diz:
		print("%s · %.1f s, bola até %.1f m/s, folga da mão %.0f cm, corrida %.1f m/s, repõe de %.1v" % [nome, tt, maior, folga * 100, corre, x])
	_check(s.st == "jogo" and tt < (4.0 if pressa else 10.0), nome + " · demorou %.1f s" % tt)
	_check(maior < 11.5, nome + " · bola a %.1f m/s com o jogo parado" % maior)
	_check(folga < 0.05, nome + " · mão a %.1f cm da bola" % (folga * 100))
	if s.half:
		return
	_check(absf(x.x) > s.HW + 0.1 or absf(x.z) > s.HL + 0.1, nome + " · repõe de fora da quadra %.1v" % x)
	# e a bola entra em jogo pelo passe
	var quem := s.own
	while s.own == quem and tt < 30.0:
		_passo(s)
		tt += dt
		_check(quem.p.distance_to(x) < 0.3 or s.own != quem, nome + " · quem repõe não anda com ela")
		if quem.p.distance_to(x) >= 0.3:
			break
	var fora := 0.0
	while s.st == "jogo" and s.own == null and fora < 3.0:
		_passo(s)
		fora += dt
	_check(s.st == "jogo" and s.own != null, nome + " · alguém recebe a reposição (%s, bola %.1v, para %s)" % [s.st, s.bp, s._id(s.rcv)])


func _arremesso(s: Basket, id: String, i: int) -> void:
	s.st = "jogo"
	s.tm = 0.0
	s.poss = [0.0, 0.0]
	s.pend = {}
	s.shot = {}
	s.fixo = 0.0
	s.clear_need = false
	var m: Mover = s.M[0][(1 + i) % s.M[0].size()]
	for o: Mover in s.all:
		o.release()
		if o != m:
			o.p = Vector3(o.p.x, 0, 0.0 if s.half else 6.0 * -signf(s.goal_of(0).z))
	var g := s.goal_of(0)
	m.p = g - Vector3(2.0 * (i - 1), 0, signf(g.z) * 5.0)
	m.v = Vector3.ZERO
	m.yaw = atan2(g.x - m.p.x, g.z - m.p.z)
	s.bp = m.p + Vector3.UP * 1.2
	s.ball.position = s.bp
	s.gain(m)
	s.ctl = s.M[0][(2 + i) % s.M[0].size()]
	for k in 20:
		m.go(m.p)
		s._place_ball(dt)
		m.step(dt, true)
	s._jumper(m)
	s.pend = {"m": m, "t": Basket.SOLTA, "f": func() -> void: s._launch(m, 0.9, 1.0)}
	var mao := 1 if not s._canhoto(m) else 0
	var pior := 0.0
	var alto := 0.0
	var antes := s.bp
	var pulo := 0.0
	var tt := 0.0
	while s.own == m and tt < 2.0:
		s.step(dt)
		tt += dt
		var u := m.lance.t - m.lance.marco if m.lance != null else 9.0
		if u > -0.18 and u < -0.01 and s.own == m:
			pior = maxf(pior, absf(m.a.palm(mao).distance_to(s.ball.position) - 0.12))
			alto = maxf(alto, s.bp.y - m.y)
		if tt > 0.05:
			pulo = maxf(pulo, s.bp.distance_to(antes) / dt)
		antes = s.bp
	var estica := 0.0
	for k in 8:
		s.step(dt)
		estica = maxf(estica, m.a.palm(mao).y - m.y)
	if diz:
		print("%s arremesso %d · palma a %.1f cm da pele da bola, bola a %.2f m do pé (altura %.2f), braço até %.2f m, bola até %.1f m/s na mão" % [id, i, pior * 100, alto, m.a.height(), estica, pulo])
	_check(pior < 0.04, "%s arremesso %d · palma longe da bola: %.1f cm" % [id, i, pior * 100])
	_check(alto > m.a.height() * 1.03, "%s arremesso %d · bola abaixo da testa" % [id, i])
	_check(estica > m.a.height() * 1.05, "%s arremesso %d · braço não termina esticado (%.2f)" % [id, i, estica])
