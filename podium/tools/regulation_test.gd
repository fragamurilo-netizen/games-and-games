extends Node
## bash tools/run.sh regulation_test
## Os ralis e os lances finais do basquete são dirigidos. O jogo soma
## os pontos, resolve os desempates e registra o boletim da partida.

const Racket := preload("res://scripts/sports/racket.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var event_id := ""


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", event_id, " · ", label)


func _ready() -> void:
	var old_duration: int = Save.opt("dur")
	Save.d.opcoes.dur = 3
	Sport.draw_anim = false
	Cast.stub = true
	for id in ["tenis_m", "tenis_f", "badminton", "mesa_m", "squash", "volei_f", "volei_m", "praia_m", "praia_f", "basq_m", "basq_f", "b3_m", "b3_f"]:
		event_id = id
		var first := failures
		_case(id)
		print("REGULAMENTO %s · %d falhas" % [id, failures - first])
		# Um quadro entre as partidas esvazia a fila de mensagens do motor. Sair com a fila
		# das treze partidas pendente gera um erro do próprio Godot no encerramento.
		await get_tree().process_frame
	Save.d.opcoes.dur = old_duration
	print("Regulamento de raquetes, vôlei e basquete · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _case(id: String) -> void:
	seed(618)
	Ctl.clear()
	var ev := Roster.event(id)
	var s: Duel = load("res://scripts/sports/%s.gd" % ev.script).new()
	var hud := Hud.new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", 618), hud, 701)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	s.phase = "play"
	s.stage = "f"
	s._open()
	if s is Basket:
		_basketball(s)
	elif s is Volley:
		_volley(s)
	elif id == "tenis_m":
		_tennis(s)
	elif id == "tenis_f":
		_short_tiebreak(s)
	else:
		_rackets(s)
	_check(not s.live and s.get("st") == "fim", "encerra o confronto")
	_check(s.report.games.size() == 1 and s.log_txt.size() == 1, "registra o resultado uma única vez")
	if not s.report.games.is_empty():
		var result: Dictionary = s.report.games[0]
		var won: bool = id not in ["tenis_f", "volei_f", "praia_m", "basq_f", "b3_f"]
		_check(result.won == won, "boletim identifica o vencedor")
		if s is Volley:
			for i in s.set_scores.size():
				_check(result.rows.has(["%dº set" % (i + 1), s.set_scores[i]]), "parcial do set %d no boletim" % (i + 1))
		print("PARCIAL ", id, " · ", result.score)
	s.free()
	hud.free()


func _basketball(s: Basket) -> void:
	var winner := 0 if event_id.ends_with("_m") else 1
	s.st = "jogo"
	s.gain(s.M[0][0])
	_check(s.T_reg == (600.0 if s.half else 2400.0), "duração regulamentar")
	_check(is_equal_approx(s._posse(), 12.0 if s.half else 24.0), "posse inicial")
	s.poss[0] = 5.0
	s.missed = true
	s.gain(s.M[0][1])
	_check(is_equal_approx(s._posse(), 12.0 if s.half else 14.0), "rebote ofensivo")
	if not s.half:
		s.pts = [80, 80]
		for i in [1, 2]:
			s.tm = s.T_all - DT * 0.5
			s._live(DT)
			_check(s.extra == i and s.T_all == 2400.0 + 300.0 * i and s.live, "prorrogação de cinco minutos")
			s.st = "jogo"
		s.pts[winner] += 2
		s.tm = s.T_all - DT * 0.5
		s._live(DT)
		return
	s.pts = [20, 20]
	if winner == 0:
		s.tm = s.T_all - DT * 0.5
		s._live(DT)
		_check(s.golden and s.ot0 == [20, 20], "empate abre prorrogação")
		for side in [0, 1]:
			s.shot = {"s":side, "pts":1}
			s._basket(side)
			_check(s.live and s.pts[side] == 21, "21 não encerra a prorrogação")
	# O primeiro lance de dois basta, tanto no tempo normal quanto na prorrogação.
	s._ft_start(winner, s.M[winner][0], 2)
	s.ft.fase = "voo"
	s.shot = {"s":winner, "pts":1}
	s._bp1 = s.goal_of(winner) + Vector3.UP * (Basket.RIM + 0.05)
	s.bp = s._bp1 - Vector3.UP * 0.10
	s._ft_tick(DT)
	_check(s.pts[winner] == (22 if s.golden else 21) and s.ft.is_empty(), "lance livre decisivo encerra a série")


func _point(s: Racket, winner: int) -> void:
	if not s.live:
		_check(false, "partida terminou antes do último ponto")
		return
	if s.st == "pausa":
		s.st_t = 2.41
		s._tick(DT)
	_check(s.st == "saque", "saque após confirmação do ponto")
	s.st = "rali"
	s.rally = 3
	s._point(winner, "")
	s.st_t = 2.5
	s._dead(DT)


func _game(s: Racket, winner: int) -> void:
	for k in 4:
		_point(s, winner)


func _tennis(s: Racket) -> void:
	_check(s.regulation and s.fmt_n == 6 and s.fmt_win == 2, "melhor de três sets de seis games")
	var first := s.server
	for number in ["15", "30", "40"]:
		_point(s, 0)
		_check(s._pts_txt(0) == number, "placar " + number)
		_point(s, 1)
	for side in [0, 1]:
		_point(s, side)
		_check(s._pts_txt(side) == "AD" and s._pts_txt(1 - side) == "40", "vantagem para o lado %d" % side)
		_point(s, 1 - side)
		_check(s._pts_txt(0) == "40" and s._pts_txt(1) == "40", "volta a iguais")
	_check(s.games == [0, 0] and s.server == first, "vantagens mantêm o sacador no mesmo game")
	_point(s, 0)
	_point(s, 0)
	_check(s.games == [1, 0] and s.server == 1 - first, "game com dois pontos seguidos")
	for i in range(1, 10):
		_game(s, i % 2)
	_check(s.games == [5, 5] and not s.tiebreak, "5 a 5 ainda é game normal")
	_game(s, 0)
	_check(s.games == [6, 5] and s.hist.is_empty(), "6 a 5 não encerra o set")
	_game(s, 0)
	_check(s.hist == [[7, 5]] and s.games == [0, 0] and s.sets == [1, 0], "set de 7 a 5")
	for i in 12:
		_game(s, i % 2)
	_check(s.tiebreak and s.games == [6, 6], "tie-break apenas em 6 a 6")
	var starter := s.server
	for i in 18:
		# Um saque inicial, depois pares de saques. O 9 a 8 continua vivo.
		var expected := starter if (i + 1) % 4 < 2 else 1 - starter
		_check(s.server == expected, "ordem de saque no ponto %d do tie-break" % (i + 1))
		_point(s, i % 2)
		_check(s.tiebreak and s.hist.size() == 1, "tie-break ainda aberto após %d pontos" % (i + 1))
	_check(s._pts_txt(0) == "9" and s._pts_txt(1) == "9", "placar numérico no desempate")
	_point(s, 1)
	_point(s, 1)
	_check(s.hist == [[7, 5], [6, 7]] and s.sets == [1, 1], "tie-break de 11 a 9")
	_check(not s.tiebreak and s.server == 1 - starter, "quem abriu o desempate recebe no set seguinte")
	for i in 6:
		_game(s, 0)
	_check(s.sets == [2, 1] and s.hist == [[7, 5], [6, 7], [6, 0]], "terceiro set e histórico")


func _short_tiebreak(s: Racket) -> void:
	for i in 12:
		_game(s, i % 2)
	for i in 5:
		_point(s, 1)
		_point(s, 0)
	_point(s, 1)
	_check(s.tiebreak and s.pts2 == [5, 6], "6 a 5 no desempate ainda não basta")
	_point(s, 1)
	_check(not s.tiebreak and s.hist == [[6, 7]], "7 a 5 encerra o desempate")
	for i in 6:
		_game(s, 1)
	_check(s.sets == [0, 2] and s.hist == [[6, 7], [0, 6]], "encerra em dois sets")


func _rackets(s: Racket) -> void:
	var limit := 21 if s.kind == "badminton" else 11
	var required := int({"mesa":4, "badminton":2, "squash":3}[s.kind])
	_check(s.regulation and s.fmt_n == limit and s.fmt_win == required, "alvo e quantidade de games")
	var first := s.server
	var tie := 29 if s.kind == "badminton" else 14
	for i in 2 * tie:
		var winner := i % 2
		var previous := s.server
		_point(s, winner)
		_check(s.games == [0, 0], "vantagem de um só ponto não fecha o game")
		if s.kind == "mesa":
			var switch := i >= 19 or i % 2 == 1
			_check(s.server == (1 - previous if switch else previous), "troca de saque no ponto %d" % (i + 1))
		else:
			_check(s.server == winner, "vencedor do rali saca")
	_point(s, 1)
	if s.kind != "badminton":
		_check(s.pts2 == [14, 15] and s.live, "sem teto artificial em 15 a 14")
		_point(s, 1)
	var score := [29, 30] if s.kind == "badminton" else [14, 16]
	_check(s.hist == [score] and s.games == [0, 1], "primeiro game com parcial %s" % [score])
	_check(s.server == (1 - first if s.kind == "mesa" else 1), "saque do próximo game")
	for i in required:
		_check(s.live, "aguarda todas as vitórias necessárias")
		if i == 0:
			for k in limit - 1:
				_point(s, 0)
				_point(s, 1)
			_point(s, 0)
			_check(s.games == [0, 1], "precisa de dois pontos de diferença")
			_point(s, 0)
			_check(s.hist.size() == 2 and s.hist[1] == [limit + 1, limit - 1], "fecha a primeira vantagem de dois")
		else:
			for k in limit:
				_point(s, 0)
		_check(s.games == [i + 1, 1], "quantidade de games após a vitória %d" % (i + 1))
	_check(s.hist.size() == required + 1, "histórico completo")


func _volley_point(s: Volley, winner: int) -> void:
	if not s.live:
		_check(false, "partida encerrada antes do ponto")
		return
	var rotation := int(s.rot[winner]) + int(s.server != winner)
	s.st = "jogo"
	s.rally = 3
	s.last = winner
	s.last_i = 0
	s.out = false
	s._launch(s.W(winner, Vector2(0, 1), 3.4), s.W(1 - winner, Vector2(0, 3), 0.11), 0.54)
	s._floor()
	_check(s.server == winner and s.rot[winner] == rotation, "saque e rodízio após o rali")
	s._after_point()


func _volley(s: Volley) -> void:
	var beach := event_id.begins_with("praia")
	var limit := 21 if beach else 25
	var required := 2 if beach else 3
	_check(s.set_target == required and s.win_pts == limit, "formato regulamentar")
	var first := s.server
	for k in (required - 1) * 2:
		_check(s.server == (first + k) % 2 and s.win_pts == limit, "abertura do set %d" % (k + 1))
		var winner := k % 2
		if k == 0:
			for i in (limit - 1) * 2:
				_volley_point(s, i % 2)
			_volley_point(s, winner)
			_check(s.pts == [limit, limit - 1] and s.set_scores.is_empty(), "vantagem mínima no primeiro set")
			_volley_point(s, winner)
		else:
			for i in limit:
				_volley_point(s, winner)
		_check(s.pts == [0, 0] and s.set_scores.size() == k + 1, "troca de set e reinício do placar")
	_check(s.sets_won == [required - 1, required - 1] and s.win_pts == 15, "decisivo de 15 pontos")
	var wind := s.wind
	var extended := event_id in ["volei_f", "praia_m"]
	for i in (36 if extended else 26):
		_volley_point(s, i % 2)
		_check(s.live and s.win_pts == 15, "decisivo ainda aberto no ponto %d" % (i + 1))
		if beach:
			if (i + 1) % 5 == 0:
				wind = -wind
			_check(s.wind.is_equal_approx(wind), "troca de lado a cada cinco pontos")
	if extended:
		_volley_point(s, 1)
		_check(s.pts == [18, 19] and s.live, "19 a 18 ainda não decide")
		_volley_point(s, 1)
		_check(s.set_scores[-1] == "18–20" and s._match_score() == [required - 1, required], "vantagem de dois e resultado em sets")
	else:
		_volley_point(s, 0)
		_check(s.pts == [14, 13] and s.live, "14 a 13 ainda não decide")
		_volley_point(s, 0)
		_check(s.set_scores[-1] == "15–13" and s._match_score() == [required, required - 1], "15 a 13 encerra o decisivo")
