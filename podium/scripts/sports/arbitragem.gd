class_name Arbitragem
## Trio de arbitragem do futebol de campo. O árbitro corre a diagonal, perto do lance e fora da linha de passe. Cada
## assistente cuida de uma metade: anda de lado na linha lateral, junto do penúltimo defensor, com a bandeira na mão.

var s: TeamSport
var centro: Mover
var lados: Array[Mover] = []
var _gesto := ["", "", ""]         # assistente 0, assistente 1, árbitro
var _dura := [0.0, 0.0, 0.0]
var _resta := [0.0, 0.0, 0.0]
var _maos := [{}, {}, {}]
var _vaga := Vector3.ZERO


func _init(jogo: TeamSport, trio: Array) -> void:
	s = jogo
	for i in 2:
		var x := (s.HW + 0.85) * (1.0 if i == 0 else -1.0)
		var m := Mover.new(trio[i], Vector3(x, 0, s.dz(i) * s.HL * 0.35), -PI * 0.5 if i == 0 else PI * 0.5)
		m.acc = 8.5
		m.inert = true
		m.slide = true
		lados.append(m)
		trio[i].hold(1, PropsCampo.flag(Color("#ffcf2e") if i == 0 else Color("#ff4b3a")))
	centro = Mover.new(trio[2], Vector3(7.0, 0, 9.0), 0.0)
	centro.acc = 8.5
	centro.inert = true
	for m in todos():
		# juiz não marca ninguém: anda ereto e de braços soltos, sem a base baixa de quem joga
		m.solto = true


## Todos os que correm em campo com o jogo (para quem precisa desviar).
func todos() -> Array[Mover]:
	return [lados[0], lados[1], centro]


## Assistente do lado do lance levanta a bandeira; o árbitro aponta a cobrança.
func bandeira(pos: Vector3, dur := 2.2) -> void:
	_marca(0 if pos.z * s.dz(0) > 0.0 else 1, "alto_d", dur)
	sinal("alto_d", dur)


## Lateral, escanteio e tiro de meta: a bandeira aponta para onde se ataca.
func saida(tipo: String, pos: Vector3, lado: int) -> void:
	var i := 0 if pos.x > 0.0 else 1
	var para := s.dz(lado) * (1.0 if i == 0 else -1.0)      # visto por quem olha para o campo
	match tipo:
		"lateral":
			_marca(i, "lado_d" if para < 0.0 else "lado_e", 1.5)
		"escanteio":
			_marca(0 if pos.z * s.dz(0) > 0.0 else 1, "baixo_d", 1.4)
		"tiro":
			_marca(0 if pos.z * s.dz(0) > 0.0 else 1, "frente", 1.4)
	if tipo in ["falta", "penalti"]:
		sinal("lado_d" if tipo == "falta" else "baixo_d", 1.7)


func sinal(g: String, dur := 1.5) -> void:
	_marca(2, g, dur)


func _marca(i: int, g: String, dur: float) -> void:
	_gesto[i] = g
	_dura[i] = dur
	_resta[i] = dur


func step(dt: float) -> void:
	_anda_lados()
	_anda_centro(dt)
	for i in 3:
		var m := todos()[i]
		m.step(dt, Sport.draw_anim)
		if Sport.draw_anim:
			_braco(i, m, dt)


func _anda_lados() -> void:
	for i in 2:
		var m := lados[i]
		var d := s.dz(i)
		var z := 0.0
		if s.st == "parada" and str(s.kick.get("tipo", "")) in ["escanteio", "penalti"] and (s.kick["pos"] as Vector3).z * d > 0.0:
			z = s.HL * d
		elif s.st in ["jogo", "parada"]:
			z = clampf(float(Impedimento.linha(s, i)[0]), 0.0, s.HL) * d
		else:
			z = clampf(m.p.z * d, s.HL * 0.3, s.HL) * d
		var falta := absf(z - m.p.z)
		m.go(Vector3((s.HW + 0.85) * (1.0 if i == 0 else -1.0), 0, z), clampf(1.0 + falta * 1.6, 1.2, 7.4))
		# de lado só nos ajustes curtos; para acompanhar a linha ele vira e corre
		m.slide = falta < 0.9
		m.face = Vector3(0, 0, m.p.z * 0.6 + s.bp.z * 0.4)
		m.watch = s.bp


func _anda_centro(dt: float) -> void:
	# Primeiro para, olha para o infrator e ergue o cartão. Só depois
	# vai à posição de acompanhar a cobrança, sem correr de braço erguido.
	if s.st == "parada" and not s.booking.is_empty() and s.t - float(s.booking.at) < s.Booking.DURATION:
		var player: Mover = s.booking.player
		centro.go(centro.p, 0.0)
		centro.face = player.p
		centro.watch = player.p + Vector3.UP * 1.55
		return
	var b := s.bp
	var alvo := centro.p
	var lado := int(s.own.data["s"]) if s.own != null else (int(s.last.data["s"]) if s.last != null else 0)
	match s.st:
		"pen":
			var g := s.goal_of(int(s.pen.get("s", 0)))
			alvo = g + Vector3(9.5, 0, -signf(g.z) * 9.0)
		"gol", "var":
			alvo = centro.p.move_toward(Vector3(centro.p.x * 0.5, 0, 0), 5.0)
		"parada":
			var k: Vector3 = s.kick.get("pos", b)
			var d := s.dz(int(s.kick.get("s", 0)))
			match str(s.kick.get("tipo", "")):
				"saida": alvo = Vector3(8.0, 0, -d * 7.0)
				"penalti": alvo = Vector3(9.0, 0, k.z)
				"escanteio": alvo = Vector3(-signf(k.x) * 9.0, 0, signf(k.z) * (s.HL - 17.5))
				"tiro": alvo = Vector3(k.x * 0.3 + 6.0, 0, d * 2.0)
				_: alvo = k + Vector3(-signf(k.x + 0.01) * 8.5, 0, -d * 4.0)
		_:
			# atrás e ao lado do lance, do lado de dentro do campo: a jogada fica entre ele e um dos assistentes
			var d := s.dz(lado)
			alvo = Vector3(lerpf(b.x, 0.0, 0.42) + (9.5 if b.x * d > 0.0 else -9.5) * 0.7, 0, b.z - d * 9.0)
	alvo.x = clampf(alvo.x, -s.HW + 3.0, s.HW - 3.0)
	alvo.z = clampf(alvo.z, -s.HL + 7.0, s.HL - 7.0)
	# sai da frente: do caminho do passe e de quem vem correndo
	var foge := Vector3.ZERO
	if s.st == "jogo":
		var r := Vector3(centro.p.x - b.x, 0, centro.p.z - b.z)
		if r.length() < 6.5:
			foge += r.normalized() * (6.5 - r.length())
		for m: Mover in s.all:
			var q := centro.p - (m.p + m.v * 0.35)
			q.y = 0.0
			if q.length() < 2.2:
				foge += q.normalized() * (2.2 - q.length()) * 1.6
	_vaga = _vaga.lerp(foge, 1.0 - exp(-dt * 5.0))
	alvo += _vaga
	var falta := centro.dist(alvo)
	centro.go(alvo, clampf(0.9 + falta * 0.42, 1.1, 6.8) if falta > 1.2 else 1.1)
	centro.face = b
	centro.slide = falta < 4.0
	centro.watch = b


func _braco(i: int, m: Mover, dt: float) -> void:
	_resta[i] = maxf(0.0, float(_resta[i]) - dt)
	# quem corre a lateral tem a bandeira na mão: o punho fica com ela
	GestoJuiz.aplica(m.a, _maos[i], str(_gesto[i]) if float(_resta[i]) > 0.0 else "", float(_dura[i]) - float(_resta[i]), 1.0 if float(_resta[i]) > 0.18 else 0.0, dt, i < 2)
