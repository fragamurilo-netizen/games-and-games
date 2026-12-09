extends Node
## Capturas da 1.50: logos das academias, especialidade e estrutura nova, editor de logo, camp
## (campos de fora, parceiro, fases) e o presidente do UFC.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844
## --script res://tools/design_shots.gd -- --runner=v150_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1500:
		await get_tree().process_frame
		_pw += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll_to(start: String, above: int = 60) -> void:
	var s: BaseScreen = UIManager.current()
	var sc := s.scroll()
	for n in sc.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.to_lower().begins_with(start.to_lower()) and l.is_visible_in_tree():
			sc.scroll_vertical = maxi(0, int(l.global_position.y - sc.global_position.y + sc.scroll_vertical) - above)
			break
	await _frames(4)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	# Criação: presidente do UFC e o logo da academia.
	UIManager.goto("new_career")
	await _frames(6)
	var nc: BaseScreen = UIManager.current()
	nc.set("_role", "presidente")
	nc.refresh()
	await _shot("01-presidente-ufc")
	nc.set("_role", "empresario")
	nc.set("_name", "Matilha Fight Team")
	nc.set("_style", 2)
	nc.refresh()
	await _frames(4)
	await _scroll_to("Logo", 20)
	await _shot("02-criacao-logo")
	# Academia com estrutura, especialidade e um lutador em camp.
	var w := Career.new_career("Matilha Fight Team", "", "BRA", "Curitiba", Color("#1D3557"), Color("#F1F0EC"), 900000.0, 2027)
	var t := w.user_team()
	t.logo_style = 2
	t.facilities = {"tatame": 2, "ringue": 2, "fisico": 1, "recup": 1, "video": 2, "nutri": 1, "midia": 1, "_spec_left": 0}
	t.spec = "wrestling"
	t.works = {"key": "aloja", "left": 3, "to": 1}
	GameManager.start_career(w)
	UIManager.switch_area("gym")
	await _frames(6)
	await _shot("03-academia")
	await _scroll_to("Estrutura", 10)
	await _shot("04-estrutura")
	await _scroll_to("Especialidade", 10)
	await _shot("05-especialidade")
	UIManager.push("gym_logo")
	await _shot("06-editor-logo")
	UIManager.back()
	await _frames(4)
	# Camp: um profissional com luta marcada daqui a 6 semanas, mais dois colegas.
	var who: Fighter = null
	for b: Bout in w.bouts.values():
		if b.status == "marcada" and b.week - w.week >= 4 and b.week - w.week <= 8:
			var fa := w.fighter(b.a)
			if fa != null and fa.sex == "m":
				who = fa
				break
	if who != null:
		who.team_id = t.id
		who.contract = {"cut": 0.2, "fights": 4}
		var mates := 0
		for f: Fighter in w.fighters.values():
			if mates < 2 and f.team_id < 0 and f.is_pro() and f.division == who.division and f.bout_id < 0:
				f.team_id = t.id
				f.contract = {"cut": 0.2, "fights": 4}
				mates += 1
		var cp := Camp.ensure(w, who)
		cp["place"] = "dag"
		var opts := Camp.partner_options(w, who, w.fighter(Camp.bout_of(w, who).other(who.id)))
		if not opts.is_empty():
			cp["partner"] = (opts[0] as Fighter).id
		for i in 3:
			if Camp.in_window(w, who):
				Camp.week(w, who, t)
			w.week += 1
		UIManager.push("fighter", {"id": who.id, "tab": "treino"})
		await _frames(6)
		await _scroll_to("Camp para a luta", 10)
		await _shot("07-camp")
		await _scroll_to("Onde", 10)
		await _shot("08-camp-onde")
		await _scroll_to("O que rende", 200)
		await _shot("09-camp-rende")
	else:
		print("sem luta para o camp")
	GameManager.delete_save()
	get_tree().quit()
