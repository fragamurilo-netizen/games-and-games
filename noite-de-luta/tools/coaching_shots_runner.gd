extends "res://tools/inicio_shots_runner.gd"
## godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=coaching_shots_runner --out=DIR

const Coach := preload("res://scripts/systems/coaching.gd")
const UI := preload("res://scripts/ui/coaching_ui.gd")


func _capture(label: String) -> void:
	await _frames(4)
	for i in 420:
		if Portraits.pending() == 0:
			break
		await _frames(1)
	await _frames(6)
	await _shot(label)


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "NE", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 550000.0, 2027)
	var t := w.user_team()
	t.facilities = {"tatame": 2, "ringue": 2, "fisico": 1, "recup": 1, "aloja": 1, "video": 1}
	t.reputation = 48
	for role: String in ["striking", "jiujitsu", "assistente", "fisico", "fisio"]:
		for cand: Dictionary in w.staff_market:
			if cand.role == role:
				StaffMarket.hire(w, cand)
				break
	for div: String in ["M70", "F57", "M84", "F61"]:
		var f := FighterGenerator.make(w, div, 53.0)
		f.team_id = t.id
		f.condition = 98
		f.potential = 86
		f.birth_year = w.year() - 22
		f.contract = {"cut": 0.2, "fights": 6}
		w.fighters[f.id] = f
	var roster := w.user_fighters()
	var a: Fighter = roster[0]
	var b: Fighter = roster[1]
	var asst := Assistant.who(w)
	var subject := "treino" if int(Assistant.attrs_of(asst).treino) < 98 else String(Assistant.best_worst(asst)[1])
	Coach.start(w, t.staff_of("striking"), a, "maos", true)
	Coach.enroll(w, asst, subject)
	Assistant.set_area(w, "camp", true)
	for i in 2:
		Career.advance_week(w, true)
	Coach.start(w, t.staff_of("jiujitsu"), b, "finalizacao", false)
	Facilities.start(w, "nutri")
	w = GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	t = w.user_team()
	GameManager.world = w
	Tutorial.skip(w)
	UIManager.goto("hub")
	UIManager.push("gym")
	await _frames(25)
	await _capture("01-casa")
	var ui = UIManager.current()
	ui._select("treino")
	await _capture("02-treino")
	var done := Callable(ui, "refresh")
	UI._plan(w, w.fighter(roster[2].id), t.staff_of("fisico"), ["cardio", "forca", "velocidade"], done)
	await _frames(12)
	await _capture("03-plano")
	UIManager.close_all_modals()
	ui._select("staff")
	await _frames(10)
	await _capture("04-comissao")
	UI._candidates(w, "striking", done)
	await _frames(12)
	await _capture("05-mercado")
	UIManager.close_all_modals()
	ui._select("fin")
	await _frames(10)
	await _capture("06-caixa")
	UIManager.push("assistant")
	await _frames(12)
	await _capture("07-assistente")
	UIManager.back()
	for i in 2:
		Career.advance_week(w, true)
	asst = Assistant.who(w)
	if asst.is_empty() or int(asst.get("diplomas", 0)) != 1:
		push_error("O assistente não concluiu a formação após recarregar a carreira")
		get_tree().quit(1)
		return
	ui._select("treino")
	await _capture("08-progresso")
	ui._select("staff")
	UI._courses(w, asst, Assistant.ATTRS.filter(func(k: String): return int(asst.attrs[k]) < 98), done)
	await _frames(12)
	await _capture("09-formacao")
	UIManager.close_all_modals()
	var f := w.fighter(roster[2].id)
	UI._plan(w, f, t.staff_of("fisico"), ["cardio", "forca"], done)
	await _frames(8)
	var modal: Control = UIManager._modals.back()
	for btn: Button in modal.find_children("*", "Button", true, false):
		if btn.text.begins_with(I18n.t("Força")) or btn.text == I18n.t("Intensivo").to_upper():
			btn.pressed.emit()
		if btn.text.begins_with(I18n.t("Quatro sessões").to_upper()):
			btn.pressed.emit()
			break
	var assigned := Coach.mentor(t, f.id)
	if assigned.is_empty() or assigned.lesson.skill != "forca" or not assigned.lesson.hard:
		push_error("A seleção na folha não chegou ao treino")
		get_tree().quit(1)
		return
	await _frames(8)
	print("Academia · formação, carreira recarregada e botões de treino · falhas 0")
	get_tree().quit()
