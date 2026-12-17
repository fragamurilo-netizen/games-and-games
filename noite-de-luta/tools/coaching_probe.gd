extends SceneTree
## godot --headless --path . --script res://tools/coaching_probe.gd

const Coach := preload("res://scripts/systems/coaching.gd")
var errors := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		errors += 1


func _hire(w: GameWorld, role: String) -> void:
	for s: Dictionary in w.staff_market:
		if s.role == role:
			_check(StaffMarket.hire(w, s).is_empty(), "Contratação")
			return
	_check(false, "Sem candidato")


func _initialize() -> void:
	var w := Career.new_career("Projeto", "TT", "BRA", "Recife", Color.RED, Color.WHITE, 300000.0, 2027)
	var t := w.user_team()
	var f := FighterGenerator.make(w, "M70", 45.0)
	f.team_id = t.id
	f.potential = 92.0
	f.condition = 100.0
	f.birth_year = w.year() - 22
	f.contract = {"cut": 0.2, "fights": 8}
	w.fighters[f.id] = f
	_hire(w, "striking")
	_hire(w, "wrestling")
	_hire(w, "assistente")
	var s := t.staff_of("striking")
	var asst := Assistant.who(w)
	var before := t.balance
	var seed_before := w.rng.state
	var wages := t.weekly_wages()
	var skill := "treino" if int(Assistant.attrs_of(asst).treino) < 98 else String(Assistant.best_worst(asst)[1])
	var plan := Coach.course(asst, skill)
	_check(Coach.start(w, s, f, "maos", true) == "", "Treino individual")
	_check(Coach.start(w, t.staff_of("wrestling"), f, "queda", false) != "", "Não pode repetir atleta")
	_check(Coach.enroll(w, s, "quality") != "", "Choque de horários")
	_check(Coach.enroll(w, asst, skill) == "", "Curso de assistente")
	_check(t.balance == before - Coach.price(s, true) - float(plan.cost), "Preço inicial")
	_check(w.rng.state == seed_before, "O agendamento alterou o sorteio")
	var baseline := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	Coach.cancel(baseline, baseline.user_team().staff_of("striking"))
	var other := baseline.fighter(f.id)
	Development._train(baseline, other, baseline.user_team(), 22)
	Development._train(w, f, t, 22)
	_check(w.rng.state == baseline.rng.state, "O treino consumiu sorteios extras")
	var delta := f.a("maos") - other.a("maos") + float(f.progress.maos) - float(other.progress.maos)
	_check(delta > 0.0 and absf(delta - float(s.lesson.extra)) < 0.001, "O ganho efetivo divergiu do relatório")
	_check(f.condition == other.condition - Coach.FATIGUE, "Esforço adicional")
	_check(f.progress.queda == other.progress.queda, "Efeito em habilidade errada")
	var wallet := t.balance
	_check(Coach.switch_load(w, s) == "" and t.balance == wallet + 450.0, "Mudança de carga reembolsou aulas já dadas")
	_check(Coach.switch_load(w, s) == "" and t.balance == wallet, "Alternar a carga alterou o caixa")
	w = GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	t = w.user_team()
	f = w.fighter(f.id)
	s = t.staff_of("striking")
	asst = Assistant.who(w)
	_check(Coach.session(w, f, t).is_empty(), "Sessão dupla")
	w.week += 1
	f.injury = {"weeks": 2}
	_check(Coach.session(w, f, t).is_empty(), "Treino com lesão")
	f.injury.clear()
	f.training.off = w.week
	_check(Coach.session(w, f, t).is_empty(), "Treino na folga")
	f.training.erase("off")
	f.condition = 55.0
	_check(not Coach.session(w, f, t).hard, "Não aliviou a carga")
	f.condition = 100.0
	for i in 4:
		if i < 3:
			Development._train(w, f, t, 22)
		Coach.week(w)
		w.week += 1
	_check(s.has("report") and not s.has("lesson") and float(s.report.extra) > 0, "Ciclo incompleto")
	_check(Assistant.attr(w, skill) == float(plan.to) and t.weekly_wages() == wages + float(plan.raise), "Formação ou folha incorreta")
	_check(Coach.enroll(w, s, "quality") == "", "Curso técnico")
	var quality := float(s.quality)
	for i in 4:
		Coach.week(w)
		w.week += 1
	_check(float(s.quality) == minf(98, quality + 5), "Qualidade não mudou")
	_check(Coach.start(w, s, f, "defesa", false) == "", "Novo ciclo")
	var cand: Dictionary = w.staff_market.filter(func(a: Dictionary): return a.role == "striking")[0]
	t.balance = 0
	_check(not StaffMarket.replace_member(w, s, cand).is_empty() and s.has("lesson") and t.staff.has(s), "Troca sem reserva dispensou titular")
	t.balance = 50000.0
	var after := t.balance + Coach.refund(s) - 2.0 * float(s.wage)
	_check(StaffMarket.replace_member(w, s, cand) == "" and t.balance == after and not t.staff.has(s), "Rescisão ou reembolso incorreto")
	_check(not StaffMarket.replace_member(w, s, cand).is_empty(), "Candidato reaproveitado")
	print("Academia · ganho adicional %.3f · curso +%d · falhas %d" % [delta, int(plan.to) - int(plan.from), errors])
	quit(1 if errors else 0)
