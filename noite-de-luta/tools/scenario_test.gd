extends SceneTree
## Cenários com objetivo (Scenarios), o teste rápido da verificação: cada cenário começa como
## prometido (papel, caixa, elenco, prazo), atravessa algumas semanas, volta igual do save, e as
## três saídas funcionam (meta cumprida com medalha, prazo vencido, quebra). A calibração das
## metas é com a sonda longa (tools/scenario_probe.gd). Não deixa medalha no aparelho.
## godot --headless --path . --script res://tools/scenario_test.gd

var fails := 0


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["ok  " if ok else "FALHA", what])
	if not ok:
		fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var keep := FileAccess.get_file_as_string(Scenarios.MEDALS_PATH) if FileAccess.file_exists(Scenarios.MEDALS_PATH) else ""
	if FileAccess.file_exists(Scenarios.MEDALS_PATH):
		DirAccess.remove_absolute(Scenarios.MEDALS_PATH)
	for id: String in Scenarios.ORDER:
		var d := Scenarios.info(id)
		var w := Scenarios.new_world(id, 77)
		var t := w.user_team()
		_check(Scenarios.id_of(w) == id and Scenarios.state(w) == "", "%s: começa ativo" % id)
		_check(w.is_president() == (String(d["role"]) == "presidente"), "%s: papel certo" % id)
		_check(Scenarios.weeks_left(w) == int(d["weeks"]), "%s: prazo de %d semanas" % [id, int(d["weeks"])])
		var hint := Scenarios.checkpoint(w)
		_check(hint != "" and not hint.contains("%s"), "%s: etapa da temporada (%s)" % [id, hint])
		match id:
			"vermelho":
				_check(t.balance < 0.0 and Facilities.level(t, "tatame") == 1, "vermelho: começa devendo, com tatame grande")
				_check(w.user_fighters().size() == 2 and not t.staff.is_empty(), "vermelho: dois lutadores e um professor")
			"promessa":
				var p := w.fighter(int(w.scenario["fid"]))
				_check(p != null and p.team_id == w.user_team_id and not p.is_pro() and p.age(w.year(), w.month()) == 19, "promessa: amador de 19 anos na equipe")
			"liga":
				_check(is_equal_approx(t.balance, Scenarios.LIGA_FUNDS) and t.reputation <= Scenarios.LIGA_REP + 0.01, "liga: caixa e prestígio baixos")
		for i in 4:
			for o: Dictionary in w.offers.duplicate():
				if w.offers.has(o):
					Matchmaker.accept_offer(w, o)
			Career.advance_week(w, true)
		_check(Scenarios.state(w) == "" and Scenarios.progress(w) != "" and Scenarios.line(w).contains("·"), "%s: segue depois de 4 semanas (%s)" % [id, Scenarios.line(w)])
		var back := GameWorld.from_dict(w.to_dict())
		_check(Scenarios.id_of(back) == id and int(back.scenario["due"]) == int(w.scenario["due"]) and Scenarios.progress(back) == Scenarios.progress(w), "%s: volta igual do save" % id)
		# Prazo vencido: encerra sem medalha.
		var late := GameWorld.from_dict(w.to_dict())
		late.scenario["due"] = late.week
		Scenarios.week(late)
		_check(Scenarios.state(late) == ("ok" if Scenarios.reached(late) else "falhou"), "%s: prazo vencido encerra" % id)
	# Meta cumprida: a academia com o caixa da meta ganha a medalha.
	var w2 := Scenarios.new_world("vermelho", 78)
	w2.user_team().add_money(w2.week, "teste", Scenarios.VERMELHO_CASH + 1.0 - w2.user_team().balance)
	Scenarios.week(w2)
	_check(Scenarios.state(w2) == "ok" and Scenarios.medals().has("vermelho"), "vermelho: meta cumprida dá medalha")
	_check(Scenarios.checkpoint(w2) == "", "Cenário concluído não cobra outra meta")
	_check(Scenarios.line(w2).begins_with("Medalha"), "vermelho: o Início diz que a medalha veio")
	# Quebra: o socorro do banco encerra o cenário.
	var w3 := Scenarios.new_world("vermelho", 79)
	w3.life["bailout"] = float(w3.life.get("bailout", 0.0)) + 1.0
	Scenarios.week(w3)
	_check(Scenarios.state(w3) == "falhou", "vermelho: quebrar encerra o cenário")
	# Liga no negativo encerra.
	var w4 := Scenarios.new_world("liga", 80)
	w4.user_team().add_money(w4.week, "teste", -w4.user_team().balance - 1.0)
	Scenarios.week(w4)
	_check(Scenarios.state(w4) == "falhou", "liga: caixa negativo encerra")
	# Carreira livre não tem cenário.
	var free := Career.new_career("Livre", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 81)
	Career.advance_week(free, true)
	_check(not Scenarios.active(free) and Scenarios.line(free) == "", "carreira livre sem cenário")
	if keep != "":
		FileAccess.open(Scenarios.MEDALS_PATH, FileAccess.WRITE).store_string(keep)
	elif FileAccess.file_exists(Scenarios.MEDALS_PATH):
		DirAccess.remove_absolute(Scenarios.MEDALS_PATH)
	print("FALHAS %d" % fails)
	quit(1 if fails > 0 else 0)
