extends SceneTree
## godot --headless --path . --script res://tools/gym_session_probe.gd

const Session := preload("res://scripts/systems/gym_session.gd")
var failures := 0


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _member(w: GameWorld, div: String) -> Fighter:
	var f := FighterGenerator.make(w, div, 52.0)
	f.team_id = w.user_team_id
	f.potential = 92.0
	f.condition = 100.0
	f.birth_year = w.year() - 24
	f.contract = {"cut": 0.2, "fights": 8}
	w.fighters[f.id] = f
	return f


func _initialize() -> void:
	var w := Career.new_career("Maré", "MAR", "BRA", "Recife", Color.RED, Color.WHITE, 300000.0, 2171)
	var a := _member(w, "M70")
	var b := _member(w, "M70")
	var c := _member(w, "F52")
	var t := w.user_team()
	var budget := t.balance
	var before := w.rng.state
	var history := a.record.duplicate()
	var seen := w.fighters.size()
	var guest := Session.visitor(w, c)
	_check(Session.partners(w, c).size() == 1 and guest.division == c.division, "Sem dupla da casa")
	_check(Session.reason(w, a, a, false) != "" and Session.reason(w, c, a, false) != "", "Dupla inválida")
	b.injury = {"weeks": 2}
	_check(Session.reason(w, a, b, false) != "", "Lesão do parceiro")
	b.injury = {}
	b.suspension = 1
	_check(Session.reason(w, a, b, false) != "", "Suspensão do parceiro")
	b.suspension = 0
	a.training.off = w.week
	_check(Session.reason(w, a, b, false) != "", "Folga")
	a.training.erase("off")
	b.condition = 80.0
	_check(Session.reason(w, a, b, true) != "", "Carga incompatível")
	b.condition = 100.0
	var start := Session._simulate(w, a, b, "maos", false, 1)
	var repeat := Session._simulate(w, a, b, "maos", false, 1)
	_check(start == repeat and start.beats.size() > 0, "Repetibilidade")
	a.progress.maos = 0.998
	var hands := a.a("maos")
	var first := Session.start(w, a, b, "maos", false, 1)
	_check(first.error == "" and first.data.n == 1 and first.beats.size() > 0, "Primeiro round")
	_check(a.condition < 100.0 and b.condition < 100.0 and a.a("maos") == hands + 1.0, "Carga e progresso")
	_check(a.record == history and t.balance == budget and w.rng.state == before, "Cartel, caixa ou sorteio da carreira")
	_check(Session.start(w, a, b, "maos", false, 1).error != "", "Cobrança duplicada")
	var clone := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var a2 := clone.fighter(a.id)
	var b2 := clone.fighter(b.id)
	_check(Session.rounds(clone, a2) == 1 and Session.rounds(clone, b2) == 1, "Registro após recarregar")
	if not first.data.stop:
		_check(Session.start(clone, a2, Session.visitor(clone, a2), "queda", false, 2).error != "", "Troca de parceiro no intervalo")
		_check(Session.start(clone, a2, b2, "queda", true, 2).error == "", "Retomada")
	_check(Session.blocked(clone, a2) != "", "Limite semanal")
	clone.week += 1
	_check(Session.rounds(clone, a2) == 0, "Virada da semana")
	c.potential = 30.0
	var old_skill := c.a("defesa")
	t.balance = 0.0
	_check(Session.start(w, c, guest, "defesa", false, 1).error != "", "Saldo insuficiente")
	t.balance = budget
	var solo := Session.start(w, c, guest, "defesa", false, 1)
	_check(solo.error == "" and solo.data.gain == 0.0 and c.a("defesa") == old_skill, "Teto")
	_check(t.balance == budget - Session.FEE and w.rng.state == before and w.fighters.size() == seen, "Custo ou contaminação do mundo")
	print("Academia · ações ", start.beats.size(), " · treino ", first.data, " · falhas ", failures)
	quit(int(failures > 0))
