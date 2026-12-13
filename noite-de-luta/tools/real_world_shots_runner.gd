extends Node
## Capturas da 1.77.0 (Mundo real): a escolha na carreira nova, o ranking com os lutadores de
## verdade, a ficha de um campeão, as organizações e o elenco nas Configurações.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=real_world_shots_runner --out=DIR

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
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	UIManager.goto("new_career")
	await _frames(4)
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() != null and String(n.get_script().resource_path).ends_with("new_career_screen.gd"):
			n.set("_real", true)
			n.call("refresh")
	await _shot("01-carreira-nova-mundo-real")
	RealWorld.pending = true
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	GameManager.start_career(w)
	await _frames(4)
	UIManager.goto("rankings")
	await _shot("02-ranking")
	var champ := w.fighter(int(w.champions.get("M77", -1)))
	UIManager.push("fighter", {"id": champ.id})
	await _shot("03-ficha-campeao")
	var pere: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.last == "Pereira" and f.first == "Alex")
	if not pere.is_empty():
		UIManager.push("fighter", {"id": (pere[0] as Fighter).id})
		await _shot("04-ficha-pereira")
	for nm: String in ["Adesanya", "O'Malley", "Harrison", "Chimaev", "Gaethje"]:
		var xs: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.last == nm)
		if not xs.is_empty():
			UIManager.push("fighter", {"id": (xs[0] as Fighter).id})
			await _shot("04b-ficha-" + nm.to_lower().replace("'", ""))
	# A história de verdade (1.78).
	for tab: String in ["campeoes", "eras", "lendas", "lutas"]:
		UIManager.push("history", {"tab": tab})
		await _shot("07-historia-" + tab)
	UIManager.push("combate", {"tab": "ligas"})
	await _shot("08-outras-ligas")
	for n in get_tree().root.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		if sc.is_visible_in_tree():
			sc.scroll_vertical = 100000
	await _shot("08b-outras-ligas-historia")
	UIManager.goto("hub")
	UIManager.push("competicao")
	await _shot("05-organizacoes")
	UIManager.push("settings")
	await _frames(4)
	for n in get_tree().root.find_children("*", "Label", true, false):
		var l := n as Label
		if l.is_visible_in_tree() and l.text.to_upper().begins_with("MUNDO REAL"):
			var p := l.get_parent()
			while p != null and not (p is ScrollContainer):
				p = p.get_parent()
			if p != null:
				(p as ScrollContainer).scroll_vertical += int(l.global_position.y) - 120
			break
	await _shot("06-configuracoes-elenco")
	get_tree().quit()
