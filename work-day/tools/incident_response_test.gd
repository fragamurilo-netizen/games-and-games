extends Node
## Ocorrências e consequências no relógio do jogo, sem depender do sorteio de impacto.
var failures := 0
var checks := 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func run(cid: String, kind: String, outcome: String, observed: bool) -> void:
	var sim := OfficeSim.new()
	sim.setup(cid, "f", 777)
	sim._next_check = INF
	for i in 16:
		sim.tick(0.25)
	var people := sim.confrontation.targets()
	check(people.size() >= 3, cid + " equipe presente")
	if people.size() < 3:
		return
	var first := people[0]
	var caller := people[1]
	var other := people[2]
	var witnesses := [caller.id, other.id] if observed else []
	var budget := sim.money
	var serious := outcome in ["fatal", "critical"]
	var key := cid + " " + outcome
	sim.response.report(kind, first, outcome, witnesses, first.pos)
	var receipt := sim.response.records[0]
	check(sim.money == budget - receipt.cost and sim.boss.legal_total == receipt.cost, key + " cobrança")
	check(first.recusou and sim.report.queixas == 1, key + " denúncia")
	check(not sim.response.visual(first.id).is_empty() == serious, key + " vítima no chão")
	if not observed and kind == "prank":
		check(not sim.response.serving() and receipt.resolved, key + " denúncia interna")
		return
	if observed:
		check(caller.ocupado_chefe and caller.pose == "celular" and receipt.caller == caller.id, key + " telefonema")
		if serious:
			check(other.status == "saindo", key + " fuga")
	check(sim.response.serving() and not sim.response.blocked(), key + " despacho")
	for i in 32:
		sim.tick(0.25)
		if sim.response.blocked():
			break
	check(sim.response.blocked() and sim.response.emergency.medical == serious, key + " chegada")
	sim.boss_go_desk()
	check(not sim.boss.moving, key + " depoimento")
	for i in 32:
		sim.tick(0.25)
	check(not sim.response.serving() and receipt.resolved and sim.response.casualties.is_empty(), key + " resolução")
	check(not caller.ocupado_chefe, key + " testemunha liberada")
	var held := serious or kind == "shoot" or (kind == "punch" and observed and outcome != "miss")
	check(held == sim.day_over and held == sim.boss.detained, key + " detenção")
	if not serious:
		return
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.hr.to_save()))
	var restored := OfficeSim.new()
	restored.setup(cid, "f", 777)
	restored.hr.from_save(saved)
	check(restored.response.total == 1 and restored.response.records[0].victim == first.id and restored.boss.detained, key + " registro persistente")
	for game: OfficeSim in [sim, restored]:
		var victim: Employee = game.by_id[first.id]
		check(victim.status == ("morto" if outcome == "fatal" else "hospital"), key + " fora do trabalho")
		game.next_day()
		check(game.response.suspended_until >= game.day and not game.boss.detained, key + " supervisão")
		for i in 28:
			game.tick(0.5)
		check(not victim.present() and victim.gone() == (outcome == "fatal"), key + " ausência")
		game.next_day()
		check(victim.status == ("morto" if outcome == "fatal" else "casa"), key + " situação ao terceiro dia")


func _ready() -> void:
	for cid in ["agencia", "atendimento", "advocacia"]:
		run(cid, "prank", "humiliated", false)
		run(cid, "prank", "humiliated", true)
		run(cid, "punch", "miss", true)
		run(cid, "punch", "hurt", true)
		run(cid, "shoot", "miss", false)
		run(cid, "shoot", "critical", true)
		run(cid, "shoot", "fatal", true)
	print("Ocorrências e RH | verificações ", checks, " | falhas ", failures)
	get_tree().quit(1 if failures else 0)
