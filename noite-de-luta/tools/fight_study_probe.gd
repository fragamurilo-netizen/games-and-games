extends SceneTree
## Verificação local de decisões e da leitura dos dados, sem conexão.
## godot --headless --path . --script res://tools/fight_study_probe.gd

var failures := 0
var w := GameWorld.new()
var a: Fighter
var b: Fighter


func check(ok: bool, line: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHA ", line)


func engine(seed_value: int, show: bool, ropes := false) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var e := FightEngine.new()
	e.setup(a, b, 3, false, rng, {"narrate":show, "rules":{"cage":not ropes}})
	return e


func _initialize() -> void:
	w.rng.seed = 1934
	a = FighterGenerator.make(w, "M70", 71.0)
	b = FighterGenerator.make(w, "M70", 71.0)
	a.base = "wrestling"
	b.base = "boxe"
	w.fighters[a.id] = a
	w.fighters[b.id] = b
	_exchanges()
	_corners()
	_championship()
	_history()
	_styles()
	print("Estudo e disputa de cinturão · %d falhas" % failures)
	quit(1 if failures else 0)


func _exchanges() -> void:
	var e := engine(418, true)
	e.begin_round()
	e.plans[1].contra = 1
	var fresh := e._intercept_chance(1, "parry", 3.0)
	check(fresh > e._intercept_chance(1, "parry", 0.0), "leitura de sequência repetida")
	check(e._intercept_chance(1, "block", 3.0) == 0.0, "bloqueio passivo cortou a série")
	e.s[1].effort = 0.95
	check(e._intercept_chance(1, "parry", 3.0) < fresh, "fadiga ignorada")
	e.s[1].effort = 0.0
	e.s[1].rock = 0.5
	check(e._intercept_chance(1, "roll", 3.0) == 0.0, "reação com o atleta abalado")
	e.s[1].rock = 0.0
	e._last_defense = "parry"
	e._combo_i = 1
	e._combo_school = true
	var answered := false
	for trial in 100:
		if e._intercept(1, 3.0):
			answered = true
			break
	check(answered and e.s[1].total.intercepts == 1 and e._reply_from == "", "resposta única")
	var answers := e.beats.filter(func(beat: Dictionary): return beat.has("intercept"))
	check(answers.size() == 1 and answers[0].ctr and not answers[0].has("ci") and not answers[0].has("sc"), "resposta herdou a série")
	e._enter_clinch(0)
	e.cage = true
	e.space = 0.98
	e._break_tie(1, "grade", 0.79)
	check(e.pos == "solto" and not e.cage and absf(e.space) < 0.7 and e.beats.back().exit == "giro" and e.s[1].total.turns == 1, "giro na grade")
	e._enter_clinch(0)
	e.cage = true
	e.s[1].legs = 0.82
	e._break_tie(1, "grade", 0.79)
	check(e.cage and e.beats.back().exit == "quadro" and e.s[1].total.turns == 1, "giro sem apoio")
	e.pos = "chao"
	e.top = 0
	e.gpos = "meia"
	e._contest_ground(1, "sobe", true)
	var space := e._hip_space
	check(space > 0 and e.pin_edge < 0 and e.beats.back().type == "disputa", "tentativa de levantar")
	e._contest_ground(1, "ponte", false)
	check(e._hip_space < space and e.gpos == "meia" and e.top == 0, "apoio de quem está por cima")
	check(e.s[0].total.rides == 1 and e.s[1].total.rev == 0 and e.s[0].total.td == 0, "ação incompleta pontuou")
	var stats := FightHud.sum([{}, e.round_stats[0][0]])
	check(stats.rides == 1 and stats.turns == 0, "estatística de round antigo")
	e.begin_round()
	check(e._hip_space == 0 and e.pin_edge == 0, "disputa persistiu para outro round")


func _corners() -> void:
	var e := engine(440, true)
	e.begin_round()
	var rs: Array = e.round_stats.back()
	rs[1].dmg = 9.0
	rs[1].kd = 1
	rs[1].counters = 4
	rs[1].sig_land = 12
	# A estimativa independe da cédula e abrir o conselho não consome sorteio.
	e.cards[0] = [[10, 8]]
	e._read_round()
	var state := e.rng.state
	var advice := FightStudy.review(e, 0)
	check(e.corner_balance[0] == 1 and e.corner_balance[1] == -1, "cartão secreto")
	check(advice.plan.contra == 1 and advice.plan.combinacoes == 1, "resposta ao contra-ataque")
	e.cards[0] = [[8, 10]]
	check(FightStudy.review(e, 0) == advice and e.rng.state == state, "consulta idempotente")
	e.apply_corner(0)
	check(e.plans[0] == advice.plan, "sugestão e decisão")
	var rules := engine(440, false)
	rules.rules.judging = "luta"
	for lead in [12.0, -3.0, -3.0]:
		rules.begin_round()
		rules.round_stats.back()[0 if lead > 0 else 1].dmg = absf(lead)
		rules._read_round()
	check(rules.corner_balance[0] < 0, "julgar o conjunto muda a leitura da equipe")
	rules.s[0].total.dmg = 12.0
	rules.s[1].total.dmg = 6.0
	rules._score_round()
	var result := rules.finalize()
	check(result.winner == 0 and result.ballots == [0, 0, 0] and not result.has("rcards") and not result.has("cards"), "votos sem notas por round")
	var bout := Bout.new()
	bout.result = {"ballots":[0, 1, 0], "method":"DEC"}
	var old := Bout.from_dict(JSON.parse_string(JSON.stringify(bout.to_dict())))
	check(FightWeek._split(old), "decisão dividida com votos salvos")
	a.base2 = ""
	var p := FightPlan.DEFAULT.duplicate()
	FightStudy.prepare(p, a, {"style":"volume"})
	check(p.jogo == 2, "wrestler muda de fase contra o volume")
	p = FightPlan.DEFAULT.duplicate()
	b.base2 = ""
	FightStudy.prepare(p, b, {"style":"volume"})
	check(p.contra == 1 and p.alvo == 2, "boxeador tenta responder na trocação")


func _championship() -> void:
	w.week = 100
	w.rankings = {"M70":[a.id, b.id]}
	a.last_fight_week = 93
	b.last_fight_week = 92
	check(Rankings.title_queue(w, "M70")[0] == a, "ranking no começo")
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.city = "Recife"
	ev.week = 92
	w.events[ev.id] = ev
	var bout := Bout.new()
	bout.id = w.new_id()
	bout.event_id = ev.id
	bout.week = ev.week
	bout.a = a.id
	bout.b = b.id
	bout.status = "feita"
	bout.result = {"method":"FIN", "ra":1, "rb":6}
	bout.division = "M70"
	w.bouts[bout.id] = bout
	b.history = [{"week":92, "res":"V", "method":"FIN", "bout":bout.id}]
	check(Rankings.title_queue(w,"M70")[0] == b and w.rank_of(b) == 2, "vitória direta sem mudar o ranking")
	check(Rankings.claim(w,b).best == 1, "classificação de antes da luta")
	check(Venue.following(w,b,"Recife",100) > 0.0 and Venue.following(w,b,"Natal",100) == 0.0, "público na cidade")
	check(Venue.following(w,b,"Recife",92) == 0.0 and Venue.following(w,b,"Recife",203) == 0.0, "validade da memória")
	bout.result.method = "SR"
	check(Rankings.title_queue(w,"M70")[0] == a and Venue.following(w,b,"Recife",100) == 0.0, "resultado anulado")
	bout.result.method = "FIN"
	bout.division = "M77"
	check(Rankings.claim(w,b).wins == 0, "mérito da categoria certa")
	bout.division = "M70"
	w.interim["M70"] = a.id
	check(Rankings.title_queue(w,"M70")[0] == a, "prioridade do interino")
	w.interim.clear()
	b.history.clear()


func _history() -> void:
	var row := {"week":91, "round":2, "time":30, "opp":a.id, "res":"V", "method":"FIN", "st":[10, 20, 3, 4, 1, 0, 100, 4]}
	b.history = [{"week":-12, "st":[0,0,5,5,5,0,0,0]}, row, {"week":95, "res":"SR", "st":[0,0,5,5,5,0,0,0]}, {"week":100,"st":[1,1,0,0,1,0,0,0]}]
	var tape := FightStudy.tape(w,b,a.id)
	check(tape.n == 1 and tape.rematch == "V" and tape.style == "dominio" and tape.seconds == 330, "filtra a fita e distingue revanche")
	check(FightStudy.tape(w,b).style == "", "estreia sem estimar tendência por um único combate")
	check(not FightStudy.summary(tape).is_empty(), "texto da ficha")
	b.history = []
	for size in [13, 16, 18, 21]:
		var old := []
		old.resize(size)
		old.fill(0)
		var data: Dictionary = Bout._unpack_stats(old)
		check(Bout._pack_stats(data).size() == size and data.has("linked") == (size == 21), "leitura das estatísticas antigas")


func _styles() -> void:
	var n := 0
	var links := 0
	var counters := 0
	for key: String in Styles.bases():
		var reply: Array = Styles.base(key).get("answers", [])
		check(reply.size() == 3, "distâncias de " + key)
		for i in reply.size():
			check(FightEngine.POOL[i].has(reply[i]), "alcance em " + key)
		a.base = key
		for seed_value in [91, 834]:
			var ropes: bool = seed_value == 91
			var fast := engine(seed_value, false, ropes)
			var live := engine(seed_value, true, ropes)
			var result := fast.run_all()
			while not live.is_over():
				live.begin_round()
				while live.step_round():
					check(not ropes or not live.cage, "ringue sem grade")
				if not live.finished and live.round_no < live.rounds:
					live.between_rounds()
					if not live.finished:
						for i in 2:
							live.apply_corner(i)
			check(live.finalize() == result, "simulação rápida e assistida de " + key)
			check(live.timeline.size() == live.round_stats.size() and fast.timeline.is_empty(), "relatório opcional")
			for r in live.timeline.size():
				var row: Array = live.timeline[r]
				var secs := roundi(float(result.time)) if r + 1 == live.timeline.size() else 300
				check(row[0] + row[1] + row[2] == secs, "tempo exato")
				for i in 2:
					var st: Dictionary = live.round_stats[r][i]
					var hits := 0
					for j in range(3 + i, row.size(), 2):
						hits += int(row[j])
					check(hits == st.sig_land and st.counters <= hits and st.linked <= st.td, "totais por assalto")
					links += st.linked
					counters += st.counters
			n += 1
	print("Escolas · %d simulações pareadas, %d contragolpes e %d quedas encadeadas" % [n, counters, links])
	check(counters > 0 and links > 0, "repertório em uso")
