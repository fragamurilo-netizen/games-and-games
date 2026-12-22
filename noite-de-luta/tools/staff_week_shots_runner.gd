extends "res://tools/inicio_shots_runner.gd"
## Rodar com XDG_DATA_HOME isolado: as ações de teste podem salvar a carreira.
## godot --resolution 390x844 --script res://tools/design_shots.gd -- --runner=staff_week_shots_runner --out=DIR
const Classes := preload("res://scripts/systems/gym_classes.gd")
const CoachUI := preload("res://scripts/ui/coaching_ui.gd")
const Desk := preload("res://scripts/systems/assistant_desk.gd")
var issues := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		issues += 1


func _set_world(w: GameWorld) -> void:
	Tutorial.skip(w)
	w.pops.clear()
	GameManager.world = w
	UIManager.goto("hub")
	await _frames(6)


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	if "--so-presidente" in OS.get_cmdline_user_args():
		await _president()
		return
	var w := Career.new_career("Equipe Maré Alta", "MAR", "BRA", "Recife", Color("#BF222B"), Color.WHITE, 350000.0, 2182)
	var t := w.user_team()
	t.facilities = {"tatame": 2, "ringue": 2, "fisico": 2, "recup": 1, "video": 2}
	t.staff.clear()
	for role: String in ["striking", "boxe", "fisio", "psicologo", "assistente"]:
		t.staff.append(StaffMarket.make(w, role, 74.0))
	var list := []
	for div: String in ["F57", "M70", "M70", "F57"]:
		var f := FighterGenerator.make(w, div, 56.0, 24, false, "BRA")
		f.team_id = t.id
		f.condition = 94.0
		f.potential = 96.0
		f.contract = {"cut": 0.2, "fights": 6}
		f.morale = 74.0
		w.fighters[f.id] = f
		list.append(f)
	list[0].morale = 37.0
	list[2].condition = 79.0
	await _set_world(w)
	await _shot("01-inicio")
	UIManager.push("assistant")
	await _shot("02-assistente")
	var desk: Variant = UIManager.current()
	var items := Desk.agenda(w)
	for item: Dictionary in items:
		if item.route == "group":
			desk._open(w, item)
			await _shot("03-recuperacao")
			_check(UIManager.has_modal(), "Sem folha de recuperação")
			UIManager.close_all_modals()
			break
	for item: Dictionary in items:
		if item.route == "gym" and item.args.has("talk"):
			desk._open(w, item)
			await _frames(9)
			_check(UIManager.has_modal(), "Conversa direta")
			UIManager.close_all_modals()
			UIManager.back()
			await _frames(8)
			break
	desk._select("tasks")
	await _shot("04-delegar")
	if "--so-academia" in OS.get_cmdline_user_args():
		desk._once(w, "conversas")
		await _frames(7)
		_check(UIManager.has_modal(), "Confirmação da ação única")
		UIManager.close_all_modals()
	UIManager.push("gym", {"tab": "staff"})
	await _shot("05-comissao")
	var gym: Variant = UIManager.current()
	var coach := t.staff_of("striking")
	CoachUI.group_plan(w, coach, gym.refresh)
	await _shot("06-turma")
	UIManager.close_all_modals()
	var plan := Classes.suggest(w, coach)
	_check(Classes.hold(w, coach, plan.key, plan.people) == "", "Aula")
	gym._select("treino")
	await _shot("07-treino")
	CoachUI.group_report(w, coach)
	await _shot("07-resumo")
	UIManager.close_all_modals()
	gym._select("casa")
	await _frames(6)
	var hall: Variant = gym.find_child("GymHall", true, false)
	hall.room.move_to(4)
	hall.room._travel(0.1, true)
	await _shot("08-sala")
	if "--so-academia" in OS.get_cmdline_user_args():
		print("Comissão · falhas ", issues)
		get_tree().quit(int(issues != 0))
		return
	await _president()


func _president() -> void:
	var org := Org.new_career("Liga Maré Alta", "LMA", "BRA", Color("#BF222B"), Color.WHITE, 48000000, 2171)
	await _set_world(org)
	UIManager.push("assistant")
	await _shot("09-presidente")
	var desk: Variant = UIManager.current()
	desk._select("tasks")
	await _frames(4)
	var options: Array = desk.find_children("*", "CheckBox", true, false)
	if not options.is_empty():
		options[0].button_pressed = true
	await _shot("10-presidente-delegar")
	_check(not desk._selected.is_empty(), "Sem vagas selecionadas")
	var picks := Desk.pitches(org, Desk.open_cards(org)[0].event)
	if not picks.is_empty():
		desk._pitch(org, picks[0])
		await _shot("11-negociacao")
		_check(UIManager.has_modal(), "Negociação sugerida")
	print("Assistente e comissão · falhas ", issues)
	get_tree().quit(int(issues != 0))
