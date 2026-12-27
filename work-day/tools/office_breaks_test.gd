extends Node
## Verifica situações combináveis e efeitos nos três elencos. O contador de
## resultados distintos não inclui id, nome ou decoração textual de contexto.
var checks := 0
var errors := 0
var cases := 0
var outcomes := {}


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		errors += 1


func _matrix(s: OfficeSim) -> void:
	var breaks := s.breaks
	var d := breaks.data
	for room: String in ["O","C","K","M","R","L","A","T"]:
		if room not in s.layout.rooms:
			continue
		for kind: String in d.items:
			for tone: String in d.tones:
				for period: String in d.periods:
					for profile: String in d.profiles:
						var result := breaks.reaction(kind,tone,room,period,profile,0)
						cases += 1
						check(result.line != "" and result.context != "" and not result.effects.is_empty(), "combinação incompleta")
						outcomes[JSON.stringify([d.items[kind].needs, result.effects,result.complaint,result.upset])] = true


func _one(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid,"m",71)
	s.hour = 10
	s._next_check = INF
	_matrix(s)
	var e: Employee = s.staff[0]
	var o: Employee = s.staff[1]
	for worker: Employee in s.staff:
		worker.status = "casa"
		worker.chegada_h = 18.5
		s.ai._next_scan[worker.id] = INF
	var breaks := s.breaks
	var center := s.layout.room_center("O")
	s.boss.pos = s.layout.room_center("B")
	check(breaks.start("smoke","quiet") != "", "privacidade")
	s.boss.pos = center
	s.boss.sentado = false
	check(breaks.start("coffee","quiet").is_empty(), "iniciar café")
	breaks.cancel()
	check(breaks.spent == 0 and s.boss.task.is_empty(), "cancelamento antes de beber")
	check(breaks.start("beer","quiet").is_empty(), "iniciar cerveja")
	s._boss_update(0)
	s.abs_min += 2
	s._boss_update(2)
	check(s.boss.task.progress > 0 and s.boss.task.progress < 1 and breaks.pace()<1 and breaks.last.people == 0, "gole")
	breaks.cancel()
	check(breaks.taxi == 32 and breaks.spent == 9 and breaks.preview("beer","quiet").taxi == 0, "táxi cobrado uma vez")
	s.abs_min += 86
	check(is_equal_approx(breaks.pace(),1.0), "recuperação")
	e.status = "presente"
	e.pos = center + Vector3(0.55,0,0)
	e.tracos.etica = 0.89
	e.tracos.sociabilidade = 0.9
	e.estado.estresse = 20
	o.status = "presente"
	o.pos = s.layout.room_center("K")
	e.rel(o.id).amizade = 98
	var desks := DeskInteractions.new()
	desks.setup(s,[])
	var chat := OfficeGameChat.new()
	chat.setup(desks.pc, e.id)
	check(breaks.start("smoke","gossip") == "", "cigarro")
	for j in 12:
		s.abs_min += 0.5
		s._boss_update(0.5)
	check(s.boss.task.is_empty() and breaks.last.people == 1 and s.report.queixas == 1 and e.queixas == 1,"uma testemunha e queixa")
	check(o.mente.get("break_memory",{}).get("kind") == "rumor", "boato chegou ao amigo")
	check(chat.respond("Sobre a pausa").choices.size() == 3,"resposta contextual")
	var stress := e.v("estresse")
	check(chat.respond("O boato é falso").effect != "" and o.mente.get("break_memory",{}).get("resolved",false) and e.v("estresse") < stress, "desmentido coletivo")
	stress = e.v("estresse")
	check(chat.respond("O boato é falso").effect == "" and e.v("estresse") == stress and e.queixas == 1,"sem repetição ou retirada de queixa")
	var cash := s.money
	s.boss.pos = s.layout.room_center("R")
	check(breaks.start("smoke","quiet") == "", "recepção")
	s.abs_min += 6
	s._boss_update(6)
	check(s.money < cash and s.report.custos == cash - s.money, "custo do prédio")
	s.boss.pos = center
	for kind: String in ["coffee","snack","water"]:
		check(breaks.start(kind,"pressure") == "",kind)
		s.abs_min += 6
		s._boss_update(6)
		check(s.boss.task.is_empty() and e.acelera_ate > s.abs_min, "produção afetada pela pressão")
	var h := HomeSim.new()
	h.setup("m",72)
	h.after_work(s)
	h.arrive_home(19.1,1)
	var before := h.ledger.size()
	check(h.ledger[0].amount == -32 and h.ledger[1].amount == -breaks.spent, "extrato em casa")
	h.arrive_home(19.1,1)
	check(h.ledger.size() == before, "sem duplicar despesa")
	breaks.new_day()
	check(breaks.taxi == 0 and breaks.spent == 0 and breaks.counts.is_empty(), "virada do dia")
	chat.close()


func _ready() -> void:
	for cid in ["agencia","advocacia","atendimento"]:
		_one(cid)
	check(outcomes.size() >= 1000, "diversidade de efeitos")
	print("Intervalos · ", cases, " combinações por empresa somadas · ", outcomes.size(), " conjuntos de efeitos · ", checks, " verificações · ", errors, " falhas")
	get_tree().quit(1 if errors else 0)
