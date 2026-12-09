extends Node
## Capturas da 1.29 (mundo vivo): Combate (capa, notícias, matérias), a ficha com Laços e a
## história com a vida fora do octógono, e o logo da academia.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=v129_shots_runner --out=DIR [--weeks=N]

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


func _scroll_to(text: String, off: int = 80) -> void:
	var s := UIManager.current()
	for l: Node in s.find_children("*", "Label", true, false):
		if (l as Label).text.to_upper() == text.to_upper() and (l as Label).is_visible_in_tree():
			s.scroll().scroll_vertical = int((l as Label).global_position.y - s.scroll().global_position.y + s.scroll().scroll_vertical) - off
			return


func _run() -> void:
	var weeks := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.get_slice("=", 1))
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Carcará", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	w.user_team().crest_shape = 2
	GameManager.start_career(w)
	await _frames(6)
	for i in weeks:
		for d: Dictionary in w.decisions.duplicate():
			Decisions.resolve(w, int(d["id"]), -1)
		Career.advance_week(w, true)
	await _frames(6)
	UIManager.push("combate", {})
	await _shot("01-combate-capa")
	UIManager.current().scroll().scroll_vertical = 700
	await _shot("02-combate-capa-noticias")
	UIManager.back()
	await _frames(4)
	UIManager.push("combate", {"tab": "noticias"})
	await _shot("03-combate-noticias")
	UIManager.current().scroll().scroll_vertical = 800
	await _shot("04-combate-noticias-2")
	UIManager.back()
	await _frames(4)
	# Uma matéria de vida, a coluna ou a noite (a mais nova que houver).
	for k: String in ["vida", "noite", "coluna"]:
		for a: Dictionary in Combate.articles(w):
			if String(a["k"]) == k:
				UIManager.push("combate", {"art": a})
				await _shot("05-materia-%s" % k)
				UIManager.back()
				await _frames(4)
				break
	# Alguém com irmão e vida registrada: a ficha com Laços e a história.
	var pick: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		if not Vida.siblings(w, f).is_empty() and not Vida.log_of(f).is_empty():
			pick = f
			break
	if pick == null:
		for f: Fighter in w.fighters.values():
			if not f.retired and f.is_pro() and not Vida.log_of(f).is_empty() and f.team_id >= 0:
				pick = f
				break
	if pick != null:
		UIManager.push("fighter", {"id": pick.id, "tab": "carreira"})
		await _frames(4)
		_scroll_to("A HISTÓRIA ATÉ AQUI")
		await _shot("06-ficha-historia")
		_scroll_to("LAÇOS")
		await _shot("07-ficha-lacos")
		UIManager.back()
		await _frames(4)
	UIManager.switch_area("gym")
	await _shot("08-academia-logo")
	get_tree().quit()
