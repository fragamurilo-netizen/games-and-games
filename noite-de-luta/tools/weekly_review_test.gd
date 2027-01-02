extends SceneTree

const Review := preload("res://scripts/systems/weekly_review.gd")
var failures := 0
var count := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, reason: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(reason)


func _controls(w: GameWorld, f: Fighter) -> void:
	var review = load("res://scripts/systems/weekly_review.gd")
	_check(not (review.review(w, f).get("items", []) as Array).is_empty(), "Prioridades da ficha")
	_check((review.training(w, f) as Dictionary).is_empty() == w.is_president(), "Risco na aba de treino")
	var page: Node = load("res://scripts/ui/screens/assistant_screen.gd").new()
	var body := VBoxContainer.new()
	page.add_child(body)
	page.call("_review", w, body)
	_check(body.find_child("Tap",true,false) != null, "Prioridades no assistente")
	page.free()


func _run() -> void:
	var w := GameWorld.new()
	w.week = 12
	var t := Team.new()
	t.id = 8
	t.name = "Equipe"
	w.user_team_id = t.id
	w.teams[t.id] = t
	var f := Fighter.new()
	f.id = 1
	f.first = "João"
	f.last = "Lima"
	f.team_id = t.id
	f.record.w = 2
	f.natural_kg = 78.0
	f.condition = 68.0
	f.training.intensity = 2
	f.contract = {"fights":1}
	w.fighters[f.id] = f
	var o := Fighter.new()
	o.id = 2
	o.first = "Léo"
	o.last = "Moura"
	o.record.w = 3
	w.fighters[o.id] = o
	w.rankings["M70"] = [o.id]
	w.champions["M70"] = f.id
	f.plan = {"g":"vitorias", "e":13, "s":-39, "w0":2}
	var ev := FightEvent.new()
	ev.id = 3
	ev.week = 14
	ev.tier = 2
	ev.city = "Tóquio"
	ev.nation = "JPN"
	ev.bouts = [4]
	w.events[3] = ev
	var b := Bout.new()
	b.id = 4
	b.event_id = ev.id
	b.a = f.id
	b.b = o.id
	b.week = ev.week
	b.title = true
	w.bouts[b.id] = b
	f.bout_id = b.id
	o.bout_id = b.id
	w.rivalries["1:2"] = {"heat":80.0}
	# Toda carreira já nasce com a linhagem do BMF montada; este mundo à mão precisa pedir.
	Bmf.ensure(w)
	var state := w.rng.state
	var serialized := JSON.stringify(w.to_dict())
	var risk := Review.training(w, f)
	_check(risk.current == 2 and risk.risks[0] < risk.risks[1] and risk.risks[1] < risk.risks[2], "Carga e risco")
	_check(risk.risks[2] == Health.training_risk(w,f,t,2), "Mesma fórmula do treinamento")
	_check(Review.review(w, o).is_empty(), "Adversário não gerenciado")
	_controls(w, f)
	var report := Review.review(w, f)
	_check(report.items.any(func(i): return i.route == "rivalidade" and i.args.b == 2), "Rival")
	_check(report.items.any(func(i): return i.route == "rankings" and "prazo" in i.detail), "Prazo da meta")
	_check(report.items.any(func(i): return i.route == "event" and i.args.id == ev.id), "Card do atleta")
	var contracts := Review.watch(w,"contract")
	_check(contracts.size() == 1 and contracts[0].issue.args.tab == "contrato", "Contrato do empresário")
	_check(serialized == JSON.stringify(w.to_dict()), "Leitura do empresário alterou o save")
	f.injury = {"weeks":4, "name":"Teste"}
	_check(Review.training(w, f).is_empty(), "Atleta lesionado")
	w.role = "presidente"
	serialized = JSON.stringify(w.to_dict())
	_controls(w, f)
	var watch := Review.watch(w)
	_check(not watch.is_empty() and watch[0].id == f.id and watch[0].score == 110, "Conflito de data")
	_check(not watch.is_empty() and watch[0].issue.route == "org_event", "Acesso ao card da presidência")
	_check(Review.watch(w,"contract").is_empty(), "Não misturar contratos de empresário")
	_check(Review.training(w, o).is_empty(), "Sem treino na presidência")
	_check(serialized == JSON.stringify(w.to_dict()), "Leitura da presidência alterou o save")
	b.status = "feita"
	f.bout_id = -1
	f.injury.clear()
	_check(Review.review(w,f).items.any(func(i): return i.route == "titles"), "Defesa de título")
	ev.bouts.clear()
	o.bout_id = -1
	var options := Review.watch(w, "sport")
	_check(options[0].issue.route == "book" and options[0].issue.args.event == ev.id, "Reserva do campeão")
	_check(ev.bouts.is_empty() and f.bout_id < 0, "Consulta marcou luta")
	ev.report.sales = true
	_check(Review.watch(w, "sport")[0].issue.route == "titles", "Card fechado")
	_check(w.rng.state == state, "Leitura consumiu sorteio")
	print("WEEKLY REVIEW ", count, " verificações / ", failures, " falhas")
	quit(1 if failures else 0)
