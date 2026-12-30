extends SceneTree
## godot --headless --path . -s res://tools/house_projects_probe.gd
const P := preload("res://scripts/systems/house_projects.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_idle()
	_manager()
	_president()
	_career()
	print("PROJETOS | %d verificações, %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(test: bool, why: String) -> void:
	checks += 1
	if not test:
		failures += 1
		push_error(why)


func _world(role: String) -> GameWorld:
	var w := GameWorld.new()
	w.role = role
	w.next_id = 0
	w.rng.seed = 2027
	var t := Team.new()
	t.id = w.new_id()
	t.name = "TST"
	t.balance = 2000000.0
	w.user_team_id = t.id
	w.teams[t.id] = t
	for i in 18:
		var f := Fighter.new()
		f.id = w.new_id()
		f.first = "Teste %d" % i
		f.division = "M70"
		f.birth_year = 2006
		if i == 0 and not w.is_president():
			f.team_id = t.id
		w.fighters[f.id] = f
	w.champions["M70"] = 2
	w.rankings["M70"] = range(3, 13)
	Season.ensure(w)
	return w


func _event(w: GameWorld, pairings: Array, crowd := 700) -> FightEvent:
	var e := FightEvent.new()
	e.id = w.new_id()
	e.tier = 2
	e.week = w.week
	e.closed = true
	e.done = true
	e.report = {"capacity": 1000, "crowd": crowd}
	w.events[e.id] = e
	for pair in pairings:
		var b := Bout.new()
		b.id = w.new_id()
		b.week = w.week
		b.event_id = e.id
		b.a = int(pair[0])
		b.b = int(pair[1])
		b.status = "feita"
		b.result = {"winner": b.a, "method":"FIN", "missed_weight":pair[2] if pair.size() >= 3 else []}
		w.bouts[b.id] = b
		e.bouts.append(b.id)
	return e


func _turn(w: GameWorld, weeks := 1) -> void:
	for i in weeks:
		var events := Calendar.events_in_week(w, w.week)
		P.week(w, events)
		P.week(w, events)
		w.week += 1


func _idle() -> void:
	for role in ["atleta", "presidente", "empresario"]:
		var w := _world(role)
		var state := w.rng.state
		var before := JSON.stringify(w.support)
		P.modes(w)
		P.targets(w)
		P.history(w)
		P.week(w, [])
		_check(not P.start(w, "inválido", "2") and JSON.stringify(w.support) == before and state == w.rng.state, "Consulta ou semana alterou o mundo sem projeto")
		if role == "atleta":
			_check(not P.start(w, "base", "team"), "Modo atleta não participa")


func _manager() -> void:
	var w := _world("empresario")
	var t := w.user_team()
	var f := w.fighter(2)
	t.balance = 5500.0
	_check(not P.start(w, "preparo", "2"), "Caixa insuficiente")
	t.balance = 11000.0
	_check(not P.start(w, "vitrine", "3") and not P.start(w, "destaque", "M70"), "Atleta ou cargo incorreto")
	_event(w, [[2,3]])
	_check(P.start(w, "vitrine", "2") and t.balance == 0.0, "Investimento debitado")
	_check(not P.start(w, "base", "team") and not P.review(w, "stop"), "Projeto único e revisão fechada")
	_turn(w)
	_event(w, [[2, 3, [2.0]]])
	_turn(w, 3)
	_check(P.active(w).score == 0 and P.active(w).log.size() == 4, "Luta anterior e vitória acima do peso")
	_check(P.review_open(P.active(w)) and not P.review(w, "extra"), "Saldo insuficiente para ampliar")
	_check(P.review(w, "keep") and not P.review(w, "stop"), "Decisão única")
	_event(w, [[2, 3]])
	_turn(w, 4)
	_check(P.active(w).is_empty() and P.history(w)[0].result == "won" and t.balance == 24000 and f.popularity == 14, "Vitória e prêmio")
	_check(P.start(w, "preparo", "2"), "Segundo projeto")
	f.condition = 91
	_turn(w)
	f.injury = {"weeks": 2}
	_turn(w, 2)
	f.injury.clear()
	f.suspension = 1
	_turn(w)
	_check(f.condition == 93 and P.active(w).score == 1, "Recuperação respeita lesão e suspensão")
	f.suspension = 0
	_check(P.review(w, "extra") and not P.review(w, "extra"), "Prorrogação única")
	_turn(w, 6)
	_check(P.history(w)[0].result == "won" and P.history(w)[0].expense == 9100 and t.balance == 18900, "Objetivo só é alcançável com extensão")
	_check(P.start(w, "base", "team"), "Formação")
	w.fighter(3).team_id = t.id
	w.fighter(4).team_id = t.id
	_turn(w, 4)
	_check(P.active(w).score == 2, "Duas novas promessas")
	w.fighter(4).team_id = -1
	_turn(w, 4)
	_check(P.history(w)[0].result == "lost" and P.history(w)[0].support == -2, "Saída antes da data final")
	_check(P.start(w, "preparo", "2"), "Projeto com atleta que vai sair")
	f.team_id = -1
	_turn(w)
	_check(P.history(w)[0].result == "left" and P.active(w).is_empty(), "Atleta que saiu não recebe o bônus")


func _president() -> void:
	var w := _world("presidente")
	var t := w.user_team()
	_check(P.start(w, "revelacao", "M70"), "Projeto da categoria")
	w.rankings["M70"] = []
	_event(w, [[2,3], [12,13], [14,15,[15]]])
	_turn(w)
	_event(w, [[14,13]])
	var rival := _event(w, [[16,17]])
	w.bout(int(rival.bouts[0])).lg = "vfl"
	_turn(w, 3)
	_check(P.active(w).score == 2, "Impede campeão, top 10 anterior, pesagem ruim, repetição e rival")
	w.support = JSON.parse_string(JSON.stringify(w.support))
	_event(w, [[15,16]])
	_turn(w, 4)
	_check(P.history(w)[0].result == "won" and w.fighter(13).popularity == 12 and w.fighter(2).popularity == 10, "Revelados ganham popularidade")
	_check(P.start(w, "destaque", "M70"), "Casa cheia")
	_event(w, [[2,3], [4,5]], 699)
	_turn(w)
	var prelim := _event(w, [[2,3],[4,5],[6,7],[8,9],[10,11],[12,13]])
	for i in range(1, 6):
		w.bout(int(prelim.bouts[i])).division = "M84"
	_turn(w)
	_event(w, [[2,3],[4,5]])
	_turn(w, 2)
	_check(P.active(w).score == 1, "Não conta preliminares, baixa ocupação ou o mesmo evento duas vezes")
	var before := t.balance
	_check(P.review(w, "stop") and t.balance == before + 90000 and P.history(w)[0].support == 0, "Reembolso e fim sem penalidade")
	_check(P.start(w, "destaque", "M70"), "Segunda tentativa")
	_event(w, [[2,3]], 710)
	_turn(w)
	_event(w, [[4,5]], 780)
	_turn(w, 7)
	_check(P.history(w)[0].income == 670000 and P.history(w)[0].support == 4, "Prêmio por duas boas noites")


func _career() -> void:
	var w := Career.new_career("Academia", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	_check(P.start(w, "base", "team"), "Academia sem atletas")
	for i in 4:
		Career.advance_week(w, true)
	_check(P.review_open(P.active(w)), "Virada real de quatro semanas")
	var snapshot := JSON.stringify(w.to_dict())
	var restored := GameWorld.from_dict(JSON.parse_string(snapshot))
	_check(restored.rng.state == w.rng.state, "RNG intacto na leitura")
	print("BALANÇO 4 | original ", w.user_team().balance, " lido ", restored.user_team().balance)
	_check(P.review(restored, "extra") and P.review(w, "extra"), "Persistência de operação e janela de revisão")
	# Isola os lançamentos do projeto da simulação do mundo, que arredonda
	# atributos ao gravar. O save e a carreira original pagam o mesmo valor.
	var old_state := w.rng.state
	_turn(w, 6)
	_turn(restored, 6)
	_check(P.history(w)[0].result == "lost" and P.history(restored)[0].log.size() == 10, "Prazo de 10 semanas sobreviveu à gravação")
	_check(is_equal_approx(restored.user_team().balance, w.user_team().balance) and restored.rng.state == w.rng.state and w.rng.state == old_state, "Continuidade de saldo e RNG do projeto")
