extends Node
## design_shots.gd -- --runner=profile_shots_runner --out=DIR (carreira fictícia)
var out_dir := "user://shots"
var prefix := ""


func _shot(file: String, anchor: String = "") -> void:
	for i in 10:
		await get_tree().process_frame
	var screen := UIManager.current()
	var scroll := screen.scroll()
	scroll.scroll_vertical = 0
	await get_tree().process_frame
	if anchor != "":
		for node: Node in screen.find_children("*", "Label", true, false):
			var l := node as Label
			if l.is_visible_in_tree() and l.text.to_lower() == anchor.to_lower():
				scroll.scroll_vertical = maxi(0, int(l.global_position.y - scroll.global_position.y) - 18)
				break
	while Portraits.pending() > 0 or PortraitView.async_pending > 0 or BodyView.pending > 0:
		await get_tree().process_frame
	await get_tree().create_timer(0.66).timeout
	await RenderingServer.frame_post_draw
	print(file, "  ", scroll.scroll_vertical, "  excesso horizontal ", scroll.get_h_scroll_bar().max_value - scroll.size.x)
	get_viewport().get_texture().get_image().save_png(out_dir + "/" + prefix + file + ".png")


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	for i in 8:
		await get_tree().process_frame
	var w := Career.new_career("Nordeste", "", "BRA", "Recife", Color("b3262e"), Color("f1f0ec"), 250000.0, 2027)
	GameManager.start_career(w)
	UIManager.goto("rankings")
	UIManager.current().set("_shown", 4)
	UIManager.current().refresh()
	await _shot("ranking")
	for d: String in ["M70", "F57"]:
		var f := w.fighter(int(w.champions[d]))
		UIManager.push("fighter", {"id": f.id})
		await _shot(d + "-perfil")
		await _shot(d + "-corpo", "Físico")
		if d == "M70":
			if "--roupa" in OS.get_cmdline_user_args():
				UIManager.push("look", {"id": f.id, "tab": "calcao"})
				await _shot("roupa")
				var editor := UIManager.current()
				editor.call("_put", "sh_title", 1)
				editor.call("_put", "sh_print", 4)
				editor.call("_put", "sh_fabric", 1)
				await _shot("roupa-branca")
				editor.call("_put", "sh_walk", 3)
				await _shot("entrada", "Apresentação")
				UIManager.back()
			var s := UIManager.current()
			s.set("_tab", "tecnicas")
			s.refresh()
			await _shot("tecnicas", "Técnicas de luta")
			var rival := w.fighter(int(w.rankings[d][0]))
			UIManager.show_modal(FightKit.faceoff(w, f, rival, 380))
			await _shot("encarada")
			UIManager.close_modal()
			if "--arquivo" in OS.get_cmdline_user_args():
				var sample := {"n": 8, "s": 4800, "sig": 356, "opp_sig": 243, "td": 9, "opp_td": 1, "opp_td_att": 4,
					"recent": [["2026-09-10", "V", "Atleta fictício", "FIN", 2, "3:21"], ["2026-12-01", "D", "Segundo adversário", "DEC", 3, "5:00"]]}
				UIManager.show_modal(AthleteKit.archive(sample))
				await _shot("teste-amostra")
				UIManager.close_modal()
		UIManager.back()
	while Portraits.pending() > 0:
		await get_tree().process_frame
	UIManager.goto("menu")
	await get_tree().create_timer(1.2).timeout
	while Portraits.pending() > 0:
		await get_tree().process_frame
	get_tree().quit()
