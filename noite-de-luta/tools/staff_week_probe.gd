extends SceneTree
## godot --headless --path . --script res://tools/staff_week_probe.gd

const Classes := preload("res://scripts/systems/gym_classes.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
const Desk := preload("res://scripts/systems/assistant_desk.gd")
var failed := 0


func _ok(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed += 1


func _initialize() -> void:
	var w := Career.new_career("Alvorada", "ALV", "BRA", "Recife", Color.RED, Color.WHITE, 350000, 2168)
	var t := w.user_team()
	t.staff.clear()
	var instructor := StaffMarket.make(w, "boxe", 77)
	var physio := StaffMarket.make(w, "fisio", 70)
	var psych := StaffMarket.make(w, "psicologo", 55)
	t.staff = [instructor, physio, psych]
	var athletes := []
	for division: String in ["F52", "M77", "F61"]:
		var f := FighterGenerator.make(w, division, 42.0)
		f.team_id = t.id
		f.contract = {"fights": 6}
		f.potential = 97.0
		f.condition = 88.0
		f.morale = 73.0
		w.fighters[f.id] = f
		athletes.append(f)
	var one: Fighter = athletes[0]
	var two: Fighter = athletes[1]
	var three: Fighter = athletes[2]
	var funds := t.balance
	var rng := w.rng.state
	t.facilities.ringue = 0
	_ok(Classes.hold(w, instructor, "maos", [one, one]) != "", "Participante repetido")
	_ok(Classes.hold(w, instructor, "maos", athletes) != "", "Limite do espaço")
	t.facilities.ringue = 1
	_ok(Classes.hold(w, instructor, "queda", [one]) != "", "Especialidade")
	two.injury = {"weeks": 2}
	_ok(Classes.hold(w, instructor, "maos", [one, two]) != "", "Lesão")
	two.injury.clear()
	_ok(t.balance == funds and not one.training.has("group"), "Cobrança em erro")
	var start := one.a("maos")
	one.progress.maos = 0.99
	var base := Classes.forecast(w, instructor, one, "maos", 2)
	_ok(Classes.hold(w, instructor, "maos", [one, two]) == "", "Turma")
	_ok(one.condition == 86.0 and one.a("maos") == start + 1.0 and t.balance == funds - Classes.charge(instructor, 2), "Resultado")
	_ok(Classes.hold(w, physio, "descanso", [one]) != "", "Duas turmas por atleta")
	_ok(Classes.hold(w, instructor, "defesa", [three]) != "", "Duas turmas por técnico")
	_ok(Coach.enroll(w, instructor, "quality") != "", "Formação simultânea")
	_ok(Classes.hold(w, physio, "descanso", [three]) == "" and three.condition > 88.0, "Recuperação")
	_ok(w.rng.state == rng, "Sorteio da carreira")
	var read := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var s2 := read.user_team().staff_of("boxe")
	var a2 := read.fighter(one.id)
	_ok(Classes.hold(read, s2, "maos", [a2]) != "", "Trava após salvar")
	read.week += 1
	var plus := Classes.forecast(read, s2, a2, "maos", 2)
	_ok(int(plus.streak) == 2 and plus.gain > base.gain, "Continuidade de treino")
	_ok(Classes.hold(read, read.user_team().staff_of("psicologo"), "confianca", [a2]) == "" and a2.morale > 73.0, "Psicologia")
	_ok(not Desk.agenda(read).is_empty(), "Agenda da academia")
	read.user_team().staff.append(StaffMarket.make(read, "assistente", 75))
	a2.morale = 20.0
	_ok(not Desk.once(read, "lutas") and Desk.once(read, "conversas"), "Ação pontual")
	_ok(not Desk.once(read, "conversas") and not Assistant.on(read, "conversas") and Morale.talk_wait(read, a2) > 0, "Delegação não deve continuar")
	var org := Org.new_career("Circuito Maré Alta", "CMA", "BRA", Color.RED, Color.WHITE, 50000000, 2168)
	var before := org.rng.state
	var id := org.next_id
	var leader := Desk.secretary(org)
	_ok(leader == Desk.secretary(org) and not Desk.agenda(org).is_empty(), "Secretaria estável")
	var cards := Desk.open_cards(org)
	_ok(before == org.rng.state and id == org.next_id, "Abrir a agenda alterou a liga")
	_ok(not cards.is_empty(), "Esperava cards com vagas")
	if not cards.is_empty():
		var ev: FightEvent = cards[0].event
		var plans := Desk.pitches(org, ev)
		_ok(not plans.is_empty() and org.rng.state == before, "Analisar card modifica o sorteio")
		for row: Dictionary in plans:
			_ok(Org.book_reason(org, ev, row.a, row.b) == "" and row.a != row.b, "Dupla indisponível")
		var n := Org.event_bouts(org, ev).size()
		var req := {ev.id: cards[0].open}
		var stale := req.duplicate()
		stale[-1] = 3
		_ok(Desk.fill(org, stale).error != "" and org.rng.state == before, "Seleção vencida")
		var result := Desk.fill(org, req)
		_ok(result.error == "" and result.n > 0 and Org.event_bouts(org, ev).size() == n + result.n, "Preenchimento focal")
		_ok(Desk.fill(org, req).error != "" and not Assistant.recent(org, 1).is_empty(), "Repetição após confirmar")
	print("Turmas e assistência · falhas ", failed)
	quit(int(failed != 0))
