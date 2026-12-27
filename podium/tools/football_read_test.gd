extends Node
## Não usa êxito aleatório de partida como prova de comportamento.
## bash tools/run.sh football_read_test
const Read := preload("res://scripts/sports/football_read.gd")
const Touch := preload("res://scripts/sports/football_touch.gd")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", label)


func _ready() -> void:
	Sport.draw_anim = false
	for field in ["campo", "futsal", "areia"]:
		_run(field)
	_control()
	print("Leitura de jogo e domínio · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _run(field: String) -> void:
	var s := TeamSport.new()
	s.ev = {"p":{"modalidade": field}}
	s._rules()
	s.HL = s.C.HL
	s.HW = s.C.HW
	s.st = "jogo"
	s.turf_drag = 0.24 if field == "futsal" else (0.92 if field == "areia" else 0.42)
	for side in 2:
		for i in 2:
			var player := Mover.new(Athlete.new(), Vector3.ZERO)
			player.data = {"s": side, "i": i, "gk": i == 0, "stun": 0.0}
			player.acc = 10.0
			s.M[side].append(player)
			s.all.append(player)
	_curve(s)
	for side in 2:
		_keepers(s, side)
		_lead(s, side)
	for m: Mover in s.all:
		m.a.free()
	s.free()


func _keepers(s: TeamSport, side: int) -> void:
	var keeper: Mover = s.M[side][0]
	var back: Mover = s.M[side][1]
	var rival: Mover = s.M[1 - side][1]
	var goal := s.goal_of(1 - side)
	var out := Vector3(0, 0, s.dz(side))
	var depth := 8.0 if s.pitch == "campo" else 4.5
	var key := "%s %d" % [s.pitch, side]
	keeper.p = goal + out
	back.p = Vector3.ZERO
	rival.p = goal + out * depth
	rival.v = -out * 4.5
	s.own = rival
	Read.guard(s, side, false)
	var close := keeper.goal.distance_to(goal)
	back.p = rival.p + Vector3.RIGHT
	Read.guard(s, side, false)
	var covered := keeper.goal.distance_to(goal)
	_check(close > covered + 1.0 and close < depth, key + " · fecha o mano a mano, respeita cobertura")
	rival.p = goal + out * 1.35 + Vector3.RIGHT * (float(s.C.gw) + 2.8)
	back.p = Vector3.ZERO
	Read.guard(s, side, false)
	_check(keeper.goal.x < float(s.C.gw) and absf(keeper.goal.z) < s.HL, key + " · protege primeiro poste")
	s.own = null
	s.chase[side] = keeper
	s.chase_p[side] = goal + out * 3.2
	s.chase_time[side] = 0.58
	s.chase_time[1 - side] = 0.93
	_check(Read.sweep(s, side, false), key + " · antecipa a bola na área")
	s.chase_time[1 - side] = 0.43
	_check(not Read.sweep(s, side, false), key + " · recua se o atacante chega primeiro")
	_check(Read.sweep(s, side, true), key + " · saída manual")
	s.chase_p[side] = goal - out
	_check(not Read.sweep(s, side, true), key + " · não corre atrás da rede")
	var spot := keeper.p + out * 3.0
	keeper.v = out * 4.0
	var toward := Read.arrival(keeper, spot, 7.0, 0.58)
	keeper.v = -out * 4.0
	var away := Read.arrival(keeper, spot, 7.0, 0.58)
	_check(away > toward + 0.40, key + " · inércia antes de mudar de rumo")
	s.path = [keeper.p + Vector3.UP * 1.95, spot]
	s.last = rival
	_check(int(Read.intercept(s, keeper).y) == 0, key + " · cruzamento ao alcance das luvas")
	s.last = back
	_check(int(Read.intercept(s, keeper).y) == 1, key + " · recuo do zagueiro não usa mãos")
	print("GOLEIRO %s · profundidade %.2f m livre, %.2f m coberto" % [key, close, covered])


func _lead(s: TeamSport, side: int) -> void:
	var passer: Mover = s.M[side][0]
	var receiver: Mover = s.M[side][1]
	var out := Vector3(0, 0, s.dz(side))
	s.bp = Vector3.ZERO
	receiver.p = out * 8.0
	receiver.v = Vector3.RIGHT * 4.0
	receiver.go(receiver.p + Vector3.RIGHT * 6.0)
	var into_run := Read.pass_target(s, passer, receiver, 0.0, false)
	receiver.go(receiver.p)
	var braking := Read.pass_target(s, passer, receiver, 0.0, false)
	_check(into_run.x > braking.x + 1.0, s.pitch + " · antecipa deslocamento, lê a frenagem")
	receiver.v = Vector3.ZERO
	receiver.go(receiver.p)
	var feet := Read.pass_target(s, passer, receiver, 0.0, false)
	var ahead := Read.pass_target(s, passer, receiver, 0.0, true)
	_check(feet.is_equal_approx(receiver.p), s.pitch + " · passe nos pés")
	_check((ahead - feet).dot(out) > 1.0, s.pitch + " · enfiada no espaço")
	receiver.p.x = s.HW - 1.1
	receiver.v = Vector3.RIGHT * 6.0
	receiver.go(receiver.p + Vector3.RIGHT * 4.0)
	var deep := Read.pass_target(s, passer, receiver, 12.0, true)
	_check(absf(deep.x) <= s.HW - 0.99, s.pitch + " · não pede passe fora do campo")


func _curve(s: TeamSport) -> void:
	s.M = [[], []]
	var start := Vector3(0, float(s.C.R), 0)
	var target := Vector3(0.95, 1.6, -15.0)
	var peak := 0.0
	for spin: float in [-0.56, 0.56]:
		s.bp = start
		s.bv = s._launch_v(start, target, 0.90, Vector3.UP * spin)
		var initial := s.bspin
		s._predict()
		_check(s.bspin == initial, s.pitch + " · previsão preserva giro")
		for hz in [30, 60, 120]:
			var q := [start, s.bv, initial]
			for k in roundi(0.90 * hz):
				s._advance_ball(q, 1.0 / hz)
			var error: float = q[0].distance_to(target)
			peak = maxf(peak, error)
			_check(error < 0.13, "%s · curva %d Hz, erro %.3f m" % [s.pitch, hz, error])
			_check(q[0].distance_to(s.path[6]) < 0.12, s.pitch + " · previsão e trajetória real")
	print("CURVA %s · erro máximo %.3f m" % [s.pitch, peak])
	for player: Mover in s.all:
		s.M[player.data.s].append(player)


func _control() -> void:
	for friction: float in [0.24, 0.42, 0.92]:
		for pace: float in [2.5, 5.4, 7.8]:
			var period := 0.50
			var gap := 0.31
			var launch := Touch.impulse(pace, gap, period, friction, 0.85)
			for hz in [30, 60, 120]:
				var x := gap
				var speed := launch
				for k in roundi(hz * period):
					var q := Touch.roll(speed, friction, 1.0 / hz)
					x += q.x - pace / hz
					speed = q.y
				_check(absf(x - 0.3395) < 0.002, "condução a %d Hz, %.3f m do pé" % [hz, x])
	var previous := Vector3.BACK * 0.48
	var receive := {"touch_from":previous, "first_touch":Vector3.FORWARD * 0.14}
	for i in 24:
		# Inverte o direcional bem na passagem de +π para -π.
		var target := Vector3(0.005 if i < 8 else -0.005, 0, -0.31)
		var pos := Touch.control(receive, target, float(i) / 60)
		_check(pos.length() > 0.2 and pos.distance_to(previous) < 0.16, "domínio orientado, quadro %d" % i)
		previous = pos
