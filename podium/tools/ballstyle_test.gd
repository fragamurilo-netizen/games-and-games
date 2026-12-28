extends Node
## bash tools/run.sh ballstyle_test
const Style := preload("res://scripts/sports/ball_style.gd")
const Booking := preload("res://scripts/sports/booking.gd")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", label)


func _ready() -> void:
	Save.dry = true
	Cast.stub = true
	Sport.draw_anim = false
	seed(823)
	var ev := Roster.event("fut_m")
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
	s.phase = "play"
	s.live = true
	s._match()
	_touch(s)
	_restart(s)
	_cards(s)
	s.free()
	hud.free()
	_dribble()
	print("Bola e arbitragem · %d verificações, %d falhas" % [checks, errors])
	get_tree().quit(int(errors > 0))


func _touch(s: TeamSport) -> void:
	var m: Mover = s.M[0][4]
	s.st = "jogo"
	s.fixo = 0.0
	m.yaw = 0.0
	m.v = Vector3.ZERO
	m.p = Vector3.ZERO
	s.bp = Vector3(0, s.C.R, 0.42)
	m.a.info.mao = "D"
	m.a.info.pe = "E"
	m.a.info.estilo = "explosivo"
	var rapid := Style.cadence(m)
	var fast_pass := Style.pace(m)
	m.a.info.estilo = "estrategista"
	check(rapid < Style.cadence(m) and fast_pass > Style.pace(m), "ritmo e força por perfil")
	check(Style.receiving_foot(m, s.bp) == "pe_e", "o pé tem preferência independente da mão")
	check(Style.receiving_foot(m, s.bp + Vector3.LEFT * 0.25) == "pe_d", "a geometria obriga o pé oposto")
	check(Style.weak(m, "pe_e", 0.2) == 0.0 and Style.weak(m, "pe_d", 0.1) > Style.weak(m, "pe_d", 0.9), "técnica compensa o pé fraco")
	check(Style.strain(m, Vector3.BACK, 0.5) < Style.strain(m, Vector3.FORWARD, 0.5), "precisão depende do giro")
	check(Style.cut_side(m, 1.0, 1.0) < 0.0 and Style.cut_side(m, 1.8, 1.0) > 0.0, "corredor livre supera preferência")
	var origin := s.bp
	m.data.leva = Conducao.rolando(Vector3.BACK * 2.0, 0.32)
	for i in 6:
		m.p.x += 0.02
		Conducao.passo(s, m, 1.0 / 60.0)
	var expected := origin + Vector3.BACK * BolaCampo.rola(2.0, s.turf_drag, 0.1).x
	check(s.bp.distance_to(expected) < 0.001, "sem toque, a bola conserva trajetória quando o atleta muda de rumo")
	m.p = Vector3.ZERO
	s.bp = Vector3(0.12, s.C.R, 0.34)
	Conducao.recebe(m, Vector3.FORWARD * 0.8, 0.0)
	var stopped := Conducao._bate(s, m, m.data.leva, Vector3.ZERO)
	check(m.data.pe_toque == "pe_e" and stopped.length() < 0.01, "freio e domínio de bola mansa")
	for hz in [30, 60, 120]:
		var step := 1.0 / float(hz)
		s.bp = Vector3(0.05, s.C.R, 0.39)
		m.data.quer = Vector3.BACK * 3.0
		m.data.leva = Conducao.rolando(Vector3.ZERO)
		Conducao._marca(s, m, m.data.leva, step * 1.25, m.data.quer)
		Conducao.passo(s, m, step)
		check(m.data.toque > Conducao.CONTACT_PEAK and m.data.leva.v == Vector3.ZERO, "preparação antes do toque a %d Hz" % hz)
		Conducao.passo(s, m, step)
		check(is_equal_approx(m.data.toque, Conducao.CONTACT_PEAK) and m.data.leva.v.length() > 0.1, "pose no quadro do impulso a %d Hz" % hz)
		Conducao.passo(s, m, step)
		check(m.data.toque < Conducao.CONTACT_PEAK and m.data.leva.t > 0.0, "saída do contato a %d Hz" % hz)


func _restart(s: TeamSport) -> void:
	var spot := s.goal_of(0) * (1.0 - 11.0 / s.HL)
	var tk := s._star(0)
	var positions := s._set_piece(0, spot, "penalti", tk)
	for m: Mover in positions:
		if not m.data.gk:
			var q: Vector3 = positions[m]
			check(q.distance_to(spot) > 9.15 and not s._box(q, s.goal_of(0).z), "pênalti sem invasão")
	var corner := Vector3(s.HW - 0.3, 0, s.goal_of(0).z + 0.3)
	var taker := s._corner_taker(0, corner)
	var spots := s._set_piece(0, corner, "escanteio", taker)
	var close := false
	for m: Mover in spots:
		if m.data.s == 0 and corner.distance_to(spots[m]) < 8.0:
			close = true
	check(not taker.data.gk and close and not spots.has(taker), "opção curta no escanteio")


func _cards(s: TeamSport) -> void:
	var a: Mover = s.M[1][2]
	var b: Mover = s.M[1][3]
	var victim: Mover = s.M[0][1]
	a.p = Vector3.FORWARD
	victim.p = Vector3.ZERO
	victim.yaw = 0.0
	a.v = Vector3.ZERO
	victim.v = Vector3.ZERO
	var slow := Booking.severity(a, victim)
	a.v = Vector3.BACK * 8.0
	check(Booking.severity(a, victim) > slow, "a velocidade do choque pesa")
	check(Booking.probability(1, true, 0.8, 3) > Booking.probability(1, true, 0.8, 1), "reincidência")
	check(Booking.probability(2, false, 1.0, 4) == 0.0 and Booking.probability(3, true, 1.0, 4) == 0.0, "opções de arbitragem")
	Save.d.opcoes.cartoes = 0
	for m: Mover in [a, b]:
		s.cartao.append({"m": m, "hard": true, "severity": 1.0})
	Vantagem.parou(s, 0, Vector3.ZERO, "lateral")
	check(a.data.has("amarelo") and b.data.has("amarelo") and s.cartao.is_empty(), "vantagens sucessivas não apagam advertências")
	s._cartao(a, true, 1.0)
	check(a.data.has("fora") and s.booking.red and s.stats.vermelhos[1] == 1, "segundo amarelo")
	s.st = "parada"
	s.t += 0.30
	Booking.show_card(s)
	check(is_instance_valid(s.card_prop) and s.card_prop.visible, "cartão na mão do árbitro")
	s.t += 2.0
	Booking.show_card(s)
	check(is_instance_valid(s.card_prop) and not s.card_prop.visible, "fim do gesto")


func _dribble() -> void:
	var court := Basket.new()
	court.kind = "basquete"
	court._rules()
	var m := Mover.new(Athlete.new(), Vector3.ZERO)
	var p := Vector3(0, 0.48, 0)
	var dt := 1.0 / 60.0
	var first := court._floor_dribble(m, p, p + Vector3(0.04, -0.07, 0), dt)
	var second := court._floor_dribble(m, first, Vector3(-0.35, 0.38, 0), dt)
	check(second.x > first.x and second.y < first.y, "antes de quicar, a bola não acompanha a mão que mudou de lado")
	m.a.free()
	court.free()
