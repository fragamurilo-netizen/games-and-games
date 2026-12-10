extends "res://tools/plan_shots_runner.gd"
## Capturas da troca de papel (RoleSwap): o cartão "Presidir o UFC" na Temporada, o convite no
## Início, a folha do convite e o Início do presidente depois de tocar em "Assumir a presidência".
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=swap_shots_runner --out=DIR


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	await _frames(10)
	Tutorial.skip(w)
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.is_pro())
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in free.slice(0, 3):
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 4}
		Alumni.joined(w, f)
	for i in 4:
		Career.advance_week(w, true)
	w.life["years"] = 2.0
	w.user_team().reputation = 68.0
	UIManager.goto("hub")
	UIManager.push("season", {"tab": "metas"})
	await _frames(6)
	_scroll_to(UIManager.current(), "Presidir o UFC")
	await _shot("00-temporada-caminho")
	# Anos depois: o convite.
	w.life["years"] = 4.0
	w.life["belts"] = 1.0
	w.user_team().reputation = 82.0
	RoleSwap.year_end(w, w.year())
	Inbox.scan(w)
	UIManager.goto("hub")
	await _frames(8)
	await _shot("01-inicio-convite")
	SwapSheet.open(w, func(): UIManager.current().refresh())
	await _frames(30)
	await _shot("02-folha-convite")
	# O toque de verdade no botão.
	for n: Node in get_tree().root.find_children("*", "Button", true, false):
		if (n as Button).text.to_lower() == "assumir a presidência" and (n as Button).is_visible_in_tree():
			(n as Button).pressed.emit()
			break
	await _frames(12)
	await _shot("03-inicio-presidente")
	print("papel: %s, equipe: %s, tela: %s, abas: %s" % [w.role, w.user_team().name, UIManager.current().name, UIManager.tabs()])
	UIManager.switch_area("org")
	await _frames(8)
	await _shot("04-organizacao")
	GameManager.delete_save()
	get_tree().quit()
